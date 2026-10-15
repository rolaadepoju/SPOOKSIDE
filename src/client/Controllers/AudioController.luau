--!strict
-- Starts the client's audio (docs/audio/AUDIO_RUNTIME.md): the SoundGroups exist from the first
-- frame at the Settings defaults (UI/Session applies the player's own sliders when they arrive),
-- then Presentation/Audio/GameAudio follows the pumpkin, the actors and the match. Every cue is
-- silent until its id is approved in Shared/Audio/SoundRegistry.

local AudioFolder = script.Parent.Parent:WaitForChild("Presentation"):WaitForChild("Audio")
local AudioPlayer = require(AudioFolder:WaitForChild("AudioPlayer"))
local GameAudio = require(AudioFolder:WaitForChild("GameAudio"))

local AudioController = {}

function AudioController.init()
	AudioPlayer.ensureGroups()
end

function AudioController.start()
	GameAudio.start()
end

return AudioController
