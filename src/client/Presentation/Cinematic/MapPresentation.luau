--!strict
-- The client's map presentation (MapIntroController / MapOutroController / countdown in
-- PRESENTATION_ARCHITECTURE.md §2–4), driven only by the server's published match state
-- (ReplicatedStorage.MatchState: Phase, PhaseEndsAt, Map). Never acknowledged: a client that fails
-- or skips presentation cannot hold the match.
--
--   Intro phase     the map's authored intro (UX/SequenceRegistry → Maps/<content>/Presentation),
--                   joined part-way by late clients; the map sign and mode line (MapTitle) when none is authored
--   Countdown       3-2-1 cards against PhaseEndsAt, then GO on Live
--   Outro phase     the authored outro, holding its last frame
--   Podium          hand-off: camera and world restored, `onHandoff` listeners run (the Top 3
--                   stage, Top3StagePresenter); leaving Podium runs `onHandoffEnd` listeners
--   any other phase cancels whatever is playing and restores the world

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MapCatalog = require(Shared:WaitForChild("Catalog"):WaitForChild("MapCatalog"))
local MapContent = require(Shared:WaitForChild("Maps"):WaitForChild("MapContent"))
local MapSequences = require(Shared.Maps.MapSequences)
local MatchLifecycle = require(Shared:WaitForChild("Match"):WaitForChild("MatchLifecycle"))
local ModeCatalog = require(Shared:WaitForChild("Modes"):WaitForChild("ModeCatalog"))
local SequenceRegistry = require(Shared:WaitForChild("UX"):WaitForChild("SequenceRegistry"))
local SequencePlayer = require(script.Parent.SequencePlayer)
local MapTitle = require(script.Parent.MapTitle)

local MapPresentation = {}

local handoffListeners: { () -> () } = {}
local handoffEndListeners: { () -> () } = {}
local current: SequencePlayer.Handle? = nil
local lastPhase = ""

function MapPresentation.onHandoff(listener: () -> ())
	table.insert(handoffListeners, listener)
end

-- Runs when the Podium hand-off ends (the next phase, or this player leaving the round).
function MapPresentation.onHandoffEnd(listener: () -> ())
	table.insert(handoffEndListeners, listener)
end

local function endHandoff()
	for _, listener in handoffEndListeners do
		task.spawn(listener)
	end
end

local function cancel()
	local handle = current
	current = nil
	if handle then
		handle.cancel()
	end
end

local function strings(mapId: string, modeId: string): { [string]: string }
	local content = MapContent.get(mapId)
	local authored = content and content.presentation and content.presentation.strings
	if authored then
		return authored
	end
	local map = MapCatalog.get(mapId)
	local mode = ModeCatalog.get(modeId)
	return {
		mapTitle = if map then string.upper(map.displayName) else string.upper(mapId),
		modeTitle = if mode then string.upper(mode.displayName) else "",
		objective = "",
	}
end

-- The authored sequence for this moment, or nil (generic presentation).
local function authored(
	moment: "MapIntro" | "MapOutro",
	mapId: string
): (MapSequences.Sequence?, number)
	local registered = SequenceRegistry.resolve(moment, mapId)
	local content = MapContent.get(mapId)
	local sequences = content and content.presentation and content.presentation.sequences
	return MapSequences.find(sequences, registered.id), registered.maxSeconds
end

local function play(moment: "MapIntro" | "MapOutro", state: Folder, phaseName: string)
	local mapId = state:GetAttribute("Map") :: string
	local modeId = state:GetAttribute("Mode") :: string
	local map = workspace:FindFirstChild("Map")
	local sequence, cap = authored(moment, mapId)
	local text = strings(mapId, modeId)
	if not (sequence and map) then
		-- Generic: the title cards only, no camera takeover.
		if moment == "MapIntro" then
			MapTitle.sign(mapId, text.mapTitle, 2.2)
			if text.modeTitle ~= "" then
				task.delay(0.4, function()
					MapTitle.line(text.modeTitle, 1.8, "mode")
				end)
			end
		end
		return
	end
	local phaseEndsAt = state:GetAttribute("PhaseEndsAt")
	local phaseSeconds = (MatchLifecycle.DEFAULT_DURATIONS :: any)[phaseName] or sequence.duration
	local offset = if typeof(phaseEndsAt) == "number" and phaseEndsAt > 0
		then MapSequences.startOffset(
			sequence,
			phaseSeconds,
			phaseEndsAt,
			workspace:GetServerTimeNow()
		)
		else 0
	if offset == nil then
		return -- arrived after it ended
	end
	local content = MapContent.get(mapId)
	current = SequencePlayer.play(sequence, {
		map = map,
		mapId = mapId,
		strings = text,
		audio = content and content.audio,
	}, offset, cap, moment == "MapOutro")
end

local function countdown(state: Folder)
	local endsAt = state:GetAttribute("PhaseEndsAt")
	if typeof(endsAt) ~= "number" or endsAt <= 0 then
		return
	end
	task.spawn(function()
		local shown: { [number]: boolean } = {}
		while state:GetAttribute("Phase") == "Countdown" do
			local left = math.ceil(endsAt - workspace:GetServerTimeNow())
			if left >= 1 and left <= 3 and not shown[left] then
				shown[left] = true
				MapTitle.count(tostring(left), 0.8)
			end
			task.wait(0.05)
		end
	end)
end

local function onPhase(state: Folder, phase: string)
	if phase == lastPhase then
		return
	end
	local previous = lastPhase
	lastPhase = phase
	cancel()
	if previous == "Podium" then
		endHandoff()
	end
	if phase == "Intro" then
		play("MapIntro", state, "Intro")
	elseif phase == "Countdown" then
		countdown(state)
	elseif phase == "Live" and previous == "Countdown" then
		MapTitle.count("GO!", 0.7)
	elseif phase == "Outro" then
		play("MapOutro", state, "Outro")
	elseif phase == "Podium" then
		MapTitle.clear()
		for _, listener in handoffListeners do
			task.spawn(listener)
		end
	end
end

-- On a Hub only players in the round's gameplay region see its cinematics (the server publishes
-- each player's CasualState); a social player in the plaza keeps their own camera. Elsewhere there
-- is no CasualState and everyone on the server is in the match.
local function watchesMatch(): boolean
	local casual = Players.LocalPlayer:GetAttribute("CasualState")
	return casual == nil or casual == "playing" or casual == "postmatch"
end

function MapPresentation.start()
	local state = ReplicatedStorage:WaitForChild("MatchState", 60)
	if not (state and state:IsA("Folder")) then
		return
	end
	local folder = state :: Folder
	-- Phase is read each frame (a cheap attribute read) rather than trusted to change signals.
	RunService.Heartbeat:Connect(function()
		if not watchesMatch() then
			if lastPhase ~= "Social" then
				cancel()
				if lastPhase == "Podium" then
					endHandoff()
				end
				lastPhase = "Social" -- the current phase plays again once they enter the round
			end
			return
		end
		local phase = folder:GetAttribute("Phase")
		if typeof(phase) == "string" then
			local ok, err = pcall(onPhase, folder, phase)
			if not ok then
				warn("[MapPresentation] " .. tostring(err))
				cancel()
			end
		end
	end)
end

return MapPresentation
