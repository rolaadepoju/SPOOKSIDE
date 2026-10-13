--!strict
-- Actor state helpers. Predicted gameplay state lives in model attributes written only inside
-- the simulation step; these helpers read it. No visuals here.

local Catalog = script.Parent.Parent.Catalog
local AttackCatalog = require(Catalog.AttackCatalog)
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

-- The actor's monster key as stored in its `mon` attribute (a catalog id, or a greybox simKey).
function Actor.monsterOf(actor: Actor): string
	local monster = actor.model:GetAttribute("mon")
	return if typeof(monster) == "string" then monster else DEFAULT_MONSTER
end

function Actor.monsterDef(actor: Actor): MonsterCatalog.MonsterDef?
	local key = Actor.monsterOf(actor)
	return MonsterCatalog.get(key) or MonsterCatalog.fromSimKey(key)
end

-- The attack an actor uses: its "atk" attribute (set by the server from the locked loadout) when
-- that is one of its monster's attacks, otherwise the monster's starter attack.
function Actor.attackOf(actor: Actor): AttackDef?
	local monster = Actor.monsterDef(actor)
	if not monster then
		return nil
	end
	local equipped = actor.model:GetAttribute("atk")
	local id = if typeof(equipped) == "string" and MonsterCatalog.hasAttack(monster, equipped)
		then equipped
		else monster.starterAttack
	return if id then AttackCatalog.get(id) else nil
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
function Actor.isCollapsed(actor: Actor): boolean
	return Actor.num(actor.model, "collEnd") > 0
end

function Actor.canAct(actor: Actor, now: number): boolean
	return not Actor.isRagdolled(actor)
		and now >= Actor.num(actor.model, "stunEnd")
		and Actor.num(actor.model, "hStart") == 0
end

-- True while an attack is driving the character's movement or state.
function Actor.abilityBusy(actor: Actor, now: number): boolean
	local model = actor.model
	return Actor.num(model, "pwStart") > 0
		or now < Actor.num(model, "phEnd")
		or Actor.num(model, "gsAt") > 0
		or Actor.isCollapsed(actor)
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
