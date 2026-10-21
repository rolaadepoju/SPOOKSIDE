--!strict
-- Analytics payloads for economy balancing (docs/architecture/ECONOMY.md §14), built from
-- authoritative server data only: a settlement Summary, a claim result, a spend. Pure, so the
-- payloads are tested against their AnalyticsEvents contracts. Carries no personal data beyond
-- the UserId, and every economy event names the economy version that produced it.

local Shared = script.Parent.Parent
local BattlePass = require(Shared.Seasons.BattlePass)
local EconomyConfig = require(Shared.Economy.EconomyConfig)
local MatchResult = require(Shared.Match.MatchResult)
local MatchSettlement = require(Shared.Profile.MatchSettlement)
local RewardClaim = require(Shared.Entitlements.RewardClaim)
local RewardLedger = require(Shared.Profile.RewardLedger)

export type Event = { name: string, payload: { [string]: any } }

local EconomyAnalytics = {}

local function round3(x: number): number
	return math.floor(x * 1000 + 0.5) / 1000
end

-- Events for one player's settlement: the reward breakdown (even when nothing was earned, so
-- AFK and passive classifications are visible), what was earned, and level-ups. Nothing for a
-- replayed settlement. `balance` is the wallet after the grant (Roblox's economy endingBalance).
function EconomyAnalytics.forSettlement(
	result: MatchResult.Result,
	userId: number,
	summary: MatchSettlement.Summary,
	balance: number?
): { Event }
	local events: { Event } = {}
	if summary.alreadySettled or not summary.grants.official then
		return events
	end
	local entry = MatchResult.entryFor(result, userId)
	if not entry then
		return events
	end
	local version = EconomyConfig.VERSION
	local rewards = summary.rewards
	local paidXp = if rewards and summary.grants.xp then rewards.xp else 0
	local paidCoins = if rewards and summary.grants.coins then rewards.coins else 0
	table.insert(events, {
		name = "match_rewards",
		payload = {
			matchId = result.matchId,
			userId = userId,
			matchType = result.matchType,
			placement = entry.placement,
			participation = entry.participation,
			xp = paidXp,
			coins = paidCoins,
			baseXp = if rewards then rewards.baseXp else 0,
			placementXp = if rewards then rewards.placementXp else 0,
			objectiveXp = if rewards then rewards.objectiveXp else 0,
			engagement = if rewards then round3(rewards.engagement) else 0,
			timeFactor = if rewards then round3(rewards.timeFactor) else 0,
			economyVersion = version,
			masteryXp = if rewards and summary.mastery then rewards.masteryXp else nil,
			passXp = summary.passXp,
			monster = entry.monster,
			xpModifier = if rewards and rewards.xpModifier ~= 1 then rewards.xpModifier else nil,
			coinModifier = if rewards and rewards.coinModifier ~= 1
				then rewards.coinModifier
				else nil,
			beginner = if result.beginner then true else nil,
		},
	})
	if paidXp > 0 or paidCoins > 0 then
		table.insert(events, {
			name = "economy_earned",
			payload = {
				userId = userId,
				source = "match",
				xp = paidXp,
				coins = paidCoins,
				economyVersion = version,
				passXp = summary.passXp,
				balance = balance,
			},
		})
	end
	local levels = summary.levels
	if levels and levels.to > levels.from then
		table.insert(events, {
			name = "level_up",
			payload = { userId = userId, fromLevel = levels.from, toLevel = levels.to },
		})
	end
	local mastery = summary.mastery
	if mastery and mastery.to > mastery.from then
		table.insert(events, {
			name = "mastery_level_up",
			payload = {
				userId = userId,
				monster = mastery.monster,
				fromLevel = mastery.from,
				toLevel = mastery.to,
				candles = mastery.candlesAfter,
			},
		})
	end
	return events
end

-- `battle_pass_progress` when Pass XP moved the player into a new tier (`before`/`after` are the
-- pass XP around the grant).
function EconomyAnalytics.forPassProgress(
	userId: number,
	pass: BattlePass.Pass,
	before: number,
	after: number
): { Event }
	local from, to = BattlePass.tierFor(pass, before), BattlePass.tierFor(pass, after)
	if to <= from then
		return {}
	end
	return {
		{
			name = "battle_pass_progress",
			payload = { userId = userId, seasonId = pass.seasonId, tier = to },
		},
	}
end

-- Events for a claim (Daily, Playtime, Premium, group, promo, Battle Pass, challenge, Mastery).
-- `balance` is the wallet after the claim.
function EconomyAnalytics.forClaim(
	userId: number,
	result: RewardClaim.ClaimResult,
	balance: number?
): { Event }
	if not result.ok then
		return {
			{
				name = "reward_denied",
				payload = {
					userId = userId,
					source = result.source,
					reason = tostring(result.reason),
				},
			},
		}
	end
	local rewards: RewardLedger.Rewards = result.rewards or {}
	local events: { Event } = {
		{ name = "reward_claimed", payload = RewardClaim.analytics(userId, result) },
		{
			name = "economy_earned",
			payload = {
				userId = userId,
				source = result.source,
				xp = rewards.xp or 0,
				coins = rewards.coins or 0,
				economyVersion = EconomyConfig.VERSION,
				passXp = result.passXp,
				key = result.key,
				balance = balance,
			},
		},
	}
	local levels = result.levels
	if levels and levels.to > levels.from then
		table.insert(events, {
			name = "level_up",
			payload = { userId = userId, fromLevel = levels.from, toLevel = levels.to },
		})
	end
	return events
end

-- Events for a successful Coin spend. `balance` is the wallet after it.
function EconomyAnalytics.forSpend(
	userId: number,
	sink: string,
	itemId: string,
	coins: number,
	balance: number?
): { Event }
	return {
		{
			name = "economy_spent",
			payload = {
				userId = userId,
				sink = sink,
				coins = coins,
				itemId = itemId,
				economyVersion = EconomyConfig.VERSION,
				balance = balance,
			},
		},
	}
end

return table.freeze(EconomyAnalytics)
