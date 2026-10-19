--!strict
-- Gameplay and match sounds on this client, from replicated state only (docs/audio/AUDIO_RUNTIME.md):
--
--   the pumpkin   the objective's attributes (holder, thrownBy, fuse, burstAt, resetAt), diffed by
--                 Shared/Audio/PumpkinAudioCues: pickup / re-grab / new carrier, throw, reset, the
--                 Lit Fuse loop per stage and the burst, all 3D at the pumpkin
--   actors        a new body's "spawned" stamp: its monster's Spawn cue; an ability use (abAt):
--                 Shared/Audio/MonsterAudioCues' beats, 3D at the actor; a Hex Gust firing
--                 (gsFired) and the monsters it hits; a Gargoyle's dive and landing (sdDive, sdLand);
--                 a heavy hit (hTier 2): Hit_Heavy
--   the match     ReplicatedStorage.MatchState: the phase cue (Shared/Audio/MatchAudioCues), the
--                 intermission, everyone ready, the loadout / 3-2-1 / final-seconds beats from the
--                 server deadline, and the live board (Scores, Carrier: Shared/Audio/ScoreAudioCues)
--
-- Presentation only: nothing here feeds gameplay. Silent cues (no approved source) cost nothing.

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioShared = Shared:WaitForChild("Audio")
local MatchAudioCues = require(AudioShared:WaitForChild("MatchAudioCues"))
local MonsterAudioCues = require(AudioShared:WaitForChild("MonsterAudioCues"))
local PumpkinAudioCues = require(AudioShared:WaitForChild("PumpkinAudioCues"))
local ScoreAudioCues = require(AudioShared:WaitForChild("ScoreAudioCues"))
local KeepThePumpkin = require(Shared:WaitForChild("Modes"):WaitForChild("KeepThePumpkin"))
local CaptureHudView = require(Shared:WaitForChild("UX"):WaitForChild("CaptureHudView"))
local AudioPlayer = require(script.Parent.AudioPlayer)
local CaptureClient =
	require(script.Parent.Parent:WaitForChild("Objective"):WaitForChild("CaptureClient"))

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
	local memory = PumpkinAudioCues.memory(KeepThePumpkin.FUSE_PERSIST, KeepThePumpkin.STEAL_WINDOW)
	local function snapshot(): PumpkinAudioCues.Snapshot
		return PumpkinAudioCues.read(function(name: string)
			return part:GetAttribute(name)
		end)
	end
	-- Joining mid-match: the current state is the baseline, no beat for it.
	local last = snapshot()
	local function update()
		local now = snapshot()
		local cues =
			PumpkinAudioCues.diff(last, now, KeepThePumpkin.CHARGED_THROW, memory, os.clock())
		for _, cue in cues do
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

local byId: { [number]: Model } = {}
local lastGust: { [Model]: number } = {} -- os.clock() when a Witch's gust last fired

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

-- A cue 3D at the actor's body.
local function playAt(cue: string, model: Model)
	AudioPlayer.play(cue, { parent = rootOf(model) })
end

local function onAbility(model: Model)
	local function get(name: string): any
		return model:GetAttribute(name)
	end
	for _, beat in MonsterAudioCues.ability(get("mon"), get) do
		local guardValue = if beat.guard then get(beat.guard) else nil
		local function fire()
			if not model.Parent then
				return
			end
			if beat.guard and get(beat.guard) ~= guardValue then
				return -- the state that beat belonged to ended early (a broken collapse)
			end
			playAt(beat.cue, model)
		end
		if beat.delay <= 0 then
			fire()
		else
			task.delay(beat.delay, fire)
		end
	end
end

-- A Stone Drop stamp (sdDive, sdLand) changed: its beat plays at the Gargoyle.
local function onStone(model: Model, attribute: string)
	local cue = MonsterAudioCues.stoneBeat(attribute, model:GetAttribute(attribute))
	if cue and model.Parent then
		playAt(cue, model)
	end
end

-- A hit landed on `victim`: a Witch's gust that fired just now sounds its impact there.
local function onHit(victim: Model)
	if victim:GetAttribute("hTier") == 2 then
		AudioPlayer.play("Hit_Heavy", { parent = rootOf(victim) })
	end
	local by = victim:GetAttribute("hBy")
	local attacker = if typeof(by) == "number" and by ~= 0 then byId[by] else nil
	local fired = attacker and lastGust[attacker]
	if
		attacker
		and fired
		and attacker:GetAttribute("mon") == "witch"
		and os.clock() - fired <= MonsterAudioCues.GUST_IMPACT_WINDOW
	then
		AudioPlayer.play("Witch_GustImpact", { parent = rootOf(victim) })
	end
end

local function watchActor(instance: Instance)
	if not instance:IsA("Model") then
		return
	end
	local model = instance
	local aid = model:GetAttribute("aid")
	if typeof(aid) == "number" then
		byId[aid] = model
	end
	local connections = {
		-- Already spawned when first seen (joined mid-match): no beat.
		model:GetAttributeChangedSignal("spawned"):Connect(function()
			if model:GetAttribute("spawned") == true then
				AudioPlayer.monster(model:GetAttribute("mon"), "Spawn", { parent = rootOf(model) })
			end
		end),
		-- Deferred: the other stamps of the same step (pwStart, phEnd, collEnd) are in by then.
		model:GetAttributeChangedSignal("abAt"):Connect(function()
			task.defer(onAbility, model)
		end),
		-- A Gargoyle's Stone Drop: the dive and the landing are stamped when they happen.
		model:GetAttributeChangedSignal("sdDive"):Connect(function()
			onStone(model, "sdDive")
		end),
		model:GetAttributeChangedSignal("sdLand"):Connect(function()
			onStone(model, "sdLand")
		end),
		model:GetAttributeChangedSignal("gsFired"):Connect(function()
			lastGust[model] = os.clock()
			AudioPlayer.play("Witch_GustTravel", { parent = rootOf(model) })
		end),
		-- "hitImmEnd" is stamped on every hit the server decides (Knockback.knock, HitEvents).
		model:GetAttributeChangedSignal("hitImmEnd"):Connect(function()
			task.defer(onHit, model)
		end),
		model:GetAttributeChangedSignal("aid"):Connect(function()
			local id = model:GetAttribute("aid")
			if typeof(id) == "number" then
				byId[id] = model
			end
		end),
	}
	model.Destroying:Once(function()
		for _, connection in connections do
			connection:Disconnect()
		end
		lastGust[model] = nil
		for id, other in byId do
			if other == model then
				byId[id] = nil
			end
		end
	end)
end

local function eachTagged(tag: string, fn: (Instance) -> ())
	for _, instance in CollectionService:GetTagged(tag) do
		fn(instance)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(fn)
end

-- The match -------------------------------------------------------------------------------------

local function readScores(folder: Instance): { ScoreAudioCues.Row }?
	local holder = folder:FindFirstChild("Scores")
	if not (holder and holder:IsA("StringValue")) or holder.Value == "" then
		return nil
	end
	local ok, rows = pcall(HttpService.JSONDecode, HttpService, holder.Value)
	return if ok and typeof(rows) == "table" then rows else nil
end

local function watchScores(folder: Instance)
	local me = Players.LocalPlayer and Players.LocalPlayer.UserId or 0
	local state: ScoreAudioCues.State? = nil
	local function update()
		local rows = readScores(folder)
		if not rows then
			return
		end
		local current = state
		if not current then
			state = ScoreAudioCues.start(rows, me) -- the first read is a baseline
			return
		end
		local carrier = folder:GetAttribute("Carrier")
		local carrierId = if typeof(carrier) == "number" then carrier else 0
		for _, cue in ScoreAudioCues.update(current, rows, me, carrierId) do
			AudioPlayer.play(cue)
		end
	end
	local function bind(child: Instance)
		if child.Name == "Scores" and child:IsA("StringValue") then
			child.Changed:Connect(update)
			update()
		end
	end
	for _, child in folder:GetChildren() do
		bind(child)
	end
	folder.ChildAdded:Connect(bind)
end

local function watchMatch(folder: Instance)
	local allReady = MatchAudioCues.allReady(
		folder:GetAttribute("Phase"),
		folder:GetAttribute("Ready"),
		folder:GetAttribute("Present")
	)
	local phase = folder:GetAttribute("Phase")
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
		local next = folder:GetAttribute("Phase")
		local cue = MatchAudioCues.forPhase(phase, next)
		phase = next
		if cue then
			AudioPlayer.play(cue)
		end
		remaining = math.huge
		readiness()
	end)
	watchScores(folder)
	task.spawn(function()
		while folder.Parent do
			task.wait(TIMER_STEP)
			local current = folder:GetAttribute("Phase")
			local endsAt = folder:GetAttribute("PhaseEndsAt")
			if
				typeof(current) == "string"
				and MatchAudioCues.TIMED[current]
				and typeof(endsAt) == "number"
				and endsAt > 0
			then
				local left = endsAt - workspace:GetServerTimeNow()
				local cue = MatchAudioCues.timer(current, remaining, left)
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

-- Capture the Pumpkin: the team beats (steal, return, capture, Last Stand, Sudden Death, Candle
-- warning, Jostle, fumble, pending) from the server's semantic events, team-relative ("ours" and
-- "theirs" are different cues). The pumpkins' own pickup / throw / impact sounds already follow
-- each team pumpkin through watchObjective. Every beat has a visual twin on the Capture HUD.
local function watchCapture()
	CaptureClient.start()
	CaptureClient.onEvent(function(event)
		if not CaptureClient.isCapture() then
			return
		end
		local beat = CaptureHudView.describe(event, {
			myTeam = CaptureClient.myTeam(),
			myUserId = Players.LocalPlayer and Players.LocalPlayer.UserId or 0,
			nameOf = function(_: number): string
				return ""
			end,
		})
		if beat and beat.cue then
			AudioPlayer.play(beat.cue)
		end
	end)
end

function GameAudio.start()
	if started then
		return
	end
	started = true
	watchCapture()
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
