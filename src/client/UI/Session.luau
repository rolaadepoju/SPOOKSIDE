--!strict
-- Client facts and calls the slice screens share: this place's role (published by the server),
-- platform intents and pushes, the match remotes, the published match state and the player's
-- settings applied locally (UI scale, Reduced Motion, sound-group volumes). Everything here only
-- reads server-published data or asks the server; nothing the client computes is trusted.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ControlSettings = require(Shared:WaitForChild("Input"):WaitForChild("ControlSettings"))
local PlatformClient = require(script.Parent.Parent.Platform.PlatformClient)
local PresentationSettings = require(script.Parent.Parent.Presentation.PresentationSettings)
local Kit = require(script.Parent.Kit)

local Session = {}

Session.player = Players.LocalPlayer

-- "Router" | "Tutorial" | "Beginner" | "Hub" | "Match" | "" (a place outside PlaceConfig, e.g. a
-- test place).
function Session.role(): string
	local role = ReplicatedStorage:GetAttribute("PlaceRole")
	if role == nil then
		ReplicatedStorage:GetAttributeChangedSignal("PlaceRole"):Wait()
		role = ReplicatedStorage:GetAttribute("PlaceRole")
	end
	return if typeof(role) == "string" then role else ""
end

Session.request = PlatformClient.request
Session.on = PlatformClient.on
Session.platformAvailable = PlatformClient.available

-- A match remote (ReplicatedStorage.Remotes): returns (ok, reason).
function Session.invoke(name: string, payload: any?): (boolean, string?)
	local folder = ReplicatedStorage:FindFirstChild("Remotes")
	local remote = folder and folder:FindFirstChild(name)
	if not remote or not remote:IsA("RemoteFunction") then
		return false, "unavailable"
	end
	local ok, accepted, reason = pcall(function()
		return remote:InvokeServer(payload)
	end)
	if not ok then
		return false, "unavailable"
	end
	return accepted == true, reason
end

-- The published match state folder, if this place runs a match.
function Session.matchState(timeout: number?): Folder?
	local found = ReplicatedStorage:FindFirstChild("MatchState")
	if found or not timeout then
		return found :: Folder?
	end
	return ReplicatedStorage:WaitForChild("MatchState", timeout) :: Folder?
end

-- A JSON child of MatchState (Scores, Results), decoded; nil when absent or empty.
function Session.json(holder: Instance?, name: string): any
	local value = holder and holder:FindFirstChild(name)
	if not value or not value:IsA("StringValue") or value.Value == "" then
		return nil
	end
	local ok, decoded = pcall(function()
		return HttpService:JSONDecode(value.Value)
	end)
	return if ok then decoded else nil
end

-- This player's own published value (Server/PlayerData: PlayerGui.SpkData.<name>), decoded.
function Session.data(name: string): any
	local playerGui = Session.player:FindFirstChildOfClass("PlayerGui")
	local holder = playerGui and playerGui:FindFirstChild("SpkData")
	local value = holder and holder:FindFirstChild(name)
	if not value or not value:IsA("StringValue") or value.Value == "" then
		return nil
	end
	local ok, decoded = pcall(function()
		return HttpService:JSONDecode(value.Value)
	end)
	return if ok then decoded else nil
end

-- The raw JSON of a published value ("" when absent), to detect changes cheaply.
function Session.rawData(name: string): string
	local playerGui = Session.player:FindFirstChildOfClass("PlayerGui")
	local holder = playerGui and playerGui:FindFirstChild("SpkData")
	local value = holder and holder:FindFirstChild(name)
	return if value and value:IsA("StringValue") then value.Value else ""
end

function Session.serverNow(): number
	return workspace:GetServerTimeNow()
end

-- Settings ------------------------------------------------------------------------------------

local settings: { [string]: any } = {}
local settingsListeners: { () -> () } = {}
local GROUPS = { "Music", "SFX", "Ambience", "UI" }
local GROUP_KEYS: { [string]: string } = {
	Music = "MusicVolume",
	SFX = "SfxVolume",
	Ambience = "AmbienceVolume",
	UI = "UiVolume",
}

-- Sound groups for every future sound (Music, SFX, Ambience, UI), each times Master.
local function soundGroup(name: string): SoundGroup
	local existing = SoundService:FindFirstChild(name)
	if existing and existing:IsA("SoundGroup") then
		return existing
	end
	local group = Instance.new("SoundGroup")
	group.Name = name
	group.Parent = SoundService
	return group
end

function Session.applySettings(values: { [string]: any }?)
	if typeof(values) ~= "table" then
		return
	end
	-- Missing keys take the model's defaults, so a new player's first session already matches
	-- what the Settings panel shows (Music and Ambience start at 80%, not 100%).
	settings = ControlSettings.sanitize(values) :: any
	-- Camera motion, camera shake and reduced flash are read by the presentation (Effects).
	PresentationSettings.set(settings)
	Kit.setReducedMotion(settings.ReducedMotion == true, settings.ReducedFlash == true)
	if typeof(settings.UIScale) == "number" then
		Kit.setUiScale(settings.UIScale)
	end
	local master = if typeof(settings.MasterVolume) == "number" then settings.MasterVolume else 1
	for _, name in GROUPS do
		local own = settings[GROUP_KEYS[name]]
		soundGroup(name).Volume = master * (if typeof(own) == "number" then own else 1)
	end
	for _, listener in settingsListeners do
		task.spawn(listener)
	end
end

function Session.settings(): { [string]: any }
	return table.clone(settings)
end

-- Calls `fn()` whenever settings are applied (a preview or a save). Returns a disconnect.
function Session.onSettings(fn: () -> ()): () -> ()
	table.insert(settingsListeners, fn)
	return function()
		local index = table.find(settingsListeners, fn)
		if index then
			table.remove(settingsListeners, index)
		end
	end
end

-- Saves through the gateway where the platform runs, else through the match remote.
function Session.saveSettings(values: { [string]: any }): boolean
	Session.applySettings(values)
	if PlatformClient.available() then
		local result = PlatformClient.request("settings.update", { settings = values })
		return result.ok
	end
	local ok = Session.invoke("UpdateSettings", values)
	return ok
end

return Session
