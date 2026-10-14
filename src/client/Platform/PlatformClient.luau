--!strict
-- Client wrapper for the platform remotes. Sends intents only and returns the server's
-- `{ ok, code?, data? }`; listens to push topics. The server decides everything; nothing the
-- client computes is trusted.
--
-- Review P1-5: the server creates the remotes after it reads its live config, so a client can
-- start first. `request` waits a few seconds for them instead of failing at once, and `on`
-- connects as soon as they appear. Pushes are hints: screens rebuild their state from snapshots
-- (query.hub, MatchState, PlayerGui.SpkData), never from a push they may have missed.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlatformClient = {}

PlatformClient.WAIT_SECONDS = 8

local listeners: { [string]: { (any) -> () } } = {}
local connecting = false

local function remotes(wait: boolean): Instance?
	local folder = ReplicatedStorage:FindFirstChild("PlatformRemotes")
	if folder or not wait then
		return folder
	end
	return ReplicatedStorage:WaitForChild("PlatformRemotes", PlatformClient.WAIT_SECONDS)
end

-- True once the server's platform system is running on this place.
function PlatformClient.available(): boolean
	return remotes(false) ~= nil
end

-- Sends an intent. Returns `{ ok = false, code = "SERVICE_UNAVAILABLE" }` when the platform is
-- not running here or the call failed.
function PlatformClient.request(
	intent: string,
	payload: { [string]: any }?
): { ok: boolean, code: string?, data: any? }
	local folder = remotes(true)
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

-- Subscribes to a push topic ("party", "queue", "staging", "teleportFailed", "graduation",
-- "playFailed", "partyInvite"). Connects once, whenever the remotes exist.
function PlatformClient.on(topic: string, callback: (any) -> ())
	local list = listeners[topic] or {}
	table.insert(list, callback)
	listeners[topic] = list
	if connecting then
		return
	end
	connecting = true
	task.spawn(function()
		-- An explicit timeout: places without the platform (local test places) never get the remotes,
		-- and the listeners simply stay idle there instead of warning about an infinite yield.
		local folder = remotes(false)
			or ReplicatedStorage:WaitForChild("PlatformRemotes", math.huge)
		local event: any = folder:WaitForChild("PlatformPush")
		event.OnClientEvent:Connect(function(name: string, data: any)
			for _, fn in listeners[name] or {} do
				task.spawn(fn, data)
			end
		end)
	end)
end

return PlatformClient
