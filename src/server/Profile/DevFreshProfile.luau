--!strict
-- DEV ONLY: `/spk test-fresh` (Systems/DevInspectorSystem) makes the speaker's OWN profile look like
-- a player who has never played, for the parts that routing, The First Knock, the launch roster and
-- graduation read, so the brand-new-player path (Router → The First Knock → starter pick → welcome
-- reward → Beginner → Level 5 graduation) can be replayed on the live private dev universe with an
-- already graduated, all-four-owned developer profile. Only the speaker's own profile; no argument.
--
-- `freshen` (pure, headless-tested in tests/DevFresh.spec.luau) changes exactly:
--   Progression   Level 1, XP 0, LifetimeXP 0. LifetimeXP is reset too, so the record stays
--                 consistent (LifetimeXP = XP earned since Level 1, as for any real Level 1 player)
--                 and later earned or dev-raised XP adds up the normal way.
--   Beginner      Graduated false, GraduatedAt 0 (the only graduation record: PlayerRouting
--                 derives "pending" from the level, so reaching Level 5 again graduates again).
--                 MatchesPlayed is a stat and is kept.
--   Roster        every launch monster's Inventory.Monsters entry and Roster.Unlocked record
--                 removed (starter, level2/3/4/5 choices, legacy), Roster.Grandfathered false. The
--                 profile stays at the current ProfileSchema.VERSION, so migration 3 (the legacy
--                 grant of all four) never runs on it again; the open choice is derived, so the
--                 profile now owes the starter, which The First Knock's Monster Hall grants.
--                 Non-launch monsters are kept (they are never part of the free roster).
--   Loadout       Monster, Attack and Skin back to the default (nil), so nothing points at an
--                 unowned monster; per-monster preferences and equipped cosmetics are kept.
--   Onboarding    Onboarding.devReset, exactly as `/spk tutorial-reset` (versions 0, first
--                 monster cleared, not grandfathered, the `tutorial:v1` ledger key removed so the
--                 welcome reward can be paid again).
-- Untouched: Coins and currencies, purchases and every other ledger key, Robux-related data,
-- Inventory attacks/skins/cosmetics, Ranked, Battle Pass, daily/playtime rewards, challenges,
-- stats, match history, Tutorial (TutorialFlow), Settings and Monster Mastery.
--
-- Refused unless DevTutorialProfile.refusal allows it (Studio with session-memory profiles, or a
-- live server of the private dev universe 10770745836 on the `dev` scope for an allow-listed
-- developer). The change goes through the owned session (port update) and a durable commit.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MonsterRoster = require(ReplicatedStorage.Shared.Meta.MonsterRoster)
local Onboarding = require(ReplicatedStorage.Shared.Onboarding.Onboarding)
local ProfileSchema = require(ReplicatedStorage.Shared.Profile.ProfileSchema)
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
	code: string, -- fresh | alreadyFresh | commitFailed | a REASONS key
	message: string, -- the full server-log line
	summary: string, -- short text for the developer's screen
}

local DevFreshProfile = {}

DevFreshProfile.COMMAND = "test-fresh"
DevFreshProfile.REASONS = DevTutorialProfile.REASONS

-- Makes `profile` a never-played profile for routing, the tutorial, the roster and graduation (see
-- the header). Returns a description of every changed field (empty when it already was).
function DevFreshProfile.freshen(profile: ProfileSchema.Profile): { string }
	local changes: { string } = {}
	local function note(field: string, before: any, after: any)
		if before ~= after then
			table.insert(
				changes,
				string.format("%s %s→%s", field, tostring(before), tostring(after))
			)
		end
	end

	local progression = profile.Progression
	note("Level", progression.Level, 1)
	note("XP", progression.XP, 0)
	note("LifetimeXP", progression.LifetimeXP, 0)
	progression.Level = 1
	progression.XP = 0
	progression.LifetimeXP = 0

	local beginner = profile.Beginner
	note("Graduated", beginner.Graduated, false)
	note("GraduatedAt", beginner.GraduatedAt, 0)
	beginner.Graduated = false
	beginner.GraduatedAt = 0

	local removed = {}
	for _, id in MonsterRoster.launch() do
		local owned = profile.Inventory.Monsters[id] ~= nil
		local recorded = profile.Roster.Unlocked[id] ~= nil
		if owned or recorded then
			table.insert(removed, id)
		end
		profile.Inventory.Monsters[id] = nil
		profile.Roster.Unlocked[id] = nil
	end
	if #removed > 0 then
		table.insert(changes, "launch monsters removed (" .. table.concat(removed, ", ") .. ")")
	end
	note("Roster.Grandfathered", profile.Roster.Grandfathered, false)
	profile.Roster.Grandfathered = false
	if profile.Version ~= ProfileSchema.VERSION then
		-- A loaded, writable profile is always at the current version; kept explicit so the
		-- legacy roster migration can never treat this profile as an old one.
		note("Version", profile.Version, ProfileSchema.VERSION)
		profile.Version = ProfileSchema.VERSION
	end

	local loadout = profile.Loadout
	note("Loadout.Monster", loadout.Monster, nil)
	note("Loadout.Attack", loadout.Attack, nil)
	note("Loadout.Skin", loadout.Skin, nil)
	loadout.Monster = nil
	loadout.Attack = nil
	loadout.Skin = nil

	for _, change in Onboarding.devReset(profile) do
		table.insert(changes, change)
	end
	return changes
end

function DevFreshProfile.run(deps: Deps, userId: number): Result
	local function finish(ok: boolean, code: string, message: string, summary: string): Result
		local line =
			string.format("[DevTest] %s for %d: %s", DevFreshProfile.COMMAND, userId, message)
		deps.log(line)
		return { ok = ok, code = code, message = line, summary = summary }
	end
	local function refuse(code: string): Result
		return finish(
			false,
			code,
			"refused (" .. code .. "); nothing changed",
			"FRESH PROFILE REFUSED: "
				.. (DevFreshProfile.REASONS[code] or code)
				.. ". Nothing changed."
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
	local changes: { string } = {}
	local updated = deps.port.update(userId, function(live)
		changes = DevFreshProfile.freshen(live)
		return nil
	end)
	if not updated then
		return refuse("notWritable")
	end
	local described = if #changes > 0 then table.concat(changes, ", ") else "already fresh"
	local kept = "coins, purchases, Ranked, Battle Pass, stats and Mastery kept"
	if not deps.port.commit(userId) then
		return finish(
			false,
			"commitFailed",
			described .. "; NOT saved yet, run the command again",
			"FRESH PROFILE NOT SAVED YET. Run /spk test-fresh again."
		)
	end
	if #changes == 0 then
		return finish(
			true,
			"alreadyFresh",
			"already fresh, nothing changed; " .. kept .. "; saved (durable)",
			"ALREADY FRESH, NOTHING CHANGED — LEAVE AND REJOIN"
		)
	end
	return finish(
		true,
		"fresh",
		described .. "; " .. kept .. "; saved (durable)",
		"FRESH PROFILE SAVED (coins/Mastery kept) — LEAVE AND REJOIN"
	)
end

return table.freeze(DevFreshProfile)
