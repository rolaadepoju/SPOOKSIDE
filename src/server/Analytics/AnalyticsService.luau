--!strict
-- Server-side analytics emitter. Every event is validated against its contract
-- (Shared/Analytics/AnalyticsEvents) before it is recorded, so a malformed event is caught where
-- it is produced. The sink is a bounded in-memory buffer (and a Studio log line) until a backend
-- is chosen; swapping the sink never touches emitters.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AnalyticsEvents = require(ReplicatedStorage.Shared.Analytics.AnalyticsEvents)

export type Record = { name: string, payload: { [string]: any }, at: number }

local AnalyticsService = {}

local BUFFER_LIMIT = 500
local buffer: { Record } = {}

function AnalyticsService.emit(name: string, payload: { [string]: any }): boolean
	local problems = AnalyticsEvents.validate(name, payload)
	if #problems > 0 then
		warn("[Analytics] rejected " .. table.concat(problems, "; "))
		return false
	end
	table.insert(buffer, { name = name, payload = payload, at = os.time() })
	if #buffer > BUFFER_LIMIT then
		table.remove(buffer, 1)
	end
	if RunService:IsStudio() then
		print(string.format("[Analytics] %s", name))
	end
	return true
end

-- Drains the buffer (for a future sink, and for harness checks).
function AnalyticsService.drain(): { Record }
	local out = buffer
	buffer = {}
	return out
end

return AnalyticsService
