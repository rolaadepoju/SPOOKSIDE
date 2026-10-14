--!strict
-- Tutorial flow and results/presentation view models.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)
local Fixtures = require(script.Parent.Fixtures)

local MatchResult = require(Shared.Match.MatchResult)
local MatchSettlement = require(Shared.Profile.MatchSettlement)
local ProfileMigrations = require(Shared.Profile.ProfileMigrations)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local ResultsViews = require(Shared.UX.ResultsViews)
local SequenceRegistry = require(Shared.UX.SequenceRegistry)
local LiveConfig = require(Shared.Flags.LiveConfig)
local Onboarding = require(Shared.Meta.Onboarding)
local TutorialFlow = require(Shared.Tutorial.TutorialFlow)

local PLAYER = { level = 10, graduated = true }

local function finishTutorial(profile: any)
	for _, stage in TutorialFlow.STAGES do
		TutorialFlow.record(profile, stage.event, stage.amount)
	end
end

return {
	["tutorial advances only on the current stage's server event"] = function()
		local profile = ProfileSchema.default()
		Expect.equal(TutorialFlow.status(profile).stage.id, "intro")
		Expect.deepEqual({ TutorialFlow.record(profile, "Dashed") }, { {}, false }) -- out of order: ignored
		TutorialFlow.record(profile, "IntroSeen")
		TutorialFlow.record(profile, "Moved")
		Expect.equal(TutorialFlow.status(profile).stage.id, "jump")
		Expect.equal(TutorialFlow.status(profile).stage.action, "Jump")
	end,

	["partial progress survives a reload and completes exactly once"] = function()
		local profile = ProfileSchema.default()
		for _, id in
			{ "IntroSeen", "Moved", "Jumped", "Dashed", "Grabbed", "Thrown", "AttackDemonstrated" }
		do
			TutorialFlow.record(profile, id)
		end
		TutorialFlow.record(profile, "PossessionSeconds", 3)
		local reloaded = ProfileMigrations.load(profile).profile
		local status = TutorialFlow.status(reloaded)
		Expect.equal(status.stage.id, "possession")
		Expect.equal(status.progress, 3)
		local done = TutorialFlow.record(reloaded, "PossessionSeconds", 2)
		Expect.deepEqual(done, { "possession" })
		Expect.equal(reloaded.Tutorial.Steps["possession#3"], nil) -- partial keys are cleaned up
		TutorialFlow.record(reloaded, "LitFuseSeen")
		local last, finished = TutorialFlow.record(reloaded, "PracticeFinished")
		Expect.deepEqual(last, { "practice" })
		Expect.truthy(finished)
		Expect.truthy(reloaded.Tutorial.Completed)
		Expect.deepEqual({ TutorialFlow.record(reloaded, "PracticeFinished") }, { {}, false })
	end,

	["only returning players may skip, and skipping grants nothing"] = function()
		local fresh = ProfileSchema.default()
		Expect.falsy(TutorialFlow.skip(fresh))
		local returning = ProfileSchema.default()
		returning.Progression.Level = 7
		Expect.truthy(TutorialFlow.skip(returning))
		Expect.equal(returning.Wallet.Coins, 0)
		Expect.equal(next(returning.Entitlements), nil)
		local finished = ProfileSchema.default()
		finishTutorial(finished)
		Expect.truthy(finished.Tutorial.Completed)
	end,

	["results views come from the frozen result and degrade gracefully"] = function()
		local result = MatchResult.freeze(Fixtures.result("Casual", {
			Fixtures.entry(1, { score = 45, possession = 44.6 }),
			Fixtures.entry(2, { score = 20 }),
			Fixtures.entry(3, { score = 10, finished = false }),
		}))
		local podium = ResultsViews.topThree(result, { [1] = { VictoryPose = "pose_x" } })
		Expect.equal(#podium, 3)
		Expect.equal(podium[1].cosmetics.VictoryPose, "pose_x")
		Expect.deepEqual(podium[2].cosmetics, {})
		local rows = ResultsViews.scoreboard(result)
		Expect.equal(rows[1].possession, 44)
		Expect.equal(typeof(rows[1].steals), "number") -- the published board carries steals
		Expect.truthy(rows[3].left)

		local profile = ProfileSchema.default()
		local summary = MatchSettlement.settle(profile, result, 1, PLAYER, nil, 0)
		local sequence = ResultsViews.rewards(summary)
		Expect.truthy(sequence.official)
		Expect.equal(sequence.lines[1].kind, "xp")
		local custom = MatchResult.freeze(
			Fixtures.result(
				"Custom",
				{ Fixtures.entry(1), Fixtures.entry(2) },
				{ matchId = "m-custom-ux1" }
			)
		)
		local none = ResultsViews.rewards(
			MatchSettlement.settle(ProfileSchema.default(), custom, 1, PLAYER, nil, 0)
		)
		Expect.falsy(none.official)
		Expect.equal(#none.lines, 0)
	end,

	["presentation sequences always resolve, falling back to generic"] = function()
		local authored = {
			["MapIntro:crooked_suburb"] = { id = "suburb_intro", maxSeconds = 9, skippable = true },
		}
		Expect.equal(
			SequenceRegistry.resolve("MapIntro", "crooked_suburb", authored).id,
			"suburb_intro"
		)
		Expect.equal(
			SequenceRegistry.resolve("MapIntro", "unknown_map", authored).id,
			"generic_intro"
		)
		Expect.equal(
			SequenceRegistry.resolve(
				"MapIntro",
				"crooked_suburb",
				authored,
				{ suburb_intro = true }
			).id,
			"generic_intro"
		)
		Expect.equal(SequenceRegistry.resolve("Graduation", nil).id, "generic_graduation")
		for moment, sequence in SequenceRegistry.GENERIC do
			Expect.truthy(sequence.maxSeconds > 0 and sequence.maxSeconds <= 10, moment)
		end
	end,

	["onboarding phases follow the profile from first login to the Hub"] = function()
		local config = LiveConfig.default()
		local profile = ProfileSchema.default()
		Expect.equal(Onboarding.snapshot(profile, false, config).phase, "firstLogin")
		TutorialFlow.record(profile, "IntroSeen")
		Expect.equal(Onboarding.snapshot(profile, false, config).phase, "tutorial")
		finishTutorial(profile)
		Expect.equal(Onboarding.snapshot(profile, false, config).phase, "beginner")
		profile.Progression.Level = 5
		local pending = Onboarding.snapshot(profile, false, config)
		Expect.equal(pending.phase, "graduationPending")
		Expect.falsy(pending.rankedUnlocked)
		Expect.deepEqual(pending.rankedRequirements, { "level", "casualMatches" })
		profile.Beginner.Graduated = true
		Expect.equal(Onboarding.snapshot(profile, false, config).phase, "hub")
	end,
}
