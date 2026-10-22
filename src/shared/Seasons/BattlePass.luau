--!strict
-- Battle Pass (PRODUCT_BLUEPRINT.md §10–11). A pass belongs to one season and has a Free track and
-- a Premium track. Pass XP comes from official matches (Profile/MatchSettlement) and challenges;
-- tiers are cumulative XP thresholds. Both tracks are cosmetic/progression only: a pass may
-- never grant an attack or anything competitive (`validate`).
--
-- Profile fields (schema v1): `BattlePass.SeasonId`, `.XP`, `.Premium` (PremiumOwned for that
-- season), `.ClaimedFree` / `.ClaimedPremium` (tier → true). A new season resets those fields;
-- history is preserved in the ledger, whose keys are season-scoped and never removed:
--   bp:<SeasonId>:<tier>:free | bp:<SeasonId>:<tier>:premium    claims
--   bp:<SeasonId>:premium                                       ownership (purchase receipt)

local Shared = script.Parent.Parent
local FeatureFlags = require(Shared.Flags.FeatureFlags)
local LiveConfig = require(Shared.Flags.LiveConfig)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local RewardClaim = require(Shared.Entitlements.RewardClaim)
local RewardLedger = require(Shared.Profile.RewardLedger)

export type Track = "free" | "premium"

export type Tier = {
	tier: number,
	xp: number, -- cumulative Pass XP to reach this tier
	free: RewardLedger.Rewards?,
	premium: RewardLedger.Rewards?,
}

export type Pass = {
	id: string, -- BattlePassId
	seasonId: string,
	tiers: { Tier }, -- ordered, tier n at index n
	startsAt: number?,
	endsAt: number?,
}

export type Progress = {
	seasonId: string,
	tier: number,
	xp: number,
	nextTierXp: number?,
	premiumOwned: boolean,
}

local BattlePass = {}

-- Runtime passes carry the authoritative UTC window. Unscheduled pure fixtures have no window.
function BattlePass.active(pass: Pass, now: number?): boolean
	if pass.startsAt == nil and pass.endsAt == nil then
		return true
	end
	return now ~= nil
		and (pass.startsAt == nil or now >= pass.startsAt)
		and (pass.endsAt == nil or now < pass.endsAt)
end

function BattlePass.validate(pass: Pass): { string }
	local problems = {}
	local lastXp = -1
	for index, tier in pass.tiers do
		if tier.tier ~= index then
			table.insert(problems, "tier " .. index .. " out of order")
		end
		if tier.xp <= lastXp then
			table.insert(problems, "tier " .. index .. " xp must increase")
		end
		lastXp = tier.xp
		for _, track in { tier.free, tier.premium } do
			if track then
				for _, problem in RewardClaim.problems(track, false) do
					table.insert(problems, string.format("tier %d: %s", index, problem))
				end
			end
		end
	end
	return problems
end

-- Highest tier reached with `xp` (0 before tier 1).
function BattlePass.tierFor(pass: Pass, xp: number): number
	local reached = 0
	for _, tier in pass.tiers do
		if xp >= tier.xp then
			reached = tier.tier
		else
			break
		end
	end
	return reached
end

-- Moves the profile onto `pass`'s season. Returns true when it rolled over (fresh XP and claims;
-- earlier seasons' ledger entries stay as the historical record).
function BattlePass.ensureSeason(profile: ProfileSchema.Profile, pass: Pass): boolean
	local data = profile.BattlePass
	if data.SeasonId == pass.seasonId then
		return false
	end
	-- Keep the finished pass's record (Seasons/PassCatalog archives its earned rewards and a
	-- delayed premium receipt for it still grants): a rollover never loses what was earned.
	local previous = data.SeasonId
	if previous and data.History and data.History[previous] == nil then
		data.History[previous] = {
			XP = data.XP,
			Premium = data.Premium,
			ClaimedFree = data.ClaimedFree,
			ClaimedPremium = data.ClaimedPremium,
		}
	end
	data.SeasonId = pass.seasonId
	data.XP = 0
	data.Premium = false
	data.ClaimedFree = {}
	data.ClaimedPremium = {}
	return true
end

function BattlePass.progress(profile: ProfileSchema.Profile, pass: Pass): Progress
	local data = profile.BattlePass
	local xp = if data.SeasonId == pass.seasonId then data.XP else 0
	local tier = BattlePass.tierFor(pass, xp)
	local nextTier = pass.tiers[tier + 1]
	return {
		seasonId = pass.seasonId,
		tier = tier,
		xp = xp,
		nextTierXp = if nextTier then nextTier.xp else nil,
		premiumOwned = data.SeasonId == pass.seasonId and data.Premium,
	}
end

function BattlePass.claimKey(seasonId: string, tier: number, track: Track): string
	return string.format("bp:%s:%d:%s", seasonId, tier, track)
end

function BattlePass.claim(
	profile: ProfileSchema.Profile,
	pass: Pass,
	tierNumber: number,
	track: Track,
	config: LiveConfig.Config,
	now: number
): RewardClaim.ClaimResult
	local key = BattlePass.claimKey(pass.seasonId, tierNumber, track)
	local data = profile.BattlePass
	if not FeatureFlags.enabled(config.flags, "battlePass") then
		return RewardClaim.denied(key, "battlePass", "disabled")
	end
	if not BattlePass.active(pass, now) then
		return RewardClaim.denied(key, "battlePass", "wrongSeason")
	end
	if data.SeasonId ~= pass.seasonId then
		return RewardClaim.denied(key, "battlePass", "wrongSeason")
	end
	local tier = pass.tiers[tierNumber]
	if not tier then
		return RewardClaim.denied(key, "battlePass", "unknownTier")
	end
	if BattlePass.tierFor(pass, data.XP) < tierNumber then
		return RewardClaim.denied(key, "battlePass", "tierLocked")
	end
	local rewards = if track == "premium" then tier.premium else tier.free
	if not rewards then
		return RewardClaim.denied(key, "battlePass", "noReward")
	end
	if track == "premium" and not data.Premium then
		return RewardClaim.denied(key, "battlePass", "premiumRequired")
	end
	local claimed = if track == "premium" then data.ClaimedPremium else data.ClaimedFree
	if claimed[tostring(tierNumber)] then
		return RewardClaim.denied(key, "battlePass", "alreadyClaimed")
	end
	local result = RewardClaim.grant(profile, key, "battlePass", rewards, now)
	if result.ok then
		claimed[tostring(tierNumber)] = true
	end
	return result
end

-- Records Premium track ownership for the pass's season. `receiptKey` is the purchase receipt id
-- (ProcessReceipt), so a re-delivered receipt never double-processes.
function BattlePass.grantPremium(
	profile: ProfileSchema.Profile,
	pass: Pass,
	receiptKey: string,
	now: number
): RewardClaim.ClaimResult
	BattlePass.ensureSeason(profile, pass)
	local result = RewardClaim.grant(profile, "purchase:" .. receiptKey, "purchase", {}, now)
	if result.ok then
		RewardLedger.grant(profile, "bp:" .. pass.seasonId .. ":premium", "battlePass", {}, now)
		profile.BattlePass.Premium = true
	end
	return result
end

-- Adds Pass XP (challenge rewards; match XP is added by MatchSettlement).
function BattlePass.addXp(
	profile: ProfileSchema.Profile,
	pass: Pass,
	amount: number,
	now: number?
): number
	if not BattlePass.active(pass, now) then
		return 0
	end
	BattlePass.ensureSeason(profile, pass)
	if amount > 0 then
		local granted = math.floor(amount)
		profile.BattlePass.XP += granted
		return granted
	end
	return 0
end

return table.freeze(BattlePass)
