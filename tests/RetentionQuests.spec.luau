--!strict
-- The daily and weekly quests (Challenges/*, Economy/ChallengeConfig): what they ask for, that
-- none needs a paid monster, that they reset on the server's UTC clock, and that progress is the
-- server's alone. Counts and Custom/AFK exclusions are in Retention.spec; this file pins the
-- quest RULES.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)
local Fixtures = require(script.Parent.Fixtures)

local ChallengeCatalog = require(Shared.Challenges.ChallengeCatalog)
local ChallengeConfig = require(Shared.Economy.ChallengeConfig)
local ChallengeService = require(Shared.Challenges.ChallengeService)
local ChallengeText = require(Shared.Challenges.ChallengeText)
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local MatchResult = require(Shared.Match.MatchResult)
local MatchSettlement = require(Shared.Profile.MatchSettlement)
local ProfileMigrations = require(Shared.Profile.ProfileMigrations)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local RosterUnlockConfig = require(Shared.Economy.RosterUnlockConfig)

local DAY = 86400
local DAY0 = 20402 -- a Monday (UTC; day 0 was a Thursday)
local PLAYER = { level = 6, graduated = true }

-- Quests may only count normal play: Keeps finished, carrying, throwing, stealing, top finishes,
-- playing owned monsters, using the monster's ability (server-counted, cooldown-bounded) and the
-- team-mode objectives. Never a win, a purchase or a loss.
local NORMAL_PLAY: { [string]: boolean } = {
	CompleteMatch = true,
	TopThree = true,
	PossessionSeconds = true,
	Grab = true,
	ChargedThrow = true,
	AbilityUse = true,
	Steal = true,
	Recover = true,
	ForcedDrop = true,
	DistinctMonster = true,
	PlayMonster = true,
	Capture = true,
	BankPumpkin = true,
}

local function match(id: string, endedAt: number, me: { [string]: any }?): MatchResult.Result
	local entries = {}
	for userId = 1, 8 do
		local overrides: { [string]: any } = { score = 100 - userId, possession = 25, grabs = 3 }
		if userId == 1 then
			for key, value in me or {} do
				overrides[key] = value
			end
		end
		table.insert(entries, Fixtures.entry(userId, overrides))
	end
	return MatchResult.freeze(
		Fixtures.result(
			"Casual",
			entries,
			{ matchId = id, startedAt = endedAt - 240, endedAt = endedAt }
		)
	)
end

local function played(
	profile: ProfileSchema.Profile,
	id: string,
	at: number,
	me: { [string]: any }?
)
	local result = match(id, at, me)
	local grants = MatchSettlement.settle(profile, result, 1, PLAYER, nil, at).grants
	return ChallengeService.applyMatch(profile, 1, result, grants, at)
end

return {
	["quest types encourage normal play and cover the core loop"] = function()
		Expect.deepEqual(ChallengeCatalog.validate(ChallengeCatalog.POOL), {})
		local seen: { [string]: boolean } = {}
		for _, def in ChallengeCatalog.POOL do
			Expect.truthy(NORMAL_PLAY[def.event], def.id .. " asks for " .. def.event)
			seen[def.event] = true
			Expect.truthy(def.event ~= "WinMatch", "a single win is out of reach for many players")
		end
		for _, needed in
			{
				"CompleteMatch", -- finish Keeps
				"PossessionSeconds", -- carry the Pumpkin
				"Grab",
				"ChargedThrow", -- throw it
				"AbilityUse", -- use your monster's ability
				"TopThree", -- top placements
				"DistinctMonster", -- play the monsters you own
				"Steal",
				"Recover", -- objective interactions
			}
		do
			Expect.truthy(seen[needed], "the pool has a " .. needed .. " quest")
		end
	end,

	["every class always has quests nobody needs a particular monster for"] = function()
		local monsterTagged = 0
		local total = 0
		for userId = 1, 400 do
			for _, period in { "daily", "weekly" } do
				local id = ChallengeService.periodId(period :: any, DAY0 * DAY + userId)
				for _, def in ChallengeService.active(period :: any, id .. ":" .. userId, userId) do
					total += 1
					if def.monster then
						monsterTagged += 1
						Expect.equal(
							def.class,
							"easyDaily",
							"only the easy slot can name a monster"
						)
					end
				end
			end
		end
		Expect.truthy(total > 0)
		Expect.truthy(monsterTagged / total <= 0.06, "a monster quest is the rare exception")
		-- Each class keeps a majority of monster-free quests to draw from.
		for classId in ChallengeConfig.CLASSES do
			local free, tagged = 0, 0
			for _, def in ChallengeCatalog.POOL do
				if def.class == classId then
					if def.monster then
						tagged += 1
					else
						free += 1
					end
				end
			end
			Expect.truthy(free > tagged, classId .. " is mostly monster-free")
		end
	end,

	["no quest names a paid monster, only the free launch monsters"] = function()
		local launch: { [string]: boolean } = {}
		for _, id in RosterUnlockConfig.LAUNCH do
			launch[id] = true
		end
		for _, def in ChallengeCatalog.POOL do
			if def.monster then
				Expect.truthy(launch[def.monster], def.id .. " names " .. def.monster)
				local monster = LaunchCatalog.DEFAULT.monsterById[def.monster]
				Expect.truthy(monster, def.monster)
				Expect.equal(monster.acquisition, "LEVEL", def.monster .. " is earned, not bought")
				Expect.equal(monster.coins, nil, def.monster .. " has no price")
			end
		end
		-- The "different monsters" quest counts any monster the player owns and plays.
		local variety = ChallengeCatalog.get(ChallengeCatalog.POOL, "w_variety_3") :: any
		Expect.equal(variety.event, "DistinctMonster")
		Expect.equal(variety.monster, nil)
	end,

	["daily quests reset at 00:00 UTC and weekly quests on Monday 00:00 UTC"] = function()
		local profile = ProfileSchema.default()
		local monday = DAY0 * DAY
		-- Progress made on Monday evening.
		played(profile, "m-reset-0001", monday + 20 * 3600)
		local dailyId = profile.Challenges.Daily.PeriodId
		local weeklyId = profile.Challenges.Weekly.PeriodId
		Expect.equal(dailyId, "d" .. DAY0)
		Expect.truthy(next(profile.Challenges.Daily.Progress) ~= nil)
		local weeklyProgress = profile.Challenges.Weekly.Progress
		local hadWeekly = next(weeklyProgress) ~= nil
		-- One second before midnight: the same day.
		ChallengeService.roll(profile, monday + DAY - 1)
		Expect.equal(profile.Challenges.Daily.PeriodId, dailyId)
		Expect.truthy(next(profile.Challenges.Daily.Progress) ~= nil, "still today's progress")
		-- Midnight: a new day, empty progress and claims; the week is unchanged until Monday.
		ChallengeService.roll(profile, monday + DAY)
		Expect.equal(profile.Challenges.Daily.PeriodId, "d" .. (DAY0 + 1))
		Expect.equal(next(profile.Challenges.Daily.Progress), nil)
		Expect.equal(next(profile.Challenges.Daily.Claimed), nil)
		Expect.equal(profile.Challenges.Weekly.PeriodId, weeklyId)
		Expect.equal(next(profile.Challenges.Weekly.Progress) ~= nil, hadWeekly)
		-- The following Monday: a new week.
		ChallengeService.roll(profile, monday + 7 * DAY - 1)
		Expect.equal(profile.Challenges.Weekly.PeriodId, weeklyId)
		ChallengeService.roll(profile, monday + 7 * DAY)
		Expect.truthy(profile.Challenges.Weekly.PeriodId ~= weeklyId)
		Expect.equal(next(profile.Challenges.Weekly.Progress), nil)
		Expect.equal(next(profile.Challenges.Weekly.Claimed), nil)
		-- The countdown the Hub shows ends exactly at the boundary.
		Expect.equal(ChallengeService.expiresAt("daily", monday + 5), monday + DAY)
		Expect.equal(ChallengeService.expiresAt("weekly", monday + 5), monday + 7 * DAY)
		Expect.equal(
			ChallengeService.expiresAt("weekly", monday + 6 * DAY + 86399),
			monday + 7 * DAY
		)
	end,

	["progress is persisted in the profile and survives a save and load"] = function()
		local profile = ProfileSchema.default()
		played(profile, "m-save-0001", DAY0 * DAY + 3600)
		played(profile, "m-save-0002", DAY0 * DAY + 4000)
		local progress = table.clone(profile.Challenges.Daily.Progress)
		Expect.truthy(next(progress) ~= nil)
		local loaded = ProfileMigrations.load(profile).profile
		Expect.deepEqual(loaded.Challenges.Daily.Progress, progress)
		Expect.equal(loaded.Challenges.Daily.PeriodId, profile.Challenges.Daily.PeriodId)
		-- The same quests are active after the load (they are a function of period and user).
		local before = ChallengeService.view(profile, 1, DAY0 * DAY + 5000)
		local after = ChallengeService.view(loaded, 1, DAY0 * DAY + 5000)
		Expect.deepEqual(after, before)
		-- A match applies once: replaying it adds nothing.
		local replay = played(loaded, "m-save-0002", DAY0 * DAY + 4000)
		Expect.deepEqual(replay, {})
		Expect.deepEqual(loaded.Challenges.Daily.Progress, progress)
	end,

	["quest progress and claims are the server's: a client cannot fake either"] = function()
		local hub = Fakes.platform({
			flags = { challenges = true },
			clock = Fakes.clock(DAY0 * DAY + 7200),
		})
		local profile = hub.join(1)
		local view = ChallengeService.view(profile, 1, DAY0 * DAY + 7200)
		Expect.equal(#view, 6)
		-- Claiming before the quest is done is refused, whatever the payload claims.
		local first = view[1]
		local denied = hub.request(1, "reward.challenge", {
			challengeId = first.id,
			progress = 999,
			complete = true,
			period = "weekly",
		})
		Expect.falsy(denied.ok)
		Expect.equal(profile.Wallet.Coins, 0)
		-- A quest that is not on the player's list cannot be claimed at all.
		local active: { [string]: boolean } = {}
		for _, quest in view do
			active[quest.id] = true
		end
		for _, def in ChallengeCatalog.POOL do
			if not active[def.id] then
				Expect.falsy(
					hub.request(1, "reward.challenge", { challengeId = def.id }).ok,
					def.id
				)
			end
		end
		Expect.equal(profile.Wallet.Coins, 0)
		Expect.falsy(hub.request(1, "reward.challenge", { challengeId = "not_a_quest" }).ok)
	end,

	["a claim pays once and only the period it was earned in"] = function()
		local profile = ProfileSchema.default()
		local t = DAY0 * DAY + 3600
		-- Fill the first daily quest directly through the service's own progress rule.
		ChallengeService.roll(profile, t)
		local first = ChallengeService.view(profile, 1, t)[1]
		profile.Challenges.Daily.Progress[first.id] = first.target
		local config = (require(Shared.Flags.LiveConfig) :: any).default()
		local paid = ChallengeService.claim(profile, 1, first.id, config, t)
		Expect.truthy(paid.ok, tostring(paid.reason))
		local coins = profile.Wallet.Coins
		Expect.falsy(ChallengeService.claim(profile, 1, first.id, config, t + 10).ok)
		Expect.equal(profile.Wallet.Coins, coins, "paid once")
		-- Tomorrow the progress is gone: the old quest cannot be claimed again.
		local next = ChallengeService.claim(profile, 1, first.id, config, t + DAY)
		Expect.falsy(next.ok)
		Expect.equal(profile.Wallet.Coins, coins)
	end,
	["ability quests: server-counted uses progress them, any owned monster, completion pays once"] = function()
		local daily = ChallengeCatalog.get(ChallengeCatalog.POOL, "d_n_ability_15") :: any
		local weekly = ChallengeCatalog.get(ChallengeCatalog.POOL, "w_ability_60") :: any
		Expect.equal(daily.event, "AbilityUse")
		Expect.equal(daily.class, "normalDaily")
		Expect.equal(daily.target, 15)
		Expect.equal(weekly.event, "AbilityUse")
		Expect.equal(weekly.class, "weekly")
		Expect.equal(weekly.target, 60)
		Expect.equal(daily.monster, nil, "any owned monster's ability counts")
		Expect.equal(weekly.monster, nil)
		Expect.equal(ChallengeText.label("d_n_ability_15"), "Use your monster's ability 15 times")
		-- Only these two quests are in play; progress reads the server-built result counters.
		local pool = { daily, weekly }
		local profile = ProfileSchema.default()
		local t = DAY0 * DAY + 3600
		local function apply(id: string, matchType: string, me: { [string]: any }): { string }
			local result = MatchResult.freeze(
				Fixtures.result(
					matchType,
					{ Fixtures.entry(1, me), Fixtures.entry(2, { score = 1 }) },
					{ matchId = id, startedAt = t - 240, endedAt = t }
				)
			)
			local grants = MatchSettlement.settle(profile, result, 1, PLAYER, nil, t).grants
			return ChallengeService.applyMatch(profile, 1, result, grants, t, pool)
		end
		local active = ChallengeService.view(profile, 1, t, pool)
		Expect.equal(#active, 2)
		-- Custom and AFK matches give no progress, whatever the counter says.
		Expect.deepEqual(apply("m-ab-custom", "Custom", { modeStats = { abilityUses = 40 } }), {})
		Expect.deepEqual(
			apply("m-ab-afk", "Casual", {
				modeStats = { abilityUses = 40 },
				participation = "passive",
				participated = false,
			}),
			{}
		)
		Expect.deepEqual(profile.Challenges.Daily.Progress, {})
		Expect.deepEqual(profile.Challenges.Weekly.Progress, {})
		-- A normal match with no ability use moves nothing; 9 uses move both quests.
		Expect.deepEqual(apply("m-ab-0000", "Casual", { score = 50 }), {})
		Expect.equal(profile.Challenges.Daily.Progress[daily.id], nil)
		Expect.deepEqual(
			apply("m-ab-0001", "Casual", { score = 50, modeStats = { abilityUses = 9 } }),
			{}
		)
		Expect.equal(profile.Challenges.Daily.Progress[daily.id], 9)
		Expect.equal(profile.Challenges.Weekly.Progress[weekly.id], 9)
		-- The same match never applies twice.
		Expect.deepEqual(
			apply("m-ab-0001", "Casual", { score = 50, modeStats = { abilityUses = 9 } }),
			{}
		)
		Expect.equal(profile.Challenges.Daily.Progress[daily.id], 9)
		-- Reaching 15 completes the daily (clamped at the target); the weekly keeps going.
		local done = apply("m-ab-0002", "Casual", { score = 50, modeStats = { abilityUses = 20 } })
		Expect.deepEqual(done, { daily.id })
		Expect.equal(profile.Challenges.Daily.Progress[daily.id], 15)
		Expect.equal(profile.Challenges.Weekly.Progress[weekly.id], 29)
		-- A claim pays once.
		local config = (require(Shared.Flags.LiveConfig) :: any).default()
		local paid = ChallengeService.claim(profile, 1, daily.id, config, t, pool)
		Expect.truthy(paid.ok, tostring(paid.reason))
		local coins = profile.Wallet.Coins
		Expect.truthy(coins > 0)
		Expect.falsy(ChallengeService.claim(profile, 1, daily.id, config, t + 5, pool).ok)
		Expect.equal(profile.Wallet.Coins, coins)
		-- The Rewards book copy.
		Expect.equal(ChallengeText.label(weekly.id), "Use your monster's ability 60 times")
	end,
}
