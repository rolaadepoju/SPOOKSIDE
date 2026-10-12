--!strict
-- Character-framework spike: Witch presentation-layer animation controller (each client).
-- Throwaway.
--
-- A MonsterAnimBase profile. The base plays idle/run/carry from replicated, authoritative state;
-- this profile adds:
--   * Hex Gust when "gsAt" (authoritative release time) appears: the clip's AttackRelease (f6) sits
--     exactly at the end of the 0.2 s server windup at speed 1. The ground telegraph shows the
--     authoritative cone during the windup; the gust ribbons fire on "gsFired";
--   * the carry tether starts at the casting hand and follows it every frame.
-- Gameplay never waits on these tracks or their markers; markers are logged for the harness.

local MonsterAnimBase = require(script.Parent.MonsterAnimBase)
local Presentation = require(script.Parent.Presentation)

type State = MonsterAnimBase.State

local CLIPS = {
	idle = "rbxassetid://96794988229251",
	run = "rbxassetid://133635730011759",
	carry = "rbxassetid://106303553708436",
	hex = "rbxassetid://131123373436817",
}

-- SimConfig.ABILITIES.witch (server-authoritative)
local WINDUP = 0.2
local RANGE = 12
local HALF_ANGLE = 30

local function handWorld(skin: Model): Vector3?
	local finger = skin:FindFirstChild("X_Finger_2", true)
	return if finger and finger:IsA("Bone") then finger.TransformedWorldCFrame.Position else nil
end

local function clearTelegraph(state: State)
	local telegraph = state.custom.telegraph
	if telegraph then
		telegraph()
		state.custom.telegraph = nil
	end
end

local function casting(state: State): boolean
	return MonsterAnimBase.isPlaying(state.tracks.hex)
end

local function gustDirection(model: Model, root: BasePart): Vector3
	local direction = model:GetAttribute("gsDir")
	return if typeof(direction) == "Vector3" then direction else root.CFrame.LookVector
end

local controller = MonsterAnimBase.new({
	name = "witch",
	clips = CLIPS,
	priorities = {
		idle = Enum.AnimationPriority.Idle,
		run = Enum.AnimationPriority.Movement,
		carry = Enum.AnimationPriority.Action,
		hex = Enum.AnimationPriority.Action2,
	},
	signatureTrack = "hex",
	-- seconds after the authoritative cast was seen (AttackRelease is due at WINDUP)
	markers = { "WindupStart", "AttackRelease", "VFX", "SFX", "CameraImpulse", "Recovery" },
	runThreshold = 2,
	runReference = 12, -- studs/s at 1x (the scuttle is hidden under the robe; tuned by eye)

	newCustom = function(model: Model): { [string]: any }
		return {
			gsAt = MonsterAnimBase.num(model, "gsAt"),
			gsFired = MonsterAnimBase.num(model, "gsFired"),
			telegraph = nil,
		}
	end,

	onRagdoll = clearTelegraph,

	signature = function(state: State, root: BasePart?)
		local model = state.model
		local custom = state.custom
		-- Hex Gust: authoritative windup start and release
		local gsAt = MonsterAnimBase.num(model, "gsAt")
		if gsAt > 0 and gsAt ~= custom.gsAt then
			state.markerClock = os.clock()
			local track = state.tracks.hex
			track:Play(0.03)
			track.TimePosition = 0
			if root then
				clearTelegraph(state)
				custom.telegraph = Presentation.hexTelegraph(
					root.Position,
					gustDirection(model, root),
					RANGE,
					HALF_ANGLE,
					WINDUP
				)
			end
		end
		custom.gsAt = gsAt
		local gsFired = MonsterAnimBase.num(model, "gsFired")
		if gsFired ~= custom.gsFired then
			custom.gsFired = gsFired
			clearTelegraph(state)
			table.insert(
				state.markerLog,
				string.format("ServerRelease %.3f", os.clock() - state.markerClock)
			)
			local source = handWorld(state.skin) or (root and root.Position)
			if source and root then
				Presentation.hexGust(source, gustDirection(model, root), RANGE, HALF_ANGLE)
			end
		end
	end,

	blocksCarry = casting,

	-- The tether starts at the casting hand.
	attachCarrier = function(state: State, part: BasePart): (() -> ())?
		local rootPart = state.skin:FindFirstChild("RootPart") :: BasePart?
		if not rootPart then
			return nil
		end
		local anchor = Instance.new("Attachment")
		anchor.Name = "SS_HexHold"
		anchor.Parent = rootPart
		local cleanup = Presentation.carrier(state.skin, part, anchor, state.model)
		return function()
			cleanup()
			anchor:Destroy()
		end
	end,

	afterCarry = function(state: State)
		local rootPart = state.skin:FindFirstChild("RootPart") :: BasePart?
		if state.carrierCleanup and rootPart then
			local from = rootPart:FindFirstChild("SS_TetherFrom") :: Attachment?
			local hand = handWorld(state.skin)
			if from and hand then
				from.WorldPosition = hand
			end
		end
	end,
})

local WitchAnim = {}

WitchAnim.CLIPS = CLIPS
WitchAnim.controller = controller
WitchAnim.step = controller.step
WitchAnim.takeMarkerLog = controller.takeMarkerLog
WitchAnim.trackStates = controller.trackStates

return WitchAnim
