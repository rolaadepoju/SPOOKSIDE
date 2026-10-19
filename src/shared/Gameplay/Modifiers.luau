--!strict
-- Movement, Dash and grab-range modifiers that attacks put on bodies, read every step on BOTH
-- sides (the server for every actor, the predicting client for its own). Nothing here writes
-- state: each rule reads model attributes that an attack behavior wrote inside the simulation step,
-- on the affected body itself (a Tangle Wrap, a Static Slam windup, a Sludge Slide wobble, a Stone
-- Drop flight) or on the CASTER for a ground field (a Crow Scatter zone, Sludge Slide puddles), so
-- a victim's own client predicts the same slow the server applies. Behaviors own the attributes;
-- this module is the one place that turns them into numbers, so Movement and Objective never
-- require a behavior.
--
-- Stacking: slows never stack. The walk speed is WALK_SPEED times the STRONGEST multiplier that
-- applies (the minimum), so several Mummies, crows and puddles cannot lock a player down.
--
-- Field attributes (written by the caster's behavior):
--   Crow Scatter  csPos zone centre (Vector3)  csStart zone live from  csEnd zone end
--   Sludge Slide  slAt slide start  slN puddles dropped  slP1..slP<n> puddle centres (Vector3);
--                 puddle i was dropped at slAt + (i - 1) x PUDDLE_INTERVAL
-- Immunity is by behavior, never by monster name: a body whose own attack is Crow Scatter ignores
-- crow zones, a body whose own attack is Sludge Slide ignores puddles.

local Actor = require(script.Parent.Actor)
local Config = require(script.Parent.Config)
local Context = require(script.Parent.Context)
local Types = require(script.Parent.Types)

type Actor = Types.Actor

local num = Actor.num
local tune = Actor.tune

local Modifiers = {}

-- Horizontal distance within `radius` and vertical offset under `reachUp`.
local function inside(offset: Vector3, radius: number, reachUp: number): boolean
	return math.abs(offset.Y) < reachUp and Vector3.new(offset.X, 0, offset.Z).Magnitude <= radius
end
Modifiers.inside = inside

local function vector(model: Instance, name: string): Vector3?
	-- Written by a behavior in the same simulation (never a client value); the cast keeps the
	-- headless specs' table-backed vectors working.
	local value = model:GetAttribute(name) :: any
	return if value ~= nil and typeof(value) ~= "number" then value :: Vector3 else nil
end

-- The Crow Scatter zone (its caster) that covers `position` at `now`, or nil. `forActor`: a zone
-- never affects its caster's teammates (team modes; friendly area effects are off).
function Modifiers.crowZoneAt(position: Vector3, now: number, forActor: Actor?): Actor?
	for _, caster in Context.actors do
		if forActor and Context.friendly(caster.id, forActor.id) then
			continue
		end
		local model = caster.model
		if now >= num(model, "csEnd") or now < num(model, "csStart") then
			continue
		end
		local def = Actor.behaviorAttack(caster, "CrowScatter")
		local centre = vector(model, "csPos")
		if
			def
			and centre
			and inside(position - centre, tune(def, "RADIUS"), tune(def, "REACH_UP"))
		then
			return caster
		end
	end
	return nil
end

-- A live Sludge Slide puddle (its Slime) under `position` at `now`, or nil (never a teammate's
-- puddle for `forActor`).
function Modifiers.puddleAt(position: Vector3, now: number, forActor: Actor?): Actor?
	for _, slime in Context.actors do
		if forActor and Context.friendly(slime.id, forActor.id) then
			continue
		end
		local model = slime.model
		local count = num(model, "slN")
		if count <= 0 then
			continue
		end
		local def = Actor.behaviorAttack(slime, "SludgeSlide")
		if not def then
			continue
		end
		local startAt = num(model, "slAt")
		local interval = tune(def, "PUDDLE_INTERVAL")
		local life = tune(def, "PUDDLE_LIFE")
		local radius = tune(def, "PUDDLE_RADIUS")
		local reachUp = tune(def, "REACH_UP")
		for i = 1, count do
			local dropped = startAt + (i - 1) * interval
			if now < dropped or now >= dropped + life then
				continue
			end
			local centre = vector(model, "slP" .. i)
			if centre and inside(position - centre, radius, reachUp) then
				return slime
			end
		end
	end
	return nil
end

-- Crow zones slow every body except one whose own attack places them.
local function crowSlowed(actor: Actor, now: number): boolean
	return Actor.behaviorAttack(actor, "CrowScatter") == nil
		and Modifiers.crowZoneAt(actor.root.Position, now, actor) ~= nil
end

-- The multiplier of the zone that slows this body (1 when none).
local function crowMult(actor: Actor, now: number, key: string): number
	if Actor.behaviorAttack(actor, "CrowScatter") ~= nil then
		return 1
	end
	local caster = Modifiers.crowZoneAt(actor.root.Position, now, actor)
	local def = if caster then Actor.behaviorAttack(caster, "CrowScatter") else nil
	return if def then tune(def, key) else 1
end

-- The walk speed this body gets right now (Movement.maintainState, both sides).
function Modifiers.walkSpeed(actor: Actor, now: number): number
	local model = actor.model
	-- Tangle Wrap (Actor.walkSpeedOf keeps its own clamp).
	local mult = Actor.walkSpeedOf(model, now) / Config.WALK_SPEED
	local def = Actor.attackOf(actor)
	local behavior = if def then def.behavior else nil
	if def and behavior == "StaticSlam" and num(model, "ssAt") > 0 then
		-- Static Slam windup: the brute plants and slows.
		mult = math.min(mult, tune(def, "WINDUP_SPEED_MULT"))
	elseif def and behavior == "SludgeSlide" and now < num(model, "slRec") then
		-- The wobble after a Sludge Slide.
		mult = math.min(mult, tune(def, "RECOVERY_MULT"))
	elseif def and behavior == "StoneDrop" and Modifiers.stoneDropAirborne(model, now) then
		-- Stone Drop air steering: the Humanoid's own air control at AIR_STEER studs/s.
		mult = math.min(mult, tune(def, "AIR_STEER") / Config.WALK_SPEED)
	end
	mult = math.min(mult, crowMult(actor, now, "MOVE_MULT"))
	if behavior ~= "SludgeSlide" then
		local slime = Modifiers.puddleAt(actor.root.Position, now, actor)
		local puddle = if slime then Actor.behaviorAttack(slime, "SludgeSlide") else nil
		if puddle then
			mult = math.min(mult, tune(puddle, "PUDDLE_MULT"))
		end
	end
	return Config.WALK_SPEED * math.clamp(mult, 0, 1)
end

-- The Dash speed share for this body right now (Movement.applyDash): a crow zone shortens it.
function Modifiers.dashScale(actor: Actor, now: number): number
	return math.clamp(crowMult(actor, now, "DASH_MULT"), 0.1, 1)
end

-- The grab range this body gets for a loose pumpkin at `pumpkin` (Objective, both sides): a
-- crow zone around the pumpkin cuts it to the zone's GRAB_RANGE for everyone but a Scarecrow.
function Modifiers.grabRange(actor: Actor, pumpkin: Vector3, base: number, now: number): number
	if Actor.behaviorAttack(actor, "CrowScatter") ~= nil then
		return base
	end
	local caster = Modifiers.crowZoneAt(pumpkin, now, actor)
	local def = if caster then Actor.behaviorAttack(caster, "CrowScatter") else nil
	return if def then math.min(base, tune(def, "GRAB_RANGE")) else base
end

-- True while a crow zone slows this body (presentation and specs).
Modifiers.crowSlowed = crowSlowed

-- A Stone Drop flight is in progress (from takeoff to the landing).
function Modifiers.stoneDropAirborne(model: Instance, now: number): boolean
	local takeoff = num(model, "sdAt")
	return takeoff > 0 and now >= takeoff and now < num(model, "sdEnd")
end

return table.freeze(Modifiers)
