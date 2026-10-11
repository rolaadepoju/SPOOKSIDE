--!strict
-- Character-framework spike: Witch presentation-layer animation controller (each client).
-- Throwaway.
--
-- Plays the uploaded Witch clips (RolaWorks, dev only) on the imported skin's own
-- AnimationController, started only from replicated, authoritative gameplay state:
--   * locomotion from the gameplay root's velocity (idle / run, run speed-matched);
--   * carry while the pumpkin's "holder" is this actor (upper-body clip over locomotion), with the
--     curl tether held by the casting hand;
--   * Hex Gust when "gsAt" (authoritative release time) appears: the clip's AttackRelease (f6) sits
--     exactly at the end of the 0.2 s server windup at speed 1. The ground telegraph shows the
--     authoritative cone during the windup; the gust ribbons fire on "gsFired";
--   * nothing while ragdolled ("ragEnd" > 0): tracks fade out and the bones follow physics.
-- Gameplay never waits on these tracks or their markers; markers are logged for the harness.

local Presentation = require(script.Parent.Presentation)
local SkinImported = require(script.Parent.SkinImported)

local WitchAnim = {}

local CLIPS = {
	idle = "rbxassetid://137690384224461",
	run = "rbxassetid://127365813959015",
	carry = "rbxassetid://117605532114064",
	hex = "rbxassetid://136103635026885",
}
local PRIORITY = {
	idle = Enum.AnimationPriority.Idle,
	run = Enum.AnimationPriority.Movement,
	carry = Enum.AnimationPriority.Action,
	hex = Enum.AnimationPriority.Action2,
}
WitchAnim.CLIPS = CLIPS

-- SimConfig.ABILITIES.witch (server-authoritative)
local WINDUP = 0.2
local RANGE = 12
local HALF_ANGLE = 30
local RUN_THRESHOLD = 2 -- studs/s
local RUN_REFERENCE = 12 -- studs/s at 1x (the scuttle is hidden under the robe; tuned by eye)
local HEX_MARKERS = { "WindupStart", "AttackRelease", "VFX", "SFX", "CameraImpulse", "Recovery" }

type State = {
	skin: Model,
	tracks: { [string]: AnimationTrack },
	gsAt: number,
	gsFired: number,
	castClock: number,
	markerLog: { string },
	telegraph: (() -> ())?,
	carrierCleanup: (() -> ())?,
	ragdolled: boolean,
}

local states: { [Model]: State } = {}

local function num(model: Model, name: string): number
	local value = model:GetAttribute(name)
	return if typeof(value) == "number" then value else 0
end

local function pumpkin(): BasePart?
	for _, part in game:GetService("CollectionService"):GetTagged("SpikeObjective") do
		if part:IsA("BasePart") then
			return part
		end
	end
	return nil
end

-- True for actors wearing the imported Witch skin.
function WitchAnim.isWitch(model: Model): boolean
	local skin = SkinImported.get(model)
	return skin ~= nil and skin:FindFirstChild("SS_Witch_Default_Body") ~= nil
end

local function handWorld(skin: Model): Vector3?
	local finger = skin:FindFirstChild("X_Finger_2", true)
	return if finger and finger:IsA("Bone") then finger.TransformedWorldCFrame.Position else nil
end

local function attach(model: Model, skin: Model): State?
	local controller = skin:FindFirstChildOfClass("AnimationController")
	if not controller then
		return nil
	end
	local animator = controller:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = controller
	local state: State = {
		skin = skin,
		tracks = {},
		gsAt = num(model, "gsAt"),
		gsFired = num(model, "gsFired"),
		castClock = 0,
		markerLog = {},
		telegraph = nil,
		carrierCleanup = nil,
		ragdolled = false,
	}
	for name, id in CLIPS do
		local animation = Instance.new("Animation")
		animation.AnimationId = id
		local track = animator:LoadAnimation(animation)
		track.Priority = PRIORITY[name]
		state.tracks[name] = track
	end
	local hex = state.tracks.hex
	for _, marker in HEX_MARKERS do
		hex:GetMarkerReachedSignal(marker):Connect(function()
			-- seconds after the authoritative cast was seen (AttackRelease is due at WINDUP)
			table.insert(
				state.markerLog,
				string.format("%s %.3f", marker, os.clock() - state.castClock)
			)
		end)
	end
	SkinImported.setPresentation(model, true)
	return state
end

local function play(track: AnimationTrack, fade: number)
	if not track.IsPlaying then
		track:Play(fade)
	end
end

local function stop(track: AnimationTrack, fade: number)
	if track.IsPlaying then
		track:Stop(fade)
	end
end

local function clearTelegraph(s: State)
	if s.telegraph then
		(s.telegraph :: () -> ())()
		s.telegraph = nil
	end
end

-- Per frame on each client, for every actor model wearing the imported Witch skin.
function WitchAnim.step(models: { Model })
	for _, model in models do
		local skin = SkinImported.get(model)
		local state = states[model]
		if not skin then
			states[model] = nil
			continue
		end
		if not state or state.skin ~= skin then
			local attached = attach(model, skin)
			if not attached then
				continue
			end
			states[model] = attached
			state = attached
		end
		local s = state :: State
		local tracks = s.tracks
		if num(model, "ragEnd") > 0 then
			for _, track in tracks do
				stop(track, 0.08)
			end
			clearTelegraph(s)
			if s.carrierCleanup then
				(s.carrierCleanup :: () -> ())()
				s.carrierCleanup = nil
			end
			s.ragdolled = true
			continue
		end
		local fade = if s.ragdolled then 0.25 else 0.15
		s.ragdolled = false
		local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?

		-- Hex Gust: authoritative windup start and release
		local gsAt = num(model, "gsAt")
		if gsAt > 0 and gsAt ~= s.gsAt then
			s.castClock = os.clock()
			local track = tracks.hex
			track:Play(0.03)
			track.TimePosition = 0
			local direction = model:GetAttribute("gsDir")
			if root then
				clearTelegraph(s)
				s.telegraph = Presentation.hexTelegraph(
					root.Position,
					if typeof(direction) == "Vector3" then direction else root.CFrame.LookVector,
					RANGE,
					HALF_ANGLE,
					WINDUP
				)
			end
		end
		s.gsAt = gsAt
		local gsFired = num(model, "gsFired")
		if gsFired ~= s.gsFired then
			s.gsFired = gsFired
			clearTelegraph(s)
			table.insert(s.markerLog, string.format("ServerRelease %.3f", os.clock() - s.castClock))
			local direction = model:GetAttribute("gsDir")
			local source = handWorld(skin) or (root and root.Position)
			if source and root then
				Presentation.hexGust(
					source,
					if typeof(direction) == "Vector3" then direction else root.CFrame.LookVector,
					RANGE,
					HALF_ANGLE
				)
			end
		end

		-- Locomotion
		local velocity = if root then root.AssemblyLinearVelocity else Vector3.zero
		local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
		if speed > RUN_THRESHOLD then
			stop(tracks.idle, fade)
			play(tracks.run, fade)
			tracks.run:AdjustSpeed(math.clamp(speed / RUN_REFERENCE, 0.7, 1.7))
		else
			stop(tracks.run, fade)
			play(tracks.idle, fade)
		end

		-- Carry (upper body over locomotion); the tether starts at the casting hand.
		local aid = num(model, "aid")
		local part = pumpkin()
		local holder = part and part:GetAttribute("holder")
		local carrying = aid ~= 0 and holder == aid
		if carrying and not tracks.hex.IsPlaying then
			play(tracks.carry, fade)
		else
			stop(tracks.carry, fade)
		end
		local rootPart = skin:FindFirstChild("RootPart") :: BasePart?
		if carrying and part and rootPart and not s.carrierCleanup then
			local anchor = Instance.new("Attachment")
			anchor.Name = "SS_HexHold"
			anchor.Parent = rootPart
			local cleanup = Presentation.carrier(skin, part, anchor, model)
			s.carrierCleanup = function()
				cleanup()
				anchor:Destroy()
			end
		elseif not carrying and s.carrierCleanup then
			(s.carrierCleanup :: () -> ())()
			s.carrierCleanup = nil
		end
		if s.carrierCleanup and rootPart then
			local from = rootPart:FindFirstChild("SS_TetherFrom") :: Attachment?
			local hand = handWorld(skin)
			if from and hand then
				from.WorldPosition = hand
			end
		end
	end
end

-- Harness: the marker log for one model (and clears it).
function WitchAnim.takeMarkerLog(model: Model): { string }
	local state = states[model]
	if not state then
		return {}
	end
	local log = state.markerLog
	state.markerLog = {}
	return log
end

function WitchAnim.trackStates(model: Model): { [string]: string }
	local state = states[model]
	local out = {}
	if state then
		for name, track in state.tracks do
			out[name] = string.format(
				"%s w=%.2f t=%.2f/%.2f",
				if track.IsPlaying then "on" else "off",
				track.WeightCurrent,
				track.TimePosition,
				track.Length
			)
		end
	end
	return out
end

return WitchAnim
