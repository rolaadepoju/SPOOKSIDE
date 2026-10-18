--!strict
-- `/spk test-level5` (Profile/DevTestProfile): every guard refuses without touching the profile,
-- and an allowed run goes through the real ProfileService port (owned session, durable commit) on
-- a fake record store, changes Progression only, keeps the record valid, is idempotent, reports
-- success only after the write landed, and leaves the profile eligible for Router → Hub.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Server = game:GetService("ServerScriptService").Server
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)
local RecordStore = require(script.Parent.Fakes.RecordStore)

local ProfileMigrations = require(ReplicatedStorage.Shared.Profile.ProfileMigrations)
local ProfileSchema = require(ReplicatedStorage.Shared.Profile.ProfileSchema)
local Progression = require(ReplicatedStorage.Shared.Profile.Progression)
local PlayerRouting = require(ReplicatedStorage.Shared.Routing.PlayerRouting)
local DevTestProfile = require(Server.Profile.DevTestProfile)
local ProfileService = require(Server.Profile.ProfileService)
local ProfileSession = require(Server.Profile.ProfileSession)

local DEVELOPER = 1400765970

local function setup()
	ProfileService.resetForTests()
	local clock = Fakes.clock(10_000)
	local store = RecordStore.new()
	local harness = RecordStore.environment(store, clock)
	ProfileService.configure(harness.env)
	return store, harness
end

-- A Level 2 profile with progress elsewhere that must survive untouched.
local function seeded(): ProfileSchema.Profile
	local profile = ProfileSchema.default()
	profile.Onboarding.TutorialVersionCompleted = 1 -- a returning player (routes by level)
	profile.Progression = { Level = 2, XP = 100, LifetimeXP = 400 }
	profile.Wallet.Coins = 77
	profile.Inventory.Attacks["hex_gust"] = true
	profile.MonsterMastery["witch"] = { XP = 240 } :: any
	profile.BattlePass.XP = 55
	profile.Ranked.MMR = 1520
	profile.CasualStats.Matches = 3
	profile.Beginner.MatchesPlayed = 3
	profile.Entitlements["match:m-0001"] = { At = 9_000 } :: any
	return profile
end

local function deps(lines: { string }, overrides: { [string]: any }?): DevTestProfile.Deps
	local value: any = {
		studio = false,
		gameId = DevTestProfile.UNIVERSE_ID,
		storeName = DevTestProfile.STORE_NAME,
		port = ProfileService.port(),
		log = function(line: string)
			table.insert(lines, line)
		end,
	}
	for key, override in overrides or {} do
		value[key] = override
	end
	return value
end

local function withoutProgression(profile: any): any
	local clone = ProfileSession.copy(profile)
	clone.Progression = nil
	return clone
end

-- A port that records every call, for the refusals (nothing may be read-modified or written).
local function spyPort(calls: { string }): DevTestProfile.Port
	return {
		get = function(_userId: number)
			table.insert(calls, "get")
			return ProfileSchema.default(), false
		end,
		update = function(_userId: number, _mutate: (any) -> any)
			table.insert(calls, "update")
			return true, 0
		end,
		commit = function(_userId: number)
			table.insert(calls, "commit")
			return true
		end,
	}
end

return {
	["only the private dev universe, its dev store, live servers and allow-listed developers"] = function()
		local cases: { { overrides: { [string]: any }, userId: number, code: string } } = {
			{ overrides = { studio = true }, userId = DEVELOPER, code = "studio" },
			{ overrides = { gameId = 0 }, userId = DEVELOPER, code = "wrongUniverse" },
			{ overrides = { gameId = 10769820302 }, userId = DEVELOPER, code = "wrongUniverse" },
			{
				overrides = { storeName = "datastore:SpooksideProfiles" }, -- production (no scope)
				userId = DEVELOPER,
				code = "wrongStore",
			},
			{
				overrides = { storeName = "datastore:SpooksideProfiles/studio" },
				userId = DEVELOPER,
				code = "wrongStore",
			},
			{ overrides = { storeName = "memory" }, userId = DEVELOPER, code = "wrongStore" },
			{ overrides = {}, userId = 1, code = "notAllowListed" },
		}
		for _, case in cases do
			local calls, lines = {}, {}
			local overrides = table.clone(case.overrides)
			overrides.port = spyPort(calls)
			local result = DevTestProfile.run(deps(lines, overrides), case.userId)
			Expect.falsy(result.ok)
			Expect.equal(result.code, case.code)
			Expect.deepEqual(calls, {}, case.code .. ": the profile is never read or written")
			Expect.equal(#lines, 1, "one log line per run")
		end
		Expect.equal(DevTestProfile.STORE_NAME, "datastore:SpooksideProfiles/dev")
		Expect.equal(DevTestProfile.TARGET_LEVEL, PlayerRouting.GRADUATION_LEVEL)
	end,

	["Studio may graduate a session-memory or isolated-scope profile, never a dev or live one"] = function()
		Expect.equal(
			DevTestProfile.refusal(
				deps({}, { studio = true, storeName = "memory", port = spyPort({}) }),
				1
			),
			nil
		)
		Expect.equal(
			DevTestProfile.refusal(
				deps({}, {
					studio = true,
					storeName = "datastore:SpooksideProfiles/studio",
					port = spyPort({}),
				}),
				DEVELOPER
			),
			nil,
			"the isolated Studio scope never holds live data"
		)
		for _, store in { "datastore:SpooksideProfiles/dev", "datastore:SpooksideProfiles" } do
			Expect.equal(
				DevTestProfile.refusal(
					deps({}, { studio = true, storeName = store, port = spyPort({}) }),
					DEVELOPER
				),
				"studio",
				store
			)
		end
	end,

	["raises Progression only, through the owned session, and saves before reporting"] = function()
		local store = setup()
		store.seed(DEVELOPER, seeded())
		ProfileService.load(DEVELOPER)
		local baseline = withoutProgression(ProfileService.get(DEVELOPER))
		local writesBefore = store.writes

		local lines = {}
		local result = DevTestProfile.run(deps(lines), DEVELOPER)
		Expect.truthy(result.ok)
		Expect.equal(result.code, "raised")
		Expect.equal(result.summary, "LEVEL 5 SAVED — LEAVE AND REJOIN (was Level 2)")
		Expect.truthy(store.writes > writesBefore, "the commit reached storage")

		local stored = store.record(DEVELOPER).Data
		local target = Progression.totalXpFor(5) -- 1650 with today's table
		Expect.deepEqual(stored.Progression, { Level = 5, XP = 0, LifetimeXP = target })
		Expect.deepEqual(withoutProgression(stored), baseline, "nothing but Progression changed")
		Expect.deepEqual(ProfileMigrations.shapeProblems(stored), {})
		Expect.equal(stored.Beginner.Graduated, false, "graduation stays pending, as when earned")

		Expect.equal(#lines, 1)
		Expect.equal(
			lines[1],
			string.format(
				"[DevTest] test-level5 for %d: Progression.Level 2 -> 5, Progression.XP 100 -> 0, Progression.LifetimeXP 400 -> %d (+%d XP); nothing else changed; saved (durable)",
				DEVELOPER,
				target,
				target - 400
			)
		)

		-- What the Router decides for the stored profile.
		local route = PlayerRouting.onJoin(PlayerRouting.factsFromProfile(stored, false, nil))
		Expect.equal(route.destination, "Hub")
		Expect.equal(route.reason, "graduationPending")
		Expect.truthy(route.runGraduation)
	end,

	["idempotent: a second run changes nothing and says so"] = function()
		local store = setup()
		store.seed(DEVELOPER, seeded())
		ProfileService.load(DEVELOPER)
		DevTestProfile.run(deps({}), DEVELOPER)
		local first = store.record(DEVELOPER).Data

		local lines = {}
		local again = DevTestProfile.run(deps(lines), DEVELOPER)
		Expect.truthy(again.ok)
		Expect.equal(again.code, "alreadyThere")
		Expect.deepEqual(store.record(DEVELOPER).Data, first)
		Expect.equal(
			lines[1],
			string.format(
				"[DevTest] test-level5 for %d: already Level 5, nothing changed; saved (durable)",
				DEVELOPER
			)
		)

		-- A profile already past Level 5 is left exactly as it is.
		local higher = seeded()
		higher.Progression = { Level = 7, XP = 12, LifetimeXP = Progression.totalXpFor(7) + 12 }
		store.seed(DEVELOPER + 1, higher)
		ProfileService.load(DEVELOPER + 1)
		local before = store.record(DEVELOPER + 1).Data.Progression
		local raised = DevTestProfile.raise(ProfileService.get(DEVELOPER + 1) :: any)
		Expect.equal(raised, 0)
		Expect.deepEqual(ProfileService.get(DEVELOPER + 1).Progression, before)
	end,

	["a write storage does not confirm is never reported as saved; running again makes it durable"] = function()
		local store = setup()
		store.seed(DEVELOPER, seeded())
		ProfileService.load(DEVELOPER)
		store.failWrites = true
		local failed = DevTestProfile.run(deps({}), DEVELOPER)
		Expect.falsy(failed.ok)
		Expect.equal(failed.code, "commitFailed")
		Expect.equal(store.record(DEVELOPER).Data.Progression.Level, 2, "storage still has Level 2")

		store.failWrites = false
		local retried = DevTestProfile.run(deps({}), DEVELOPER)
		Expect.truthy(retried.ok)
		Expect.equal(retried.code, "alreadyThere")
		Expect.equal(store.record(DEVELOPER).Data.Progression.Level, 5)
	end,

	["a profile this server does not own is refused untouched"] = function()
		local store = setup()
		store.seed(DEVELOPER, seeded())
		local lines = {}
		local result = DevTestProfile.run(deps(lines), DEVELOPER) -- never loaded here
		Expect.falsy(result.ok)
		Expect.equal(result.code, "profileNotReady")
		Expect.equal(
			result.summary,
			"LEVEL 5 REFUSED: your profile is still loading. Nothing changed."
		)
		Expect.equal(store.record(DEVELOPER).Data.Progression.Level, 2)
		Expect.equal(#lines, 1)
	end,

	["a read-only profile (newer schema) is refused and never written"] = function()
		local store = setup()
		local newer = seeded() :: any
		newer.Version = ProfileSchema.VERSION + 1
		store.seed(DEVELOPER, newer)
		ProfileService.load(DEVELOPER)
		local writesBefore = store.writes
		local result = DevTestProfile.run(deps({}), DEVELOPER)
		Expect.falsy(result.ok)
		Expect.equal(result.code, "readOnly")
		Expect.equal(store.writes, writesBefore)
		Expect.equal(store.record(DEVELOPER).Data.Progression.Level, 2)
	end,

	["a session this server cannot write is refused before any commit"] = function()
		local calls = {}
		local port: DevTestProfile.Port = {
			get = function(_userId: number)
				table.insert(calls, "get")
				return seeded(), false
			end,
			update = function(_userId: number, _mutate: (any) -> any)
				table.insert(calls, "update")
				return false, nil -- not active here (session lost or detached)
			end,
			commit = function(_userId: number)
				table.insert(calls, "commit")
				return true
			end,
		}
		local result = DevTestProfile.run(deps({}, { port = port }), DEVELOPER)
		Expect.falsy(result.ok)
		Expect.equal(result.code, "notWritable")
		Expect.deepEqual(calls, { "get", "update" })
	end,

	["already Level 5+: the profile is not updated at all, only confirmed saved"] = function()
		local calls = {}
		local profile = seeded()
		profile.Progression = { Level = 6, XP = 3, LifetimeXP = Progression.totalXpFor(6) + 3 }
		local port: DevTestProfile.Port = {
			get = function(_userId: number)
				table.insert(calls, "get")
				return profile, false
			end,
			update = function(_userId: number, _mutate: (any) -> any)
				table.insert(calls, "update")
				return true, 0
			end,
			commit = function(_userId: number)
				table.insert(calls, "commit")
				return true
			end,
		}
		local result = DevTestProfile.run(deps({}, { port = port }), DEVELOPER)
		Expect.truthy(result.ok)
		Expect.equal(result.code, "alreadyThere")
		Expect.equal(result.summary, "ALREADY LEVEL 6, NOTHING CHANGED — LEAVE AND REJOIN")
		Expect.deepEqual(calls, { "get", "commit" })
		Expect.deepEqual(
			profile.Progression,
			{ Level = 6, XP = 3, LifetimeXP = Progression.totalXpFor(6) + 3 }
		)
	end,

	["every refusal shows a safe reason"] = function()
		for code, reason in DevTestProfile.REASONS do
			Expect.truthy(#reason > 0 and #reason < 80, code)
			Expect.falsy(string.find(reason, "player_", 1, true), code)
		end
		local studio =
			DevTestProfile.run(deps({}, { studio = true, port = spyPort({}) }), DEVELOPER)
		Expect.equal(studio.summary, "LEVEL 5 REFUSED: not available in Studio. Nothing changed.")
	end,
}
