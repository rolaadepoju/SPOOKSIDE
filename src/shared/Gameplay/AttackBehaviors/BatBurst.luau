--!strict
-- Bat Burst (behavior "BatBurst", the Vampire; docs/art/vampire/vampire-design.md section 12):
-- a SHORT, SHARP, COMMITTED directional burst plus an optional short cut. It is the opposite shape
-- of Phase Glide (a long, steerable, safe glide): strong immediate displacement at the instant of
-- the press, little distance afterwards, never an escape line.
--
--   hop 1     HOP1_SPEED x HOP1_DURATION (about 13 studs) along a direction LOCKED at the press
--             (move vector, else camera aim). No wind-up: the tick that accepts the press starts it.
--   hop 2     a second press inside REHOP_WINDOW after hop 1 ends fires a short cut, HOP2_SPEED x
--             HOP2_DURATION (about 6 studs), in a freshly chosen direction (locked the same way).
--   dodge     light hits are ignored for the whole hop (hop 1 plus HOP1_IMMUNE_GRACE, hop 2 exactly
--             its length). HEAVY hits and pumpkin throws still land (Knockback.decideTier).
--   cooldown  COOLDOWN starts when the last hop ends, or when the re-hop window lapses unused
--             (Attacks reads `cooldownLead` for the worst case; hop 2 then shortens it).
--   carrier   `normal`: allowed while carrying, the fuse is untouched and a carried pumpkin is
--             never dropped. Grab/Throw is deferred while a hop is in progress (Objective.grabInput
--             reads `Actor.hopLocked`), so a throw cannot be released mid-hop.
--   social    Bat Burst moves only its own user: it never hits, pushes, drops or targets anyone, so
--             nothing a player does with it can affect a body that is not the user's own.
--
-- Authority: the server fixes the direction, speed and times from the catalog tunables on its own
-- tick (a client only supplies "Attack pressed" plus its aim, like every attack); the predicting
-- client runs the same code. State is model attributes written only in the simulation step:
--   bbHop   0 none, 1 or 2: the latest hop        bbHopAt  simulation time the latest hop began
--   bbEnd   the moving hop's end (busy until)      bbImm    light-hit immunity end
--   bbDir   the locked direction (Vector3)         bbSpeed  the latest hop's speed
--   bbWin   the re-hop window's end (0 when none)  The presentation reads bbHop/bbHopAt/bbWin.

local Gameplay = script.Parent.Parent
local AttackCatalog = require(Gameplay.Parent.Catalog.AttackCatalog)
local Actor = require(Gameplay.Actor)
local Context = require(Gameplay.Context)
local Types = require(Gameplay.Types)

type Actor = Types.Actor
type AttackDef = AttackCatalog.AttackDef

local num = Actor.num
local tune = Actor.tune

local BatBurst = {}

-- One simulation step (Config.SIM_FREQUENCY is Hz60).
local SIM_STEP = 1 / 60

-- Straight-line reach of a hop in studs (speed x duration): the server's clamp for both hops.
function BatBurst.reach(def: AttackDef, hop: number): number
	if hop == 2 then
		return tune(def, "HOP2_SPEED") * tune(def, "HOP2_DURATION")
	end
	return tune(def, "HOP1_SPEED") * tune(def, "HOP1_DURATION")
end

-- Seconds Attacks adds to COOLDOWN on the first press: the hop plus the whole re-hop window, the
-- worst case (the cooldown starts when the window lapses unused).
function BatBurst.cooldownLead(def: AttackDef): number
	return tune(def, "HOP1_DURATION") + tune(def, "REHOP_WINDOW")
end

local function startHop(actor: Actor, now: number, def: AttackDef, hop: number)
	local model = actor.model
	local first = hop == 1
	local duration = tune(def, if first then "HOP1_DURATION" else "HOP2_DURATION")
	local speed = tune(def, if first then "HOP1_SPEED" else "HOP2_SPEED")
	-- The direction is chosen here, once: the move vector, else the camera aim. Nothing after the
	-- press can steer the hop.
	model:SetAttribute(
		"bbDir",
		Actor.flatUnit(actor.humanoid.MoveDirection, Actor.aimDirection(actor))
	)
	model:SetAttribute("bbSpeed", speed)
	model:SetAttribute("bbHop", hop)
	model:SetAttribute("bbHopAt", now)
	model:SetAttribute("bbEnd", now + duration)
	model:SetAttribute(
		"bbImm",
		now + duration + (if first then tune(def, "HOP1_IMMUNE_GRACE") else 0)
	)
	model:SetAttribute("bbWin", if first then now + duration + tune(def, "REHOP_WINDOW") else 0)
end

function BatBurst.activate(actor: Actor, now: number, def: AttackDef, _carrying: boolean)
	startHop(actor, now, def, 1)
end

-- A second press (Attacks.input, before the cooldown gate): fires hop 2 when hop 1 has ended and
-- the re-hop window is still open. Returns true when it took the press.
function BatBurst.followUp(actor: Actor, now: number, def: AttackDef): boolean
	local model = actor.model
	if num(model, "bbHop") ~= 1 or now < num(model, "bbEnd") or now >= num(model, "bbWin") then
		return false
	end
	startHop(actor, now, def, 2)
	-- The cooldown starts now that the last hop ends.
	model:SetAttribute("abCd", now + tune(def, "HOP2_DURATION") + tune(def, "COOLDOWN"))
	if Context.isServer then
		Context.log(string.format("ability vampire hop 2 by %d", actor.id))
	end
	Context.clientLog("ability vampire hop 2")
	return true
end

-- Movement every step while a hop is in progress: the locked direction at the hop's speed.
function BatBurst.apply(actor: Actor, now: number)
	local model = actor.model
	if now >= num(model, "bbEnd") then
		return
	end
	-- Written by startHop in this same simulation (never a client value); the cast keeps the
	-- headless specs' table-backed vectors working.
	local dir = ((model:GetAttribute("bbDir") :: any) :: Vector3?) or Vector3.zAxis
	-- The final step is shortened to what is left of the hop, so the displacement is exactly
	-- speed x duration whatever phase the press fell on in the 60 Hz step.
	local speed = num(model, "bbSpeed") * math.min(1, (num(model, "bbEnd") - now) / SIM_STEP)
	local current = actor.root.AssemblyLinearVelocity
	actor.root.AssemblyLinearVelocity = Vector3.new(dir.X * speed, current.Y, dir.Z * speed)
end

return table.freeze(BatBurst)
