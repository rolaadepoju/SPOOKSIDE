--!strict
-- Launch economy scenario (docs/balance/LAUNCH_ECONOMY_PROPOSAL.md): Coins per round and per hour
-- for low-skill, average and winner players, time to a 600-Coin monster and to all six (3,600),
-- the Levels 1-4 (Yard) journey to graduation and the Coins on hand there, the first Hub purchase,
-- the crate-vs-monster save decision at 300, cosmetic affordability and the Robux Coin-pack value
-- at the locked prices in Economy/LaunchCatalogPricing and the prototype Economy/CoinPacks.
--
-- Earn side: the REAL MatchRewards.compute over synthetic 16-player lobbies (MatchModel) plus the
-- REAL Playtime milestones, Daily sequence and challenge class rewards from the Economy configs.
-- Only the player skill, the challenge completion rates and the session length are assumptions
-- (NEEDS TELEMETRY). Weekly challenges, Battle Pass tiers and Premium are left out on purpose, so
-- the hourly figures are conservative.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local AccountProgression = require(Shared.Economy.AccountProgression)
local ChallengeConfig = require(Shared.Economy.ChallengeConfig)
local CoinPacks = require(Shared.Economy.CoinPacks)
local LaunchCatalogPricing = require(Shared.Economy.LaunchCatalogPricing)
local MatchRewards = require(Shared.Match.MatchRewards)
local Progression = require(Shared.Profile.Progression)
local MetaRewardConfig = require(Shared.Economy.MetaRewardConfig)
local FirstOfDay = require(Shared.Meta.FirstOfDay)
local RetentionRewardConfig = require(Shared.Economy.RetentionRewardConfig)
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
	local xps = {}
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
				local reward = MatchRewards.compute(result, entry)
				table.insert(coins, reward.coins)
				table.insert(xps, reward.xp)
				table.insert(placements, entry.placement / size)
			end
		end
	end
	return Stats.summarize(coins), Stats.summarize(placements), Stats.summarize(xps)
end

-- Levels 1-4 in THE YARD: Yard-sized lobbies of other new players, the real MatchRewards over
-- the real account level curve, plus the First Knock welcome. Play until Level 5 (graduation).
-- Rounds, the level milestones up to Level 5 and one day's first-of-the-day bonuses: Daily,
-- Playtime and challenges are left out, so the figures are conservative.
-- Returns the means over many journeys.
local function simulateJourney(profile: any, journeys: number, seed: number, bonus: number)
	local rng = Rng.new(seed)
	local welcome = TutorialRewardConfig.WELCOME :: any
	local monsters = { "werewolf", "witch", "ghost", "skeleton" }
	local attacks = { "pounce", "hex_gust", "phase_glide", "rattle_apart" }
	local needXp = 0
	for level = 1, AccountProgression.GRADUATION_LEVEL - 1 do
		needXp += Progression.xpToNext(level)
	end
	local yardRoundSeconds = Assumptions.PRE_SECONDS
		+ Assumptions.LIVE_SECONDS
		+ Assumptions.POST_SECONDS
		+ Assumptions.BETWEEN_SECONDS.Beginner
	-- Retention on the way (Economy/RetentionRewardConfig): the level milestones up to graduation,
	-- and the first-of-the-day bonuses once (a journey fits in one day).
	local milestoneCoins = 0
	for _, milestone in RetentionRewardConfig.LEVEL_MILESTONES do
		if milestone.level <= AccountProgression.GRADUATION_LEVEL then
			milestoneCoins += milestone.coins
		end
	end
	local firstKeep = RetentionRewardConfig.FIRST_OF_DAY.keep :: any
	local firstTop = RetentionRewardConfig.FIRST_OF_DAY.top :: any
	local roundsList, coinsList, minutesList = {}, {}, {}
	for journey = 1, journeys do
		local xp, coins, rounds = welcome.xp or 0, welcome.coins or 0, 0
		local keepPaid, topPaid = false, false
		while xp < needXp and rounds < 400 do
			rounds += 1
			local size = Rng.int(rng, Assumptions.LOBBY.Beginner[1], Assumptions.LOBBY.Beginner[2])
			local seats = {}
			for i = 1, size do
				local pick = 1 + i % 4
				table.insert(seats, {
					userId = i,
					z = if i == 1
						then profile.z
						else Rng.normal(
							rng,
							Assumptions.BEGINNER_LOBBY_MEAN,
							Assumptions.BEGINNER_LOBBY_SD
						),
					monster = monsters[pick],
					attack = attacks[pick],
				})
			end
			local result = MatchModel.generate(rng, {
				matchId = string.format("lj%s%04d%03d", profile.id, journey, rounds),
				matchType = "Casual",
				beginner = true,
				startedAt = 1000,
				seats = seats :: any,
			})
			for _, entry in result.entries do
				if entry.userId == 1 then
					local reward = MatchRewards.compute(result, entry)
					xp += reward.xp
					coins += reward.coins
					if not keepPaid and entry.participation == "active" then
						keepPaid = true
						xp += firstKeep.xp or 0
						coins += firstKeep.coins or 0
					end
					if
						not topPaid
						and entry.participation == "active"
						and FirstOfDay.isTopFinish(entry, #result.entries)
					then
						topPaid = true
						xp += firstTop.xp or 0
						coins += firstTop.coins or 0
					end
				end
			end
		end
		table.insert(roundsList, rounds)
		table.insert(coinsList, coins + milestoneCoins + bonus)
		table.insert(minutesList, rounds * yardRoundSeconds / 60)
	end
	return {
		rounds = Stats.summarize(roundsList),
		coinsAtGraduation = Stats.summarize(coinsList),
		minutesToGraduation = Stats.summarize(minutesList),
		welcomeCoins = welcome.coins or 0,
		graduationBonus = bonus,
		totalXpNeeded = needXp,
	}
end

-- Cheapest Robux spend (unbounded packs) that buys at least `coins` Coins.
local function bestPackCover(coins: number)
	local packs = CoinPacks.PACKS
	local limit = coins + 8000
	local best: { [number]: { robux: number, picks: { string } } } =
		{ [0] = { robux = 0, picks = {} } }
	for total = 1, limit do
		for _, pack in packs do
			local before = best[math.max(0, total - pack.coins)]
			if before then
				local robux = before.robux + pack.robux
				local current = best[total]
				if current == nil or robux < current.robux then
					local picks = table.clone(before.picks)
					table.insert(picks, pack.id)
					best[total] = { robux = robux, picks = picks }
				end
			end
		end
	end
	local winner = nil
	for total = coins, limit do
		local candidate = best[total]
		if candidate and (winner == nil or candidate.robux < winner.robux) then
			winner = { robux = candidate.robux, picks = candidate.picks, coins = total }
		end
	end
	return winner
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

-- The crate lineup (Economy/LaunchCatalogPricing.CRATE_PRICES): for each crate on sale, what one
-- opening costs in minutes of this profile's play and how many openings one monster is worth. The
-- Monster Trunk is also gated by its pool (CRATE_MONSTER_MIN_POOL), which is content, not economy.
local function crateLineup(
	coinsPerMinute: number,
	coinsPerHour: number,
	monsterCoins: number
): { [string]: any }
	local out: { [string]: any } = {}
	for id, coins in LaunchCatalogPricing.CRATE_PRICES do
		out[id] = {
			coins = coins,
			minutesPerCrate = minutesFor(coins, coinsPerMinute),
			cratesPerHourIfAllIn = round1(coinsPerHour / coins),
			cratesPerMonsterPrice = round1(monsterCoins / coins),
		}
	end
	return out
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

	local monsterCoins = pricing.MONSTER_COINS
	local allSixCoins = monsterCoins * #pricing.COIN_MONSTERS
	local bonus = args.graduationBonus or 0

	local profiles = {}
	for index, profile in PROFILES do
		local coinStats, placementStats, xpStats = simulateRounds(profile, rounds, seed + index)
		local perRound = coinStats.mean :: number
		local extras = sessionExtras(profile, roundsInSession)
		local matchSession = perRound * roundsInSession
		local sessionTotal = matchSession + extras.playtime + extras.daily + extras.challenges
		local coinsPerHour = sessionTotal * 60 / SESSION_MINUTES
		local coinsPerMinute = coinsPerHour / 60

		-- Wall-clock minutes (60-minute daily sessions, Daily / Playtime / challenges included) to
		-- earn Coins from an EMPTY wallet, with and without the First Knock welcome Coins.
		local journey = simulateJourney(profile, args.journeys or 300, seed + 100 + index, bonus)
		local graduationCoins = journey.coinsAtGraduation.mean :: number
		local hubRoundsShort = math.max(0, monsterCoins - graduationCoins) / perRound
		local minutesAfterGraduation =
			minutesFor(math.max(0, monsterCoins - graduationCoins), coinsPerMinute)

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
			xpPerRound = xpStats,
			minutesTo600FromZero = minutesFor(monsterCoins, coinsPerMinute),
			hoursToAllSixFromZero = round1(allSixCoins / coinsPerMinute / 60),
			journey = journey,
			coinsAtGraduation = round1(graduationCoins),
			hubRoundsShortOfFirstMonster = round1(hubRoundsShort),
			minutesAfterGraduationToFirstMonster = minutesAfterGraduation,
			hoursAllSixFromGraduation = round1(
				math.max(0, allSixCoins - graduationCoins) / coinsPerMinute / 60
			),
			cosmetics = cosmetics,
			-- The Curio Trunk (the first crate, 300): kept as `crate` for the earlier report.
			crate = {
				coins = pricing.CRATE_COINS,
				minutesPerCrate = minutesFor(pricing.CRATE_COINS, coinsPerMinute),
				cratesPerHourIfAllIn = round1(coinsPerHour / pricing.CRATE_COINS),
				-- The save decision: opening one crate first delays the monster by this long, and a
				-- crate is half a monster, so a monster is two crates of saving.
				monsterDelayIfOneCrateFirstMinutes = minutesFor(
					pricing.CRATE_COINS,
					coinsPerMinute
				),
				cratesPerMonsterPrice = monsterCoins / pricing.CRATE_COINS,
			},
			-- The lineup: each crate's own price (Curio 300, Monster 350, Parcel 200).
			crates = crateLineup(coinsPerMinute, coinsPerHour, monsterCoins),
		}
	end

	-- Robux -> Coins pack value (prototype packs, Economy/CoinPacks).
	local packs = {}
	local avg = profiles.average
	for _, pack in CoinPacks.PACKS do
		table.insert(packs, {
			id = pack.id,
			robux = pack.robux,
			coins = pack.coins,
			coinsPerRobux = round1(pack.coins / pack.robux * 100) / 100,
			robuxPerMonster = round1(monsterCoins / (pack.coins / pack.robux)),
			-- Minutes of average play the pack is worth.
			equivalentMinutes = round1(pack.coins / (avg.coinsPerHour / 60)),
			-- One pack type, repeated, to buy all six Coin monsters.
			robuxForAllSixSamePack = math.ceil(allSixCoins / pack.coins) * pack.robux,
		})
	end
	local bestCover = bestPackCover(allSixCoins)

	-- Three spending policies for the average player, to show SAVE vs BUY vs OPEN is a real choice.
	-- Deterministic: the wallet grows at the mean hourly rate and a policy spends greedily.
	local cosmeticOrder = { "Title", "ProfileBadge", "Banner", "Emote", "AnimationCosmetic" }
	local function policy(kind: string, hours: number)
		local wallet = welcome + avg.coinsPerHour * hours
		local monsters, owned, crates = 0, 0, 0
		if kind == "collector" then
			while monsters < #pricing.COIN_MONSTERS and wallet >= monsterCoins do
				wallet -= monsterCoins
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
		monsterCoins = monsterCoins,
		allSixCoins = allSixCoins,
		graduationBonus = bonus,
		bestPackCoverForAllSix = bestCover,
		cosmeticCoins = pricing.COSMETIC_COINS,
		crateCoins = pricing.CRATE_COINS, -- the Curio Trunk (the policies below spend leftovers on it)
		cratePrices = pricing.CRATE_PRICES,
		crateMonsterMinPool = pricing.CRATE_MONSTER_MIN_POOL,
		packs = packs,
		policies = policies,
	}
end

return table.freeze(LaunchEconomy)
