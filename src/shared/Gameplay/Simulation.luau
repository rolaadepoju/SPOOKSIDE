--!strict
-- The authoritative gameplay simulation (Server Authority), migrated from the proven greybox Sim.
--
-- step() runs inside RunService:BindToSimulation on BOTH server and client. The client simulates
-- only its own character; the server simulates every actor. Inside step() only "Simulation Access"
-- members may be touched: no .Parent/.Name reads, no CollectionService, no FindFirstChildOfClass.
-- Instance references are cached outside the step (ActorTracker, Objective.track). Predicted
-- state lives in attributes written only inside step(); server-only bookkeeping is plain Lua.
-- Hit detection is server-only, so clients never report hits, scores or results.
--
-- Module map: Actor (state helpers) · Movement (hit-stop, push, stun, Dash) · Objective (pumpkin
-- ownership, grabs, throws, loose rules) · Knockback (tiers, impulses) · Ragdoll · Combat (Dash and
-- thrown hits) · Attacks + AttackBehaviors (catalog-driven Monster Attacks) · ActorRules (spawn,
-- out of bounds, stuck safety, test hooks) · KeepThePumpkinRules (scoring, Lit Fuse).

local RunService = game:GetService("RunService")

local Actor = require(script.Parent.Actor)
local ActorRules = require(script.Parent.ActorRules)
local ActorTracker = require(script.Parent.ActorTracker)
local Attacks = require(script.Parent.Attacks)
local Combat = require(script.Parent.Combat)
local Config = require(script.Parent.Config)
local Context = require(script.Parent.Context)
local KeepThePumpkinRules = require(script.Parent.KeepThePumpkinRules)
local Movement = require(script.Parent.Movement)
local Objective = require(script.Parent.Objective)
local Ragdoll = require(script.Parent.Ragdoll)
local Types = require(script.Parent.Types)

export type World = Types.World

local Simulation = {}

-- Debug round reset (harness key): clears scores and the fuse and sends the pumpkin home.
local function debugRoundReset(now: number)
	for _, actor in Context.actors do
		local key = actor.resetKey
		if key and key:GetState() == true and now >= Actor.num(actor.model, "resetCd") then
			actor.model:SetAttribute("resetCd", now + 1)
			KeepThePumpkinRules.reset()
			Objective.reset(now)
			Context.log(string.format("ROUND RESET by %d", actor.id))
			return
		end
	end
end

local function step(deltaTime: number)
	local now = time()
	local isServer = Context.isServer
	for _, actor in Context.actors do
		if not isServer and actor.player ~= Context.localPlayer then
			continue
		end
		Movement.maintainState(actor, now)
		ActorRules.monsterKeys(actor, now)
		if Actor.canAct(actor, now) and not Actor.abilityBusy(actor, now) then
			Movement.dashInput(actor, now)
		end
		Attacks.input(actor, now)
		Objective.grabInput(actor, now)
		Movement.applyDash(actor, now)
		Attacks.apply(actor, now)
	end
	Objective.resolveGrabs(now)
	Objective.dampLoose(deltaTime)
	if isServer then
		for _, actor in Context.actors do
			ActorRules.step(actor, now)
		end
		Combat.dashHits(now)
		Attacks.serverStep(now)
		Combat.thrownHits(now)
		Objective.serverRules(now)
		KeepThePumpkinRules.step(now, deltaTime)
		debugRoundReset(now)
	end
end

local started = false

-- Starts the simulation for this place. `world` supplies the map facts (floor, out of bounds,
-- spawns) and the input context name.
function Simulation.init(world: World)
	assert(not started, "Simulation.init called twice")
	started = true
	local missing = Attacks.missingBehaviors()
	assert(#missing == 0, "attacks without a behavior: " .. table.concat(missing, ", "))
	Context.world = world
	Context.hooks.reassembled = Attacks.reassembled
	Context.hooks.released = KeepThePumpkinRules.released
	Context.hooks.hit = KeepThePumpkinRules.hit
	ActorTracker.track()
	Objective.track()
	RunService:BindToSimulation(step, Config.SIM_FREQUENCY)
end

function Simulation.getObjective(): Types.Objective?
	return Context.objective
end

function Simulation.getActors(): { [number]: Types.Actor }
	return Context.actors
end

function Simulation.getActorByModel(model: Model): Types.Actor?
	for _, actor in Context.actors do
		if actor.model == model then
			return actor
		end
	end
	return nil
end

Simulation.ACTOR_TAG = Context.ACTOR_TAG
Simulation.SOCIAL_TAG = Context.SOCIAL_TAG
Simulation.OBJECTIVE_TAG = Context.OBJECTIVE_TAG
Simulation.RAGDOLL_GROUP = Context.RAGDOLL_GROUP
Simulation.CHARACTER_GROUP = Ragdoll.CHARACTER_GROUP
Simulation.monsterOf = Actor.monsterOf
Simulation.pickGrabWinner = Objective.pickGrabWinner
Simulation.stats = Context.stats
Simulation.monsterStats = Context.monsterStats
-- Keep the Pumpkin state: fuse, scores, objective stats tracker.
Simulation.mode = KeepThePumpkinRules.state

return Simulation
