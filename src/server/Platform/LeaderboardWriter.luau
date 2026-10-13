--!strict
-- Submits a settled match to the leaderboards: the writes come from the pure LeaderboardPolicy
-- (Custom never writes, Career/Casual/Ranked stay separate, Ranked boards are season-scoped) and
-- are executed through the LeaderboardPort. Called by the match service after settlement; no
-- client intent can reach it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Eligibility = require(Shared.Match.Eligibility)
local LeaderboardPolicy = require(Shared.Leaderboards.LeaderboardPolicy)
local MatchResult = require(Shared.Match.MatchResult)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local Ports = require(script.Parent.Ports)

local LeaderboardWriter = {}

-- Returns how many writes succeeded and how many were attempted.
function LeaderboardWriter.submit(
	ctx: Ports.Context,
	result: MatchResult.Result,
	userId: number,
	grants: Eligibility.Grants,
	profile: ProfileSchema.Profile
): (number, number)
	local writes = LeaderboardPolicy.contributions(result, userId, grants, profile, ctx.clock.now())
	local done = 0
	for _, write in writes do
		if ctx.leaderboards.write(write.key, userId, write.value, write.aggregate) then
			done += 1
		end
	end
	return done, #writes
end

return table.freeze(LeaderboardWriter)
