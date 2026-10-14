--!strict
-- Mounts the slice's runtime screens for this place's role (published by the server as the
-- ReplicatedStorage attribute PlaceRole): the Router shows the loading card while it routes, the
-- Hub its minimum shell, and places that run a match (Beginner, Match, local test places) the
-- match screens. Saved settings (the SpkSettings player attribute) apply on every place.

local HttpService = game:GetService("HttpService")

local UI = script.Parent.Parent:WaitForChild("UI")
local Session = require(UI:WaitForChild("Session"))
local Screens = UI:WaitForChild("Screens")
local HubScreen = require(Screens:WaitForChild("HubScreen"))
local MatchScreens = require(Screens:WaitForChild("MatchScreens"))
local TravelCard = require(Screens:WaitForChild("TravelCard"))

local UiController = {}

local function applySavedSettings()
	local raw = Session.player:GetAttribute("SpkSettings")
	if typeof(raw) ~= "string" then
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
	Session.player:GetAttributeChangedSignal("SpkSettings"):Connect(applySavedSettings)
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
		MatchScreens.start(role)
	end
end

return UiController
