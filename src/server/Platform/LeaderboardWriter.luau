--!strict
-- Submits a settled match to the leaderboards: the writes come from the pure LeaderboardPolicy
-- (Custom never writes, Career/Casual/Ranked stay separate, Ranked boards are season-scoped, an
-- unchanged level is not rewritten) and are executed through the LeaderboardPort. Called by the
-- post-match step after settlement; no client intent can reach it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Eligibility = require(Shared.Match.Eligibility)
local LeaderboardPolicy = require(Shared.Leaderboards.LeaderboardPolicy)
local MatchResult = require(Shared.Match.MatchResult)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local Ports = require(script.Parent.Ports)

export type Target = { clock: Ports.Clock, leaderboards: Ports.LeaderboardPort }

local LeaderboardWriter = {}

-- Returns how many writes succeeded and how many were attempted.
function LeaderboardWriter.submit(
	target: Target,
	result: MatchResult.Result,
	userId: number,
	grants: Eligibility.Grants,
	profile: ProfileSchema.Profile,
	options: LeaderboardPolicy.Options?
): (number, number)
	local writes = LeaderboardPolicy.contributions(
		result,
		userId,
		grants,
		profile,
		target.clock.now(),
		options
	)
	return LeaderboardWriter.execute(target, userId, writes)
end

-- The level board after a level change outside a match (claims). Returns writes done, attempted.
function LeaderboardWriter.submitLevel(
	target: Target,
	userId: number,
	profile: ProfileSchema.Profile
): (number, number)
	return LeaderboardWriter.execute(
		target,
		userId,
		LeaderboardPolicy.levelWrites(profile, target.clock.now())
	)
end

function LeaderboardWriter.execute(
	target: Target,
	userId: number,
	writes: { LeaderboardPolicy.Write }
): (number, number)
	local done = 0
	for _, write in writes do
		if target.leaderboards.write(write.key, userId, write.value, write.aggregate) then
			done += 1
		end
	end
	return done, #writes
end

return table.freeze(LeaderboardWriter)
