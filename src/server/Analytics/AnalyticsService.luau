--!strict
-- The one server-side analytics sink. Match code calls `emit`; platform services get the same
-- sink through `sink()` (their Ports.AnalyticsSink). Every event is validated against its contract
-- (Shared/Analytics/AnalyticsEvents) before it is recorded, so a malformed event is caught where
-- it is produced. The sink is a bounded in-memory buffer until a backend is chosen; swapping the
-- sink never touches emitters. NOTHING LEAVES THE SERVER: no event is delivered anywhere yet
-- (docs/testing/ANALYTICS_AUDIT.md). In Studio, and on the private dev universe
-- (`setLogNames`), each recorded event's name (never its payload) is printed to the server log.
--
-- Analytics never blocks or breaks gameplay: `emit` never yields and never throws.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AnalyticsEvents = require(ReplicatedStorage.Shared.Analytics.AnalyticsEvents)

export type Record = { name: string, payload: { [string]: any }, at: number }

local AnalyticsService = {}

local BUFFER_LIMIT = 500
local buffer: { Record } = {}
local logNames = RunService:IsStudio()

local function record(name: string, payload: { [string]: any }): boolean
	local problems = AnalyticsEvents.validate(name, payload)
	if #problems > 0 then
		warn("[Analytics] rejected " .. table.concat(problems, "; "))
		return false
	end
	table.insert(buffer, { name = name, payload = payload, at = os.time() })
	if #buffer > BUFFER_LIMIT then
		table.remove(buffer, 1)
	end
	if logNames then
		print(string.format("[Analytics] %s", name))
	end
	return true
end

function AnalyticsService.emit(name: string, payload: { [string]: any }): boolean
	local ok, recorded = pcall(record, name, payload)
	if not ok then
		warn("[Analytics] emit failed: " .. tostring(recorded))
		return false
	end
	return recorded
end

-- Prints each recorded event's name to the server log (the private dev universe turns it on, so a
-- live test can see which events fired in the F9 console). Names only; payloads stay in the buffer.
function AnalyticsService.setLogNames(enabled: boolean)
	logNames = enabled or RunService:IsStudio()
end

-- The platform's view of this sink (Platform/Ports.AnalyticsSink).
function AnalyticsService.sink(): { emit: (name: string, payload: { [string]: any }) -> () }
	return {
		emit = function(name: string, payload: { [string]: any })
			AnalyticsService.emit(name, payload)
		end,
	}
end

-- Drains the buffer (for a future sink, and for harness checks).
function AnalyticsService.drain(): { Record }
	local out = buffer
	buffer = {}
	return out
end

return AnalyticsService
