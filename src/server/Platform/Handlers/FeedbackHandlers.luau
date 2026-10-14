--!strict
-- feedback.submit (docs/platform/PLAYER_FEEDBACK_SYSTEM.md): a player's bug report, suggestion or
-- other feedback, sent to the development team. The client supplies only a category, the message
-- and two untrusted hints (input type, coarse platform); the server fills in everything else from
-- its own state (Platform/FeedbackPolicy), applies the cooldown and the session cap, and hands the
-- report to the delivery port, which says whether it really arrived. A failed delivery is told to
-- the player as a failure, never as "received". Reports grant nothing.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ErrorCodes = require(ReplicatedStorage.Shared.Platform.ErrorCodes)
local FeedbackPolicy = require(script.Parent.Parent.FeedbackPolicy)
local PlatformServer = require(script.Parent.Parent.PlatformServer)

type Server = PlatformServer.Server

local FeedbackHandlers = {}

-- private-dev → "private-test"; a configured production universe → "production"; anything else
-- (Studio, unconfigured places) → "studio".
local function environmentOf(server: Server, studio: boolean): string
	if studio then
		return "studio"
	end
	local environment = server.live.environment
	if environment and environment.name == "private-dev" then
		return "private-test"
	end
	return if environment then "production" else "studio"
end

-- The trusted context for `userId`: server facts only (FeedbackPolicy.Context).
function FeedbackHandlers.context(server: Server, userId: number): FeedbackPolicy.Context?
	local ctx = server.ctx
	local facts = ctx.feedback.facts(userId)
	if not facts then
		return nil
	end
	local profile = ctx.profiles.get(userId)
	return {
		userId = userId,
		username = facts.username,
		displayName = facts.displayName,
		level = if profile then profile.Progression.Level else nil,
		build = facts.build,
		placeId = ctx.placeId,
		placeRole = server.role,
		environment = environmentOf(server, facts.studio),
		jobId = ctx.jobId,
		casualState = facts.casualState,
		modeId = facts.modeId,
		mapId = facts.mapId,
		phase = facts.phase,
		submittedAt = ctx.clock.now(),
	}
end

function FeedbackHandlers.routes(): { [string]: any }
	return {
		["feedback.submit"] = {
			bucket = "feedback",
			handler = function(server: Server, userId: number, payload): ErrorCodes.Result
				local ctx = server.ctx
				local now = ctx.clock.now()
				local blocked = FeedbackPolicy.blocked(server.feedback, userId, now)
				if blocked then
					local refused = ErrorCodes.fail(blocked)
					refused.data =
						{ retryIn = FeedbackPolicy.retryIn(server.feedback, userId, now) }
					return refused
				end
				local context = FeedbackHandlers.context(server, userId)
				if not context then
					return ErrorCodes.fail("PROFILE_NOT_READY")
				end
				local report, why =
					FeedbackPolicy.build(payload, context, FeedbackPolicy.reportId(server.random))
				if not report then
					return ErrorCodes.fail(why or "FEEDBACK_INVALID")
				end
				-- A valid attempt counts toward the cooldown and cap whether or not it arrives.
				FeedbackPolicy.record(server.feedback, userId, now)
				local delivered, detail = ctx.feedback.deliver(report)
				print(
					string.format(
						"[Feedback] %s %s from %d: %s",
						report.reportId,
						report.category,
						userId,
						if delivered
							then "delivered"
							else "not delivered (" .. tostring(detail) .. ")"
					)
				)
				if not delivered then
					return ErrorCodes.fail("FEEDBACK_UNAVAILABLE")
				end
				return ErrorCodes.ok({ reportId = report.reportId })
			end,
		},
	}
end

return table.freeze(FeedbackHandlers)
