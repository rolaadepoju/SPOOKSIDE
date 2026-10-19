--!strict
-- The only client code that turns a sound cue (Shared/Audio/SoundRegistry) into a Sound
-- (docs/audio/AUDIO_RUNTIME.md). It owns the SoundGroups (SoundService.Master > Music, SFX,
-- Ambience, UI, volumes from Shared/Audio/AudioMix and the Settings sliders), the per-cue rate
-- limits (Shared/Audio/CueThrottle) and the looping channels.
--
-- A cue whose registry id is 0 (no approved, uploaded source) is silent: every call returns at
-- once, nothing is created and no task is scheduled. Every Sound gets its cue's SoundGroup, so the
-- group's Settings slider (and Master) always apply.

local ContentProvider = game:GetService("ContentProvider")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local AudioShared = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Audio")
local AudioMix = require(AudioShared:WaitForChild("AudioMix"))
local CueThrottle = require(AudioShared:WaitForChild("CueThrottle"))
local SoundRegistry = require(AudioShared:WaitForChild("SoundRegistry"))

local AudioPlayer = {}

export type Press = "primary" | "secondary" | "back" | "tab" | "none"
export type PlayOptions = {
	parent: Instance?, -- a BasePart or Attachment plays a spatial cue in 3D there
	volume: number?, -- multiplies the cue's own volume
}

local LOOP_FADE = 0.08
local ONE_SHOT_LIFETIME = 30 -- seconds; a Sound that never ends (failed load) is still cleaned up

local throttle = CueThrottle.new()
local random = Random.new()
local groups: { [string]: SoundGroup } = {}
local masked: { [string]: number } = {}
local inStudio = RunService:IsStudio()

-- Studio listening (DEV only): a music master rendered but not uploaded yet (id 0) plays from
-- Studio's own content folder while workspace attribute SS_LocalMusic is true (copy
-- assets/audio/music/masters/*.wav to <Studio version>/content/sounds/spookside/). Never live: a
-- live server is not Studio, and rbxasset:// files exist only in a local Studio install.
local LOCAL_MUSIC = "rbxasset://sounds/spookside/%s.wav"
local function uriFor(name: string): string?
	local uri = SoundRegistry.uri(name)
	if uri or not inStudio or workspace:GetAttribute("SS_LocalMusic") ~= true then
		return uri
	end
	local entry = SoundRegistry.get(name)
	local source = if entry then entry.source else nil
	if source and string.sub(source, 1, 3) == "SS_" then
		return string.format(LOCAL_MUSIC, source)
	end
	return nil
end

local function masterGroup(): SoundGroup
	local found = SoundService:FindFirstChild(AudioMix.MASTER)
	if found and found:IsA("SoundGroup") then
		return found
	end
	local group = Instance.new("SoundGroup")
	group.Name = AudioMix.MASTER
	group.Volume = 1
	group.Parent = SoundService
	return group
end

-- The SoundGroup for `name` (under Master), created on first use.
function AudioPlayer.group(name: AudioMix.Group): SoundGroup
	local cached = groups[name]
	if cached and cached.Parent then
		return cached
	end
	local master = masterGroup()
	local found = master:FindFirstChild(name)
	local group: SoundGroup
	if found and found:IsA("SoundGroup") then
		group = found
	else
		group = Instance.new("SoundGroup")
		group.Name = name
		group.Parent = master
	end
	groups[name] = group
	return group
end

local applied = false

local function setVolumes(settings: { [string]: any }?)
	local volumes = AudioMix.volumes(settings) :: any
	masterGroup().Volume = volumes.Master
	for _, name in AudioMix.GROUPS do
		AudioPlayer.group(name).Volume = volumes[name]
	end
end

-- Applies the Settings sliders (UI/Session.applySettings calls this on every preview and save).
function AudioPlayer.applySettings(settings: { [string]: any }?)
	applied = true
	setVolumes(settings)
end

-- Creates the groups at the Settings defaults unless the player's own settings already arrived.
function AudioPlayer.ensureGroups()
	if not applied then
		setVolumes(nil)
	end
end

local function spatialParent(parent: Instance?): Instance?
	if parent and (parent:IsA("BasePart") or parent:IsA("Attachment")) then
		return parent
	end
	return nil
end

local function build(name: string, entry: SoundRegistry.Cue, uri: string, o: PlayOptions?): Sound
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = uri
	sound.Volume = entry.volume * (if o and o.volume then o.volume else 1)
	sound.PlaybackSpeed = random:NextNumber(entry.pitch[1], entry.pitch[2])
	sound.Looped = entry.loop
	sound.SoundGroup = AudioPlayer.group(entry.group)
	local at = if entry.spatial then spatialParent(o and o.parent) else nil
	if at then
		local rolloff = entry.rolloff
		sound.RollOffMode = Enum.RollOffMode.InverseTapered
		if rolloff then
			sound.RollOffMinDistance = rolloff[1]
			sound.RollOffMaxDistance = rolloff[2]
		end
		sound.Parent = at
	else
		sound.Parent = SoundService
	end
	return sound
end

local function note(name: string)
	if inStudio then
		SoundService:SetAttribute("LastAudioCue", name)
	end
end

-- Plays a one-shot cue. Returns the Sound, or nil when the cue is silent (id 0), unknown,
-- masked by a bigger moment or rate-limited.
function AudioPlayer.play(name: string, o: PlayOptions?): Sound?
	local entry = SoundRegistry.get(name)
	local uri = uriFor(name)
	if not entry or not uri then
		return nil
	end
	if entry.loop then
		-- A loop played as a one-shot would never end: loops go through setLoop (a channel).
		if inStudio then
			warn("[Audio] " .. name .. " is a loop; play it with AudioPlayer.setLoop")
		end
		return nil
	end
	local now = os.clock()
	local until_ = masked[name]
	if until_ and now < until_ then
		return nil
	end
	if
		not CueThrottle.allow(
			throttle,
			name,
			now,
			{ gap = entry.gap, burst = entry.burst, window = entry.window }
		)
	then
		return nil
	end
	for _, other in entry.masks or {} do
		masked[other] = now + 0.35
	end
	local sound = build(name, entry, uri, o)
	Debris:AddItem(sound, ONE_SHOT_LIFETIME)
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	sound:Play()
	note(name)
	return sound
end

-- Looping channels (the Lit Fuse on a pumpkin, a map bed): one loop per channel key. Setting the
-- same cue again is a no-op; a different cue (or nil) fades the old loop out.
type Channel = { name: string, parent: Instance?, sound: Sound }
local channels: { [string]: Channel } = {}

local function fadeOut(sound: Sound)
	local tween = TweenService:Create(sound, TweenInfo.new(LOOP_FADE), { Volume = 0 })
	tween.Completed:Once(function()
		sound:Destroy()
	end)
	tween:Play()
end

function AudioPlayer.setLoop(channel: string, name: string?, o: PlayOptions?)
	local current = channels[channel]
	local parent = o and o.parent
	if current and current.name == name and current.parent == parent then
		return
	end
	if current then
		channels[channel] = nil
		fadeOut(current.sound)
	end
	if not name then
		return
	end
	local entry = SoundRegistry.get(name)
	local uri = uriFor(name)
	if not entry or not uri then
		return
	end
	local sound = build(name, entry, uri, o)
	sound.Looped = true
	sound:Play()
	channels[channel] = { name = name, parent = parent, sound = sound }
	note(name)
end

-- Music channel ---------------------------------------------------------------------------------
-- ONE music loop at a time (Presentation/Audio/MusicDirector decides which). A new loop starts at
-- volume 0 and fades in while the old one fades out, so there are never two at full level and a
-- rejoin or teleport never starts with a spike; both Sounds live in SoundService (never on a
-- character), so a respawn does not touch them. The Music SoundGroup (Master x the Music slider)
-- is applied by the engine on top of the cue's own volume. A silent cue (stem not uploaded yet)
-- just fades the old loop out.
export type MusicOptions = {
	fade: number?, -- seconds for the crossfade (default MUSIC_FADE)
	keepTime: boolean?, -- start at the playing loop's TimePosition (same-length stems)
}

local MUSIC_FADE = 1.5
local music: { name: string, sound: Sound }? = nil

local function musicFadeOut(sound: Sound, seconds: number)
	local tween = TweenService:Create(sound, TweenInfo.new(seconds), { Volume = 0 })
	tween.Completed:Once(function()
		sound:Destroy()
	end)
	tween:Play()
end

-- The music loop now playing (cue name), or nil.
function AudioPlayer.musicName(): string?
	return if music then music.name else nil
end

function AudioPlayer.setMusic(name: string?, o: MusicOptions?)
	local fade = math.max((o and o.fade) or MUSIC_FADE, 0.05)
	local current = music
	if current and current.name == name and current.sound.Parent then
		return
	end
	local entry = if name then SoundRegistry.get(name) else nil
	local uri = if name then uriFor(name) else nil
	local sound: Sound? = nil
	if entry and uri and name then
		if not entry.loop or entry.group ~= "Music" then
			if inStudio then
				warn("[Audio] " .. name .. " is not a Music loop")
			end
			return
		end
		local built = build(name, entry, uri, nil)
		built.Looped = true
		built.Volume = 0
		if current and o and o.keepTime then
			built.TimePosition = current.sound.TimePosition
		end
		built:Play()
		TweenService:Create(built, TweenInfo.new(fade), { Volume = entry.volume }):Play()
		sound = built
		note(name)
	end
	if current then
		musicFadeOut(current.sound, fade)
	end
	music = if sound and name then { name = name, sound = sound } else nil
end

-- Warms the stems' content so the next switch starts at once (current + one: the caller limits).
local preloaded: { [string]: boolean } = {}
function AudioPlayer.preload(names: { string })
	-- PreloadAsync is given unparented Sounds, never bare ids: a bare id string is fetched as an
	-- image ("Asset type does not match requested type") and the audio is not warmed at all.
	local sounds: { Instance } = {}
	for _, name in names do
		local uri = uriFor(name)
		if uri and not preloaded[name] then
			preloaded[name] = true
			local sound = Instance.new("Sound")
			sound.SoundId = uri
			table.insert(sounds, sound)
		end
	end
	if #sounds == 0 then
		return
	end
	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync(sounds)
		end)
		for _, sound in sounds do
			sound:Destroy()
		end
	end)
end

-- A monster's presentation cue ("Select", "Spawn", "ResultPose"); nothing for an unknown monster.
function AudioPlayer.monster(monster: any, kind: string, o: PlayOptions?): Sound?
	local name = SoundRegistry.monsterCue(monster, kind)
	return if name then AudioPlayer.play(name, o) else nil
end

-- UI hooks (Ink/Feel, Ink/Motion) -------------------------------------------------------------

-- Hover: a touch "hover" is a tap, never a sound; sweeps are rate-limited by the registry rule.
function AudioPlayer.hover()
	if SoundRegistry.silent("UI_Hover") then
		return
	end
	if UserInputService:GetLastInputType() == Enum.UserInputType.Touch then
		return
	end
	AudioPlayer.play("UI_Hover")
end

-- Gamepad focus: only where the focus comes to rest (CueThrottle.SETTLE), never while a held
-- stick races through a list.
function AudioPlayer.focus()
	if SoundRegistry.silent("UI_Focus") then
		return
	end
	local token = CueThrottle.mark(throttle, "UI_Focus")
	task.delay(CueThrottle.SETTLE, function()
		if CueThrottle.settled(throttle, "UI_Focus", token) then
			AudioPlayer.play("UI_Focus")
		end
	end)
end

local PRESS: { [string]: string } = {
	primary = "UI_Press_Primary",
	secondary = "UI_Press_Secondary",
	back = "UI_Back",
	tab = "UI_Tab",
}

function AudioPlayer.press(kind: Press?)
	local name = PRESS[kind or "secondary"]
	if name then
		AudioPlayer.play(name)
	end
end

return AudioPlayer
