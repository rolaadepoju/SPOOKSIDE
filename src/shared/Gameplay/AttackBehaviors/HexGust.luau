--!strict
-- Hex Gust (behavior "HexGust"): after a windup, a cone gust light-knocks every monster inside
-- the cone and nudges a loose pumpkin. The cone rules are pure (tests/Gameplay.spec.luau); the
-- server applies them. A carried pumpkin is never nudged.

local Gameplay = script.Parent.Parent
local AttackCatalog = require(Gameplay.Parent.Catalog.AttackCatalog)
local Actor = require(Gameplay.Actor)
local Context = require(Gameplay.Context)
local Knockback = require(Gameplay.Knockback)
local Objective = require(Gameplay.Objective)
local Types = require(Gameplay.Types)

type Actor = Types.Actor
type AttackDef = AttackCatalog.AttackDef

local UP = Vector3.yAxis
local num = Actor.num
local tune = Actor.tune

local HexGust = {}

-- Pure: does the gust from a caster facing `dir` push a monster at `offset` (target minus caster)?
function HexGust.pushesTarget(
	dir: Vector3,
	offset: Vector3,
	range: number,
	halfAngle: number
): boolean
	local flat = Vector3.new(offset.X, 0, offset.Z)
	if math.abs(offset.Y) >= 6 or flat.Magnitude > range or flat.Magnitude <= 0.1 then
		return false
	end
	return dir:Dot(flat.Unit) >= math.cos(math.rad(halfAngle))
end

-- Pure: does the gust nudge the pumpkin at `offset`? Only a loose pumpkin, inside the range and
-- the cone (a pumpkin right on top of the caster counts as inside).
function HexGust.nudgesPumpkin(
	dir: Vector3,
	offset: Vector3,
	range: number,
	halfAngle: number,
	held: boolean
): boolean
	if held then
		return false
	end
	local flat = Vector3.new(offset.X, 0, offset.Z)
	if flat.Magnitude > range then
		return false
	end
	return flat.Magnitude < 0.1 or dir:Dot(flat.Unit) >= math.cos(math.rad(halfAngle))
end

-- Pure: the velocity a nudge adds to the pumpkin.
function HexGust.nudgeVelocity(dir: Vector3, def: AttackDef): Vector3
	return dir * tune(def, "PUMPKIN_NUDGE") + UP * tune(def, "PUMPKIN_NUDGE_UP")
end

function HexGust.activate(actor: Actor, now: number, def: AttackDef, _carrying: boolean)
	local model = actor.model
	model:SetAttribute("gsAt", now + tune(def, "WINDUP"))
	model:SetAttribute("gsDir", Actor.aimDirection(actor))
end

-- Fires the gust when the windup ends. Both sides clear the windup; only the server pushes.
function HexGust.apply(actor: Actor, now: number)
	local model = actor.model
	local gustAt = num(model, "gsAt")
	if gustAt == 0 or now < gustAt then
		return
	end
	model:SetAttribute("gsAt", 0)
	model:SetAttribute("gsFired", now)
	local def = Actor.behaviorAttack(actor, "HexGust")
	if not Context.isServer or not def then
		return
	end
	local range = tune(def, "RANGE")
	local halfAngle = tune(def, "HALF_ANGLE")
	local direction = model:GetAttribute("gsDir")
	local dir = if typeof(direction) == "Vector3" then direction else Vector3.zAxis
	local origin = actor.root.Position
	local pushed = 0
	for _, other in Context.actors do
		if other == actor or not Knockback.hittable(other, false) then
			continue
		end
		local offset = other.root.Position - origin
		if HexGust.pushesTarget(dir, offset, range, halfAngle) then
			local flat = Vector3.new(offset.X, 0, offset.Z)
			Knockback.knock(
				other,
				flat,
				false,
				now,
				"gust " .. actor.id,
				Actor.monsterOf(actor),
				actor.id
			)
			pushed += 1
		end
	end
	local nudged = false
	for _, obj in Objective.all() do
		if
			HexGust.nudgesPumpkin(
				dir,
				obj.part.Position - origin,
				range,
				halfAngle,
				Objective.holderOf(obj) ~= 0
			)
		then
			obj.part.AssemblyLinearVelocity += HexGust.nudgeVelocity(dir, def)
			nudged = true
		end
	end
	Context.log(
		string.format(
			"gust by %d pushed %d player(s)%s",
			actor.id,
			pushed,
			if nudged then ", nudged the pumpkin" else ""
		)
	)
end

return table.freeze(HexGust)
