--!strict
-- Witch (The Hat That Walks) presentation profile. The base plays idle/run/carry from replicated,
-- authoritative state; this profile adds:
--   * Hex Gust when "gsAt" (authoritative windup start) appears: the clip's AttackRelease (f6)
--     sits at the end of the server windup at speed 1. The ground telegraph shows the
--     authoritative cone during the windup; the gust ribbons fire on "gsFired" (the server's
--     release), never on a client marker;
--   * the carry tether starts at the casting hand and follows it every frame.
-- Gameplay never waits on these tracks or their markers; markers are logged for the harness.

local Effects = require(script.Parent.Parent.Effects)
local MasteryVfx = require(script.Parent.Parent.MasteryVfx)
local MonsterAnimBase = require(script.Parent.Parent.MonsterAnimBase)

type State = MonsterAnimBase.State

-- Rebuilt KeyframeSequences, saved under RolaWorks. The only production copy of these ids.
local CLIPS = {
	idle = "rbxassetid://96794988229251",
	run = "rbxassetid://133635730011759",
	carry = "rbxassetid://106303553708436",
	hex = "rbxassetid://131123373436817",
	-- RolaWorks presentation clips (assets/skin_manifests/presentation_clips_upload.json), uploaded 2026-10-20
	select = "rbxassetid://101334359586109",
	ready = "rbxassetid://103581766119834",
	topKeepers = "rbxassetid://91003071232046",
	mastery = "rbxassetid://135514592175215",
}

-- Used only if the equipped attack's catalog tunables lack a value.
local DEFAULTS = { WINDUP = 0.2, RANGE = 12, HALF_ANGLE = 30 }

local function tune(state: State, name: string): number
	local value = MonsterAnimBase.tunables(state.model)[name]
	return if typeof(value) == "number" then value else (DEFAULTS :: any)[name]
end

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
	onRelease = clearTelegraph,

	signature = function(state: State, root: BasePart?)
		local model = state.model
		local custom = state.custom
		-- Hex Gust: authoritative windup start and release
		local gsAt = MonsterAnimBase.num(model, "gsAt")
		if gsAt > 0 and gsAt ~= custom.gsAt then
			state.markerClock = os.clock()
			local track = state.tracks.hex
			if track then
				track:Play(0.03)
				track.TimePosition = 0
			end
			if root then
				clearTelegraph(state)
				custom.telegraph = Effects.hexTelegraph(
					root.Position,
					gustDirection(model, root),
					tune(state, "RANGE"),
					tune(state, "HALF_ANGLE"),
					tune(state, "WINDUP")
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
				Effects.hexGust(
					source,
					gustDirection(model, root),
					tune(state, "RANGE"),
					tune(state, "HALF_ANGLE"),
					nil,
					MasteryVfx.edge(model)
				)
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
		local cleanup = Effects.carrier(state.skin, part, anchor, state.model)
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

return table.freeze({ key = "witch", controller = controller, clips = CLIPS })
