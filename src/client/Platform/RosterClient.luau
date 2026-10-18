--!strict
-- The launch roster on the client (docs/architecture/PLAYER_DATA_AND_PROGRESSION.md §2.1): the
-- player's own published roster (PlayerGui.SpkData.Roster, written by the server's
-- Systems/RosterSystem from Meta/MonsterRoster) and the one way to submit the open unlock choice.
-- The server decides everything; nothing computed here is trusted.
--
-- This is the client API for every presentation of the choice: the Beginner interim screen
-- (UI/Screens/Beginner/RosterChoice) today, and the Yard's Monster Hall doors later. A door
-- presentation reads `pending()` to know which doors are open (its `options`) and whether the
-- choice can be made now (`available`), plays its own beat, then calls `choose(monsterId)`.
--
--   RosterClient.view()          the published roster (MonsterRoster.View) or nil before it arrives
--   RosterClient.pending()       the open choice { kind, key, level, options, available } or nil
--   RosterClient.owns(id)        whether the published roster says the player owns `id`
--   RosterClient.choose(id)      submits the choice; returns { ok, code?, data? } (the server's
--                                roster.choose answer, or the match-side remote on a test place
--                                without the platform). Yields; call it from a task.
--   RosterClient.onChanged(fn)   fn() on every change of the published roster; returns a disconnect

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlatformClient = require(script.Parent.PlatformClient)
local MonsterRoster = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Meta"):WaitForChild("MonsterRoster")
)

local RosterClient = {}

RosterClient.DATA_NAME = "Roster"
RosterClient.REMOTE = "ChooseMonster" -- Systems/RosterSystem, places without the platform only

export type Result = { ok: boolean, code: string?, data: any? }

local lastRaw = ""
local lastView: MonsterRoster.View? = nil
local listeners: { () -> () } = {}
local watching = false

local function value(): StringValue?
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local holder = playerGui and playerGui:FindFirstChild("SpkData")
	local found = holder and holder:FindFirstChild(RosterClient.DATA_NAME)
	return if found and found:IsA("StringValue") then found else nil
end

function RosterClient.view(): MonsterRoster.View?
	local holder = value()
	local raw = if holder then holder.Value else ""
	if raw ~= lastRaw then
		lastRaw = raw
		local ok, decoded = pcall(function()
			return HttpService:JSONDecode(raw)
		end)
		lastView = if raw ~= "" and ok and typeof(decoded) == "table" then decoded else nil
	end
	return lastView
end

function RosterClient.pending(): MonsterRoster.PendingView?
	local current = RosterClient.view()
	return if typeof(current) == "table" and typeof(current.pending) == "table"
		then current.pending
		else nil
end

function RosterClient.owns(monsterId: string): boolean
	local current = RosterClient.view()
	return typeof(current) == "table"
		and typeof(current.owned) == "table"
		and table.find(current.owned, monsterId) ~= nil
end

local CODES: { [string]: string } = {
	inPlay = "MATCH_IN_PROGRESS",
	rateLimited = "RATE_LIMITED",
	malformed = "REQUEST_INVALID",
}

function RosterClient.choose(monsterId: string): Result
	-- A test place without the platform: the match-side remote (same server rules).
	local folder = ReplicatedStorage:FindFirstChild("Remotes")
	local remote = folder and folder:FindFirstChild(RosterClient.REMOTE)
	if remote and remote:IsA("RemoteFunction") then
		local ok, accepted, code = pcall(function()
			return remote:InvokeServer({ monster = monsterId })
		end)
		if not ok then
			return { ok = false, code = "SERVICE_UNAVAILABLE" }
		end
		local reason = if typeof(code) == "string" then code else nil
		return { ok = accepted == true, code = if reason then CODES[reason] or reason else nil }
	end
	return PlatformClient.request("roster.choose", { monster = monsterId })
end

local function watch()
	if watching then
		return
	end
	watching = true
	task.spawn(function()
		local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
		-- Explicit timeouts: a place that never publishes a roster keeps the listeners idle.
		local holder = playerGui:WaitForChild("SpkData", math.huge)
		local found = holder:WaitForChild(RosterClient.DATA_NAME, math.huge) :: StringValue
		local function fire()
			for _, listener in table.clone(listeners) do
				task.spawn(listener)
			end
		end
		found.Changed:Connect(fire)
		fire()
	end)
end

function RosterClient.onChanged(fn: () -> ()): () -> ()
	table.insert(listeners, fn)
	watch()
	return function()
		local index = table.find(listeners, fn)
		if index then
			table.remove(listeners, index)
		end
	end
end

return table.freeze(RosterClient)
