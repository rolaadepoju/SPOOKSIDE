--!strict
-- DEV ONLY: `/spk test-level2`, `/spk test-level3` and `/spk test-level4` (Systems/
-- DevInspectorSystem) for testing the launch roster's unlock path (Meta/MonsterRoster): the Level 2
-- and Level 3 choices and the Level 4 automatic unlock. `/spk test-level5` stays its own command
-- (Profile/DevTestProfile, live dev servers only). Only the speaker's own profile; no argument.
--
-- Raises the profile to the level the way earned XP does (DevTestProfile.raiseTo: XP and
-- LifetimeXP, then Progression.applyLevels) and never lowers it. Nothing else changes: the unlock
-- choice then opens on its own (Systems/RosterSystem publishes it; the Level 4 monster unlocks
-- outside a round), exactly as for a player who earned the level. Refused unless:
--   * a live server of the private RolaWorks dev universe 10770745836, profiles in exactly the
--     `dev` scope, and the speaker on DevTestProfile.DEVELOPERS; or
--   * Studio with session-memory profiles (nothing is durable there).
-- The change goes through the owned session (port update) and a durable commit.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MonsterRoster = require(ReplicatedStorage.Shared.Meta.MonsterRoster)
local DevTestProfile = require(script.Parent.DevTestProfile)
local DevTutorialProfile = require(script.Parent.DevTutorialProfile)

export type Deps = {
	studio: boolean,
	gameId: number,
	storeName: string, -- ProfileService.adapterName()
	port: DevTestProfile.Port,
	log: (line: string) -> (),
}

export type Result = {
	ok: boolean,
	code: string, -- raised | alreadyThere | commitFailed | a REASONS key
	message: string, -- the full server-log line
	summary: string, -- short text for the developer's screen
}

local DevLevelProfile = {}

DevLevelProfile.COMMANDS = table.freeze({
	["test-level2"] = 2,
	["test-level3"] = 3,
	["test-level4"] = 4,
} :: { [string]: number })

DevLevelProfile.REASONS = DevTutorialProfile.REASONS

-- The roster in a few words: what is owned and which choice is open.
function DevLevelProfile.rosterLine(profile: any): string
	local owned = {}
	for _, id in MonsterRoster.launch() do
		if MonsterRoster.owns(profile, id) then
			table.insert(owned, id)
		end
	end
	local pending = MonsterRoster.pending(profile)
	return string.format(
		"roster %d/%d (%s)%s",
		#owned,
		#MonsterRoster.launch(),
		if #owned > 0 then table.concat(owned, ", ") else "none",
		if pending then " · " .. pending.key .. " choice open" else ""
	)
end

function DevLevelProfile.run(deps: Deps, userId: number, level: number): Result
	local command = "test-level" .. tostring(level)
	local function finish(ok: boolean, code: string, message: string, summary: string): Result
		local line = string.format("[DevTest] %s for %d: %s", command, userId, message)
		deps.log(line)
		return { ok = ok, code = code, message = line, summary = summary }
	end
	local function refuse(code: string): Result
		return finish(
			false,
			code,
			"refused (" .. code .. "); nothing changed",
			string.format(
				"LEVEL %d REFUSED: %s. Nothing changed.",
				level,
				DevLevelProfile.REASONS[code] or code
			)
		)
	end
	local profile, readOnly = deps.port.get(userId)
	if profile == nil then
		return refuse("profileNotReady")
	end
	local refused = DevTutorialProfile.refusal({
		studio = deps.studio,
		gameId = deps.gameId,
		storeName = deps.storeName,
		port = deps.port,
		log = deps.log,
		now = 0,
	}, userId)
	if refused then
		return refuse(refused)
	end
	if readOnly then
		return refuse("readOnly")
	end
	local before = profile.Progression.Level
	local added = 0
	if before < level then
		local updated, result = deps.port.update(userId, function(live)
			return DevTestProfile.raiseTo(live, level)
		end)
		if not updated then
			return refuse("notWritable")
		end
		added = result
	end
	local after = profile.Progression.Level
	local roster = DevLevelProfile.rosterLine(profile)
	if not deps.port.commit(userId) then
		return finish(
			false,
			"commitFailed",
			string.format("Level %d -> %d; NOT saved yet, run it again", before, after),
			string.format("LEVEL %d NOT SAVED YET. Run /spk %s again.", level, command)
		)
	end
	if added > 0 then
		return finish(
			true,
			"raised",
			string.format(
				"Level %d -> %d (+%d XP); %s; saved (durable)",
				before,
				after,
				added,
				roster
			),
			string.format("LEVEL %d SAVED (was %d) · %s", after, before, roster)
		)
	end
	return finish(
		true,
		"alreadyThere",
		string.format("already Level %d, nothing changed; %s", after, roster),
		string.format("ALREADY LEVEL %d, NOTHING CHANGED · %s", after, roster)
	)
end

return table.freeze(DevLevelProfile)
