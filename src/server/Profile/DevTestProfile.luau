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
-- level), exactly as for a player who earned Level 5. Idempotent: at Level 5 or above nothing
-- changes, and the command still commits, so a run whose earlier commit failed becomes durable.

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
	code: string, -- raised | alreadyThere | a refusal | profileNotReady | notWritable | commitFailed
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

-- Why the command may not run for `userId` here; nil when it may.
function DevTestProfile.refusal(deps: Deps, userId: number): string?
	if deps.studio then
		return "studio"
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

-- Raises the profile to TARGET_LEVEL the way earned XP does. Returns the XP added (0 when the
-- profile is already there). Touches Progression only.
function DevTestProfile.raise(profile: ProfileSchema.Profile): number
	local progression = profile.Progression
	if progression.Level >= DevTestProfile.TARGET_LEVEL then
		return 0
	end
	local missing = Progression.totalXpFor(DevTestProfile.TARGET_LEVEL)
		- Progression.totalXpFor(progression.Level)
		- progression.XP
	missing = math.max(0, missing)
	progression.XP += missing
	progression.LifetimeXP += missing
	Progression.applyLevels(profile)
	return missing
end

function DevTestProfile.run(deps: Deps, userId: number): Result
	local function finish(ok: boolean, code: string, message: string, summary: string): Result
		local line =
			string.format("[DevTest] %s for %d: %s", DevTestProfile.COMMAND, userId, message)
		deps.log(line)
		return { ok = ok, code = code, message = line, summary = summary }
	end
	local refused = DevTestProfile.refusal(deps, userId)
	if refused then
		return finish(
			false,
			refused,
			"refused (" .. refused .. "); nothing changed",
			"test-level5 refused (" .. refused .. "). Nothing changed."
		)
	end
	local profile, readOnly = deps.port.get(userId)
	if profile == nil or readOnly then
		return finish(
			false,
			"profileNotReady",
			"refused (profile not owned by this server); nothing changed",
			"test-level5 refused: profile not ready here. Nothing changed."
		)
	end
	local before = snapshot(profile)
	local updated, added = deps.port.update(userId, DevTestProfile.raise)
	if not updated then
		return finish(
			false,
			"notWritable",
			"refused (profile not writable on this server); nothing changed",
			"test-level5 refused: profile not writable here. Nothing changed."
		)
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
	if not deps.port.commit(userId) then
		return finish(
			false,
			"commitFailed",
			change .. "; NOT saved yet (storage did not confirm the write), run the command again",
			"test-level5: NOT saved yet. Run it again."
		)
	end
	return finish(
		true,
		if added > 0 then "raised" else "alreadyThere",
		change .. "; saved (durable)",
		string.format(
			"test-level5 OK: Level %d -> %d, saved. Leave the game now and rejoin.",
			before.Level,
			after.Level
		)
	)
end

return table.freeze(DevTestProfile)
