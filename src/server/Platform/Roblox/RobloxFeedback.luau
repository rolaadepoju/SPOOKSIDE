--!strict
-- The feedback port on Roblox servers (Ports.FeedbackPort, docs/platform/PLAYER_FEEDBACK_SYSTEM.md):
-- server facts about the sender, and delivery to the authenticated feedback relay over HTTPS.
--
-- Secrets. The relay URL and its bearer token are Roblox experience secrets read with
-- HttpService:GetSecret (set in the Creator Dashboard, never in this repository). They are passed
-- to HttpService:RequestAsync as Secret values and never live in source, attributes, remotes,
-- ReplicatedStorage or logs. The Discord webhook is not here at all: only the relay holds it.
-- Without the secrets (or with HTTP requests disabled) delivery fails cleanly and the player is
-- told it did not arrive.
--
-- Delivery is confirmed only by the relay's 2xx answer with { ok = true }. One retry on a network
-- error or a 5xx, never more; a 4xx (bad token, refused report) is not retried.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local RobloxFeedback = {}

RobloxFeedback.URL_SECRET = "spk_feedback_relay_url"
RobloxFeedback.TOKEN_SECRET = "spk_feedback_relay_token"
RobloxFeedback.ATTEMPTS = 2
RobloxFeedback.RETRY_SECONDS = 1.5

local function secret(name: string): any?
	local ok, value = pcall(function(): any
		return (HttpService :: any):GetSecret(name)
	end)
	return if ok then value else nil
end

local function attribute(instance: Instance?, name: string): string?
	local value = instance and instance:GetAttribute(name)
	return if typeof(value) == "string" then value else nil
end

-- Server facts about `userId` (nil when they are not on this server). Mode, map and phase are this
-- server's match (on a Hub: its Casual round; the casual state says whether they are in it).
function RobloxFeedback.facts(userId: number): { [string]: any }?
	local player = Players:GetPlayerByUserId(userId)
	if not player then
		return nil
	end
	local state = ReplicatedStorage:FindFirstChild("MatchState")
	return {
		username = player.Name,
		displayName = player.DisplayName,
		build = "place v" .. tostring(game.PlaceVersion),
		studio = RunService:IsStudio(),
		casualState = attribute(player, "CasualState"),
		modeId = attribute(state, "Mode"),
		mapId = attribute(state, "Map"),
		phase = attribute(state, "Phase"),
	}
end

-- Sends one report to the relay. True only when the relay confirmed it.
function RobloxFeedback.deliver(report: { [string]: any }): (boolean, string?)
	local url = secret(RobloxFeedback.URL_SECRET)
	local token = secret(RobloxFeedback.TOKEN_SECRET)
	if url == nil or token == nil then
		return false, "relay not configured"
	end
	local body = HttpService:JSONEncode({ v = 1, report = report })
	local headers: { [string]: any } = {
		["Content-Type"] = "application/json",
		Authorization = token:AddPrefix("Bearer "),
	}
	for attempt = 1, RobloxFeedback.ATTEMPTS do
		local ok, response = pcall(function(): any
			return HttpService:RequestAsync({
				Url = url,
				Method = "POST",
				Headers = headers,
				Body = body,
			} :: any)
		end)
		if ok and response.Success then
			local decoded, answer = pcall(function(): any
				return HttpService:JSONDecode(response.Body)
			end)
			if decoded and typeof(answer) == "table" and answer.ok == true then
				return true, nil
			end
			return false, "relay did not confirm"
		end
		local status = if ok then response.StatusCode else nil
		local retryable = not ok or (typeof(status) == "number" and status >= 500)
		if not retryable or attempt == RobloxFeedback.ATTEMPTS then
			return false, if ok then "relay status " .. tostring(status) else "network error"
		end
		task.wait(RobloxFeedback.RETRY_SECONDS)
	end
	return false, "relay unreachable"
end

function RobloxFeedback.port(): { [string]: any }
	return {
		facts = RobloxFeedback.facts,
		deliver = RobloxFeedback.deliver,
	}
end

return table.freeze(RobloxFeedback)
