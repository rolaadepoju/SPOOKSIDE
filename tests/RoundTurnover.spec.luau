--!strict
-- Production admission -> attendance -> result -> exactly-once settlement -> next-round gate.
local Shared = game:GetService("ReplicatedStorage").Shared
local Platform = game:GetService("ServerScriptService").Server.Platform
local Expect = require(script.Parent.Expect)
local Attendance = require(Shared.Match.Attendance)
local CaptureResult = require(Shared.Match.CaptureResult)
local HubCasualSession = require(Platform.HubCasualSession)
local KeepResult = require(Shared.Match.KeepThePumpkinResult)
local MatchCycle = require(Shared.Match.MatchCycle)
local MatchLifecycle = require(Shared.Match.MatchLifecycle)
local MatchResult = require(Shared.Match.MatchResult)
local MatchSettlement = require(Shared.Profile.MatchSettlement)
local PossessionTracker = require(Shared.Pumpkin.PossessionTracker)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local ResultRoster = require(Shared.Match.ResultRoster)
local RoundParticipants = require(Shared.Match.RoundParticipants)
local SettlementGuard = require(Shared.Match.SettlementGuard)
local TeamAssignment = require(Shared.Modes.TeamAssignment)

local function rosterOf(count: number): any
	local roster = {}
	for userId = 1, count do
		roster[userId] = {
			userId = userId,
			actorId = userId,
			monster = "werewolf",
			attack = "pounce",
			joinedAt = 0,
			priorSeconds = 0,
		}
	end
	return roster
end

local function entriesOf(roster: any): any
	return ResultRoster.collect(roster, nil, 240, 240, function()
		return { monster = "werewolf", attack = "pounce" }
	end)
end

local function settleAndRestart(result: MatchResult.Result)
	Expect.deepEqual(MatchResult.validate(result), {})
	local seen = {}
	for _, entry in result.entries do
		Expect.falsy(seen[entry.userId], "each historical player occurs once")
		seen[entry.userId] = true
		local profile = ProfileSchema.default()
		local facts = { level = 8, graduated = true }
		MatchSettlement.settle(profile, result, entry.userId, facts, nil, 240)
		local coins, xp = profile.Wallet.Coins, profile.Progression.LifetimeXP
		Expect.truthy(
			MatchSettlement.settle(profile, result, entry.userId, facts, nil, 241).alreadySettled
		)
		Expect.equal(profile.Wallet.Coins, coins)
		Expect.equal(profile.Progression.LifetimeXP, xp)
		if entry.finished then
			Expect.truthy(coins > 0 and xp > 0, "active finishers settle")
		end
	end
	Expect.truthy(MatchCycle.shouldRestart("Closed", 240, 261, false, true))
	local nextRound = MatchLifecycle.new("Casual", 261)
	Expect.equal(nextRound.phase, "Waiting")
	Expect.truthy(RoundParticipants.canAdmit({}, 17, 16), "the next round has fresh seats")
end

return {
	["full Keep preserves the leaver, refuses replacements and settles once before restarting"] = function()
		local roster = rosterOf(16)
		Attendance.leave(roster[1], 100)
		for userId = 17, 40 do
			Expect.falsy(RoundParticipants.canAdmit(roster, userId, 16))
		end
		local admission = HubCasualSession.admission({
			matchId = "turnover-round",
			phase = "Live",
			participants = 15,
			roundParticipants = 16,
			capacity = 16,
			joinInProgress = true,
			liveLeft = 200,
			joinCutoff = 30,
		} :: any)
		Expect.equal(admission, "full", "the public PLAY door also honors historical seats")
		Expect.truthy(RoundParticipants.canAdmit(roster, 1, 16), "same-user reconnect is preserved")
		for turn = 1, 5 do
			Attendance.arrive(roster[1], 100 + turn)
			Attendance.leave(roster[1], 101 + turn)
		end
		local tracker = PossessionTracker.new()
		for userId = 1, 16 do
			local stats = PossessionTracker.stats(tracker, userId)
			stats.grabs, stats.possession, stats.score = 2, 30, 30
		end
		local result = KeepResult.build({
			matchId = "turnover-keep",
			matchType = "Casual",
			beginner = false,
			map = "crooked_suburb",
			startedAt = 0,
			endedAt = 240,
			completion = "timer",
			roster = entriesOf(roster),
			tracker = tracker,
		})
		Expect.equal(#result.entries, 16)
		Expect.truthy(MatchResult.entryFor(result, 1) ~= nil, "departed contribution is retained")
		settleAndRestart(result)
	end,

	["Capture reserves valid teams, refuses a full historical roster and settles after churn"] = function()
		local roster = rosterOf(15)
		local groups = {}
		for userId = 1, 15 do
			table.insert(groups, { members = { userId } })
		end
		local assignment = TeamAssignment.assign(groups, 2, 8)
		for userId, team in assignment.byUser do
			roster[userId].team = team
		end
		Attendance.leave(roster[1], 100)
		Expect.truthy(RoundParticipants.canAdmit(roster, 16, 16))
		local team = TeamAssignment.join(assignment.teams, 16, 8)
		Expect.truthy(team == 1 or team == 2)
		roster[16] = rosterOf(16)[16]
		roster[16].team = team
		for userId = 17, 40 do
			Expect.falsy(RoundParticipants.canAdmit(roster, userId, 16))
			Expect.equal(TeamAssignment.join(assignment.teams, userId, 8), nil)
		end
		Expect.equal(TeamAssignment.join(assignment.teams, 1, 8), roster[1].team)
		Expect.equal(#assignment.teams[1] + #assignment.teams[2], 16, "reconnect never adds a seat")
		local activity = {}
		for userId = 1, 16 do
			activity[userId] = {
				grabs = 2,
				throws = 1,
				impacts = 1,
				abilityUses = 3,
				carrySeconds = 30,
				longestCarry = 20,
			}
		end
		local result = CaptureResult.build({
			matchId = "turnover-capture",
			matchType = "Casual",
			beginner = false,
			map = "last_train",
			startedAt = 0,
			endedAt = 240,
			completion = "timer",
			roster = entriesOf(roster),
			outcome = { kind = "draw" },
			scores = { [1] = 0, [2] = 0 },
			credit = {},
			activity = activity,
		})
		Expect.equal(#result.entries, 16)
		for _, entry in result.entries do
			Expect.truthy(entry.team == 1 or entry.team == 2)
		end
		settleAndRestart(result)
	end,

	["a transient result construction failure retries the complete result without duplicate settlement"] = function()
		local state = { started = false, done = false }
		local attempts = 0
		local result = SettlementGuard.build(state, function()
			attempts += 1
			if attempts == 1 then
				error("transient build failure")
			end
			return { complete = true }
		end, function()
			error("unexpected terminal failure")
		end)
		Expect.truthy(result.complete)
		Expect.equal(attempts, 2)
		Expect.equal(
			SettlementGuard.build(state, function()
				error("must not rebuild")
			end, function() end),
			nil
		)
	end,

	["terminal result failure is reported and cannot permanently strand the next-round gate"] = function()
		local state = { started = false, done = false }
		local reported = false
		Expect.equal(
			SettlementGuard.build(state, function()
				error("invalid result")
			end, function(problem)
				reported = string.find(problem, "invalid result", 1, true) ~= nil
			end),
			nil
		)
		Expect.truthy(reported and state.started and state.done)
		Expect.truthy(MatchCycle.shouldRestart("Closed", 0, 21, false, state.done))
	end,
}
