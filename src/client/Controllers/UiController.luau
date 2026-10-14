--!strict
-- Mounts the slice's runtime screens for this place's role (published by the server as the
-- ReplicatedStorage attribute PlaceRole): the Router shows the loading card while it routes, the
-- Hub its minimum shell, and places that run a match (Beginner, Match, local test places) the
-- match screens. Saved settings (PlayerGui.SpkData.Settings) apply on every place.

local UI = script.Parent.Parent:WaitForChild("UI")
local Session = require(UI:WaitForChild("Session"))
local Screens = UI:WaitForChild("Screens")
local BeginnerScreens = require(Screens:WaitForChild("BeginnerScreens"))
local HubScreen = require(Screens:WaitForChild("HubScreen"))
local MatchScreens = require(Screens:WaitForChild("MatchScreens"))
local TravelCard = require(Screens:WaitForChild("TravelCard"))

local UiController = {}

local lastSettings = ""

local function applySavedSettings()
	local raw = Session.rawData("Settings")
	if raw == "" or raw == lastSettings then
		return
	end
	lastSettings = raw
	Session.applySettings(Session.data("Settings"))
end

function UiController.start()
	task.spawn(function()
		-- A snapshot, read whenever it is there (no one-shot event to miss).
		while true do
			applySavedSettings()
			task.wait(2)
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
