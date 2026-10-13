--!strict
-- Where a player is in the new-player journey, as one server-built snapshot for UI and routing:
--
--   firstLogin → tutorial → beginner (levels 1-4) → graduationPending → hub
--
-- plus what to show next (level progress to 5, Ranked unlock progress). Derived entirely from the
-- profile; nothing is stored. Beginner matches are official Casual matches (Career and Casual
-- stats, XP, Coins), and graduated players can never earn in Beginner (Match/Eligibility).

local Shared = script.Parent.Parent
local LiveConfig = require(Shared.Flags.LiveConfig)
local PlayerRouting = require(Shared.Routing.PlayerRouting)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local RankedEligibility = require(Shared.Routing.RankedEligibility)
local TutorialFlow = require(Shared.Tutorial.TutorialFlow)

export type Phase = "firstLogin" | "tutorial" | "beginner" | "graduationPending" | "hub"

export type Snapshot = {
	phase: Phase,
	level: number,
	graduationLevel: number,
	tutorialStage: string?,
	rankedUnlocked: boolean,
	rankedRequirements: { RankedEligibility.Requirement }, -- unmet (always shown, never hidden)
}

local Onboarding = {}

function Onboarding.snapshot(
	profile: ProfileSchema.Profile,
	readOnly: boolean,
	config: LiveConfig.Config
): Snapshot
	local facts = PlayerRouting.factsFromProfile(profile, readOnly)
	local graduation = PlayerRouting.graduationStatus(facts)
	local tutorial = TutorialFlow.status(profile)
	local phase: Phase
	if graduation == "graduated" then
		phase = "hub"
	elseif graduation == "pending" then
		phase = "graduationPending"
	elseif not tutorial.complete then
		phase = if tutorial.index == 1 and profile.Beginner.MatchesPlayed == 0
			then "firstLogin"
			else "tutorial"
	else
		phase = "beginner"
	end
	local ranked = RankedEligibility.check(profile, readOnly, config)
	return {
		phase = phase,
		level = profile.Progression.Level,
		graduationLevel = PlayerRouting.GRADUATION_LEVEL,
		tutorialStage = if tutorial.stage then tutorial.stage.id else nil,
		rankedUnlocked = ranked.eligible,
		rankedRequirements = table.clone(ranked.failed),
	}
end

return table.freeze(Onboarding)
