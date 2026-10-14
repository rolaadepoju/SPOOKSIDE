--!strict
-- Tutorial invocation (C-12): server observations become TutorialFlow events, and recording them
-- walks a fresh profile through every stage in order. Nothing a client sends can complete a stage.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)

local ProfileSchema = require(Shared.Profile.ProfileSchema)
local TutorialFlow = require(Shared.Tutorial.TutorialFlow)
local TutorialObserver = require(Shared.Tutorial.TutorialObserver)

local function observation(overrides: { [string]: any }?): TutorialObserver.Observation
	local value: any = {
		travelled = 0,
		jumped = false,
		dashAt = nil,
		attackAt = nil,
		grabs = 0,
		throws = 0,
		possession = 0,
		holding = false,
		heat = 0,
		matchFinished = false,
	}
	for key, override in overrides or {} do
		value[key] = override
	end
	return value
end

local function names(events: { TutorialObserver.Event }): { string }
	local out = {}
	for _, item in events do
		table.insert(out, item.event)
	end
	return out
end

return {
	["the first look is only a baseline; each change after it is one event"] = function()
		local memory = TutorialObserver.memory()
		Expect.deepEqual(
			TutorialObserver.events(memory, observation({ dashAt = 5, attackAt = 3 })),
			{},
			"a cooldown already running is not a demonstration"
		)
		Expect.deepEqual(
			names(TutorialObserver.events(memory, observation({ dashAt = 5, attackAt = 3 }))),
			{}
		)
		Expect.deepEqual(
			names(
				TutorialObserver.events(
					memory,
					observation({ dashAt = 9, attackAt = 8, travelled = 20, jumped = true })
				)
			),
			{ "Moved", "Jumped", "Dashed", "AttackDemonstrated" }
		)
		Expect.deepEqual(
			names(
				TutorialObserver.events(
					memory,
					observation({ dashAt = 9, attackAt = 8, travelled = 40 })
				)
			),
			{},
			"moving again is not a second event"
		)
	end,

	["grabs, throws and possession come from the tracker; a new round re-baselines"] = function()
		local memory = TutorialObserver.memory()
		TutorialObserver.events(memory, observation())
		local events = TutorialObserver.events(
			memory,
			observation({ grabs = 1, possession = 2.6, holding = true, heat = 0.2 })
		)
		Expect.deepEqual(events, {
			{ event = "Grabbed", amount = 1 },
			{ event = "PossessionSeconds", amount = 2 },
		})
		local more = TutorialObserver.events(
			memory,
			observation({ grabs = 1, throws = 1, possession = 3.1, holding = true, heat = 0.7 })
		)
		Expect.deepEqual(names(more), { "Thrown", "PossessionSeconds", "LitFuseSeen" })
		-- The match went Live: tracker and scores reset to zero. No events, new baseline.
		Expect.deepEqual(TutorialObserver.events(memory, observation()), {})
		Expect.deepEqual(
			names(TutorialObserver.events(memory, observation({ grabs = 1 }))),
			{ "Grabbed" }
		)
	end,

	["a condition met before its stage is not used up: the Lit Fuse heats during possession"] = function()
		-- Found in a Studio FTUE run: one long hold reaches heat 0.5 (~4.5 s) before 5 s of
		-- possession, so the Lit Fuse used to be seen during the possession stage, dropped, and
		-- never reported again: the tutorial stuck for the rest of that server.
		local profile = ProfileSchema.default()
		for _, stage in TutorialFlow.STAGES do
			if stage.id == "possession" then
				break
			end
			profile.Tutorial.Steps[stage.id] = true
		end
		local memory = TutorialObserver.memory()
		local function feed(obs: TutorialObserver.Observation)
			local stage = TutorialFlow.status(profile).stage
			local wanted = stage and stage.event
			for _, item in TutorialObserver.events(memory, obs, wanted) do
				TutorialFlow.record(profile, item.event, item.amount)
			end
		end
		local function stageId(): string?
			local stage = TutorialFlow.status(profile).stage
			return stage and stage.id
		end
		feed(observation())
		Expect.equal(stageId(), "possession")
		feed(observation({ grabs = 1, holding = true, possession = 4.5, heat = 0.5 }))
		Expect.equal(stageId(), "possession")
		feed(observation({ grabs = 1, holding = true, possession = 5.1, heat = 0.57 }))
		Expect.equal(stageId(), "litFuse")
		feed(observation({ grabs = 1, holding = true, possession = 5.6, heat = 0.62 }))
		Expect.equal(stageId(), "practice", "the still-hot hold completes the Lit Fuse stage")
	end,

	["moving before the movement stage still counts once it is taught"] = function()
		local memory = TutorialObserver.memory()
		TutorialObserver.events(memory, observation(), "IntroSeen")
		Expect.deepEqual(
			names(TutorialObserver.events(memory, observation({ travelled = 20 }), "IntroSeen")),
			{}
		)
		Expect.deepEqual(
			names(TutorialObserver.events(memory, observation({ travelled = 20 }), "Moved")),
			{ "Moved" }
		)
		Expect.deepEqual(
			names(TutorialObserver.events(memory, observation({ travelled = 30 }), "Moved")),
			{},
			"once"
		)
	end,

	["the attack stage completes on use, so the Ghost never needs a hit"] = function()
		local stage = TutorialFlow.STAGES[7]
		Expect.equal(stage.id, "attack")
		Expect.equal(stage.event, "AttackDemonstrated")
	end,

	["recorded observations walk a fresh profile through the whole tutorial, in order"] = function()
		local profile = ProfileSchema.default()
		local memory = TutorialObserver.memory()
		local function feed(obs: TutorialObserver.Observation)
			for _, item in TutorialObserver.events(memory, obs) do
				TutorialFlow.record(profile, item.event, item.amount)
			end
		end
		TutorialFlow.record(profile, "IntroSeen") -- the client beat after the first pick
		feed(observation())
		feed(observation({ travelled = 15 }))
		feed(observation({ travelled = 15, jumped = true }))
		feed(observation({ travelled = 15, dashAt = 4 }))
		-- Out of order: an attack before the grab stage never skips ahead (it is used up).
		feed(observation({ travelled = 15, dashAt = 4, attackAt = 5 }))
		local function stageId(): string?
			local stage = TutorialFlow.status(profile).stage
			return stage and stage.id
		end
		Expect.equal(stageId(), "grab")
		feed(observation({ travelled = 15, dashAt = 4, attackAt = 5, grabs = 2 }))
		Expect.equal(stageId(), "throw")
		feed(observation({ travelled = 15, dashAt = 4, attackAt = 5, grabs = 2, throws = 1 }))
		Expect.equal(stageId(), "attack", "the earlier attack did not count")
		feed(observation({ travelled = 15, dashAt = 4, grabs = 2, throws = 1, attackAt = 6 }))
		feed(observation({
			travelled = 15,
			dashAt = 4,
			grabs = 3,
			throws = 1,
			attackAt = 6,
			possession = 5.2,
			holding = true,
		}))
		feed(observation({
			travelled = 15,
			dashAt = 4,
			grabs = 3,
			throws = 1,
			attackAt = 6,
			possession = 5.2,
			holding = true,
			heat = 0.8,
		}))
		Expect.falsy(profile.Tutorial.Completed)
		feed(observation({
			travelled = 15,
			dashAt = 4,
			grabs = 3,
			throws = 1,
			attackAt = 6,
			possession = 5.2,
			matchFinished = true,
		}))
		Expect.truthy(
			profile.Tutorial.Completed,
			"finishing a whole match completes the practice stage"
		)
	end,
}
