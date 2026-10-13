--!strict
-- Pounce (behavior "Pounce"): a planted wind-up crouch, then a lunge that lands one hit on the
-- first monster in reach. Carrier variants come from the attack's carrierTunables.

local Gameplay = script.Parent.Parent
local AttackCatalog = require(Gameplay.Parent.Catalog.AttackCatalog)
local Actor = require(Gameplay.Actor)
local Context = require(Gameplay.Context)
local Knockback = require(Gameplay.Knockback)
local Types = require(Gameplay.Types)

type Actor = Types.Actor
type AttackDef = AttackCatalog.AttackDef

local num = Actor.num
local tune = Actor.tune

local Pounce = {}

-- Pure reach rule for one victim offset (victim root minus attacker root).
function Pounce.inReach(offset: Vector3, radius: number): boolean
	return math.abs(offset.Y) < 6 and Vector3.new(offset.X, 0, offset.Z).Magnitude <= radius
end

function Pounce.activate(actor: Actor, now: number, def: AttackDef, carrying: boolean)
	local model = actor.model
	local start = now + tune(def, "WINDUP")
	model:SetAttribute("pwStart", start)
	model:SetAttribute("pwEnd", start + tune(def, "DURATION", carrying))
	model:SetAttribute("pwDir", Actor.aimDirection(actor))
	model:SetAttribute("pwCarry", carrying)
	model:SetAttribute("pwLift", false)
end

-- Movement side, both sides.
function Pounce.apply(actor: Actor, now: number)
	local model = actor.model
	local pounceStart = num(model, "pwStart")
	if pounceStart == 0 then
		return
	end
	local def = Actor.behaviorAttack(actor, "Pounce")
	if not def then
		model:SetAttribute("pwStart", 0) -- the attack changed under a lunge; end it
		return
	end
	local direction = model:GetAttribute("pwDir")
	local dir = if typeof(direction) == "Vector3" then direction else Vector3.zAxis
	local carrying = model:GetAttribute("pwCarry") == true
	local current = actor.root.AssemblyLinearVelocity
	if now < pounceStart then
		-- Wind-up crouch: plant in place (the telegraph).
		actor.root.AssemblyLinearVelocity = Vector3.new(0, current.Y, 0)
	elseif now < num(model, "pwEnd") then
		local speed = tune(def, "SPEED", carrying)
		local vertical = current.Y
		if model:GetAttribute("pwLift") ~= true then
			model:SetAttribute("pwLift", true)
			vertical = tune(def, "LIFT", carrying)
		end
		actor.root.AssemblyLinearVelocity = Vector3.new(dir.X * speed, vertical, dir.Z * speed)
	else
		model:SetAttribute("pwStart", 0)
	end
end

local hitDone: { [number]: number } = {}

-- Server pass: one hit per lunge.
function Pounce.serverStep(now: number)
	for _, wolf in Context.actors do
		local start = num(wolf.model, "pwStart")
		if start == 0 or now < start or now >= num(wolf.model, "pwEnd") then
			continue
		end
		if hitDone[wolf.id] == start then
			continue
		end
		local def = Actor.behaviorAttack(wolf, "Pounce")
		if not def then
			continue
		end
		local carrying = wolf.model:GetAttribute("pwCarry") == true
		local heavy = AttackCatalog.tunablesFor(def, carrying).HEAVY == true
		local radius = tune(def, "HIT_RADIUS", carrying)
		local direction = wolf.model:GetAttribute("pwDir")
		local dir = if typeof(direction) == "Vector3" then direction else Vector3.zAxis
		for _, victim in Context.actors do
			if
				victim == wolf
				or now < num(victim.model, "hitImmEnd")
				or not Knockback.hittable(victim, heavy)
			then
				continue
			end
			if Pounce.inReach(victim.root.Position - wolf.root.Position, radius) then
				hitDone[wolf.id] = start
				Knockback.knock(
					victim,
					dir,
					heavy,
					now,
					"pounce " .. wolf.id,
					Actor.monsterOf(wolf),
					wolf.id
				)
				break
			end
		end
	end
end

return table.freeze(Pounce)
