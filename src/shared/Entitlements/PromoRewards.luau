--!strict
-- Promotional rewards: launch rewards, promo codes, anniversaries, creator campaigns, community
-- milestones, live events and Ranked season rewards share one campaign shape, one eligibility
-- check and one idempotent ledger claim with provenance. Examples of campaign keys:
--   promo:Launch2026   group:FoundingReward   season:S1:Gold   creator:Campaign01
--
-- Codes are matched server-side against the campaign list (case- and space-insensitive). A code
-- only identifies a campaign; it never carries the reward. Campaign data is server config, not
-- client input; the default list is empty until real campaigns are scheduled.

local Shared = script.Parent.Parent
local FeatureFlags = require(Shared.Flags.FeatureFlags)
local LiveConfig = require(Shared.Flags.LiveConfig)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local RewardClaim = require(script.Parent.RewardClaim)
local RewardLedger = require(Shared.Profile.RewardLedger)

export type Campaign = {
	key: string, -- the ledger key, unique forever (e.g. "promo:Launch2026")
	source: RewardLedger.Source, -- provenance: code, creator, event, anniversary, rankedSeason...
	rewards: RewardLedger.Rewards,
	code: string?, -- redeemable code text, if this campaign is code-based
	opensAt: number?,
	closesAt: number?,
	eventId: string?, -- requires this live event to be active
	minLevel: number?,
	requiresGroup: boolean?,
	minPeakRankOrder: number?, -- Ranked season rewards: RankedMath.rankOrder of the season peak
	seasonId: string?, -- Ranked season rewards: the season the peak must belong to
}

-- Server facts about the claimant.
export type PlayerFacts = {
	level: number,
	groupMember: boolean, -- verified by the server this session
	rankedSeasonId: string?,
	peakRankOrder: number?,
}

local PromoRewards = {}

PromoRewards.CAMPAIGNS = table.freeze({} :: { Campaign })

local function normalizeCode(text: unknown): string?
	if typeof(text) ~= "string" or #text > 32 then
		return nil
	end
	local compact = string.upper(string.gsub(text, "[%s%-_]", "") :: string)
	if #compact < 4 or not string.match(compact, "^[%w]+$") then
		return nil
	end
	return compact
end

PromoRewards.normalizeCode = normalizeCode

-- Problems with a campaign list (run at server start and in specs).
function PromoRewards.validate(campaigns: { Campaign }): { string }
	local problems = {}
	local keys: { [string]: boolean } = {}
	local codes: { [string]: boolean } = {}
	for _, campaign in campaigns do
		if #campaign.key == 0 or #campaign.key > 128 or keys[campaign.key] then
			table.insert(problems, "bad or duplicate key " .. campaign.key)
		end
		keys[campaign.key] = true
		if campaign.code then
			local code = normalizeCode(campaign.code)
			if not code or codes[code] then
				table.insert(problems, "bad or duplicate code in " .. campaign.key)
			else
				codes[code] = true
			end
		end
		for _, problem in RewardClaim.problems(campaign.rewards, false) do
			table.insert(problems, campaign.key .. ": " .. problem)
		end
	end
	return problems
end

-- Why `facts` may not claim `campaign` now, or nil.
function PromoRewards.ineligibility(
	campaign: Campaign,
	facts: PlayerFacts,
	config: LiveConfig.Config,
	now: number
): string?
	if
		(campaign.opensAt and now < campaign.opensAt)
		or (campaign.closesAt and now > campaign.closesAt)
	then
		return "outsideWindow"
	end
	if campaign.eventId and not LiveConfig.eventActive(config, campaign.eventId) then
		return "eventInactive"
	end
	if campaign.minLevel and facts.level < campaign.minLevel then
		return "levelTooLow"
	end
	if campaign.requiresGroup and not facts.groupMember then
		return "notGroupMember"
	end
	if campaign.minPeakRankOrder then
		if
			campaign.seasonId ~= facts.rankedSeasonId
			or (facts.peakRankOrder or 0) < campaign.minPeakRankOrder
		then
			return "rankNotReached"
		end
	end
	return nil
end

function PromoRewards.claim(
	profile: ProfileSchema.Profile,
	campaign: Campaign,
	facts: PlayerFacts,
	config: LiveConfig.Config,
	now: number
): RewardClaim.ClaimResult
	if not FeatureFlags.enabled(config.flags, "promoRewards") then
		return RewardClaim.denied(campaign.key, campaign.source, "disabled")
	end
	local why = PromoRewards.ineligibility(campaign, facts, config, now)
	if why then
		return RewardClaim.denied(campaign.key, campaign.source, why)
	end
	return RewardClaim.grant(profile, campaign.key, campaign.source, campaign.rewards, now)
end

-- A player typed a promo code. A known code outside its window says which side of it the player
-- is on ("codeNotActive" before it opens, "codeExpired" after it closes); anything else is
-- "invalidCode", the same answer for a wrong code and a code that does not exist yet.
function PromoRewards.redeem(
	profile: ProfileSchema.Profile,
	text: unknown,
	facts: PlayerFacts,
	config: LiveConfig.Config,
	now: number,
	campaigns: { Campaign }?
): RewardClaim.ClaimResult
	local code = normalizeCode(text)
	if code then
		for _, campaign in campaigns or PromoRewards.CAMPAIGNS do
			if campaign.code and normalizeCode(campaign.code) == code then
				if FeatureFlags.enabled(config.flags, "promoRewards") then
					if campaign.opensAt and now < campaign.opensAt then
						return RewardClaim.denied(campaign.key, campaign.source, "codeNotActive")
					elseif campaign.closesAt and now > campaign.closesAt then
						return RewardClaim.denied(campaign.key, campaign.source, "codeExpired")
					end
				end
				return PromoRewards.claim(profile, campaign, facts, config, now)
			end
		end
	end
	return RewardClaim.denied("code:invalid", "code", "invalidCode")
end

return table.freeze(PromoRewards)
