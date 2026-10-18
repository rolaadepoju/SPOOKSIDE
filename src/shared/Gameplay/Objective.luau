--!strict
-- The carried objective (the pumpkin): ownership, contested grabs, Grab/Throw input, drops, the
-- loose-pumpkin rules and its physical safety nets. Ownership lives in the part's "holder"
-- attribute and is decided by the simulation; the server's decision is authoritative.
-- Mode tunables (grab range, throw speeds, lockouts) come from Context.mode.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local GrabArbiter = require(script.Parent.Parent.Pumpkin.GrabArbiter)
local Actor = require(script.Parent.Actor)
local Config = require(script.Parent.Config)
local Context = require(script.Parent.Context)
local Modifiers = require(script.Parent.Modifiers)
local Types = require(script.Parent.Types)

type Actor = Types.Actor

local UP = Vector3.yAxis
local num = Actor.num

local Objective = {}

function Objective.holderId(): number
	local obj = Context.objective
	return if obj then num(obj.part, "holder") else 0
end

local function detach()
	local obj = Context.objective
	if not obj then
		return
	end
	obj.carry.Attachment1 = nil
	obj.part.CanCollide = true
	obj.part:SetAttribute("holder", 0)
end
Objective.detach = detach

-- Puts the pumpkin back home (out of bounds, stranded, debug round reset).
function Objective.reset(now: number)
	local obj = Context.objective
	if not obj then
		return
	end
	local holder = Objective.holderId()
	detach()
	obj.part.CFrame = obj.home
	obj.part.AssemblyLinearVelocity = Vector3.zero
	obj.part.AssemblyAngularVelocity = Vector3.zero
	obj.part:SetAttribute("thrownBy", 0)
	-- Presentation cue: the pumpkin came home (the client plays its respawn beat).
	obj.part:SetAttribute("resetAt", now)
	if holder ~= 0 then
		Context.hooks.released(holder, now, "reset", nil, nil)
	end
end

local function attach(actor: Actor, now: number)
	local obj = Context.objective
	if not obj then
		return
	end
	obj.part:SetAttribute("holder", actor.id)
	obj.part:SetAttribute("protEnd", now + Context.mode.PICKUP_PROTECTION)
	obj.part:SetAttribute("thrownBy", 0)
	obj.part.CanCollide = false
	obj.carry.Attachment1 = actor.carryAttachment
	actor.model:SetAttribute("chg", 0)
end

-- The holder loses the pumpkin without throwing it (heavy hit, Rattle Apart).
function Objective.drop(actor: Actor, now: number, reason: string)
	local obj = Context.objective
	if not obj or Objective.holderId() ~= actor.id then
		return
	end
	detach()
	obj.part.AssemblyLinearVelocity = actor.root.AssemblyLinearVelocity * 0.5 + UP * 25
	actor.model:SetAttribute("lockEnd", now + Context.mode.REGRAB_LOCKOUT)
	local forced = reason == "heavy hit"
	if Context.isServer then
		Context.stats.forcedDrops += 1
		local cause = if forced then Context.lastHitKind[actor.id] else nil
		if cause and Context.monsterStats[cause] then
			Context.monsterStats[cause].drops += 1
		end
		Context.log(
			string.format(
				"objective dropped by %d (%s%s)",
				actor.id,
				reason,
				if cause then ", caused by " .. cause else ""
			)
		)
	end
	Context.hooks.released(
		actor.id,
		now,
		if forced then "forcedDrop" else "selfDrop",
		if forced then Context.lastHitBy[actor.id] else nil,
		nil
	)
end

local function throw(actor: Actor, charge: number, now: number)
	local obj = Context.objective
	if not obj then
		return
	end
	local mode = Context.mode
	local look = Actor.cameraLook(actor)
	detach()
	local origin = actor.root.Position
		+ Config.RELEASE_OFFSET * 0.7
		+ Actor.flatUnit(look, Vector3.zAxis) * 2
	obj.part.CFrame = CFrame.new(origin)
	local speed = mode.THROW_SPEED_MIN + (mode.THROW_SPEED_MAX - mode.THROW_SPEED_MIN) * charge
	obj.part.AssemblyLinearVelocity = look * speed + UP * mode.THROW_ARC
	obj.part:SetAttribute("thrownBy", actor.id)
	obj.part:SetAttribute("thrownCharge", charge)
	actor.model:SetAttribute("lockEnd", now + mode.REGRAB_LOCKOUT)
	if Context.isServer then
		Context.stats.throws += 1
		Context.log(string.format("throw by %d charge=%.2f speed=%.0f", actor.id, charge, speed))
	end
	Context.hooks.released(actor.id, now, "throw", nil, charge)
end

-- Grab presses made during this step, resolved together after every actor has been simulated
-- (resolveGrabs), so the winner never depends on actor iteration order.
local grabRequests: { Actor } = {}

function Objective.requestGrab(actor: Actor)
	table.insert(grabRequests, actor)
end

local function deniedReason(actor: Actor, now: number): string?
	local obj = Context.objective
	return GrabArbiter.denial({
		now = now,
		hasObjective = obj ~= nil,
		closed = obj ~= nil and obj.part:GetAttribute("locked") == true,
		held = Objective.holderId() ~= 0,
		noGrabUntil = if obj then num(obj.part, "noGrab") else 0,
		lockoutUntil = num(actor.model, "lockEnd"),
		canAct = Actor.canAct(actor, now),
		distance = if obj then (obj.part.Position - actor.root.Position).Magnitude else math.huge,
		-- A Crow Scatter zone around the loose pumpkin cuts the range (Modifiers.grabRange).
		range = if obj
			then Modifiers.grabRange(actor, obj.part.Position, Context.mode.GRAB_RANGE, now)
			else Context.mode.GRAB_RANGE,
	})
end

local function denyGrab(actor: Actor, reason: string)
	if Context.isServer then
		Context.stats.grabDenied += 1
		Context.log(string.format("grab denied for %d: %s", actor.id, reason))
	end
	Context.clientLog("predicted grab denied: " .. reason)
end

function Objective.pickGrabWinner(candidates: { GrabArbiter.Candidate }, stepIndex: number): number
	return GrabArbiter.pickWinner(candidates, stepIndex, Context.mode.GRAB_TIE_EPSILON)
end

function Objective.resolveGrabs(now: number)
	if #grabRequests == 0 then
		return
	end
	local obj = Context.objective
	local eligible: { [number]: Actor } = {}
	local candidates: { GrabArbiter.Candidate } = {}
	for _, actor in grabRequests do
		local reason = deniedReason(actor, now)
		if reason then
			denyGrab(actor, reason)
		elseif obj then
			eligible[actor.id] = actor
			table.insert(candidates, {
				id = actor.id,
				distance = (obj.part.Position - actor.root.Position).Magnitude,
			})
		end
	end
	table.clear(grabRequests)
	if #candidates == 0 then
		return
	end

	local winnerId = Objective.pickGrabWinner(candidates, math.floor(now * 60 + 0.5))
	for id, actor in eligible do
		if id ~= winnerId then
			denyGrab(actor, "lost contest")
		end
	end
	local winner = eligible[winnerId]
	attach(winner, now)
	Context.clientLog("predicted grab OK")
	if Context.isServer then
		Context.stats.grabs += 1
		Context.log(
			string.format(
				"grab by %d%s",
				winner.id,
				if #candidates > 1
					then string.format(" (won a %d-way contest)", #candidates)
					else ""
			)
		)
	end
end

-- Contextual Grab/Throw: press near a loose pumpkin to grab; while carrying, press to start the
-- charge and release to throw (quick tap = light throw, held = charged throw).
function Objective.grabInput(actor: Actor, now: number)
	local grab = actor.grab
	if not grab or not Context.objective then
		return
	end
	local model = actor.model
	if Actor.grabLocked(model, now) then
		-- A Bat Burst hop, a Sludge Slide or a Stone Drop flight defers Grab/Throw: the press or
		-- release is read once it ends.
		return
	end
	local pressed = grab:GetState() == true
	local wasHeld = model:GetAttribute("gHeld") == true
	if pressed ~= wasHeld then
		model:SetAttribute("gHeld", pressed)
		Context.clientLog(
			string.format(
				"grab input %s (holder=%d)",
				if pressed then "DOWN" else "UP",
				Objective.holderId()
			)
		)
	end
	if Objective.holderId() == actor.id then
		if pressed and not wasHeld then
			model:SetAttribute("chg", now)
		elseif not pressed and wasHeld then
			local chargeStart = num(model, "chg")
			if chargeStart > 0 then
				-- A Tangle Wrap caps the charge (Actor.throwCap): no heavy throw while wrapped.
				local charge = math.min(
					math.clamp((now - chargeStart) / Context.mode.THROW_CHARGE_TIME, 0, 1),
					Actor.throwCap(model, now)
				)
				model:SetAttribute("chg", 0)
				throw(actor, charge, now)
			end
		end
	elseif pressed and not wasHeld then
		Objective.requestGrab(actor)
	end
end

-- A ball rolling on a smooth floor gets almost no friction in Roblox, so a loose pumpkin would
-- roll off the map. Damp a loose pumpkin while it's on the ground. Runs on both sides, so the
-- predicted pumpkin stays in agreement with the server.
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude

function Objective.dampLoose(deltaTime: number)
	local obj = Context.objective
	if not obj or Objective.holderId() ~= 0 then
		return
	end
	local reach = obj.part.Size.Y / 2 + 0.4
	if not workspace:Raycast(obj.part.Position, Vector3.new(0, -reach, 0), groundParams) then
		return -- airborne: throws and gusts fly normally
	end
	local keep = math.max(0, 1 - Context.mode.PUMPKIN_GROUND_DAMPING * deltaTime)
	local velocity = obj.part.AssemblyLinearVelocity
	obj.part.AssemblyLinearVelocity = Vector3.new(velocity.X * keep, velocity.Y, velocity.Z * keep)
	obj.part.AssemblyAngularVelocity *= keep
end

-- Server-only: when the pumpkin last became loose (nil while it's held).
local looseSince: number? = nil

-- Out-of-bounds and stranded-pumpkin safety nets (server-only).
function Objective.serverRules(now: number)
	local obj = Context.objective
	if not obj then
		return
	end
	if Objective.holderId() ~= 0 then
		looseSince = nil
		return
	end
	local world = Context.requireWorld()
	if obj.part.Position.Y < world.floorY - world.oobDepth then
		Objective.reset(now)
		looseSince = now
		Context.stats.objectiveResets += 1
		Context.log("objective out of bounds, reset")
		return
	end
	-- A pumpkin can come to rest somewhere nobody can reach (verified: on top of a 12-stud wall).
	-- A loose, untouched pumpkin that isn't already home respawns there after LOOSE_RESPAWN_TIME.
	looseSince = looseSince or now
	local respawnTime = Context.mode.LOOSE_RESPAWN_TIME
	if now - (looseSince :: number) >= respawnTime then
		looseSince = now
		if (obj.part.Position - obj.home.Position).Magnitude > 3 then
			Objective.reset(now)
			Context.stats.objectiveResets += 1
			Context.log(string.format("objective loose for %ds, respawned at home", respawnTime))
		end
	end
end

-- Tracks the tagged objective part (outside the simulation).
function Objective.track()
	local function onAdded(instance: Instance)
		if not instance:IsA("BasePart") then
			return
		end
		task.spawn(function()
			local carry = instance:WaitForChild("Carry", 10) :: RigidConstraint?
			if carry then
				Context.objective =
					{ part = instance, carry = carry, home = CFrame.new(instance.Position) }
				groundParams.FilterDescendantsInstances = { instance }
				if not Context.isServer and Config.FORCE_OBJECTIVE_PREDICTION then
					-- Automatic prediction doesn't reliably include the objective, so a predicted
					-- grab gets overwritten by older server snapshots. Force it on.
					RunService:SetPredictionMode(instance, Enum.PredictionMode.On)
				end
			end
		end)
	end
	CollectionService:GetInstanceAddedSignal(Context.OBJECTIVE_TAG):Connect(onAdded)
	for _, instance in CollectionService:GetTagged(Context.OBJECTIVE_TAG) do
		onAdded(instance)
	end
end

return table.freeze(Objective)
