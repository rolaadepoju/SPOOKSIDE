--!strict
-- Capture results (Match/CaptureResult) and their rewards (Match/MatchRewards): a team win comes
-- from the rules' outcome, every winner gets the win bonus, a draw favours no team id, credit
-- becomes score and objective XP, and an idle player stays passive.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)

local CaptureResult = require(Shared.Match.CaptureResult)
local MatchRewards = require(Shared.Match.MatchRewards)
local MatchResult = require(Shared.Match.MatchResult)
local MatchRewardConfig = require(Shared.Economy.MatchRewardConfig)

local function member(userId: number, team: number): any
	return {
		userId = userId,
		actorId = userId,
		monster = "ghost",
		attack = "phase_glide",
		team = team,
		joinedAt = 0,
	}
end

local function busy(): any
	return {
		grabs = 2,
		throws = 1,
		impacts = 1,
		abilityUses = 3,
		carrySeconds = 20,
		longestCarry = 10,
	}
end

local function build(outcome: any, scores: { [number]: number }, credit: any?)
	local roster = { member(1, 1), member(2, 1), member(3, 2), member(4, 2) }
	local activity = {}
	for userId = 1, 4 do
		activity[userId] = busy()
	end
	return CaptureResult.build({
		matchId = "cap-0001",
		matchType = "Casual",
		beginner = false,
		map = "last_train",
		startedAt = 0,
		endedAt = 480,
		completion = "scoreTarget",
		roster = roster,
		outcome = outcome,
		scores = scores,
		credit = credit or { [3] = { captures = 2 }, [1] = { captures = 1, returns = 1 } },
		activity = activity,
	})
end

return {
	["a team win ranks the winners first and pays every winner the win bonus"] = function()
		local result = build({ kind = "win", team = 2, reason = "target" }, { [1] = 1, [2] = 3 })
		Expect.equal(result.mode, "capture_the_pumpkin")
		Expect.equal(result.entries[1].team, 2)
		Expect.equal(result.entries[2].team, 2)
		for _, entry in result.entries do
			local rewards = MatchRewards.compute(result, entry, nil)
			if entry.team == 2 then
				Expect.equal(rewards.winCoins, MatchRewardConfig.WIN_BONUS_COINS, "winner")
			else
				Expect.equal(rewards.winCoins, 0, "loser")
			end
		end
	end,

	["the outcome decides, not the score map (a Last Stand win with tied scores)"] = function()
		local result = build({ kind = "win", team = 1, reason = "lastStand" }, { [1] = 2, [2] = 2 })
		Expect.equal(result.entries[1].team, 1)
		Expect.equal((result.teamOutcome :: any).team, 1)
	end,

	["a draw names no team and pays no win bonus"] = function()
		local result = build({ kind = "draw", reason = "overtime" }, { [1] = 2, [2] = 2 })
		local outcome = result.teamOutcome :: MatchResult.TeamOutcome
		Expect.equal(outcome.kind, "draw")
		Expect.equal(outcome.team, nil)
		for _, entry in result.entries do
			Expect.equal(MatchRewards.compute(result, entry, nil).winCoins, 0)
		end
		-- Ordered by individual score only: the two-capture player of team 2 leads.
		Expect.equal(result.entries[1].userId, 3)
	end,

	["credit becomes score, modeStats and objective XP"] = function()
		local result = build({ kind = "win", team = 2 }, { [1] = 1, [2] = 3 })
		local top = MatchResult.entryFor(result, 3) :: MatchResult.Entry
		Expect.equal(top.modeStats.captures, 2)
		Expect.equal(top.score, 2 * CaptureResult.POINTS.captures)
		local plain = MatchResult.entryFor(result, 4) :: MatchResult.Entry
		local withCaptures = MatchRewards.compute(result, top, nil)
		local without = MatchRewards.compute(result, plain, nil)
		Expect.truthy(withCaptures.objectiveXp > without.objectiveXp)
	end,

	["an idle player who only stood there is passive"] = function()
		local roster = { member(1, 1), member(2, 2) }
		local result = CaptureResult.build({
			matchId = "cap-0002",
			matchType = "Casual",
			beginner = false,
			map = "last_train",
			startedAt = 0,
			endedAt = 480,
			completion = "timer",
			roster = roster,
			outcome = { kind = "draw" },
			scores = { [1] = 0, [2] = 0 },
			credit = {},
			activity = { [2] = busy() },
		})
		Expect.equal((MatchResult.entryFor(result, 1) :: any).participation, "passive")
		Expect.equal((MatchResult.entryFor(result, 2) :: any).participation, "active")
	end,
}
