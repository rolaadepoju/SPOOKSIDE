--!strict
-- Level curve, the LOCKED milestones, Mastery (one cumulative representation) and settlement
-- levelling, reconciled with routing (graduation pending) and the platform Mastery sync.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)
local Fixtures = require(script.Parent.Fixtures)

local LiveConfig = require(Shared.Flags.LiveConfig)
local MatchResult = require(Shared.Match.MatchResult)
local MatchSettlement = require(Shared.Profile.MatchSettlement)
local MonsterMastery = require(Shared.Meta.MonsterMastery)
local PlayerRouting = require(Shared.Routing.PlayerRouting)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local Progression = require(Shared.Profile.Progression)

local CONFIG = Progression.CONFIG

local function xpToLevel(level: number): number
	local needed = 0
	for at = 1, level - 1 do
		needed += Progression.xpToNext(at)
	end
	return needed
end

local function casual(id: string, monster: string?)
	return MatchResult.freeze(Fixtures.result("Casual", {
		Fixtures.entry(7, { score = 45, possession = 45, monster = monster }),
		Fixtures.entry(2, { score = 10, possession = 10 }),
	}, { matchId = id }))
end

return {
	["milestones stay at their LOCKED levels and every reader shares them"] = function()
		Expect.equal(CONFIG.GRADUATION_LEVEL, 5)
		Expect.equal(CONFIG.RANKED_LEVEL, 10)
		Expect.equal(PlayerRouting.GRADUATION_LEVEL, CONFIG.GRADUATION_LEVEL)
		Expect.equal(LiveConfig.default().settings.ranked.minLevel, CONFIG.RANKED_LEVEL)
	end,

	["the level curve never falls and then caps"] = function()
		Expect.equal(Progression.xpToNext(1), CONFIG.LEVEL_TABLE[1])
		for level = 2, CONFIG.MAX_LEVEL do
			Expect.truthy(Progression.xpToNext(level) >= Progression.xpToNext(level - 1))
		end
		Expect.equal(Progression.xpToNext(CONFIG.MAX_LEVEL), CONFIG.TAIL_CAP)
		Expect.equal(Progression.totalXpFor(1), 0)
		Expect.equal(Progression.totalXpFor(3), Progression.xpToNext(1) + Progression.xpToNext(2))
	end,

	["banked XP converts into levels and keeps the remainder"] = function()
		local profile = ProfileSchema.default()
		profile.Progression.XP = xpToLevel(3) + 7
		local levels = Progression.applyLevels(profile)
		Expect.equal(levels.from, 1)
		Expect.equal(levels.to, 3)
		Expect.equal(profile.Progression.XP, 7)
		Expect.falsy(levels.reachedGraduation)
	end,

	["reaching Level 5 leaves graduation pending for the Hub sequence"] = function()
		local profile = Fixtures.onboarded(ProfileSchema.default())
		profile.Progression.XP = xpToLevel(CONFIG.GRADUATION_LEVEL)
		local levels = Progression.applyLevels(profile)
		Expect.truthy(levels.reachedGraduation)
		-- Regression: settlement must not set the flag itself, or the Hub never runs the sequence.
		Expect.falsy(profile.Beginner.Graduated)
		Expect.truthy(Progression.graduationPending(profile))
		local facts = PlayerRouting.factsFromProfile(profile, false, nil)
		local route = PlayerRouting.onJoin(facts)
		Expect.equal(route.reason, "graduationPending")
		Expect.truthy(route.runGraduation)
		Expect.truthy(PlayerRouting.completeGraduation(profile, 42))
		Expect.equal(profile.Beginner.GraduatedAt, 42)
		Expect.falsy(Progression.graduationPending(profile))
		Expect.falsy(Progression.applyLevels(profile).reachedGraduation, "no new XP, no change")
	end,

	["levelling stops at the maximum level"] = function()
		local profile = ProfileSchema.default()
		profile.Progression.XP = 10 ^ 9
		Expect.equal(Progression.applyLevels(profile).to, CONFIG.MAX_LEVEL)
		Expect.truthy(profile.Progression.XP > 0, "XP past the cap stays banked")
	end,

	["mastery is cumulative: settlement levels it and the platform sync keeps the level"] = function()
		local profile = ProfileSchema.default()
		local result = MonsterMastery.addXp(profile, "ghost", MonsterMastery.LEVEL_XP[1] + 1)
		Expect.equal(result.from, 1)
		Expect.equal(result.to, 2)
		Expect.equal(profile.MonsterMastery.ghost.XP, MonsterMastery.LEVEL_XP[1] + 1)
		MonsterMastery.addXp(profile, "ghost", -500)
		Expect.equal(profile.MonsterMastery.ghost.XP, MonsterMastery.LEVEL_XP[1] + 1)
		-- Regression: the post-match sync recomputes from XP and must agree with settlement.
		Expect.equal(MonsterMastery.sync(profile, "ghost"), 2)
		Expect.equal(profile.MonsterMastery.ghost.Level, 2)
	end,

	["a monster added after the profile was created gets a Mastery track"] = function()
		local profile = ProfileSchema.default()
		local result = MonsterMastery.addXp(profile, "future_monster_9", 10)
		Expect.equal(result.to, 1)
		Expect.equal(profile.MonsterMastery.future_monster_9.XP, 10)
	end,

	["settlement levels the player and Mastery once, even when settled twice"] = function()
		local profile = ProfileSchema.default()
		profile.Progression.XP = Progression.xpToNext(1) - 1
		local player = { level = 1, graduated = false }
		local first = MatchSettlement.settle(profile, casual("m-prog-1"), 7, player, nil, 1)
		local levels = first.levels
		assert(levels, "XP grants level the player")
		Expect.equal(levels.from, 1)
		Expect.truthy(levels.to >= 2)
		local mastery = first.mastery
		assert(mastery, "official matches grant Mastery")
		Expect.equal(
			profile.MonsterMastery[mastery.monster].Level,
			MonsterMastery.levelFor(profile.MonsterMastery[mastery.monster].XP)
		)
		Expect.equal(first.passXp, nil, "no running pass: no Pass XP banked")
		local level, xp = profile.Progression.Level, profile.Progression.XP
		local masteryXp = profile.MonsterMastery[mastery.monster].XP
		local second = MatchSettlement.settle(profile, casual("m-prog-1"), 7, player, nil, 2)
		Expect.truthy(second.alreadySettled)
		Expect.equal(second.levels, nil)
		Expect.equal(profile.Progression.Level, level)
		Expect.equal(profile.Progression.XP, xp)
		Expect.equal(profile.MonsterMastery[mastery.monster].XP, masteryXp)
	end,
}
