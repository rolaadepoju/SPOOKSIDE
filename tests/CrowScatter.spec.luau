--!strict
-- Crow Scatter (the Scarecrow's attack, LAUNCH-LOCKED 2026-10-18), headless over the production
-- step (tests/AbilityBodies). Bodies stand still; every rule reads attributes, positions and time.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AbilityBodies = require(script.Parent.AbilityBodies)
local Expect = require(script.Parent.Expect)

local Shared = ReplicatedStorage.Shared
local Gameplay = Shared.Gameplay
local Actor = require(Gameplay.Actor)
local AttackCatalog = require(Shared.Catalog.AttackCatalog)
local Config = require(Gameplay.Config)
local CrowScatter = require(Gameplay.AttackBehaviors.CrowScatter)
local Modifiers = require(Gameplay.Modifiers)

local DT = AbilityBodies.DT
local DEF = AttackCatalog.get("crow_scatter") :: AttackCatalog.AttackDef
local body, num, at = AbilityBodies.body, AbilityBodies.num, AbilityBodies.at
local withWorld, run, press, tick =
	AbilityBodies.withWorld, AbilityBodies.run, AbilityBodies.press, AbilityBodies.tick

-- The zone from a Scarecrow at the origin facing +X: centre (14, 0, 0), live 20.65 .. 23.15.
local LIVE_FROM = 20 + 0.3 + 14 / 40
local LIVE_TO = LIVE_FROM + 2.5

return {
	["the LAUNCH-LOCKED values: 9 s, 0.3 s windup, 14 studs, r6 for 2.5 s, x0.75, grab 7 -> 5"] = function()
		local t = DEF.tunables
		Expect.equal(DEF.behavior, "CrowScatter")
		Expect.equal(DEF.monster, "scarecrow")
		Expect.equal(DEF.carrier, "normal")
		Expect.equal(t.COOLDOWN, 9)
		Expect.equal(t.WINDUP, 0.3)
		Expect.equal(t.DISTANCE, 14)
		Expect.equal(t.FLOCK_SPEED, 40)
		Expect.equal(t.RADIUS, 6)
		Expect.equal(t.DURATION, 2.5)
		Expect.equal(t.MOVE_MULT, 0.75)
		Expect.equal(t.DASH_MULT, 0.75)
		Expect.equal(t.GRAB_RANGE, 5)
		Expect.near(CrowScatter.flightTime(DEF), 0.35, 1e-9, "0.35 s at 40 studs/s")
		Expect.near(Config.WALK_SPEED * 0.75, 12, 1e-9, "12 studs/s inside")
		Expect.near(Config.DASH_SPEED * Config.DASH_DURATION * 0.75, 9.45, 1e-9, "Dash ~9.5 studs")
		-- No hit, push or stun in the data.
		for _, absent in { "HEAVY", "OUTER_PUSH", "IMPULSE", "HIT_RADIUS", "STUN" } do
			Expect.equal(t[absent], nil, absent)
		end
	end,

	["placement is fixed at the press: 14 studs along the aim, telegraphed before it exists"] = function()
		local crow = body("scarecrow", 1, at(0))
		local all = { crow }
		withWorld(all, nil, function()
			local t = press(all, crow, 20)
			Expect.truthy(Actor.abilityBusy(crow.actor, t), "Dash locked in the windup")
			local centre = crow.model:GetAttribute("csPos") :: Vector3
			Expect.near(centre.X, 14, 1e-9)
			Expect.near(centre.Z, 0, 1e-9)
			-- Turning during the windup does not move it.
			crow.actor.root.CFrame = CFrame.lookAt(at(0), at(0, 0, 1))
			run(all, t, 20.4)
			local still = crow.model:GetAttribute("csPos") :: Vector3
			Expect.near(still.X, 14, 1e-9, "locked at the press")
			Expect.near(num(crow, "abCd"), 29, 1e-9, "cooldown 9 s")
			Expect.near(num(crow, "csFired"), 20.3, DT, "the flock leaves after the windup")
			Expect.near(num(crow, "csStart"), LIVE_FROM, DT, "and settles 0.35 s later")
			Expect.near(num(crow, "csEnd"), LIVE_TO, DT, "for 2.5 s")
			Expect.falsy(Actor.abilityBusy(crow.actor, 20.4), "free once the flock leaves")
		end)
	end,

	["inside the zone others walk x0.75; outside or before / after it, full speed"] = function()
		local crow = body("scarecrow", 1, at(0))
		local inside = body("witch", 2, at(14, 0, 5.5))
		local outside = body("ghost", 3, at(14, 0, 6.5))
		local all = { crow, inside, outside }
		withWorld(all, nil, function()
			local t = press(all, crow, 20)
			run(all, t, LIVE_FROM - 2 * DT)
			Expect.near(inside.actor.humanoid.WalkSpeed, 16, 1e-9, "not yet: the flock is flying")
			run(all, LIVE_FROM - 2 * DT, LIVE_FROM + 2 * DT)
			Expect.near(inside.actor.humanoid.WalkSpeed, 12, 1e-9, "slowed inside r6")
			Expect.near(outside.actor.humanoid.WalkSpeed, 16, 1e-9, "6.5 studs is outside")
			Expect.truthy(Modifiers.crowSlowed(inside.actor, LIVE_FROM + DT))
			run(all, LIVE_FROM + 2 * DT, LIVE_TO + 4 * DT)
			Expect.near(inside.actor.humanoid.WalkSpeed, 16, 1e-9, "the zone is gone")
			-- No hit, no push, no stun on anyone.
			for _, b in all do
				Expect.equal(num(b, "hTier"), 0)
				Expect.equal(num(b, "stunEnd"), 0)
			end
		end)
	end,

	["immunity: every Scarecrow ignores crow zones (walk, Dash and grab range)"] = function()
		local crow = body("scarecrow", 1, at(0))
		local otherCrow = body("scarecrow", 2, at(14, 0, 2))
		local all = { crow, otherCrow }
		withWorld(all, nil, function()
			local t = press(all, crow, 20)
			run(all, t, LIVE_FROM + 2 * DT)
			Expect.near(otherCrow.actor.humanoid.WalkSpeed, 16, 1e-9)
			Expect.near(Modifiers.dashScale(otherCrow.actor, LIVE_FROM + DT), 1, 1e-9)
			Expect.near(Modifiers.grabRange(otherCrow.actor, at(14), 7, LIVE_FROM + DT), 7, 1e-9)
		end)
	end,

	["Dash inside the zone runs at x0.75 (about 9.5 studs instead of 12.6)"] = function()
		local crow = body("scarecrow", 1, at(0))
		local dasher = body("witch", 2, at(14))
		local all = { crow, dasher }
		withWorld(all, nil, function()
			local t = press(all, crow, 20)
			run(all, t, LIVE_FROM + DT)
			Expect.near(Modifiers.dashScale(dasher.actor, LIVE_FROM + DT), 0.75, 1e-9)
			Expect.near(Modifiers.dashScale(dasher.actor, LIVE_TO + DT), 1, 1e-9, "after it")
			Expect.near(Modifiers.dashScale(crow.actor, LIVE_FROM + DT), 1, 1e-9, "the caster")
		end)
	end,

	["a loose pumpkin inside the zone: grab range 5 for others, 7 for the Scarecrow"] = function()
		local crow = body("scarecrow", 1, at(20)) -- 6 studs from the pumpkin
		local grabber = body("witch", 2, at(14, 0, 6)) -- 6 studs from the pumpkin
		local all = { crow, grabber }
		local obj = AbilityBodies.pumpkin(0, at(14))
		withWorld(all, obj, function()
			-- A zone placed by hand around the pumpkin (the caster's own attributes).
			crow.model:SetAttribute("csPos", at(14))
			crow.model:SetAttribute("csStart", 30)
			crow.model:SetAttribute("csEnd", 32.5)
			grabber.held.Grab = true
			tick(all, 31)
			grabber.held.Grab = false
			tick(all, 31 + DT)
			Expect.equal(obj.part:GetAttribute("holder"), 0, "6 studs is out of the cut range")
			Expect.near(Modifiers.grabRange(grabber.actor, at(14), 7, 31), 5, 1e-9)
			crow.held.Grab = true
			tick(all, 31 + 2 * DT)
			crow.held.Grab = false
			Expect.equal(obj.part:GetAttribute("holder"), 1, "the Scarecrow reaches 6 studs")
		end)
		-- Outside a zone the normal range holds.
		local grabber2 = body("witch", 2, at(14, 0, 6))
		local obj2 = AbilityBodies.pumpkin(0, at(14))
		withWorld({ grabber2 }, obj2, function()
			grabber2.held.Grab = true
			tick({ grabber2 }, 31)
			Expect.equal(obj2.part:GetAttribute("holder"), 2, "7 studs without crows")
		end)
	end,

	["slows never stack: a wrapped body in the zone moves at the stronger slow only"] = function()
		local crow = body("scarecrow", 1, at(0))
		local victim = body("witch", 2, at(14))
		local all = { crow, victim }
		withWorld(all, nil, function()
			local t = press(all, crow, 20)
			run(all, t, LIVE_FROM + DT)
			victim.model:SetAttribute("twEnd", LIVE_TO)
			victim.model:SetAttribute("twMult", 0.65)
			tick(all, LIVE_FROM + 2 * DT)
			Expect.near(victim.actor.humanoid.WalkSpeed, 16 * 0.65, 1e-9, "the wrap, not 0.49")
		end)
	end,

	["counterplay: a hit in the windup cancels the cast; no zone appears"] = function()
		local crow = body("scarecrow", 1, at(0))
		local victim = body("witch", 2, at(14))
		local all = { crow, victim }
		withWorld(all, nil, function()
			local t = press(all, crow, 20)
			crow.model:SetAttribute("stunEnd", t + 0.4)
			run(all, t, 22)
			Expect.equal(num(crow, "csAt"), 0)
			Expect.equal(num(crow, "csStart"), 0, "no zone")
			Expect.near(victim.actor.humanoid.WalkSpeed, 16, 1e-9)
		end)
	end,

	["a carrying Scarecrow may cast (normal): it keeps the pumpkin"] = function()
		local crow = body("scarecrow", 1, at(0))
		local all = { crow }
		local obj = AbilityBodies.pumpkin(1)
		withWorld(all, obj, function()
			local t = press(all, crow, 20)
			run(all, t, LIVE_FROM + DT)
			Expect.truthy(num(crow, "csStart") > 0, "the zone was placed")
			Expect.equal(obj.part:GetAttribute("holder"), 1)
		end)
	end,
}
