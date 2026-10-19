--!strict
-- The one server-side analytics sink. Match code calls `emit`; platform services get the same
-- sink through `sink()` (their Ports.AnalyticsSink). Every event is validated against its contract
-- (Shared/Analytics/AnalyticsEvents) before it is recorded, so a malformed event is caught where
-- it is produced.
--
-- DELIVERY (docs/testing/ANALYTICS_DELIVERY.md): a validated event is mapped
-- (Shared/Analytics/RobloxAnalyticsMap) to at most one Roblox AnalyticsService call and put on a
-- bounded queue, which one background loop drains under a per-minute budget. Delivery is
-- best-effort and at-most-once: a full queue, a player who left, an engine error or a server
-- shutdown loses events (all counted in `stats()`); nothing is retried or deduplicated. Roblox only
-- accepts these events from published servers, so Studio logs event names and delivers nothing.
-- The recorded buffer (`drain`) is kept for harness checks.
--
-- Analytics never blocks or breaks gameplay: `emit` never yields and never throws.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AnalyticsEvents = require(ReplicatedStorage.Shared.Analytics.AnalyticsEvents)
local RobloxAnalyticsMap = require(ReplicatedStorage.Shared.Analytics.RobloxAnalyticsMap)

-- Not named AnalyticsService: that is this module's name.
local EngineAnalytics = game:GetService("AnalyticsService")

export type Record = { name: string, payload: { [string]: any }, at: number }
export type Stats = {
	delivered: number,
	dropped_queue_full: number,
	dropped_no_player: number,
	unmapped: number,
	failed: number,
	rejected_invalid: number,
	studio_skipped: number,
	queued: number,
}

local AnalyticsService = {}

local BUFFER_LIMIT = 500
local QUEUE_LIMIT = 1000
-- Use at most this share of the Roblox global limit (120 + 20 x CCU per minute); the rest is
-- headroom for any other AnalyticsService caller.
local BUDGET_SHARE = 0.5
local MIN_BUDGET_PER_MINUTE = 30
local TICK_SECONDS = 1
local SHUTDOWN_FLUSH_SECONDS = 3
local SHUTDOWN_FLUSH_MAX = 100

local buffer: { Record } = {}
local queue: { RobloxAnalyticsMap.Descriptor? } = {}
local queueHead = 1
local logNames = RunService:IsStudio()
local started = false
local tokens = 0
local environmentOverride: string? = nil

local counters = {
	delivered = 0,
	dropped_queue_full = 0,
	dropped_no_player = 0,
	unmapped = 0,
	failed = 0,
	rejected_invalid = 0,
	studio_skipped = 0,
}

-- "Env - DEV" / "Env - PRODUCTION" / "Env - UNKNOWN": CustomField03 on every delivered event.
local function environmentLabel(): string
	local name = environmentOverride or ReplicatedStorage:GetAttribute("SS_Environment") -- PlatformSystem
	if name == "production" then
		return "Env - PRODUCTION"
	elseif name == "private-dev" then
		return "Env - DEV"
	end
	return "Env - UNKNOWN"
end

local function fieldTable(fields: { string }): { [string]: string }
	local out: { [string]: string } = {
		[Enum.AnalyticsCustomFieldKeys.CustomField03.Name] = environmentLabel(),
	}
	if fields[1] then
		out[Enum.AnalyticsCustomFieldKeys.CustomField01.Name] = fields[1]
	end
	if fields[2] then
		out[Enum.AnalyticsCustomFieldKeys.CustomField02.Name] = fields[2]
	end
	return out
end

local function queued(): number
	return #queue - queueHead + 1
end

-- Sends one descriptor. Returns "delivered" | "no_player" | "failed".
local function send(descriptor: RobloxAnalyticsMap.Descriptor): string
	local player = Players:GetPlayerByUserId(descriptor.userId)
	if not player then
		return "no_player"
	end
	local fields = fieldTable(descriptor.fields)
	local ok = pcall(function()
		if descriptor.kind == "custom" then
			EngineAnalytics:LogCustomEvent(player, descriptor.eventName, descriptor.value, fields)
		elseif descriptor.kind == "economy" then
			local flow = if descriptor.flow == "Source"
				then Enum.AnalyticsEconomyFlowType.Source
				else Enum.AnalyticsEconomyFlowType.Sink
			EngineAnalytics:LogEconomyEvent(
				player,
				flow,
				descriptor.currency,
				descriptor.amount,
				descriptor.endingBalance,
				descriptor.transactionType,
				descriptor.itemSku,
				fields
			)
		elseif descriptor.kind == "onboarding" then
			EngineAnalytics:LogOnboardingFunnelStepEvent(
				player,
				descriptor.step,
				descriptor.stepName,
				fields
			)
		else
			EngineAnalytics:LogFunnelStepEvent(
				player,
				descriptor.funnelName,
				descriptor.funnelSessionId,
				descriptor.step,
				descriptor.stepName,
				fields
			)
		end
	end)
	return if ok then "delivered" else "failed"
end

local function sendNext(): boolean
	local descriptor = queue[queueHead]
	if not descriptor then
		return false
	end
	queue[queueHead] = nil
	queueHead += 1
	if queueHead > #queue then
		queue, queueHead = {}, 1
	end
	local result = send(descriptor)
	if result == "delivered" then
		counters.delivered += 1
	elseif result == "no_player" then
		counters.dropped_no_player += 1
	else
		counters.failed += 1
	end
	return true
end

local function budgetPerMinute(): number
	local ccu = #Players:GetPlayers()
	local limit = RobloxAnalyticsMap.RATE_BASE_PER_MINUTE
		+ RobloxAnalyticsMap.RATE_PER_CCU_PER_MINUTE * ccu
	return math.max(MIN_BUDGET_PER_MINUTE, math.floor(limit * BUDGET_SHARE))
end

-- Started on the first deliverable event, never in Studio.
local function startDelivery()
	if started then
		return
	end
	started = true
	task.spawn(function()
		while true do
			task.wait(TICK_SECONDS)
			local perMinute = budgetPerMinute()
			-- Token bucket holding at most one minute of budget, refilled every tick.
			tokens = math.min(perMinute, tokens + perMinute * TICK_SECONDS / 60)
			while tokens >= 1 and queued() > 0 do
				tokens -= 1
				pcall(sendNext)
			end
		end
	end)
	game:BindToClose(function()
		local deadline = os.clock() + SHUTDOWN_FLUSH_SECONDS
		local sent = 0
		while queued() > 0 and sent < SHUTDOWN_FLUSH_MAX and os.clock() < deadline do
			pcall(sendNext)
			sent += 1
		end
	end)
end

local function enqueue(name: string, payload: { [string]: any })
	local descriptor, reason = RobloxAnalyticsMap.map(name, payload)
	if not descriptor then
		if reason == "no_player" then
			counters.dropped_no_player += 1
		else
			counters.unmapped += 1
		end
		return
	end
	if RunService:IsStudio() then
		counters.studio_skipped += 1
		return
	end
	if queued() >= QUEUE_LIMIT then
		counters.dropped_queue_full += 1
		return
	end
	table.insert(queue, descriptor)
	startDelivery()
end

local function record(name: string, payload: { [string]: any }): boolean
	local problems = AnalyticsEvents.validate(name, payload)
	if #problems > 0 then
		counters.rejected_invalid += 1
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
	local ok, err = pcall(enqueue, name, payload)
	if not ok then
		counters.failed += 1
		warn("[Analytics] enqueue failed: " .. tostring(err))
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

-- Overrides the environment dimension ("production" | "private-dev"); by default it is read from
-- ReplicatedStorage attribute SS_Environment, which PlatformSystem sets from the universe.
function AnalyticsService.setEnvironment(name: string?)
	environmentOverride = name
end

-- Delivery counters (for the server console and tests).
function AnalyticsService.stats(): Stats
	return {
		delivered = counters.delivered,
		dropped_queue_full = counters.dropped_queue_full,
		dropped_no_player = counters.dropped_no_player,
		unmapped = counters.unmapped,
		failed = counters.failed,
		rejected_invalid = counters.rejected_invalid,
		studio_skipped = counters.studio_skipped,
		queued = queued(),
	}
end

-- The platform's view of this sink (Platform/Ports.AnalyticsSink).
function AnalyticsService.sink(): { emit: (name: string, payload: { [string]: any }) -> () }
	return {
		emit = function(name: string, payload: { [string]: any })
			AnalyticsService.emit(name, payload)
		end,
	}
end

-- Drains the recorded buffer (for harness checks); the delivery queue is separate.
function AnalyticsService.drain(): { Record }
	local out = buffer
	buffer = {}
	return out
end

return AnalyticsService
