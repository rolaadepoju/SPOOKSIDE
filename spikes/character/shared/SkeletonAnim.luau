--!strict
-- Character-framework spike: Skeleton presentation layer (each client). Throwaway.
--
-- Plays the Skeleton clips on the imported skin's own AnimationController, started only from
-- replicated, authoritative gameplay state (as GhostAnim): locomotion from root velocity, carry
-- from the pumpkin's "holder", Rattle Apart when "collEnd" (the authoritative collapse end) is
-- newly set. With no clips (CLIPS empty) the skin follows the gameplay bones.
--
-- Rattle Apart: the server ragdolls the gameplay body for the whole collapse. The Rattle clip keys
-- only scatter translations on rest rotations (plus the face), so it plays ON TOP of the ragdoll
-- while the bones follow physics: the chunks burst apart, rattle loose and re-snap at 0.5 s with
-- the server's reassembly. A heavy hit during the collapse clears "collEnd" (no reassembly): the
-- clip stops and the normal ragdoll shows. Any other ragdoll stops every track, as for the other
-- monsters. Gameplay never waits on any of this.

local Presentation = require(script.Parent.Presentation)
local SkinImported = require(script.Parent.SkinImported)

local SkeletonAnim = {}

-- Rebuilt KeyframeSequences (sampled from Blender, built in Studio), saved under RolaWorks.
local CLIPS: { [string]: string } = {
	idle = "rbxassetid://136242297327834",
	run = "rbxassetid://76878438340651",
	carry = "rbxassetid://80064033798911",
	rattle = "rbxassetid://78034010887962",
}
local RATTLE_MARKERS = {
	"WindupStart",
	"Collapse",
	"Reassemble",
	"AttackRelease",
	"Impact",
	"VFX",
	"SFX",
	"CameraImpulse",
	"Recovery",
}
local PRIORITY = {
	idle = Enum.AnimationPriority.Idle,
	run = Enum.AnimationPriority.Movement,
	carry = Enum.AnimationPriority.Action,
	rattle = Enum.AnimationPriority.Action2,
}
SkeletonAnim.CLIPS = CLIPS

local RUN_THRESHOLD = 2
local RUN_REFERENCE = 14 -- studs/s at 1x (matched by eye)

type State = {
	skin: Model,
	tracks: { [string]: AnimationTrack },
	collEnd: number,
	reasmAt: number,
	collapsing: boolean,
	carrierCleanup: (() -> ())?,
	ragdolled: boolean,
	rattleClock: number,
	markerLog: { string },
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

function SkeletonAnim.isSkeleton(model: Model): boolean
	local skin = SkinImported.get(model)
	return skin ~= nil and skin:FindFirstChild("SS_Skeleton_Default_Body") ~= nil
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
		collEnd = num(model, "collEnd"),
		reasmAt = num(model, "reasmAt"),
		collapsing = false,
		carrierCleanup = nil,
		ragdolled = false,
		rattleClock = 0,
		markerLog = {},
	}
	for name, id in CLIPS do
		local animation = Instance.new("Animation")
		animation.AnimationId = id
		local track = animator:LoadAnimation(animation)
		track.Priority = PRIORITY[name] or Enum.AnimationPriority.Action
		state.tracks[name] = track
	end
	local rattle = state.tracks.rattle
	if rattle then
		for _, marker in RATTLE_MARKERS do
			rattle:GetMarkerReachedSignal(marker):Connect(function()
				-- seconds after the authoritative collapse was seen (presentation only)
				table.insert(
					state.markerLog,
					string.format("%s %.3f", marker, os.clock() - state.rattleClock)
				)
			end)
		end
	end
	SkinImported.setPresentation(model, next(CLIPS) ~= nil)
	return state
end

local function play(track: AnimationTrack?, fade: number)
	if track and not track.IsPlaying then
		track:Play(fade)
	end
end

local function stop(track: AnimationTrack?, fade: number)
	if track and track.IsPlaying then
		track:Stop(fade)
	end
end

local function clearCarrier(s: State)
	if s.carrierCleanup then
		(s.carrierCleanup :: () -> ())()
		s.carrierCleanup = nil
	end
end

-- Per frame on each client, for every actor model wearing the imported Skeleton skin.
function SkeletonAnim.step(models: { Model })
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

		-- Rattle Apart: a new authoritative collapse starts the scatter over the ragdoll.
		local collEnd = num(model, "collEnd")
		if collEnd > 0 and collEnd ~= s.collEnd then
			s.rattleClock = os.clock()
			s.collapsing = true
			table.insert(s.markerLog, "Collapse 0.000")
			for name, track in tracks do
				if name ~= "rattle" then
					stop(track, 0.05)
				end
			end
			local track = tracks.rattle
			if track then
				track:Play(0.02)
				track.TimePosition = 0
			end
		elseif collEnd == 0 and s.collEnd > 0 and num(model, "reasmAt") == s.reasmAt then
			-- Cleared without a reassembly: a heavy hit broke the collapse (normal ragdoll).
			s.collapsing = false
			stop(tracks.rattle, 0.08)
			table.insert(s.markerLog, string.format("Broken %.3f", os.clock() - s.rattleClock))
		end
		s.collEnd = collEnd
		s.reasmAt = num(model, "reasmAt")

		if num(model, "ragEnd") > 0 then
			for name, track in tracks do
				if not (s.collapsing and name == "rattle") then
					stop(track, 0.08)
				end
			end
			clearCarrier(s)
			s.ragdolled = true
			continue
		end
		local fade = if s.ragdolled then 0.25 else 0.15
		if s.ragdolled and s.collapsing then
			table.insert(s.markerLog, string.format("Reassembled %.3f", os.clock() - s.rattleClock))
		end
		s.collapsing = false
		s.ragdolled = false

		-- Locomotion and carry (upper body over locomotion); the Rattle tail (snap, drop, settle)
		-- plays out over them at Action2.
		local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
		local velocity = if root then root.AssemblyLinearVelocity else Vector3.zero
		local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
		if speed > RUN_THRESHOLD then
			stop(tracks.idle, fade)
			play(tracks.run, fade)
			if tracks.run then
				tracks.run:AdjustSpeed(math.clamp(speed / RUN_REFERENCE, 0.7, 1.7))
			end
		else
			stop(tracks.run, fade)
			play(tracks.idle, fade)
		end
		local part = pumpkin()
		local holder = part and part:GetAttribute("holder")
		local carrying = num(model, "aid") ~= 0 and holder == num(model, "aid")
		if carrying then
			play(tracks.carry, fade)
		else
			stop(tracks.carry, fade)
		end
		-- Carrier beacon + tether follow the authoritative holder, from the crown socket.
		if carrying and part and not s.carrierCleanup then
			local rootPart = skin:FindFirstChild("RootPart")
			local crown = rootPart and rootPart:FindFirstChild("HatAttachment", true)
			s.carrierCleanup = Presentation.carrier(
				skin,
				part,
				if crown and crown:IsA("Attachment") then crown else nil,
				model
			)
		elseif not carrying then
			clearCarrier(s)
		end
	end
end

-- Harness: the Rattle marker log for one model (and clears it).
function SkeletonAnim.takeMarkerLog(model: Model): { string }
	local state = states[model]
	if not state then
		return {}
	end
	local log = state.markerLog
	state.markerLog = {}
	return log
end

-- Harness: which tracks are playing (doubled or stuck tracks show up here).
function SkeletonAnim.trackStates(model: Model): { [string]: string }
	local state = states[model]
	local out = {}
	if state then
		for name, track in state.tracks do
			out[name] = string.format("%s w%.2f", tostring(track.IsPlaying), track.WeightCurrent)
		end
	end
	return out
end

function SkeletonAnim.collapsing(model: Model): boolean
	local state = states[model]
	return state ~= nil and state.collapsing
end

return SkeletonAnim
