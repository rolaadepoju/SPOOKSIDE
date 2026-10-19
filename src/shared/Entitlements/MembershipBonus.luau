--!strict
-- Membership round bonuses (owner launch directive, 2026-10-19):
--   * RolaWorks group members: +10% Coins from an eligible public rewarded round.
--   * Roblox Premium members: +10% Account XP from an eligible public rewarded round.
-- Both may apply together (they move different metrics).
--
-- The bonus is computed ONCE from the round's eligible base reward (the MatchRewards breakdown,
-- live scales included), rounded down, and granted inside the match's base grant, so the base
-- grant's ledger key makes it exactly-once across retries and relays. It never touches Mastery,
-- Ranked rating, Pass XP, first-of-the-day bonuses, purchased Coins, daily/weekly claims, First
-- Night or admin grants: none of those pass through here.
--
-- Membership is a FRESH SERVER FACT. The match server resolves it before the synchronous
-- settlement mutation (Server/Match/MatchService) and hands the verified booleans in; nothing is
-- saved on the profile and a failed or stale lookup simply pays no bonus.

local Shared = script.Parent.Parent
local Eligibility = require(Shared.Match.Eligibility)

export type Membership = {
	groupMember: boolean, -- RolaWorks member, verified by the server this settlement
	premium: boolean, -- Roblox Premium, verified by the server this settlement
}

export type Bonus = {
	coins: number, -- extra Coins (group)
	xp: number, -- extra Account XP (Premium)
	groupMember: boolean,
	premium: boolean,
}

local MembershipBonus = {}

MembershipBonus.GROUP_COIN_RATE = 0.10
MembershipBonus.PREMIUM_XP_RATE = 0.10

-- Whether this round's grants qualify at all: an official (public) rewarded round that is not
-- uncontested practice or Yard onboarding. Custom never reaches settlement (ProgressionPolicy).
function MembershipBonus.eligible(grants: Eligibility.Grants): boolean
	return grants.official and not grants.practice and not grants.onboarding
end

-- The bonus on top of `base` (the round's own XP and Coins). Nil membership pays nothing.
function MembershipBonus.compute(
	grants: Eligibility.Grants,
	base: { xp: number, coins: number },
	membership: Membership?
): Bonus?
	if membership == nil or not MembershipBonus.eligible(grants) then
		return nil
	end
	local coins = 0
	if membership.groupMember and grants.coins then
		coins = math.floor(math.max(0, base.coins) * MembershipBonus.GROUP_COIN_RATE)
	end
	local xp = 0
	if membership.premium and grants.xp then
		xp = math.floor(math.max(0, base.xp) * MembershipBonus.PREMIUM_XP_RATE)
	end
	if coins == 0 and xp == 0 then
		return nil
	end
	return {
		coins = coins,
		xp = xp,
		groupMember = membership.groupMember,
		premium = membership.premium,
	}
end

-- Reads a relayed membership record (untrusted shape); nil when malformed.
function MembershipBonus.decode(raw: any): Membership?
	if typeof(raw) ~= "table" then
		return nil
	end
	if typeof(raw.g) ~= "boolean" or typeof(raw.p) ~= "boolean" then
		return nil
	end
	return { groupMember = raw.g, premium = raw.p }
end

function MembershipBonus.encode(membership: Membership?): { g: boolean, p: boolean }?
	if membership == nil then
		return nil
	end
	return { g = membership.groupMember, p = membership.premium }
end

return table.freeze(MembershipBonus)
