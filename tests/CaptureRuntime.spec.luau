--!strict
-- Capture the Pumpkin on the production simulation modules (Gameplay/Objective with an objective
-- set, Gameplay/CaptureRules over Modes/CaptureObjective, Knockback's friendly-fire filter). The
-- bodies are the shared stand-ins (tests/AbilityBodies): positions and attributes, no engine.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Gameplay = Shared.Gameplay
local Expect = require(script.Parent.Expect)
local AbilityBodies = require(script.Parent.AbilityBodies)

local CaptureRules = require(Gameplay.CaptureRules)
local Combat = require(Gameplay.Combat)
local Context = require(Gameplay.Context)
local Knockback = require(Gameplay.Knockback)
local Objective = require(Gameplay.Objective)

local STAND_1 = Vector3.new(-60, 0, 0) -- team 1's Hearth and pumpkin stand
local STAND_2 = Vector3.new(60, 0, 0)

local function pumpkin(owner: number, at: Vector3): any
	local obj = AbilityBodies.pumpkin(0, at)
	obj.home = CFrame.new(at)
	obj.part.CFrame = CFrame.new(at)
	obj.part:SetAttribute("owner", owner)
	obj.id = "pumpkin_team" .. owner
	obj.ownerTeam = owner
	return obj
end

-- A Capture world: bodies with teams, two pumpkins, the Capture hooks installed; restores all.
local function withCapture(
	bodies: { AbilityBodies.Body },
	teams: { [number]: number },
	fn: (p1: any, p2: any) -> ()
)
	local p1, p2 = pumpkin(1, STAND_1), pumpkin(2, STAND_2)
	for _, b in bodies do
		b.model:SetAttribute("team", teams[b.actor.id])
	end
	local hooks = table.clone(Context.hooks)
	local previous = Context.objectives
	Context.objectives = { p1, p2 }
	Context.hooks.released = CaptureRules.released
	Context.hooks.hit = CaptureRules.hit
	Context.hooks.grabbed = CaptureRules.grabbed
	Context.hooks.objectiveReset = CaptureRules.objectiveReset
	local ok, err = pcall(function()
		AbilityBodies.withWorld(bodies, p1, function()
			CaptureRules.start(nil, 2, 0)
			fn(p1, p2)
		end)
	end)
	CaptureRules.clear()
	Context.objectives = previous
	for key, value in hooks do
		(Context.hooks :: any)[key] = value
	end
	if not ok then
		error(err, 0)
	end
end

-- One server step at `t`: the bodies' per-actor pass, the grab contests, then the Capture rules.
local function tick(bodies: { AbilityBodies.Body }, t: number)
	AbilityBodies.tick(bodies, t)
	CaptureRules.step(t, AbilityBodies.DT)
end

local function grab(bodies: { AbilityBodies.Body }, b: AbilityBodies.Body, t: number): number
	b.held.Grab = true
	tick(bodies, t)
	b.held.Grab = false
	tick(bodies, t + 1 / 60)
	return t + 2 / 60
end

local function statusOf(owner: number): string
	local snapshot = CaptureRules.snapshot() :: any
	return snapshot.pumpkins[owner].status
end

return {
	["a steal, a carry home and a capture score for the team"] = function()
		local thief = AbilityBodies.body("ghost", 1, STAND_2 + Vector3.new(2, 0, 0))
		local bodies = { thief }
		withCapture(bodies, { [1] = 1 }, function(_p1, p2)
			local t = grab(bodies, thief, 1)
			Expect.equal(Objective.holderOf(p2), 1, "the thief holds team 2's pumpkin")
			Expect.equal(statusOf(2), "CARRIED")
			-- Carry it home: the Hearth circle around team 1's stand.
			thief.actor.root.Position = STAND_1 + Vector3.new(3, 0, 0)
			for i = 1, 300 do
				tick(bodies, t + i / 60)
			end
			local snapshot = CaptureRules.snapshot() :: any
			Expect.equal(snapshot.scores[1], 1, "team 1 captured")
			Expect.equal(Objective.holderOf(p2), 0, "the scored pumpkin went home")
			Expect.equal(p2.part.CFrame.Position, STAND_2, "back on its stand")
		end)
	end,

	["a team cannot grab its own pumpkin on its stand (replicated rule)"] = function()
		local guard = AbilityBodies.body("witch", 2, STAND_2 + Vector3.new(2, 0, 0))
		local bodies = { guard }
		withCapture(bodies, { [2] = 2 }, function(_p1, p2)
			tick(bodies, 0.5) -- the rules publish capHome
			Expect.equal(p2.part:GetAttribute("capHome"), true)
			grab(bodies, guard, 1)
			Expect.equal(Objective.holderOf(p2), 0, "own pumpkin at home stays put")
		end)
	end,

	["two enemy light hits fumble the carrier; a teammate's hit does nothing"] = function()
		local thief = AbilityBodies.body("ghost", 1, STAND_2 + Vector3.new(2, 0, 0))
		local mate = AbilityBodies.body("werewolf", 3, STAND_2 + Vector3.new(4, 0, 0))
		local defender = AbilityBodies.body("witch", 2, STAND_2 + Vector3.new(-4, 0, 0))
		local bodies = { thief, mate, defender }
		withCapture(bodies, { [1] = 1, [3] = 1, [2] = 2 }, function(_p1, p2)
			local t = grab(bodies, thief, 1)
			Expect.equal(Objective.holderOf(p2), 1)
			t += 2 -- past pickup protection
			Knockback.knock(thief.actor, Vector3.xAxis, false, t, "test", "dash", 3)
			Expect.equal(thief.model:GetAttribute("hTier"), nil, "friendly fire is off")
			tick(bodies, t)
			Expect.equal(Objective.holderOf(p2), 1)
			Knockback.knock(thief.actor, Vector3.xAxis, false, t, "test", "dash", 2)
			tick(bodies, t + 1 / 60)
			Expect.equal(Objective.holderOf(p2), 1, "one Jostle does not fumble")
			Expect.equal(p2.part:GetAttribute("capStatus"), "CARRIED")
			thief.model:SetAttribute("hitImmEnd", 0)
			Knockback.knock(thief.actor, Vector3.xAxis, false, t + 0.5, "test", "dash", 2)
			tick(bodies, t + 0.5)
			Expect.equal(Objective.holderOf(p2), 0, "the second Jostle fumbles")
			Expect.equal(statusOf(2), "LOOSE")
		end)
	end,

	-- Through the real dash path (Movement.dashInput -> Combat.dashHits): the teammate's contact
	-- passes every geometric gate (counted in stats.dashHits, the attacker stops on it) and only
	-- the team filter in Knockback keeps the carrier untouched; the same dash from an enemy lands.
	["a teammate's dash reaches the team filter and is refused; an enemy's lands"] = function()
		local thief = AbilityBodies.body("ghost", 1, STAND_2 + Vector3.new(2, 0, 0))
		local mate = AbilityBodies.body("werewolf", 3, STAND_2 + Vector3.new(-1, 0, 0))
		local defender = AbilityBodies.body("witch", 2, STAND_2 + Vector3.new(-30, 0, 0))
		local bodies = { thief, mate, defender }
		withCapture(bodies, { [1] = 1, [3] = 1, [2] = 2 }, function(_p1, p2)
			local t = grab(bodies, thief, 1)
			Expect.equal(Objective.holderOf(p2), 1)
			t += 2 -- past pickup protection
			-- Both bodies face +X; the mate stands 2.5 studs behind the carrier, so it is in front.
			thief.actor.root.Position = Vector3.new(0, 0, 0)
			mate.actor.root.Position = Vector3.new(-2.5, 0, 0)
			local before = Context.stats.dashHits
			mate.held.Dash = true
			tick(bodies, t)
			local rejected = Context.stats.dashRejected
			Combat.dashHits(t)
			mate.held.Dash = false
			Expect.equal(Context.stats.dashHits, before + 1, "the contact passed facing and range")
			Expect.equal(Context.stats.dashRejected, rejected, "no geometric gate refused it")
			Expect.equal(thief.model:GetAttribute("hTier"), nil, "the team filter refused it")
			Expect.equal(AbilityBodies.num(thief, "hitImmEnd"), 0, "no hit immunity was started")
			tick(bodies, t + 1 / 60)
			Expect.equal(Objective.holderOf(p2), 1, "the carrier keeps the pumpkin")
			Expect.equal(statusOf(2), "CARRIED")
			-- The same contact from an enemy lands as a light hit.
			defender.actor.root.Position = Vector3.new(-2.5, 0, 0)
			mate.actor.root.Position = Vector3.new(-20, 0, 0)
			local t2 = t + 1
			defender.held.Dash = true
			tick(bodies, t2)
			Combat.dashHits(t2)
			defender.held.Dash = false
			Expect.equal(thief.model:GetAttribute("hTier"), 1, "the enemy's dash is a light hit")
			Expect.equal(thief.model:GetAttribute("hBy"), 2)
		end)
	end,

	["an owner grabbing its loose pumpkin sends it home"] = function()
		local thief = AbilityBodies.body("ghost", 1, STAND_2 + Vector3.new(2, 0, 0))
		local defender = AbilityBodies.body("witch", 2, Vector3.new(0, 0, 0))
		local bodies = { thief, defender }
		withCapture(bodies, { [1] = 1, [2] = 2 }, function(_p1, p2)
			local t = grab(bodies, thief, 1)
			-- The thief runs to midfield and drops it (a self-drop, e.g. Rattle Apart).
			thief.actor.root.Position = Vector3.new(1, 0, 0)
			p2.part.Position = Vector3.new(1, 0, 0)
			Objective.drop(thief.actor, t, "rattle apart")
			tick(bodies, t)
			Expect.equal(statusOf(2), "LOOSE")
			-- The owner grabs it: a return, the pumpkin goes back to its stand.
			defender.actor.root.Position = Vector3.new(2, 0, 0)
			defender.model:SetAttribute("lockEnd", 0)
			t = grab(bodies, defender, t + 1)
			Expect.equal(Objective.holderOf(p2), 0)
			Expect.truthy(statusOf(2) == "RETURNING" or statusOf(2) == "HOME_REARMING")
			Expect.equal(p2.part.CFrame.Position, STAND_2, "back on its stand")
			Expect.equal(p2.part:GetAttribute("locked"), true, "nobody grabs a returning pumpkin")
		end)
	end,

	["one pumpkin per player"] = function()
		local thief = AbilityBodies.body("ghost", 1, Vector3.new(0, 0, 0))
		local bodies = { thief }
		withCapture(bodies, { [1] = 1 }, function(p1, p2)
			p1.part.Position = Vector3.new(1, 0, 0)
			p2.part.Position = Vector3.new(-1, 0, 0)
			local t = grab(bodies, thief, 1)
			local held = (if Objective.holderOf(p1) == 1 then 1 else 0)
				+ (if Objective.holderOf(p2) == 1 then 1 else 0)
			Expect.truthy(held <= 1, "never two at once")
			thief.held.Grab = true
			tick(bodies, t)
			Expect.truthy(
				(if Objective.holderOf(p1) == 1 then 1 else 0)
						+ (if Objective.holderOf(p2) == 1 then 1 else 0)
					<= 1
			)
		end)
	end,
}
