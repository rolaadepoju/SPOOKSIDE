--!strict
-- Bat Burst (behavior "BatBurst", the Vampire; docs/art/vampire/vampire-design.md section 12):
-- the BAT-ARC VAULT. A committed leap over the ground, then an optional low cut. It is neither of
-- the other movement verbs: Dash is a flat 70 studs/s ground burst, Phase Glide a long, steerable,
-- sustained glide. The vault is a short parabolic arc (a different SHAPE: it leaves the ground).
--
--   hop 1     a parabolic vault along a direction LOCKED at the press (move vector, else camera
--             aim; nothing after the press steers it). HOP1_REACH studs forward, an apex of
--             HOP1_APEX studs, HOP1_AIRTIME seconds in the air, no wind-up (the tick that accepts
--             the press launches). Horizontal speed is constant (REACH / AIRTIME); the vertical
--             speed follows the ballistic arc (launch 4 x APEX / AIRTIME, gravity 8 x APEX /
--             AIRTIME^2), so the apex falls exactly mid-flight on level ground.
--   airborne  the Vampire PASSES OVER other bodies (Actor.passesOverBodies; characters are in a
--             non-colliding group, so a body in the path never blocks the arc) and ignores light
--             hits for exactly the airtime (nothing before the leap, nothing after the landing).
--             HEAVY hits and pumpkin throws still land (Knockback.decideTier).
--   map       the arc never passes through the map. The Humanoid's physics resolves the contact;
--             the step READS the result: a wall (horizontal speed collapsed) stops the leap and it
--             falls straight down from there, a ceiling (vertical speed collapsed while rising)
--             ends the climb and it falls on. Landing is the Humanoid reporting a floor
--             (FloorMaterial), so a slope or a step lands on the REAL ground, not at a predicted
--             height; a drop longer than the arc keeps falling (capped, no immunity past the
--             airtime).
--   settle    HOP1_SETTLE seconds after landing in which Dash and Grab/Throw are locked (the
--             commitment cost). No push, no damage, walking is free.
--   hop 2     a second press from the landing until REHOP_WINDOW later fires a low cut,
--             HOP2_SPEED x HOP2_DURATION (about 6 studs), in a freshly chosen direction; light
--             hits are ignored for exactly the cut. It ends the settle (no second lock).
--   cooldown  COOLDOWN starts when the last hop ends, or when the re-hop window lapses unused
--             (Attacks reads `cooldownLead` for the worst case; landing and hop 2 correct it).
--   carrier   `normal`: allowed while carrying, the fuse is untouched and a carried pumpkin is
--             never dropped. Grab/Throw is deferred while the body is in a hop or its settle
--             (Objective.grabInput reads `Actor.hopLocked`), so a throw cannot be released
--             mid-arc.
--   social    Bat Burst moves only its own user: it never hits, pushes, drops or targets anyone.
--
-- Authority: the server fixes the direction, the arc and the times from the catalog tunables on
-- its own tick (a client only supplies "Attack pressed" plus its aim, like every attack); the
-- predicting client runs the same code. The simulation has no separate vertical model: movement is
-- velocity written onto the Humanoid root each step and the engine integrates and collides it, so
-- the arc is the analytic velocity profile and every contact is the engine's. State is model
-- attributes written only in the simulation step:
--   bbHop   0 none, 1 or 2: the latest hop        bbHopAt  simulation time the latest hop began
--   bbEnd   the airborne/cut end (busy until)     bbImm    light-hit immunity end
--   bbDir   the locked direction (Vector3)        bbSpeed  the latest hop's horizontal speed
--   bbWin   the re-hop window's end (0 when none) bbSet    the landing settle's end (0 none)
--   bbFall  1 once a wall or ceiling ended the climb (no more vertical drive)
--   bbHold  1 once a wall stopped the leap (no more horizontal drive)
--   bbFrom  the hop's start position (Vector3): the horizontal drive closes the gap to the line
-- The presentation reads bbHop/bbHopAt/bbEnd/bbWin.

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

-- Roblox's default Workspace.Gravity. The engine pulls the root down over each step after the
-- velocity is written; the half-step below cancels that so the apex is the tuned one.
local ENGINE_GRAVITY = 196.2
-- Contact is read from the engine's result only after the leap has cleared the launch (the root
-- still carries the walking velocity and the floor on the first steps).
local CONTACT_GRACE = 0.1
-- A wall: the horizontal speed along the leap fell under this share of the commanded one. A
-- ceiling: the vertical speed fell under this share of the commanded climb.
local BLOCKED_SHARE = 0.4
-- A drop longer than the arc keeps falling, up to this many airtimes, then the hop is over.
local FALL_CAP = 2
-- The vault's horizontal drive aims at the ideal line (speed x time from the launch point) and may
-- run this much faster than nominal to catch up: between two simulation steps the engine (air
-- control, contacts) bleeds speed, which left the Studio vault at about 11 of its 12 studs.
local CATCHUP_MAX = 1.2
-- The hop-2 cut runs on the ground, where the Humanoid brakes far harder between steps (Studio:
-- 4.6 of its 6 studs with an open-loop drive), so it may catch up harder.
local CUT_CATCHUP_MAX = 1.6

-- Straight-line reach in studs: the horizontal distance of the vault (hop 1) or of the cut
-- (hop 2), the server's clamp for both.
function BatBurst.reach(def: AttackDef, hop: number): number
	if hop == 2 then
		return tune(def, "HOP2_SPEED") * tune(def, "HOP2_DURATION")
	end
	return tune(def, "HOP1_REACH")
end

-- The vault's launch speed and gravity (studs/s, studs/s^2): a parabola that peaks at APEX studs
-- at AIRTIME / 2 and returns to the launch height at AIRTIME.
function BatBurst.arc(def: AttackDef): (number, number)
	local apex = tune(def, "HOP1_APEX")
	local airtime = tune(def, "HOP1_AIRTIME")
	return 4 * apex / airtime, 8 * apex / (airtime * airtime)
end

-- Seconds Attacks adds to COOLDOWN on the first press: the airtime plus the whole re-hop window,
-- the worst case (landing and hop 2 correct it; the cooldown starts when the window lapses).
function BatBurst.cooldownLead(def: AttackDef): number
	return tune(def, "HOP1_AIRTIME") + tune(def, "REHOP_WINDOW")
end

local function startHop(actor: Actor, now: number, def: AttackDef, hop: number)
	local model = actor.model
	local first = hop == 1
	-- The direction is chosen here, once: the move vector, else the camera aim. Nothing after the
	-- press can steer the hop.
	model:SetAttribute(
		"bbDir",
		Actor.flatUnit(actor.humanoid.MoveDirection, Actor.aimDirection(actor))
	)
	model:SetAttribute("bbHop", hop)
	model:SetAttribute("bbHopAt", now)
	model:SetAttribute("bbFall", 0)
	model:SetAttribute("bbHold", 0)
	model:SetAttribute("bbSet", 0)
	model:SetAttribute("bbFrom", actor.root.Position)
	if first then
		local airtime = tune(def, "HOP1_AIRTIME")
		model:SetAttribute("bbSpeed", tune(def, "HOP1_REACH") / airtime)
		-- Busy until the landing; the scheduled end is the longest fall allowed.
		model:SetAttribute("bbEnd", now + airtime * FALL_CAP)
		model:SetAttribute("bbImm", now + airtime)
		model:SetAttribute("bbWin", 0) -- opens at the landing
	else
		local duration = tune(def, "HOP2_DURATION")
		model:SetAttribute("bbSpeed", tune(def, "HOP2_SPEED"))
		model:SetAttribute("bbEnd", now + duration)
		model:SetAttribute("bbImm", now + duration)
		model:SetAttribute("bbWin", 0)
	end
end

function BatBurst.activate(actor: Actor, now: number, def: AttackDef, _carrying: boolean)
	startHop(actor, now, def, 1)
end

-- A second press (Attacks.input, before the cooldown gate): fires hop 2 once the vault has landed
-- and the re-hop window is still open. Returns true when it took the press.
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

-- The vault ends: free to act apart from the settle, and the re-hop window opens.
local function land(model: Instance, now: number, def: AttackDef)
	model:SetAttribute("bbEnd", now)
	model:SetAttribute("bbImm", math.min(num(model, "bbImm"), now))
	model:SetAttribute("bbSet", now + tune(def, "HOP1_SETTLE"))
	model:SetAttribute("bbWin", now + tune(def, "REHOP_WINDOW"))
	-- The cooldown starts when the window lapses unused (hop 2 shortens it).
	model:SetAttribute("abCd", now + tune(def, "REHOP_WINDOW") + tune(def, "COOLDOWN"))
end

local function vault(actor: Actor, now: number, def: AttackDef, dir: Vector3)
	local model = actor.model
	local root = actor.root
	local t = now - num(model, "bbHopAt")
	local launch, gravity = BatBurst.arc(def)
	local airtime = tune(def, "HOP1_AIRTIME")
	local speed = num(model, "bbSpeed")
	-- What the step before left, after the engine resolved every contact.
	local actual = root.AssemblyLinearVelocity
	-- The commanded climb at the start of this step (before the engine's pull).
	local climb = launch - gravity * t
	local fall = num(model, "bbFall") == 1
	local hold = num(model, "bbHold") == 1

	if t >= CONTACT_GRACE then
		-- Landing is the Humanoid reporting a floor, once the leap is on its way down. Checked
		-- first: touching down also kills the horizontal speed, which is not a wall.
		if (fall or climb <= 0) and Actor.isGrounded(actor) then
			land(model, now, def)
			return
		end
		if not hold and actual.X * dir.X + actual.Z * dir.Z < speed * BLOCKED_SHARE then
			-- A wall: the leap stops here and the Vampire drops.
			hold = true
			fall = true
			model:SetAttribute("bbHold", 1)
			model:SetAttribute("bbFall", 1)
		elseif not fall and climb > 0 and actual.Y < climb * BLOCKED_SHARE then
			-- A ceiling: the climb ends and gravity takes over.
			fall = true
			model:SetAttribute("bbFall", 1)
		end
	end
	if t >= airtime * FALL_CAP then
		land(model, now, def) -- a pathological fall: hand control back
		return
	end

	local drive = speed
	local from = model:GetAttribute("bbFrom")
	if typeof(from) == "Vector3" then
		local progress = (root.Position - from):Dot(dir)
		drive = math.clamp((speed * (t + SIM_STEP) - progress) / SIM_STEP, 0, speed * CATCHUP_MAX)
	end
	local x, z = dir.X * drive, dir.Z * drive
	if hold then
		x, z = 0, 0
	end
	local y = actual.Y
	if not fall then
		-- The velocity at the middle of this step, plus the half-step the engine's own gravity
		-- will take off it: the displacement of the analytic parabola.
		y = launch - gravity * (t + SIM_STEP / 2) + ENGINE_GRAVITY * SIM_STEP / 2
	end
	root.AssemblyLinearVelocity = Vector3.new(x, y, z)
end

-- Movement every step while a hop is in progress.
function BatBurst.apply(actor: Actor, now: number)
	local model = actor.model
	if now >= num(model, "bbEnd") then
		return
	end
	local def = Actor.behaviorAttack(actor, "BatBurst")
	if not def then
		return
	end
	-- Written by startHop in this same simulation (never a client value); the cast keeps the
	-- headless specs' table-backed vectors working.
	local dir = ((model:GetAttribute("bbDir") :: any) :: Vector3?) or Vector3.zAxis
	if num(model, "bbHop") == 2 then
		-- The low cut: the locked direction at the hop's speed. The final step is shortened to what
		-- is left of the hop, so the displacement is exactly speed x duration whatever phase the
		-- press fell on in the 60 Hz step.
		local nominal = num(model, "bbSpeed")
		local speed = nominal * math.min(1, (num(model, "bbEnd") - now) / SIM_STEP)
		local from = model:GetAttribute("bbFrom")
		if typeof(from) == "Vector3" then
			-- Aim at the ideal line: speed x elapsed time, capped at the cut's full length.
			local elapsed = now - num(model, "bbHopAt")
			local length = nominal * tune(def, "HOP2_DURATION")
			local goal = math.min(nominal * (elapsed + SIM_STEP), length)
			local progress = (actor.root.Position - from):Dot(dir)
			speed = math.clamp((goal - progress) / SIM_STEP, 0, nominal * CUT_CATCHUP_MAX)
		end
		local current = actor.root.AssemblyLinearVelocity
		actor.root.AssemblyLinearVelocity = Vector3.new(dir.X * speed, current.Y, dir.Z * speed)
		return
	end
	vault(actor, now, def, dir)
end

return table.freeze(BatBurst)
