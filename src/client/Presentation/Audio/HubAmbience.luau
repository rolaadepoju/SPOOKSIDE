--!strict
-- The Hub's sparse ambience one-shots (Shared/Audio/AmbienceSchedule.HUB): a distant bell every
-- minute or two and a wind chime now and then, each after its own random wait, 2D in the Ambience
-- group (so only the Ambience slider and Master move them). Started by Controllers/AudioController
-- on the Hub place only; silent cues cost one sleeping thread each.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AmbienceSchedule = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Audio"):WaitForChild("AmbienceSchedule")
)
local AudioPlayer = require(script.Parent.AudioPlayer)

local HubAmbience = {}

local started = false

function HubAmbience.start()
	if started then
		return
	end
	started = true
	local random = Random.new()
	for _, entry in AmbienceSchedule.HUB do
		task.spawn(function()
			while true do
				task.wait(AmbienceSchedule.delay(entry, random:NextNumber()))
				AudioPlayer.play(entry.cue)
			end
		end)
	end
end

return HubAmbience
