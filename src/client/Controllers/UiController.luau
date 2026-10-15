--!strict
-- Mounts the slice's runtime screens for this place's role (published by the server as the
-- ReplicatedStorage attribute PlaceRole): the Router shows the loading card while it routes, a
-- Tutorial place The First Knock (Screens/TutorialScreens), the
-- Hub its minimum shell plus the match screens of its own public Casual round (shown only while
-- this player is in it), and places that run a match (Beginner, Match, local test places) the
-- match screens. Saved settings (PlayerGui.SpkData.Settings) apply on every place.
--
-- One route at a time (UI/Router over UX/UiRoute): the Hub chrome and the match screens follow it,
-- so a social player never sees the Keep HUD and a player in the round never sees the Hub chrome.
--
-- Hub and Yard: entering or leaving the round respawns the body on the same server (Casual/HubCasualHost).
-- The "Through the Gate" card (Screens/GateTransition) covers that respawn; it is a same-server
-- transition, never travel. TravelCard stays for the Router and cross-server Ranked/Custom only.

local UI = script.Parent.Parent:WaitForChild("UI")
local Session = require(UI:WaitForChild("Session"))
local Kit = require(UI:WaitForChild("Kit"))
local Router = require(UI:WaitForChild("Router"))
local Screens = UI:WaitForChild("Screens")
local BeginnerScreens = require(Screens:WaitForChild("BeginnerScreens"))
local GateTransition = require(Screens:WaitForChild("GateTransition"))
local HubScreen = require(Screens:WaitForChild("HubScreen"))
local MatchScreens = require(Screens:WaitForChild("MatchScreens"))
local TravelCard = require(Screens:WaitForChild("TravelCard"))
local TutorialScreens = require(Screens:WaitForChild("TutorialScreens"))
local FirstKnockPresentation = require(
	script.Parent.Parent
		:WaitForChild("Presentation")
		:WaitForChild("Cinematic")
		:WaitForChild("FirstKnockPresentation")
)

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

local function haulSaved(): boolean
	local rewards = Session.data("Rewards")
	return typeof(rewards) == "table" and rewards.state == "saved"
end

function UiController.watchHubTransitions()
	local player = Session.player
	local last = player:GetAttribute("CasualState")
	player:GetAttributeChangedSignal("CasualState"):Connect(function()
		local now = player:GetAttribute("CasualState")
		if now == last then
			return
		end
		Kit.refreshInput() -- gameplay actions only inside the round
		local wasIn = typeof(last) == "string" and IN_GAME[last] == true
		local isIn = typeof(now) == "string" and IN_GAME[now] == true
		last = now
		if isIn and not wasIn then
			GateTransition.through()
		elseif wasIn and not isIn then
			GateTransition.back(haulSaved())
		end
	end)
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
	elseif role == "Tutorial" then
		-- The First Knock: its own world presentation and screens, never the match screens.
		task.spawn(FirstKnockPresentation.start)
		TutorialScreens.start()
	elseif role == "Hub" or role == "Beginner" then
		-- The Hub and THE YARD (the Beginner place; "Beginner" is internal only) run the SAME
		-- social shell: the Gate Ticket's PLAY, the tabs, Settings and Feedback, Monster Select,
		-- the results, the same-server "Through the Gate" card. The Yard is its variant (no
		-- Ranked tab) plus its own moments (the roster choice, the progression stamps).
		Router.start(role)
		HubScreen.start(if role == "Beginner" then "yard" else "hub")
		task.spawn(MatchScreens.start, role)
		UiController.watchHubTransitions()
		if role == "Beginner" then
			BeginnerScreens.start() -- the roster choice and the Yard's progression moments
		end
	else
		Router.start(role)
		if role == "" then
			BeginnerScreens.start() -- first pick on local test places
		end
		MatchScreens.start(role)
	end
end

return UiController
