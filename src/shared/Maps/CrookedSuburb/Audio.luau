--!strict
-- Audio hooks for the Crooked Suburb. Every cue is a slot: nil until a sound is authored and
-- approved (no audio is uploaded or bought without the developer's approval). Players and
-- sequences call cues by name and silently skip empty slots. Volumes follow the player's
-- ControlSettings (SfxVolume, MusicVolume) through the cue's `bus`.

export type Cue = { soundId: string?, bus: "sfx" | "music" | "ambience", volume: number }

return table.freeze({
	ambience = { soundId = nil, bus = "ambience", volume = 0.5 } :: Cue, -- night crickets, wind in the woods
	intro_sting = { soundId = nil, bus = "music", volume = 0.8 } :: Cue,
	lantern_ignite = { soundId = nil, bus = "sfx", volume = 0.6 } :: Cue,
	bell_stinger = { soundId = nil, bus = "sfx", volume = 0.8 } :: Cue,
	pumpkin_cue = { soundId = nil, bus = "sfx", volume = 0.7 } :: Cue,
	outro_sting = { soundId = nil, bus = "music", volume = 0.8 } :: Cue,
	bell_toll = { soundId = nil, bus = "sfx", volume = 0.9 } :: Cue,
} :: { [string]: Cue })
