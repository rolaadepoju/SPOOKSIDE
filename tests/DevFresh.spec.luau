--!strict
-- DEV ONLY `/spk test-fresh` (Profile/DevFreshProfile): the speaker's own veteran profile (Level 5+,
-- graduated, all four launch monsters owned) becomes a never-played profile for routing, The
-- First Knock, the roster and graduation, and nothing else changes. Guarded like the tutorial
-- tools; saved through the owned session and a durable commit.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Expect = require(script.Parent.Expect)

local MonsterRoster = require(ReplicatedStorage.Shared.Meta.MonsterRoster)
local Onboarding = require(ReplicatedStorage.Shared.Onboarding.Onboarding)
local PlayerRouting = require(ReplicatedStorage.Shared.Routing.PlayerRouting)
local ProfileMigrations = require(ReplicatedStorage.Shared.Profile.ProfileMigrations)
local ProfileSchema = require(ReplicatedStorage.Shared.Profile.ProfileSchema)
local Progression = require(ReplicatedStorage.Shared.Profile.Progression)
local Server = ServerScriptService.Server
local DevCommands = require(Server.Dev.DevCommands)
local DevFreshProfile = require(Server.Profile.DevFreshProfile)
local DevTestProfile = require(Server.Profile.DevTestProfile)

local DEVELOPER = 1400765970

local function port(profile: any, readOnly: boolean?)
	local self: any = { commits = 0, failCommit = false, updates = 0 }
	self.get = function(_userId: number)
		return profile, readOnly == true
	end
	self.update = function(_userId: number, mutate: (any) -> any)
		if readOnly then
			return false, nil
		end
		self.updates += 1
		return true, mutate(profile)
	end
	self.commit = function(_userId: number)
		if self.failCommit then
			return false
		end
		self.commits += 1
		return true
	end
	return self
end

local function deps(target: any, overrides: { [string]: any }?): DevFreshProfile.Deps
	local out: any = {
		studio = true,
		gameId = 0,
		storeName = "memory",
		port = target,
		log = function() end,
	}
	for key, value in overrides or {} do
		out[key] = value
	end
	return out
end

local function deepCopy(value: any): any
	if typeof(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, item in value do
		copy[key] = deepCopy(item)
	end
	return copy
end

-- The developer's live profile: a pre-roster save (grandfathered, all four legacy), Level 7,
-- graduated, coins, a purchase, Ranked, Battle Pass, stats and Mastery.
local function veteran(): any
	local profile: any = ProfileMigrations.load({ Version = 1 }).profile
	DevTestProfile.raiseTo(profile, 7)
	PlayerRouting.completeGraduation(profile, 1000)
	profile.Wallet.Coins = 4321
	profile.Wallet.Currencies.Candy = 9
	profile.Entitlements["purchase:abc"] = { Source = "purchase", At = 5, Summary = "skin" }
	profile.Entitlements["match:m1"] = { Source = "match", At = 6, Summary = "match" }
	profile.Inventory.Skins["ghost_lantern"] = true
	profile.Inventory.Attacks["ghost_wail"] = true
	profile.Loadout.Monster = "ghost"
	profile.Loadout.Attack = "ghost_wail"
	profile.Loadout.Skin = "ghost_lantern"
	profile.Loadout.Cosmetics.Title = "title_fresh"
	profile.MonsterMastery.ghost = { XP = 900, Level = 4, Claimed = { ["2"] = true } }
	profile.Ranked.MMR = 1250
	profile.BattlePass.XP = 77
	profile.CareerStats.Matches = 31
	profile.Beginner.MatchesPlayed = 12
	profile.Tutorial.Completed = true
	return profile
end

return {
	["parse and help: test-fresh is its own argument-free command"] = function()
		Expect.deepEqual(DevCommands.parse("/spk test-fresh"), { kind = "fresh" })
		Expect.deepEqual(DevCommands.parse("/spk TEST-FRESH"), { kind = "fresh" })
		Expect.deepEqual(
			DevCommands.parse("/spk test-fresh 123"),
			{ kind = "help", problem = "malformed" },
			"no user argument, ever"
		)
		Expect.truthy(string.find(DevCommands.HELP, "/spk test-fresh", 1, true))
	end,

	["the veteran fixture really is graduated with all four owned"] = function()
		local profile = veteran()
		Expect.truthy(profile.Beginner.Graduated)
		Expect.truthy(profile.Roster.Grandfathered)
		Expect.equal(#MonsterRoster.locked(profile), 0)
		Expect.falsy(Onboarding.needsTutorial(profile))
		Expect.equal(
			PlayerRouting.onJoin(PlayerRouting.factsFromProfile(profile, false)).reason,
			"graduated"
		)
	end,

	["freshen: Level 1, no launch monster, tutorial needed, routed to the Tutorial"] = function()
		local profile = veteran()
		local changes = DevFreshProfile.freshen(profile)
		Expect.truthy(#changes > 0)
		Expect.deepEqual(profile.Progression, { Level = 1, XP = 0, LifetimeXP = 0 })
		Expect.falsy(profile.Beginner.Graduated)
		Expect.equal(profile.Beginner.GraduatedAt, 0)
		for _, id in MonsterRoster.launch() do
			Expect.falsy(MonsterRoster.owns(profile, id), id)
			Expect.equal(profile.Roster.Unlocked[id], nil, id)
		end
		Expect.falsy(profile.Roster.Grandfathered)
		Expect.equal((MonsterRoster.pending(profile) :: any).kind, "starter")
		Expect.equal(profile.Loadout.Monster, nil)
		Expect.equal(profile.Loadout.Attack, nil)
		Expect.equal(profile.Loadout.Skin, nil)
		Expect.truthy(Onboarding.needsTutorial(profile))
		Expect.falsy(Onboarding.rewardClaimed(profile))
		Expect.equal(profile.Entitlements[Onboarding.REWARD_KEY], nil)
		local route = PlayerRouting.onJoin(PlayerRouting.factsFromProfile(profile, false))
		Expect.equal(route.destination, "Tutorial")
		Expect.equal(route.reason, "tutorialIncomplete")
		Expect.equal(
			PlayerRouting.admitToTutorial(PlayerRouting.factsFromProfile(profile, false)).destination,
			"Stay"
		)
		Expect.deepEqual(DevFreshProfile.freshen(profile), {}, "a second run changes nothing")
	end,

	["the tutorial pick then grants only the starter and pays the welcome reward again"] = function()
		local profile = veteran()
		local coins = profile.Wallet.Coins
		DevFreshProfile.freshen(profile)
		local pick = Onboarding.chooseFirstMonster(profile, "witch")
		Expect.truthy(pick.ok)
		Expect.equal(#MonsterRoster.locked(profile), #MonsterRoster.launch() - 1)
		Expect.equal(profile.Roster.Unlocked.witch, MonsterRoster.STARTER)
		local done = Onboarding.completeAndReward(profile, { coins = 50 }, 2000)
		Expect.truthy(done.ok)
		Expect.truthy(done.rewardPaid)
		Expect.equal(profile.Wallet.Coins, coins + 50)
	end,

	["graduation can happen again: Level 5 later is pending, then completes"] = function()
		local profile = veteran()
		DevFreshProfile.freshen(profile)
		Onboarding.chooseFirstMonster(profile, "ghost")
		Onboarding.completeAndReward(profile, {}, 2000)
		Expect.equal(
			PlayerRouting.onJoin(PlayerRouting.factsFromProfile(profile, false)).destination,
			"Beginner"
		)
		DevTestProfile.raiseTo(profile, Progression.CONFIG.GRADUATION_LEVEL)
		Expect.truthy(Progression.graduationPending(profile))
		local route = PlayerRouting.onJoin(PlayerRouting.factsFromProfile(profile, false))
		Expect.equal(route.reason, "graduationPending")
		Expect.truthy(route.runGraduation)
		Expect.truthy(PlayerRouting.completeGraduation(profile, 3000))
		Expect.equal(#MonsterRoster.sync(profile), #MonsterRoster.launch() - 1, "roster completes")
	end,

	["coins, purchases, Ranked, Battle Pass, stats and Mastery are untouched"] = function()
		local profile = veteran()
		local before = deepCopy(profile)
		DevFreshProfile.freshen(profile)
		for _, field in
			{
				"Wallet",
				"MonsterMastery",
				"Ranked",
				"BattlePass",
				"CareerStats",
				"CasualStats",
				"RankedStats",
				"MatchHistory",
				"DailyRewards",
				"PlaytimeRewards",
				"Challenges",
				"Tutorial",
				"Settings",
			}
		do
			Expect.deepEqual(profile[field], before[field], field)
		end
		Expect.deepEqual(profile.Inventory.Skins, before.Inventory.Skins)
		Expect.deepEqual(profile.Inventory.Attacks, before.Inventory.Attacks)
		Expect.deepEqual(profile.Inventory.Cosmetics, before.Inventory.Cosmetics)
		Expect.deepEqual(profile.Loadout.Cosmetics, before.Loadout.Cosmetics)
		Expect.deepEqual(profile.Entitlements["purchase:abc"], before.Entitlements["purchase:abc"])
		Expect.deepEqual(profile.Entitlements["match:m1"], before.Entitlements["match:m1"])
		Expect.equal(profile.Beginner.MatchesPlayed, before.Beginner.MatchesPlayed)
		Expect.equal(profile.Version, ProfileSchema.VERSION)
	end,

	["a save/load round trip does not re-grant the legacy four"] = function()
		local profile = veteran()
		DevFreshProfile.freshen(profile)
		local loaded = ProfileMigrations.load(deepCopy(profile))
		Expect.falsy(loaded.readOnly)
		Expect.equal(loaded.migratedFrom, ProfileSchema.VERSION)
		for _, id in MonsterRoster.launch() do
			Expect.falsy(MonsterRoster.owns(loaded.profile, id), id)
		end
		Expect.falsy(loaded.profile.Roster.Grandfathered)
		Expect.deepEqual(ProfileMigrations.shapeProblems(loaded.profile :: any), {})
		Expect.truthy(Onboarding.needsTutorial(loaded.profile))
		Expect.equal(loaded.profile.Progression.Level, 1)
	end,

	["run: saved through the owned session with a durable commit and a log line"] = function()
		local profile = veteran()
		local target = port(profile)
		local lines = {}
		local result = DevFreshProfile.run(
			deps(target, {
				log = function(line: string)
					table.insert(lines, line)
				end,
			}),
			DEVELOPER
		)
		Expect.truthy(result.ok, result.message)
		Expect.equal(result.code, "fresh")
		Expect.equal(target.updates, 1)
		Expect.equal(target.commits, 1)
		Expect.equal(#lines, 1)
		Expect.truthy(
			string.find(lines[1], "[DevTest] test-fresh for " .. DEVELOPER .. ": ", 1, true)
		)
		Expect.truthy(string.find(result.summary, "LEAVE AND REJOIN", 1, true))
		Expect.equal(profile.Progression.Level, 1)
		local again = DevFreshProfile.run(deps(target), DEVELOPER)
		Expect.equal(again.code, "alreadyFresh")
		Expect.equal(target.commits, 2)
	end,

	["run: refused with the tutorial tools' guards; nothing changes"] = function()
		for _, case in
			{
				{
					overrides = { storeName = "datastore:SpooksideProfiles/dev" },
					code = "studioDurable",
				},
				{ overrides = { studio = false, gameId = 1 }, code = "wrongUniverse" },
				{
					overrides = { studio = false, gameId = DevTestProfile.UNIVERSE_ID },
					code = "wrongStore",
				},
			} :: { any }
		do
			local profile = veteran()
			local result = DevFreshProfile.run(deps(port(profile), case.overrides), DEVELOPER)
			Expect.falsy(result.ok)
			Expect.equal(result.code, case.code)
			Expect.truthy(string.find(result.summary, "REFUSED", 1, true))
			Expect.equal(profile.Progression.Level, 7)
			Expect.truthy(profile.Beginner.Graduated)
		end
		local live = {
			studio = false,
			gameId = DevTestProfile.UNIVERSE_ID,
			storeName = DevTestProfile.STORE_NAME,
		}
		local stranger = veteran()
		Expect.equal(DevFreshProfile.run(deps(port(stranger), live), 77).code, "notAllowListed")
		Expect.equal(stranger.Progression.Level, 7)
		local allowed = veteran()
		Expect.truthy(DevFreshProfile.run(deps(port(allowed), live), DEVELOPER).ok)
		local readOnly = veteran()
		Expect.equal(DevFreshProfile.run(deps(port(readOnly, true)), DEVELOPER).code, "readOnly")
		Expect.equal(readOnly.Progression.Level, 7)
		local missing = port(nil)
		Expect.equal(DevFreshProfile.run(deps(missing), DEVELOPER).code, "profileNotReady")
		local failing = port(veteran())
		failing.failCommit = true
		Expect.equal(DevFreshProfile.run(deps(failing), DEVELOPER).code, "commitFailed")
	end,
}
