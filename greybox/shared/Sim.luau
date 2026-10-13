--!strict
-- Greybox shared simulation (Server Authority). Throwaway code built on the physics spike.
--
-- step() runs inside RunService:BindToSimulation on BOTH server and client. The client only
-- simulates its own character, while the server simulates every actor. Only "Simulation Access"
-- members may be touched inside step(): no .Parent/.Name reads, no CollectionService, no
-- FindFirstChildOfClass. Instance references are cached outside the simulation by trackActors().
-- Predicted gameplay state lives in attributes and is only written inside step(). Server-only
-- bookkeeping (scores, heat, counters) is plain Lua and is published outside the simulation.
-- Hit detection is server-only, so clients never report hits.
--
-- Monster attacks are data: an actor's attack comes from the production MonsterCatalog and
-- AttackCatalog (src/shared/Catalog, mounted at ReplicatedStorage.Shared) and is dispatched on its
-- `behavior`, with the catalog's tunables. The Lit Fuse and contested grabs use the production
-- pure rules in src/shared/Pumpkin.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local SimConfig = require(script.Parent.SimConfig)

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local AttackCatalog = require(Shared:WaitForChild("Catalog"):WaitForChild("AttackCatalog"))
local MonsterCatalog = require(Shared.Catalog:WaitForChild("MonsterCatalog"))
local GrabArbiter = require(Shared:WaitForChild("Pumpkin"):WaitForChild("GrabArbiter"))
local LitFuse = require(Shared.Pumpkin:WaitForChild("LitFuse"))

type AttackDef = AttackCatalog.AttackDef

export type Actor = {
	id: number,
	model: Model,
	root: BasePart,
	humanoid: Humanoid,
	player: Player?,
	dash: InputAction?,
	heavyDash: InputAction?,
	grab: InputAction?,
	ability: InputAction?,
	monsterKeys: { InputAction },
	resetKey: InputAction?,
	joints: { AnimationConstraint },
	limbs: { BasePart },
	limbCollide: { [BasePart]: boolean },
	carryAttachment: Attachment,
	spawnCFrame: CFrame,
	moving: boolean,
}

export type Objective = {
	part: BasePart,
	carry: RigidConstraint,
	home: CFrame,
}

local ACTOR_TAG = "SpikeActor"
local OBJECTIVE_TAG = "SpikeObjective"
local RAGDOLL_GROUP = "SpikeRagdoll"
local CHARACTER_GROUP = if SimConfig.CHARACTER_COLLISION then "Default" else "SpikeCharacter"
local UP = Vector3.yAxis

local isServer = RunService:IsServer()
local localPlayer = Players.LocalPlayer

local actors: { [number]: Actor } = {}
local objective: Objective? = nil

-- Server-only bookkeeping. Plain Lua is safe here because the server never resimulates, and
-- keeping it out of attributes avoids server-only writes on predicted instances (which make
-- the owning client mispredict).
local rejectLogged: { [number]: number } = {}
local pounceHitDone: { [number]: number } = {}
local lastAbilityAt: { [number]: number } = {}
local lastHitKind: { [number]: string } = {}

local Sim = {}

Sim.stats = {
	dashHits = 0,
	dashRejected = 0,
	throwHits = 0,
	grabs = 0,
	grabDenied = 0,
	throws = 0,
	forcedDrops = 0,
	bursts = 0,
	oobResets = 0,
	objectiveResets = 0,
	stuckRecoveries = 0,
	lightIgnored = 0,
}

-- Per-monster counters for the "are the identities distinct?" question (server-only), keyed by
-- the greybox monster key (MonsterCatalog simKey).
Sim.monsterStats = {} :: { [string]: { [string]: number } }
for _, def in MonsterCatalog.playable() do
	local monster = def.simKey
	if not monster then
		continue
	end
	Sim.monsterStats[monster] = {
		uses = 0, -- abilities used
		gains = 0, -- possession gains while playing this monster
		assisted = 0, -- possession gains within CONTRIBUTION_WINDOW of own ability use
		held = 0, -- seconds of possession (score share)
		drops = 0, -- forced drops this monster's ability caused on a carrier
	}
end

-- Keep the Pumpkin mode state (server-only). The Lit Fuse is the production LitFuse state machine.
Sim.mode = {
	fuse = LitFuse.new(),
	scores = {} :: { [number]: number },
	targetLogged = false,
}

local CLIENT_DEBUG_LOG = false -- greybox diagnostics: print client-side simulation decisions

local function log(message: string)
	if isServer then
		print("[Greybox] " .. message)
	end
end

local function clientLog(message: string)
	if not isServer and CLIENT_DEBUG_LOG and not RunService:IsResimulating() then
		print(string.format("[Greybox client t=%.3f] %s", time(), message))
	end
end

local function num(model: Instance, name: string): number
	local value = model:GetAttribute(name)
	return if typeof(value) == "number" then value else 0
end

local function flatUnit(v: Vector3, fallback: Vector3): Vector3
	local flat = Vector3.new(v.X, 0, v.Z)
	return if flat.Magnitude > 1e-3 then flat.Unit else fallback
end

local function spawnFor(id: number): CFrame
	local angle = (id % 8) * (math.pi / 4)
	local origin = SimConfig.ARENA_ORIGIN
	local pos = origin + Vector3.new(math.cos(angle) * 30, 5, math.sin(angle) * 30)
	return CFrame.lookAt(pos, Vector3.new(origin.X, pos.Y, origin.Z))
end

local function floorY(): number
	return SimConfig.ARENA_ORIGIN.Y
end

local function holderId(): number
	return if objective then num(objective.part, "holder") else 0
end

local function monsterOf(actor: Actor): string
	local monster = actor.model:GetAttribute("mon")
	return if typeof(monster) == "string" then monster else "wolf"
end

local function isRagdolled(actor: Actor): boolean
	return num(actor.model, "ragEnd") > 0
end

-- The attack an actor uses: its "atk" attribute (set by the server from the locked loadout) when
-- that is one of its monster's attacks, otherwise the monster's starter attack.
local function attackOf(actor: Actor): AttackDef?
	local monster = MonsterCatalog.fromSimKey(monsterOf(actor))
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
local function behaviorAttack(actor: Actor, behavior: string): AttackDef?
	local def = attackOf(actor)
	return if def and def.behavior == behavior then def else nil
end

local function tune(def: AttackDef, key: string, carrying: boolean?): number
	return AttackCatalog.number(def, key, carrying)
end

-- Only Phase Glide sets "phEnd".
local function isPhased(actor: Actor, now: number): boolean
	return now < num(actor.model, "phEnd")
end

local function isCollapsed(actor: Actor): boolean
	return num(actor.model, "collEnd") > 0
end

local function canAct(actor: Actor, now: number): boolean
	return not isRagdolled(actor)
		and now >= num(actor.model, "stunEnd")
		and num(actor.model, "hStart") == 0
end

-- True while an ability is driving the character's movement or state.
local function abilityBusy(actor: Actor, now: number): boolean
	local model = actor.model
	return num(model, "pwStart") > 0
		or now < num(model, "phEnd")
		or num(model, "gsAt") > 0
		or isCollapsed(actor)
end

local function setLimbVelocity(actor: Actor, velocity: Vector3)
	actor.root.AssemblyLinearVelocity = velocity
	for _, limb in actor.limbs do
		limb.AssemblyLinearVelocity = velocity
	end
end

local function uprightAt(actor: Actor, position: Vector3)
	local look = flatUnit(actor.root.CFrame.LookVector, Vector3.zAxis)
	actor.root.CFrame = CFrame.lookAt(position, position + look)
end

local function aimDirection(actor: Actor): Vector3
	local look = actor.root.CFrame.LookVector
	local player = actor.player
	if player then
		look = player:GetCameraState().CFrame.LookVector
	end
	return flatUnit(look, flatUnit(actor.root.CFrame.LookVector, Vector3.zAxis))
end

-- Objective ---------------------------------------------------------------------------------

local function detachObjective()
	local obj = objective
	if not obj then
		return
	end
	obj.carry.Attachment1 = nil
	obj.part.CanCollide = true
	obj.part:SetAttribute("holder", 0)
end

local function resetObjective()
	local obj = objective
	if not obj then
		return
	end
	detachObjective()
	obj.part.CFrame = obj.home
	obj.part.AssemblyLinearVelocity = Vector3.zero
	obj.part.AssemblyAngularVelocity = Vector3.zero
	obj.part:SetAttribute("thrownBy", 0)
end

local function attachObjective(actor: Actor, now: number)
	local obj = objective
	if not obj then
		return
	end
	obj.part:SetAttribute("holder", actor.id)
	obj.part:SetAttribute("protEnd", now + SimConfig.PICKUP_PROTECTION)
	obj.part:SetAttribute("thrownBy", 0)
	obj.part.CanCollide = false
	obj.carry.Attachment1 = actor.carryAttachment
	actor.model:SetAttribute("chg", 0)
end

local function dropObjective(actor: Actor, now: number, reason: string)
	local obj = objective
	if not obj or holderId() ~= actor.id then
		return
	end
	detachObjective()
	obj.part.AssemblyLinearVelocity = actor.root.AssemblyLinearVelocity * 0.5 + UP * 25
	actor.model:SetAttribute("lockEnd", now + SimConfig.REGRAB_LOCKOUT)
	if isServer then
		Sim.stats.forcedDrops += 1
		local cause = if reason == "heavy hit" then lastHitKind[actor.id] else nil
		if cause and Sim.monsterStats[cause] then
			Sim.monsterStats[cause].drops += 1
		end
		log(
			string.format(
				"objective dropped by %d (%s%s)",
				actor.id,
				reason,
				if cause then ", caused by " .. cause else ""
			)
		)
	end
end

local function throwObjective(actor: Actor, charge: number, now: number)
	local obj = objective
	if not obj then
		return
	end
	local look = actor.root.CFrame.LookVector
	local player = actor.player
	if player then
		look = player:GetCameraState().CFrame.LookVector
	end
	detachObjective()
	local origin = actor.root.Position
		+ SimConfig.CARRY_OFFSET * 0.7
		+ flatUnit(look, Vector3.zAxis) * 2
	obj.part.CFrame = CFrame.new(origin)
	local speed = SimConfig.THROW_SPEED_MIN
		+ (SimConfig.THROW_SPEED_MAX - SimConfig.THROW_SPEED_MIN) * charge
	obj.part.AssemblyLinearVelocity = look * speed + UP * SimConfig.THROW_ARC
	obj.part:SetAttribute("thrownBy", actor.id)
	obj.part:SetAttribute("thrownCharge", charge)
	actor.model:SetAttribute("lockEnd", now + SimConfig.REGRAB_LOCKOUT)
	if isServer then
		Sim.stats.throws += 1
		log(string.format("throw by %d charge=%.2f speed=%.0f", actor.id, charge, speed))
	end
end

export type GrabCandidate = { id: number, distance: number }

-- Picks the winner of a contested pickup. The closest candidate wins, because reaching the
-- objective first is the skill. Distances within GRAB_TIE_EPSILON are a tie, settled by a coin
-- flip seeded from the simulation step and the tied ids. The result is reproducible and never
-- depends on the order candidates were gathered or on which id is lower.
-- (Production rule: src/shared/Pumpkin/GrabArbiter.)
function Sim.pickGrabWinner(candidates: { GrabCandidate }, stepIndex: number): number
	return GrabArbiter.pickWinner(candidates, stepIndex, SimConfig.GRAB_TIE_EPSILON)
end

-- Grab presses made during this step. They're resolved together after every actor has been
-- simulated (resolveGrabs), so the winner never depends on actor iteration order.
local grabRequests: { Actor } = {}

local function grabDeniedReason(actor: Actor, now: number): string?
	local obj = objective
	return GrabArbiter.denial({
		now = now,
		hasObjective = obj ~= nil,
		held = holderId() ~= 0,
		noGrabUntil = if obj then num(obj.part, "noGrab") else 0,
		lockoutUntil = num(actor.model, "lockEnd"),
		canAct = canAct(actor, now),
		distance = if obj then (obj.part.Position - actor.root.Position).Magnitude else math.huge,
		range = SimConfig.GRAB_RANGE,
	})
end

local function denyGrab(actor: Actor, reason: string)
	if isServer then
		Sim.stats.grabDenied += 1
		log(string.format("grab denied for %d: %s", actor.id, reason))
	end
	clientLog("predicted grab denied: " .. reason)
end

local function resolveGrabs(now: number)
	if #grabRequests == 0 then
		return
	end
	local obj = objective
	local eligible: { [number]: Actor } = {}
	local candidates: { GrabCandidate } = {}
	for _, actor in grabRequests do
		local reason = grabDeniedReason(actor, now)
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

	local winnerId = Sim.pickGrabWinner(candidates, math.floor(now * 60 + 0.5))
	for id, actor in eligible do
		if id ~= winnerId then
			denyGrab(actor, "lost contest")
		end
	end
	local winner = eligible[winnerId]
	attachObjective(winner, now)
	clientLog("predicted grab OK")
	if isServer then
		Sim.stats.grabs += 1
		log(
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

-- Ragdoll ------------------------------------------------------------------------------------

local reassemblyShove: (Actor, number) -> ()

local function startRagdoll(actor: Actor, now: number, duration: number?)
	actor.model:SetAttribute("ragEnd", now + (duration or SimConfig.RAGDOLL_DURATION))
	for _, joint in actor.joints do
		joint.Enabled = false
	end
	for _, limb in actor.limbs do
		limb.CanCollide = true
		limb.CollisionGroup = RAGDOLL_GROUP
	end
	actor.humanoid:ChangeState(SimConfig.RAGDOLL_STATE)
end

local function endRagdoll(actor: Actor, now: number)
	local wasCollapse = isCollapsed(actor)
	for _, joint in actor.joints do
		joint.Enabled = true
	end
	for _, limb in actor.limbs do
		limb.CanCollide = actor.limbCollide[limb]
		limb.CollisionGroup = CHARACTER_GROUP
	end
	uprightAt(actor, actor.root.Position + UP * 1.5)
	setLimbVelocity(actor, Vector3.zero)
	actor.humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	actor.model:SetAttribute("ragEnd", 0)
	actor.model:SetAttribute("recAt", now)
	if wasCollapse then
		-- Skeleton reassembles: a voluntary collapse grants no anti-chain window.
		actor.model:SetAttribute("collEnd", 0)
		actor.model:SetAttribute("reasmAt", now)
		if isServer then
			reassemblyShove(actor, now)
		end
	else
		actor.model:SetAttribute("immEnd", now + SimConfig.ANTI_CHAIN)
	end
end

-- Knockback (server-only callers) ------------------------------------------------------------

-- Applies a hit that knock() scheduled. Runs in maintainState on BOTH sides, so once the
-- scheduled hit has replicated, the victim's own client simulates the launch instead of
-- receiving it as a correction.
local function applyHit(victim: Actor, now: number)
	local model = victim.model
	local direction = model:GetAttribute("hDir")
	local flat = if typeof(direction) == "Vector3" then direction else Vector3.zAxis
	local mult = num(model, "hMult")
	local heavy = num(model, "hTier") == 2
	model:SetAttribute("hStart", 0)
	local velocity
	if heavy then
		velocity = flat * SimConfig.HEAVY_HORIZONTAL * mult + UP * SimConfig.HEAVY_VERTICAL
		startRagdoll(victim, now)
		if holderId() == victim.id and objective and now >= num(objective.part, "protEnd") then
			dropObjective(victim, now, "heavy hit")
		end
	else
		-- A one-off velocity is braked away by the grounded Humanoid within a frame or two, so
		-- light hits hold a forced push velocity for a short window, like the dash does.
		velocity = flat * SimConfig.LIGHT_HORIZONTAL * mult + UP * SimConfig.LIGHT_VERTICAL
		model:SetAttribute("kEnd", now + SimConfig.LIGHT_PUSH_TIME)
		model:SetAttribute("kVel", velocity)
		model:SetAttribute("stunEnd", now + SimConfig.LIGHT_STUN)
	end
	setLimbVelocity(victim, velocity)
end

-- `kind` names what caused the hit ("dash", "throw", "burst" or a monster id for abilities).
local function knock(
	victim: Actor,
	direction: Vector3,
	heavy: boolean,
	now: number,
	source: string,
	kind: string
)
	local model = victim.model
	local flat = flatUnit(direction, Vector3.zAxis)
	local isCarrier = holderId() == victim.id
	local mult = if isCarrier then SimConfig.CARRIER_KNOCK_MULT else 1
	local tier = heavy
	if tier and now < num(model, "immEnd") then
		tier = false -- anti-chain window downgrades heavy to light
	end
	if not tier and (isPhased(victim, now) or isCollapsed(victim)) then
		-- Phase Glide and Rattle Apart shrug off light hits. Heavy hits still land.
		Sim.stats.lightIgnored += 1
		log(
			string.format(
				"%s light hit on %d ignored (%s)",
				source,
				victim.id,
				if isPhased(victim, now) then "phased" else "collapsed"
			)
		)
		return
	end
	if tier and isCollapsed(victim) then
		model:SetAttribute("collEnd", 0) -- a heavy hit breaks the collapse; no reassembly shove
	end
	lastHitKind[victim.id] = kind
	-- The server decides now, but the knockback starts after a short hit-stop. That gives the
	-- decision time to reach the victim's client before the launch begins (the "fuse" technique).
	model:SetAttribute("hDir", flat)
	model:SetAttribute("hMult", mult)
	model:SetAttribute("hTier", if tier then 2 else 1)
	model:SetAttribute("kTier", if tier then 2 else 1)
	model:SetAttribute("hitImmEnd", now + SimConfig.VICTIM_HIT_IMMUNITY)
	model:SetAttribute("dEnd", 0)
	if SimConfig.HIT_STOP > 0 then
		model:SetAttribute("hStart", now + SimConfig.HIT_STOP)
	else
		applyHit(victim, now)
	end
	log(
		string.format(
			"%s hit on %d: %s%s%s",
			source,
			victim.id,
			if tier then "HEAVY" else "LIGHT",
			if heavy and not tier then " (downgraded by anti-chain)" else "",
			if isCarrier then " [carrier x" .. mult .. "]" else ""
		)
	)
end

-- Can `victim` be hit right now by a hit of this tier? Ragdolled actors are skipped, except
-- that a heavy hit still lands on a collapsed Skeleton.
local function hittable(victim: Actor, heavy: boolean): boolean
	if not isRagdolled(victim) then
		return true
	end
	return heavy and isCollapsed(victim)
end

reassemblyShove = function(skeleton: Actor, now: number)
	local def = behaviorAttack(skeleton, "RattleApart")
	if not def then
		return
	end
	local radius = tune(def, "RADIUS")
	local origin = skeleton.root.Position
	for _, other in actors do
		if other == skeleton or not hittable(other, false) then
			continue
		end
		local offset = other.root.Position - origin
		if math.abs(offset.Y) < 6 and Vector3.new(offset.X, 0, offset.Z).Magnitude <= radius then
			knock(other, offset, false, now, "rattle " .. skeleton.id, monsterOf(skeleton))
		end
	end
	log(string.format("skeleton %d reassembled", skeleton.id))
end

-- Abilities ----------------------------------------------------------------------------------

-- Attack behaviors: how each kind of attack starts. Keyed by AttackCatalog `behavior`; the
-- tunables come from the attack definition, so several attacks can share one behavior.
type Activate = (actor: Actor, now: number, def: AttackDef, carrying: boolean) -> ()

local ACTIVATE: { [string]: Activate } = {
	-- Wind-up crouch, then a lunge that lands one hit (see serverPounceHits).
	Pounce = function(actor, now, def, carrying)
		local model = actor.model
		local start = now + tune(def, "WINDUP")
		model:SetAttribute("pwStart", start)
		model:SetAttribute("pwEnd", start + tune(def, "DURATION", carrying))
		model:SetAttribute("pwDir", aimDirection(actor))
		model:SetAttribute("pwCarry", carrying)
		model:SetAttribute("pwLift", false)
	end,
	-- A short glide that shrugs off light hits.
	PhaseGlide = function(actor, now, def, _carrying)
		local model = actor.model
		model:SetAttribute("phEnd", now + tune(def, "DURATION"))
		model:SetAttribute("phDir", flatUnit(actor.humanoid.MoveDirection, aimDirection(actor)))
	end,
	-- A cone gust after a windup (server pass in applyAbilities).
	HexGust = function(actor, now, def, _carrying)
		local model = actor.model
		model:SetAttribute("gsAt", now + tune(def, "WINDUP"))
		model:SetAttribute("gsDir", aimDirection(actor))
	end,
	-- A voluntary collapse over the proven ragdoll; reassembles with a shove (endRagdoll).
	RattleApart = function(actor, now, def, _carrying)
		actor.model:SetAttribute("collEnd", now + tune(def, "DURATION"))
		startRagdoll(actor, now, tune(def, "DURATION"))
	end,
}

-- Starts the actor's monster attack. Runs on both sides for the local player (predicted).
-- Server-only effects (hits, gusts) happen later in the server pass.
local function activateAbility(actor: Actor, now: number)
	local model = actor.model
	local monster = monsterOf(actor)
	local def = attackOf(actor)
	local activate = if def then ACTIVATE[def.behavior] else nil
	if not def or not activate then
		return
	end
	local carrying = holderId() == actor.id
	if carrying and def.carrier == "blocked" then
		return
	end
	if carrying and def.carrier == "dropsPumpkin" then
		dropObjective(actor, now, string.lower(def.displayName))
	end
	activate(actor, now, def, carrying)
	model:SetAttribute("abCd", now + tune(def, "COOLDOWN"))
	model:SetAttribute("abAt", now)
	if isServer then
		Sim.monsterStats[monster].uses += 1
		lastAbilityAt[actor.id] = now
		log(
			string.format(
				"ability %s by %d%s",
				monster,
				actor.id,
				if carrying then " (carrying)" else ""
			)
		)
	end
	clientLog("ability " .. monster)
end

local function abilityInput(actor: Actor, now: number)
	local action = actor.ability
	if not action then
		return
	end
	local model = actor.model
	local pressed = action:GetState() == true
	local wasHeld = model:GetAttribute("abHeld") == true
	if pressed ~= wasHeld then
		model:SetAttribute("abHeld", pressed)
	end
	if
		pressed
		and not wasHeld
		and now >= num(model, "abCd")
		and canAct(actor, now)
		and not abilityBusy(actor, now)
	then
		activateAbility(actor, now)
	end
end

local function monsterInput(actor: Actor, now: number)
	for index, action in actor.monsterKeys do
		local monster = SimConfig.MONSTERS[index]
		if
			action:GetState() == true
			and monsterOf(actor) ~= monster
			and not abilityBusy(actor, now)
		then
			actor.model:SetAttribute("mon", monster)
			actor.model:SetAttribute("abCd", 0)
		end
	end
end

-- Movement-side ability effects. Runs on both sides.
local function applyAbilities(actor: Actor, now: number)
	local model = actor.model
	local pounceStart = num(model, "pwStart")
	local pounce = if pounceStart > 0 then behaviorAttack(actor, "Pounce") else nil
	if pounceStart > 0 and not pounce then
		model:SetAttribute("pwStart", 0) -- the attack changed under a lunge; end it
	elseif pounce then
		local direction = model:GetAttribute("pwDir")
		local dir = if typeof(direction) == "Vector3" then direction else Vector3.zAxis
		local carrying = model:GetAttribute("pwCarry") == true
		local current = actor.root.AssemblyLinearVelocity
		if now < pounceStart then
			-- Wind-up crouch: plant in place (the telegraph).
			actor.root.AssemblyLinearVelocity = Vector3.new(0, current.Y, 0)
		elseif now < num(model, "pwEnd") then
			local speed = tune(pounce, "SPEED", carrying)
			local vertical = current.Y
			if model:GetAttribute("pwLift") ~= true then
				model:SetAttribute("pwLift", true)
				vertical = tune(pounce, "LIFT", carrying)
			end
			actor.root.AssemblyLinearVelocity = Vector3.new(dir.X * speed, vertical, dir.Z * speed)
		else
			model:SetAttribute("pwStart", 0)
		end
	end

	local glide = if now < num(model, "phEnd") then behaviorAttack(actor, "PhaseGlide") else nil
	if glide then
		local direction = model:GetAttribute("phDir")
		local dir = if typeof(direction) == "Vector3" then direction else Vector3.zAxis
		local current = actor.root.AssemblyLinearVelocity
		local speed = tune(glide, "SPEED")
		actor.root.AssemblyLinearVelocity = Vector3.new(dir.X * speed, current.Y, dir.Z * speed)
	end

	local gustAt = num(model, "gsAt")
	if gustAt > 0 and now >= gustAt then
		model:SetAttribute("gsAt", 0)
		model:SetAttribute("gsFired", now)
		local gust = behaviorAttack(actor, "HexGust")
		if isServer and gust then
			local range = tune(gust, "RANGE")
			local direction = model:GetAttribute("gsDir")
			local dir = if typeof(direction) == "Vector3" then direction else Vector3.zAxis
			local cosHalf = math.cos(math.rad(tune(gust, "HALF_ANGLE")))
			local origin = actor.root.Position
			local pushed = 0
			for _, other in actors do
				if other == actor or not hittable(other, false) then
					continue
				end
				local offset = other.root.Position - origin
				local flat = Vector3.new(offset.X, 0, offset.Z)
				if math.abs(offset.Y) < 6 and flat.Magnitude <= range and flat.Magnitude > 0.1 then
					if dir:Dot(flat.Unit) >= cosHalf then
						knock(other, flat, false, now, "gust " .. actor.id, monsterOf(actor))
						pushed += 1
					end
				end
			end
			local obj = objective
			local nudged = false
			if obj and holderId() == 0 then
				local offset = obj.part.Position - origin
				local flat = Vector3.new(offset.X, 0, offset.Z)
				if
					flat.Magnitude <= range
					and (flat.Magnitude < 0.1 or dir:Dot(flat.Unit) >= cosHalf)
				then
					local nudge = dir * tune(gust, "PUMPKIN_NUDGE")
					local lift = UP * tune(gust, "PUMPKIN_NUDGE_UP")
					obj.part.AssemblyLinearVelocity += nudge + lift
					nudged = true
				end
			end
			log(
				string.format(
					"gust by %d pushed %d player(s)%s",
					actor.id,
					pushed,
					if nudged then ", nudged the pumpkin" else ""
				)
			)
		end
	end
end

-- Per-actor simulation ------------------------------------------------------------------------

local function maintainState(actor: Actor, now: number)
	local model = actor.model
	local hitStart = num(model, "hStart")
	if hitStart > 0 then
		if now >= hitStart then
			applyHit(actor, now)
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
			endRagdoll(actor, now)
		elseif actor.humanoid:GetState() ~= SimConfig.RAGDOLL_STATE then
			actor.humanoid:ChangeState(SimConfig.RAGDOLL_STATE)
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
	local walk = if not pushing and now < num(model, "stunEnd") then 0 else SimConfig.WALK_SPEED
	if actor.humanoid.WalkSpeed ~= walk then
		actor.humanoid.WalkSpeed = walk
	end
end

local function dashInput(actor: Actor, now: number)
	local model = actor.model
	local light = actor.dash ~= nil and actor.dash:GetState() == true
	local heavy = actor.heavyDash ~= nil and actor.heavyDash:GetState() == true
	local pressed = light or heavy
	local wasHeld = model:GetAttribute("dHeld") == true
	if pressed ~= wasHeld then
		model:SetAttribute("dHeld", pressed)
	end
	if pressed and not wasHeld and now >= num(model, "dCd") and canAct(actor, now) then
		local direction = flatUnit(
			actor.humanoid.MoveDirection,
			flatUnit(actor.root.CFrame.LookVector, Vector3.zAxis)
		)
		model:SetAttribute("dEnd", now + SimConfig.DASH_DURATION)
		model:SetAttribute("dCd", now + SimConfig.DASH_COOLDOWN)
		model:SetAttribute("dDir", direction)
		model:SetAttribute("dHeavy", heavy)
	end
end

local function applyDash(actor: Actor, now: number)
	if now < num(actor.model, "dEnd") then
		local direction = actor.model:GetAttribute("dDir")
		if typeof(direction) == "Vector3" then
			actor.root.AssemblyLinearVelocity = direction * SimConfig.DASH_SPEED
		end
	end
end

local function grabInput(actor: Actor, now: number)
	local grab = actor.grab
	if not grab or not objective then
		return
	end
	local model = actor.model
	local pressed = grab:GetState() == true
	local wasHeld = model:GetAttribute("gHeld") == true
	if pressed ~= wasHeld then
		model:SetAttribute("gHeld", pressed)
		clientLog(
			string.format("grab input %s (holder=%d)", if pressed then "DOWN" else "UP", holderId())
		)
	end
	if holderId() == actor.id then
		if pressed and not wasHeld then
			model:SetAttribute("chg", now)
		elseif not pressed and wasHeld then
			local chargeStart = num(model, "chg")
			if chargeStart > 0 then
				local charge = math.clamp((now - chargeStart) / SimConfig.THROW_CHARGE_TIME, 0, 1)
				model:SetAttribute("chg", 0)
				throwObjective(actor, charge, now)
			end
		end
	elseif pressed and not wasHeld then
		table.insert(grabRequests, actor)
	end
end

-- Server-only world rules ---------------------------------------------------------------------

local function serverDashHits(now: number)
	for _, attacker in actors do
		if now >= num(attacker.model, "dEnd") then
			continue
		end
		local direction = attacker.model:GetAttribute("dDir")
		if typeof(direction) ~= "Vector3" then
			continue
		end
		local heavy = attacker.model:GetAttribute("dHeavy") == true
		for _, victim in actors do
			if victim == attacker then
				continue
			end
			local offset = victim.root.Position - attacker.root.Position
			if
				math.abs(offset.Y) > 5
				or Vector3.new(offset.X, 0, offset.Z).Magnitude > SimConfig.DASH_HIT_RADIUS
			then
				continue
			end
			local facing = direction:Dot(flatUnit(offset, direction))
			local reason: string? = nil
			if facing < SimConfig.DASH_HIT_MIN_FACING then
				reason = "not in front"
			elseif now < num(victim.model, "hitImmEnd") then
				reason = "victim immune"
			elseif not hittable(victim, heavy) then
				reason = "victim ragdolled"
			end
			if reason then
				local dashEnd = num(attacker.model, "dEnd")
				if rejectLogged[attacker.id] ~= dashEnd then
					rejectLogged[attacker.id] = dashEnd
					Sim.stats.dashRejected += 1
					log(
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
			Sim.stats.dashHits += 1
			knock(victim, direction, heavy, now, "dash " .. attacker.id, "dash")
			if SimConfig.ATTACKER_STOPS_ON_HIT then
				-- Server-only change to the attacker: the attacker's client mispredicts it.
				attacker.model:SetAttribute("dEnd", now)
				attacker.root.AssemblyLinearVelocity = -direction * SimConfig.DASH_HIT_RECOIL
			end
			break
		end
	end
end

local function serverPounceHits(now: number)
	for _, wolf in actors do
		local start = num(wolf.model, "pwStart")
		if start == 0 or now < start or now >= num(wolf.model, "pwEnd") then
			continue
		end
		if pounceHitDone[wolf.id] == start then
			continue -- one hit per pounce
		end
		local pounce = behaviorAttack(wolf, "Pounce")
		if not pounce then
			continue
		end
		local carrying = wolf.model:GetAttribute("pwCarry") == true
		local heavy = AttackCatalog.tunablesFor(pounce, carrying).HEAVY == true
		local hitRadius = tune(pounce, "HIT_RADIUS", carrying)
		local direction = wolf.model:GetAttribute("pwDir")
		local dir = if typeof(direction) == "Vector3" then direction else Vector3.zAxis
		for _, victim in actors do
			if
				victim == wolf
				or now < num(victim.model, "hitImmEnd")
				or not hittable(victim, heavy)
			then
				continue
			end
			local offset = victim.root.Position - wolf.root.Position
			if
				math.abs(offset.Y) < 6
				and Vector3.new(offset.X, 0, offset.Z).Magnitude <= hitRadius
			then
				pounceHitDone[wolf.id] = start
				knock(victim, dir, heavy, now, "pounce " .. wolf.id, monsterOf(wolf))
				break
			end
		end
	end
end

local function serverThrownHits(now: number)
	local obj = objective
	if not obj or holderId() ~= 0 then
		return
	end
	local throwerId = num(obj.part, "thrownBy")
	if throwerId == 0 then
		return
	end
	local velocity = obj.part.AssemblyLinearVelocity
	if velocity.Magnitude < SimConfig.THROWN_HIT_SPEED then
		obj.part:SetAttribute("thrownBy", 0)
		return
	end
	local heavy = num(obj.part, "thrownCharge") >= SimConfig.THROWN_HEAVY_CHARGE
	for _, victim in actors do
		if victim.id == throwerId or not hittable(victim, heavy) then
			continue
		end
		if (victim.root.Position - obj.part.Position).Magnitude <= SimConfig.THROWN_HIT_RADIUS then
			Sim.stats.throwHits += 1
			knock(victim, velocity, heavy, now, "throw " .. throwerId, "throw")
			obj.part:SetAttribute("thrownBy", 0)
			obj.part.AssemblyLinearVelocity = velocity * 0.3
			return
		end
	end
end

local function serverActorRules(actor: Actor, now: number)
	local model = actor.model
	if model:GetAttribute("spawned") ~= true then
		model:SetAttribute("spawned", true)
		actor.root.CFrame = actor.spawnCFrame
		setLimbVelocity(actor, Vector3.zero)
		return
	end

	-- TEST-ONLY hooks for server harnesses: "tHit" (1 = light, 2 = heavy) knocks this actor
	-- backwards, and "tAbility" makes it use its ability (so dummies can phase or collapse).
	local testHit = num(model, "tHit")
	if testHit > 0 then
		model:SetAttribute("tHit", 0)
		knock(actor, -actor.root.CFrame.LookVector, testHit == 2, now, "test", "test")
	end
	if num(model, "tAbility") > 0 then
		model:SetAttribute("tAbility", 0)
		if canAct(actor, now) and not abilityBusy(actor, now) then
			activateAbility(actor, now)
		end
	end
	-- TEST-ONLY: "tGrab" makes this actor (e.g. a dummy) request a grab next step.
	if num(model, "tGrab") > 0 then
		model:SetAttribute("tGrab", 0)
		table.insert(grabRequests, actor)
	end

	if actor.root.Position.Y < floorY() - SimConfig.OOB_DEPTH then
		if holderId() == actor.id then
			resetObjective()
		end
		if isRagdolled(actor) then
			endRagdoll(actor, now)
		end
		actor.root.CFrame = actor.spawnCFrame
		setLimbVelocity(actor, Vector3.zero)
		model:SetAttribute("stunEnd", now + SimConfig.OOB_STUN)
		Sim.stats.oobResets += 1
		log(string.format("out-of-bounds reset for %d", actor.id))
		return
	end

	-- Stuck safety: shortly after recovery the character must be upright and in a normal state.
	local recoveredAt = num(model, "recAt")
	if recoveredAt > 0 and now >= recoveredAt + SimConfig.STUCK_GRACE then
		model:SetAttribute("recAt", 0)
		local state = actor.humanoid:GetState()
		local upright = actor.root.CFrame.UpVector.Y > 0.5
		local normal = state == Enum.HumanoidStateType.Running
			or state == Enum.HumanoidStateType.RunningNoPhysics
			or state == Enum.HumanoidStateType.Freefall
			or state == Enum.HumanoidStateType.Landed
			or state == Enum.HumanoidStateType.Jumping
		if not (upright and normal) then
			uprightAt(actor, actor.root.Position + UP * 3)
			setLimbVelocity(actor, Vector3.zero)
			actor.humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
			Sim.stats.stuckRecoveries += 1
			log(
				string.format(
					"stuck recovery for %d (state=%s upright=%s)",
					actor.id,
					state.Name,
					tostring(upright)
				)
			)
		end
	end

	if actor.moving and canAct(actor, now) then
		actor.humanoid:Move(Vector3.new(if math.sin(now * 1.2) >= 0 then 1 else -1, 0, 0))
	end
end

-- Server-only: when the pumpkin last became loose (nil while it's held).
local looseSince: number? = nil

local function serverObjectiveRules(now: number)
	local obj = objective
	if not obj then
		return
	end
	if holderId() ~= 0 then
		looseSince = nil
		return
	end
	if obj.part.Position.Y < floorY() - SimConfig.OOB_DEPTH then
		resetObjective()
		looseSince = now
		Sim.stats.objectiveResets += 1
		log("objective out of bounds, reset")
		return
	end
	-- Stranded-pumpkin safety net: a pumpkin can come to rest somewhere nobody can reach
	-- (verified: on top of a 12-stud wall it stayed forever). A loose, untouched pumpkin that
	-- isn't already at home respawns there after LOOSE_RESPAWN_TIME.
	looseSince = looseSince or now
	if now - looseSince >= SimConfig.LOOSE_RESPAWN_TIME then
		looseSince = now
		if (obj.part.Position - obj.home.Position).Magnitude > 3 then
			resetObjective()
			Sim.stats.objectiveResets += 1
			log(
				string.format(
					"objective loose for %ds, respawned at home",
					SimConfig.LOOSE_RESPAWN_TIME
				)
			)
		end
	end
end

local function burst(carrier: Actor, now: number)
	local obj = objective
	if not obj then
		return
	end
	local mode = Sim.mode
	-- A burst clears the carrier's fuse record, so it can't be restored by a quick re-grab.
	LitFuse.burst(mode.fuse)
	detachObjective()
	local back = -flatUnit(carrier.root.CFrame.LookVector, Vector3.zAxis)
	obj.part.CFrame = CFrame.new(carrier.root.Position + SimConfig.CARRY_OFFSET)
	obj.part.AssemblyLinearVelocity = UP * SimConfig.BURST_POP_UP + back * SimConfig.BURST_POP_BACK
	obj.part:SetAttribute("noGrab", now + SimConfig.BURST_NO_GRAB)
	obj.part:SetAttribute("burstAt", now)
	carrier.model:SetAttribute("lockEnd", now + SimConfig.BURST_LOCKOUT)
	knock(carrier, back, SimConfig.BURST_HEAVY, now, "burst", "burst")
	Sim.stats.bursts += 1
	log(string.format("BURST on %d (score kept: %.1f)", carrier.id, mode.scores[carrier.id] or 0))
end

-- Possession scoring and the Lit Fuse (server-only).
local function serverModeRules(now: number, deltaTime: number)
	local mode = Sim.mode
	local fuse = mode.fuse
	local holder = holderId()
	if holder ~= fuse.holder then
		local previous = fuse.holder
		local record = fuse.records[holder]
		local change = LitFuse.setHolder(fuse, holder, now, SimConfig)
		if previous ~= 0 then
			log(
				string.format(
					"fuse: %d released, heat %.2fs saved",
					previous,
					fuse.records[previous].heat
				)
			)
		end
		if holder ~= 0 then
			if change == "restored" and record then
				log(
					string.format(
						"fuse: %d re-grabbed after %.2fs, heat restored to %.2fs",
						holder,
						now - record.releasedAt,
						record.heat
					)
				)
			else
				log(string.format("fuse: %d starts a fresh fuse", holder))
			end
			LitFuse.prune(fuse, now, SimConfig)
			local gainer = actors[holder]
			if gainer then
				local stats = Sim.monsterStats[monsterOf(gainer)]
				stats.gains += 1
				local abilityAt = lastAbilityAt[holder]
				if abilityAt and now - abilityAt <= SimConfig.CONTRIBUTION_WINDOW then
					stats.assisted += 1
				end
			end
		end
	end

	if holder == 0 then
		return
	end
	local carrier = actors[holder]
	if not carrier then
		return
	end
	local glide = if isPhased(carrier, now) then behaviorAttack(carrier, "PhaseGlide") else nil
	local rate = if glide then tune(glide, "HEAT_MULT") else 1
	mode.scores[holder] = (mode.scores[holder] or 0) + deltaTime
	Sim.monsterStats[monsterOf(carrier)].held += deltaTime
	if not mode.targetLogged and mode.scores[holder] >= SimConfig.SCORE_TARGET then
		mode.targetLogged = true
		log(string.format("SCORE TARGET reached by %d (%s)", holder, monsterOf(carrier)))
	end
	if LitFuse.advance(fuse, deltaTime, rate, SimConfig) then
		burst(carrier, now)
	end
end

local function serverRoundReset(now: number)
	for _, actor in actors do
		local key = actor.resetKey
		if key and key:GetState() == true and now >= num(actor.model, "resetCd") then
			actor.model:SetAttribute("resetCd", now + 1)
			local mode = Sim.mode
			table.clear(mode.scores)
			LitFuse.reset(mode.fuse)
			mode.targetLogged = false
			resetObjective()
			log(string.format("ROUND RESET by %d", actor.id))
			return
		end
	end
end

-- A ball rolling on a smooth floor gets almost no friction in Roblox, so a loose pumpkin kept
-- rolling at constant speed until it left the arena. Damp a loose pumpkin while it's on the
-- ground. This runs on both sides, so the predicted pumpkin stays in agreement with the server.
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude

local function dampLooseObjective(deltaTime: number)
	local obj = objective
	if not obj or holderId() ~= 0 then
		return
	end
	local reach = obj.part.Size.Y / 2 + 0.4
	if not workspace:Raycast(obj.part.Position, Vector3.new(0, -reach, 0), groundParams) then
		return -- airborne: throws and gusts fly normally
	end
	local keep = math.max(0, 1 - SimConfig.PUMPKIN_GROUND_DAMPING * deltaTime)
	local velocity = obj.part.AssemblyLinearVelocity
	obj.part.AssemblyLinearVelocity = Vector3.new(velocity.X * keep, velocity.Y, velocity.Z * keep)
	obj.part.AssemblyAngularVelocity *= keep
end

local function step(deltaTime: number)
	local now = time()
	for _, actor in actors do
		if not isServer and actor.player ~= localPlayer then
			continue
		end
		maintainState(actor, now)
		monsterInput(actor, now)
		if canAct(actor, now) and not abilityBusy(actor, now) then
			dashInput(actor, now)
		end
		abilityInput(actor, now)
		grabInput(actor, now)
		applyDash(actor, now)
		applyAbilities(actor, now)
	end
	resolveGrabs(now)
	dampLooseObjective(deltaTime)
	if isServer then
		for _, actor in actors do
			serverActorRules(actor, now)
		end
		serverDashHits(now)
		serverPounceHits(now)
		serverThrownHits(now)
		serverObjectiveRules(now)
		serverModeRules(now, deltaTime)
		serverRoundReset(now)
	end
end

-- Actor tracking (outside the simulation) -----------------------------------------------------

local function buildActor(model: Model): Actor?
	local id = model:GetAttribute("aid")
	if typeof(id) ~= "number" then
		return nil
	end
	local root = model:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	local humanoid = model:WaitForChild("Humanoid", 10) :: Humanoid?
	if not root or not humanoid then
		return nil
	end
	local carryAttachment = root:WaitForChild("SpikeCarry", 10) :: Attachment?
	if not carryAttachment then
		return nil
	end

	local joints: { AnimationConstraint } = {}
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("AnimationConstraint") and descendant.Name ~= "Root" then
			table.insert(joints, descendant)
		end
	end
	local limbs: { BasePart } = {}
	local limbCollide: { [BasePart]: boolean } = {}
	for _, child in model:GetChildren() do
		-- Spike branch: skin parts parented to the character are cosmetic, never ragdoll limbs.
		if child:IsA("BasePart") and child ~= root and child:GetAttribute("cosmetic") ~= true then
			table.insert(limbs, child)
			limbCollide[child] = child.CanCollide
		end
	end

	local player = Players:GetPlayerFromCharacter(model)
	local dash, heavyDash, grab, ability, resetKey = nil, nil, nil, nil, nil
	local monsterKeys: { InputAction } = {}
	if player then
		local context = player:WaitForChild("SpikeInput", 10)
		if context then
			dash = context:WaitForChild("Dash", 10) :: InputAction?
			heavyDash = context:WaitForChild("HeavyDash", 10) :: InputAction?
			grab = context:WaitForChild("Grab", 10) :: InputAction?
			ability = context:WaitForChild("Ability", 10) :: InputAction?
			resetKey = context:WaitForChild("DebugReset", 10) :: InputAction?
			for index in SimConfig.MONSTERS do
				local key = context:WaitForChild("Monster" .. index, 10) :: InputAction?
				if key then
					table.insert(monsterKeys, key)
				end
			end
		end
	end

	return {
		id = id,
		model = model,
		root = root,
		humanoid = humanoid,
		player = player,
		dash = dash,
		heavyDash = heavyDash,
		grab = grab,
		ability = ability,
		monsterKeys = monsterKeys,
		resetKey = resetKey,
		joints = joints,
		limbs = limbs,
		limbCollide = limbCollide,
		carryAttachment = carryAttachment,
		spawnCFrame = spawnFor(id),
		moving = model:GetAttribute("moving") == true,
	}
end

local function trackActors()
	local function onAdded(instance: Instance)
		if not instance:IsA("Model") then
			return
		end
		task.spawn(function()
			local actor = buildActor(instance)
			if actor and instance.Parent then
				actors[actor.id] = actor
				log(
					string.format(
						"actor %d registered as %s (%d joints, %d limbs)",
						actor.id,
						monsterOf(actor),
						#actor.joints,
						#actor.limbs
					)
				)
			end
		end)
	end
	local function onRemoved(instance: Instance)
		for id, actor in actors do
			if actor.model == instance then
				actors[id] = nil
			end
		end
	end
	CollectionService:GetInstanceAddedSignal(ACTOR_TAG):Connect(onAdded)
	CollectionService:GetInstanceRemovedSignal(ACTOR_TAG):Connect(onRemoved)
	for _, instance in CollectionService:GetTagged(ACTOR_TAG) do
		onAdded(instance)
	end
end

local function trackObjective()
	local function onAdded(instance: Instance)
		if not instance:IsA("BasePart") then
			return
		end
		task.spawn(function()
			local carry = instance:WaitForChild("Carry", 10) :: RigidConstraint?
			if carry then
				objective = { part = instance, carry = carry, home = CFrame.new(instance.Position) }
				groundParams.FilterDescendantsInstances = { instance }
				if not isServer and SimConfig.FORCE_OBJECTIVE_PREDICTION then
					-- Automatic prediction doesn't reliably include the objective, so a predicted
					-- grab gets overwritten by older server snapshots. Force it on.
					RunService:SetPredictionMode(instance, Enum.PredictionMode.On)
				end
			end
		end)
	end
	CollectionService:GetInstanceAddedSignal(OBJECTIVE_TAG):Connect(onAdded)
	for _, instance in CollectionService:GetTagged(OBJECTIVE_TAG) do
		onAdded(instance)
	end
end

function Sim.init()
	trackActors()
	trackObjective()
	RunService:BindToSimulation(step, SimConfig.SIM_FREQUENCY)
end

function Sim.getObjective(): Objective?
	return objective
end

function Sim.getActors(): { [number]: Actor }
	return actors
end

function Sim.getActorByModel(model: Model): Actor?
	for _, actor in actors do
		if actor.model == model then
			return actor
		end
	end
	return nil
end

Sim.ACTOR_TAG = ACTOR_TAG
Sim.OBJECTIVE_TAG = OBJECTIVE_TAG
Sim.RAGDOLL_GROUP = RAGDOLL_GROUP
Sim.CHARACTER_GROUP = CHARACTER_GROUP
Sim.spawnFor = spawnFor
Sim.monsterOf = monsterOf

return Sim
