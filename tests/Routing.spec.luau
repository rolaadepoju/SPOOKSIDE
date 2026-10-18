--!strict
-- Player routing, graduation and Ranked eligibility.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)
local Fixtures = require(script.Parent.Fixtures)

local LiveConfig = require(Shared.Flags.LiveConfig)
local PlayerRouting = require(Shared.Routing.PlayerRouting)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local RankedEligibility = require(Shared.Routing.RankedEligibility)

local function profileAt(level: number, graduated: boolean?)
	local profile = Fixtures.onboarded(ProfileSchema.default())
	profile.Progression.Level = level
	profile.Beginner.Graduated = graduated == true
	return profile
end

local function facts(level: number, graduated: boolean?, reconnect: string?)
	return PlayerRouting.factsFromProfile(profileAt(level, graduated), false, reconnect)
end

return {
	["levels 1 and 4 route to Beginner"] = function()
		Expect.equal(PlayerRouting.onJoin(facts(1)).destination, "Beginner")
		Expect.equal(PlayerRouting.onJoin(facts(4)).destination, "Beginner")
	end,

	["level 5 routes to the Hub, with the graduation sequence if not yet shown"] = function()
		local pending = PlayerRouting.onJoin(facts(5))
		Expect.equal(pending.destination, "Hub")
		Expect.equal(pending.reason, "graduationPending")
		Expect.truthy(pending.runGraduation)
		local done = PlayerRouting.onJoin(facts(9, true))
		Expect.equal(done.reason, "graduated")
		Expect.falsy(done.runGraduation)
	end,

	["reaching level 5 during an active Beginner match never moves the player"] = function()
		local f = facts(5)
		Expect.equal(PlayerRouting.graduationStatus(f), "pending")
		for _, phase in { "Live", "Ending", "Outro", "Podium", "Scoreboard", "Rewards" } do
			Expect.equal(
				PlayerRouting.duringBeginnerMatch(f, phase :: any).destination,
				"Stay",
				phase
			)
		end
		local after = PlayerRouting.duringBeginnerMatch(f, "Closed")
		Expect.equal(after.destination, "Hub")
		Expect.truthy(after.runGraduation)
	end,

	["graduation completes once and only at level 5+"] = function()
		local low = profileAt(4)
		Expect.falsy(PlayerRouting.completeGraduation(low, 10))
		local profile = profileAt(5)
		Expect.truthy(PlayerRouting.completeGraduation(profile, 10))
		Expect.falsy(PlayerRouting.completeGraduation(profile, 20))
		Expect.equal(profile.Beginner.GraduatedAt, 10)
		Expect.equal(
			PlayerRouting.onJoin(PlayerRouting.factsFromProfile(profile, false)).reason,
			"graduated"
		)
	end,

	["a graduated profile is re-routed out of Beginner"] = function()
		Expect.equal(PlayerRouting.admitToBeginner(facts(3)).destination, "Stay")
		Expect.equal(PlayerRouting.admitToBeginner(facts(5, true)).destination, "Hub")
		-- Graduated flag set but level somehow low (data repair): still never farms Beginner.
		Expect.equal(PlayerRouting.admitToBeginner(facts(2, true)).destination, "Hub")
	end,

	["routing reads only the server profile; a fake client level has no input path"] = function()
		local profile = profileAt(2)
		local clientClaim = { level = 50, graduated = true } -- what a hostile client might send
		local f = PlayerRouting.factsFromProfile(profile, false)
		Expect.equal(f.level, 2)
		Expect.equal(PlayerRouting.onJoin(f).destination, "Beginner")
		Expect.equal(clientClaim.level, 50) -- unused by design
	end,

	["a live Ranked reconnect slot wins, a malformed id is ignored"] = function()
		local r = PlayerRouting.onJoin(facts(20, true, "match-0001"))
		Expect.equal(r.destination, "RankedReconnect")
		Expect.equal(r.matchId, "match-0001")
		Expect.equal(PlayerRouting.onJoin(facts(20, true, "bad id")).destination, "Hub")
	end,

	["read-only (newer) profiles go to the Hub"] = function()
		local f = PlayerRouting.factsFromProfile(profileAt(1), true)
		Expect.equal(PlayerRouting.onJoin(f).reason, "readOnlyProfile")
	end,

	["Ranked eligibility reports every unmet requirement with progress"] = function()
		local config = LiveConfig.default()
		local profile = ProfileSchema.default() -- never finished either tutorial record
		profile.Progression.Level = 7
		profile.CasualStats.Matches = 3
		local result = RankedEligibility.check(profile, false, config)
		Expect.falsy(result.eligible)
		Expect.deepEqual(result.failed, { "level", "tutorial", "casualMatches" })
		-- The First Knock (or its grandfathering) counts as the tutorial for Ranked.
		Expect.deepEqual(
			RankedEligibility.check(profileAt(7), false, config).failed,
			{ "level", "casualMatches" }
		)
		Expect.equal(result.level.current, 7)
		Expect.equal(result.level.target, 10)
		Expect.equal(result.casualMatches.current, 3)

		profile.Progression.Level = 10
		profile.Tutorial.Completed = true
		profile.CasualStats.Matches = 10
		Expect.truthy(RankedEligibility.check(profile, false, config).eligible)
		Expect.deepEqual(
			RankedEligibility.check(profile, true, config).failed,
			{ "readOnlyProfile" }
		)
		local off = LiveConfig.resolve({ ranked = false }, nil, nil)
		Expect.deepEqual(RankedEligibility.check(profile, false, off).failed, { "rankedDisabled" })
	end,

	["Ranked requirements are live-tunable"] = function()
		local config = LiveConfig.resolve(
			nil,
			{ ["ranked.minCasualMatches"] = 0, ["ranked.requireTutorial"] = false },
			nil
		)
		local profile = profileAt(10)
		Expect.truthy(RankedEligibility.check(profile, false, config).eligible)
	end,
}
