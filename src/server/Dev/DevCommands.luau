--!strict
-- DEV ONLY: the `/spk` developer command policy (Systems/DevInspectorSystem runs it through a
-- server-side TextChatCommand). Engine-free so every rule is headless-tested (DevCommands.spec).
--
--   parse     `/spk <command>`: one word after the prefix, no arguments at all, so chat text can
--             never name a user, an amount, a level or a field. Anything else is malformed or
--             unknown and answered with help.
--   mayUse    who gets an answer: anyone in Studio (a local session; profile changes still refuse
--             there), and on live servers only allow-listed developers (Profile/DevTestProfile) in
--             the private dev universe. Everyone else is ignored silently.
--   allow     one command per MIN_INTERVAL seconds per user.
--   test-level2 / test-level3 / test-level4   the launch roster's unlock path (Profile/
--             DevLevelProfile: the speaker's own profile, guarded like the tutorial tools)
--   tutorial-status / tutorial-reset / tutorial-complete   The First Knock's dev tools
--             (Profile/DevTutorialProfile: the speaker's own profile, guarded like test-level5)
--   test-fresh  makes the speaker's own profile a never-played one for routing, The First Knock,
--             the roster and graduation (Profile/DevFreshProfile, guarded like the tutorial tools)
--   test-mastery / test-mastery-near / test-mastery-reset   the Mastery candles dev tools
--             (Profile/DevMasteryProfile: the speaker's own profile and saved monster, guarded like
--             the tutorial tools)
--   test-pass / test-pass-off   opens / removes a DEV QA window for the launch pass (Midnight Mail)
--             on THIS server only, in memory (Platform/DevPassWindow: refused outside Studio and the
--             private-dev environment; wins over live config until test-pass-off; gone on restart)
--   test-pass-xp / test-pass-xp-max / test-pass-premium / test-pass-reset   the speaker's own Pass
--             XP (one tier per use / final tier), Premium through the receipt path with a DEV
--             receipt key (no Robux), and a reset of the pass (Profile/DevPassProfile: guarded like
--             the Mastery tools, and only while the QA window runs)
--   test-ranked-ready  makes the speaker's own profile pass the Ranked unlock (Profile/
--             DevRankedProfile, guarded like the tutorial tools) for live Ranked tests
--   short     DEV test helper: ends the running Live phase of a Casual or local match in
--             SHORT_SECONDS (MatchService.devShortenLive: never Ranked, never longer, nothing
--             else changes; production balance config untouched).
--   statusText the safe facts `/spk status` shows: place role and id, profile scope, readiness,
--             whether this server owns the profile, account level, graduation. Never keys, leases
--             or other players' data.

local Server = script.Parent.Parent
local DevCoinsProfile = require(Server.Profile.DevCoinsProfile)
local DevFreshProfile = require(Server.Profile.DevFreshProfile)
local DevLevelProfile = require(Server.Profile.DevLevelProfile)
local DevMasteryProfile = require(Server.Profile.DevMasteryProfile)
local DevPassProfile = require(Server.Profile.DevPassProfile)
local DevPassWindow = require(Server.Platform.DevPassWindow)
local DevRankedProfile = require(Server.Profile.DevRankedProfile)
local DevTestProfile = require(Server.Profile.DevTestProfile)
local DevTutorialProfile = require(Server.Profile.DevTutorialProfile)
local DevLaunchMonsterProfile = require(Server.Profile.DevLaunchMonsterProfile)
local DevVampireProfile = require(Server.Profile.DevVampireProfile)

export type Command =
	{ kind: "status" }
	| { kind: "level5" }
	| { kind: "level", level: number }
	| { kind: "fresh" }
	| { kind: "launchMonsters" }
	| { kind: "vampire" }
	| { kind: "vampirePremium" }
	| { kind: "coins", amount: number }
	| { kind: "short" }
	| { kind: "rankedReady" }
	| { kind: "tutorial", action: DevTutorialProfile.Action }
	| { kind: "mastery", action: DevMasteryProfile.Action }
	| { kind: "passWindow", action: DevPassWindow.Action }
	| { kind: "pass", action: DevPassProfile.Action }
	| { kind: "intent", intent: string }
	| { kind: "help", problem: ("none" | "empty" | "unknown" | "malformed")? }

export type Access = { studio: boolean, gameId: number, userId: number }

export type Limiter = { last: { [number]: number } }

export type StatusFacts = {
	role: string?, -- PlaceConfig role; nil = unconfigured place
	placeId: number,
	storeName: string, -- ProfileService.adapterName()
	state: string?, -- ProfileService.status(); nil = no profile entry on this server
	owned: boolean, -- this server holds the profile's session
	level: number?,
	graduated: boolean?,
	-- The launch roster in a few words (DevLevelProfile.rosterLine).
	roster: string?,
	-- Hub only: the speaker's part in this server's public Casual rotation.
	casual: {
		state: string,
		modeId: string?,
		mapId: string?,
		phase: string?,
		queuedNext: boolean,
	}?,
}

local DevCommands = {}

DevCommands.PREFIX = "/spk"
DevCommands.MAX_LENGTH = 64
DevCommands.MIN_INTERVAL = 1.5 -- TUNABLE: seconds between two commands from one user

-- Ordinary platform intents a developer may send for themselves (every gateway gate applies).
DevCommands.INTENTS = table.freeze({
	["query.state"] = true,
	["query.hub"] = true,
	["query.beginner"] = true,
	["casual.join"] = true,
	["hub.return"] = true,
	["beginner.next"] = true,
	["graduation.complete"] = true,
	["ranked.cancel"] = true,
})

DevCommands.HELP = "SPK commands: /spk status, /spk test-level2, /spk test-level3, "
	.. "/spk test-level4, /spk test-level5, /spk test-fresh, /spk short,/spk tutorial-status, "
	.. "/spk tutorial-reset, /spk tutorial-complete, /spk test-mastery, "
	.. "/spk test-mastery-near, /spk test-mastery-reset, /spk test-vampire, /spk test-vampire-premium, "
	.. "/spk test-pass, /spk test-pass-off, /spk test-pass-xp, /spk test-pass-xp-max, "
	.. "/spk test-pass-premium, /spk test-pass-reset, "
	.. "/spk test-launch-monsters, /spk test-ranked-ready, /spk test-coins <n>, /spk help"
DevCommands.SHORT_SECONDS = 20 -- `/spk short`: the running Live phase ends this soon

function DevCommands.parse(text: string): Command
	if #text > DevCommands.MAX_LENGTH then
		return { kind = "help", problem = "malformed" }
	end
	local words = {}
	for word in string.gmatch(text, "%S+") do
		table.insert(words, string.lower(word))
	end
	if words[1] ~= DevCommands.PREFIX then
		return { kind = "help", problem = "malformed" }
	end
	if #words == 1 then
		return { kind = "help", problem = "empty" }
	end
	if words[2] == DevCoinsProfile.COMMAND then
		-- The ONE command with an argument: a whole number of Coins, nothing else.
		local digits = words[3]
		if #words ~= 3 or digits == nil or string.match(digits, "^%d+$") == nil or #digits > 7 then
			return { kind = "help", problem = "malformed" }
		end
		local amount = tonumber(digits)
		if amount == nil or not DevCoinsProfile.validAmount(amount) then
			return { kind = "help", problem = "malformed" }
		end
		return { kind = "coins", amount = amount }
	end
	if #words > 2 then
		return { kind = "help", problem = "malformed" } -- all other commands take no arguments
	end
	local word = words[2]
	if word == "status" then
		return { kind = "status" }
	elseif word == DevTestProfile.COMMAND then
		return { kind = "level5" }
	elseif DevLevelProfile.COMMANDS[word] then
		return { kind = "level", level = DevLevelProfile.COMMANDS[word] }
	elseif word == DevFreshProfile.COMMAND then
		return { kind = "fresh" }
	elseif word == DevLaunchMonsterProfile.COMMAND then
		return { kind = "launchMonsters" }
	elseif word == DevVampireProfile.COMMAND then
		return { kind = "vampire" }
	elseif word == DevVampireProfile.PREMIUM_COMMAND then
		return { kind = "vampirePremium" }
	elseif word == "short" then
		return { kind = "short" }
	elseif word == DevRankedProfile.COMMAND then
		return { kind = "rankedReady" }
	elseif DevTutorialProfile.COMMANDS[word] then
		return { kind = "tutorial", action = DevTutorialProfile.COMMANDS[word] }
	elseif DevMasteryProfile.COMMANDS[word] then
		return { kind = "mastery", action = DevMasteryProfile.COMMANDS[word] }
	elseif DevPassWindow.COMMANDS[word] then
		return { kind = "passWindow", action = DevPassWindow.COMMANDS[word] }
	elseif DevPassProfile.COMMANDS[word] then
		return { kind = "pass", action = DevPassProfile.COMMANDS[word] }
	elseif word == "help" then
		return { kind = "help", problem = "none" }
	elseif DevCommands.INTENTS[word] then
		return { kind = "intent", intent = word }
	end
	return { kind = "help", problem = "unknown" }
end

-- The answer to a help command (or to anything that did not parse).
function DevCommands.helpText(command: Command): string
	local problem = if command.kind == "help" then command.problem else nil
	if problem == "unknown" then
		return "Unknown /spk command. " .. DevCommands.HELP
	elseif problem == "malformed" then
		return "Not a valid /spk command (one word, no arguments). " .. DevCommands.HELP
	end
	return DevCommands.HELP
end

function DevCommands.mayUse(access: Access): boolean
	if access.studio then
		return true
	end
	return access.gameId == DevTestProfile.UNIVERSE_ID
		and DevTestProfile.DEVELOPERS[access.userId] == true
end

function DevCommands.limiter(): Limiter
	return { last = {} }
end

function DevCommands.allow(limiter: Limiter, userId: number, now: number): boolean
	local last = limiter.last[userId]
	if last and now - last < DevCommands.MIN_INTERVAL then
		return false
	end
	limiter.last[userId] = now
	return true
end

function DevCommands.forget(limiter: Limiter, userId: number)
	limiter.last[userId] = nil
end

-- "dev", "studio", "production" or "memory" from the storage adapter's name.
function DevCommands.scopeOf(storeName: string): string
	if storeName == "memory" then
		return "memory (session only)"
	end
	local scope = string.match(storeName, "^datastore:[^/]+/(.+)$")
	if scope then
		return scope
	end
	return if string.match(storeName, "^datastore:") then "production" else "unknown"
end

local READINESS: { [string]: string } = {
	loading = "loading",
	active = "ready",
	readOnly = "read-only",
	detached = "detached",
	unavailable = "unavailable",
	lost = "released",
}

function DevCommands.statusText(facts: StatusFacts): string
	local readiness = if facts.state then READINESS[facts.state] or "unknown" else "not loaded"
	local parts = {
		string.format("SPK STATUS: %s place %d", facts.role or "unconfigured", facts.placeId),
		"scope " .. DevCommands.scopeOf(facts.storeName),
		"profile " .. readiness,
		if facts.owned then "owned by this server" else "not owned by this server",
	}
	if facts.level then
		table.insert(parts, "Level " .. facts.level)
	end
	if facts.graduated ~= nil then
		table.insert(parts, "graduated " .. tostring(facts.graduated))
	end
	if facts.roster then
		table.insert(parts, facts.roster)
	end
	local casual = facts.casual
	if casual then
		table.insert(
			parts,
			string.format(
				"Casual %s · %s on %s · %s · next %s",
				casual.state,
				casual.modeId or "none",
				casual.mapId or "none",
				casual.phase or "none",
				if casual.queuedNext then "yes" else "no"
			)
		)
	end
	return table.concat(parts, " | ")
end

return table.freeze(DevCommands)
