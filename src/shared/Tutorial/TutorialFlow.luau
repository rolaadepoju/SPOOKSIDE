--!strict
-- The tutorial as a pure, resumable sequence of stages. Each stage completes on a semantic event
-- the SERVER observed from gameplay (a dash happened, a grab happened, possession accrued), never
-- on a client claim. Progress is the profile's `Tutorial.Steps` set, so a disconnect resumes at
-- the first unfinished stage. Prompts are short localized keys plus the action to show with the
-- player's own input glyphs (keyboard, touch or gamepad): no walls of text.

local Shared = script.Parent.Parent
local PlayerRouting = require(Shared.Routing.PlayerRouting)
local ProfileSchema = require(Shared.Profile.ProfileSchema)

export type Stage = {
	id: string,
	event: string, -- semantic event that completes it
	amount: number, -- how much of it (e.g. 5 seconds of possession)
	promptKey: string, -- localization key for the one-line prompt
	action: string?, -- universal input to highlight: Move, Jump, Dash, GrabThrow, MonsterAttack
}

local STAGES: { Stage } = {
	{ id = "intro", event = "IntroSeen", amount = 1, promptKey = "tutorial.intro" },
	{ id = "movement", event = "Moved", amount = 1, promptKey = "tutorial.move", action = "Move" },
	{ id = "jump", event = "Jumped", amount = 1, promptKey = "tutorial.jump", action = "Jump" },
	{ id = "dash", event = "Dashed", amount = 1, promptKey = "tutorial.dash", action = "Dash" },
	{
		id = "grab",
		event = "Grabbed",
		amount = 1,
		promptKey = "tutorial.grab",
		action = "GrabThrow",
	},
	{
		id = "throw",
		event = "Thrown",
		amount = 1,
		promptKey = "tutorial.throw",
		action = "GrabThrow",
	},
	{
		id = "attack",
		event = "AttackDemonstrated", -- a completed use, never a hit (Ghost has no hit)
		amount = 1,
		promptKey = "tutorial.attack",
		action = "MonsterAttack",
	},
	{
		id = "possession",
		event = "PossessionSeconds",
		amount = 5,
		promptKey = "tutorial.possession",
	},
	{ id = "litFuse", event = "LitFuseSeen", amount = 1, promptKey = "tutorial.litFuse" },
	{ id = "practice", event = "PracticeFinished", amount = 1, promptKey = "tutorial.practice" },
}
for _, stage in STAGES do
	table.freeze(stage)
end
table.freeze(STAGES)

export type Status = {
	complete: boolean,
	stage: Stage?, -- the current stage (nil when complete)
	index: number,
	total: number,
	progress: number, -- toward the current stage's amount
}

local TutorialFlow = {}

TutorialFlow.STAGES = STAGES

-- Partial progress inside a stage lives under "<stageId>#n" keys in Steps (Steps is a set; the
-- count is the highest n recorded). Keeps the schema unchanged.
local function partial(profile: ProfileSchema.Profile, stage: Stage): number
	local best = 0
	for key in profile.Tutorial.Steps do
		local id, n = string.match(key, "^([%w_]+)#(%d+)$")
		if id == stage.id then
			best = math.max(best, tonumber(n) :: number)
		end
	end
	return best
end

function TutorialFlow.status(profile: ProfileSchema.Profile): Status
	if profile.Tutorial.Completed then
		return { complete = true, stage = nil, index = #STAGES + 1, total = #STAGES, progress = 0 }
	end
	for index, stage in STAGES do
		if not profile.Tutorial.Steps[stage.id] then
			return {
				complete = false,
				stage = stage,
				index = index,
				total = #STAGES,
				progress = partial(profile, stage),
			}
		end
	end
	return { complete = true, stage = nil, index = #STAGES + 1, total = #STAGES, progress = 0 }
end

-- The server observed `event` (amount defaults to 1). Advances only the CURRENT stage, so events
-- out of order never skip ahead. Returns the stage ids completed by this call and whether the
-- whole tutorial just finished.
function TutorialFlow.record(
	profile: ProfileSchema.Profile,
	event: string,
	amount: number?
): ({ string }, boolean)
	local completed = {}
	local status = TutorialFlow.status(profile)
	local stage = status.stage
	if status.complete or not stage or stage.event ~= event then
		return completed, false
	end
	local total = status.progress + math.max(0, math.floor(amount or 1))
	if total >= stage.amount then
		profile.Tutorial.Steps[stage.id] = true
		for key in table.clone(profile.Tutorial.Steps) do
			if string.match(key, "^" .. stage.id .. "#") then
				profile.Tutorial.Steps[key] = nil
			end
		end
		table.insert(completed, stage.id)
	elseif total > status.progress then
		profile.Tutorial.Steps[stage.id .. "#" .. total] = true
	end
	local finished = TutorialFlow.status(profile).complete
	if finished then
		profile.Tutorial.Completed = true
	end
	return completed, finished
end

-- Returning players (already graduated, or past Beginner levels) may skip; first-time players
-- may not. Skipping completes the tutorial without any reward.
function TutorialFlow.canSkip(profile: ProfileSchema.Profile): boolean
	return profile.Beginner.Graduated or profile.Progression.Level >= PlayerRouting.GRADUATION_LEVEL
end

function TutorialFlow.skip(profile: ProfileSchema.Profile): boolean
	if profile.Tutorial.Completed or not TutorialFlow.canSkip(profile) then
		return false
	end
	profile.Tutorial.Completed = true
	return true
end

return table.freeze(TutorialFlow)
