--!strict
-- Daily and weekly challenges. Pure and server-side: the server applies a settled match's
-- semantic events to the active challenges and pays claims through RewardClaim.
--
--   * Customs never progress challenges (Meta/ProgressionPolicy), and neither do abandons or
--     passive participation (the `challenges` grant from Match/Eligibility).
--   * A match applies once: the ledger key `match:<MatchId>:challenges` guards replays.
--   * Progress is clamped at the target, so a challenge completes once; a claim pays once
--     (`challenge:<PeriodId>:<ChallengeId>`).
--   * Which challenges are active is a deterministic function of the period and the user, so
--     every server agrees without storing the selection: per difficulty class
--     (Economy/ChallengeConfig) `count` challenges, picked by weight.
--   * A claim also pays the class's Battle Pass XP (Economy/PassConfig) into the running pass.
--
-- Profile fields (schema v1): `Challenges.Daily` / `.Weekly` = `{ PeriodId, Progress, Claimed }`.

local Shared = script.Parent.Parent
local BattlePass = require(Shared.Seasons.BattlePass)
local ChallengeConfig = require(Shared.Economy.ChallengeConfig)
local Eligibility = require(Shared.Match.Eligibility)
local FeatureFlags = require(Shared.Flags.FeatureFlags)
local LiveConfig = require(Shared.Flags.LiveConfig)
local MatchResult = require(Shared.Match.MatchResult)
local ModeCatalog = require(Shared.Modes.ModeCatalog)
local PassConfig = require(Shared.Economy.PassConfig)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local ProgressionPolicy = require(Shared.Meta.ProgressionPolicy)
local RewardClaim = require(Shared.Entitlements.RewardClaim)
local RewardLedger = require(Shared.Profile.RewardLedger)
local ChallengeCatalog = require(script.Parent.ChallengeCatalog)
local ChallengeEvents = require(script.Parent.ChallengeEvents)

export type ChallengeView = {
	id: string,
	period: ChallengeCatalog.Period,
	event: ChallengeEvents.EventName,
	progress: number,
	target: number,
	complete: boolean,
	claimed: boolean,
	rewards: RewardLedger.Rewards,
	expiresAt: number,
}

local ChallengeService = {}

function ChallengeService.periodId(period: ChallengeCatalog.Period, now: number): string
	return if period == "daily" then "d" .. RewardClaim.day(now) else "w" .. RewardClaim.week(now)
end

function ChallengeService.expiresAt(period: ChallengeCatalog.Period, now: number): number
	if period == "daily" then
		return (RewardClaim.day(now) + 1) * 86400
	end
	return ((RewardClaim.week(now) + 1) * 7 - 3) * 86400
end

-- FNV-1a, so the selection is identical on every server and in tests.
local function hash(text: string): number
	local h = 2166136261
	for index = 1, #text do
		h = bit32.bxor(h, string.byte(text, index))
		h = (h * 16777619) % 4294967296
	end
	return h
end

type Slot = { PeriodId: string?, Progress: { [string]: number }, Claimed: { [string]: boolean } }

local PERIODS: { ChallengeCatalog.Period } = { "daily", "weekly" }

local function slot(profile: ProfileSchema.Profile, period: ChallengeCatalog.Period): Slot
	return if period == "daily" then profile.Challenges.Daily else profile.Challenges.Weekly
end

local CLASS_ORDER: { ChallengeConfig.ClassId } =
	{ "easyDaily", "normalDaily", "hardDaily", "weekly" }

-- The challenges active for `userId` in this period: for each class, `count` challenges drawn
-- without replacement by weight (Efraimidis-Spirakis keys from the hash), in class order.
function ChallengeService.active(
	period: ChallengeCatalog.Period,
	periodId: string,
	userId: number,
	pool: { ChallengeCatalog.ChallengeDef }?
): { ChallengeCatalog.ChallengeDef }
	local byClass: { [string]: { ChallengeCatalog.ChallengeDef } } = {}
	for _, def in pool or ChallengeCatalog.POOL do
		if def.period == period and (def.mode == nil or ModeCatalog.isPlayable(def.mode)) then
			byClass[def.class] = byClass[def.class] or {}
			table.insert(byClass[def.class], def)
		end
	end
	local salt = periodId .. ":" .. userId .. ":"
	local chosen = {}
	for _, classId in CLASS_ORDER do
		local candidates = byClass[classId]
		local class = ChallengeConfig.CLASSES[classId]
		if not candidates or not class then
			continue
		end
		local keyed = {}
		for _, def in candidates do
			local u = (hash(salt .. def.id) + 0.5) / 4294967296
			table.insert(keyed, { def = def, key = math.log(u) / def.weight })
		end
		table.sort(keyed, function(a, b)
			if a.key ~= b.key then
				return a.key > b.key
			end
			return a.def.id < b.def.id
		end)
		for index = 1, math.min(class.count, #keyed) do
			table.insert(chosen, keyed[index].def)
		end
	end
	return chosen
end

-- Starts fresh progress when a period changed. Earlier claims stay in the ledger.
function ChallengeService.roll(profile: ProfileSchema.Profile, now: number)
	for _, period: ChallengeCatalog.Period in PERIODS do
		local data = slot(profile, period)
		local id = ChallengeService.periodId(period, now)
		if data.PeriodId ~= id then
			data.PeriodId = id
			data.Progress = {}
			data.Claimed = {}
		end
	end
end

-- The progress key that marks `monster` as already counted for a DistinctMonster challenge.
function ChallengeService.monsterMarker(challengeId: string, monster: string): string
	return challengeId .. "@" .. monster
end

function ChallengeService.matchKey(matchId: string): string
	return "match:" .. matchId .. ":challenges"
end

-- Applies one settled match. `grants` is the settlement's Eligibility result for this player.
-- Returns the ids of challenges that completed with this match.
function ChallengeService.applyMatch(
	profile: ProfileSchema.Profile,
	userId: number,
	result: MatchResult.Result,
	grants: Eligibility.Grants,
	now: number,
	pool: { ChallengeCatalog.ChallengeDef }?
): { string }
	local completed = {}
	if
		not ProgressionPolicy.allowsMatch(result.matchType, "Challenges") or not grants.challenges
	then
		return completed
	end
	local entry = MatchResult.entryFor(result, userId)
	if not entry then
		return completed
	end
	if
		not RewardLedger.grant(profile, ChallengeService.matchKey(result.matchId), "match", {}, now)
	then
		return completed -- this match was already applied
	end
	ChallengeService.roll(profile, now)
	local facts = ChallengeEvents.fromMatch(result, entry)
	for _, period: ChallengeCatalog.Period in PERIODS do
		local data = slot(profile, period)
		for _, def in ChallengeService.active(period, data.PeriodId :: string, userId, pool) do
			if
				(def.mode and def.mode ~= facts.mode)
				or (def.monster and def.monster ~= facts.monster)
			then
				continue
			end
			local amount = facts.counts[def.event] or 0
			local before = data.Progress[def.id] or 0
			if amount <= 0 or before >= def.target then
				continue
			end
			if def.event == "DistinctMonster" then
				-- One count per monster per period: a marker beside the progress (reset with it).
				local marker = ChallengeService.monsterMarker(def.id, facts.monster)
				if data.Progress[marker] then
					continue
				end
				data.Progress[marker] = 1
				amount = 1
			end
			local after = math.min(def.target, before + amount)
			data.Progress[def.id] = after
			if after >= def.target then
				table.insert(completed, def.id)
			end
		end
	end
	table.sort(completed)
	return completed
end

-- `pass`: the running Battle Pass (when the season and the `battlePass` flag are live); the
-- class's Pass XP goes into it with the claim. Without one, no Pass XP is banked.
function ChallengeService.claim(
	profile: ProfileSchema.Profile,
	userId: number,
	challengeId: string,
	config: LiveConfig.Config,
	now: number,
	pool: { ChallengeCatalog.ChallengeDef }?,
	pass: BattlePass.Pass?
): RewardClaim.ClaimResult
	ChallengeService.roll(profile, now)
	local def = ChallengeCatalog.get(pool or ChallengeCatalog.POOL, challengeId)
	local period: ChallengeCatalog.Period = if def then def.period else "daily"
	local data = slot(profile, period)
	local key = string.format("challenge:%s:%s", tostring(data.PeriodId), challengeId)
	if not FeatureFlags.enabled(config.flags, "challenges") then
		return RewardClaim.denied(key, "challenge", "disabled")
	end
	if not def then
		return RewardClaim.denied(key, "challenge", "unknownChallenge")
	end
	local isActive = false
	for _, active in ChallengeService.active(period, data.PeriodId :: string, userId, pool) do
		if active.id == challengeId then
			isActive = true
		end
	end
	if not isActive then
		return RewardClaim.denied(key, "challenge", "notActive")
	end
	if (data.Progress[challengeId] or 0) < def.target then
		return RewardClaim.denied(key, "challenge", "incomplete")
	end
	if data.Claimed[challengeId] then
		return RewardClaim.denied(key, "challenge", "alreadyClaimed")
	end
	local result = RewardClaim.grant(profile, key, "challenge", def.rewards, now)
	if result.ok then
		data.Claimed[challengeId] = true
		local passXp = PassConfig.CHALLENGE_XP[def.class] or 0
		if pass and passXp > 0 then
			BattlePass.addXp(profile, pass, passXp)
			result.passXp = passXp
		end
	end
	return result
end

-- The active challenges this (already applied) match moved, with their progress now: the
-- postmatch's "challenge ticks". Read-only; reading it never progresses or pays anything.
function ChallengeService.touched(
	profile: ProfileSchema.Profile,
	userId: number,
	result: MatchResult.Result,
	pool: { ChallengeCatalog.ChallengeDef }?
): { ChallengeView }
	local list = {}
	local entry = MatchResult.entryFor(result, userId)
	if not entry or not ProgressionPolicy.allowsMatch(result.matchType, "Challenges") then
		return list
	end
	local facts = ChallengeEvents.fromMatch(result, entry)
	local now = result.endedAt
	for _, period: ChallengeCatalog.Period in PERIODS do
		local data = slot(profile, period)
		if data.PeriodId ~= ChallengeService.periodId(period, now) then
			continue -- the period rolled since this match; its progress is gone
		end
		for _, def in ChallengeService.active(period, data.PeriodId :: string, userId, pool) do
			if
				(def.mode and def.mode ~= facts.mode)
				or (def.monster and def.monster ~= facts.monster)
				or (facts.counts[def.event] or 0) <= 0
			then
				continue
			end
			if
				def.event == "DistinctMonster"
				and not data.Progress[ChallengeService.monsterMarker(def.id, facts.monster)]
			then
				continue
			end
			local progress = data.Progress[def.id] or 0
			table.insert(list, {
				id = def.id,
				period = period,
				event = def.event,
				progress = progress,
				target = def.target,
				complete = progress >= def.target,
				claimed = data.Claimed[def.id] == true,
				rewards = def.rewards,
				expiresAt = ChallengeService.expiresAt(period, now),
			})
		end
	end
	return list
end

-- What the Quests screen shows.
function ChallengeService.view(
	profile: ProfileSchema.Profile,
	userId: number,
	now: number,
	pool: { ChallengeCatalog.ChallengeDef }?
): { ChallengeView }
	ChallengeService.roll(profile, now)
	local list = {}
	for _, period: ChallengeCatalog.Period in PERIODS do
		local data = slot(profile, period)
		for _, def in ChallengeService.active(period, data.PeriodId :: string, userId, pool) do
			local progress = data.Progress[def.id] or 0
			table.insert(list, {
				id = def.id,
				period = period,
				event = def.event,
				progress = progress,
				target = def.target,
				complete = progress >= def.target,
				claimed = data.Claimed[def.id] == true,
				rewards = def.rewards,
				expiresAt = ChallengeService.expiresAt(period, now),
			})
		end
	end
	return list
end

return table.freeze(ChallengeService)
