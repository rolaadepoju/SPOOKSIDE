--!strict
-- DEV ONLY: `/spk test-level5` (Systems/DevInspectorSystem) raises one allow-listed developer's own
-- profile to Level 5 in the private dev universe, so the Level 5+ Router → Hub path can be tested
-- on live servers (docs/testing/PERSISTENCE_STUDIO_VERIFICATION.md). It works nowhere else.
--
-- Refused unless every guard holds, checked on the server when the command runs:
--   * a live server (never Studio) of universe 10770745836, the private RolaWorks dev universe;
--   * profiles stored in exactly the `dev` scope of the profile DataStore;
--   * the speaker is on DEVELOPERS (their own profile only: no other user can be named);
--   * this server owns the profile's session (the normal ProfileService port: a loading,
--     read-only, detached or lost profile is refused).
--
-- The change goes through the normal profile path (a port update on the owned session, then a
-- durable commit) and is reported as done only once the commit returned true. It touches
-- Progression only: the missing XP is added the way earned XP is (XP and LifetimeXP) and
-- Progression.applyLevels converts it, so the record stays consistent (Level 5, the leftover XP,
-- LifetimeXP covering both). Coins, Ranked, inventory, purchases, Mastery, Battle Pass, stats,
-- history and the graduation flag are untouched: graduation stays pending (it is derived from the
-- level), exactly as for a player who earned Level 5. Idempotent: at Level 5 or above the profile
-- is not touched; the command still commits, so a run whose earlier commit failed becomes durable.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProfileSchema = require(ReplicatedStorage.Shared.Profile.ProfileSchema)
local Progression = require(ReplicatedStorage.Shared.Profile.Progression)
local ProfileStoreConfig = require(script.Parent.ProfileStoreConfig)

-- Same shape as ProfileService.port() (kept structural).
export type Port = {
	get: (userId: number) -> (any, boolean),
	update: (userId: number, mutate: (any) -> any) -> (boolean, any),
	commit: (userId: number) -> boolean,
}

export type Deps = {
	studio: boolean,
	gameId: number,
	storeName: string, -- ProfileService.adapterName()
	port: Port,
	log: (line: string) -> (),
}

export type Result = {
	ok: boolean,
	code: string, -- raised | alreadyThere | commitFailed | a REASONS key
	message: string, -- the full line written to the server log
	summary: string, -- short text for the developer's screen
}

local DevTestProfile = {}

DevTestProfile.COMMAND = "test-level5"
DevTestProfile.UNIVERSE_ID = 10770745836 -- "SPOOKSIDE DEV - Platform Test" (Platform/Roblox/PlaceConfig)
DevTestProfile.STORE_NAME = "datastore:" .. ProfileStoreConfig.DATASTORE_NAME .. "/dev"
DevTestProfile.TARGET_LEVEL = Progression.CONFIG.GRADUATION_LEVEL

-- Accounts that may prepare their own dev profile. Explicit UserIds only.
DevTestProfile.DEVELOPERS = table.freeze({
	[1400765970] = true, -- immaNickuh
})

type Snapshot = { Level: number, XP: number, LifetimeXP: number }

local function snapshot(profile: ProfileSchema.Profile): Snapshot
	local progression = profile.Progression
	return { Level = progression.Level, XP = progression.XP, LifetimeXP = progression.LifetimeXP }
end

DevTestProfile.STUDIO_ISOLATED_STORE = "datastore:"
	.. ProfileStoreConfig.DATASTORE_NAME
	.. "/"
	.. ProfileStoreConfig.STUDIO_SCOPE

-- Whether a Studio session on this profile store may run profile-changing dev commands: session
-- memory and the isolated Studio scope only.
function DevTestProfile.studioStoreAllowed(storeName: string): boolean
	return storeName == "memory" or storeName == DevTestProfile.STUDIO_ISOLATED_STORE
end

-- Why the command may not run for `userId` here; nil when it may.
function DevTestProfile.refusal(deps: Deps, userId: number): string?
	if deps.studio then
		-- Studio with session-memory profiles (nothing durable) may graduate, as test-level2-4 may:
		-- it is the only way to play the Yard's graduation beat in Studio. Of the stored scopes
		-- only the ISOLATED Studio scope may (SpooksidePersistence = "isolated": a separate scope
		-- that never holds live player data, needed to test the post-graduation loop across a
		-- rejoin). The dev, production and any other scope are refused.
		return if DevTestProfile.studioStoreAllowed(deps.storeName) then nil else "studio"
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

-- Raises the profile to `level` the way earned XP does (never lowers it). Returns the XP added (0
-- when the profile is already there). Touches Progression only. Also used by the launch-roster
-- level helpers (Profile/DevLevelProfile).
function DevTestProfile.raiseTo(profile: ProfileSchema.Profile, level: number): number
	local progression = profile.Progression
	if progression.Level >= level then
		return 0
	end
	local missing = Progression.totalXpFor(level)
		- Progression.totalXpFor(progression.Level)
		- progression.XP
	missing = math.max(0, missing)
	progression.XP += missing
	progression.LifetimeXP += missing
	Progression.applyLevels(profile)
	return missing
end

-- Raises the profile to TARGET_LEVEL (Level 5). See raiseTo.
function DevTestProfile.raise(profile: ProfileSchema.Profile): number
	return DevTestProfile.raiseTo(profile, DevTestProfile.TARGET_LEVEL)
end

-- What the developer sees for each refusal (safe to show; no internals).
DevTestProfile.REASONS = table.freeze({
	studio = "not available in Studio",
	wrongUniverse = "not available in this experience",
	wrongStore = "this server does not use the dev profile scope",
	notAllowListed = "not allowed for this account",
	profileNotReady = "your profile is still loading",
	readOnly = "your profile is read-only on this server",
	notWritable = "this server does not own your profile",
})

function DevTestProfile.run(deps: Deps, userId: number): Result
	local function finish(ok: boolean, code: string, message: string, summary: string): Result
		local line =
			string.format("[DevTest] %s for %d: %s", DevTestProfile.COMMAND, userId, message)
		deps.log(line)
		return { ok = ok, code = code, message = line, summary = summary }
	end
	local function refuse(code: string): Result
		return finish(
			false,
			code,
			"refused (" .. code .. "); nothing changed",
			"LEVEL 5 REFUSED: " .. DevTestProfile.REASONS[code] .. ". Nothing changed."
		)
	end
	local refused = DevTestProfile.refusal(deps, userId)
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
	local before = snapshot(profile)
	local added = 0
	if before.Level < DevTestProfile.TARGET_LEVEL then
		local updated, result = deps.port.update(userId, DevTestProfile.raise)
		if not updated then
			return refuse("notWritable")
		end
		added = result
	end
	local after = snapshot(profile)
	local change = if added > 0
		then string.format(
			"Progression.Level %d -> %d, Progression.XP %d -> %d, Progression.LifetimeXP %d -> %d (+%d XP); nothing else changed",
			before.Level,
			after.Level,
			before.XP,
			after.XP,
			before.LifetimeXP,
			after.LifetimeXP,
			added
		)
		else string.format("already Level %d, nothing changed", after.Level)
	-- Already there: no update at all; the commit only confirms the stored copy is current.
	if not deps.port.commit(userId) then
		return finish(
			false,
			"commitFailed",
			change .. "; NOT saved yet (storage did not confirm the write), run the command again",
			if added > 0
				then "LEVEL 5 NOT SAVED YET. Run /spk test-level5 again."
				else string.format(
					"ALREADY LEVEL %d, SAVE NOT CONFIRMED. Run /spk test-level5 again.",
					after.Level
				)
		)
	end
	if added > 0 then
		return finish(
			true,
			"raised",
			change .. "; saved (durable)",
			string.format("LEVEL 5 SAVED — LEAVE AND REJOIN (was Level %d)", before.Level)
		)
	end
	return finish(
		true,
		"alreadyThere",
		change .. "; saved (durable)",
		string.format("ALREADY LEVEL %d, NOTHING CHANGED — LEAVE AND REJOIN", after.Level)
	)
end

return table.freeze(DevTestProfile)
