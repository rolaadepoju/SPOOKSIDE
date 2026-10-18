--!strict
-- Per-step movement state: hit-stop, ragdoll timing, the light-hit push window, stun braking
-- and Dash. Runs on both sides for predicted actors.

local Actor = require(script.Parent.Actor)
local Config = require(script.Parent.Config)
local Knockback = require(script.Parent.Knockback)
local Modifiers = require(script.Parent.Modifiers)
local Ragdoll = require(script.Parent.Ragdoll)
local Types = require(script.Parent.Types)

type Actor = Types.Actor

local num = Actor.num

local Movement = {}

-- Hit-stop, ragdoll end, the light-hit push window and stun braking.
function Movement.maintainState(actor: Actor, now: number)
	local model = actor.model
	local hitStart = num(model, "hStart")
	if hitStart > 0 then
		if now >= hitStart then
			Knockback.applyHit(actor, now)
		else
			-- Hit-stop: hold the victim in place until the knockback starts.
			local current = actor.root.AssemblyLinearVelocity
			actor.root.AssemblyLinearVelocity = Vector3.new(0, math.min(current.Y, 0), 0)
			if actor.humanoid.WalkSpeed ~= 0 then
				actor.humanoid.WalkSpeed = 0
			end
			return
		end
	end
	local ragEnd = num(model, "ragEnd")
	if ragEnd > 0 then
		if now >= ragEnd then
			Ragdoll.stop(actor, now)
		elseif actor.humanoid:GetState() ~= Config.RAGDOLL_STATE then
			actor.humanoid:ChangeState(Config.RAGDOLL_STATE)
		end
	end
	local pushing = now < num(model, "kEnd")
	if pushing then
		local push = model:GetAttribute("kVel")
		if typeof(push) == "Vector3" then
			local current = actor.root.AssemblyLinearVelocity
			actor.root.AssemblyLinearVelocity = Vector3.new(push.X, current.Y, push.Z)
		end
	end
	-- Brake only after the push window, otherwise WalkSpeed 0 cancels the shove.
	local walk = if not pushing and now < num(model, "stunEnd")
		then 0
		else Modifiers.walkSpeed(actor, now)
	if actor.humanoid.WalkSpeed ~= walk then
		actor.humanoid.WalkSpeed = walk
	end
end

function Movement.dashInput(actor: Actor, now: number)
	local model = actor.model
	local light = actor.dash ~= nil and actor.dash:GetState() == true
	local heavy = actor.heavyDash ~= nil and actor.heavyDash:GetState() == true
	local pressed = light or heavy
	local wasHeld = model:GetAttribute("dHeld") == true
	if pressed ~= wasHeld then
		model:SetAttribute("dHeld", pressed)
	end
	if pressed and not wasHeld and now >= num(model, "dCd") and Actor.canAct(actor, now) then
		local direction = Actor.flatUnit(
			actor.humanoid.MoveDirection,
			Actor.flatUnit(actor.root.CFrame.LookVector, Vector3.zAxis)
		)
		model:SetAttribute("twEnd", 0) -- a Dash breaks a Tangle Wrap (the escape costs the Dash)
		model:SetAttribute("dEnd", now + Config.DASH_DURATION)
		model:SetAttribute("dCd", now + Config.DASH_COOLDOWN)
		model:SetAttribute("dDir", direction)
		model:SetAttribute("dHeavy", heavy)
	end
end

function Movement.applyDash(actor: Actor, now: number)
	if now < num(actor.model, "dEnd") then
		local direction = actor.model:GetAttribute("dDir")
		if typeof(direction) == "Vector3" then
			-- A Crow Scatter zone shortens a Dash that runs through it (Modifiers.dashScale).
			actor.root.AssemblyLinearVelocity = direction
				* Config.DASH_SPEED
				* Modifiers.dashScale(actor, now)
		end
	end
end

return table.freeze(Movement)
