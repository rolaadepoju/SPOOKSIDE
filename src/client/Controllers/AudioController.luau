--!strict
-- Starts the client's audio (docs/audio/AUDIO_RUNTIME.md): the SoundGroups exist from the first
-- frame at the Settings defaults (UI/Session applies the player's own sliders when they arrive),
-- then Presentation/Audio/GameAudio follows the pumpkin, the actors and the match, and on the Hub
-- Presentation/Audio/HubAmbience schedules its sparse one-shots. Presentation/Audio/MusicDirector is
-- the one music owner: it follows the UI Router's route (forwarded here) and the match / shop state.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AudioFolder = script.Parent.Parent:WaitForChild("Presentation"):WaitForChild("Audio")
local Router = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("Router"))
local AudioPlayer = require(AudioFolder:WaitForChild("AudioPlayer"))
local GameAudio = require(AudioFolder:WaitForChild("GameAudio"))
local HubAmbience = require(AudioFolder:WaitForChild("HubAmbience"))
local MusicDirector = require(AudioFolder:WaitForChild("MusicDirector"))

local AudioController = {}

function AudioController.init()
	AudioPlayer.ensureGroups()
end

function AudioController.start()
	GameAudio.start()
	-- The Router only runs on the social and match places; on the Router and Tutorial places the
	-- director reads the PlaceRole alone. Its watch fires now and on every route change.
	MusicDirector.start()
	Router.watch(function(_, facts)
		MusicDirector.setRoute(facts :: any)
	end)
	-- The place role arrives from the server (PlatformSystem) shortly after join.
	local role = ReplicatedStorage:GetAttribute("PlaceRole")
	while role == nil do
		ReplicatedStorage:GetAttributeChangedSignal("PlaceRole"):Wait()
		role = ReplicatedStorage:GetAttribute("PlaceRole")
	end
	if role == "Hub" then
		HubAmbience.start()
	end
end

return AudioController
