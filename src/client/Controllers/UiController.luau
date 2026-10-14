--!strict
-- Mounts the slice's runtime screens for this place's role (published by the server as the
-- ReplicatedStorage attribute PlaceRole): the Router shows the loading card while it routes, the
-- Hub its minimum shell plus the match screens of its own public Casual round (shown only while
-- this player is in it), and places that run a match (Beginner, Match, local test places) the
-- match screens. Saved settings (PlayerGui.SpkData.Settings) apply on every place.
--
-- Hub: entering or leaving the round respawns the body on the same server (Casual/HubCasualHost).
-- The "Through the Gate" card covers that respawn; it is a same-server transition, never travel.

local UI = script.Parent.Parent:WaitForChild("UI")
local Session = require(UI:WaitForChild("Session"))
local Kit = require(UI:WaitForChild("Kit"))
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

-- Hub only: the same-server transition card while the body moves between the plaza and the round.
local IN_GAME: { [string]: boolean } = { playing = true, postmatch = true }
local TRANSITION_TIMEOUT = 6 -- seconds; the card never stays up longer than this

function UiController.watchHubTransitions()
	local player = Session.player
	local last = player:GetAttribute("CasualState")
	local token = 0
	local function cover(line: string)
		token += 1
		local mine = token
		TravelCard.show(line)
		local spawned = false
		local connection = player.CharacterAdded:Connect(function()
			spawned = true
		end)
		task.spawn(function()
			local started = os.clock()
			while not spawned and os.clock() - started < TRANSITION_TIMEOUT do
				task.wait(0.1)
			end
			connection:Disconnect()
			task.wait(0.8) -- the new body settles on its spawn before the card lifts
			if mine == token then
				TravelCard.hide()
			end
		end)
	end
	while true do
		task.wait(0.1)
		local now = player:GetAttribute("CasualState")
		if now ~= last then
			Kit.refreshInput() -- gameplay actions only inside the round
			local wasIn = typeof(last) == "string" and IN_GAME[last] == true
			local isIn = typeof(now) == "string" and IN_GAME[now] == true
			last = now
			if isIn and not wasIn then
				cover("Through the Gate…")
			elseif wasIn and not isIn then
				cover("Back to the Hub…")
			end
		end
	end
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
		task.spawn(MatchScreens.start, role)
		task.spawn(UiController.watchHubTransitions)
	else
		if role == "Beginner" or role == "" then
			BeginnerScreens.start() -- first pick and tutorial prompts (local test places too)
		end
		MatchScreens.start(role)
	end
end

return UiController
