--!strict
-- Ragdoll through the gameplay rig only: joints off, limbs collide in their own group. Skins add
-- nothing. A collapse (Rattle Apart) ends in a reassembly instead of an anti-chain window.

local Actor = require(script.Parent.Actor)
local Config = require(script.Parent.Config)
local Context = require(script.Parent.Context)
local Types = require(script.Parent.Types)

type Actor = Types.Actor

local Ragdoll = {}

Ragdoll.CHARACTER_GROUP = if Config.CHARACTER_COLLISION then "Default" else "SpikeCharacter"

function Ragdoll.start(actor: Actor, now: number, duration: number?)
	actor.model:SetAttribute("ragEnd", now + (duration or Config.RAGDOLL_DURATION))
	for _, joint in actor.joints do
		joint.Enabled = false
	end
	for _, limb in actor.limbs do
		limb.CanCollide = true
		limb.CollisionGroup = Context.RAGDOLL_GROUP
	end
	actor.humanoid:ChangeState(Config.RAGDOLL_STATE)
end

function Ragdoll.stop(actor: Actor, now: number)
	local wasCollapse = Actor.isCollapsed(actor)
	for _, joint in actor.joints do
		joint.Enabled = true
	end
	for _, limb in actor.limbs do
		limb.CanCollide = actor.limbCollide[limb]
		limb.CollisionGroup = Ragdoll.CHARACTER_GROUP
	end
	Actor.uprightAt(actor, actor.root.Position + Vector3.yAxis * 1.5)
	Actor.setLimbVelocity(actor, Vector3.zero)
	actor.humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	actor.model:SetAttribute("ragEnd", 0)
	actor.model:SetAttribute("recAt", now)
	if wasCollapse then
		-- A voluntary collapse grants no anti-chain window; it reassembles.
		actor.model:SetAttribute("collEnd", 0)
		actor.model:SetAttribute("reasmAt", now)
		if Context.isServer then
			Context.hooks.reassembled(actor, now)
		end
	else
		actor.model:SetAttribute("immEnd", now + Config.ANTI_CHAIN)
	end
end

return table.freeze(Ragdoll)
