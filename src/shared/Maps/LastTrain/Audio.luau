--!strict
-- Audio hooks for Last Train. Every slot names a cue in the one sound registry
-- (Shared/Audio/SoundRegistry); a cue the registry does not know yet is silent (SoundRegistry.silent),
-- and no audio is uploaded or bought without the developer's approval. The `Map_LT_*` cues are
-- PENDING registry entries (TEMP_AUDIO): the sound designer adds them with their approved assets.
-- Sequences call slots by name; the client plays them through Audio/AudioPlayer in the cue's
-- SoundGroup, so Master and the group's own Settings slider always apply. `volume` scales the cue's
-- own volume for this map.

export type Cue = { cue: string, volume: number }

return table.freeze({
	ambience = { cue = "Map_LT_Ambience", volume = 1 } :: Cue, -- night wind, far couplings, steam
	intro_sting = { cue = "Map_LT_IntroSting", volume = 1 } :: Cue,
	lantern_ignite = { cue = "Map_LT_LanternIgnite", volume = 1 } :: Cue,
	whistle = { cue = "Map_LT_Whistle", volume = 1 } :: Cue, -- the last train, far away
	pumpkin_cue = { cue = "Map_LT_PumpkinCue", volume = 1 } :: Cue,
	outro_sting = { cue = "Map_LT_OutroSting", volume = 1 } :: Cue,
	engine_hiss = { cue = "Map_LT_EngineHiss", volume = 1 } :: Cue,
} :: { [string]: Cue })
