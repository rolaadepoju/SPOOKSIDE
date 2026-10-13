--!strict
-- Character-framework spike: the shared lifecycle of every monster presentation controller
-- (docs/architecture/MONSTER_AND_ATTACK_EXPANSION.md §7). Each client, per frame.
--
-- Owns what the four controllers used to duplicate: attaching to the imported skin's own
-- Animator, loading the clip set, marker logging, the ragdoll fade-out and recovery fade,
-- speed-matched idle/run locomotion, the upper-body carry layer, and the carrier beacon/tether.
-- Each monster supplies a Profile: its clips and numbers, plus hooks for its signature attack
-- presentation, which stays unique (Pounce contact snap, Hex Gust cone, Phase look, Rattle
-- scatter). Everything is started from replicated, authoritative state; gameplay never waits on
-- these tracks or their markers.

local CollectionService = game:GetService("CollectionService")

local Presentation = require(script.Parent.Presentation)
local SkinImported = require(script.Parent.SkinImported)

local MonsterAnimBase = {}

export type State = {
	model: Model,
	skin: Model,
	tracks: { [string]: AnimationTrack },
	markerLog: { string },
	-- Clock the signature markers are logged against (set by the profile's signature hook).
	markerClock: number,
	ragdolled: boolean,
	carrierCleanup: (() -> ())?,
	-- Per-monster fields, owned by the profile's hooks.
	custom: { [string]: any },
}

export type Profile = {
	name: string,
	clips: { [string]: string },
	-- Track priorities; nil keeps each clip's authored priority.
	priorities: { [string]: Enum.AnimationPriority }?,
	-- The signature attack track and the markers logged from it.
	signatureTrack: string,
	markers: { string },
	-- Formats one marker log line; default "<Marker> <seconds since markerClock>".
	formatMarker: ((state: State, marker: string, track: AnimationTrack) -> string)?,
	runThreshold: number,
	runReference: number,
	-- Hooks (all optional) --------------------------------------------------------------------
	newCustom: ((model: Model) -> { [string]: any })?,
	-- Once per frame before any model: the models this controller steps, and every actor model
	-- (hit reactions must see victims of any monster).
	preStep: ((models: { Model }, allModels: { Model }) -> ())?,
	-- Before the ragdoll check (Skeleton: the collapse starts while ragdolled).
	beforeRagdoll: ((state: State) -> ())?,
	-- A track the ragdoll must not stop (Skeleton: the Rattle plays over its collapse ragdoll).
	keepDuringRagdoll: ((state: State, trackName: string) -> boolean)?,
	onRagdoll: ((state: State) -> ())?,
	-- First active frame (recovering = coming back from a ragdoll).
	onActive: ((state: State, recovering: boolean) -> ())?,
	-- The signature attack presentation, after the ragdoll check and before locomotion.
	signature: ((state: State, root: BasePart?) -> ())?,
	-- True while the signature owns the legs (idle/run are faded out quickly).
	blocksLocomotion: ((state: State) -> boolean)?,
	-- True while the signature owns the upper body (the carry layer yields).
	blocksCarry: ((state: State) -> boolean)?,
	-- Starts the carrier beacon/tether and returns its cleanup, or nil if it cannot start yet;
	-- default Presentation.carrier from the skin's pivot.
	attachCarrier: ((state: State, pumpkin: BasePart) -> (() -> ())?)?,
	-- Every active frame after carry (Witch: the tether follows the casting hand).
	afterCarry: ((state: State) -> ())?,
}

export type Controller = {
	profile: Profile,
	step: (models: { Model }, allModels: { Model }?) -> (),
	stateOf: (model: Model) -> State?,
	takeMarkerLog: (model: Model) -> { string },
	trackStates: (model: Model) -> { [string]: string },
}

local OBJECTIVE_TAG = "SpikeObjective"

function MonsterAnimBase.num(model: Instance, name: string): number
	local value = model:GetAttribute(name)
	return if typeof(value) == "number" then value else 0
end

function MonsterAnimBase.pumpkin(): BasePart?
	for _, part in CollectionService:GetTagged(OBJECTIVE_TAG) do
		if part:IsA("BasePart") then
			return part
		end
	end
	return nil
end

function MonsterAnimBase.play(track: AnimationTrack?, fade: number)
	if track and not track.IsPlaying then
		track:Play(fade)
	end
end

function MonsterAnimBase.stop(track: AnimationTrack?, fade: number)
	if track and track.IsPlaying then
		track:Stop(fade)
	end
end

function MonsterAnimBase.isPlaying(track: AnimationTrack?): boolean
	return track ~= nil and track.IsPlaying
end

function MonsterAnimBase.clearCarrier(state: State)
	if state.carrierCleanup then
		(state.carrierCleanup :: () -> ())()
		state.carrierCleanup = nil
	end
end

-- The crown socket the Ghost and the Skeleton hang their tether from.
function MonsterAnimBase.crownAnchor(skin: Model): Attachment?
	local rootPart = skin:FindFirstChild("RootPart")
	local crown = rootPart and rootPart:FindFirstChild("HatAttachment", true)
	return if crown and crown:IsA("Attachment") then crown else nil
end

local function attach(profile: Profile, model: Model, skin: Model): State?
	local controller = skin:FindFirstChildOfClass("AnimationController")
	if not controller then
		return nil
	end
	local animator = controller:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = controller
	local state: State = {
		model = model,
		skin = skin,
		tracks = {},
		markerLog = {},
		markerClock = 0,
		ragdolled = false,
		carrierCleanup = nil,
		custom = if profile.newCustom then profile.newCustom(model) else {},
	}
	local priorities = profile.priorities
	for name, id in profile.clips do
		local animation = Instance.new("Animation")
		animation.AnimationId = id
		local track = animator:LoadAnimation(animation)
		if priorities then
			track.Priority = priorities[name] or Enum.AnimationPriority.Action
		end
		state.tracks[name] = track
	end
	local signature = state.tracks[profile.signatureTrack]
	if signature then
		local format = profile.formatMarker
		for _, marker in profile.markers do
			signature:GetMarkerReachedSignal(marker):Connect(function()
				table.insert(
					state.markerLog,
					if format
						then format(state, marker, signature)
						else string.format("%s %.3f", marker, os.clock() - state.markerClock)
				)
			end)
		end
	end
	SkinImported.setPresentation(model, next(profile.clips) ~= nil)
	return state
end

local function locomotion(profile: Profile, state: State, root: BasePart?, fade: number)
	local tracks = state.tracks
	if profile.blocksLocomotion and profile.blocksLocomotion(state) then
		MonsterAnimBase.stop(tracks.idle, 0.05)
		MonsterAnimBase.stop(tracks.run, 0.05)
		return
	end
	local velocity = if root then root.AssemblyLinearVelocity else Vector3.zero
	local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	if speed > profile.runThreshold then
		MonsterAnimBase.stop(tracks.idle, fade)
		MonsterAnimBase.play(tracks.run, fade)
		if tracks.run then
			tracks.run:AdjustSpeed(math.clamp(speed / profile.runReference, 0.7, 1.7))
		end
	else
		MonsterAnimBase.stop(tracks.run, fade)
		MonsterAnimBase.play(tracks.idle, fade)
	end
end

local function carry(profile: Profile, state: State, fade: number)
	local model = state.model
	local aid = MonsterAnimBase.num(model, "aid")
	local part = MonsterAnimBase.pumpkin()
	local holder = part and part:GetAttribute("holder")
	local carrying = aid ~= 0 and holder == aid
	local blocked = profile.blocksCarry ~= nil and profile.blocksCarry(state)
	if carrying and not blocked then
		MonsterAnimBase.play(state.tracks.carry, fade)
	else
		MonsterAnimBase.stop(state.tracks.carry, fade)
	end
	-- Carrier beacon + curl tether follow the authoritative holder, not the animation.
	if carrying and part and not state.carrierCleanup then
		state.carrierCleanup = if profile.attachCarrier
			then profile.attachCarrier(state, part)
			else Presentation.carrier(state.skin, part, nil, model)
	elseif not carrying then
		MonsterAnimBase.clearCarrier(state)
	end
end

function MonsterAnimBase.new(profile: Profile): Controller
	local states: { [Model]: State } = {}

	local function step(models: { Model }, allModels: { Model }?)
		if profile.preStep then
			profile.preStep(models, allModels or models)
		end
		for _, model in models do
			local skin = SkinImported.get(model)
			local current = states[model]
			if not skin then
				states[model] = nil
				continue
			end
			if not current or current.skin ~= skin then
				local attached = attach(profile, model, skin)
				if not attached then
					continue
				end
				states[model] = attached
				current = attached
			end
			local state = current :: State

			if profile.beforeRagdoll then
				profile.beforeRagdoll(state)
			end
			if MonsterAnimBase.num(model, "ragEnd") > 0 then
				local keep = profile.keepDuringRagdoll
				for name, track in state.tracks do
					if not (keep and keep(state, name)) then
						MonsterAnimBase.stop(track, 0.08)
					end
				end
				if profile.onRagdoll then
					profile.onRagdoll(state)
				end
				MonsterAnimBase.clearCarrier(state)
				state.ragdolled = true
				continue
			end
			local recovering = state.ragdolled
			local fade = if recovering then 0.25 else 0.15
			if profile.onActive then
				profile.onActive(state, recovering)
			end
			state.ragdolled = false

			local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
			if profile.signature then
				profile.signature(state, root)
			end
			locomotion(profile, state, root, fade)
			carry(profile, state, fade)
			if profile.afterCarry then
				profile.afterCarry(state)
			end
		end
	end

	-- Harness: the signature marker log for one model (and clears it).
	local function takeMarkerLog(model: Model): { string }
		local state = states[model]
		if not state then
			return {}
		end
		local log = state.markerLog
		state.markerLog = {}
		return log
	end

	-- Harness: which tracks are playing (doubled or stuck tracks show up here).
	local function trackStates(model: Model): { [string]: string }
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

	return {
		profile = profile,
		step = step,
		stateOf = function(model: Model): State?
			return states[model]
		end,
		takeMarkerLog = takeMarkerLog,
		trackStates = trackStates,
	}
end

return MonsterAnimBase
