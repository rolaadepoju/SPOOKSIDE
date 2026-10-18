--!strict
-- Shared stand-in bodies for the launch-kit ability specs (Static Slam, Crow Scatter, Stone Drop,
-- Sludge Slide). Each body is driven by the production per-actor step
-- (Gameplay/Simulation.stepActor, what the server runs for every actor each 1/60 s) plus the
-- server pass (Attacks.serverStep), on the server path.
--
-- Bodies do not move on their own unless `physics` is on: then a small stand-in for the engine
-- runs after each step on the velocity the simulation wrote. It first applies the Humanoid's own
-- drive (MoveDirection x WalkSpeed, horizontal) unless the step wrote a horizontal velocity, then
-- integrates at 60 Hz with the engine's gravity, over a flat floor at Y = 0 (root height), and
-- reports FloorMaterial like the Humanoid. Studio verifies the feel; every rule here reads
-- attributes, positions, velocity and time.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Gameplay = Shared.Gameplay
local Actor = require(Gameplay.Actor)
local Attacks = require(Gameplay.Attacks)
local Config = require(Gameplay.Config)
local Context = require(Gameplay.Context)
local Objective = require(Gameplay.Objective)
local Simulation = require(Gameplay.Simulation)
local Types = require(Gameplay.Types)

local AbilityBodies = {}

AbilityBodies.DT = 1 / 60
local DT = AbilityBodies.DT
local GRAVITY = 196.2

local function attributes(): { [string]: any }
	local values: { [string]: any } = {}
	return {
		GetAttribute = function(_self, name: string): any
			return values[name]
		end,
		SetAttribute = function(_self, name: string, value: any)
			values[name] = value
		end,
	}
end

export type Body = {
	actor: Types.Actor,
	model: any,
	held: { [string]: boolean },
	physics: boolean,
	grounded: boolean,
	peakY: number,
}

-- A body of `monster` at `position`, facing +X (the camera-less aim fallback aims along +X).
function AbilityBodies.body(monster: string, id: number, position: Vector3, physics: boolean?): Body
	local held: { [string]: boolean } = {}
	local function action(name: string): any
		return {
			GetState = function(_self): boolean
				return held[name] == true
			end,
		}
	end
	local model = attributes()
	model:SetAttribute("mon", monster)
	model:SetAttribute("aid", id)
	local root = {
		Position = position,
		AssemblyLinearVelocity = Vector3.zero,
		CFrame = CFrame.lookAt(position, position + Vector3.new(1, 0, 0)),
	}
	local actor = {
		id = id,
		model = model,
		root = root,
		humanoid = {
			WalkSpeed = Config.WALK_SPEED,
			MoveDirection = Vector3.zero,
			FloorMaterial = "Material.Plastic",
			GetState = function(_self): string
				return "Enum.HumanoidStateType.Running"
			end,
			ChangeState = function(_self, _next: string) end,
		},
		player = nil,
		dash = action("Dash"),
		heavyDash = nil,
		grab = action("Grab"),
		ability = action("Ability"),
		monsterKeys = {},
		resetKey = nil,
		joints = {},
		limbs = {},
		limbCollide = {},
		carryAttachment = {},
		spawnCFrame = CFrame.new(),
		moving = false,
	}
	return {
		actor = (actor :: any) :: Types.Actor,
		model = model,
		held = held,
		physics = physics == true,
		grounded = true,
		peakY = position.Y,
	}
end

function AbilityBodies.num(b: Body, name: string): number
	return Actor.num(b.model, name)
end

-- A loose (holder 0) or held pumpkin at `position`.
function AbilityBodies.pumpkin(holder: number, position: Vector3?): any
	local part = attributes()
	part.Position = position or Vector3.zero
	part.CanCollide = true
	part.AssemblyLinearVelocity = Vector3.zero
	part.AssemblyAngularVelocity = Vector3.zero
	part.CFrame = CFrame.new()
	part:SetAttribute("holder", holder)
	return { part = part, carry = { Attachment1 = nil }, home = CFrame.new() }
end

-- Runs `fn` in a world with these bodies as the actors and `objective` as the pumpkin; always
-- restores the previous world.
function AbilityBodies.withWorld(bodies: { Body }, objective: any?, fn: () -> ())
	local world, previous, actors = Context.world, Context.objective, Context.actors
	-- Server bookkeeping the hits write: swapped out and restored, so no spec sees another's hits.
	local hitBy, hitKind, abilityAt = Context.lastHitBy, Context.lastHitKind, Context.lastAbilityAt
	local stats = table.clone(Context.stats)
	Context.lastHitBy, Context.lastHitKind, Context.lastAbilityAt = {}, {}, {}
	Context.world = {
		floorY = -10,
		oobDepth = 50,
		inputContext = "GameplayInput",
		spawnFor = function()
			return CFrame.new()
		end,
	} :: any
	Context.objective = objective
	Context.actors = {}
	for _, b in bodies do
		Context.actors[b.actor.id] = b.actor
	end
	local ok, err = pcall(fn)
	Context.world, Context.objective, Context.actors = world, previous, actors
	Context.lastHitBy, Context.lastHitKind, Context.lastAbilityAt = hitBy, hitKind, abilityAt
	for key, value in stats do
		Context.stats[key] = value
	end
	if not ok then
		error(err, 0)
	end
end

local function preDrive(b: Body)
	local root = b.actor.root
	local humanoid = b.actor.humanoid
	local move = humanoid.MoveDirection * humanoid.WalkSpeed
	root.AssemblyLinearVelocity = Vector3.new(move.X, root.AssemblyLinearVelocity.Y, move.Z)
end

local function integrate(b: Body)
	local root = b.actor.root
	local v = root.AssemblyLinearVelocity
	local p = root.Position
	local y = p.Y + v.Y * DT - GRAVITY * DT * DT / 2
	local vy = v.Y - GRAVITY * DT
	if y <= 0 then
		y = 0
		vy = 0
		b.grounded = true
	else
		b.grounded = false
	end
	root.Position = Vector3.new(p.X + v.X * DT, y, p.Z + v.Z * DT)
	root.AssemblyLinearVelocity = Vector3.new(v.X, vy, v.Z)
	b.actor.humanoid.FloorMaterial = if b.grounded then "Material.Plastic" else "Material.Air"
	b.peakY = math.max(b.peakY, y)
end

-- One simulation step of every body at `t`, the server pass, then the stand-in physics.
function AbilityBodies.tick(bodies: { Body }, t: number)
	for _, b in bodies do
		if b.physics then
			preDrive(b)
		end
	end
	for _, b in bodies do
		Simulation.stepActor(b.actor, t)
	end
	Objective.resolveGrabs(t)
	Attacks.serverStep(t)
	for _, b in bodies do
		if b.physics then
			integrate(b)
		end
	end
end

-- Runs steps from `from` while t < `to`; returns the time of the next step.
function AbilityBodies.run(bodies: { Body }, from: number, to: number): number
	local t = from
	while t < to - 1e-9 do
		AbilityBodies.tick(bodies, t)
		t += DT
	end
	return t
end

-- Presses and releases the Monster Attack over two steps; returns the time of the next step.
function AbilityBodies.press(bodies: { Body }, b: Body, t: number): number
	b.held.Ability = true
	AbilityBodies.tick(bodies, t)
	b.held.Ability = false
	AbilityBodies.tick(bodies, t + DT)
	return t + 2 * DT
end

function AbilityBodies.at(x: number, y: number?, z: number?): Vector3
	return Vector3.new(x, y or 0, z or 0)
end

return AbilityBodies
