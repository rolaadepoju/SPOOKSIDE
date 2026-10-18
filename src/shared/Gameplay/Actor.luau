--!strict
-- Actor state helpers. Predicted gameplay state lives in model attributes written only inside
-- the simulation step; these helpers read it. No visuals here.

local Catalog = script.Parent.Parent.Catalog
local AttackCatalog = require(Catalog.AttackCatalog)
local CarryOffsets = require(Catalog.CarryOffsets)
local Config = require(script.Parent.Config)
local MonsterCatalog = require(Catalog.MonsterCatalog)
local Types = require(script.Parent.Types)

type Actor = Types.Actor
type AttackDef = AttackCatalog.AttackDef

local Actor = {}

function Actor.num(instance: Instance, name: string): number
	local value = instance:GetAttribute(name)
	return if typeof(value) == "number" then value else 0
end

function Actor.flatUnit(v: Vector3, fallback: Vector3): Vector3
	local flat = Vector3.new(v.X, 0, v.Z)
	return if flat.Magnitude > 1e-3 then flat.Unit else fallback
end

local DEFAULT_MONSTER = (function(): string
	local first = MonsterCatalog.playable()[1]
	return if first then first.simKey or first.id else ""
end)()

-- Body-level reads: the rules below over a body model's own attributes, for code that holds no
-- Actor record (the Keep HUD asks about the local body). The Actor functions use them, so there
-- is one rule.

-- A body's monster key as stored in its `mon` attribute (a catalog id, or a greybox simKey).
function Actor.monsterOfBody(model: Instance): string
	local monster = model:GetAttribute("mon")
	return if typeof(monster) == "string" then monster else DEFAULT_MONSTER
end

-- The attack a body uses: its "atk" attribute (set by the server from the locked loadout) when
-- that is one of its monster's attacks, otherwise the monster's starter attack.
function Actor.attackOfBody(model: Instance): AttackDef?
	local key = Actor.monsterOfBody(model)
	local monster = MonsterCatalog.get(key) or MonsterCatalog.fromSimKey(key)
	if not monster then
		return nil
	end
	local equipped = model:GetAttribute("atk")
	local id = if typeof(equipped) == "string" and MonsterCatalog.hasAttack(monster, equipped)
		then equipped
		else monster.starterAttack
	return if id then AttackCatalog.get(id) else nil
end

-- Not ragdolled, not stunned, not in hit-stop.
function Actor.bodyCanAct(model: Instance, now: number): boolean
	return not (Actor.num(model, "ragEnd") > 0)
		and now >= Actor.num(model, "stunEnd")
		and Actor.num(model, "hStart") == 0
end

-- An attack is driving the body (a Pounce wind-up or lunge, a Phase Glide, a Bat Burst hop, a
-- Hex Gust wind-up, a Rattle Apart collapse, a Static Slam or Crow Scatter wind-up, a Sludge Slide
-- and its wobble, a Stone Drop from the wind-up to the landing).
function Actor.bodyBusy(model: Instance, now: number): boolean
	return Actor.num(model, "pwStart") > 0
		or now < Actor.num(model, "phEnd")
		or now < Actor.num(model, "bbEnd")
		or now < Actor.num(model, "bbSet")
		or Actor.num(model, "gsAt") > 0
		or Actor.num(model, "twAt") > 0
		or Actor.num(model, "collEnd") > 0
		or Actor.num(model, "ssAt") > 0
		or Actor.num(model, "csAt") > 0
		or now < Actor.num(model, "slEnd")
		or now < Actor.num(model, "slRec")
		or now < Actor.num(model, "sdEnd")
end

-- When the time-based blocks above lift (a stun, a Phase Glide, a Bat Burst hop, a Sludge Slide and
-- its wobble, a Stone Drop's scheduled end). The others end with an attribute change (ragdoll,
-- hit-stop, lunge, wind-up, collapse).
function Actor.bodyBlockEnd(model: Instance): number
	return math.max(
		Actor.num(model, "stunEnd"),
		Actor.num(model, "phEnd"),
		Actor.num(model, "bbEnd"),
		Actor.num(model, "bbSet"),
		Actor.num(model, "slEnd"),
		Actor.num(model, "slRec"),
		Actor.num(model, "sdEnd")
	)
end

-- The actor's monster key as stored in its `mon` attribute (a catalog id, or a greybox simKey).
function Actor.monsterOf(actor: Actor): string
	return Actor.monsterOfBody(actor.model)
end

-- Root-space carry attachment for a monster key: the canonical Config.CARRY_OFFSET lowered by the
-- monster's carry drop (Catalog/CarryOffsets; 0 for every monster that is not listed).
function Actor.carryOffsetFor(monster: string): Vector3
	return Config.CARRY_OFFSET - Vector3.yAxis * CarryOffsets.dropFor(monster)
end

function Actor.monsterDef(actor: Actor): MonsterCatalog.MonsterDef?
	local key = Actor.monsterOf(actor)
	return MonsterCatalog.get(key) or MonsterCatalog.fromSimKey(key)
end

-- The attack an actor uses (Actor.attackOfBody).
function Actor.attackOf(actor: Actor): AttackDef?
	return Actor.attackOfBody(actor.model)
end

-- The actor's attack if it uses `behavior`, else nil.
function Actor.behaviorAttack(actor: Actor, behavior: string): AttackDef?
	local def = Actor.attackOf(actor)
	return if def and def.behavior == behavior then def else nil
end

function Actor.tune(def: AttackDef, key: string, carrying: boolean?): number
	return AttackCatalog.number(def, key, carrying)
end

function Actor.isRagdolled(actor: Actor): boolean
	return Actor.num(actor.model, "ragEnd") > 0
end

-- Only Phase Glide sets "phEnd".
function Actor.isPhased(actor: Actor, now: number): boolean
	return now < Actor.num(actor.model, "phEnd")
end

-- Only Rattle Apart sets "collEnd".
-- Light hits are ignored: a Phase Glide, or a Bat Burst vault (airborne only) or cut. Heavy hits
-- still land (Knockback.decideTier). Only Bat Burst sets "bbImm".
function Actor.isLightImmune(actor: Actor, now: number): boolean
	return now < Actor.num(actor.model, "phEnd") or now < Actor.num(actor.model, "bbImm")
end

-- A Tangle Wrap is on this body (a Mummy's bandage caught it; Dash breaks it).
function Actor.isWrapped(model: Instance, now: number): boolean
	return now < Actor.num(model, "twEnd")
end

-- The walk speed this body gets right now: Config.WALK_SPEED, times the wrap's slow while wrapped.
-- The slow share comes from the replicated `twMult` the server wrote when it wrapped the body
-- (clamped to a sane range, so a bad value can never stop or speed a body).
function Actor.walkSpeedOf(model: Instance, now: number): number
	if Actor.isWrapped(model, now) then
		return Config.WALK_SPEED * math.clamp(Actor.num(model, "twMult"), 0.1, 1)
	end
	return Config.WALK_SPEED
end

-- The throw charge a body may release at most (1 unless wrapped; the wrap's `twCap`).
function Actor.throwCap(model: Instance, now: number): number
	if Actor.isWrapped(model, now) then
		return math.clamp(Actor.num(model, "twCap"), 0, 1)
	end
	return 1
end

-- Grab/Throw is deferred while a Bat Burst hop is moving the body or its landing settle lasts
-- (Objective.grabInput).
function Actor.hopLocked(model: Instance, now: number): boolean
	return now < Actor.num(model, "bbEnd") or now < Actor.num(model, "bbSet")
end

-- Grab/Throw is deferred (Objective.grabInput): a Bat Burst hop or settle, a Sludge Slide, or a
-- Stone Drop from takeoff to the landing (the press or release is read once it ends).
function Actor.grabLocked(model: Instance, now: number): boolean
	if Actor.hopLocked(model, now) or now < Actor.num(model, "slEnd") then
		return true
	end
	local takeoff = Actor.num(model, "sdAt")
	return takeoff > 0 and now >= takeoff and now < Actor.num(model, "sdEnd")
end

-- A Bat Burst vault (hop 1) is in the air: the body passes over other bodies. Characters share a
-- non-colliding group today (Config.CHARACTER_COLLISION false), so nothing blocks it; this is the
-- simulation's statement of the rule for any rule or group switch that needs it.
function Actor.passesOverBodies(model: Instance, now: number): boolean
	return Actor.num(model, "bbHop") == 1 and now < Actor.num(model, "bbEnd")
end

-- The Humanoid reports a floor under the body (the engine's own contact result).
function Actor.isGrounded(actor: Actor): boolean
	return actor.humanoid.FloorMaterial ~= Enum.Material.Air
end

function Actor.isCollapsed(actor: Actor): boolean
	return Actor.num(actor.model, "collEnd") > 0
end

function Actor.canAct(actor: Actor, now: number): boolean
	return Actor.bodyCanAct(actor.model, now)
end

-- True while an attack is driving the character's movement or state.
function Actor.abilityBusy(actor: Actor, now: number): boolean
	return Actor.bodyBusy(actor.model, now)
end

function Actor.setLimbVelocity(actor: Actor, velocity: Vector3)
	actor.root.AssemblyLinearVelocity = velocity
	for _, limb in actor.limbs do
		limb.AssemblyLinearVelocity = velocity
	end
end

function Actor.uprightAt(actor: Actor, position: Vector3)
	local look = Actor.flatUnit(actor.root.CFrame.LookVector, Vector3.zAxis)
	actor.root.CFrame = CFrame.lookAt(position, position + look)
end

-- Camera-based aim on the horizontal plane (third person); dummies aim where they face.
function Actor.aimDirection(actor: Actor): Vector3
	local look = actor.root.CFrame.LookVector
	local player = actor.player
	if player then
		look = player:GetCameraState().CFrame.LookVector
	end
	return Actor.flatUnit(look, Actor.flatUnit(actor.root.CFrame.LookVector, Vector3.zAxis))
end

-- Full camera look (throws keep the vertical component).
function Actor.cameraLook(actor: Actor): Vector3
	local player = actor.player
	return if player
		then player:GetCameraState().CFrame.LookVector
		else actor.root.CFrame.LookVector
end

return table.freeze(Actor)
