--!strict
-- Client wrapper for the platform remotes, for future UI (Figma-first; no UI is built here).
-- Sends intents only and returns the server's `{ ok, code?, data? }`; listens to push topics.
-- The server decides everything; nothing the client computes is trusted.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlatformClient = {}

local listeners: { [string]: { (any) -> () } } = {}
local connected = false

local function remotes(): Instance?
	return ReplicatedStorage:FindFirstChild("PlatformRemotes")
end

-- True once the server's platform system is running on this place.
function PlatformClient.available(): boolean
	return remotes() ~= nil
end

-- Sends an intent. Returns `{ ok = false, code = "SERVICE_UNAVAILABLE" }` when the platform is
-- not running here or the call failed.
function PlatformClient.request(
	intent: string,
	payload: { [string]: any }?
): { ok: boolean, code: string?, data: any? }
	local folder = remotes()
	local remote = folder and folder:FindFirstChild("PlatformRequest")
	if not remote then
		return { ok = false, code = "SERVICE_UNAVAILABLE" }
	end
	local ok, result = pcall(function()
		return (remote :: any):InvokeServer(intent, payload or {})
	end)
	if not ok or typeof(result) ~= "table" then
		return { ok = false, code = "SERVICE_UNAVAILABLE" }
	end
	return result
end

-- Subscribes to a push topic ("party", "queue", "teleportFailed", "graduation", "partyInvite").
function PlatformClient.on(topic: string, callback: (any) -> ())
	local list = listeners[topic] or {}
	table.insert(list, callback)
	listeners[topic] = list
	if connected then
		return
	end
	local folder = remotes()
	local push = folder and folder:FindFirstChild("PlatformPush")
	if push then
		connected = true
		(push :: any).OnClientEvent:Connect(function(name: string, data: any)
			for _, fn in listeners[name] or {} do
				task.spawn(fn, data)
			end
		end)
	end
end

return PlatformClient
