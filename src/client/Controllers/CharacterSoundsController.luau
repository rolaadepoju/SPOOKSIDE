--!strict
-- Keeps the stock Roblox character sounds (footsteps, jump, landing, falling, climbing, swimming,
-- splash, getting up, died) off every character (Shared/Audio/CharacterSounds,
-- docs/audio/AUDIO_RUNTIME.md §Default character sounds). The primary guard is the empty
-- StarterPlayerScripts.RbxCharacterSounds override, which stops the engine's default script from
-- running at all; this controller is the safety net for any build or engine path that still makes
-- one of those sounds under a character's HumanoidRootPart: it mutes it (Volume 0) the moment it
-- appears, for every player's character, re-applied on each respawn.
--
-- It never creates a sound and never touches a cue of ours (registry names never collide with the
-- default names, tests/Audio.spec.luau), so every approved cue still plays.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterSounds = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Audio"):WaitForChild("CharacterSounds")
)

local CharacterSoundsController = {}

local function mute(instance: Instance)
	if not CharacterSounds.isDefault(instance.Name) then
		return
	end
	if instance:IsA("Sound") then
		instance.Volume = 0
		instance:GetPropertyChangedSignal("Volume"):Connect(function()
			if instance.Volume ~= 0 then
				instance.Volume = 0
			end
		end)
	elseif instance:IsA("AudioPlayer") then -- the new audio API's player, if a default uses it
		local player = instance :: any
		player.Volume = 0
	end
end

local function watchRoot(root: Instance)
	for _, child in root:GetChildren() do
		mute(child)
	end
	root.ChildAdded:Connect(mute)
end

local function watchCharacter(character: Model)
	local root = character:FindFirstChild("HumanoidRootPart")
	if root then
		watchRoot(root)
	end
	character.ChildAdded:Connect(function(child)
		if child.Name == "HumanoidRootPart" then
			watchRoot(child)
		end
	end)
end

local function watchPlayer(player: Player)
	if player.Character then
		watchCharacter(player.Character)
	end
	player.CharacterAdded:Connect(watchCharacter)
end

function CharacterSoundsController.start()
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
	Players.PlayerAdded:Connect(watchPlayer)
end

return CharacterSoundsController
