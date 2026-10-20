--!strict
-- The shared lifecycle of every monster presentation controller
-- (docs/architecture/MONSTER_AND_ATTACK_EXPANSION.md §7), on each client, per frame. Proven in the
-- character spike; this is its production home.
--
-- Owns what every monster needs: attaching to the imported skin's own Animator, loading the clip
-- set once per actor, marker logging, the ragdoll fade-out and recovery fade, speed-matched
-- idle/run locomotion read against the facing (Stride: backpedal and hip turn over the shoulder),
-- the upper-body carry layer, the carrier beacon/tether, and release (every
-- track, connection and effect cleaned when the actor leaves, respawns, changes monster or skin,
-- or the match closes). Each monster supplies a Profile: its clips and numbers, plus hooks for its
-- signature attack presentation. Everything is started from replicated, authoritative state;
-- gameplay never waits on these tracks or their markers.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AttackCatalog = require(Shared:WaitForChild("Catalog"):WaitForChild("AttackCatalog"))
local MonsterCatalog = require(Shared:WaitForChild("Catalog"):WaitForChild("MonsterCatalog"))
local Context = require(Shared:WaitForChild("Gameplay"):WaitForChild("Context"))
local MasteryArt = require(Shared:WaitForChild("Catalog"):WaitForChild("MasteryArt"))
local EmoteClips = require(script.Parent.EmoteClips)
local Effects = require(script.Parent.Effects)
local SkinRig = require(script.Parent.SkinRig)
local Stride = require(script.Parent.Stride)

local MonsterAnimBase = {}

local Players = game:GetService("Players")

-- A Hub social body's equipped social idle (a Mastery candle-6 rung): the clip the server verified and published on the owner
-- (Meta/CosmeticLook.clipsOf, the `ss_idle` Player attribute), registered for this body's monster. nil for a gameplay actor, a
-- body whose owner wears no social idle, or another monster's rung: the profile's own idle plays.
local SOCIAL_IDLE_RECHECK = 0.25 -- seconds between looks at the owner's attribute (a body is not re-dressed per frame)
local function socialIdleId(model: Model): string?
	if not model:HasTag(Context.SOCIAL_TAG) then
		return nil
	end
	local monsterId = model:GetAttribute("mon")
	local owner = Players:GetPlayerFromCharacter(model)
	if typeof(monsterId) ~= "string" or not owner then
		return nil
	end
	local clip = EmoteClips.roleClip(
		owner:GetAttribute(MasteryArt.CLIP_ATTRIBUTES.socialIdle),
		monsterId,
		"idle"
	)
	return if clip then clip.id else nil
end

local socialAnimations: { [string]: Animation } = {}
local function socialAnimation(id: string): Animation
	local known = socialAnimations[id]
	if known then
		return known
	end
	local animation = Instance.new("Animation")
	animation.Name = "SocialIdle_" .. id
	animation.AnimationId = id
	socialAnimations[id] = animation
	return animation
end

export type State = {
	-- The social idle clip this state's idle track was loaded from (nil: the profile's own), and when it was last re-checked.
	idleId: string?,
	idleCheckedAt: number,
	model: Model,
	skin: Model,
	tracks: { [string]: AnimationTrack },
	connections: { RBXScriptConnection },
	markerLog: { string },
	-- Clock the signature markers are logged against (set by the profile's signature hook).
	markerClock: number,
	ragdolled: boolean,
	carrierCleanup: (() -> ())?,
	-- The run read against the facing (Stride): reversed while backing up, the skin's hips turned
	-- toward a strafe. `strideAt` is the clock of the last hip update.
	backpedal: boolean,
	hips: number,
	strideAt: number,
	-- Per-monster fields, owned by the profile's hooks.
	custom: { [string]: any },
}

export type Profile = {
	name: string,
	clips: { [string]: string },
	-- Track priorities; nil keeps each clip's authored priority.
	priorities: { [string]: Enum.AnimationPriority }?,
	-- The signature attack track and the markers logged from it (nil: no signature clip).
	signatureTrack: string?,
	markers: { string }?,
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
	-- default Effects.carrier from the skin's pivot.
	attachCarrier: ((state: State, pumpkin: BasePart) -> (() -> ())?)?,
	-- Every active frame after carry (Witch: the tether follows the casting hand).
	afterCarry: ((state: State) -> ())?,
	-- The actor is being released: undo any look the profile applied (Ghost Phase, telegraphs).
	onRelease: ((state: State) -> ())?,
}

export type Controller = {
	profile: Profile,
	step: (models: { Model }, allModels: { Model }?) -> (),
	release: (model: Model) -> (),
	releaseAll: () -> (),
	stateOf: (model: Model) -> State?,
	count: () -> number,
	takeMarkerLog: (model: Model) -> { string },
	trackStates: (model: Model) -> { [string]: string },
}

function MonsterAnimBase.num(model: Instance, name: string): number
	local value = model:GetAttribute(name)
	return if typeof(value) == "number" then value else 0
end

-- The pumpkin, cached: re-resolved only when the cached part leaves the DataModel.
local cachedPumpkin: BasePart? = nil
function MonsterAnimBase.pumpkin(): BasePart?
	local part = cachedPumpkin
	if part and part.Parent then
		return part
	end
	cachedPumpkin = nil
	for _, tagged in CollectionService:GetTagged(Context.OBJECTIVE_TAG) do
		if tagged:IsA("BasePart") then
			cachedPumpkin = tagged
			return tagged
		end
	end
	return nil
end

-- Every objective part, cached: Keep has one pumpkin, Capture the Pumpkin has two (a team pumpkin
-- each). Kept current by the tag signals, so the per-frame carry check allocates nothing.
local objectives: { BasePart } = {}
local objectivesWatched = false
local function watchObjectives()
	if objectivesWatched then
		return
	end
	objectivesWatched = true
	local function add(instance: Instance)
		if instance:IsA("BasePart") and not table.find(objectives, instance) then
			table.insert(objectives, instance)
		end
	end
	for _, tagged in CollectionService:GetTagged(Context.OBJECTIVE_TAG) do
		add(tagged)
	end
	CollectionService:GetInstanceAddedSignal(Context.OBJECTIVE_TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(Context.OBJECTIVE_TAG):Connect(function(instance)
		local index = table.find(objectives, instance :: any)
		if index then
			table.remove(objectives, index)
		end
	end)
end

-- The pumpkin the actor `aid` holds right now, or nil: whichever objective part names it as its
-- `holder` (the one pumpkin in Keep, either team pumpkin in Capture).
function MonsterAnimBase.pumpkinHeldBy(aid: number): BasePart?
	watchObjectives()
	if aid == 0 then
		return nil
	end
	for _, part in objectives do
		if part.Parent and part:GetAttribute("holder") == aid then
			return part
		end
	end
	return nil
end

-- The actor's equipped attack tunables (replicated `atk`), else its monster's starter attack's.
-- Presentation timing reads the same catalog numbers the server simulates with.
function MonsterAnimBase.tunables(model: Model): { [string]: number }
	local attackId = model:GetAttribute("atk")
	local attack = if typeof(attackId) == "string" then AttackCatalog.get(attackId) else nil
	if not attack then
		local monsterId = model:GetAttribute("mon")
		local monster = if typeof(monsterId) == "string"
			then MonsterCatalog.get(monsterId) or MonsterCatalog.fromSimKey(monsterId)
			else nil
		local starter = monster and monster.starterAttack
		attack = if starter then AttackCatalog.get(starter) else nil
	end
	return if attack then attack.tunables :: any else {}
end

-- The skin's main body mesh (catalog presentation.skinBody), for inks and material looks.
function MonsterAnimBase.skinBody(state: State): BasePart?
	local monsterId = state.model:GetAttribute("mon")
	local monster = if typeof(monsterId) == "string"
		then MonsterCatalog.get(monsterId) or MonsterCatalog.fromSimKey(monsterId)
		else nil
	local name = monster and monster.presentation.skinBody
	local body = if name then state.skin:FindFirstChild(name) else nil
	return if body and body:IsA("BasePart") then body else nil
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

-- Eases the skin's hips toward `target` (Stride) and hands the yaw to SkinRig.
local function turnHips(state: State, target: number)
	local now = os.clock()
	local dt = math.clamp(now - state.strideAt, 0, 0.1)
	state.strideAt = now
	local hips = Stride.approach(state.hips, target, dt)
	if target == 0 and math.abs(hips) < 1e-3 then
		hips = 0
	end
	state.hips = hips
	SkinRig.setYaw(state.model, hips)
end

local function locomotion(profile: Profile, state: State, root: BasePart?, fade: number)
	local tracks = state.tracks
	if profile.blocksLocomotion and profile.blocksLocomotion(state) then
		MonsterAnimBase.stop(tracks.idle, 0.05)
		MonsterAnimBase.stop(tracks.run, 0.05)
		state.backpedal = false
		turnHips(state, 0) -- the signature owns the legs and faces its own way
		return
	end
	local velocity = if root then root.AssemblyLinearVelocity else Vector3.zero
	local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	if root and speed > profile.runThreshold then
		-- Over the shoulder the body faces the camera: backing up reverses the run (never a
		-- moonwalk) and strafes lead with the hips.
		local look = root.CFrame.LookVector
		local angle = Stride.angle(look.X, look.Z, velocity.X, velocity.Z)
		state.backpedal = Stride.backward(angle, state.backpedal)
		MonsterAnimBase.stop(tracks.idle, fade)
		MonsterAnimBase.play(tracks.run, fade)
		if tracks.run then
			tracks.run:AdjustSpeed(Stride.rate(speed, profile.runReference, state.backpedal))
		end
		turnHips(state, Stride.hipYaw(angle, state.backpedal))
	else
		state.backpedal = false
		MonsterAnimBase.stop(tracks.run, fade)
		MonsterAnimBase.play(tracks.idle, fade)
		turnHips(state, 0)
	end
end

local function carry(profile: Profile, state: State, fade: number, root: BasePart?)
	local model = state.model
	local aid = MonsterAnimBase.num(model, "aid")
	-- The pumpkin THIS actor holds: with two team pumpkins (Capture) the first tagged one is the
	-- wrong one half the time, so the carry pose, the beacon and the tether follow the held part.
	local part = MonsterAnimBase.pumpkinHeldBy(aid)
	local carrying = part ~= nil
	local blocked = profile.blocksCarry ~= nil and profile.blocksCarry(state)
	if carrying and not blocked then
		MonsterAnimBase.play(state.tracks.carry, fade)
	else
		MonsterAnimBase.stop(state.tracks.carry, fade)
	end
	-- Optional `carryRun` clip (full body: the run legs with the carry arms), above run and carry
	-- while carrying and moving. Profiles without the clip are unchanged.
	local carryRun = state.tracks.carryRun
	if carryRun then
		local velocity = if root then root.AssemblyLinearVelocity else Vector3.zero
		local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
		if carrying and not blocked and speed > profile.runThreshold then
			MonsterAnimBase.play(carryRun, fade)
			carryRun:AdjustSpeed(Stride.rate(speed, profile.runReference, state.backpedal))
		else
			MonsterAnimBase.stop(carryRun, fade)
		end
	end
	-- Carrier beacon + curl tether follow the authoritative holder, not the animation.
	if carrying and part and not state.carrierCleanup then
		state.carrierCleanup = if profile.attachCarrier
			then profile.attachCarrier(state, part)
			else Effects.carrier(state.skin, part, nil, model)
	elseif not carrying then
		MonsterAnimBase.clearCarrier(state)
	end
end

function MonsterAnimBase.new(profile: Profile): Controller
	local states: { [Model]: State } = {}
	-- One Animation object per clip for the whole controller (tracks are per actor).
	local animations: { [string]: Animation } = {}
	for name, id in profile.clips do
		local animation = Instance.new("Animation")
		animation.Name = profile.name .. "_" .. name
		animation.AnimationId = id
		animations[name] = animation
	end
	local hasClips = next(profile.clips) ~= nil

	local function release(model: Model)
		local state = states[model]
		if not state then
			return
		end
		states[model] = nil
		if profile.onRelease then
			profile.onRelease(state)
		end
		MonsterAnimBase.clearCarrier(state)
		for _, connection in state.connections do
			connection:Disconnect()
		end
		for _, track in state.tracks do
			track:Stop(0)
			track:Destroy()
		end
		SkinRig.setPresentation(model, false)
	end

	local function attach(model: Model, skin: Model): State?
		local animationController = skin:FindFirstChildOfClass("AnimationController")
		if hasClips and not animationController then
			return nil
		end
		local idleId = socialIdleId(model)
		local state: State = {
			idleId = idleId,
			idleCheckedAt = os.clock(),
			model = model,
			skin = skin,
			tracks = {},
			connections = {},
			markerLog = {},
			markerClock = 0,
			ragdolled = false,
			carrierCleanup = nil,
			backpedal = false,
			hips = 0,
			strideAt = os.clock(),
			custom = if profile.newCustom then profile.newCustom(model) else {},
		}
		if animationController then
			local animator = animationController:FindFirstChildOfClass("Animator")
				or Instance.new("Animator")
			animator.Parent = animationController
			local priorities = profile.priorities
			for name, animation in animations do
				if name == "idle" and idleId then
					continue -- the equipped social idle stands in for it below
				end
				local track = animator:LoadAnimation(animation)
				if priorities then
					track.Priority = priorities[name] or Enum.AnimationPriority.Action
				end
				state.tracks[name] = track
			end
			if idleId then
				local track = animator:LoadAnimation(socialAnimation(idleId))
				track.Priority = if priorities and priorities.idle
					then priorities.idle
					else Enum.AnimationPriority.Idle
				state.tracks.idle = track
			end
		end
		local signatureName = profile.signatureTrack
		local signature = if signatureName then state.tracks[signatureName] else nil
		if signature then
			local format = profile.formatMarker
			for _, marker in profile.markers or {} do
				table.insert(
					state.connections,
					signature:GetMarkerReachedSignal(marker):Connect(function()
						table.insert(
							state.markerLog,
							if format
								then format(state, marker, signature)
								else string.format(
									"%s %.3f",
									marker,
									os.clock() - state.markerClock
								)
						)
						if #state.markerLog > 64 then
							table.remove(state.markerLog, 1) -- bounded when no harness drains it
						end
					end)
				)
			end
		end
		SkinRig.setPresentation(model, hasClips)
		return state
	end

	local function step(models: { Model }, allModels: { Model }?)
		if profile.preStep then
			profile.preStep(models, allModels or models)
		end
		for _, model in models do
			local skin = SkinRig.get(model)
			local current: State? = states[model]
			if not skin then
				if current then
					release(model)
				end
				continue
			end
			if current and current.skin ~= skin then
				release(model) -- a rebuilt skin gets a fresh state, never a second one
				current = nil
			end
			if not current then
				current = attach(model, skin)
				if not current then
					continue
				end
				states[model] = current
			end
			local state = current :: State
			-- The owner equipped or cleared a social idle (or changed monster): rebuild this state so its idle loads from the
			-- new clip. Looked at a few times a second, not every frame; gameplay actors never have one.
			local now = os.clock()
			if now - state.idleCheckedAt >= SOCIAL_IDLE_RECHECK then
				state.idleCheckedAt = now
				if socialIdleId(model) ~= state.idleId then
					release(model)
					current = attach(model, skin)
					if not current then
						continue
					end
					states[model] = current
					state = current :: State
				end
			end

			if profile.beforeRagdoll then
				profile.beforeRagdoll(state)
			end
			if MonsterAnimBase.num(model, "ragEnd") > 0 then
				-- Pose ownership: while ragEnd > 0 SkinRig (same predicate) drives the contract bones
				-- from the physics limbs, so stopping the clips is the hand-over, not a gap. The skin
				-- shows ~0.6 s of zero Animator weight and no T-pose (Studio, all ten skins). Never
				-- leave a clip playing over the ragdoll without compensating the bone Transforms
				-- (the Gargoyle's idle differs from rest by 56 degrees on a lower leg).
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
				state.backpedal = false
				state.hips = 0 -- SkinRig ignores the yaw while the bones follow physics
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
			carry(profile, state, fade, root)
			if profile.afterCarry then
				profile.afterCarry(state)
			end
		end
	end

	local function releaseAll()
		local models = {}
		for model in states do
			table.insert(models, model)
		end
		for _, model in models do
			release(model)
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
		release = release,
		releaseAll = releaseAll,
		stateOf = function(model: Model): State?
			return states[model]
		end,
		count = function(): number
			local n = 0
			for _ in states do
				n += 1
			end
			return n
		end,
		takeMarkerLog = takeMarkerLog,
		trackStates = trackStates,
	}
end

return MonsterAnimBase
