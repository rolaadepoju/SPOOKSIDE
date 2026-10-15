--!strict
-- Audio hooks for the Crooked Suburb. Every slot names a cue in the one sound registry
-- (Shared/Audio/SoundRegistry), which is silent (id 0) until a sound is approved and uploaded (no
-- audio is uploaded or bought without the developer's approval). Sequences call slots by name;
-- the client plays them through Audio/AudioPlayer in the cue's SoundGroup, so Master and the
-- group's own Settings slider (Music, Sound effects, Ambience) always apply. `volume` scales the
-- cue's own volume for this map.

export type Cue = { cue: string, volume: number }

return table.freeze({
	ambience = { cue = "Map_CS_Ambience", volume = 1 } :: Cue, -- night crickets, wind in the woods
	intro_sting = { cue = "Map_CS_IntroSting", volume = 1 } :: Cue,
	lantern_ignite = { cue = "Map_CS_LanternIgnite", volume = 1 } :: Cue,
	bell_stinger = { cue = "Map_CS_BellStinger", volume = 1 } :: Cue,
	pumpkin_cue = { cue = "Map_CS_PumpkinCue", volume = 1 } :: Cue,
	outro_sting = { cue = "Map_CS_OutroSting", volume = 1 } :: Cue,
	bell_toll = { cue = "Map_CS_BellToll", volume = 1 } :: Cue,
} :: { [string]: Cue })
