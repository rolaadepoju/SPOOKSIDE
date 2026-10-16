--!strict
-- Launch economy scenario (docs/balance/LAUNCH_ECONOMY_PROPOSAL.md): Coins per round and per hour
-- for low-skill, average and winner players, time to the first Coin monster and to all six,
-- cosmetic affordability, crate frequency and the Robux -> Coins pack curve at the PROPOSED
-- prices in Economy/LaunchCatalogPricing.
--
-- Earn side: the REAL MatchRewards.compute over synthetic 16-player lobbies (MatchModel) plus the
-- REAL Playtime milestones, Daily sequence and challenge class rewards from the Economy configs.
-- Only the player skill, the challenge completion rates and the session length are assumptions
-- (NEEDS TELEMETRY). Weekly challenges, Battle Pass tiers and Premium are left out on purpose, so
-- the hourly figures are conservative.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local ChallengeConfig = require(Shared.Economy.ChallengeConfig)
local LaunchCatalogPricing = require(Shared.Economy.LaunchCatalogPricing)
local MatchRewards = require(Shared.Match.MatchRewards)
local MetaRewardConfig = require(Shared.Economy.MetaRewardConfig)
local TutorialRewardConfig = require(Shared.Economy.TutorialRewardConfig)
local Assumptions = require(script.Parent.Assumptions)
local MatchModel = require(script.Parent.MatchModel)
local Rng = require(script.Parent.Rng)
local Stats = require(script.Parent.Stats)

local LaunchEconomy = {}

-- Player profiles. z is the focal player's latent skill (opponents are N(0, 1)); the completion
-- rates for easy / normal / hard daily challenges come from the existing archetype results
-- (new/beginner, regular, high skill in docs/balance/BALANCE_REPORT.md).
local PROFILES = {
	{ id = "low", label = "Low-skill", z = -1.0, challenge = { 0.75, 0.41, 0.07 } },
	{ id = "average", label = "Average", z = 0, challenge = { 0.93, 0.91, 0.47 } },
	{ id = "winner", label = "Winner", z = 1.3, challenge = { 0.83, 1.0, 0.89 } },
}

-- A normal day's session, wall-clock minutes (queue and intermission time included). ASSUMPTION.
local DEFAULT_SESSION_MINUTES = 60

local function dailyAverageCoins(): number
	local sum = 0
	for _, reward in MetaRewardConfig.DAILY_SEQUENCE do
		sum += (reward :: any).coins or 0
	end
	return sum / #MetaRewardConfig.DAILY_SEQUENCE
end

local function round1(x: number): number
	return math.floor(x * 10 + 0.5) / 10
end

local function roundSeconds(): number
	return Assumptions.LIVE_SECONDS
		+ Assumptions.PRE_SECONDS
		+ Assumptions.POST_SECONDS
		+ Assumptions.BETWEEN_SECONDS.Casual
end

-- Coins per round for one profile over many synthetic Casual lobbies.
local function simulateRounds(profile: any, rounds: number, seed: number)
	local rng = Rng.new(seed)
	local monsters = { "werewolf", "witch", "ghost", "skeleton" }
	local attacks = { "pounce", "hex_gust", "phase_glide", "rattle_apart" }
	local coins, placements = {}, {}
	for index = 1, rounds do
		local size = Rng.int(rng, Assumptions.LOBBY.Casual[1], Assumptions.LOBBY.Casual[2])
		local seats = {}
		for i = 1, size do
			local pick = 1 + i % 4
			table.insert(seats, {
				userId = i,
				z = if i == 1 then profile.z else Rng.normal(rng),
				monster = monsters[pick],
				attack = attacks[pick],
			})
		end
		local result = MatchModel.generate(rng, {
			matchId = string.format("le%s%06d", profile.id, index),
			matchType = "Casual",
			beginner = false,
			startedAt = 1000,
			seats = seats :: any,
		})
		for _, entry in result.entries do
			if entry.userId == 1 then
				table.insert(coins, MatchRewards.compute(result, entry).coins)
				table.insert(placements, entry.placement / size)
			end
		end
	end
	return Stats.summarize(coins), Stats.summarize(placements)
end

-- Extra Coins in one session from Playtime milestones, the Daily claim and daily challenges.
local function sessionExtras(profile: any, roundsInSession: number)
	local activeSeconds = roundsInSession * math.min(Assumptions.LIVE_SECONDS, 600)
	local playtime = 0
	for _, milestone in MetaRewardConfig.PLAYTIME_MILESTONES do
		if activeSeconds >= milestone.seconds then
			playtime += (milestone.rewards :: any).coins or 0
		end
	end
	local classes = ChallengeConfig.CLASSES
	local challenge = classes.easyDaily.rewards.coins * profile.challenge[1]
		+ classes.normalDaily.rewards.coins * profile.challenge[2]
		+ classes.hardDaily.rewards.coins * profile.challenge[3]
	return { playtime = playtime, daily = dailyAverageCoins(), challenges = challenge }
end

local function minutesFor(coins: number, coinsPerMinute: number): number
	return round1(coins / coinsPerMinute)
end

function LaunchEconomy.run(args: { [string]: any })
	local rounds = args.rounds or 1500
	local SESSION_MINUTES = args.sessionMinutes or DEFAULT_SESSION_MINUTES
	local seed = args.seed or 11
	local pricing = LaunchCatalogPricing
	local welcome = (TutorialRewardConfig.WELCOME :: any).coins or 0
	local perRoundSeconds = roundSeconds()
	local roundsPerHour = 3600 / perRoundSeconds
	local roundsInSession = roundsPerHour * SESSION_MINUTES / 60

	local ladderCumulative, running = {}, 0
	for _, price in pricing.MONSTER_LADDER do
		running += price
		table.insert(ladderCumulative, running)
	end

	local profiles = {}
	for index, profile in PROFILES do
		local coinStats, placementStats = simulateRounds(profile, rounds, seed + index)
		local perRound = coinStats.mean :: number
		local extras = sessionExtras(profile, roundsInSession)
		local matchSession = perRound * roundsInSession
		local sessionTotal = matchSession + extras.playtime + extras.daily + extras.challenges
		local coinsPerHour = sessionTotal * 60 / SESSION_MINUTES
		local coinsPerMinute = coinsPerHour / 60

		-- Minutes of play (wall clock, 60-minute daily sessions) to own the n-th Coin monster.
		-- The First Knock welcome Coins are part of the opening wallet.
		local monsterMinutes, gapMinutes = {}, {}
		for n, cumulative in ladderCumulative do
			local need = math.max(0, cumulative - welcome)
			table.insert(monsterMinutes, minutesFor(need, coinsPerMinute))
			table.insert(gapMinutes, minutesFor(pricing.MONSTER_LADDER[n], coinsPerMinute))
		end

		local cosmetics = {}
		for kind, price in pricing.COSMETIC_COINS do
			cosmetics[kind] = { coins = price, minutes = minutesFor(price, coinsPerMinute) }
		end

		profiles[profile.id] = {
			label = profile.label,
			skillZ = profile.z,
			coinsPerRound = coinStats,
			meanPlacementFraction = placementStats.mean,
			matchCoinsPerHour = round1(perRound * roundsPerHour),
			extrasPerSession = extras,
			coinsPerHour = round1(coinsPerHour),
			minutesToMonster = monsterMinutes, -- cumulative, 1st..6th
			minutesPerMonster = gapMinutes, -- each one on its own, from an empty wallet
			minutesToFirstCoinMonster = monsterMinutes[1],
			minutesToAllSix = monsterMinutes[#monsterMinutes],
			hoursToAllSix = round1(monsterMinutes[#monsterMinutes] / 60),
			cosmetics = cosmetics,
			crate = {
				coins = pricing.CRATE_COINS,
				minutesPerCrate = minutesFor(pricing.CRATE_COINS, coinsPerMinute),
				cratesPerHourIfAllIn = round1(coinsPerHour / pricing.CRATE_COINS),
			},
		}
	end

	-- Robux -> Coins pack curve.
	local packs = {}
	local avg = profiles.average
	for _, pack in pricing.COIN_PACKS do
		local total = math.floor(pack.baseCoins * (1 + pack.bonusPct / 100) + 0.5)
		table.insert(packs, {
			id = pack.id,
			robux = pack.robux,
			baseCoins = pack.baseCoins,
			bonusPct = pack.bonusPct,
			totalCoins = total,
			coinsPerRobux = round1(total / pack.robux),
			-- Minutes of average play the pack is worth.
			equivalentMinutes = round1(total / (avg.coinsPerHour / 60)),
			-- Packs needed (of this size, repeated) to buy all six Coin monsters.
			robuxForAllSix = math.ceil(ladderCumulative[#ladderCumulative] / total) * pack.robux,
		})
	end

	-- Three spending policies for the average player, to show SAVE vs BUY vs OPEN is a real choice.
	-- Deterministic: the wallet grows at the mean hourly rate and a policy spends greedily.
	local cosmeticOrder = { "Title", "ProfileBadge", "Banner", "Emote", "AnimationCosmetic" }
	local function policy(kind: string, hours: number)
		local wallet = welcome + avg.coinsPerHour * hours
		local monsters, owned, crates = 0, 0, 0
		if kind == "collector" then
			while
				monsters < #pricing.MONSTER_LADDER
				and wallet >= pricing.MONSTER_LADDER[monsters + 1]
			do
				wallet -= pricing.MONSTER_LADDER[monsters + 1]
				monsters += 1
			end
		elseif kind == "stylist" then
			for _, name in cosmeticOrder do
				local price = pricing.COSMETIC_COINS[name]
				if wallet >= price then
					wallet -= price
					owned += 1
				end
			end
		end
		crates = math.floor(wallet / pricing.CRATE_COINS) -- leftovers go to crates
		return { coinMonsters = monsters, cosmeticsBought = owned, cratesOpened = crates }
	end
	local policies = {}
	for _, hours in { 2, 5, 10, 20 } do
		policies[tostring(hours)] = {
			collector = policy("collector", hours),
			stylist = policy("stylist", hours),
			gambler = policy("gambler", hours),
		}
	end

	return {
		assumptions = {
			roundSeconds = perRoundSeconds,
			roundsPerHour = round1(roundsPerHour),
			sessionMinutes = SESSION_MINUTES,
			welcomeCoins = welcome,
			simulatedRounds = rounds,
			note = "Weekly challenges, Battle Pass Free-track Coins and Premium are excluded; skill and challenge completion are NEEDS TELEMETRY.",
		},
		profiles = profiles,
		ladder = pricing.MONSTER_LADDER,
		ladderCumulative = ladderCumulative,
		cosmeticCoins = pricing.COSMETIC_COINS,
		crateCoins = pricing.CRATE_COINS,
		packs = packs,
		policies = policies,
	}
end

return table.freeze(LaunchEconomy)
