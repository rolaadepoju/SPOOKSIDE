--!strict
-- Character-framework spike: Ghost presentation layer (each client). Throwaway.
--
-- Plays the Ghost clips on the imported skin's own AnimationController, started only from
-- replicated, authoritative gameplay state (as WitchAnim): locomotion from root velocity, carry
-- from the pumpkin's "holder", Phase when "phEnd" (authoritative end of Phase) changes; nothing
-- while ragdolled. Clip IDs stay empty until the rebuilt KeyframeSequences are uploaded; the Phase
-- look works without them.
--
-- Phase look (art bible: never practically invisible, never plain Transparency): the BODY swaps its
-- milk-glass SurfaceAppearance for the ForceField material in the Phase cyan, a see-through body with
-- a bright Fresnel rim, plus a short echo ribbon from the back to the tail curl. The FACE mesh stays
-- fully opaque so the expression reads through Phase. Not a Highlight: Studio proved a Highlight never
-- draws on a part with any transparency, so "fade + cyan outline" rendered as plain transparency.
-- Gameplay never waits on any of this.

local Presentation = require(script.Parent.Presentation)
local SkinImported = require(script.Parent.SkinImported)

local GhostAnim = {}

-- Rebuilt KeyframeSequences (sampled from Blender, built in Studio), saved under RolaWorks.
local CLIPS: { [string]: string } = {
	idle = "rbxassetid://72039772377605",
	run = "rbxassetid://138291475238747",
	carry = "rbxassetid://97734452909422",
	phase = "rbxassetid://121359508122961",
}
local PHASE_MARKERS = {
	"WindupStart",
	"AttackRelease",
	"PhaseStart",
	"TrailOn",
	"VFX",
	"SFX",
	"CameraImpulse",
	"TrailOff",
	"Recovery",
}
local PRIORITY = {
	idle = Enum.AnimationPriority.Idle,
	run = Enum.AnimationPriority.Movement,
	carry = Enum.AnimationPriority.Action,
	phase = Enum.AnimationPriority.Action2,
}
GhostAnim.CLIPS = CLIPS

local PHASE_DURATION = 0.6 -- SimConfig.ABILITIES.ghost.DURATION (server-authoritative)
local PHASE_CYAN = Color3.fromRGB(70, 235, 255)
local RUN_THRESHOLD = 2
local RUN_REFERENCE = 14 -- studs/s at 1x (no feet: matched by eye)

type State = {
	skin: Model,
	tracks: { [string]: AnimationTrack },
	phEnd: number,
	phaseUntil: number,
	phaseLook: { Instance }?,
	milkGlass: SurfaceAppearance?,
	bodyLook: { material: Enum.Material, color: Color3 }?,
	carrierCleanup: (() -> ())?,
	ragdolled: boolean,
	phaseClock: number,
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

function GhostAnim.isGhost(model: Model): boolean
	local skin = SkinImported.get(model)
	return skin ~= nil and skin:FindFirstChild("SS_Ghost_Default_Body") ~= nil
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
		phEnd = num(model, "phEnd"),
		phaseUntil = 0,
		phaseLook = nil,
		milkGlass = nil,
		bodyLook = nil,
		carrierCleanup = nil,
		ragdolled = false,
		phaseClock = 0,
		markerLog = {},
	}
	for name, id in CLIPS do
		local animation = Instance.new("Animation")
		animation.AnimationId = id
		local track = animator:LoadAnimation(animation)
		track.Priority = PRIORITY[name] or Enum.AnimationPriority.Action
		state.tracks[name] = track
	end
	local phase = state.tracks.phase
	if phase then
		for _, marker in PHASE_MARKERS do
			phase:GetMarkerReachedSignal(marker):Connect(function()
				-- seconds after the authoritative Phase was seen (presentation only; gameplay
				-- never waits on a marker)
				table.insert(
					state.markerLog,
					string.format("%s %.3f", marker, os.clock() - state.phaseClock)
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

local function phaseOn(s: State)
	local body = s.skin:FindFirstChild("SS_Ghost_Default_Body") :: BasePart?
	local root = s.skin:FindFirstChild("RootPart") :: BasePart?
	if not (body and root) then
		return
	end
	-- The SurfaceAppearance overrides the material, so it is parked (not destroyed) for the Phase.
	local milkGlass = body:FindFirstChildOfClass("SurfaceAppearance")
	if milkGlass then
		milkGlass.Parent = nil
	end
	s.milkGlass = milkGlass
	s.bodyLook = { material = body.Material, color = body.Color }
	body.Material = Enum.Material.ForceField
	body.Color = PHASE_CYAN
	local look: { Instance } = {}
	local top = root:FindFirstChild("SS_TrailTop", true) :: Attachment?
	local bottom = root:FindFirstChild("SS_TrailBottom", true) :: Attachment?
	if top and bottom then
		local echo = Instance.new("Trail")
		echo.Name = "SS_PhaseEcho"
		echo.Attachment0 = top
		echo.Attachment1 = bottom
		echo.Lifetime = 0.16 -- fades fast: a direction read, not a second body
		echo.MinLength = 0.05
		echo.FaceCamera = true
		echo.LightEmission = 0.6
		echo.WidthScale = NumberSequence.new(1, 0.2) -- tapers toward the tail of the streak
		echo.Color = ColorSequence.new(PHASE_CYAN, Color3.fromRGB(150, 130, 210))
		echo.Transparency = NumberSequence.new(0.55, 1)
		echo.Parent = root
		table.insert(look, echo)
	end
	s.phaseLook = look
end

local function phaseOff(s: State)
	local body = s.skin:FindFirstChild("SS_Ghost_Default_Body") :: BasePart?
	if body then
		if s.bodyLook then
			body.Material = s.bodyLook.material
			body.Color = s.bodyLook.color
		end
		if s.milkGlass then
			s.milkGlass.Parent = body
		end
	end
	s.milkGlass = nil
	s.bodyLook = nil
	for _, instance in s.phaseLook or {} do
		instance:Destroy()
	end
	s.phaseLook = nil
end

-- Per frame on each client, for every actor model wearing the imported Ghost skin.
function GhostAnim.step(models: { Model })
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
			if s.phaseLook then
				phaseOff(s)
			end
			if s.carrierCleanup then
				(s.carrierCleanup :: () -> ())()
				s.carrierCleanup = nil
			end
			s.ragdolled = true
			continue
		end
		local fade = if s.ragdolled then 0.25 else 0.15
		s.ragdolled = false

		-- Phase: a new authoritative end time starts it; the look lasts the server duration.
		local phEnd = num(model, "phEnd")
		if phEnd > 0 and phEnd ~= s.phEnd then
			s.phaseClock = os.clock()
			s.phaseUntil = s.phaseClock + PHASE_DURATION
			local track = tracks.phase
			if track then
				track:Play(0.03)
				track.TimePosition = 0
			end
			if not s.phaseLook then
				phaseOn(s)
			end
		end
		s.phEnd = phEnd
		if s.phaseLook and os.clock() >= s.phaseUntil then
			phaseOff(s)
			table.insert(s.markerLog, string.format("LookOff %.3f", os.clock() - s.phaseClock))
		end

		-- Locomotion and carry (upper body over locomotion)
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
		if carrying and not (tracks.phase and tracks.phase.IsPlaying) then
			play(tracks.carry, fade)
		else
			stop(tracks.carry, fade)
		end
		-- Carrier beacon + curl tether follow the authoritative holder, from the crown socket.
		if carrying and part and not s.carrierCleanup then
			local rootPart = skin:FindFirstChild("RootPart")
			local crown = rootPart and rootPart:FindFirstChild("HatAttachment", true)
			s.carrierCleanup = Presentation.carrier(
				skin,
				part,
				if crown and crown:IsA("Attachment") then crown else nil,
				model
			)
		elseif not carrying and s.carrierCleanup then
			(s.carrierCleanup :: () -> ())()
			s.carrierCleanup = nil
		end
	end
end

-- Harness: the Phase marker log for one model (and clears it).
function GhostAnim.takeMarkerLog(model: Model): { string }
	local state = states[model]
	if not state then
		return {}
	end
	local log = state.markerLog
	state.markerLog = {}
	return log
end

-- Harness: which tracks are playing (doubled or stuck tracks show up here).
function GhostAnim.trackStates(model: Model): { [string]: string }
	local state = states[model]
	local out = {}
	if state then
		for name, track in state.tracks do
			out[name] = string.format("%s w%.2f", tostring(track.IsPlaying), track.WeightCurrent)
		end
	end
	return out
end

function GhostAnim.phaseActive(model: Model): boolean
	local state = states[model]
	return state ~= nil and state.phaseLook ~= nil
end

return GhostAnim
