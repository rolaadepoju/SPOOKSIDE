--!strict
-- Static Slam (the Patchwork's attack, LAUNCH-LOCKED 2026-10-18), headless over the production
-- step (tests/AbilityBodies). Bodies stand still; every rule reads attributes, positions and time.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AbilityBodies = require(script.Parent.AbilityBodies)
local Expect = require(script.Parent.Expect)

local Shared = ReplicatedStorage.Shared
local Gameplay = Shared.Gameplay
local Actor = require(Gameplay.Actor)
local AttackCatalog = require(Shared.Catalog.AttackCatalog)
local Attacks = require(Gameplay.Attacks)
local Config = require(Gameplay.Config)
local Knockback = require(Gameplay.Knockback)
local StaticSlam = require(Gameplay.AttackBehaviors.StaticSlam)

local DT = AbilityBodies.DT
local DEF = AttackCatalog.get("static_slam") :: AttackCatalog.AttackDef
local WINDUP = DEF.tunables.WINDUP :: number
local body, num, at = AbilityBodies.body, AbilityBodies.num, AbilityBodies.at
local withWorld, run, press = AbilityBodies.withWorld, AbilityBodies.run, AbilityBodies.press

-- Slams once from `patch` at t = 20 and runs past the hit-stop.
local function slamAt(all: { AbilityBodies.Body }, patch: AbilityBodies.Body)
	local t = press(all, patch, 20)
	run(all, t, 20 + WINDUP + Config.HIT_STOP + 4 * DT)
end

return {
	["the LAUNCH-LOCKED values: 9 s, 0.45 s windup at x0.3, rings 7 and 3, carrier 0.6 / 5 / 2.5"] = function()
		local t = DEF.tunables
		Expect.equal(DEF.behavior, "StaticSlam")
		Expect.equal(DEF.monster, "patchwork")
		Expect.equal(t.COOLDOWN, 9)
		Expect.equal(t.WINDUP, 0.45)
		Expect.equal(t.WINDUP_SPEED_MULT, 0.3)
		Expect.equal(t.OUTER_RADIUS, 7)
		Expect.equal(t.INNER_RADIUS, 3)
		Expect.equal(t.OUTER_PUSH, 38)
		Expect.equal(t.OUTER_LIFT, 20)
		Expect.equal(t.OUTER_STUN, 0)
		Expect.equal(DEF.carrier, "variant")
		local carried = AttackCatalog.tunablesFor(DEF, true)
		Expect.equal(carried.WINDUP, 0.6)
		Expect.equal(carried.OUTER_RADIUS, 5)
		Expect.equal(carried.INNER_RADIUS, 2.5)
		Expect.equal(carried.COOLDOWN, 9, "the carrier variant keeps the cooldown")
		Expect.truthy(Attacks.behavior("StaticSlam") ~= nil)
	end,

	["ringOf: inner, outer, outside and height"] = function()
		local ring = StaticSlam.ringOf
		Expect.equal(ring(at(2.9), 3, 7, 6), "inner")
		Expect.equal(ring(at(0, 0, 3), 3, 7, 6), "inner", "on the edge")
		Expect.equal(ring(at(3.1), 3, 7, 6), "outer")
		Expect.equal(ring(at(5, 0, 4.8), 3, 7, 6), "outer", "6.9 studs away")
		Expect.equal(ring(at(7.1), 3, 7, 6), nil)
		Expect.equal(ring(at(1, 6.5), 3, 7, 6), nil, "too far above")
		Expect.equal(ring(at(1, -6.5), 3, 7, 6), nil, "too far below")
	end,

	["windup: x0.3 walk speed, Dash locked, cooldown 9 s, nothing lands before 0.45 s"] = function()
		local patch = body("patchwork", 1, at(0))
		local near = body("witch", 2, at(2))
		local all = { patch, near }
		withWorld(all, nil, function()
			local t = press(all, patch, 20)
			Expect.near(num(patch, "ssAt"), 20 + WINDUP, 1e-9)
			Expect.near(num(patch, "abCd"), 20 + 9, 1e-9, "cooldown 9 s")
			Expect.near(patch.actor.humanoid.WalkSpeed, Config.WALK_SPEED * 0.3, 1e-9, "planted")
			Expect.truthy(Actor.abilityBusy(patch.actor, t))
			patch.held.Dash = true
			AbilityBodies.tick(all, t)
			patch.held.Dash = false
			Expect.equal(num(patch, "dEnd"), 0, "no Dash in the windup")
			Expect.equal(num(near, "hTier"), 0, "nothing lands in the windup")
			run(all, t + DT, 20 + WINDUP + 3 * DT)
			Expect.equal(num(patch, "ssAt"), 0, "fired")
			Expect.near(num(patch, "ssFired"), 20 + WINDUP, DT, "at the windup's end")
			Expect.near(patch.actor.humanoid.WalkSpeed, Config.WALK_SPEED, 1e-9, "free again")
			Expect.falsy(Actor.abilityBusy(patch.actor, 20 + WINDUP + 2 * DT))
		end)
	end,

	["inner ring: a heavy hit (ragdoll); outer ring: the 38 / 20 light variant with no stun"] = function()
		local patch = body("patchwork", 1, at(0))
		local inner = body("witch", 2, at(2.5))
		local outer = body("ghost", 3, at(0, 0, 6))
		local outside = body("skeleton", 4, at(7.5))
		local all = { patch, inner, outer, outside }
		withWorld(all, nil, function()
			slamAt(all, patch)
			Expect.equal(num(inner, "kTier"), 2, "heavy")
			Expect.truthy(num(inner, "ragEnd") > 0, "ragdolled")
			Expect.equal(num(outer, "kTier"), 1, "light")
			Expect.equal(num(outer, "ragEnd"), 0, "no ragdoll")
			Expect.near(num(outer, "hH"), 38, 1e-9)
			Expect.near(num(outer, "hV"), 20, 1e-9)
			Expect.near(num(outer, "hStun"), 0, 1e-9)
			-- The applied push: 38 studs/s outward (+Z), 20 up, and no stun at all.
			local push = outer.model:GetAttribute("kVel") :: Vector3
			Expect.near(push.Z, 38, 1e-9)
			Expect.near(push.Y, 20, 1e-9)
			Expect.near(math.abs(push.X), 0, 1e-9)
			local applied = num(outer, "stunEnd")
			Expect.truthy(Actor.canAct(outer.actor, applied), "pure displacement: acts at once")
			Expect.equal(num(outside, "hTier"), 0, "7.5 studs is outside")
			Expect.equal(num(inner, "hBy"), 1, "attributed to the Patchwork")
		end)
	end,

	["forced drop: a carrier in the inner ring drops; in the outer ring it keeps the pumpkin"] = function()
		local patch = body("patchwork", 1, at(0))
		local carrier = body("witch", 2, at(2))
		local all = { patch, carrier }
		local obj = AbilityBodies.pumpkin(2)
		withWorld(all, obj, function()
			slamAt(all, patch)
			Expect.equal(num(carrier, "kTier"), 2)
			Expect.equal(obj.part:GetAttribute("holder"), 0, "dropped by the heavy ring")
		end)
		local patch2 = body("patchwork", 1, at(0))
		local carrier2 = body("witch", 2, at(5))
		local all2 = { patch2, carrier2 }
		local obj2 = AbilityBodies.pumpkin(2)
		withWorld(all2, obj2, function()
			slamAt(all2, patch2)
			Expect.equal(num(carrier2, "kTier"), 1, "pushed")
			Expect.equal(obj2.part:GetAttribute("holder"), 2, "a light hit never drops it")
		end)
	end,

	["carrier variant: 0.6 s windup, outer 5, inner 2.5; the Patchwork keeps its pumpkin"] = function()
		local patch = body("patchwork", 1, at(0))
		local at2_7 = body("witch", 2, at(2.7)) -- heavy uncarried, light when carrying
		local at6 = body("ghost", 3, at(6)) -- outer uncarried, outside when carrying
		local all = { patch, at2_7, at6 }
		local obj = AbilityBodies.pumpkin(1)
		withWorld(all, obj, function()
			press(all, patch, 20)
			Expect.near(num(patch, "ssAt"), 20.6, 1e-9, "the longer windup")
			Expect.near(num(patch, "ssOuter"), 5, 1e-9)
			Expect.near(num(patch, "ssInner"), 2.5, 1e-9)
			run(all, 20 + 2 * DT, 20.5)
			Expect.equal(num(at2_7, "hTier"), 0, "not yet at 0.5 s")
			run(all, 20.5, 20.6 + Config.HIT_STOP + 4 * DT)
			Expect.equal(num(at2_7, "kTier"), 1, "2.7 studs is the outer ring while carrying")
			Expect.equal(num(at6, "hTier"), 0, "6 studs is outside the carrier's ring")
			Expect.equal(obj.part:GetAttribute("holder"), 1, "the Patchwork still carries")
		end)
	end,

	["counterplay: a hit during the windup cancels the slam and spends the cooldown"] = function()
		local patch = body("patchwork", 1, at(0))
		local near = body("witch", 2, at(2))
		local all = { patch, near }
		withWorld(all, nil, function()
			local t = press(all, patch, 20)
			patch.model:SetAttribute("stunEnd", t + 0.5) -- a light hit's stun lands mid-windup
			run(all, t, 21)
			Expect.equal(num(patch, "ssAt"), 0, "cancelled")
			Expect.equal(num(patch, "ssFired"), 0, "never fired")
			Expect.equal(num(near, "hTier"), 0, "nothing landed")
			Expect.near(num(patch, "abCd"), 29, 1e-9, "the cooldown is spent")
		end)
	end,

	["immunities: a phased Ghost ignores the light ring; the heavy ring still lands on it"] = function()
		local patch = body("patchwork", 1, at(0))
		local phasedOuter = body("ghost", 2, at(5))
		local phasedInner = body("ghost", 3, at(0, 0, 2))
		local all = { patch, phasedOuter, phasedInner }
		withWorld(all, nil, function()
			phasedOuter.model:SetAttribute("phEnd", 30)
			phasedInner.model:SetAttribute("phEnd", 30)
			slamAt(all, patch)
			Expect.equal(num(phasedOuter, "hTier"), 0, "light ignored while phased")
			Expect.equal(num(phasedInner, "kTier"), 2, "heavy lands through the phase")
		end)
	end,

	["the slam never hits its own user, and Dash or a plain light hit keep the Config light tier"] = function()
		local patch = body("patchwork", 1, at(0))
		local all = { patch }
		withWorld(all, nil, function()
			slamAt(all, patch)
			Expect.equal(num(patch, "hTier"), 0)
		end)
		-- A Config light hit after a slam's variant writes the Config values back.
		local victim = body("witch", 2, at(0))
		withWorld({ victim }, nil, function()
			Knockback.knock(victim.actor, at(1), false, 10, "test", "test", nil)
			Expect.near(num(victim, "hH"), Config.LIGHT_HORIZONTAL, 1e-9)
			Expect.near(num(victim, "hStun"), Config.LIGHT_STUN, 1e-9)
		end)
	end,
}
