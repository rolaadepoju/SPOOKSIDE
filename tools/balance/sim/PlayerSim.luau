--!strict
-- One synthetic player's history, played through the REAL production rules: a fresh
-- ProfileSchema profile, MatchSettlement for every match, ChallengeService, Daily, Playtime,
-- Premium, group and Battle Pass claims, Beginner graduation, Ranked eligibility and attack
-- unlocks (Meta/AttackUnlocks with hypothetical attack fixtures). Nothing here re-implements a
-- reward formula: if production changes, the simulation changes with it.
--
-- Returns a compact history: milestone timings, checkpoints by day and by hours played, and the
-- source of every XP and Coin earned.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local AttackCatalog = require(Shared.Catalog.AttackCatalog)
local AttackEconomy = require(Shared.Economy.AttackEconomy)
local AttackUnlocks = require(Shared.Meta.AttackUnlocks)
local BattlePass = require(Shared.Seasons.BattlePass)
local ChallengeCatalog = require(Shared.Challenges.ChallengeCatalog)
local ChallengeService = require(Shared.Challenges.ChallengeService)
local DailyRewards = require(Shared.Meta.DailyRewards)
local FirstOfDay = require(Shared.Meta.FirstOfDay)
local GroupRewards = require(Shared.Entitlements.GroupRewards)
local LiveConfig = require(Shared.Flags.LiveConfig)
local MatchSettlement = require(Shared.Profile.MatchSettlement)
local Milestones = require(Shared.Meta.Milestones)
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)
local MonsterMastery = require(Shared.Meta.MonsterMastery)
local PlayerRouting = require(Shared.Routing.PlayerRouting)
local PlaytimeRewards = require(Shared.Meta.PlaytimeRewards)
local PremiumRewards = require(Shared.Entitlements.PremiumRewards)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local Progression = require(Shared.Profile.Progression)
local RankedEligibility = require(Shared.Routing.RankedEligibility)
local RankedMath = require(Shared.Ranked.RankedMath)
local RewardLedger = require(Shared.Profile.RewardLedger)
local Assumptions = require(script.Parent.Assumptions)
local MatchModel = require(script.Parent.MatchModel)
local Rng = require(script.Parent.Rng)

local DAY = 86400
-- Day 0 of every simulation: a Monday, 18:00 UTC (week ids roll on Mondays).
local T0 = 20398 * DAY + 18 * 3600
local GROUP_ID = 1

local PlayerSim = {}

PlayerSim.T0 = T0

-- Every reward flag on: the simulations model the full economy.
PlayerSim.CONFIG = (
	LiveConfig.resolve({
		dailyRewards = true,
		playtimeRewards = true,
		challenges = true,
		battlePass = true,
		premiumRewards = true,
		groupRewards = true,
		ranked = true,
	}, { ["group.rolaworksGroupId"] = GROUP_ID }, nil)
)

-- Launch monsters and their starter attacks, from the real catalogs.
local MONSTERS: { string } = {}
local STARTER: { [string]: string } = {}
for _, monster in MonsterCatalog.playable() do
	table.insert(MONSTERS, monster.id)
end
table.sort(MONSTERS)
for _, attack in AttackCatalog.all() do
	if attack.unlock.kind == "starter" then
		STARTER[attack.monster] = attack.id
	end
end

-- Hypothetical alternative attacks: one per price band per launch monster (Priority: attack
-- unlock model). They exist only in the simulation; nothing is added to the AttackCatalog.
local BAND_ORDER = { "early", "mid", "specialist" }
local FIXTURES: { [string]: AttackCatalog.AttackDef } = {}
local function addFixtures(monster: string)
	for _, band in BAND_ORDER do
		local price = AttackEconomy.BANDS[band]
		local id = monster .. "_alt_" .. band
		FIXTURES[id] = {
			id = id,
			displayName = id,
			description = "simulation fixture",
			monster = monster,
			behavior = "Fixture",
			tunables = {},
			carrier = "normal",
			unlock = { kind = "earned", mastery = price.mastery, coins = price.coins },
			trial = true,
			status = "live",
		}
	end
end
for _, monster in MONSTERS do
	addFixtures(monster)
end
-- A hypothetical larger roster (future monsters), for roster-growth scenarios.
local FUTURE: { string } = {}
for index = 1, 8 do
	local id = "future_" .. index
	table.insert(FUTURE, id)
	STARTER[id] = id .. "_starter"
	addFixtures(id)
end
PlayerSim.FUTURE = FUTURE

-- The simulated roster (launch monsters plus the modelled future ones) all have Mastery tracks;
-- production settlement only knows catalog monsters (MonsterMastery.hasTrack).
local function simulatedTrack(_monsterId: string): boolean
	return true
end
local function lookup(attackId: string): AttackCatalog.AttackDef?
	return FIXTURES[attackId] or AttackCatalog.get(attackId)
end

PlayerSim.MONSTERS = MONSTERS
PlayerSim.BAND_ORDER = BAND_ORDER

export type Sources = { [string]: number }

export type Snapshot = {
	day: number,
	hours: number,
	matches: number,
	level: number,
	lifetimeXp: number,
	coinsEarned: number,
	coinsSpent: number,
	coinsBalance: number,
	masteryBest: number,
	masteryTotal: number, -- sum of levels above 1 across monsters
	passTier: number,
	attacks: number,
	rank: string,
	rating: number,
}

export type History = {
	archetype: string,
	userId: number,
	skill: number,
	milestones: { [string]: { day: number, matches: number, minutes: number }? },
	byDay: { [number]: Snapshot },
	byHours: { [number]: Snapshot },
	final: Snapshot,
	xpSources: Sources,
	coinSources: Sources,
	passSources: Sources,
	weekly: { { xp: Sources, coins: Sources } }, -- per simulated week
	matchRewards: { xp: { number }, coins: { number } }, -- per official match (sampled)
	anomalies: { string },
	denied: { [string]: number }, -- claim denial reasons (spam, duplicates)
	matchTypes: { [string]: number },
	passiveMatches: number,
	unlockOrder: { string },
	perMonster: { [string]: { level: number, attacks: number } }?,
	firstAlt: { [string]: number }, -- monster -> day its first alternative attack unlocked
	-- Challenge outcomes by class: assigned on a play day (or in a week with play), completed.
	challenges: { [string]: { assigned: number, completed: number } },
}

type Options = {
	seed: number,
	userId: number,
	days: number,
	pass: BattlePass.Pass?,
	dayMarks: { number },
	hourMarks: { number },
	sampleMatches: boolean?,
	roster: { string }?, -- monsters this player can pick (default: the live launch roster)
}

local function add(sources: Sources, key: string, amount: number)
	if amount ~= 0 then
		sources[key] = (sources[key] or 0) + amount
	end
end

function PlayerSim.run(archetype: any, opts: Options): History
	local rng = Rng.new(opts.seed)
	local userId = opts.userId
	local profile = ProfileSchema.default()
	local config = PlayerSim.CONFIG
	local pass = opts.pass
	local skill = math.clamp(Rng.normal(rng, archetype.skill, archetype.skillSd), 0.01, 0.99)
	local z = Rng.zOf(skill)
	local roster: { string } = opts.roster or MONSTERS
	local favourite = roster[Rng.int(rng, 1, #roster)]
	local spent = 0
	local seconds = 0
	local matches = 0
	local matchSeq = 0
	local history: History = {
		archetype = archetype.id,
		userId = userId,
		skill = skill,
		milestones = {},
		byDay = {},
		byHours = {},
		final = nil :: any,
		xpSources = {},
		coinSources = {},
		passSources = {},
		weekly = {},
		matchRewards = { xp = {}, coins = {} },
		anomalies = {},
		denied = {},
		matchTypes = {},
		passiveMatches = 0,
		unlockOrder = {},
		firstAlt = {},
		challenges = {},
	}
	local nextHourMark = 1
	local day = 0
	local now = T0

	local function week(): { xp: Sources, coins: Sources }
		local index = math.floor(day / 7) + 1
		local w = history.weekly[index]
		if not w then
			w = { xp = {}, coins = {} }
			history.weekly[index] = w
		end
		return w
	end

	local function credit(source: string, xp: number, coins: number)
		add(history.xpSources, source, xp)
		add(history.coinSources, source, coins)
		local w = week()
		add(w.xp, source, xp)
		add(w.coins, source, coins)
	end

	local function snapshot(): Snapshot
		local best, total = 1, 0
		for _, track in profile.MonsterMastery do
			local level = MonsterMastery.levelFor(track.XP)
			best = math.max(best, level)
			total += level - 1
		end
		local attacks = 0
		for id in profile.Inventory.Attacks do
			if FIXTURES[id] then
				attacks += 1
			end
		end
		return {
			day = day,
			hours = seconds / 3600,
			matches = matches,
			level = profile.Progression.Level,
			lifetimeXp = profile.Progression.LifetimeXP,
			coinsEarned = profile.Wallet.Coins + spent,
			coinsSpent = spent,
			coinsBalance = profile.Wallet.Coins,
			masteryBest = best,
			masteryTotal = total,
			passTier = if pass then BattlePass.progress(profile, pass).tier else 0,
			attacks = attacks,
			rank = profile.Ranked.Rank,
			rating = profile.Ranked.MMR,
		}
	end

	local function mark(name: string)
		if not history.milestones[name] then
			history.milestones[name] = { day = day, matches = matches, minutes = seconds / 60 }
		end
	end

	local function advance(dt: number)
		now += dt
		seconds += dt
		while opts.hourMarks[nextHourMark] and seconds >= opts.hourMarks[nextHourMark] * 3600 do
			history.byHours[opts.hourMarks[nextHourMark]] = snapshot()
			nextHourMark += 1
		end
	end

	-- The level milestones the account has reached (production: Platform/PostMatch after every
	-- match, RewardHandlers after a claim that levelled), credited as "milestone".
	local function grantMilestones(at: number)
		local xp0, coins0 = profile.Progression.LifetimeXP, profile.Wallet.Coins
		Milestones.grantReached(profile, Milestones.DEFAULT, at)
		credit("milestone", profile.Progression.LifetimeXP - xp0, profile.Wallet.Coins - coins0)
	end

	-- Runs a claim (spammed when the archetype spams) and credits what it paid.
	local function claim(source: string, run: () -> any)
		local xp0, coins0 = profile.Progression.LifetimeXP, profile.Wallet.Coins
		local pass0 = profile.BattlePass.XP
		local repeats = 1 + (archetype.claimSpam or 0)
		for _ = 1, repeats do
			local result = run()
			if not result.ok then
				local reason = tostring(result.reason)
				history.denied[reason] = (history.denied[reason] or 0) + 1
			end
		end
		local xp, coins = profile.Progression.LifetimeXP - xp0, profile.Wallet.Coins - coins0
		credit(source, xp, coins)
		add(history.passSources, source, profile.BattlePass.XP - pass0)
		Progression.applyLevels(profile)
		grantMilestones(now)
	end

	local function tryUnlocks()
		-- Priority: the favourite (or the monster played most), then the rest, cheapest band first.
		local order = table.clone(roster)
		table.sort(order, function(a, b)
			local ta, tb = profile.MonsterMastery[a], profile.MonsterMastery[b]
			local xa, xb = if ta then ta.XP else 0, if tb then tb.XP else 0
			if (a == favourite) ~= (b == favourite) then
				return a == favourite
			end
			return xa > xb
		end)
		for _, band in BAND_ORDER do
			for _, monster in order do
				local id = monster .. "_alt_" .. band
				local need = AttackUnlocks.requirement(profile, id, lookup)
				if need and not need.owned and need.currentMastery >= need.masteryLevel then
					local before = profile.Wallet.Coins
					local rejection = AttackUnlocks.unlock(profile, id, nil, now, lookup)
					if rejection == nil then
						spent += before - profile.Wallet.Coins
						table.insert(history.unlockOrder, id)
						if not history.firstAlt[monster] then
							history.firstAlt[monster] = day + 1
						end
						local count = #history.unlockOrder
						mark("attack" .. count)
					elseif rejection ~= "insufficientCoins" then
						table.insert(history.anomalies, "unlock " .. id .. ": " .. rejection)
					end
					-- A second, replayed request must never charge again.
					if rejection == nil then
						local coins = profile.Wallet.Coins
						local replay = AttackUnlocks.unlock(profile, id, nil, now, lookup)
						if replay ~= "alreadyOwned" or profile.Wallet.Coins ~= coins then
							table.insert(history.anomalies, "unlock replay charged or succeeded")
						end
					end
				end
			end
		end
	end

	local function pickMonster(): string
		local style = archetype.monsterStyle
		if style == "main" then
			return favourite
		elseif style == "rotate" then
			return roster[(matches % #roster) + 1]
		end
		return if Rng.chance(rng, 0.5) then favourite else Rng.pick(rng, roster)
	end

	local function equipped(monster: string): string
		-- Uses the newest owned alternative half the time (attacks are sidegrades).
		for index = #BAND_ORDER, 1, -1 do
			local id = monster .. "_alt_" .. BAND_ORDER[index]
			if profile.Inventory.Attacks[id] and Rng.chance(rng, 0.5) then
				return id
			end
		end
		return STARTER[monster]
	end

	local function playMatch()
		matchSeq += 1
		local graduated = profile.Beginner.Graduated
		local matchType = "Casual"
		local beginner = not graduated
		if archetype.custom then
			matchType = "Custom"
			beginner = false
		elseif graduated and archetype.rankedShare > 0 then
			local eligible = RankedEligibility.check(profile, false, config).eligible
			if eligible then
				mark("rankedEligible")
				if Rng.chance(rng, archetype.rankedShare) then
					matchType = "Ranked"
				end
			end
		end
		local key = if beginner then "Beginner" else matchType
		if key == "Custom" then
			key = "Casual"
		end
		local range = Assumptions.LOBBY[key]
		local size = Rng.int(rng, range[1], range[2])
		local monster = pickMonster()
		local focal = {
			userId = userId,
			z = z,
			monster = monster,
			attack = equipped(monster),
			behaviour = archetype.behaviour,
		}
		local opponentZ: (Rng.Rng) -> number
		if beginner then
			opponentZ = function(r)
				return Rng.normal(r, Assumptions.BEGINNER_LOBBY_MEAN, Assumptions.BEGINNER_LOBBY_SD)
			end
		elseif matchType == "Ranked" then
			opponentZ = function(r)
				return Rng.normal(r, z, 0.6)
			end
		else
			opponentZ = function(r)
				return Rng.normal(r, 0, 1)
			end
		end
		local seats = MatchModel.lobby(rng, focal :: any, size, opponentZ, MONSTERS, STARTER)
		local result, live = MatchModel.generate(rng, {
			matchId = string.format("sim%d_%d", userId, matchSeq),
			matchType = matchType :: any,
			beginner = beginner,
			startedAt = now + Assumptions.PRE_SECONDS,
			seats = seats,
			seasonId = if matchType == "Ranked" then "S1" else nil,
		})
		local rankedContext = nil
		if matchType == "Ranked" then
			local mmr = {}
			for _, seat in seats do
				mmr[seat.userId] = 1000 + 200 * seat.z
			end
			mmr[userId] = profile.Ranked.MMR
			rankedContext = { mmrByUser = mmr }
		end
		local xp0, coins0 = profile.Progression.LifetimeXP, profile.Wallet.Coins
		local pass0 = profile.BattlePass.XP
		local settleAt = now + Assumptions.PRE_SECONDS + live
		local summary = MatchSettlement.settle(
			profile,
			result,
			userId,
			{ level = profile.Progression.Level, graduated = graduated },
			rankedContext,
			settleAt,
			{ pass = pass, masteryTrack = simulatedTrack, firstOfDay = true }
		)
		-- The same post-match steps the platform runs (Platform/PostMatch).
		local completed =
			ChallengeService.applyMatch(profile, userId, result, summary.grants, settleAt)
		local focalEntry = result.entries[1]
		for _, e in result.entries do
			if e.userId == userId then
				focalEntry = e
			end
		end
		PlaytimeRewards.creditMatch(profile, result, focalEntry, summary.grants, settleAt)
		history.matchTypes[matchType] = (history.matchTypes[matchType] or 0) + 1
		local entry = result.entries[1]
		for _, e in result.entries do
			if e.userId == userId then
				entry = e
			end
		end
		if entry.participation ~= "active" then
			history.passiveMatches += 1
		end

		-- Source attribution from the settlement's own breakdown. The first-of-the-day bonuses
		-- are their own source.
		local bonusXp, bonusCoins = FirstOfDay.totals(summary.firstOfDay)
		credit("firstOfDay", bonusXp, bonusCoins)
		local gotXp = profile.Progression.LifetimeXP - xp0 - bonusXp
		local gotCoins = profile.Wallet.Coins - coins0 - bonusCoins
		local rewards = summary.rewards
		if rewards and gotXp + gotCoins > 0 then
			local parts = rewards.baseXp + rewards.placementXp + rewards.objectiveXp
			local scale = if parts > 0 then gotXp / parts else 0
			credit(
				"matchBase",
				math.floor(rewards.baseXp * scale + 0.5),
				rewards.baseCoins + rewards.roundCompleteCoins
			)
			credit(
				"matchPlacement",
				math.floor(rewards.placementXp * scale + 0.5),
				rewards.placementCoins + rewards.winCoins
			)
			local accounted = math.floor(rewards.baseXp * scale + 0.5)
				+ math.floor(rewards.placementXp * scale + 0.5)
			credit(
				"matchObjective",
				gotXp - accounted,
				gotCoins
					- rewards.baseCoins
					- rewards.roundCompleteCoins
					- rewards.placementCoins
					- rewards.winCoins
			)
			if opts.sampleMatches then
				table.insert(history.matchRewards.xp, gotXp)
				table.insert(history.matchRewards.coins, gotCoins)
			end
		end
		add(history.passSources, "match", profile.BattlePass.XP - pass0)
		grantMilestones(settleAt)

		-- A retried settlement (reconnect, duplicate relay) must change nothing.
		if archetype.behaviour == "reconnect" then
			local before = profile.Progression.LifetimeXP
				+ profile.Wallet.Coins
				+ profile.Ranked.MMR
				+ profile.PlaytimeRewards.Seconds
				+ profile.BattlePass.XP
			local again = MatchSettlement.settle(
				profile,
				result,
				userId,
				{ level = profile.Progression.Level, graduated = graduated },
				rankedContext,
				settleAt + 5,
				{ pass = pass, masteryTrack = simulatedTrack, firstOfDay = true }
			)
			ChallengeService.applyMatch(profile, userId, result, again.grants, settleAt + 5)
			PlaytimeRewards.creditMatch(profile, result, focalEntry, again.grants, settleAt + 5)
			Milestones.grantReached(profile, Milestones.DEFAULT, settleAt + 5)
			local after = profile.Progression.LifetimeXP
				+ profile.Wallet.Coins
				+ profile.Ranked.MMR
				+ profile.PlaytimeRewards.Seconds
				+ profile.BattlePass.XP
			if after ~= before then
				table.insert(
					history.anomalies,
					string.format(
						"duplicate settlement paid (%s, %d -> %d, settled %s, level %d, %s)",
						result.matchId,
						before,
						after,
						tostring(again.alreadySettled),
						profile.Progression.Level,
						table.concat(again.grants.reasons, ",")
					)
				)
			end
		end

		matches += 1
		-- A late joiner skips the pre-match phases and only spends the time they played.
		local present = if archetype.behaviour == "joinSniper"
			then entry.playedSeconds
			else Assumptions.PRE_SECONDS + live
		local cycle = present
			+ Assumptions.POST_SECONDS
			+ Assumptions.BETWEEN_SECONDS[if beginner
				then "Beginner"
				else (if matchType == "Ranked" then "Ranked" else "Casual")]
		advance(cycle)
		if profile.Progression.Level >= 5 then
			mark("level5")
		end
		if profile.Progression.Level >= 10 then
			mark("level10")
		end
		-- The Hub runs the graduation sequence after the Beginner match closes.
		if Progression.graduationPending(profile) then
			PlayerRouting.completeGraduation(profile, now)
			mark("graduated")
		end
		if not profile.Tutorial.Completed then
			profile.Tutorial.Completed = true -- the First Haunt tutorial runs in the first matches
		end
		if #completed > 0 then
			for _, id in completed do
				local def = ChallengeCatalog.get(ChallengeCatalog.POOL, id)
				if def and Rng.chance(rng, archetype.challengeDiligence) then
					claim(
						if def.period == "daily" then "dailyChallenge" else "weeklyChallenge",
						function()
							return ChallengeService.claim(
								profile,
								userId,
								id,
								config,
								now,
								nil,
								pass
							)
						end
					)
				end
			end
		end
		tryUnlocks()
	end

	local function claimPlaytime()
		for _, milestone in PlaytimeRewards.MILESTONES do
			if
				profile.PlaytimeRewards.Seconds >= milestone.seconds
				and not profile.PlaytimeRewards.Claimed[milestone.id]
			then
				claim("playtime", function()
					return PlaytimeRewards.claim(profile, milestone.id, config, now)
				end)
			end
		end
	end

	local function claimPass()
		if not pass then
			return
		end
		BattlePass.ensureSeason(profile, pass)
		local tier = BattlePass.progress(profile, pass).tier
		for t = 1, tier do
			if not profile.BattlePass.ClaimedFree[tostring(t)] then
				claim("battlePassFree", function()
					return BattlePass.claim(
						profile,
						pass :: BattlePass.Pass,
						t,
						"free",
						config,
						now
					)
				end)
			end
		end
		if pass and tier >= #pass.tiers then
			mark("passComplete")
		end
	end

	local function claimOutstandingChallenges()
		for _, view in ChallengeService.view(profile, userId, now) do
			if
				view.complete
				and not view.claimed
				and Rng.chance(rng, archetype.challengeDiligence)
			then
				claim(
					if view.period == "daily" then "dailyChallenge" else "weeklyChallenge",
					function()
						return ChallengeService.claim(
							profile,
							userId,
							view.id,
							config,
							now,
							nil,
							pass
						)
					end
				)
			end
		end
	end

	local monthClaimed: { [string]: boolean } = {}
	local playedThisWeek = false
	for d = 0, opts.days - 1 do
		day = d
		now = math.max(now, T0 + d * DAY + Rng.range(rng, 0, 3) * 3600)
		local first = d == 0
		local plays = first or Rng.chance(rng, archetype.daysPerWeek / 7)
		if plays then
			if Rng.chance(rng, archetype.dailyClaim) then
				claim("daily", function()
					return DailyRewards.claim(profile, config, now)
				end)
			end
			if archetype.premium then
				claim("premium", function()
					return PremiumRewards.claim(
						profile,
						"welcome",
						{ premium = true, verifiedAt = now },
						config,
						now
					)
				end)
				local month = os.date("!%Y-%m", math.floor(now)) :: string
				if not monthClaimed[month] then
					monthClaimed[month] = true
					claim("premium", function()
						return PremiumRewards.claim(
							profile,
							"monthly",
							{ premium = true, verifiedAt = now },
							config,
							now
						)
					end)
				end
			end
			if archetype.groupMember then
				claim("group", function()
					return GroupRewards.claim(profile, "founding", {
						groupId = GROUP_ID,
						member = true,
						rank = 1,
						verifiedAt = now,
					}, config, now)
				end)
			end
			advance(Assumptions.HUB_SECONDS_PER_SESSION / 2)
			local range = if first and archetype.firstDayMatches
				then archetype.firstDayMatches
				else archetype.matches
			local count = Rng.int(rng, range[1], range[2])
			for _ = 1, count do
				playMatch()
				if Rng.chance(rng, archetype.playtimeClaim) then
					claimPlaytime()
				end
			end
			if archetype.idleHubHours then
				-- An anti-AFK jiggler defeats the input-based AFK rule; only caps can limit it.
				advance(archetype.idleHubHours * 3600)
				claimPlaytime()
			end
			advance(Assumptions.HUB_SECONDS_PER_SESSION / 2)
			if Rng.chance(rng, archetype.playtimeClaim) then
				claimPlaytime()
			end
			claimOutstandingChallenges()
			claimPass()
			tryUnlocks()
		end
		-- Challenge completion: dailies on play days, weeklies at the end of each week played.
		local function tally(period: string, at: number)
			for _, view in ChallengeService.view(profile, userId, at) do
				if view.period == period then
					local def = ChallengeCatalog.get(ChallengeCatalog.POOL, view.id)
					local class = if def then def.class else "unknown"
					local row = history.challenges[class] or { assigned = 0, completed = 0 }
					history.challenges[class] = row
					row.assigned += 1
					if view.complete then
						row.completed += 1
					end
				end
			end
		end
		if plays then
			tally("daily", now)
			playedThisWeek = true
		end
		if d % 7 == 6 and playedThisWeek then
			tally("weekly", math.max(now, T0 + d * DAY + 5 * 3600))
			playedThisWeek = false
		end
		for _, markDay in opts.dayMarks do
			if markDay == d + 1 then
				history.byDay[markDay] = snapshot()
			end
		end
	end
	history.final = snapshot()
	local perMonster = {}
	for _, monster in roster do
		local track = profile.MonsterMastery[monster]
		local owned = 0
		for _, band in BAND_ORDER do
			if profile.Inventory.Attacks[monster .. "_alt_" .. band] then
				owned += 1
			end
		end
		perMonster[monster] = {
			level = if track then MonsterMastery.levelFor(track.XP) else 1,
			attacks = owned,
		}
	end
	history.perMonster = perMonster
	-- Coins can never go negative and spending must match the ledger.
	if profile.Wallet.Coins < 0 then
		table.insert(history.anomalies, "negative Coin balance")
	end
	if RewardLedger.has(profile, "x") then
		table.insert(history.anomalies, "impossible ledger key")
	end
	if
		RankedMath.rankOrder(profile.Ranked.PeakRank) < RankedMath.rankOrder(profile.Ranked.Rank)
	then
		table.insert(history.anomalies, "peak below current rank")
	end
	return history
end

return table.freeze(PlayerSim)
