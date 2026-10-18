--!strict
-- Economy invariants (docs/architecture/ECONOMY.md §13). These hold for ANY tuning that may
-- ship: they bound shapes and ranges, not the current baseline numbers, so retuning a value never
-- needs a spec change unless it breaks a product rule.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)
local Fixtures = require(script.Parent.Fixtures)

local AccountProgression = require(Shared.Economy.AccountProgression)
local AttackCatalog = require(Shared.Catalog.AttackCatalog)
local AttackEconomy = require(Shared.Economy.AttackEconomy)
local AttackUnlocks = require(Shared.Meta.AttackUnlocks)
local BattlePass = require(Shared.Seasons.BattlePass)
local ChallengeCatalog = require(Shared.Challenges.ChallengeCatalog)
local ChallengeConfig = require(Shared.Economy.ChallengeConfig)
local CoinSpend = require(Shared.Meta.CoinSpend)
local DailyRewards = require(Shared.Meta.DailyRewards)
local EconomyConfig = require(Shared.Economy.EconomyConfig)
local Eligibility = require(Shared.Match.Eligibility)
local GroupRewards = require(Shared.Entitlements.GroupRewards)
local MatchResult = require(Shared.Match.MatchResult)
local MatchRewardConfig = require(Shared.Economy.MatchRewardConfig)
local MatchRewards = require(Shared.Match.MatchRewards)
local MatchSettlement = require(Shared.Profile.MatchSettlement)
local MetaRewardConfig = require(Shared.Economy.MetaRewardConfig)
local PassBuilder = require(Shared.Seasons.PassBuilder)
local PassConfig = require(Shared.Economy.PassConfig)
local PlaytimeRewards = require(Shared.Meta.PlaytimeRewards)
local PremiumRewards = require(Shared.Entitlements.PremiumRewards)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local Progression = require(Shared.Profile.Progression)
local RewardClaim = require(Shared.Entitlements.RewardClaim)
local RewardLedger = require(Shared.Profile.RewardLedger)

local PLAYER = { level = 12, graduated = true }

-- A fully engaged entry: two grabs, a steal and some possession.
local ENGAGED = { grabs = 2, steals = 1, possession = 10, score = 10 }

local function result(matchType: string, entries: { MatchResult.Entry }, id: string?)
	return MatchResult.freeze(
		Fixtures.result(matchType, entries, { matchId = id or "m-econ-0001" })
	)
end

local function lobby(matchType: string, focal: { [string]: any }?, id: string?)
	local entries = { Fixtures.entry(1, focal or ENGAGED) }
	for userId = 2, 16 do
		table.insert(
			entries,
			Fixtures.entry(userId, { grabs = 2, steals = 1, possession = 30 - userId })
		)
	end
	return result(matchType, entries, id)
end

-- An attack fixture on the early band (nothing is added to the real catalog).
local EARLY = AttackEconomy.BANDS.early
local FIXTURE = {
	id = "fixture_alt",
	displayName = "Fixture",
	description = "",
	monster = "werewolf",
	behavior = "Pounce",
	tunables = {},
	carrier = "normal",
	unlock = { kind = "earned", mastery = EARLY.mastery, coins = EARLY.coins },
	trial = true,
	status = "live",
}
local function lookup(id: string): any
	return if id == FIXTURE.id then FIXTURE else AttackCatalog.get(id)
end

local function masteryFor(level: number): number
	return if level <= 1 then 0 else require(Shared.Economy.MasteryConfig).LEVEL_XP[level - 1]
end

return {
	["the production economy validates and every value has a tuning status"] = function()
		Expect.deepEqual(EconomyConfig.validate(), {})
		Expect.truthy(#EconomyConfig.VERSION > 0)
	end,

	["Level 5 graduation and Level 10 Ranked stay locked"] = function()
		Expect.equal(AccountProgression.GRADUATION_LEVEL, 5)
		Expect.equal(AccountProgression.RANKED_LEVEL, 10)
		Expect.equal(Eligibility.BEGINNER_MAX_LEVEL, 4)
	end,

	["Level 5 and Level 10 sit inside their playtest target ranges"] = function()
		-- From match XP alone (~75 per genuine Beginner match, ~85 later, from the simulations);
		-- Daily and challenge XP make the real path shorter (tools/balance: Level 5 in ~9-14
		-- matches, Level 10 in ~40-55). The ranges keep Beginner neither disposable nor a grind.
		local toFive = Progression.totalXpFor(5)
		Expect.truthy(toFive / 75 >= 8 and toFive / 75 <= 25, "Level 5 within 8-25 matches")
		local toTen = Progression.totalXpFor(10)
		Expect.truthy(toTen / 85 >= 35 and toTen / 85 <= 90, "Level 10 within 35-90 matches")
	end,

	["Custom matches pay nothing anywhere"] = function()
		local custom = lobby("Custom", nil, "m-econ-custom")
		local profile = ProfileSchema.default()
		local summary = MatchSettlement.settle(profile, custom, 1, PLAYER, nil, 0)
		Expect.falsy(summary.grants.official)
		Expect.equal(profile.Progression.LifetimeXP, 0)
		Expect.equal(profile.Wallet.Coins, 0)
		local entry = MatchResult.entryFor(custom, 1) :: any
		Expect.equal(PlaytimeRewards.creditMatch(profile, custom, entry, summary.grants, 0), 0)
	end,

	["AFK earns nothing and a token action earns at most the engagement floor"] = function()
		local afk =
			lobby("Casual", { participation = "passive", participated = false }, "m-econ-afk1")
		local profile = ProfileSchema.default()
		MatchSettlement.settle(profile, afk, 1, PLAYER, nil, 0)
		Expect.equal(profile.Progression.LifetimeXP + profile.Wallet.Coins, 0)

		local token = MatchRewards.compute(
			lobby("Casual", { grabs = 1 }),
			Fixtures.entry(1, { grabs = 1, placement = 16 }) :: any
		)
		local engaged = MatchRewards.compute(
			lobby("Casual"),
			Fixtures.entry(1, { grabs = 2, steals = 1, placement = 16 }) :: any
		)
		local e = MatchRewardConfig.ENGAGEMENT
		Expect.truthy(token.engagement <= e.FLOOR + (1 - e.FLOOR) / e.FULL + 1e-9)
		Expect.truthy(token.xp <= 0.6 * engaged.xp, "token play earns well under genuine play")
	end,

	["late joiners earn in proportion to the time they played"] = function()
		local full = MatchRewards.compute(lobby("Casual"), Fixtures.entry(1, ENGAGED) :: any)
		local lateEntry = table.clone(ENGAGED) :: { [string]: any }
		lateEntry.playedSeconds = 96 -- 40% of the 240 s fixture match
		local late = MatchRewards.compute(lobby("Casual"), Fixtures.entry(1, lateEntry) :: any)
		Expect.truthy(math.abs(late.timeFactor - 0.4) < 1e-9)
		Expect.truthy(late.baseXp <= math.ceil(full.baseXp * 0.4))
	end,

	["match rewards are bounded and never negative"] = function()
		local cfg = MatchRewardConfig
		local maxXp = math.floor(
			(cfg.BASE_XP + cfg.PLACEMENT_XP[1] + cfg.OBJECTIVE_XP_CAP) * cfg.RANKED_XP_MULT
		)
		local maxCoins = cfg.ROUND_COMPLETE_COINS
			+ cfg.BASE_COINS
			+ cfg.WIN_BONUS_COINS
			+ cfg.PLACEMENT_COINS[1]
			+ math.floor(cfg.OBJECTIVE_XP_CAP * cfg.OBJECTIVE_COINS_PER_XP)
		for _, matchType in { "Casual", "Ranked" } do
			for place = 1, 16 do
				local entry = Fixtures.entry(1, {
					placement = place,
					possession = 9999,
					steals = 999,
					forcedDrops = 999,
					recoveries = 999,
					grabs = 999,
					chargedThrows = 999,
					modeStats = { impacts = 999 },
				})
				local b = MatchRewards.compute(lobby(matchType), entry :: any)
				Expect.truthy(b.xp >= 0 and b.xp <= maxXp, "xp bound")
				Expect.truthy(b.coins >= 0 and b.coins <= maxCoins, "coin bound")
				Expect.truthy(b.engagement <= 1 and b.timeFactor <= 1)
			end
		end
	end,

	["the completion floor is skill-blind, time-scaled, and an idle player never reaches it"] = function()
		local cfg = MatchRewardConfig
		local function at(place: number, stats: { [string]: any })
			local entry = table.clone(stats) :: { [string]: any }
			entry.placement = place
			return MatchRewards.compute(lobby("Casual"), Fixtures.entry(1, entry) :: any)
		end
		-- The same floor for a winner and a last place: it never follows performance.
		local first = at(1, ENGAGED)
		local last = at(16, { grabs = 1 })
		Expect.equal(first.roundCompleteCoins, cfg.ROUND_COMPLETE_COINS)
		Expect.equal(last.roundCompleteCoins, cfg.ROUND_COMPLETE_COINS)
		Expect.equal(first.winCoins, cfg.WIN_BONUS_COINS)
		Expect.equal(last.winCoins, 0)
		Expect.truthy(
			last.coins >= cfg.ROUND_COMPLETE_COINS,
			"a genuine last place still banks the floor"
		)
		-- A late joiner earns the floor in proportion to the time played.
		local lateEntry = table.clone(ENGAGED) :: { [string]: any }
		lateEntry.playedSeconds = 96
		local late = MatchRewards.compute(lobby("Casual"), Fixtures.entry(1, lateEntry) :: any)
		Expect.equal(late.roundCompleteCoins, math.floor(cfg.ROUND_COMPLETE_COINS * 0.4 + 0.5))
		-- A passive (idle) entry is refused by Eligibility before any reward is computed.
		local idle = Fixtures.entry(1, { participation = "passive", placement = 1 }) :: any
		local grants = Eligibility.evaluate(lobby("Casual"), idle, { level = 5, graduated = true })
		Expect.falsy(grants.coins)
		Expect.falsy(grants.xp)
	end,

	["winning pays clearly more, but never many times a genuine last place"] = function()
		local function at(place: number, stats: { [string]: any })
			local entry = table.clone(stats) :: { [string]: any }
			entry.placement = place
			return MatchRewards.compute(lobby("Casual"), Fixtures.entry(1, entry) :: any)
		end
		local first = at(1, { grabs = 2, steals = 3, possession = 45, forcedDrops = 2 })
		local last = at(16, { grabs = 2, steals = 0, possession = 2, forcedDrops = 1 })
		local ratio = first.xp / last.xp
		Expect.truthy(ratio >= 1.5 and ratio <= 4, "winner/last XP ratio " .. ratio)
		Expect.truthy(first.coins / last.coins <= 4)
		-- Placement never rises with a worse finish.
		for place = 2, 16 do
			Expect.truthy(
				MatchRewards.curve(MatchRewardConfig.PLACEMENT_XP, place, 16)
					<= MatchRewards.curve(MatchRewardConfig.PLACEMENT_XP, place - 1, 16)
			)
		end
	end,

	["Premium and Battle Pass ownership never change match rewards or RP"] = function()
		local ranked = lobby("Ranked", nil, "m-econ-ranked")
		local context = { mmrByUser = {} }
		local plain = ProfileSchema.default()
		local premium = ProfileSchema.default()
		premium.BattlePass.Premium = true
		PremiumRewards.claim(
			premium,
			"welcome",
			{ premium = true, verifiedAt = 0 },
			require(Shared.Flags.LiveConfig).resolve({ premiumRewards = true }, nil, nil),
			0
		)
		local coins = premium.Wallet.Coins
		local a = MatchSettlement.settle(plain, ranked, 1, PLAYER, context, 10)
		local b = MatchSettlement.settle(premium, ranked, 1, PLAYER, context, 10)
		Expect.deepEqual(a.rewards, b.rewards)
		Expect.equal(plain.Ranked.MMR, premium.Ranked.MMR)
		Expect.equal((a.ranked :: any).delta, (b.ranked :: any).delta)
		Expect.equal(premium.Wallet.Coins - coins, plain.Wallet.Coins)
	end,

	["paid, Premium, group and promo sources can never grant an attack or a stat"] = function()
		Expect.truthy(#RewardClaim.problems({ attacks = { "pounce" } }, false) > 0)
		for _, field in { "rp", "rpMultiplier", "xpMultiplier", "damage", "cooldown", "speed" } do
			Expect.truthy(#RewardClaim.problems({ [field] = 1 } :: any, true) > 0, field)
		end
		for _, rewards in PremiumRewards.REWARDS :: any do
			Expect.equal(rewards.attacks, nil)
		end
		for _, reward in GroupRewards.REWARDS do
			Expect.equal(reward.rewards.attacks, nil)
		end
		local pass = PassBuilder.build("BP_TEST", "S1", function(tier, track)
			return if track == "premium" and tier == 3 then { attacks = { "pounce" } } else nil
		end)
		Expect.truthy(#BattlePass.validate(pass) > 0, "a pass may never grant an attack")
		Expect.deepEqual(BattlePass.validate(PassBuilder.build("BP_TEST", "S1", nil)), {})
	end,

	["the Premium track pays no Coins while Robux-for-Coins is unresolved"] = function()
		local pass = PassBuilder.build("BP_TEST", "S1", nil)
		for _, tier in pass.tiers do
			Expect.equal(if tier.premium then tier.premium.coins else nil, nil)
		end
		Expect.truthy(PassBuilder.freeCoins(pass) >= 0)
		Expect.equal(#pass.tiers, PassConfig.TIERS)
	end,

	["starter attacks are free; earned attacks sit on a band behind a Mastery gate"] = function()
		for _, def in AttackCatalog.all() do
			Expect.deepEqual(AttackUnlocks.pricingProblems(def), {}, def.id)
		end
		Expect.deepEqual(AttackUnlocks.pricingProblems(FIXTURE :: any), {})
		local cheap = table.clone(FIXTURE) :: any
		cheap.unlock = { kind = "earned", mastery = 1, coins = 10 }
		Expect.truthy(#AttackUnlocks.pricingProblems(cheap) > 0, "no ungated earned attack")
		for _, band in AttackEconomy.BANDS do
			Expect.truthy(band.mastery >= AttackEconomy.MIN_MASTERY and band.coins > 0)
		end
	end,

	["an attack unlock checks Mastery and Coins, charges once and never goes negative"] = function()
		local profile = ProfileSchema.default()
		Expect.equal(AttackUnlocks.unlock(profile, FIXTURE.id, nil, 0, lookup), "masteryTooLow")
		profile.MonsterMastery.werewolf =
			{ XP = masteryFor(EARLY.mastery), Level = 1, Claimed = {} }
		profile.Wallet.Coins = EARLY.coins - 1
		Expect.equal(AttackUnlocks.unlock(profile, FIXTURE.id, nil, 0, lookup), "insufficientCoins")
		Expect.equal(profile.Wallet.Coins, EARLY.coins - 1)
		Expect.falsy(profile.Inventory.Attacks[FIXTURE.id])
		profile.Wallet.Coins = EARLY.coins + 5
		Expect.equal(AttackUnlocks.unlock(profile, FIXTURE.id, nil, 0, lookup), nil)
		Expect.equal(profile.Wallet.Coins, 5)
		Expect.truthy(profile.Inventory.Attacks[FIXTURE.id])
		-- A replay (double click, retried remote) never charges again.
		Expect.equal(AttackUnlocks.unlock(profile, FIXTURE.id, nil, 1, lookup), "alreadyOwned")
		Expect.equal(profile.Wallet.Coins, 5)
		Expect.equal(AttackUnlocks.unlock(profile, "pounce", nil, 1, lookup), "alreadyOwned")
	end,

	["Coin spending refuses bad prices and attacks outside attack unlocks"] = function()
		local profile = ProfileSchema.default()
		profile.Wallet.Coins = 1000
		for _, price in { -1, 0.5, 0 / 0, math.huge, 10 ^ 9 } do
			Expect.equal(CoinSpend.spend(profile, "shop:x", "shop", price, {}, 0), "invalidPrice")
		end
		Expect.equal(
			CoinSpend.spend(profile, "shop:atk", "shop", 10, { attacks = { "pounce" } }, 0),
			"invalidReward"
		)
		Expect.equal(
			CoinSpend.spend(profile, "shop:t1", "shop", 400, { cosmetics = { "title_x" } }, 0),
			nil
		)
		Expect.equal(
			CoinSpend.spend(profile, "shop:t1", "shop", 400, { cosmetics = { "title_x" } }, 1),
			"alreadyOwned"
		)
		Expect.equal(
			CoinSpend.spend(profile, "shop:t2", "shop", 700, { cosmetics = { "title_y" } }, 1),
			"insufficientCoins"
		)
		Expect.equal(profile.Wallet.Coins, 600)
		Expect.truthy(profile.Inventory.Cosmetics.title_x)
		Expect.falsy(profile.Inventory.Cosmetics.title_y)
	end,

	["challenges reward real play, rarely ask for a specific monster, never ask for a win"] = function()
		Expect.deepEqual(ChallengeCatalog.validate(ChallengeCatalog.POOL), {})
		local monsterWeight, otherWeight = 0, 0
		for _, def in ChallengeCatalog.POOL do
			Expect.truthy(def.event ~= "WinMatch", def.id)
			if def.monster then
				Expect.equal(def.class, "easyDaily", "monster challenges only in the easy slot")
				monsterWeight += def.weight
			elseif def.class == "easyDaily" then
				otherWeight += def.weight
			end
		end
		-- At most about one day in four asks for a specific monster.
		Expect.truthy(monsterWeight / (monsterWeight + otherWeight) <= 0.25)
		-- Harder classes never pay less than easier ones.
		local c = ChallengeConfig.CLASSES
		Expect.truthy((c.easyDaily.rewards.coins or 0) <= (c.normalDaily.rewards.coins or 0))
		Expect.truthy((c.normalDaily.rewards.coins or 0) <= (c.hardDaily.rewards.coins or 0))
		Expect.truthy(PassConfig.CHALLENGE_XP.easyDaily <= PassConfig.CHALLENGE_XP.hardDaily)
	end,

	["Daily rewards stay modest next to playing"] = function()
		-- One claim is worth at most ~10 genuine matches of base Coins, and a whole week of
		-- claims stays well under a week of regular play.
		local weekCoins, weekXp = 0, 0
		for _, reward in DailyRewards.SEQUENCE do
			Expect.truthy(
				(reward.coins or 0)
					<= 10
						* (MatchRewardConfig.BASE_COINS + MatchRewardConfig.ROUND_COMPLETE_COINS)
			)
			weekCoins += reward.coins or 0
			weekXp += reward.xp or 0
		end
		Expect.truthy(weekCoins <= 1000)
		Expect.truthy(weekXp <= Progression.xpToNext(5))
	end,

	["Playtime milestones pay less per minute as a day goes on, then stop"] = function()
		local lastRate, lastSeconds = math.huge, 0
		for _, milestone in PlaytimeRewards.MILESTONES do
			local minutes = (milestone.seconds - lastSeconds) / 60
			local value = (milestone.rewards.coins or 0) + (milestone.rewards.xp or 0) / 2
			local rate = value / minutes
			Expect.truthy(rate <= lastRate + 1e-9, milestone.id)
			lastRate, lastSeconds = rate, milestone.seconds
		end
		Expect.truthy(MetaRewardConfig.PLAYTIME_MATCH_CAP <= 900)
	end,

	["a reward key pays exactly once"] = function()
		local profile = ProfileSchema.default()
		Expect.truthy(
			RewardLedger.grant(profile, "group:rolaworks:founding", "group", { coins = 50 }, 0)
		)
		Expect.falsy(
			RewardLedger.grant(profile, "group:rolaworks:founding", "group", { coins = 50 }, 1)
		)
		Expect.equal(profile.Wallet.Coins, 50)
	end,
}
