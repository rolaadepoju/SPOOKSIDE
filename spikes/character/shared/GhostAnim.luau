--!strict
-- Character-framework spike: Ghost presentation layer (each client). Throwaway.
--
-- A MonsterAnimBase profile. The base plays idle/run/carry from replicated, authoritative state;
-- this profile adds Phase Glide: a new authoritative "phEnd" starts the Phase clip and the Phase
-- look (ForceField milk-glass swap plus a short echo trail), which lasts the server duration.
-- The carrier tether hangs from the crown socket. Gameplay never waits on any of this.

local MonsterAnimBase = require(script.Parent.MonsterAnimBase)
local Presentation = require(script.Parent.Presentation)

type State = MonsterAnimBase.State

-- Rebuilt KeyframeSequences (sampled from Blender, built in Studio), saved under RolaWorks.
local CLIPS: { [string]: string } = {
	idle = "rbxassetid://72039772377605",
	run = "rbxassetid://138291475238747",
	carry = "rbxassetid://97734452909422",
	phase = "rbxassetid://121359508122961",
}

local PHASE_DURATION = 0.6 -- SimConfig.ABILITIES.ghost.DURATION (server-authoritative)
local PHASE_CYAN = Color3.fromRGB(70, 235, 255)

local function phaseOn(state: State)
	local custom = state.custom
	local body = state.skin:FindFirstChild("SS_Ghost_Default_Body") :: BasePart?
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
		echo.Color = ColorSequence.new(PHASE_CYAN, Color3.fromRGB(150, 130, 210))
		echo.Transparency = NumberSequence.new(0.55, 1)
		echo.Parent = root
		table.insert(look, echo)
	end
	custom.phaseLook = look
end

local function phaseOff(state: State)
	local custom = state.custom
	local body = state.skin:FindFirstChild("SS_Ghost_Default_Body") :: BasePart?
	if body then
		if custom.bodyLook then
			body.Material = custom.bodyLook.material
			body.Color = custom.bodyLook.color
		end
		if custom.milkGlass then
			custom.milkGlass.Parent = body
		end
	end
	custom.milkGlass = nil
	custom.bodyLook = nil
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

	-- Phase: a new authoritative end time starts it; the look lasts the server duration.
	signature = function(state: State, _root: BasePart?)
		local custom = state.custom
		local phEnd = MonsterAnimBase.num(state.model, "phEnd")
		if phEnd > 0 and phEnd ~= custom.phEnd then
			state.markerClock = os.clock()
			custom.phaseUntil = state.markerClock + PHASE_DURATION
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
		return Presentation.carrier(
			state.skin,
			part,
			MonsterAnimBase.crownAnchor(state.skin),
			state.model
		)
	end,
})

local GhostAnim = {}

GhostAnim.CLIPS = CLIPS
GhostAnim.controller = controller
GhostAnim.step = controller.step
GhostAnim.takeMarkerLog = controller.takeMarkerLog
GhostAnim.trackStates = controller.trackStates

function GhostAnim.phaseActive(model: Model): boolean
	local state = controller.stateOf(model)
	return state ~= nil and state.custom.phaseLook ~= nil
end

return GhostAnim
