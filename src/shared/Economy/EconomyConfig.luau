--!strict
-- The one production economy (docs/architecture/ECONOMY.md). Lists every economy domain module
-- with its tuning status and checks the cross-domain invariants. Production has exactly this
-- config; the balance simulations (tools/balance) swap domains only inside their own bundle.
--
-- VERSION names the economy revision. Analytics carries it, so telemetry from different tunings
-- is never mixed. Bump it whenever a value that changes earning or spending rates changes.

local AccountProgression = require(script.Parent.AccountProgression)
local AttackEconomy = require(script.Parent.AttackEconomy)
local ChallengeConfig = require(script.Parent.ChallengeConfig)
local CosmeticPricing = require(script.Parent.CosmeticPricing)
local MasteryConfig = require(script.Parent.MasteryConfig)
local MatchRewardConfig = require(script.Parent.MatchRewardConfig)
local MetaRewardConfig = require(script.Parent.MetaRewardConfig)
local PassConfig = require(script.Parent.PassConfig)
local RetentionRewardConfig = require(script.Parent.RetentionRewardConfig)
local RosterUnlockConfig = require(script.Parent.RosterUnlockConfig)
local Tuning = require(script.Parent.Tuning)
local TutorialRewardConfig = require(script.Parent.TutorialRewardConfig)

local EconomyConfig = {}

-- econ-2: adds the one-time First Knock welcome reward (TutorialRewardConfig, PLACEHOLDER).
-- econ-3: the welcome XP is a third of Level 1 → 2, and the launch roster unlocks by level at no
-- cost (RosterUnlockConfig).
-- econ-4: account-level milestones and the first-of-the-day Keep / top-finish bonuses
-- (RetentionRewardConfig, PROPOSED).
EconomyConfig.VERSION = "econ-4-retention"

EconomyConfig.DOMAINS = table.freeze({
	AccountProgression = AccountProgression,
	MatchRewardConfig = MatchRewardConfig,
	MasteryConfig = MasteryConfig,
	PassConfig = PassConfig,
	MetaRewardConfig = MetaRewardConfig,
	AttackEconomy = AttackEconomy,
	ChallengeConfig = ChallengeConfig,
	CosmeticPricing = CosmeticPricing,
	TutorialRewardConfig = TutorialRewardConfig,
	RosterUnlockConfig = RosterUnlockConfig,
	RetentionRewardConfig = RetentionRewardConfig,
} :: { [string]: any })

-- Most Coins the level milestones may pay up to and including graduation: the ~600-Coin
-- graduation beat stays a property of normal play, never a milestone payout.
EconomyConfig.MAX_MILESTONE_COINS_TO_GRADUATION = 100

local function checkAmounts(problems: { string }, label: string, value: any)
	if typeof(value) == "number" then
		if not Tuning.isAmount(value) then
			table.insert(problems, label .. " must be a non-negative number")
		end
	elseif typeof(value) == "table" then
		for key, item in value do
			checkAmounts(problems, label .. "." .. tostring(key), item)
		end
	end
end

local function increasing(list: { number }): boolean
	for index = 2, #list do
		if list[index] <= list[index - 1] then
			return false
		end
	end
	return true
end

-- Every problem with the economy as configured; empty when it is consistent. Specs run this on
-- the production config and on every simulation preset.
function EconomyConfig.validate(domains: { [string]: any }?): { string }
	local d: { [string]: any } = domains or EconomyConfig.DOMAINS
	local problems = {}
	for name, domain in d do
		for _, problem in Tuning.checkStatus(domain) do
			table.insert(problems, name .. ": " .. problem)
		end
		for key, value in domain do
			if key ~= "STATUS" then
				checkAmounts(problems, name .. "." .. key, value)
			end
		end
	end

	local account = d.AccountProgression
	if account.GRADUATION_LEVEL ~= 5 or account.RANKED_LEVEL ~= 10 then
		table.insert(
			problems,
			"AccountProgression: Level 5 graduation and Level 10 Ranked are LOCKED"
		)
	end
	for index, xp in account.LEVEL_TABLE do
		if xp <= 0 then
			table.insert(problems, "AccountProgression: level " .. index .. " costs no XP")
		end
	end

	-- The ten candles (LOCKED): one cumulative threshold per candle, each costing more than the
	-- last, so candles lit = thresholds passed and the tenth candle is the end of the track.
	local mastery = d.MasteryConfig
	if mastery.CANDLES ~= 10 then
		table.insert(problems, "MasteryConfig: every monster has 10 Mastery candles (LOCKED)")
	end
	if #mastery.LEVEL_XP ~= mastery.CANDLES then
		table.insert(problems, "MasteryConfig: LEVEL_XP needs exactly one threshold per candle")
	end
	if (mastery.LEVEL_XP[1] or 0) <= 0 then
		table.insert(problems, "MasteryConfig: the first candle must cost Mastery XP")
	end
	if not increasing(mastery.LEVEL_XP) then
		table.insert(problems, "MasteryConfig: LEVEL_XP must increase")
	end
	if d.PassConfig.TIERS < 1 or d.PassConfig.XP_PER_TIER <= 0 then
		table.insert(problems, "PassConfig: a pass needs tiers that cost XP")
	end

	local attacks = d.AttackEconomy
	local lastMastery, lastCoins = 0, 0
	for _, name in { "early", "mid", "specialist" } do
		local band = attacks.BANDS[name]
		if not band then
			table.insert(problems, "AttackEconomy: missing band " .. name)
			continue
		end
		if band.mastery < attacks.MIN_MASTERY or band.coins <= 0 then
			table.insert(problems, "AttackEconomy: " .. name .. " needs a Mastery gate and a price")
		end
		if band.mastery < lastMastery or band.coins < lastCoins then
			table.insert(problems, "AttackEconomy: bands must not get cheaper or easier")
		end
		if band.mastery > #d.MasteryConfig.LEVEL_XP + 1 then
			table.insert(
				problems,
				"AttackEconomy: " .. name .. " needs an unreachable Mastery level"
			)
		end
		if band.coins > d.CosmeticPricing.MAX_COIN_PRICE then
			table.insert(problems, "AttackEconomy: " .. name .. " costs more than MAX_COIN_PRICE")
		end
		lastMastery, lastCoins = band.mastery, band.coins
		local plan = d.MasteryConfig.REWARD_PLAN[band.mastery]
		if not plan or not table.find(plan, "AttackEligibility") then
			table.insert(
				problems,
				"MasteryConfig: REWARD_PLAN misses the " .. name .. " attack level"
			)
		end
	end

	for classId, class in d.ChallengeConfig.CLASSES do
		if d.PassConfig.CHALLENGE_XP[classId] == nil then
			table.insert(problems, "PassConfig: no CHALLENGE_XP for class " .. classId)
		end
		if class.count < 1 then
			table.insert(problems, "ChallengeConfig: " .. classId .. " must offer a challenge")
		end
	end

	for category, band in d.CosmeticPricing.BANDS do
		if band.min <= 0 or band.min > band.max or band.max > d.CosmeticPricing.MAX_COIN_PRICE then
			table.insert(problems, "CosmeticPricing: bad band " .. category)
		end
	end

	local match = d.MatchRewardConfig
	if match.RANKED_XP_MULT < 1 or match.RANKED_XP_MULT > 1.5 then
		table.insert(problems, "MatchRewardConfig: RANKED_XP_MULT must stay within 1..1.5")
	end
	for _, name in { "PLACEMENT_XP", "PLACEMENT_COINS" } do
		local curve = match[name]
		if #curve ~= 16 then
			table.insert(problems, "MatchRewardConfig: " .. name .. " needs 16 slots")
		end
		for index = 2, #curve do
			if curve[index] > curve[index - 1] then
				table.insert(problems, "MatchRewardConfig: " .. name .. " must not rise")
				break
			end
		end
	end
	local floor = match.ENGAGEMENT.FLOOR
	if floor <= 0 or floor > 1 or match.ENGAGEMENT.FULL < 1 then
		table.insert(problems, "MatchRewardConfig: engagement FLOOR must be in (0, 1], FULL >= 1")
	end

	-- The tutorial welcome is a modest one-time gift: Coins and XP only (never Pass XP), inside
	-- the per-claim ceiling, and never enough XP on its own to skip Level 1.
	local welcome = d.TutorialRewardConfig.WELCOME
	for field in welcome do
		if field ~= "coins" and field ~= "xp" then
			table.insert(problems, "TutorialRewardConfig: WELCOME may only pay coins and xp")
		end
	end
	if (welcome.coins or 0) > d.MetaRewardConfig.CLAIM_MAX_COINS then
		table.insert(problems, "TutorialRewardConfig: WELCOME coins exceed CLAIM_MAX_COINS")
	end
	if (welcome.xp or 0) >= account.LEVEL_TABLE[1] then
		table.insert(problems, "TutorialRewardConfig: WELCOME xp must stay below one level")
	end

	-- The launch roster is earned by playing: free, one starter, a choice per choice level, the
	-- last one by itself, and complete at graduation.
	local roster = d.RosterUnlockConfig
	if roster then
		if roster.COINS ~= 0 or roster.ROBUX ~= 0 then
			table.insert(problems, "RosterUnlockConfig: launch monsters cost no Coins or Robux")
		end
		if roster.COMPLETE_LEVEL ~= account.GRADUATION_LEVEL then
			table.insert(problems, "RosterUnlockConfig: the roster completes at graduation")
		end
		local last = 1
		for _, level in roster.CHOICE_LEVELS do
			if level <= last then
				table.insert(problems, "RosterUnlockConfig: CHOICE_LEVELS must rise from Level 2")
				break
			end
			last = level
		end
		if roster.FINAL_LEVEL <= last or roster.FINAL_LEVEL > roster.COMPLETE_LEVEL then
			table.insert(problems, "RosterUnlockConfig: FINAL_LEVEL comes after the choices")
		end
		if #roster.LAUNCH ~= 1 + #roster.CHOICE_LEVELS + 1 then
			table.insert(problems, "RosterUnlockConfig: starter + choices + final must be LAUNCH")
		end
	end

	-- Retention: level milestones rise strictly, stay modest and inside the claim ceiling; the
	-- first-of-day bonuses pay Coins and XP only, each below one level's worth of XP.
	local retention = d.RetentionRewardConfig
	if retention then
		local lastLevel, toGraduation = 1, 0
		for _, milestone in retention.LEVEL_MILESTONES do
			if milestone.level <= lastLevel or math.floor(milestone.level) ~= milestone.level then
				table.insert(problems, "RetentionRewardConfig: milestone levels must rise from 2")
			end
			if milestone.coins > d.MetaRewardConfig.CLAIM_MAX_COINS then
				table.insert(problems, "RetentionRewardConfig: a milestone exceeds CLAIM_MAX_COINS")
			end
			if milestone.level <= account.GRADUATION_LEVEL then
				toGraduation += milestone.coins
			end
			lastLevel = milestone.level
		end
		if toGraduation > EconomyConfig.MAX_MILESTONE_COINS_TO_GRADUATION then
			table.insert(
				problems,
				"RetentionRewardConfig: milestones pay too many Coins before graduation"
			)
		end
		for name, rewards in retention.FIRST_OF_DAY do
			for field in rewards do
				if field ~= "coins" and field ~= "xp" then
					table.insert(
						problems,
						"RetentionRewardConfig: FIRST_OF_DAY." .. name .. " pays coins and xp only"
					)
				end
			end
			if (rewards.xp or 0) >= account.LEVEL_TABLE[1] then
				table.insert(
					problems,
					"RetentionRewardConfig: FIRST_OF_DAY." .. name .. " xp must stay below a level"
				)
			end
		end
		if retention.TOP_PLACES < 1 then
			table.insert(problems, "RetentionRewardConfig: TOP_PLACES must be at least 1")
		end
	end
	return problems
end

return table.freeze(EconomyConfig)
