--!strict
-- DEV ONLY: `/spk test-mastery`, `/spk test-mastery-near` and `/spk test-mastery-reset`
-- (Systems/DevInspectorSystem) for testing the ten Mastery candles (docs/architecture/ECONOMY.md
-- §6). They act on the speaker's own profile and on the monster in its saved loadout only; no
-- command takes an argument, so chat can never name a user, a monster or an amount.
--
--   test-mastery        lights the next candle: that monster's Mastery XP is raised to exactly
--                       the next candle's threshold (step through all ten in the Locker)
--   test-mastery-near   sets it 1 XP short of the next candle, so the next official match lights
--                       it and the postmatch candle-lit moment plays
--   test-mastery-reset  sets that monster's Mastery XP back to 0 (milestone claims, ledger keys and
--                       claimed Mastery rewards are kept)
--
-- The rewards of the candles lit here are claimed by the server the next time the player's store
-- catalog is read (the Locker, Mastery book or Shop; Meta/LaunchStore.claimLitMastery).
--
-- Only `MonsterMastery[monster]` changes (XP, and Level recomputed from it): account XP, levels,
-- Coins, inventory, other monsters, stats and history are untouched, so the account-vs-Mastery
-- separation holds for dev changes too. Refused unless:
--   * a live server of the private RolaWorks dev universe 10770745836, profiles in exactly the
--     `dev` scope, and the speaker on DevTestProfile.DEVELOPERS; or
--   * Studio with session-memory profiles (nothing is durable there).
-- The change goes through the owned session (port update) and a durable commit, and the changed
-- field is written to the server log.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MonsterCatalog = require(ReplicatedStorage.Shared.Catalog.MonsterCatalog)
local MonsterMastery = require(ReplicatedStorage.Shared.Meta.MonsterMastery)
local DevTestProfile = require(script.Parent.DevTestProfile)

export type Action = "advance" | "near" | "reset"

export type Deps = {
	studio: boolean,
	gameId: number,
	storeName: string, -- ProfileService.adapterName()
	port: DevTestProfile.Port,
	log: (line: string) -> (),
}

export type Result = {
	ok: boolean,
	code: string, -- changed | unchanged | commitFailed | a REASONS key
	message: string, -- the full server-log line
	summary: string, -- short text for the developer's screen
	monster: string?,
	xpBefore: number?,
	xpAfter: number?,
}

local DevMasteryProfile = {}

DevMasteryProfile.COMMANDS = table.freeze({
	["test-mastery"] = "advance",
	["test-mastery-near"] = "near",
	["test-mastery-reset"] = "reset",
} :: { [string]: Action })

DevMasteryProfile.REASONS = table.freeze({
	studioDurable = "in Studio only with session-memory profiles",
	wrongUniverse = "not available in this experience",
	wrongStore = "this server does not use the dev profile scope",
	notAllowListed = "not allowed for this account",
	profileNotReady = "your profile is still loading",
	readOnly = "your profile is read-only on this server",
	notWritable = "this server does not own your profile",
	noMonster = "pick a monster in the Locker first",
})

-- Why the command may not run for `userId` here; nil when it may.
function DevMasteryProfile.refusal(deps: Deps, userId: number): string?
	if deps.studio then
		return if deps.storeName == "memory" then nil else "studioDurable"
	end
	if deps.gameId ~= DevTestProfile.UNIVERSE_ID then
		return "wrongUniverse"
	end
	if deps.storeName ~= DevTestProfile.STORE_NAME then
		return "wrongStore"
	end
	if DevTestProfile.DEVELOPERS[userId] ~= true then
		return "notAllowListed"
	end
	return nil
end

-- The Mastery XP `action` sets from `xp`, or nil when it changes nothing (already mastered, already
-- near, already 0).
function DevMasteryProfile.target(xp: number, action: Action): number?
	if action == "reset" then
		return if xp > 0 then 0 else nil
	end
	local lit = MonsterMastery.candlesFor(xp)
	local threshold = MonsterMastery.thresholdFor(lit + 1)
	if lit >= MonsterMastery.CANDLES or threshold == nil then
		return nil
	end
	if action == "advance" then
		return threshold
	end
	local near = threshold - 1
	return if xp < near then near else nil
end

-- Applies `action` to the monster's track. Returns the XP before and after. Mastery only.
function DevMasteryProfile.apply(profile: any, monsterId: string, action: Action): (number, number)
	local track = profile.MonsterMastery[monsterId]
	local before = if track then track.XP else 0
	local target = DevMasteryProfile.target(before, action)
	if target == nil then
		return before, before
	end
	if target > before then
		MonsterMastery.addXp(profile, monsterId, target - before)
	elseif track then
		track.XP = target
		MonsterMastery.sync(profile, monsterId)
	end
	local after = profile.MonsterMastery[monsterId]
	return before, if after then after.XP else 0
end

local function describe(monsterId: string, xp: number): string
	local lit = MonsterMastery.candlesFor(xp)
	local def = MonsterCatalog.get(monsterId)
	return string.format(
		"%s %d/%d candles (%d XP)",
		string.upper(if def then def.displayName else monsterId),
		lit,
		MonsterMastery.CANDLES,
		xp
	)
end

function DevMasteryProfile.run(deps: Deps, userId: number, action: Action): Result
	local command = if action == "advance"
		then "test-mastery"
		elseif action == "near" then "test-mastery-near"
		else "test-mastery-reset"
	local function finish(
		ok: boolean,
		code: string,
		message: string,
		summary: string,
		monster: string?,
		before: number?,
		after: number?
	): Result
		local line = string.format("[DevTest] %s for %d: %s", command, userId, message)
		deps.log(line)
		return {
			ok = ok,
			code = code,
			message = line,
			summary = summary,
			monster = monster,
			xpBefore = before,
			xpAfter = after,
		}
	end
	local function refuse(code: string): Result
		return finish(
			false,
			code,
			"refused (" .. code .. "); nothing changed",
			"MASTERY REFUSED: " .. DevMasteryProfile.REASONS[code] .. ". Nothing changed."
		)
	end
	local refused = DevMasteryProfile.refusal(deps, userId)
	if refused then
		return refuse(refused)
	end
	local profile, readOnly = deps.port.get(userId)
	if profile == nil then
		return refuse("profileNotReady")
	end
	if readOnly then
		return refuse("readOnly")
	end
	local monster = profile.Loadout and profile.Loadout.Monster
	if typeof(monster) ~= "string" or not MonsterMastery.hasTrack(monster) then
		return refuse("noMonster")
	end
	local monsterId = monster :: string
	local before, after = 0, 0
	local updated = deps.port.update(userId, function(live)
		before, after = DevMasteryProfile.apply(live, monsterId, action)
		return nil
	end)
	if not updated then
		return refuse("notWritable")
	end
	local changed = after ~= before
	local change = if changed
		then string.format(
			"MonsterMastery.%s.XP %d -> %d (candles %d -> %d); nothing else changed",
			monsterId,
			before,
			after,
			MonsterMastery.candlesFor(before),
			MonsterMastery.candlesFor(after)
		)
		else string.format("MonsterMastery.%s.XP stays %d; nothing changed", monsterId, before)
	if not deps.port.commit(userId) then
		return finish(
			false,
			"commitFailed",
			change .. "; NOT saved yet, run the command again",
			"MASTERY NOT SAVED YET. Run /spk " .. command .. " again.",
			monsterId,
			before,
			after
		)
	end
	local summary = if not changed
		then "MASTERY UNCHANGED: " .. describe(monsterId, after) .. "."
		elseif action == "near" then "MASTERY: "
			.. describe(monsterId, after)
			.. ", 1 XP SHORT — PLAY A MATCH TO LIGHT THE NEXT CANDLE"
		elseif action == "reset" then "MASTERY RESET: " .. describe(monsterId, after)
		else "MASTERY: " .. describe(monsterId, after) .. " — OPEN THE LOCKER"
	return finish(
		true,
		if changed then "changed" else "unchanged",
		change .. "; saved (durable)",
		summary,
		monsterId,
		before,
		after
	)
end

return table.freeze(DevMasteryProfile)
