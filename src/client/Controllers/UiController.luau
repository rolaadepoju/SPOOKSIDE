--!strict
-- Mounts the slice's runtime screens for this place's role (published by the server as the
-- ReplicatedStorage attribute PlaceRole): the Router shows the loading card while it routes, the
-- Hub its minimum shell, and places that run a match (Beginner, Match, local test places) the
-- match screens. Saved settings (Player.SpkData.Settings) apply on every place.

local HttpService = game:GetService("HttpService")

local UI = script.Parent.Parent:WaitForChild("UI")
local Session = require(UI:WaitForChild("Session"))
local Screens = UI:WaitForChild("Screens")
local BeginnerScreens = require(Screens:WaitForChild("BeginnerScreens"))
local HubScreen = require(Screens:WaitForChild("HubScreen"))
local MatchScreens = require(Screens:WaitForChild("MatchScreens"))
local TravelCard = require(Screens:WaitForChild("TravelCard"))

local UiController = {}

local function settingsValue(): StringValue?
	local holder = Session.player:FindFirstChild("SpkData")
	local value = holder and holder:FindFirstChild("Settings")
	return if value and value:IsA("StringValue") then value else nil
end

local function applySavedSettings()
	local value = settingsValue()
	local raw = if value then value.Value else ""
	if raw == "" then
		return
	end
	local ok, decoded = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	if ok then
		Session.applySettings(decoded)
	end
end

function UiController.start()
	applySavedSettings()
	task.spawn(function()
		local holder = Session.player:WaitForChild("SpkData", 60)
		local value = holder and holder:WaitForChild("Settings", 10)
		if value and value:IsA("StringValue") then
			applySavedSettings()
			value.Changed:Connect(applySavedSettings)
		end
	end)
	local role = Session.role()
	if role == "Router" then
		-- LD-01: the Router only routes; this card stays until the teleport takes the player.
		TravelCard.show("Lighting the lanterns…")
		task.delay(20, function()
			TravelCard.show("Still lighting the lanterns…")
		end)
	elseif role == "Hub" then
		HubScreen.start()
	else
		if role == "Beginner" or role == "" then
			BeginnerScreens.start() -- first pick and tutorial prompts (local test places too)
		end
		MatchScreens.start(role)
	end
end

return UiController
