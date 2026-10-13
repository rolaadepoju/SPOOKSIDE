--!strict
-- Player arrival on a Router, Hub or Beginner server, after the persistence layer has loaded the
-- profile (read through ProfilePort; this module never loads or saves profiles).
--
--   1. a live Ranked/Custom/Casual reconnect slot for THIS user → back to that match
--   2. otherwise PlayerRouting (levels 1-4 Beginner, 5+ Hub, graduation pending derived from the
--      profile so it survives disconnects)
--   3. stay when already on the right place; never move anyone based on client input
--
-- A failed reconnect-store read does not block the player: they are routed normally and the
-- decision is marked `degraded` so the server can retry the lookup shortly after.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PlayerRouting = require(ReplicatedStorage.Shared.Routing.PlayerRouting)
local MatchDirectory = require(script.Parent.MatchDirectory)
local Ports = require(script.Parent.Ports)
local ReconnectStore = require(script.Parent.ReconnectStore)
local TeleportPolicy = require(script.Parent.TeleportPolicy)

export type Decision = {
	action: "stay" | "teleport" | "wait",
	purpose: TeleportPolicy.Purpose?,
	target: Ports.TeleportTarget?,
	matchId: string?,
	runGraduation: boolean,
	reason: string,
	degraded: boolean,
}

local ArrivalRouter = {}

local function decision(action: "stay" | "teleport" | "wait", reason: string): Decision
	return { action = action, runGraduation = false, reason = reason, degraded = false }
end

function ArrivalRouter.decide(ctx: Ports.Context, userId: number, currentRole: string): Decision
	local profile, readOnly = ctx.profiles.get(userId)
	if not profile then
		return decision("wait", "profileNotReady")
	end
	local okStore, pointer, entry = ReconnectStore.lookup(ctx, userId)
	if okStore and pointer and entry then
		local result = decision("teleport", "reconnect")
		result.purpose = "reconnect"
		result.target = MatchDirectory.target(entry)
		result.matchId = entry.matchId
		return result
	end
	local facts = PlayerRouting.factsFromProfile(profile, readOnly, nil)
	local route = if currentRole == "Beginner"
		then PlayerRouting.admitToBeginner(facts)
		else PlayerRouting.onJoin(facts)
	local destination: string = route.destination
	if destination == "Stay" or destination == currentRole then
		local result = decision("stay", route.reason)
		result.runGraduation = route.runGraduation
		result.degraded = not okStore
		return result
	end
	local placeId = ctx.places.placeFor(destination)
	if not placeId then
		local result =
			decision(if currentRole == "Router" then "wait" else "stay", "placeNotConfigured")
		result.degraded = true
		return result
	end
	local result = decision("teleport", route.reason)
	result.purpose = if destination == "Beginner"
		then "toBeginner"
		elseif route.runGraduation then "graduation"
		else "toHub"
	result.target = { placeId = placeId }
	result.runGraduation = route.runGraduation
	result.degraded = not okStore
	return result
end

return table.freeze(ArrivalRouter)
