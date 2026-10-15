--!strict
-- The default Roblox character sounds (the engine's RbxCharacterSounds player script makes these
-- under each character's HumanoidRootPart). SPOOKSIDE's characters are monsters, no approved
-- footstep / jump / landing master exists, and the stock humanoid sounds break the game's sound
-- world, so they are suppressed (docs/audio/AUDIO_RUNTIME.md §Default character sounds):
--
--   1. StarterPlayerScripts.RbxCharacterSounds is overridden by an empty script of that name
--      (src/playerscripts/RbxCharacterSounds.client.luau), so the default never runs;
--   2. Controllers/CharacterSoundsController mutes any sound with one of these names that still
--      appears under a character's root (another place's build, an engine change).
--
-- Our own cues never use these names (tests/Audio.spec.luau), so muting can never hit them.

local CharacterSounds = {}

CharacterSounds.NAMES = table.freeze({
	"Climbing",
	"Died",
	"FreeFalling",
	"GettingUp",
	"Jumping",
	"Landing",
	"Running",
	"Splash",
	"Swimming",
})

local set: { [string]: boolean } = {}
for _, name in CharacterSounds.NAMES do
	set[name] = true
end

function CharacterSounds.isDefault(name: string): boolean
	return set[name] == true
end

return table.freeze(CharacterSounds)
