--!strict
-- Ghost (The Taffy Phantom) presentation profile. The base plays idle/run/carry from replicated,
-- authoritative state; this profile adds Phase Glide: a new authoritative "phEnd" starts the Phase
-- clip and the Phase look, which lasts the server duration. The look is a cyan ForceField
-- material swap plus a short echo trail: Highlights do not render correctly on transparent parts,
-- so the Phase is never translucency + Highlight. The carrier tether hangs from the crown socket.
-- Gameplay never waits on any of this.

local Effects = require(script.Parent.Parent.Effects)
local MasteryVfx = require(script.Parent.Parent.MasteryVfx)
local MonsterAnimBase = require(script.Parent.Parent.MonsterAnimBase)

type State = MonsterAnimBase.State

-- Rebuilt KeyframeSequences (sampled from Blender, built in Studio), saved under RolaWorks. The
-- only production copy of these ids.
local CLIPS: { [string]: string } = {
	idle = "rbxassetid://72039772377605",
	run = "rbxassetid://138291475238747",
	carry = "rbxassetid://97734452909422",
	phase = "rbxassetid://121359508122961",
	-- RolaWorks presentation clips (assets/skin_manifests/presentation_clips_upload.json), uploaded 2026-10-20
	select = "rbxassetid://86959170153300",
	ready = "rbxassetid://130504278625507",
	topKeepers = "rbxassetid://110270071999217",
	mastery = "rbxassetid://84752156689605",
}

local DEFAULT_DURATION = 0.6 -- used only if the catalog has no DURATION for the equipped attack
local PHASE_CYAN = Color3.fromRGB(70, 235, 255)

local function phaseDuration(state: State): number
	local value = MonsterAnimBase.tunables(state.model).DURATION
	return if typeof(value) == "number" and value > 0 then value else DEFAULT_DURATION
end

local function phaseOn(state: State)
	local custom = state.custom
	local body = MonsterAnimBase.skinBody(state)
	local root = state.skin:FindFirstChild("RootPart") :: BasePart?
	if not (body and root) then
		return
	end
	-- The SurfaceAppearance overrides the material, so it is parked (not destroyed) for the Phase.
	local milkGlass = body:FindFirstChildOfClass("SurfaceAppearance")
	if milkGlass then
		milkGlass.Parent = nil
	end
	custom.milkGlass = milkGlass
	custom.phaseBody = body
	custom.bodyLook = { material = body.Material, color = body.Color }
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
		echo.Color = ColorSequence.new(
			PHASE_CYAN,
			MasteryVfx.pick(state.model, Color3.fromRGB(150, 130, 210))
		)
		echo.Transparency = NumberSequence.new(0.55, 1)
		echo.Parent = root
		table.insert(look, echo)
	end
	custom.phaseLook = look
end

local function phaseOff(state: State)
	local custom = state.custom
	local body = custom.phaseBody :: BasePart?
	if body then
		if custom.bodyLook then
			body.Material = custom.bodyLook.material
			body.Color = custom.bodyLook.color
		end
		if custom.milkGlass then
			custom.milkGlass.Parent = body
		end
	elseif custom.milkGlass then
		custom.milkGlass:Destroy()
	end
	custom.milkGlass = nil
	custom.bodyLook = nil
	custom.phaseBody = nil
	for _, instance in custom.phaseLook or {} do
		instance:Destroy()
	end
	custom.phaseLook = nil
end

local controller = MonsterAnimBase.new({
	name = "ghost",
	clips = CLIPS,
	priorities = {
		idle = Enum.AnimationPriority.Idle,
		run = Enum.AnimationPriority.Movement,
		carry = Enum.AnimationPriority.Action,
		phase = Enum.AnimationPriority.Action2,
	},
	signatureTrack = "phase",
	-- seconds after the authoritative Phase was seen (presentation only)
	markers = {
		"WindupStart",
		"AttackRelease",
		"PhaseStart",
		"TrailOn",
		"VFX",
		"SFX",
		"CameraImpulse",
		"TrailOff",
		"Recovery",
	},
	runThreshold = 2,
	runReference = 14, -- studs/s at 1x (no feet: matched by eye)

	newCustom = function(model: Model): { [string]: any }
		return { phEnd = MonsterAnimBase.num(model, "phEnd"), phaseUntil = 0 }
	end,

	onRagdoll = function(state: State)
		if state.custom.phaseLook then
			phaseOff(state)
		end
	end,

	onRelease = function(state: State)
		if state.custom.phaseLook then
			phaseOff(state)
		end
	end,

	-- Phase: a new authoritative end time starts it; the look lasts the server duration.
	signature = function(state: State, _root: BasePart?)
		local custom = state.custom
		local phEnd = MonsterAnimBase.num(state.model, "phEnd")
		if phEnd > 0 and phEnd ~= custom.phEnd then
			state.markerClock = os.clock()
			custom.phaseUntil = state.markerClock + phaseDuration(state)
			local track = state.tracks.phase
			if track then
				track:Play(0.03)
				track.TimePosition = 0
			end
			if not custom.phaseLook then
				phaseOn(state)
			end
		end
		custom.phEnd = phEnd
		if custom.phaseLook and os.clock() >= custom.phaseUntil then
			phaseOff(state)
			table.insert(
				state.markerLog,
				string.format("LookOff %.3f", os.clock() - state.markerClock)
			)
		end
	end,

	blocksCarry = function(state: State): boolean
		return MonsterAnimBase.isPlaying(state.tracks.phase)
	end,

	-- Carrier beacon + curl tether from the crown socket.
	attachCarrier = function(state: State, part: BasePart): (() -> ())?
		return Effects.carrier(
			state.skin,
			part,
			MonsterAnimBase.crownAnchor(state.skin),
			state.model
		)
	end,
})

local Ghost = { key = "ghost", controller = controller, clips = CLIPS }

-- Harness: whether the Phase look is on for an actor.
function Ghost.phaseActive(model: Model): boolean
	local state = controller.stateOf(model)
	return state ~= nil and state.custom.phaseLook ~= nil
end

return table.freeze(Ghost)
