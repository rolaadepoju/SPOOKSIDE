--!strict
-- Sludge Slide (behavior "SludgeSlide", the Slime; docs/design/LAUNCH_ROSTER_KIT_MATRIX.md section
-- 3.6, LAUNCH-LOCKED 2026-10-18): a fast, low, steerable slide that leaves a sticky trail and a
-- clumsy recovery. It hits nobody and pushes nobody.
--
--   slide     no windup: the tick that accepts the press starts it. SPEED studs/s for DURATION
--             seconds (about 27 studs) from the move direction (else the camera aim). The stick
--             steers it, turning at most TURN_RATE degrees per second, so the path is a gentle
--             curve, never a dodge. Grab/Throw is deferred (Actor.grabLocked) and Dash is locked
--             (Actor.bodyBusy). No dodge frames: the Slime is hit normally throughout, and any
--             hit (a stun, hit-stop or ragdoll) ends the slide at once.
--   trail     a puddle every PUDDLE_INTERVAL seconds at the Slime's root (the first on the press
--             tick), each live for PUDDLE_LIFE seconds, PUDDLE_RADIUS studs across. Every monster
--             standing in one whose own attack is not Sludge Slide walks at x PUDDLE_MULT
--             (Modifiers.walkSpeed, both sides, from these attributes).
--   wobble    RECOVERY seconds after the slide at x RECOVERY_MULT walk speed, still busy (no
--             Dash, no attack): the carrier's risk window.
--   carrier   `normal`: a carrier can slide (the pumpkin stays), but it ends in the wobble.
--
-- State is model attributes written only in the simulation step:
--   slAt   the slide's start                 slEnd  the slide's end (busy until)
--   slDir  the current direction (Vector3)   slRec  the wobble's end
--   slN    puddles dropped so far            slP1..slP<n> puddle centres (Vector3); puddle i was
--                                            dropped at slAt + (i - 1) x PUDDLE_INTERVAL

local Gameplay = script.Parent.Parent
local AttackCatalog = require(Gameplay.Parent.Catalog.AttackCatalog)
local Actor = require(Gameplay.Actor)
local Types = require(Gameplay.Types)

type Actor = Types.Actor
type AttackDef = AttackCatalog.AttackDef

local num = Actor.num
local tune = Actor.tune

-- The most puddles one slide can leave (attribute slots slP1..slP8; the catalog spec checks it).
local MAX_PUDDLES = 8

local SludgeSlide = {}

SludgeSlide.MAX_PUDDLES = MAX_PUDDLES

-- Puddles one slide leaves: one on the press tick, then one every PUDDLE_INTERVAL.
function SludgeSlide.puddleCount(def: AttackDef): number
	return math.floor(tune(def, "DURATION") / tune(def, "PUDDLE_INTERVAL") + 1e-6) + 1
end

-- Pure: turns the flat unit `current` toward the flat unit `wanted` by at most `maxDegrees`.
function SludgeSlide.steer(current: Vector3, wanted: Vector3, maxDegrees: number): Vector3
	local cross = current.X * wanted.Z - current.Z * wanted.X
	local dot = math.clamp(current.X * wanted.X + current.Z * wanted.Z, -1, 1)
	local angle = math.acos(dot)
	local limit = math.rad(maxDegrees)
	if angle <= limit then
		return wanted
	end
	-- Rotate `current` by `limit` toward `wanted` (positive `cross`: +X toward +Z).
	local turn = if cross >= 0 then limit else -limit
	local c, s = math.cos(turn), math.sin(turn)
	return Vector3.new(current.X * c - current.Z * s, 0, current.X * s + current.Z * c)
end

local function vector(model: Instance, name: string): Vector3?
	-- Written by this module in the same simulation (never a client value); the cast keeps the
	-- headless specs' table-backed vectors working.
	return (model:GetAttribute(name) :: any) :: Vector3?
end

local function dropPuddle(actor: Actor, index: number)
	local model = actor.model
	model:SetAttribute("slP" .. index, actor.root.Position)
	model:SetAttribute("slN", index)
end

function SludgeSlide.activate(actor: Actor, now: number, def: AttackDef, _carrying: boolean)
	local model = actor.model
	local duration = tune(def, "DURATION")
	model:SetAttribute(
		"slDir",
		Actor.flatUnit(actor.humanoid.MoveDirection, Actor.aimDirection(actor))
	)
	model:SetAttribute("slAt", now)
	model:SetAttribute("slEnd", now + duration)
	model:SetAttribute("slRec", now + duration + tune(def, "RECOVERY"))
	model:SetAttribute("slN", 0)
	dropPuddle(actor, 1)
end

-- Movement every step while the slide runs.
function SludgeSlide.apply(actor: Actor, now: number)
	local model = actor.model
	local endAt = num(model, "slEnd")
	if now >= endAt then
		return
	end
	local def = Actor.behaviorAttack(actor, "SludgeSlide")
	if not def then
		model:SetAttribute("slEnd", 0) -- the attack changed under a slide; end it
		model:SetAttribute("slRec", 0)
		return
	end
	if not Actor.canAct(actor, now) then
		-- A hit ends the slide where it is; the wobble still follows.
		model:SetAttribute("slEnd", now)
		model:SetAttribute("slRec", now + tune(def, "RECOVERY"))
		return
	end
	-- Trail: the puddles due by now (one per PUDDLE_INTERVAL since the start).
	local startAt = num(model, "slAt")
	local due = math.min(
		math.floor((now - startAt) / tune(def, "PUDDLE_INTERVAL") + 1e-6) + 1,
		SludgeSlide.puddleCount(def),
		MAX_PUDDLES
	)
	for index = num(model, "slN") + 1, due do
		dropPuddle(actor, index)
	end
	-- Steering: toward the stick, capped at TURN_RATE degrees per second.
	local dir = vector(model, "slDir") or Vector3.zAxis
	local stick = actor.humanoid.MoveDirection
	if Vector3.new(stick.X, 0, stick.Z).Magnitude > 1e-3 then
		local wanted = Actor.flatUnit(stick, dir)
		local stepTurn = tune(def, "TURN_RATE") * (1 / 60)
		dir = SludgeSlide.steer(dir, wanted, stepTurn)
		model:SetAttribute("slDir", dir)
	end
	local speed = tune(def, "SPEED")
	local current = actor.root.AssemblyLinearVelocity
	actor.root.AssemblyLinearVelocity = Vector3.new(dir.X * speed, current.Y, dir.Z * speed)
end

return table.freeze(SludgeSlide)
