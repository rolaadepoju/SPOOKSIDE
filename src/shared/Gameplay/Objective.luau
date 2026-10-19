--!strict
-- The carried objectives (pumpkins): ownership, contested grabs, Grab/Throw input, drops, the
-- loose-pumpkin rules and their physical safety nets. Ownership lives in each part's "holder"
-- attribute and is decided by the simulation; the server's decision is authoritative.
-- Mode tunables (grab range, throw speeds, lockouts) come from Context.mode.
--
-- OBJECTIVE SET. Keep the Pumpkin has one shared pumpkin (owner team 0). A team mode (Capture)
-- has one pumpkin per team (owner team 1, 2), each tagged and tracked here with a stable id. The
-- PRIMARY objective (`Context.objective`) is the shared one, or the first tracked: every Keep-only
-- reader keeps using it. Anything that must work in every mode asks this module instead:
-- `all()`, `heldBy(actorId)`, `isCarrying(actorId)`, `holderOf(obj)`. A player carries at most one
-- pumpkin. Team rules read replicated attributes, so client prediction agrees with the server:
--   part `owner` (team id, 0 = shared), part `capHome` (on its stand: its own team cannot grab
--   it), part `locked` (closed to everyone: match not live, returning or rearming), actor model
--   `team` (0 = no team).

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local GrabArbiter = require(script.Parent.Parent.Pumpkin.GrabArbiter)
local Actor = require(script.Parent.Actor)
local Config = require(script.Parent.Config)
local Context = require(script.Parent.Context)
local Modifiers = require(script.Parent.Modifiers)
local Types = require(script.Parent.Types)

type Actor = Types.Actor
type Obj = Types.Objective

local UP = Vector3.yAxis
local num = Actor.num

local Objective = {}

-- A reused one-element list for the single-objective case (no allocation in the step).
local single: { Obj } = {}

-- Every tracked objective, primary first. Specs may install only `Context.objective`.
function Objective.all(): { Obj }
	local list = Context.objectives
	if #list > 0 then
		return list
	end
	local primary = Context.objective
	if primary then
		single[1] = primary
		return single
	end
	table.clear(single)
	return single
end

function Objective.holderOf(obj: Obj?): number
	return if obj then num(obj.part, "holder") else 0
end

-- The PRIMARY objective's holder (Keep the Pumpkin and the tutorial). 0 when loose or absent.
function Objective.holderId(): number
	return Objective.holderOf(Context.objective)
end

-- The objective `actorId` carries, or nil.
function Objective.heldBy(actorId: number): Obj?
	if actorId == 0 then
		return nil
	end
	for _, obj in Objective.all() do
		if num(obj.part, "holder") == actorId then
			return obj
		end
	end
	return nil
end

function Objective.isCarrying(actorId: number): boolean
	return Objective.heldBy(actorId) ~= nil
end

local function detach(obj: Obj?)
	local target = obj or Context.objective
	if not target then
		return
	end
	target.carry.Attachment1 = nil
	target.part.CanCollide = true
	target.part:SetAttribute("holder", 0)
end
Objective.detach = detach

-- Puts an objective back home (out of bounds, stranded, debug round reset, a mode's return).
-- `obj` defaults to the primary objective. `reason` reaches the objectiveReset hook.
function Objective.reset(now: number, obj: Obj?, reason: string?)
	local target = obj or Context.objective
	if not target then
		return
	end
	local holder = Objective.holderOf(target)
	detach(target)
	target.part.CFrame = target.home
	target.part.AssemblyLinearVelocity = Vector3.zero
	target.part.AssemblyAngularVelocity = Vector3.zero
	target.part:SetAttribute("thrownBy", 0)
	-- Presentation cue: the pumpkin came home (the client plays its respawn beat).
	target.part:SetAttribute("resetAt", now)
	if holder ~= 0 then
		Context.hooks.released(holder, now, "reset", nil, nil, target)
	end
	Context.hooks.objectiveReset(target, now, reason or "reset")
end

local function attach(actor: Actor, now: number, obj: Obj)
	obj.part:SetAttribute("holder", actor.id)
	obj.part:SetAttribute("protEnd", now + Context.mode.PICKUP_PROTECTION)
	obj.part:SetAttribute("thrownBy", 0)
	obj.part.CanCollide = false
	obj.carry.Attachment1 = actor.carryAttachment
	actor.model:SetAttribute("chg", 0)
end

-- The holder loses the pumpkin without throwing it (heavy hit, Rattle Apart, a Capture fumble).
function Objective.drop(actor: Actor, now: number, reason: string)
	local obj = Objective.heldBy(actor.id)
	if not obj then
		return
	end
	detach(obj)
	obj.part.AssemblyLinearVelocity = actor.root.AssemblyLinearVelocity * 0.5 + UP * 25
	actor.model:SetAttribute("lockEnd", now + Context.mode.REGRAB_LOCKOUT)
	local forced = reason == "heavy hit" or reason == "fumble"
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
		nil,
		obj
	)
end

local function throw(actor: Actor, charge: number, now: number, obj: Obj)
	local mode = Context.mode
	local look = Actor.cameraLook(actor)
	detach(obj)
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
	Context.hooks.released(actor.id, now, "throw", nil, charge, obj)
end

-- Grab presses made during this step, resolved together after every actor has been simulated
-- (resolveGrabs), so the winner never depends on actor iteration order.
local grabRequests: { Actor } = {}

function Objective.requestGrab(actor: Actor)
	table.insert(grabRequests, actor)
end

-- Whether `actor` is shut out of `obj` by team rules: its own team's pumpkin sitting on its stand.
local function teamClosed(actor: Actor, obj: Obj): boolean
	local owner = num(obj.part, "owner")
	if owner == 0 then
		return false
	end
	return num(actor.model, "team") == owner and obj.part:GetAttribute("capHome") == true
end

local function deniedReason(actor: Actor, now: number, obj: Obj?): string?
	return GrabArbiter.denial({
		now = now,
		hasObjective = obj ~= nil,
		closed = obj ~= nil and (obj.part:GetAttribute("locked") == true or teamClosed(actor, obj)),
		held = Objective.holderOf(obj) ~= 0,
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

-- The objective a grab press is for: the nearest one it may take, or (when none) the nearest one
-- with the reason it was refused.
local function targetFor(actor: Actor, now: number): (Obj?, string?)
	local best: Obj? = nil
	local bestDistance = math.huge
	local firstReason: string? = nil
	local firstDistance = math.huge
	for _, obj in Objective.all() do
		local distance = (obj.part.Position - actor.root.Position).Magnitude
		local reason = deniedReason(actor, now, obj)
		if reason == nil then
			if distance < bestDistance then
				best, bestDistance = obj, distance
			end
		elseif distance < firstDistance then
			firstReason, firstDistance = reason, distance
		end
	end
	if best then
		return best, nil
	end
	return nil, firstReason or deniedReason(actor, now, nil)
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
	-- One contest per objective; each press goes to the nearest objective it may take.
	local contests: { [Obj]: { eligible: { [number]: Actor }, candidates: { GrabArbiter.Candidate } } } =
		{}
	local order: { Obj } = {}
	for _, actor in grabRequests do
		if Objective.isCarrying(actor.id) then
			denyGrab(actor, "already held") -- one pumpkin per player
			continue
		end
		local obj, reason = targetFor(actor, now)
		if not obj then
			denyGrab(actor, reason or "no objective")
			continue
		end
		local contest = contests[obj]
		if not contest then
			contest = { eligible = {}, candidates = {} }
			contests[obj] = contest
			table.insert(order, obj)
		end
		contest.eligible[actor.id] = actor
		table.insert(contest.candidates, {
			id = actor.id,
			distance = (obj.part.Position - actor.root.Position).Magnitude,
		})
	end
	table.clear(grabRequests)
	local stepIndex = math.floor(now * 60 + 0.5)
	for _, obj in order do
		local contest = contests[obj]
		local winnerId = Objective.pickGrabWinner(contest.candidates, stepIndex)
		for id, actor in contest.eligible do
			if id ~= winnerId then
				denyGrab(actor, "lost contest")
			end
		end
		local winner = contest.eligible[winnerId]
		attach(winner, now, obj)
		Context.clientLog("predicted grab OK")
		if Context.isServer then
			Context.stats.grabs += 1
			Context.log(
				string.format(
					"grab by %d%s",
					winner.id,
					if #contest.candidates > 1
						then string.format(" (won a %d-way contest)", #contest.candidates)
						else ""
				)
			)
			Context.hooks.grabbed(winner.id, now, obj)
		end
	end
end

-- Contextual Grab/Throw: press near a loose pumpkin to grab; while carrying, press to start the
-- charge and release to throw (quick tap = light throw, held = charged throw).
function Objective.grabInput(actor: Actor, now: number)
	local grab = actor.grab
	if not grab or #Objective.all() == 0 then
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
	local held = Objective.heldBy(actor.id)
	if pressed ~= wasHeld then
		model:SetAttribute("gHeld", pressed)
		Context.clientLog(
			string.format(
				"grab input %s (carrying=%s)",
				if pressed then "DOWN" else "UP",
				tostring(held ~= nil)
			)
		)
	end
	if held then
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
				throw(actor, charge, now, held)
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
	local keep = math.max(0, 1 - Context.mode.PUMPKIN_GROUND_DAMPING * deltaTime)
	for _, obj in Objective.all() do
		if Objective.holderOf(obj) ~= 0 then
			continue
		end
		local reach = obj.part.Size.Y / 2 + 0.4
		if not workspace:Raycast(obj.part.Position, Vector3.new(0, -reach, 0), groundParams) then
			continue -- airborne: throws and gusts fly normally
		end
		local velocity = obj.part.AssemblyLinearVelocity
		obj.part.AssemblyLinearVelocity =
			Vector3.new(velocity.X * keep, velocity.Y, velocity.Z * keep)
		obj.part.AssemblyAngularVelocity *= keep
	end
end

-- Server-only: when each objective last became loose (absent while held).
local looseSince: { [Obj]: number } = {}

-- Out-of-bounds and stranded-pumpkin safety nets (server-only).
function Objective.serverRules(now: number)
	local world = Context.requireWorld()
	for _, obj in Objective.all() do
		if Objective.holderOf(obj) ~= 0 then
			looseSince[obj] = nil
			continue
		end
		if obj.part.Position.Y < world.floorY - world.oobDepth then
			Objective.reset(now, obj, "outOfBounds")
			looseSince[obj] = now
			Context.stats.objectiveResets += 1
			Context.log("objective out of bounds, reset")
			continue
		end
		-- A pumpkin can come to rest somewhere nobody can reach (verified: on top of a 12-stud
		-- wall). A loose, untouched pumpkin that isn't already home respawns there after
		-- LOOSE_RESPAWN_TIME (a team mode returns loose pumpkins through its own rules first).
		local since = looseSince[obj] or now
		looseSince[obj] = since
		local respawnTime = Context.mode.LOOSE_RESPAWN_TIME
		if now - since >= respawnTime then
			looseSince[obj] = now
			if (obj.part.Position - obj.home.Position).Magnitude > 3 then
				Objective.reset(now, obj, "noRest")
				Context.stats.objectiveResets += 1
				Context.log(
					string.format("objective loose for %ds, respawned at home", respawnTime)
				)
			end
		end
	end
end

-- Stable ids: "pumpkin" for the shared objective, "pumpkin_team<owner>" for a team's.
local function idFor(part: BasePart): string
	local owner = part:GetAttribute("owner")
	local team = if typeof(owner) == "number" then owner else 0
	return if team == 0 then "pumpkin" else "pumpkin_team" .. team
end

local function untrack(part: Instance)
	local list = Context.objectives
	for index = #list, 1, -1 do
		if list[index].part == part then
			looseSince[list[index]] = nil
			table.remove(list, index)
		end
	end
	if Context.objective and Context.objective.part == part then
		Context.objective = list[1]
	end
	local filter: { Instance } = {}
	for _, obj in list do
		table.insert(filter, obj.part)
	end
	groundParams.FilterDescendantsInstances = filter
end

-- Tracks the tagged objective parts (outside the simulation). A removed or destroyed part is
-- dropped from the set, so a map or mode transition never leaves a stale reference behind.
function Objective.track()
	local function onAdded(instance: Instance)
		if not instance:IsA("BasePart") then
			return
		end
		task.spawn(function()
			local carry = instance:WaitForChild("Carry", 10) :: RigidConstraint?
			if not carry or not instance:HasTag(Context.OBJECTIVE_TAG) then
				return
			end
			untrack(instance)
			local owner = instance:GetAttribute("owner")
			local obj: Obj = {
				id = idFor(instance),
				ownerTeam = if typeof(owner) == "number" then owner else 0,
				part = instance,
				carry = carry,
				home = CFrame.new(instance.Position),
			}
			table.insert(Context.objectives, obj)
			table.sort(Context.objectives, function(a, b)
				return a.ownerTeam < b.ownerTeam
			end)
			-- The primary objective: the shared one, else the first team's.
			Context.objective = Context.objectives[1]
			local filter: { Instance } = {}
			for _, tracked in Context.objectives do
				table.insert(filter, tracked.part)
			end
			groundParams.FilterDescendantsInstances = filter
			if not Context.isServer and Config.FORCE_OBJECTIVE_PREDICTION then
				-- Automatic prediction doesn't reliably include the objective, so a predicted
				-- grab gets overwritten by older server snapshots. Force it on.
				RunService:SetPredictionMode(instance, Enum.PredictionMode.On)
			end
		end)
	end
	CollectionService:GetInstanceAddedSignal(Context.OBJECTIVE_TAG):Connect(onAdded)
	CollectionService:GetInstanceRemovedSignal(Context.OBJECTIVE_TAG):Connect(untrack)
	for _, instance in CollectionService:GetTagged(Context.OBJECTIVE_TAG) do
		onAdded(instance)
	end
end

-- A home pose for an objective (a mode moving its stand between rounds).
function Objective.setHome(obj: Obj, home: CFrame)
	obj.home = home
end

return table.freeze(Objective)
