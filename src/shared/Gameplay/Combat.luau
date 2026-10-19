--!strict
-- Server-only hit detection for the universal verbs: Dash contacts and thrown-pumpkin hits.
-- Attack hits live with their attack behaviors (Attacks/). Clients never report hits.

local Actor = require(script.Parent.Actor)
local Config = require(script.Parent.Config)
local Context = require(script.Parent.Context)
local Knockback = require(script.Parent.Knockback)
local Objective = require(script.Parent.Objective)
local Types = require(script.Parent.Types)

local num = Actor.num

local Combat = {}

local rejectLogged: { [number]: number } = {}

function Combat.dashHits(now: number)
	for _, attacker in Context.actors do
		if now >= num(attacker.model, "dEnd") then
			continue
		end
		local direction = attacker.model:GetAttribute("dDir")
		if typeof(direction) ~= "Vector3" then
			continue
		end
		local heavy = attacker.model:GetAttribute("dHeavy") == true
		for _, victim in Context.actors do
			if victim == attacker then
				continue
			end
			local offset = victim.root.Position - attacker.root.Position
			if
				math.abs(offset.Y) > 5
				or Vector3.new(offset.X, 0, offset.Z).Magnitude > Config.DASH_HIT_RADIUS
			then
				continue
			end
			local facing = direction:Dot(Actor.flatUnit(offset, direction))
			local reason: string? = nil
			if facing < Config.DASH_HIT_MIN_FACING then
				reason = "not in front"
			elseif now < num(victim.model, "hitImmEnd") then
				reason = "victim immune"
			elseif not Knockback.hittable(victim, heavy) then
				reason = "victim ragdolled"
			end
			if reason then
				local dashEnd = num(attacker.model, "dEnd")
				if rejectLogged[attacker.id] ~= dashEnd then
					rejectLogged[attacker.id] = dashEnd
					Context.stats.dashRejected += 1
					Context.log(
						string.format(
							"dash contact %d->%d rejected: %s",
							attacker.id,
							victim.id,
							reason
						)
					)
				end
				continue
			end
			Context.stats.dashHits += 1
			Knockback.knock(
				victim,
				direction,
				heavy,
				now,
				"dash " .. attacker.id,
				"dash",
				attacker.id
			)
			if Config.ATTACKER_STOPS_ON_HIT then
				-- Server-only change to the attacker: the attacker's client mispredicts it.
				attacker.model:SetAttribute("dEnd", now)
				attacker.root.AssemblyLinearVelocity = -direction * Config.DASH_HIT_RECOIL
			end
			break
		end
	end
end

local function thrownHit(obj: Types.Objective, now: number)
	if Objective.holderOf(obj) ~= 0 then
		return
	end
	local throwerId = num(obj.part, "thrownBy")
	if throwerId == 0 then
		return
	end
	local mode = Context.mode
	local velocity = obj.part.AssemblyLinearVelocity
	if velocity.Magnitude < mode.THROWN_HIT_SPEED then
		obj.part:SetAttribute("thrownBy", 0)
		return
	end
	local heavy = num(obj.part, "thrownCharge") >= mode.THROWN_HEAVY_CHARGE
	for _, victim in Context.actors do
		if
			victim.id == throwerId
			or Context.friendly(throwerId, victim.id)
			or not Knockback.hittable(victim, heavy)
		then
			continue
		end
		if (victim.root.Position - obj.part.Position).Magnitude <= mode.THROWN_HIT_RADIUS then
			Context.stats.throwHits += 1
			Knockback.knock(victim, velocity, heavy, now, "throw " .. throwerId, "throw", throwerId)
			obj.part:SetAttribute("thrownBy", 0)
			obj.part.AssemblyLinearVelocity = velocity * 0.3
			return
		end
	end
end

function Combat.thrownHits(now: number)
	for _, obj in Objective.all() do
		thrownHit(obj, now)
	end
end

return table.freeze(Combat)
