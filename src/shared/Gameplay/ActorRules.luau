--!strict
-- Server-only per-actor world rules: first-step spawn placement, out-of-bounds reposition, the
-- stuck-after-recovery safety net, and the TEST-ONLY harness hooks.

local Actor = require(script.Parent.Actor)
local Attacks = require(script.Parent.Attacks)
local Config = require(script.Parent.Config)
local Context = require(script.Parent.Context)
local Knockback = require(script.Parent.Knockback)
local Objective = require(script.Parent.Objective)
local Ragdoll = require(script.Parent.Ragdoll)
local Types = require(script.Parent.Types)

type Actor = Types.Actor

local num = Actor.num

local ActorRules = {}

function ActorRules.step(actor: Actor, now: number)
	local model = actor.model
	if model:GetAttribute("spawned") ~= true then
		model:SetAttribute("spawned", true)
		actor.root.CFrame = actor.spawnCFrame
		Actor.setLimbVelocity(actor, Vector3.zero)
		return
	end

	-- TEST-ONLY hooks for server harnesses: "tHit" (1 = light, 2 = heavy) knocks this actor
	-- backwards, "tAbility" makes it use its attack, "tGrab" makes it request a grab.
	local testHit = num(model, "tHit")
	if testHit > 0 then
		model:SetAttribute("tHit", 0)
		Knockback.knock(
			actor,
			-actor.root.CFrame.LookVector,
			testHit == 2,
			now,
			"test",
			"test",
			nil
		)
	end
	if num(model, "tAbility") > 0 then
		model:SetAttribute("tAbility", 0)
		if Actor.canAct(actor, now) and not Actor.abilityBusy(actor, now) then
			Attacks.activate(actor, now)
		end
	end
	if num(model, "tGrab") > 0 then
		model:SetAttribute("tGrab", 0)
		Objective.requestGrab(actor)
	end

	local world = Context.requireWorld()
	if actor.root.Position.Y < world.floorY - world.oobDepth then
		local held = Objective.heldBy(actor.id)
		if held then
			Objective.reset(now, held, "outOfBounds")
		end
		if Actor.isRagdolled(actor) then
			Ragdoll.stop(actor, now)
		end
		local respawn = world.respawnFor
		actor.root.CFrame = if respawn then respawn(actor.id) else actor.spawnCFrame
		Actor.setLimbVelocity(actor, Vector3.zero)
		model:SetAttribute("stunEnd", now + Context.mode.OOB_STUN)
		Context.stats.oobResets += 1
		Context.log(string.format("out-of-bounds reset for %d", actor.id))
		return
	end

	-- Stuck safety: shortly after recovery the character must be upright and in a normal state.
	local recoveredAt = num(model, "recAt")
	if recoveredAt > 0 and now >= recoveredAt + Config.STUCK_GRACE then
		model:SetAttribute("recAt", 0)
		local state = actor.humanoid:GetState()
		local upright = actor.root.CFrame.UpVector.Y > 0.5
		local normal = state == Enum.HumanoidStateType.Running
			or state == Enum.HumanoidStateType.RunningNoPhysics
			or state == Enum.HumanoidStateType.Freefall
			or state == Enum.HumanoidStateType.Landed
			or state == Enum.HumanoidStateType.Jumping
		if not (upright and normal) then
			Actor.uprightAt(actor, actor.root.Position + Vector3.yAxis * 3)
			Actor.setLimbVelocity(actor, Vector3.zero)
			actor.humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
			Context.stats.stuckRecoveries += 1
			Context.log(
				string.format(
					"stuck recovery for %d (state=%s upright=%s)",
					actor.id,
					state.Name,
					tostring(upright)
				)
			)
		end
	end

	-- TEST-ONLY: wandering dummies.
	if actor.moving and Actor.canAct(actor, now) then
		actor.humanoid:Move(Vector3.new(if math.sin(now * 1.2) >= 0 then 1 else -1, 0, 0))
	end
end

-- TEST-ONLY monster switch keys (World.debugMonsterKeys); never while an attack is active.
function ActorRules.monsterKeys(actor: Actor, now: number)
	local keys = Context.requireWorld().debugMonsterKeys
	if not keys then
		return
	end
	for index, action in actor.monsterKeys do
		local monster = keys[index]
		if
			monster
			and action:GetState() == true
			and Actor.monsterOf(actor) ~= monster
			and not Actor.abilityBusy(actor, now)
		then
			actor.model:SetAttribute("mon", monster)
			actor.model:SetAttribute("abCd", 0)
		end
	end
end

return table.freeze(ActorRules)
