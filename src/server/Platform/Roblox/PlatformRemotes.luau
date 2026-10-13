--!strict
-- Creates the platform's two remotes and binds them to the gateway:
--   ReplicatedStorage.PlatformRemotes.PlatformRequest  (RemoteFunction: intent, payload → result)
--   ReplicatedStorage.PlatformRemotes.PlatformPush     (RemoteEvent: server → client topics)
-- The client never sends anything else through the platform.

local Ports = require(script.Parent.Parent.Ports)
local RemoteGateway = require(script.Parent.Parent.RemoteGateway)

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

function PlatformRemotes.bind(gateway: RemoteGateway.Gateway)
	local request = PlatformRemotes.folder():FindFirstChild("PlatformRequest") :: RemoteFunction
	request.OnServerInvoke = function(player: Player, intent: unknown, payload: unknown)
		return RemoteGateway.handle(gateway, player.UserId, intent, payload)
	end
end

return table.freeze(PlatformRemotes)
