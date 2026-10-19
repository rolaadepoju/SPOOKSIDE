--!strict
-- Membership round bonuses (Entitlements/MembershipBonus): RolaWorks group +10% Coins, Roblox
-- Premium +10% Account XP, from eligible public rewarded rounds only, computed once from the
-- round's own reward and paid inside the base grant (so a retried settlement never pays twice).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)
local Fixtures = require(script.Parent.Fixtures)

local MatchResult = require(Shared.Match.MatchResult)
local MatchSettlement = require(Shared.Profile.MatchSettlement)
local MembershipBonus = require(Shared.Entitlements.MembershipBonus)
local ProfileSchema = require(Shared.Profile.ProfileSchema)

local PLAYER = { level = 12, graduated = true }
local T = 20402 * 86400 + 600

local function lobby(matchType: string, id: string, players: number): MatchResult.Result
	local entries = {}
	for userId = 1, players do
		table.insert(
			entries,
			Fixtures.entry(userId, { score = 100 - userId, possession = 20, grabs = 3 })
		)
	end
	return MatchResult.freeze(
		Fixtures.result(matchType, entries, { matchId = id, startedAt = T - 240, endedAt = T })
	)
end

local function settle(result: MatchResult.Result, membership: MembershipBonus.Membership?)
	local profile = Fixtures.onboarded(ProfileSchema.default())
	local summary = MatchSettlement.settle(profile, result, 1, PLAYER, nil, T, {
		membership = membership,
	})
	return profile, summary
end

return {
	["no membership pays exactly the match formula"] = function()
		local result = lobby("Casual", "m-mem-0001", 8)
		local profile, summary = settle(result, { groupMember = false, premium = false })
		local rewards = summary.rewards :: any
		Expect.truthy(rewards ~= nil, "a public round pays")
		Expect.equal(profile.Wallet.Coins, rewards.coins)
		Expect.equal(profile.Progression.LifetimeXP, rewards.xp)
		Expect.equal(summary.membershipBonus, nil)
	end,

	["group members get +10% Coins (rounded down) and no extra XP"] = function()
		local result = lobby("Casual", "m-mem-0002", 8)
		local profile, summary = settle(result, { groupMember = true, premium = false })
		local rewards = summary.rewards :: any
		local bonus = summary.membershipBonus :: any
		Expect.equal(bonus.coins, math.floor(rewards.coins * 0.10))
		Expect.equal(bonus.xp, 0)
		Expect.equal(profile.Wallet.Coins, rewards.coins + bonus.coins)
		Expect.equal(profile.Progression.LifetimeXP, rewards.xp)
	end,

	["Premium members get +10% Account XP and no extra Coins"] = function()
		local result = lobby("Casual", "m-mem-0003", 8)
		local profile, summary = settle(result, { groupMember = false, premium = true })
		local rewards = summary.rewards :: any
		local bonus = summary.membershipBonus :: any
		Expect.equal(bonus.xp, math.floor(rewards.xp * 0.10))
		Expect.equal(bonus.coins, 0)
		Expect.equal(profile.Wallet.Coins, rewards.coins)
		Expect.equal(profile.Progression.LifetimeXP, rewards.xp + bonus.xp)
	end,

	["both bonuses apply together, each to its own metric"] = function()
		local result = lobby("Casual", "m-mem-0004", 8)
		local profile, summary = settle(result, { groupMember = true, premium = true })
		local rewards = summary.rewards :: any
		Expect.equal(profile.Wallet.Coins, rewards.coins + math.floor(rewards.coins * 0.10))
		Expect.equal(profile.Progression.LifetimeXP, rewards.xp + math.floor(rewards.xp * 0.10))
	end,

	["a retried settlement never pays the bonus twice"] = function()
		local result = lobby("Casual", "m-mem-0005", 8)
		local profile = Fixtures.onboarded(ProfileSchema.default())
		local membership = { groupMember = true, premium = true }
		MatchSettlement.settle(profile, result, 1, PLAYER, nil, T, { membership = membership })
		local coins, xp = profile.Wallet.Coins, profile.Progression.LifetimeXP
		local again = MatchSettlement.settle(
			profile,
			result,
			1,
			PLAYER,
			nil,
			T + 5,
			{ membership = membership }
		)
		Expect.truthy(again.alreadySettled, "the base key guards the replay")
		Expect.equal(profile.Wallet.Coins, coins)
		Expect.equal(profile.Progression.LifetimeXP, xp)
	end,

	["Mastery and Pass XP are untouched by membership"] = function()
		local result = lobby("Casual", "m-mem-0006", 8)
		local plain, plainSummary = settle(result, nil)
		local member, memberSummary = settle(result, { groupMember = true, premium = true })
		Expect.equal(
			memberSummary.mastery and memberSummary.mastery.xpAfter,
			plainSummary.mastery and plainSummary.mastery.xpAfter
		)
		Expect.equal(memberSummary.passXp, plainSummary.passXp)
		Expect.equal(member.Ranked.MMR, plain.Ranked.MMR)
	end,

	["uncontested practice pays no membership bonus"] = function()
		local grants = {
			official = true,
			xp = true,
			coins = true,
			practice = true,
			onboarding = false,
		} :: any
		Expect.equal(
			MembershipBonus.compute(
				grants,
				{ xp = 100, coins = 100 },
				{ groupMember = true, premium = true }
			),
			nil
		)
	end,

	["Yard onboarding pays no membership bonus"] = function()
		local grants = {
			official = true,
			xp = true,
			coins = false,
			practice = false,
			onboarding = true,
		} :: any
		Expect.equal(
			MembershipBonus.compute(
				grants,
				{ xp = 100, coins = 0 },
				{ groupMember = true, premium = true }
			),
			nil
		)
	end,

	["withheld Coins are never multiplied"] = function()
		local grants = {
			official = true,
			xp = true,
			coins = false,
			practice = false,
			onboarding = false,
		} :: any
		local bonus = MembershipBonus.compute(
			grants,
			{ xp = 100, coins = 0 },
			{ groupMember = true, premium = false }
		)
		Expect.equal(bonus, nil)
	end,

	["relay records decode only well-formed facts"] = function()
		Expect.equal(MembershipBonus.decode(nil), nil)
		Expect.equal(MembershipBonus.decode({ g = "yes", p = true }), nil)
		local decoded = MembershipBonus.decode(MembershipBonus.encode({
			groupMember = true,
			premium = false,
		})) :: any
		Expect.equal(decoded.groupMember, true)
		Expect.equal(decoded.premium, false)
	end,
}
