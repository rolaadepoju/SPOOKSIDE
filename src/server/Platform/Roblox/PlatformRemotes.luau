--!strict
-- Creates the platform's two remotes and binds them to the gateway:
--   ReplicatedStorage.PlatformRemotes.PlatformRequest  (RemoteFunction: intent, payload → result)
--   ReplicatedStorage.PlatformRemotes.PlatformPush     (RemoteEvent: server → client topics)
-- The client never sends anything else through the platform.

local Ports = require(script.Parent.Parent.Ports)
local RemoteGateway = require(script.Parent.Parent.RemoteGateway)
local PlayerData = require(script.Parent.Parent.Parent.PlayerData)

local PlatformRemotes = {}

function PlatformRemotes.folder(): Instance
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local folder = ReplicatedStorage:FindFirstChild("PlatformRemotes")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "PlatformRemotes"
		local request = Instance.new("RemoteFunction")
		request.Name = "PlatformRequest"
		request.Parent = folder
		local push = Instance.new("RemoteEvent")
		push.Name = "PlatformPush"
		push.Parent = folder
		folder.Parent = ReplicatedStorage
	end
	return folder :: Instance
end

function PlatformRemotes.push(): Ports.ClientPush
	local Players = game:GetService("Players")
	local event = PlatformRemotes.folder():FindFirstChild("PlatformPush") :: RemoteEvent
	return {
		send = function(userId: number, topic: string, data: { [string]: any })
			local p = Players:GetPlayerByUserId(userId)
			if p then
				event:FireClient(p, topic, data)
			end
		end,
	}
end

-- `verbose` (Studio and the private dev universe): every refused intent is printed with its code,
-- so a live test can read why PLAY or Play again failed in the F9 server log. A handler crash
-- (INTERNAL) is always warned with its message. Server log only; the client still gets the code.
function PlatformRemotes.bind(gateway: RemoteGateway.Gateway, verbose: boolean?)
	local request = PlatformRemotes.folder():FindFirstChild("PlatformRequest") :: RemoteFunction
	request.OnServerInvoke = function(player: Player, intent: unknown, payload: unknown)
		local errorsBefore = #gateway.errors
		local result = RemoteGateway.handle(gateway, player.UserId, intent, payload)
		if result.ok and intent == "settings.update" and typeof(result.data) == "table" then
			-- Keep the player's settings snapshot current, so every screen that reads it agrees.
			task.spawn(PlayerData.set, player, "Settings", (result.data :: any).settings)
		end
		if not result.ok then
			local name = string.sub(tostring(intent), 1, 40)
			if result.code == "INTERNAL" and #gateway.errors > errorsBefore then
				warn(
					string.format(
						"[Platform] %s from %d crashed: %s",
						name,
						player.UserId,
						gateway.errors[#gateway.errors].message
					)
				)
			elseif verbose then
				local reason = typeof(result.data) == "table" and (result.data :: any).reason or nil
				print(
					string.format(
						"[Platform] %s from %d refused: %s%s",
						name,
						player.UserId,
						tostring(result.code),
						if reason then " (" .. tostring(reason) .. ")" else ""
					)
				)
			end
		end
		return result
	end
end

return table.freeze(PlatformRemotes)
