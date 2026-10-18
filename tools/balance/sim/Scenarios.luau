--!strict
-- The simulation scenarios. Each returns a JSON-ready table; tools/balance/run-balance.mjs writes
-- it under tools/balance/output/ and renders docs/balance/BALANCE_REPORT.md from it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local EconomyConfig = require(Shared.Economy.EconomyConfig)
local PassBuilder = require(Shared.Seasons.PassBuilder)
local PassConfig = require(Shared.Economy.PassConfig)
local DailyRewards = require(Shared.Meta.DailyRewards)
local GroupRewards = require(Shared.Entitlements.GroupRewards)
local MatchRewards = require(Shared.Match.MatchRewards)
local PlaytimeRewards = require(Shared.Meta.PlaytimeRewards)
local PremiumRewards = require(Shared.Entitlements.PremiumRewards)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local Archetypes = require(script.Parent.Archetypes)
local MatchModel = require(script.Parent.MatchModel)
local PlayerSim = require(script.Parent.PlayerSim)
local RankedSim = require(script.Parent.RankedSim)
local Rng = require(script.Parent.Rng)
local LaunchEconomy = require(script.Parent.LaunchEconomy)
local Stats = require(script.Parent.Stats)

local Scenarios = {}

local DAY_MARKS = { 1, 3, 7, 14, 30, 56 }
local HOUR_MARKS = { 1, 2, 5, 10, 25, 50 }
local MILESTONES = {
	"level5",
	"graduated",
	"level10",
	"rankedEligible",
	"attack1",
	"attack2",
	"attack4",
	"passComplete",
}
local SNAPSHOT_FIELDS = {
	"level",
	"lifetimeXp",
	"coinsEarned",
	"coinsBalance",
	"coinsSpent",
	"masteryBest",
	"masteryTotal",
	"passTier",
	"attacks",
	"matches",
	"hours",
	"rating",
}

local function season()
	return PassBuilder.build("BP_SIM", "S1", nil)
end

local function runMany(archetype: any, count: number, days: number, seed: number, sample: boolean?)
	local histories = {}
	local base = Rng.new(seed)
	for index = 1, count do
		local stream = Rng.fork(base, archetype.id .. ":" .. index)
		table.insert(
			histories,
			PlayerSim.run(archetype, {
				seed = Rng.nextU32(stream),
				userId = 1000 + index,
				days = days,
				pass = season(),
				dayMarks = DAY_MARKS,
				hourMarks = HOUR_MARKS,
				sampleMatches = sample,
			})
		)
	end
	return histories
end

local function summarizeHistories(histories: { any }): { [string]: any }
	local n = #histories
	local milestones = {}
	for _, name in MILESTONES do
		local days, matches, minutes = {}, {}, {}
		for _, h in histories do
			local m = h.milestones[name]
			table.insert(days, if m then m.day + 1 else false)
			table.insert(matches, if m then m.matches else false)
			table.insert(minutes, if m then m.minutes else false)
		end
		milestones[name] = {
			day = Stats.summarize(days, n),
			matches = Stats.summarize(matches, n),
			minutes = Stats.summarize(minutes, n),
		}
	end
	local function snapshots(field: string, key: number)
		local out = {}
		for _, field2 in SNAPSHOT_FIELDS do
			local values = {}
			for _, h in histories do
				local snap = h[field][key]
				table.insert(values, if snap then snap[field2] else false)
			end
			out[field2] = Stats.summarize(values, n)
		end
		return out
	end
	local byDay, byHours = {}, {}
	for _, d in DAY_MARKS do
		byDay[tostring(d)] = snapshots("byDay", d)
	end
	for _, hr in HOUR_MARKS do
		byHours[tostring(hr)] = snapshots("byHours", hr)
	end
	local xp, coins, pass = {}, {}, {}
	local weeklyXp, weeklyCoins = {}, {}
	local anomalies, denied, matchTypes = {}, {}, {}
	local passive, played = 0, 0
	local challengeRows: { [string]: { assigned: number, completed: number } } = {}
	for _, h in histories do
		for class, row in h.challenges do
			local into = challengeRows[class] or { assigned = 0, completed = 0 }
			challengeRows[class] = into
			into.assigned += row.assigned
			into.completed += row.completed
		end
		Stats.addInto(xp, h.xpSources)
		Stats.addInto(coins, h.coinSources)
		Stats.addInto(pass, h.passSources)
		for _, w in h.weekly do
			Stats.addInto(weeklyXp, w.xp)
			Stats.addInto(weeklyCoins, w.coins)
		end
		for _, a in h.anomalies do
			table.insert(anomalies, a)
		end
		Stats.addInto(denied, h.denied)
		Stats.addInto(matchTypes, h.matchTypes)
		passive += h.passiveMatches
		played += h.final.matches
	end
	local final = {}
	for _, field2 in SNAPSHOT_FIELDS do
		local values = {}
		for _, h in histories do
			table.insert(values, h.final[field2])
		end
		final[field2] = Stats.summarize(values, n)
	end
	local perHour = {}
	for _, h in histories do
		if h.final.hours > 0 then
			table.insert(perHour, h.final.coinsEarned / h.final.hours)
		end
	end
	local xpPerHour = {}
	for _, h in histories do
		if h.final.hours > 0 then
			table.insert(xpPerHour, h.final.lifetimeXp / h.final.hours)
		end
	end
	local matchXp, matchCoins = {}, {}
	for _, h in histories do
		for _, v in h.matchRewards.xp do
			table.insert(matchXp, v)
		end
		for _, v in h.matchRewards.coins do
			table.insert(matchCoins, v)
		end
	end
	return {
		players = n,
		milestones = milestones,
		byDay = byDay,
		byHours = byHours,
		final = final,
		coinsPerHour = Stats.summarize(perHour),
		xpPerHour = Stats.summarize(xpPerHour),
		xpSources = Stats.shares(xp),
		coinSources = Stats.shares(coins),
		passSources = Stats.shares(pass),
		coinTotals = coins,
		xpTotals = xp,
		anomalies = anomalies,
		denied = denied,
		matchTypes = matchTypes,
		passiveShare = if played > 0 then passive / played else 0,
		challengeCompletion = (function()
			local out = {}
			for class, row in challengeRows do
				out[class] = if row.assigned > 0
					then math.floor(1000 * row.completed / row.assigned) / 10
					else 0
			end
			return out
		end)(),
		matchXp = Stats.summarize(matchXp),
		matchCoins = Stats.summarize(matchCoins),
	}
end

-- Every legitimate archetype, `count` players each, over a season.
function Scenarios.archetypes(args: { [string]: any })
	local out = {}
	local days = args.days or PassConfig.SEASON_DAYS
	local only: { [string]: boolean }? = nil
	if typeof(args.only) == "string" then
		only = {}
		for id in string.gmatch(args.only, "[^,]+") do
			(only :: any)[id] = true
		end
	end
	for _, archetype in Archetypes.LEGIT do
		if only and not only[archetype.id] then
			continue
		end
		out[archetype.id] =
			summarizeHistories(runMany(archetype, args.players or 30, days, args.seed or 1, true))
		out[archetype.id].label = archetype.label
	end
	return out
end

-- Bad-faith archetypes against a legitimate regular playing the same hours.
function Scenarios.abuse(args: { [string]: any })
	local out = {}
	local days = args.days or 14
	for _, archetype in Archetypes.ABUSE do
		out[archetype.id] =
			summarizeHistories(runMany(archetype, args.players or 6, days, args.seed or 1, true))
		out[archetype.id].label = archetype.label
	end
	-- Reference: a legitimate player with the same match volume as the farmers.
	local reference = table.clone(Archetypes.get("regular") :: any)
	reference.id = "reference"
	reference.daysPerWeek = 7
	reference.matches = { 20, 20 }
	out.reference =
		summarizeHistories(runMany(reference, args.players or 6, days, args.seed or 1, true))
	out.reference.label = "Reference: legitimate, same volume"
	return out
end

-- A seeded population over a season: distributions, not averages.
function Scenarios.population(args: { [string]: any })
	local base = Rng.new(args.seed or 7)
	local weights = {}
	for _, entry in Archetypes.POPULATION do
		table.insert(weights, entry.weight)
	end
	local histories = {}
	local byArchetype: { [string]: { any } } = {}
	local count = args.players or 500
	for index = 1, count do
		local stream = Rng.fork(base, "pop:" .. index)
		local entry = Archetypes.POPULATION[Rng.weighted(stream, weights)]
		local archetype = table.clone(Archetypes.get(entry.id) :: any)
		-- Individual variation around the archetype.
		archetype.daysPerWeek = math.clamp(Rng.normal(stream, archetype.daysPerWeek, 1), 0.5, 7)
		archetype.skill = math.clamp(Rng.normal(stream, archetype.skill, 0.15), 0.02, 0.98)
		local h = PlayerSim.run(archetype, {
			seed = Rng.nextU32(stream),
			userId = 5000 + index,
			days = args.days or PassConfig.SEASON_DAYS,
			pass = season(),
			dayMarks = DAY_MARKS,
			hourMarks = HOUR_MARKS,
		})
		table.insert(histories, h)
		byArchetype[entry.id] = byArchetype[entry.id] or {}
		table.insert(byArchetype[entry.id], h)
	end
	local out = { all = summarizeHistories(histories), mix = {} }
	for id, list in byArchetype do
		out.mix[id] = #list
	end
	return out
end

-- Monster Mastery and attack unlocks by play style and roster size (launch 4 vs a future 12):
-- does attachment pay without forcing a main, and does broad experimentation stay viable?
function Scenarios.mastery(args: { [string]: any })
	local out = {}
	local base = Archetypes.get("regular") :: any
	local launch = PlayerSim.MONSTERS
	local grown = table.clone(launch)
	for _, id in PlayerSim.FUTURE do
		table.insert(grown, id)
	end
	for _, rosterName in { "launch4", "future12" } do
		local roster = if rosterName == "launch4" then launch else grown
		for _, style in { "main", "explore", "rotate" } do
			local archetype = table.clone(base)
			archetype.id = "regular_" .. style
			archetype.monsterStyle = style
			local histories = {}
			local seed = Rng.new(args.seed or 5)
			for index = 1, args.players or 16 do
				local stream = Rng.fork(seed, rosterName .. style .. index)
				table.insert(
					histories,
					PlayerSim.run(archetype, {
						seed = Rng.nextU32(stream),
						userId = 7000 + index,
						days = args.days or PassConfig.SEASON_DAYS,
						pass = season(),
						dayMarks = DAY_MARKS,
						hourMarks = HOUR_MARKS,
						roster = roster,
					})
				)
			end
			local best, monstersWithAlt, monstersAtLevel4, firstAlt, secondMonsterAlt, balance =
				{}, {}, {}, {}, {}, {}
			for _, h in histories do
				local levels = {}
				local withAlt, atFour = 0, 0
				for _, row in h.perMonster do
					table.insert(levels, row.level)
					if row.attacks > 0 then
						withAlt += 1
					end
					if row.level >= 4 then
						atFour += 1
					end
				end
				table.sort(levels, function(a, b)
					return a > b
				end)
				table.insert(best, levels[1])
				table.insert(monstersWithAlt, withAlt)
				table.insert(monstersAtLevel4, atFour)
				local days = {}
				for _, d in h.firstAlt do
					table.insert(days, d)
				end
				table.sort(days)
				table.insert(firstAlt, days[1] or false)
				table.insert(secondMonsterAlt, days[2] or false)
				table.insert(balance, h.final.coinsBalance)
			end
			out[rosterName .. ":" .. style] = {
				rosterSize = #roster,
				bestMastery = Stats.summarize(best),
				monstersWithAnAlternative = Stats.summarize(monstersWithAlt),
				monstersAtMastery4 = Stats.summarize(monstersAtLevel4),
				firstAlternativeDay = Stats.summarize(firstAlt, #histories),
				secondMonsterAlternativeDay = Stats.summarize(secondMonsterAlt, #histories),
				coinBalanceAtSeasonEnd = Stats.summarize(balance),
			}
		end
	end
	return out
end

-- Non-match faucets in isolation: Daily by claim pattern, Playtime by session length, Premium
-- and group value, each against the match income of the same player (from the archetype runs'
-- median Coins per genuine match).
function Scenarios.meta(args: { [string]: any })
	local config = PlayerSim.CONFIG
	local day = 86400
	local t0 = PlayerSim.T0
	local weeks = args.weeks or 8
	-- Daily: every day, every other day, one day in four.
	local daily = {}
	for _, pattern in
		{
			{ name = "everyDay", every = 1 },
			{ name = "halfTheDays", every = 2 },
			{ name = "occasional", every = 4 },
		}
	do
		local profile = ProfileSchema.default()
		for d = 0, weeks * 7 - 1, pattern.every do
			DailyRewards.claim(profile, config, t0 + d * day)
		end
		daily[pattern.name] = {
			coins = profile.Wallet.Coins,
			xp = profile.Progression.LifetimeXP,
			coinsPerWeek = profile.Wallet.Coins / weeks,
		}
	end
	-- Playtime: active match minutes per day (live time is ~65% of a session).
	local playtime = {}
	for _, sessionMinutes in { 30, 60, 120, 240 } do
		local profile = ProfileSchema.default()
		PlaytimeRewards.roll(profile, t0)
		profile.PlaytimeRewards.Seconds = math.floor(sessionMinutes * 60 * 0.65)
		for _, milestone in PlaytimeRewards.MILESTONES do
			PlaytimeRewards.claim(profile, milestone.id, config, t0)
		end
		playtime[tostring(sessionMinutes)] = {
			coins = profile.Wallet.Coins,
			xp = profile.Progression.LifetimeXP,
			coinsPerSessionMinute = profile.Wallet.Coins / sessionMinutes,
		}
	end
	local premiumMonthly = (PremiumRewards.REWARDS :: any).monthly.coins or 0
	local premiumWelcome = (PremiumRewards.REWARDS :: any).welcome.coins or 0
	local group = 0
	for _, reward in GroupRewards.REWARDS do
		group += reward.rewards.coins or 0
	end
	return {
		weeks = weeks,
		daily = daily,
		playtime = playtime,
		premium = { monthlyCoins = premiumMonthly, welcomeCoins = premiumWelcome },
		groupOneTimeCoins = group,
		matchesBaseline = {
			-- What one genuine mid-pack match pays, for scale.
			midpackCoins = MatchRewards.compute(
				{
					matchType = "Casual",
					entries = table.create(16, 0),
					startedAt = 0,
					endedAt = 240,
				} :: any,
				{
					placement = 8,
					playedSeconds = 240,
					grabs = 2,
					steals = 1,
					forcedDrops = 1,
					recoveries = 0,
					chargedThrows = 0,
					possession = 10,
					modeStats = {},
				} :: any
			).coins,
		},
	}
end

-- Match rewards by placement across many synthetic 16-player Casual lobbies: the per-placement
-- table, winner-to-last ratios and how often genuine players fall short of full engagement.
function Scenarios.rewards(args: { [string]: any })
	local rng = Rng.new(args.seed or 3)
	local matches = args.matches or 4000
	local byPlace: { [number]: { xp: { number }, coins: { number }, engagement: { number } } } = {}
	local bottomQuartileShort, bottomQuartile = 0, 0
	local monsters = { "werewolf", "witch", "ghost", "skeleton" }
	local attacks = {
		werewolf = "pounce",
		witch = "hex_gust",
		ghost = "phase_glide",
		skeleton = "rattle_apart",
	}
	for m = 1, matches do
		local seats = {}
		for i = 1, 16 do
			local monster = monsters[1 + i % 4]
			table.insert(
				seats,
				{ userId = i, z = Rng.normal(rng), monster = monster, attack = attacks[monster] }
			)
		end
		local result = MatchModel.generate(rng, {
			matchId = string.format("rw%06d", m),
			matchType = "Casual",
			beginner = false,
			startedAt = 1000,
			seats = seats :: any,
		})
		for _, entry in result.entries do
			local b = MatchRewards.compute(result, entry)
			local row = byPlace[entry.placement] or { xp = {}, coins = {}, engagement = {} }
			byPlace[entry.placement] = row
			table.insert(row.xp, b.xp)
			table.insert(row.coins, b.coins)
			table.insert(row.engagement, b.engagement)
			if entry.placement >= 13 then
				bottomQuartile += 1
				if b.engagement < 1 then
					bottomQuartileShort += 1
				end
			end
		end
	end
	local table16 = {}
	for place = 1, 16 do
		local row = byPlace[place]
		table16[tostring(place)] = {
			xp = Stats.summarize(row.xp),
			coins = Stats.summarize(row.coins),
			engagement = Stats.summarize(row.engagement),
		}
	end
	local first, last = table16["1"], table16["16"]
	return {
		matches = matches,
		byPlacement = table16,
		winnerToLastXp = (first.xp.mean :: number) / math.max(1, last.xp.mean :: number),
		winnerToLastCoins = (first.coins.mean :: number) / math.max(1, last.coins.mean :: number),
		bottomQuartileBelowFullEngagement = bottomQuartileShort / math.max(1, bottomQuartile),
	}
end

-- A Ranked season over a population (real rating math), plus fixed-placement probes.
function Scenarios.ranked(args: { [string]: any })
	return {
		season = RankedSim.season(args),
		fixedPlacement = RankedSim.fixedPlacement(),
	}
end

-- Launch content planning targets against what the real catalogs hold today.
function Scenarios.content()
	local LaunchContent = require(script.Parent.Parent.content.LaunchContent)
	local AttackCatalog = require(Shared.Catalog.AttackCatalog)
	local ChallengeCatalog = require(Shared.Challenges.ChallengeCatalog)
	local MapCatalog = require(Shared.Catalog.MapCatalog)
	local ModeCatalog = require(Shared.Modes.ModeCatalog)
	local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)
	local SkinCatalog = require(Shared.Catalog.SkinCatalog)
	local function count(list: { any }, keep: (any) -> boolean): number
		local n = 0
		for _, item in list do
			if keep(item) then
				n += 1
			end
		end
		return n
	end
	local have: { [string]: number } = {
		["Monsters (live)"] = #MonsterCatalog.playable(),
		["Starter attacks"] = count(AttackCatalog.all(), function(a)
			return a.unlock.kind == "starter" and a.status == "live"
		end),
		["Alternative attacks (earned)"] = count(AttackCatalog.all(), function(a)
			return a.unlock.kind ~= "starter" and a.status == "live"
		end),
		["Modes (live)"] = count(ModeCatalog.all(), function(m)
			return m.status == "live"
		end),
		["Production maps (live)"] = count(MapCatalog.all(), function(m)
			return m.status == "live"
		end),
		["Monster skins beyond defaults"] = count(SkinCatalog.all(), function(skin)
			return not skin.starter
		end),
		["Challenge pool (daily + weekly)"] = #ChallengeCatalog.POOL,
	}
	local rows = {}
	for _, row in LaunchContent do
		table.insert(rows, {
			category = row.category,
			tag = row.tag,
			target = row.target,
			have = have[row.category] or 0, -- cosmetic catalogs are empty until designed
			why = row.why,
		})
	end
	return { rows = rows }
end

function Scenarios.launchEconomy(args: { [string]: any })
	return LaunchEconomy.run(args)
end

function Scenarios.config()
	return {
		version = EconomyConfig.VERSION,
		problems = EconomyConfig.validate(),
		domains = EconomyConfig.DOMAINS,
	}
end

return table.freeze(Scenarios)
