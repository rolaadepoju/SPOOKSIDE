--!strict
-- Production gameplay simulation: module graph, behavior registry and the pure combat rules.
-- Physics-level behavior is verified in Studio (docs/journal/SESSION_JOURNAL.md).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Gameplay = Shared.Gameplay
local Expect = require(script.Parent.Expect)

local AttackCatalog = require(Shared.Catalog.AttackCatalog)
local Attacks = require(Gameplay.Attacks)
local HexGust = require(Gameplay.AttackBehaviors.HexGust)
local Knockback = require(Gameplay.Knockback)
local Pounce = require(Gameplay.AttackBehaviors.Pounce)
local RattleApart = require(Gameplay.AttackBehaviors.RattleApart)
local Simulation = require(Gameplay.Simulation)

local GUST = AttackCatalog.get("hex_gust") :: AttackCatalog.AttackDef
local RANGE = AttackCatalog.number(GUST, "RANGE")
local HALF = AttackCatalog.number(GUST, "HALF_ANGLE")
local FORWARD = Vector3.new(1, 0, 0)

local function at(degrees: number, distance: number, height: number?): Vector3
	local r = math.rad(degrees)
	return Vector3.new(math.cos(r) * distance, height or 0, math.sin(r) * distance)
end

return {
	["the whole simulation loads without require cycles"] = function()
		Expect.truthy(Simulation.getActors ~= nil)
		Expect.equal(Simulation.ACTOR_TAG, "SpikeActor")
	end,

	["every catalog attack has a registered behavior"] = function()
		Expect.deepEqual(Attacks.missingBehaviors(), {})
		for _, def in AttackCatalog.all() do
			Expect.truthy(Attacks.behavior(def.behavior), def.id)
		end
	end,

	["hex gust pushes monsters inside the cone and range only"] = function()
		Expect.truthy(HexGust.pushesTarget(FORWARD, at(0, 6), RANGE, HALF), "straight ahead")
		Expect.truthy(HexGust.pushesTarget(FORWARD, at(HALF - 1, 11.9), RANGE, HALF), "edge")
		Expect.falsy(HexGust.pushesTarget(FORWARD, at(40, 6), RANGE, HALF), "40 degrees off")
		Expect.falsy(HexGust.pushesTarget(FORWARD, at(0, 14), RANGE, HALF), "14 studs away")
		Expect.falsy(HexGust.pushesTarget(FORWARD, at(180, 4), RANGE, HALF), "behind")
		Expect.falsy(HexGust.pushesTarget(FORWARD, at(0, 6, 7), RANGE, HALF), "far above")
		Expect.falsy(HexGust.pushesTarget(FORWARD, at(0, 0.05), RANGE, HALF), "on top of caster")
	end,

	["hex gust nudges a loose pumpkin in the cone"] = function()
		Expect.truthy(HexGust.nudgesPumpkin(FORWARD, at(10, 8), RANGE, HALF, false))
		Expect.truthy(HexGust.nudgesPumpkin(FORWARD, at(0, 0.05), RANGE, HALF, false), "underfoot")
		local push = HexGust.nudgeVelocity(FORWARD, GUST)
		Expect.near(push.X, AttackCatalog.number(GUST, "PUMPKIN_NUDGE"), 1e-6)
		Expect.near(push.Y, AttackCatalog.number(GUST, "PUMPKIN_NUDGE_UP"), 1e-6)
	end,

	["hex gust never nudges a carried pumpkin or one outside the cone"] = function()
		Expect.falsy(HexGust.nudgesPumpkin(FORWARD, at(0, 5), RANGE, HALF, true), "carried")
		Expect.falsy(HexGust.nudgesPumpkin(FORWARD, at(60, 5), RANGE, HALF, false), "off-axis")
		Expect.falsy(HexGust.nudgesPumpkin(FORWARD, at(0, 12.5), RANGE, HALF, false), "too far")
	end,

	["pounce reaches only monsters inside its hit radius"] = function()
		local pounce = AttackCatalog.get("pounce") :: AttackCatalog.AttackDef
		local radius = AttackCatalog.number(pounce, "HIT_RADIUS")
		Expect.truthy(Pounce.inReach(Vector3.new(radius - 0.1, 2, 0), radius))
		Expect.falsy(Pounce.inReach(Vector3.new(radius + 0.1, 0, 0), radius))
		Expect.falsy(Pounce.inReach(Vector3.new(1, 6, 0), radius), "too far above")
	end,

	["rattle apart reassembly shove reaches its radius"] = function()
		local rattle = AttackCatalog.get("rattle_apart") :: AttackCatalog.AttackDef
		local radius = AttackCatalog.number(rattle, "RADIUS")
		Expect.truthy(RattleApart.inShove(Vector3.new(0, 0, radius), radius))
		Expect.falsy(RattleApart.inShove(Vector3.new(0, 0, radius + 0.5), radius))
	end,

	["hit tiers: anti-chain downgrades, phase and collapse ignore light hits"] = function()
		Expect.equal(Knockback.decideTier(true, false, false, false), "heavy")
		Expect.equal(Knockback.decideTier(false, false, false, false), "light")
		Expect.equal(Knockback.decideTier(true, true, false, false), "light", "anti-chain")
		Expect.equal(Knockback.decideTier(false, false, true, false), "ignored", "phased")
		Expect.equal(Knockback.decideTier(false, false, false, true), "ignored", "collapsed")
		Expect.equal(Knockback.decideTier(true, false, true, false), "heavy", "heavy beats phase")
		Expect.equal(Knockback.decideTier(true, true, true, false), "ignored", "downgraded+phased")
	end,
}
