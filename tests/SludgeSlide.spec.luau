--!strict
-- Sludge Slide (the Slime's attack, LAUNCH-LOCKED 2026-10-18), headless over the production step
-- with the stand-in physics (tests/AbilityBodies): the slide moves the Slime by the velocity the
-- behavior writes, at 60 Hz.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AbilityBodies = require(script.Parent.AbilityBodies)
local Expect = require(script.Parent.Expect)

local Shared = ReplicatedStorage.Shared
local Gameplay = Shared.Gameplay
local Actor = require(Gameplay.Actor)
local AttackCatalog = require(Shared.Catalog.AttackCatalog)
local Knockback = require(Gameplay.Knockback)
local Modifiers = require(Gameplay.Modifiers)
local SludgeSlide = require(Gameplay.AttackBehaviors.SludgeSlide)

local DT = AbilityBodies.DT
local DEF = AttackCatalog.get("sludge_slide") :: AttackCatalog.AttackDef
local body, num, at = AbilityBodies.body, AbilityBodies.num, AbilityBodies.at
local withWorld, run, press, tick =
	AbilityBodies.withWorld, AbilityBodies.run, AbilityBodies.press, AbilityBodies.tick

return {
	["the LAUNCH-LOCKED values: 7 s, no windup, 55 x 0.5 s, 100 deg/s, puddles 1.5 s x0.8, wobble 0.3 s x0.6"] = function()
		local t = DEF.tunables
		Expect.equal(DEF.behavior, "SludgeSlide")
		Expect.equal(DEF.monster, "slime")
		Expect.equal(DEF.carrier, "normal")
		Expect.equal(t.COOLDOWN, 7)
		Expect.equal(t.WINDUP, nil, "no windup")
		Expect.equal(t.SPEED, 55)
		Expect.equal(t.DURATION, 0.5)
		Expect.equal(t.TURN_RATE, 100)
		Expect.equal(t.PUDDLE_LIFE, 1.5)
		Expect.equal(t.PUDDLE_MULT, 0.8)
		Expect.equal(t.RECOVERY, 0.3)
		Expect.equal(t.RECOVERY_MULT, 0.6)
		Expect.equal(SludgeSlide.puddleCount(DEF), 6)
		Expect.truthy(SludgeSlide.puddleCount(DEF) <= SludgeSlide.MAX_PUDDLES)
		-- Puddles overlap along a full-speed path: no gap a body could stand in.
		Expect.truthy(2 * (t.PUDDLE_RADIUS :: number) >= 55 * (t.PUDDLE_INTERVAL :: number))
		for _, absent in { "HEAVY", "OUTER_PUSH", "HIT_RADIUS", "IMMUNE" } do
			Expect.equal(t[absent], nil, absent)
		end
	end,

	["steer: turns toward the stick, never more than the cap per step"] = function()
		local step = 100 / 60
		local turned = SludgeSlide.steer(at(1), at(0, 0, 1), step)
		Expect.near(math.deg(math.acos(turned.X)), step, 1e-6, "capped")
		Expect.truthy(turned.Z > 0, "toward +Z")
		local back = SludgeSlide.steer(at(1), at(0, 0, -1), step)
		Expect.truthy(back.Z < 0, "toward -Z")
		local small = SludgeSlide.steer(at(1), at(1, 0, 0.01).Unit, step)
		Expect.near(small.Z, at(1, 0, 0.01).Unit.Z, 1e-9, "inside the cap: exactly the stick")
	end,

	["the slide: about 27 studs in 0.5 s on the press tick, cooldown 7 s"] = function()
		local slime = body("slime", 1, at(0), true)
		local all = { slime }
		withWorld(all, nil, function()
			local t = press(all, slime, 20)
			Expect.near(num(slime, "slAt"), 20, 1e-9, "no windup")
			Expect.near(num(slime, "slEnd"), 20.5, 1e-9)
			Expect.near(num(slime, "abCd"), 27, 1e-9, "cooldown 7 s")
			run(all, t, 20.5)
			Expect.near(slime.actor.root.Position.X, 27.5, 1.0, "55 studs/s x 0.5 s")
			Expect.near(slime.actor.root.Position.Z, 0, 1e-6, "straight without a stick")
		end)
	end,

	["the stick steers the slide at most 100 degrees per second (a gentle curve)"] = function()
		local slime = body("slime", 1, at(0), true)
		local all = { slime }
		withWorld(all, nil, function()
			slime.actor.humanoid.MoveDirection = at(1)
			local t = press(all, slime, 20)
			slime.actor.humanoid.MoveDirection = at(0, 0, 1) -- hard right
			run(all, t, 20.5)
			local dir = slime.model:GetAttribute("slDir") :: Vector3
			local degrees = math.deg(math.acos(math.clamp(dir.X, -1, 1)))
			Expect.truthy(degrees <= 50 + 1e-6, "at most 100 deg/s x 0.5 s: " .. degrees)
			Expect.truthy(degrees > 40, "it does turn: " .. degrees)
		end)
	end,

	["puddles: others standing in one walk x0.8 for 1.5 s; the Slime ignores them"] = function()
		local slime = body("slime", 1, at(0), true)
		local other = body("witch", 2, at(10, 0, 2))
		local otherSlime = body("slime", 3, at(16, 0, 2))
		local all = { slime, other, otherSlime }
		withWorld(all, nil, function()
			local t = press(all, slime, 20)
			run(all, t, 20.6)
			Expect.equal(num(slime, "slN"), 6, "six puddles over the path")
			Expect.near(other.actor.humanoid.WalkSpeed, 16 * 0.8, 1e-9, "in a puddle")
			Expect.near(otherSlime.actor.humanoid.WalkSpeed, 16, 1e-9, "a Slime ignores puddles")
			Expect.truthy(Modifiers.puddleAt(at(10, 0, 2), 20.6) ~= nil)
			Expect.equal(Modifiers.puddleAt(at(10, 0, 4), 20.6), nil, "4 studs aside is dry")
			-- The puddle near x = 10 was dropped about 0.2 s in: it dries 1.5 s later.
			run(all, 20.6, 21.6)
			Expect.near(other.actor.humanoid.WalkSpeed, 16 * 0.8, 1e-9, "still wet at 1.6 s")
			run(all, 21.6, 22.1)
			Expect.near(other.actor.humanoid.WalkSpeed, 16, 1e-9, "dry after 1.5 s")
			Expect.equal(Modifiers.puddleAt(at(0), 22.1), nil, "every puddle is gone")
			for _, b in all do
				Expect.equal(num(b, "hTier"), 0, "no hit on anyone")
			end
		end)
	end,

	["wobble: 0.3 s at x0.6 after the slide, still busy (no Dash), then free"] = function()
		local slime = body("slime", 1, at(0), true)
		local all = { slime }
		withWorld(all, nil, function()
			local t = press(all, slime, 20)
			run(all, t, 20.55)
			Expect.near(slime.actor.humanoid.WalkSpeed, 16 * 0.6, 1e-9, "wobbling")
			Expect.truthy(Actor.abilityBusy(slime.actor, 20.6))
			slime.held.Dash = true
			tick(all, 20.6)
			slime.held.Dash = false
			Expect.equal(num(slime, "dEnd"), 0, "no Dash out of the wobble")
			run(all, 20.6 + DT, 20.85)
			Expect.near(slime.actor.humanoid.WalkSpeed, 16, 1e-9, "recovered")
			Expect.falsy(Actor.abilityBusy(slime.actor, 20.85))
		end)
	end,

	["Grab/Throw is deferred during the slide; a carrier keeps the pumpkin"] = function()
		local slime = body("slime", 1, at(0), true)
		local all = { slime }
		local obj = AbilityBodies.pumpkin(1)
		withWorld(all, obj, function()
			local t = press(all, slime, 20)
			Expect.truthy(Actor.grabLocked(slime.model, t))
			slime.held.Grab = true
			tick(all, t)
			Expect.equal(num(slime, "chg"), 0, "no throw charge mid-slide")
			slime.held.Grab = false
			run(all, t + DT, 20.6)
			Expect.falsy(Actor.grabLocked(slime.model, 20.6), "free after the slide")
			Expect.equal(obj.part:GetAttribute("holder"), 1, "still carrying")
		end)
	end,

	["no dodge frames: a hit mid-slide lands and ends the slide where it is"] = function()
		local slime = body("slime", 1, at(0), true)
		local all = { slime }
		withWorld(all, nil, function()
			local t = press(all, slime, 20)
			run(all, t, 20.2)
			Expect.falsy(Actor.isLightImmune(slime.actor, 20.2), "hittable")
			Knockback.knock(slime.actor, at(0, 0, 1), false, 20.2, "test", "test", nil)
			Expect.equal(num(slime, "hTier"), 1, "the light hit landed")
			run(all, 20.2, 20.25)
			Expect.truthy(num(slime, "slEnd") <= 20.25, "the slide ended")
			Expect.truthy(slime.actor.root.Position.X < 20, "well short of the full slide")
			Expect.truthy(num(slime, "slRec") > 20.2, "the wobble still follows")
		end)
	end,
}
