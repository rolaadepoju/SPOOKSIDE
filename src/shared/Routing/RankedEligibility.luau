--!strict
-- Who may enter the Ranked queue (docs/architecture/RANKED_SYSTEM.md §1). Pure, from the
-- server-loaded profile and the live config. Every requirement is reported with its progress so
-- the Ranked Portal can show "Level 7 / 10" without the client computing eligibility itself.
-- No requirement can be bought: there is no Robux path into Ranked.

local Shared = script.Parent.Parent
local FeatureFlags = require(Shared.Flags.FeatureFlags)
local LiveConfig = require(Shared.Flags.LiveConfig)
local ProfileSchema = require(Shared.Profile.ProfileSchema)

export type Requirement =
	"rankedDisabled"
	| "readOnlyProfile"
	| "level"
	| "tutorial"
	| "casualMatches"

export type Progress = { current: number, target: number }

export type EligibilityResult = {
	eligible: boolean,
	failed: { Requirement }, -- in display order; empty when eligible
	level: Progress,
	casualMatches: Progress,
	tutorialComplete: boolean,
}

local RankedEligibility = {}

function RankedEligibility.check(
	profile: ProfileSchema.Profile,
	readOnly: boolean,
	config: LiveConfig.Config
): EligibilityResult
	local rules = config.settings.ranked
	local failed: { Requirement } = {}
	if not FeatureFlags.enabled(config.flags, "ranked") then
		table.insert(failed, "rankedDisabled")
	end
	if readOnly then
		table.insert(failed, "readOnlyProfile")
	end
	local level = profile.Progression.Level
	if level < rules.minLevel then
		table.insert(failed, "level")
	end
	-- The tutorial counts as done through either record: the Beginner TutorialFlow flag or The
	-- First Knock (Onboarding). Profiles from before the First Knock are grandfathered there
	-- (migration 2) without the old flag, and must not be locked out of Ranked for it.
	local tutorial = profile.Tutorial.Completed or profile.Onboarding.TutorialVersionCompleted > 0
	if rules.requireTutorial and not tutorial then
		table.insert(failed, "tutorial")
	end
	local casual = profile.CasualStats.Matches
	if casual < rules.minCasualMatches then
		table.insert(failed, "casualMatches")
	end
	return {
		eligible = #failed == 0,
		failed = failed,
		level = { current = level, target = rules.minLevel },
		casualMatches = {
			current = math.min(casual, rules.minCasualMatches),
			target = rules.minCasualMatches,
		},
		tutorialComplete = tutorial,
	}
end

return table.freeze(RankedEligibility)
