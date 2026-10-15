--!strict
-- Gameplay and match sounds on this client, from replicated state only (docs/audio/AUDIO_RUNTIME.md):
--
--   the pumpkin   the objective's attributes (holder, thrownBy, fuse, burstAt, resetAt), diffed by
--                 Shared/Audio/PumpkinAudioCues: pickup, throw, impact, reset, the Lit Fuse loop
--                 per stage and the burst, all 3D at the pumpkin
--   abilities     an actor's abAt (Gameplay/Attacks): its monster's ability cue, 3D at the actor;
--                 a heavy hit (hTier 2, new hStart): Hit_Heavy at the victim
--   the match     ReplicatedStorage.MatchState: the phase cue (Shared/Audio/MatchAudioCues),
--                 everyone ready in loadout, and the 3 / 2 / 1 and final-seconds beats from the
--                 server deadline
--
-- Presentation only: nothing here feeds gameplay. Every cue is silent until its id is approved in
-- Shared/Audio/SoundRegistry.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioShared = Shared:WaitForChild("Audio")
local MatchAudioCues = require(AudioShared:WaitForChild("MatchAudioCues"))
local PumpkinAudioCues = require(AudioShared:WaitForChild("PumpkinAudioCues"))
local SoundRegistry = require(AudioShared:WaitForChild("SoundRegistry"))
local KeepThePumpkin = require(Shared:WaitForChild("Modes"):WaitForChild("KeepThePumpkin"))
local AudioPlayer = require(script.Parent.AudioPlayer)

-- Gameplay/Context tags (not required here: Context pulls in the simulation's runtime state).
local OBJECTIVE_TAG = "SpikeObjective"
local ACTOR_TAG = "SpikeActor"
local TIMER_STEP = 0.1

local GameAudio = {}

local started = false

-- The pumpkin -----------------------------------------------------------------------------------

local function watchObjective(part: Instance)
	if not part:IsA("BasePart") then
		return
	end
	local channel = "fuse:" .. part:GetFullName()
	local function snapshot(): PumpkinAudioCues.Snapshot
		return PumpkinAudioCues.read(function(name: string)
			return part:GetAttribute(name)
		end)
	end
	-- Joining mid-match: the current state is the baseline, no beat for it.
	local last = snapshot()
	local function update()
		local now = snapshot()
		for _, cue in PumpkinAudioCues.diff(last, now, KeepThePumpkin.CHARGED_THROW) do
			AudioPlayer.play(cue, { parent = part })
		end
		last = now
		AudioPlayer.setLoop(channel, PumpkinAudioCues.loopFor(now), { parent = part })
	end
	local connection = part.AttributeChanged:Connect(update)
	part.Destroying:Once(function()
		connection:Disconnect()
		AudioPlayer.setLoop(channel, nil)
	end)
	AudioPlayer.setLoop(channel, PumpkinAudioCues.loopFor(last), { parent = part })
end

-- Actors ----------------------------------------------------------------------------------------

local function rootOf(model: Instance): BasePart?
	if model:IsA("Model") then
		local primary = model.PrimaryPart
		if primary then
			return primary
		end
	end
	local root = model:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function watchActor(model: Instance)
	local ability = model:GetAttributeChangedSignal("abAt"):Connect(function()
		local cue = SoundRegistry.abilityCue(model:GetAttribute("mon"))
		if cue then
			AudioPlayer.play(cue, { parent = rootOf(model) })
		end
	end)
	local hit = model:GetAttributeChangedSignal("hStart"):Connect(function()
		if model:GetAttribute("hTier") == 2 then
			AudioPlayer.play("Hit_Heavy", { parent = rootOf(model) })
		end
	end)
	model.Destroying:Once(function()
		ability:Disconnect()
		hit:Disconnect()
	end)
end

local function eachTagged(tag: string, fn: (Instance) -> ())
	for _, instance in CollectionService:GetTagged(tag) do
		fn(instance)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(fn)
end

-- The match -------------------------------------------------------------------------------------

local function watchMatch(folder: Instance)
	local allReady = MatchAudioCues.allReady(
		folder:GetAttribute("Phase"),
		folder:GetAttribute("Ready"),
		folder:GetAttribute("Present")
	)
	-- nil until a phase change is seen live: joining mid-countdown plays nothing.
	local remaining: number? = nil
	folder:GetAttributeChangedSignal("Cue"):Connect(function()
		local cue = MatchAudioCues.forCue(folder:GetAttribute("Cue"))
		if cue then
			AudioPlayer.play(cue)
		end
	end)
	local function readiness()
		local now = MatchAudioCues.allReady(
			folder:GetAttribute("Phase"),
			folder:GetAttribute("Ready"),
			folder:GetAttribute("Present")
		)
		if now and not allReady then
			AudioPlayer.play("Match_ReadyAll")
		end
		allReady = now
	end
	folder:GetAttributeChangedSignal("Ready"):Connect(readiness)
	folder:GetAttributeChangedSignal("Present"):Connect(readiness)
	folder:GetAttributeChangedSignal("Phase"):Connect(function()
		remaining = math.huge
		readiness()
	end)
	task.spawn(function()
		while folder.Parent do
			task.wait(TIMER_STEP)
			local phase = folder:GetAttribute("Phase")
			local endsAt = folder:GetAttribute("PhaseEndsAt")
			if
				(phase == "Countdown" or phase == "Live")
				and typeof(endsAt) == "number"
				and endsAt > 0
			then
				local left = endsAt - workspace:GetServerTimeNow()
				local cue = MatchAudioCues.timer(phase, remaining, left)
				if cue then
					AudioPlayer.play(cue)
				end
				remaining = left
			elseif remaining ~= math.huge then
				remaining = nil
			end
		end
	end)
end

function GameAudio.start()
	if started then
		return
	end
	started = true
	eachTagged(OBJECTIVE_TAG, watchObjective)
	eachTagged(ACTOR_TAG, watchActor)
	local folder = ReplicatedStorage:FindFirstChild("MatchState")
	if folder then
		watchMatch(folder)
	end
	ReplicatedStorage.ChildAdded:Connect(function(child)
		if child.Name == "MatchState" then
			watchMatch(child)
		end
	end)
end

return GameAudio
