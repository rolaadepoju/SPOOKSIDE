--!strict
-- report.submit. The server fills in everything it observed (place, server, match, phase); the
-- reporter supplies the target, a category and a short note. The answer never reveals anything
-- about the target or other reports.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local ErrorCodes = require(Shared.Platform.ErrorCodes)
local ReportPolicy = require(Shared.Moderation.ReportPolicy)
local PlatformServer = require(script.Parent.Parent.PlatformServer)

type Server = PlatformServer.Server

local ModerationHandlers = {}

-- Did this server see the target with the reporter? Same server now, or the same match roster.
function ModerationHandlers.observed(server: Server, target: number): boolean
	if server.ctx.players.isHere(target) then
		return true
	end
	local match = server.match
	if not match then
		return false
	end
	if match.present[target] or match.sessions.sessions[target] then
		return true
	end
	local roster = match.roster
	return roster ~= nil and table.find(roster.config.expectedPlayers, target) ~= nil
end

function ModerationHandlers.routes(): { [string]: any }
	return {
		["report.submit"] = {
			bucket = "report",
			handler = function(server: Server, userId: number, payload)
				local now = server.ctx.clock.now()
				local target = payload.targetUserId
				local why = ReportPolicy.check(
					server.reports,
					userId,
					target,
					payload.category,
					ModerationHandlers.observed(server, target),
					now
				)
				if why then
					return ErrorCodes.failReason("report", why)
				end
				local match = server.match
				local report: ReportPolicy.Report = {
					reportId = server.ctx.ids.newId(),
					reporterUserId = userId,
					targetUserId = target,
					category = payload.category :: ReportPolicy.Category,
					note = ReportPolicy.cleanNote(payload.note),
					at = now,
					placeRole = server.role,
					jobId = server.ctx.jobId,
					matchId = if match then match.entry.matchId else nil,
					matchType = if match then match.entry.matchType else nil,
					phase = if match then match.phase else nil,
				}
				if not server.ctx.reports.submit(report) then
					return ErrorCodes.fail("SERVICE_UNAVAILABLE")
				end
				ReportPolicy.record(server.reports, userId, target, payload.category, now)
				return ErrorCodes.ok()
			end,
		},
	}
end

return table.freeze(ModerationHandlers)
