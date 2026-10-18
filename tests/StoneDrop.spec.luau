--!strict
-- Stone Drop (the Gargoyle's attack, LAUNCH-LOCKED 2026-10-18), headless over the production step
-- with the stand-in physics (tests/AbilityBodies): the flight is the velocity the behavior writes,
-- integrated at 60 Hz under the engine's gravity over a flat floor, and the landing is the stand-in
-- Humanoid reporting a floor, exactly what the behavior reads in play.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AbilityBodies = require(script.Parent.AbilityBodies)
local Expect = require(script.Parent.Expect)

local Shared = ReplicatedStorage.Shared
local Gameplay = Shared.Gameplay
local Actor = require(Gameplay.Actor)
local AttackCatalog = require(Shared.Catalog.AttackCatalog)
local Config = require(Gameplay.Config)
local Knockback = require(Gameplay.Knockback)
local Pounce = require(Gameplay.AttackBehaviors.Pounce)
local StoneDrop = require(Gameplay.AttackBehaviors.StoneDrop)

local DT = AbilityBodies.DT
local DEF = AttackCatalog.get("stone_drop") :: AttackCatalog.AttackDef
local body, num, at = AbilityBodies.body, AbilityBodies.num, AbilityBodies.at
local withWorld, run, press, tick =
	AbilityBodies.withWorld, AbilityBodies.run, AbilityBodies.press, AbilityBodies.tick

local TAKEOFF = 20 + 0.25

-- Runs until the Gargoyle has landed (or `limit`); returns the landing time (0 if none).
local function untilLanded(all: { AbilityBodies.Body }, g: AbilityBodies.Body, from: number): number
	local t = from
	while t < from + 3 and num(g, "sdLand") == 0 do
		tick(all, t)
		t += DT
	end
	return num(g, "sdLand")
end

return {
	["the LAUNCH-LOCKED values: 8 s, 0.25 s windup, 12 studs, 0.45 + 0.2 + 0.25 = 0.9 s airtime"] = function()
		local t = DEF.tunables
		Expect.equal(DEF.behavior, "StoneDrop")
		Expect.equal(DEF.monster, "gargoyle")
		Expect.equal(t.COOLDOWN, 8)
		Expect.equal(t.WINDUP, 0.25)
		Expect.equal(t.RISE_HEIGHT, 12)
		Expect.equal(t.RISE_TIME, 0.45)
		Expect.equal(t.APEX_HOLD, 0.2)
		Expect.equal(t.DROP_TIME, 0.25)
		Expect.equal(t.AIR_STEER, 10)
		Expect.equal(t.OUTER_RADIUS, 5)
		Expect.equal(t.INNER_RADIUS, 2)
		Expect.equal(t.OUTER_PUSH, 30)
		Expect.equal(t.OUTER_LIFT, 12)
		Expect.equal(t.OUTER_STUN, 0)
		Expect.near(StoneDrop.airtime(DEF), 0.9, 1e-9, "auto-dive lands at 0.9 s airtime")
		Expect.equal(DEF.carrier, "variant")
		local carried = AttackCatalog.tunablesFor(DEF, true)
		Expect.equal(carried.RISE_HEIGHT, 8)
		Expect.equal(carried.OUTER_RADIUS, 3.5)
		Expect.equal(carried.INNER_RADIUS, 0, "no heavy ring while carrying")
		-- The early-dive floor is above Dash and Pounce reach (6 studs vertically).
		local floorHeight = 12 * (2 * (0.15 / 0.45) - (0.15 / 0.45) ^ 2)
		Expect.truthy(floorHeight > 6, "MIN_DIVE_AT is above reach: " .. floorHeight)
		Expect.truthy(Pounce.inReach(at(0, 5.9), 4.5) and not Pounce.inReach(at(0, 6.1), 4.5))
	end,

	["a full flight: planted windup, ~12 studs up, auto-dive, lands at 0.9 s, cooldown from landing"] = function()
		local g = body("gargoyle", 1, at(0), true)
		local all = { g }
		withWorld(all, nil, function()
			g.actor.humanoid.MoveDirection = at(1) -- walking forward into the press
			local t = press(all, g, 20)
			Expect.near(num(g, "sdAt"), TAKEOFF, 1e-9)
			Expect.truthy(Actor.abilityBusy(g.actor, t), "Dash locked in the windup")
			g.actor.humanoid.MoveDirection = Vector3.zero
			run(all, t, TAKEOFF - DT)
			Expect.near(g.actor.root.Position.X, 0, 0.6, "planted in the windup")
			local landed = untilLanded(all, g, TAKEOFF - DT)
			Expect.near(g.peakY, 12, 0.6, "rises about 12 studs")
			Expect.near(landed - TAKEOFF, 0.9, 3 * DT, "0.9 s of airtime")
			Expect.near(num(g, "sdDive"), TAKEOFF + 0.65, 2 * DT, "auto-dive after the apex hold")
			Expect.near(num(g, "abCd"), landed + 8, 1e-9, "cooldown 8 s from the landing")
			Expect.falsy(Actor.abilityBusy(g.actor, landed + DT), "free at the landing")
			Expect.near(g.actor.root.Position.Y, 0, 1e-9, "on the real ground")
		end)
	end,

	["airborne: Grab/Throw deferred, Dash locked, air steering at 10 studs/s"] = function()
		local g = body("gargoyle", 1, at(0), true)
		local all = { g }
		local obj = AbilityBodies.pumpkin(1)
		withWorld(all, obj, function()
			local t = press(all, g, 20)
			run(all, t, TAKEOFF + 0.3)
			local now = TAKEOFF + 0.3
			Expect.truthy(Actor.grabLocked(g.model, now), "grab locked in the air")
			Expect.near(g.actor.humanoid.WalkSpeed, 10, 1e-9, "air control")
			g.held.Grab = true
			tick(all, now)
			Expect.equal(num(g, "chg"), 0, "no throw charge in the air")
			g.held.Grab = false
			g.held.Dash = true
			tick(all, now + DT)
			g.held.Dash = false
			Expect.equal(num(g, "dEnd"), 0, "no Dash in the air")
			g.actor.humanoid.MoveDirection = at(1)
			run(all, now + 2 * DT, TAKEOFF + 0.6)
			Expect.truthy(g.actor.root.Position.X > 2, "the stick drifts it")
			Expect.truthy(g.actor.root.Position.X < 10 * 0.6 + 0.5, "at 10 studs/s at most")
			Expect.equal(obj.part:GetAttribute("holder"), 1, "a carrier keeps the pumpkin")
		end)
	end,

	["a second press dives early; a double tap still leaves the ground first"] = function()
		local g = body("gargoyle", 1, at(0), true)
		local all = { g }
		withWorld(all, nil, function()
			local t = press(all, g, 20)
			run(all, t, TAKEOFF + 0.3)
			local dive = press(all, g, TAKEOFF + 0.3)
			Expect.near(num(g, "sdDive"), TAKEOFF + 0.3, 1e-9, "dives on the press")
			local landed = untilLanded(all, g, dive)
			Expect.truthy(landed - TAKEOFF < 0.75, "earlier than the full 0.9 s")
		end)
		local g2 = body("gargoyle", 1, at(0), true)
		local all2 = { g2 }
		withWorld(all2, nil, function()
			local t = press(all2, g2, 20)
			press(all2, g2, t) -- tapped again during the windup
			Expect.near(num(g2, "sdDive"), TAKEOFF + 0.15, 1e-9, "kept for MIN_DIVE_AT")
			untilLanded(all2, g2, t + 2 * DT)
			Expect.truthy(g2.peakY > 6, "it left Dash and Pounce reach first: " .. g2.peakY)
		end)
	end,

	["landing: inner r2 heavy, outer r5 the 30 / 12 light variant without stun"] = function()
		local g = body("gargoyle", 1, at(0), true)
		local inner = body("witch", 2, at(1.5))
		local outer = body("ghost", 3, at(0, 0, -4.5))
		local outside = body("skeleton", 4, at(5.5))
		local all = { g, inner, outer, outside }
		withWorld(all, nil, function()
			local t = press(all, g, 20)
			Expect.equal(num(inner, "hTier"), 0)
			local landed = untilLanded(all, g, t)
			run(all, landed + DT, landed + Config.HIT_STOP + 4 * DT)
			Expect.equal(num(inner, "kTier"), 2, "landed on: heavy")
			Expect.truthy(num(inner, "ragEnd") > 0)
			Expect.equal(num(outer, "kTier"), 1, "the shockwave: light")
			Expect.near(num(outer, "hH"), 30, 1e-9)
			Expect.near(num(outer, "hV"), 12, 1e-9)
			Expect.near(num(outer, "hStun"), 0, 1e-9)
			Expect.equal(num(outside, "hTier"), 0, "5.5 studs is outside")
			Expect.equal(num(g, "hTier"), 0, "never its own user")
		end)
	end,

	["forced drop: only a carrier inside r2 of the landing drops"] = function()
		local g = body("gargoyle", 1, at(0), true)
		local carrier = body("witch", 2, at(1))
		local all = { g, carrier }
		local obj = AbilityBodies.pumpkin(2)
		withWorld(all, obj, function()
			local t = press(all, g, 20)
			local landed = untilLanded(all, g, t)
			run(all, landed + DT, landed + Config.HIT_STOP + 4 * DT)
			Expect.equal(obj.part:GetAttribute("holder"), 0, "dropped")
		end)
		local g2 = body("gargoyle", 1, at(0), true)
		local carrier2 = body("witch", 2, at(4))
		local all2 = { g2, carrier2 }
		local obj2 = AbilityBodies.pumpkin(2)
		withWorld(all2, obj2, function()
			local t = press(all2, g2, 20)
			local landed = untilLanded(all2, g2, t)
			run(all2, landed + DT, landed + Config.HIT_STOP + 4 * DT)
			Expect.equal(num(carrier2, "kTier"), 1)
			Expect.equal(obj2.part:GetAttribute("holder"), 2, "the shockwave only moves it")
		end)
	end,

	["carrier variant: rises ~8, outer 3.5, no heavy ring (never forces a drop)"] = function()
		local g = body("gargoyle", 1, at(0), true)
		local under = body("witch", 2, at(0.5))
		local at4 = body("ghost", 3, at(4))
		local all = { g, under, at4 }
		local obj = AbilityBodies.pumpkin(1)
		withWorld(all, obj, function()
			local t = press(all, g, 20)
			local landed = untilLanded(all, g, t)
			run(all, landed + DT, landed + Config.HIT_STOP + 4 * DT)
			Expect.near(g.peakY, 8, 0.6, "the lower rise")
			Expect.equal(num(under, "kTier"), 1, "landed on, but only light")
			Expect.equal(num(at4, "hTier"), 0, "4 studs is outside the 3.5 ring")
			Expect.equal(obj.part:GetAttribute("holder"), 1, "still carrying")
		end)
	end,

	["counterplay: any hit in the air ends the flight with no shockwave"] = function()
		local g = body("gargoyle", 1, at(0), true)
		local near = body("witch", 2, at(1))
		local all = { g, near }
		withWorld(all, nil, function()
			local t = press(all, g, 20)
			run(all, t, TAKEOFF + 0.3)
			-- A thrown pumpkin (or any hit) lands on it mid-air.
			Knockback.knock(g.actor, at(1), false, TAKEOFF + 0.3, "throw", "throw", nil)
			run(all, TAKEOFF + 0.3, TAKEOFF + 2)
			Expect.equal(num(g, "sdLand"), 0, "no landing shockwave")
			Expect.equal(num(near, "hTier"), 0, "nobody hit")
			Expect.truthy(num(g, "sdEnd") < TAKEOFF + 0.4, "the flight ended at the hit")
			Expect.truthy(num(g, "abCd") < TAKEOFF + 8.5, "the cooldown started then")
		end)
	end,

	["a hit in the windup cancels the drop before takeoff"] = function()
		local g = body("gargoyle", 1, at(0), true)
		local all = { g }
		withWorld(all, nil, function()
			local t = press(all, g, 20)
			g.model:SetAttribute("stunEnd", t + 0.5)
			run(all, t, 21.5)
			Expect.truthy(g.peakY < 0.5, "never left the ground")
			Expect.equal(num(g, "sdLand"), 0)
		end)
	end,
}
