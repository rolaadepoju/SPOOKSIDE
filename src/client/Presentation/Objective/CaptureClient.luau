--!strict
-- The client's one reader of the Capture the Pumpkin state the server replicates on
-- ReplicatedStorage.MatchState: the `Capture` snapshot (JSON StringValue) and the `CaptureEvents`
-- batch (JSON StringValue). Everything that presents Capture (the HUD, the pumpkin markers and
-- Hearth rings, the audio) reads it here, so the JSON is decoded once per change and the events are
-- de-duplicated by `seq` in one place (UX/CaptureHudView.fresh).
--
-- Presentation only: nothing here decides gameplay. A missed event never desyncs anything; the next
-- snapshot corrects every reader.
--
-- Clock. The payload's times are the simulation clock (see UX/CaptureHudView). `clock()` is that
-- clock on this client: anchored to the payload's own `now` when the server publishes it (exact up
-- to network delay), else the simulation's own newest frame (Gameplay/Simulation.clock), the same
-- clock the pumpkin's `candleEnd` attribute and the body's cooldowns are written on.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CaptureHudView = require(Shared:WaitForChild("UX"):WaitForChild("CaptureHudView"))
local CaptureTeamView = require(Shared:WaitForChild("UX"):WaitForChild("CaptureTeamView"))
local Simulation = require(Shared:WaitForChild("Gameplay"):WaitForChild("Simulation"))

local CaptureClient = {}

CaptureClient.MODE_ID = "capture_the_pumpkin"

local started = false
local snapshot: { [string]: any }? = nil
local receivedAt = 0
local lastSeq: number? = nil -- nil until the first read of the events (the join baseline)
local eventListeners: { (event: { [string]: any }) -> () } = {}
local changeListeners: { () -> () } = {}
local folder: Instance? = nil

local function decode(holder: Instance?): any
	if not holder or not holder:IsA("StringValue") or holder.Value == "" then
		return nil
	end
	local ok, value = pcall(HttpService.JSONDecode, HttpService, holder.Value)
	return if ok then value else nil
end

local function notifyChanged()
	for _, listener in table.clone(changeListeners) do
		task.spawn(listener)
	end
end

local function readSnapshot(holder: Instance?)
	local value = decode(holder)
	snapshot = if type(value) == "table" then value else nil
	receivedAt = os.clock()
	notifyChanged()
end

local function readEvents(holder: Instance?)
	local value = decode(holder)
	if value == nil then
		-- Cleared for a new round (or never published): the next batch is all new.
		lastSeq = 0
		return
	end
	local fresh, highest = CaptureHudView.fresh(lastSeq, value)
	lastSeq = highest
	for _, event in fresh do
		for _, listener in table.clone(eventListeners) do
			task.spawn(listener, event)
		end
	end
end

local function bindChild(child: Instance, initial: boolean)
	if not child:IsA("StringValue") then
		return
	end
	if child.Name == "Capture" then
		readSnapshot(child)
		child.Changed:Connect(function()
			readSnapshot(child)
		end)
	elseif child.Name == "CaptureEvents" then
		-- A client that joins mid-match baselines on the batch already there (nothing in it is
		-- new). A value created after we started listening is all new.
		if lastSeq == nil and (not initial or child.Value == "") then
			lastSeq = 0
		end
		readEvents(child)
		child.Changed:Connect(function()
			readEvents(child)
		end)
	end
end

local function bindFolder(found: Instance)
	folder = found
	for _, child in found:GetChildren() do
		bindChild(child, true)
	end
	found.ChildAdded:Connect(function(child)
		bindChild(child, false)
	end)
end

-- Starts reading MatchState (idempotent). Safe to call before the folder exists.
function CaptureClient.start()
	if started then
		return
	end
	started = true
	local existing = ReplicatedStorage:FindFirstChild("MatchState")
	if existing then
		bindFolder(existing)
	end
	ReplicatedStorage.ChildAdded:Connect(function(child)
		if child.Name == "MatchState" then
			bindFolder(child)
		end
	end)
end

-- True while this round is Capture the Pumpkin.
function CaptureClient.isCapture(): boolean
	local current = folder
	return current ~= nil and current:GetAttribute("Mode") == CaptureClient.MODE_ID
end

-- The latest decoded `Capture` snapshot, nil before the first publish / after a reset.
function CaptureClient.snapshot(): { [string]: any }?
	return snapshot
end

-- The simulation clock on this client (see the header).
function CaptureClient.clock(): number
	local current = snapshot
	if current and type(current.now) == "number" then
		return current.now + (os.clock() - receivedAt)
	end
	return Simulation.clock()
end

-- The local player's team (1 or 2), 0 when none (a spectator, a Keep round).
function CaptureClient.myTeam(): number
	local player = Players.LocalPlayer
	return CaptureTeamView.teamOf(if player then player:GetAttribute("SS_Team") else nil)
end

-- A pumpkin's raw snapshot row (by owner team), nil when not published.
function CaptureClient.pumpkin(owner: number): { [string]: any }?
	local current = snapshot
	local row = if current then CaptureHudView.keyed(current.pumpkins, owner) else nil
	return if type(row) == "table" then row else nil
end

-- Calls `listener` for every NEW event (de-duplicated by seq). Returns the disconnect.
function CaptureClient.onEvent(listener: (event: { [string]: any }) -> ()): () -> ()
	table.insert(eventListeners, listener)
	return function()
		local index = table.find(eventListeners, listener)
		if index then
			table.remove(eventListeners, index)
		end
	end
end

-- Calls `listener` whenever a new snapshot arrives. Returns the disconnect.
function CaptureClient.onChanged(listener: () -> ()): () -> ()
	table.insert(changeListeners, listener)
	return function()
		local index = table.find(changeListeners, listener)
		if index then
			table.remove(changeListeners, index)
		end
	end
end

return CaptureClient
