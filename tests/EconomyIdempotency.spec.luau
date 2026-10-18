--!strict
-- Duplicate-delivery audit for every economy path (docs/architecture/ECONOMY.md §12): each
-- real-world event pays once, however often it is replayed. "Economic state" below is everything
-- that is worth something: Coins, XP, levels, Mastery, Battle Pass XP and tiers, RP, owned items,
-- playtime seconds and challenge progress.
--
-- Two servers writing the same profile are prevented by the session lock (tests/Persistence and
-- tests/PersistenceModel); these specs cover replays reaching the ONE owner.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Server = game:GetService("ServerScriptService").Server
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)
local Fixtures = require(script.Parent.Fixtures)

local BattlePass = require(Shared.Seasons.BattlePass)
local ChallengeService = require(Shared.Challenges.ChallengeService)
local DailyRewards = require(Shared.Meta.DailyRewards)
local GroupRewards = require(Shared.Entitlements.GroupRewards)
local LiveConfig = require(Shared.Flags.LiveConfig)
local MatchResult = require(Shared.Match.MatchResult)
local MatchSettlement = require(Shared.Profile.MatchSettlement)
local MonsterMastery = require(Shared.Meta.MonsterMastery)
local PassBuilder = require(Shared.Seasons.PassBuilder)
local PlaytimeRewards = require(Shared.Meta.PlaytimeRewards)
local PostMatch = require(Server.Platform.PostMatch)
local PremiumRewards = require(Shared.Entitlements.PremiumRewards)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local PromoRewards = require(Shared.Entitlements.PromoRewards)
local PurchaseEntitlements = require(Server.Platform.PurchaseEntitlements)
local SettlementRelay = require(Server.Profile.SettlementRelay)

local DAY = 86400
local NOW = 20398 * DAY + 3600
local PLAYER = { level = 12, graduated = true }
local CONFIG = LiveConfig.resolve({
	dailyRewards = true,
	playtimeRewards = true,
	challenges = true,
	battlePass = true,
	premiumRewards = true,
	groupRewards = true,
	promoRewards = true,
}, { ["group.rolaworksGroupId"] = 77 }, nil)
local PASS = PassBuilder.build("BP_IDEM", "S1", nil)

-- Everything of value on a profile, flattened so two snapshots compare with deepEqual.
local function worth(profile: any): { [string]: any }
	local mastery = {}
	for monster, track in profile.MonsterMastery do
		mastery[monster] = track.XP
	end
	local function count(set: { [string]: boolean }): number
		local n = 0
		for _ in set do
			n += 1
		end
		return n
	end
	local progress = {}
	for id, value in profile.Challenges.Daily.Progress do
		progress["d:" .. id] = value
	end
	for id, value in profile.Challenges.Weekly.Progress do
		progress["w:" .. id] = value
	end
	return {
		coins = profile.Wallet.Coins,
		xp = profile.Progression.LifetimeXP,
		level = profile.Progression.Level,
		mastery = mastery,
		pass = profile.BattlePass.XP,
		passFree = count(profile.BattlePass.ClaimedFree),
		passPremium = profile.BattlePass.Premium,
		placements = profile.Ranked.PlacementsPlayed,
		mmr = profile.Ranked.MMR,
		attacks = count(profile.Inventory.Attacks),
		cosmetics = count(profile.Inventory.Cosmetics),
		playtime = profile.PlaytimeRewards.Seconds,
		progress = progress,
		matches = profile.CareerStats.Matches,
		history = #profile.MatchHistory,
	}
end

local function lobby(matchType: string, id: string)
	local entries = { Fixtures.entry(1, { grabs = 2, steals = 2, possession = 40, score = 40 }) }
	for userId = 2, 12 do
		table.insert(
			entries,
			Fixtures.entry(userId, { grabs = 1, possession = 12 - userId, score = 12 - userId })
		)
	end
	return MatchResult.freeze(Fixtures.result(matchType, entries, {
		matchId = id,
		startedAt = NOW - 240,
		endedAt = NOW,
	}))
end

local RANKED = { mmrByUser = {} }

return {
	["a duplicated settlement pays once (Casual and Ranked)"] = function()
		for _, matchType in { "Casual", "Ranked" } do
			local profile = ProfileSchema.default()
			local result = lobby(matchType, "m-idem-" .. matchType)
			MatchSettlement.settle(profile, result, 1, PLAYER, RANKED, NOW, { pass = PASS })
			local once = worth(profile)
			Expect.truthy(once.coins > 0 and once.xp > 0 and once.pass > 0)
			for attempt = 1, 3 do
				local again = MatchSettlement.settle(
					profile,
					result,
					1,
					PLAYER,
					RANKED,
					NOW + attempt,
					{ pass = PASS }
				)
				Expect.truthy(again.alreadySettled)
			end
			Expect.deepEqual(worth(profile), once)
		end
	end,

	["a duplicated post-match step pays challenges, playtime, milestones and boards once"] = function()
		local hub = Fakes.platform({
			env = {
				milestones = {
					{
						id = "first_match",
						metric = "career.Matches",
						threshold = 1,
						rewards = { coins = 30 },
					},
				},
			},
		})
		local profile = hub.join(1)
		local result = lobby("Casual", "m-idem-post")
		local summary = MatchSettlement.settle(profile, result, 1, PLAYER, nil, NOW)
		local first = PostMatch.apply(hub.server, result, 1, summary.grants)
		Expect.deepEqual(first.milestones, { "first_match" })
		Expect.truthy(first.playtimeSeconds > 0)
		local once = worth(profile)
		local writes = first.leaderboardWrites
		for _ = 1, 3 do
			local again = PostMatch.apply(hub.server, result, 1, summary.grants)
			Expect.deepEqual(again.milestones, {})
			Expect.equal(again.playtimeSeconds, 0)
			Expect.equal(again.leaderboardWrites, 0)
			Expect.deepEqual(again.challengesCompleted, {})
		end
		Expect.deepEqual(worth(profile), once)
		Expect.truthy(writes > 0)
	end,

	["a settlement relayed after a local settlement, or relayed twice, pays once"] = function()
		local handler = SettlementRelay.handler({
			pass = function()
				return PASS
			end,
			after = function() end,
			now = function()
				return NOW
			end,
		})
		local result = lobby("Ranked", "m-idem-relay")
		local body = SettlementRelay.encode(result, PLAYER, RANKED, NOW)
		-- Relayed twice to the owner.
		local relayed = ProfileSchema.default()
		handler(relayed, body, 1)
		local once = worth(relayed)
		handler(relayed, body, 1)
		Expect.deepEqual(worth(relayed), once)
		-- Settled locally, then the same result arrives through the inbox (reconnect race).
		local local_ = ProfileSchema.default()
		MatchSettlement.settle(local_, result, 1, PLAYER, RANKED, NOW, { pass = PASS })
		local settled = worth(local_)
		handler(local_, body, 1)
		Expect.deepEqual(worth(local_), settled)
		Expect.deepEqual(settled, once, "both paths pay the same")
	end,

	["every claim pays once however often it is sent"] = function()
		local profile = ProfileSchema.default()
		-- Earn something to claim first.
		local result = lobby("Casual", "m-idem-claims")
		local summary =
			MatchSettlement.settle(profile, result, 1, PLAYER, nil, NOW, { pass = PASS })
		ChallengeService.applyMatch(profile, 1, result, summary.grants, NOW)
		PlaytimeRewards.roll(profile, NOW)
		profile.PlaytimeRewards.Seconds = PlaytimeRewards.MILESTONES[1].seconds
		profile.BattlePass.XP = PassBuilder.xpFor(5)
		profile.MonsterMastery.werewolf =
			{ XP = MonsterMastery.LEVEL_XP[1], Level = 2, Claimed = {} }
		local campaigns = {
			{
				key = "promo:IdemTest",
				source = "code",
				rewards = { coins = 40 },
				code = "IDEMTEST",
			},
		}
		local member = { premium = true, verifiedAt = NOW }
		local group = { groupId = 77, member = true, rank = 1, verifiedAt = NOW }
		local facts = { level = 12, groupMember = true }
		local claims: { [string]: () -> any } = {
			daily = function()
				return DailyRewards.claim(profile, CONFIG, NOW)
			end,
			playtime = function()
				return PlaytimeRewards.claim(profile, PlaytimeRewards.MILESTONES[1].id, CONFIG, NOW)
			end,
			premiumMonthly = function()
				return PremiumRewards.claim(profile, "monthly", member, CONFIG, NOW)
			end,
			premiumWelcome = function()
				return PremiumRewards.claim(profile, "welcome", member, CONFIG, NOW)
			end,
			group = function()
				return GroupRewards.claim(profile, "founding", group, CONFIG, NOW)
			end,
			promo = function()
				return PromoRewards.redeem(profile, "idemtest", facts, CONFIG, NOW, campaigns)
			end,
			battlePass = function()
				return BattlePass.claim(profile, PASS, 5, "free", CONFIG, NOW)
			end,
			mastery = function()
				return MonsterMastery.claimMilestone(profile, "werewolf", 2, { coins = 20 }, NOW)
			end,
		}
		for _, view in ChallengeService.view(profile, 1, NOW) do
			if view.complete then
				claims["challenge:" .. view.id] = function()
					return ChallengeService.claim(profile, 1, view.id, CONFIG, NOW, nil, PASS)
				end
			end
		end
		for name, run in claims do
			local first = run()
			Expect.truthy(first.ok, name .. " first claim")
			local after = worth(profile)
			for _ = 1, 5 do
				local again = run()
				Expect.falsy(again.ok, name .. " replay")
			end
			Expect.deepEqual(worth(profile), after, name .. " paid twice")
		end
	end,

	["a re-delivered purchase receipt grants once"] = function()
		local hub = Fakes.platform()
		local profile = hub.join(5)
		local env = {
			products = {
				[101] = { kind = "battlePassPremium" },
				[102] = { kind = "cosmetics", cosmetics = { "banner_idem" } },
			},
			currentPass = PASS,
			isCosmetic = function(id: string)
				return id == "banner_idem"
			end,
		}
		for _, productId in { 101, 102 } do
			local receipt =
				{ PlayerId = 5, ProductId = productId, PurchaseId = "rcpt-" .. productId }
			Expect.equal((PurchaseEntitlements.process(hub.ctx, env :: any, receipt)), "granted")
			local after = worth(profile)
			for _ = 1, 3 do
				Expect.equal(
					(PurchaseEntitlements.process(hub.ctx, env :: any, receipt)),
					"granted"
				)
			end
			Expect.deepEqual(worth(profile), after)
		end
		Expect.truthy(profile.BattlePass.Premium)
		Expect.truthy(profile.Inventory.Cosmetics.banner_idem)
		-- No product kind can carry Coins, XP or an attack.
		Expect.truthy(
			#PurchaseEntitlements.validate(
					{ [103] = { kind = "coins" } :: any },
					env.isCosmetic
				) > 0
		)
	end,

	["a retried challenge application and a period roll never double-count"] = function()
		local profile = ProfileSchema.default()
		local result = lobby("Casual", "m-idem-chal")
		local summary = MatchSettlement.settle(profile, result, 1, PLAYER, nil, NOW)
		ChallengeService.applyMatch(profile, 1, result, summary.grants, NOW)
		local once = worth(profile)
		ChallengeService.applyMatch(profile, 1, result, summary.grants, NOW + 10)
		ChallengeService.roll(profile, NOW + 20)
		Expect.deepEqual(worth(profile), once)
	end,
}
