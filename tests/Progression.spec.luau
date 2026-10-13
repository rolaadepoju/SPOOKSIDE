--!strict
-- Level and Mastery curves, the LOCKED graduation milestone and settlement levelling.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)
local Fixtures = require(script.Parent.Fixtures)

local MatchResult = require(Shared.Match.MatchResult)
local MatchSettlement = require(Shared.Profile.MatchSettlement)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local Progression = require(Shared.Profile.Progression)

local CONFIG = Progression.CONFIG

return {
	["milestones stay at their LOCKED levels"] = function()
		Expect.equal(CONFIG.GRADUATION_LEVEL, 5)
		Expect.equal(CONFIG.RANKED_LEVEL, 10)
	end,

	["the level curve rises and then caps"] = function()
		Expect.equal(Progression.xpToNext(1), CONFIG.LEVEL_BASE)
		Expect.truthy(Progression.xpToNext(2) > Progression.xpToNext(1))
		Expect.equal(Progression.xpToNext(CONFIG.MAX_LEVEL), CONFIG.LEVEL_CAP_XP)
	end,

	["banked XP converts into levels and keeps the remainder"] = function()
		local profile = ProfileSchema.default()
		profile.Progression.XP = Progression.xpToNext(1) + Progression.xpToNext(2) + 7
		local levels = Progression.applyLevels(profile, 100)
		Expect.equal(levels.from, 1)
		Expect.equal(levels.to, 3)
		Expect.equal(profile.Progression.XP, 7)
		Expect.falsy(levels.graduatedNow)
		Expect.falsy(profile.Beginner.Graduated)
	end,

	["reaching level 5 graduates once and records when"] = function()
		local profile = ProfileSchema.default()
		local needed = 0
		for level = 1, CONFIG.GRADUATION_LEVEL - 1 do
			needed += Progression.xpToNext(level)
		end
		profile.Progression.XP = needed
		local first = Progression.applyLevels(profile, 42)
		Expect.equal(first.to, CONFIG.GRADUATION_LEVEL)
		Expect.truthy(first.graduatedNow)
		Expect.equal(profile.Beginner.GraduatedAt, 42)
		local again = Progression.applyLevels(profile, 99)
		Expect.falsy(again.graduatedNow, "graduation fires once")
		Expect.equal(profile.Beginner.GraduatedAt, 42)
	end,

	["levelling stops at the maximum level"] = function()
		local profile = ProfileSchema.default()
		profile.Progression.XP = 10 ^ 9
		local levels = Progression.applyLevels(profile, 0)
		Expect.equal(levels.to, CONFIG.MAX_LEVEL)
		Expect.truthy(profile.Progression.XP > 0, "XP past the cap stays banked")
	end,

	["mastery creates a track, levels it and ignores negative XP"] = function()
		local profile = ProfileSchema.default()
		local result = Progression.addMastery(profile, "ghost", Progression.masteryXpToNext(1) + 1)
		Expect.equal(result.from, 1)
		Expect.equal(result.to, 2)
		Expect.equal(profile.MonsterMastery.ghost.XP, 1)
		Progression.addMastery(profile, "ghost", -500)
		Expect.equal(profile.MonsterMastery.ghost.XP, 1)
	end,

	["settlement levels the player once, even when settled twice"] = function()
		local profile = ProfileSchema.default()
		profile.Progression.XP = Progression.xpToNext(1) - 1
		local result = MatchResult.freeze(Fixtures.result("Casual", {
			Fixtures.entry(7, { score = 45, possession = 45 }),
			Fixtures.entry(2, { score = 10, possession = 10 }),
		}))
		local player = { level = 1, graduated = false }
		local first = MatchSettlement.settle(profile, result, 7, player, nil, 1)
		local levels = first.levels
		assert(levels, "XP grants level the player")
		Expect.equal(levels.from, 1)
		Expect.truthy(levels.to >= 2)
		Expect.truthy(first.mastery ~= nil)
		local level, xp = profile.Progression.Level, profile.Progression.XP
		local second = MatchSettlement.settle(profile, result, 7, player, nil, 2)
		Expect.truthy(second.alreadySettled)
		Expect.equal(second.levels, nil)
		Expect.equal(profile.Progression.Level, level)
		Expect.equal(profile.Progression.XP, xp)
	end,
}
