--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)
local MatchLifecycle = require(ReplicatedStorage.Shared.Match.MatchLifecycle)

local FULL = { players = 12, minPlayers = 2, allLoaded = true, scoreTargetReached = false }

local function run(
	state: MatchLifecycle.State,
	from: number,
	to: number,
	facts: MatchLifecycle.Facts
)
	local all = {}
	for t = from, to, 0.5 do
		for _, transition in MatchLifecycle.advance(state, t, facts) do
			table.insert(all, transition)
		end
	end
	return all
end

local function cues(transitions: { MatchLifecycle.Transition }): { string }
	local list = {}
	for _, t in transitions do
		if t.cue then
			table.insert(list, t.cue)
		end
	end
	return list
end

return {
	["a casual match runs every phase on server time alone and settles once"] = function()
		local state = MatchLifecycle.new("Casual", 0)
		local transitions = run(state, 0, 400, FULL)
		Expect.equal(state.phase, "Closed")
		Expect.equal(state.completion, "timer")
		local settles = 0
		for _, t in transitions do
			settles += if t.settle then 1 else 0
		end
		Expect.equal(settles, 1)
		Expect.deepEqual(cues(transitions), {
			"LoadoutSelect",
			"LoadingTransition",
			"MapIntro",
			"Countdown",
			"MatchStart",
			"MatchEnding",
			"MapOutro",
			"TopThree",
			"Scoreboard",
			"Rewards",
			"ReturnOrRequeue",
		})
	end,

	["the result is settled before any outro or reward presentation"] = function()
		local state = MatchLifecycle.new("Casual", 0)
		local transitions = run(state, 0, 400, FULL)
		for index, t in transitions do
			if t.settle then
				Expect.equal(t.to, "Ending")
				Expect.equal(transitions[index + 1].to, "Outro")
			end
		end
	end,

	["a mode that reports a score target can end Live early (Keep never does: it is timer-based)"] = function()
		local state = MatchLifecycle.new("Casual", 0)
		run(state, 0, 40, FULL)
		Expect.equal(state.phase, "Live")
		local target = table.clone(FULL)
		target.scoreTargetReached = true
		local transitions = MatchLifecycle.advance(state, 50, target)
		Expect.equal(transitions[1].to, "Ending")
		Expect.equal(state.completion, "scoreTarget")
	end,

	["casual waits for enough players and falls back if the lobby empties"] = function()
		local state = MatchLifecycle.new("Casual", 0)
		local alone = { players = 1, minPlayers = 2, allLoaded = true, scoreTargetReached = false }
		Expect.equal(#run(state, 0, 100, alone), 0)
		MatchLifecycle.advance(state, 101, FULL)
		Expect.equal(state.phase, "Loadout")
		MatchLifecycle.advance(state, 102, alone)
		Expect.equal(state.phase, "Waiting")
	end,

	["ranked starts on load or timeout, and aborts if too few ever load"] = function()
		local state = MatchLifecycle.new("Ranked", 0)
		local loading =
			{ players = 10, minPlayers = 2, allLoaded = false, scoreTargetReached = false }
		Expect.equal(#run(state, 0, 10, loading), 0)
		MatchLifecycle.advance(state, 31, loading)
		Expect.equal(state.phase, "Loadout", "timeout starts with whoever loaded")
		local empty = MatchLifecycle.new("Ranked", 0)
		local few = { players = 1, minPlayers = 2, allLoaded = false, scoreTargetReached = false }
		MatchLifecycle.advance(empty, 31, few)
		Expect.equal(empty.phase, "Closed")
		Expect.equal(empty.completion, "aborted")
	end,

	["mid-match joiners get a short personal transition, never the intro"] = function()
		local state = MatchLifecycle.new("Casual", 0)
		run(state, 0, 40, FULL)
		Expect.deepEqual(
			MatchLifecycle.joinCues(state),
			{ "JoinTransition", "JoinInProgressOverlay" }
		)
		local fresh = MatchLifecycle.new("Casual", 0)
		Expect.deepEqual(MatchLifecycle.joinCues(fresh), { "LoadoutSelect" })
	end,

	["abort closes from any phase without a settle"] = function()
		local state = MatchLifecycle.new("Casual", 0)
		run(state, 0, 40, FULL)
		local transitions = MatchLifecycle.abort(state, 41)
		Expect.equal(state.phase, "Closed")
		Expect.falsy(transitions[1].settle)
		Expect.equal(#MatchLifecycle.abort(state, 42), 0)
	end,
}
