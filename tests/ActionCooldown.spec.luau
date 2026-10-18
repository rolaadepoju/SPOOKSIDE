--!strict
-- READY or NOT READY (UX/ActionCooldownView), headless: the states, the cooldown share and its
-- final-seconds numeral, the wake, the predicted-press reconciliation (no flicker), and each
-- action's rules from the simulation's facts (Dash, Grab/Throw, the Monster Attack). The same
-- view drives every input's buttons; GameplayCooldowns.spec checks it against the real step.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)

local Shared = ReplicatedStorage.Shared
local ActionCooldownView = require(Shared.UX.ActionCooldownView)
local AttackCatalog = require(Shared.Catalog.AttackCatalog)
local InputGlyphs = require(Shared.UX.InputGlyphs)
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)
local MotionPolicy = require(Shared.UX.MotionPolicy)

local View = ActionCooldownView
type Input = ActionCooldownView.Input
type Facts = ActionCooldownView.Facts

local DASH = 1.2

local function input(now: number, ends: number, overrides: { [string]: any }?): Input
	local made: { [string]: any } = {
		now = now,
		cooldownEnd = ends,
		duration = DASH,
		available = true,
		free = true,
	}
	for key, value in overrides or {} do
		made[key] = value
	end
	return made :: any
end

local function facts(overrides: { [string]: any }?): Facts
	local made: { [string]: any } = {
		now = 100,
		inputOn = true,
		body = true,
		canAct = true,
		busy = false,
		freeAt = 0,
		dashEnd = 0,
		dashDuration = DASH,
		attackEnd = 0,
		attackDuration = 7,
		attackCarrier = "variant",
		carrying = false,
		objective = true,
		closed = false,
		held = false,
		noGrabUntil = 0,
		lockoutUntil = 0,
		lockoutDuration = 0.6,
	}
	for key, value in overrides or {} do
		made[key] = value
	end
	return made :: any
end

-- The view for one action straight from facts (a fresh tracker).
local function viewOf(id: ActionCooldownView.ActionId, f: Facts): ActionCooldownView.View
	return View.step(View.new(), View.input(id, f))
end

return {
	["a fresh action is READY; a running cooldown is COOLING with the share still to run"] = function()
		local v = View.step(View.new(), input(10, 0))
		Expect.equal(v.state, "READY")
		Expect.equal(v.fraction, 0)
		Expect.equal(v.nextCheck, nil, "nothing changes on its own")
		local memory = View.new()
		v = View.step(memory, input(10, 10 + DASH))
		Expect.equal(v.state, "COOLING")
		Expect.near(v.fraction, 1, 1e-9)
		Expect.near(v.remaining, DASH, 1e-9)
		Expect.near(v.nextCheck :: number, DASH, 1e-9, "re-checked when it ends")
		v = View.step(memory, input(10.6, 10 + DASH))
		Expect.near(v.fraction, 0.5, 1e-9)
		Expect.equal(v.episode, 1)
	end,

	["it is READY_AGAIN for a short window when the cooldown runs out, then READY"] = function()
		local memory = View.new()
		View.step(memory, input(10, 10 + DASH))
		local v = View.step(memory, input(10 + DASH, 10 + DASH))
		Expect.equal(v.state, "READY_AGAIN")
		Expect.near(v.nextCheck :: number, View.READY_AGAIN_SECONDS, 1e-9)
		Expect.equal(v.fraction, 0)
		v = View.step(memory, input(10 + DASH + View.READY_AGAIN_SECONDS + 0.01, 10 + DASH))
		Expect.equal(v.state, "READY")
		Expect.equal(v.nextCheck, nil)
		-- A tracker that only looks again long after the end does not wake late.
		local late = View.new()
		View.step(late, input(10, 10 + DASH))
		Expect.equal(View.step(late, input(20, 10 + DASH)).state, "READY")
	end,

	["only long cooldowns count their final seconds, small (3, 2, 1); Dash never does"] = function()
		local memory = View.new()
		local v = View.step(memory, input(10, 17, { duration = 7 }))
		Expect.equal(v.numeral, nil, "no number while more than FINAL_SECONDS remain")
		Expect.near(v.nextCheck :: number, 7 - View.FINAL_SECONDS, 1e-9)
		Expect.equal(View.step(memory, input(14.02, 17, { duration = 7 })).numeral, 3)
		Expect.equal(View.step(memory, input(15.02, 17, { duration = 7 })).numeral, 2)
		Expect.equal(View.step(memory, input(16.5, 17, { duration = 7 })).numeral, 1)
		local dash = View.new()
		for _, t in { 10, 10.5, 11, 11.15 } do
			Expect.equal(View.step(dash, input(t, 10 + DASH)).numeral, nil, "Dash at " .. t)
		end
		-- Every catalog attack is long enough to count down; none shows more than FINAL_SECONDS.
		for _, def in AttackCatalog.all() do
			if def.behavior == "AnimationPreview" then
				continue -- DEV ANIMATION PREVIEW rows have no cooldown (COOLDOWN = 0): nothing to count
			end
			local cooldown = AttackCatalog.number(def, "COOLDOWN")
			Expect.truthy(cooldown >= View.NUMERAL_MIN_DURATION, def.id)
			local m = View.new()
			for t = 0, cooldown, 0.1 do
				local numeral = View.step(m, input(t, cooldown, { duration = cooldown })).numeral
				Expect.truthy(numeral == nil or numeral <= View.FINAL_SECONDS, def.id)
			end
		end
	end,

	["stepping only at nextCheck walks every change: a handful of steps, never per frame"] = function()
		local memory = View.new()
		local t, ends = 10, 18 -- Rattle Apart's 8 s
		local seen: { string } = {}
		for _ = 1, 20 do
			local v = View.step(memory, input(t, ends, { duration = 8 }))
			table.insert(seen, v.state .. (if v.numeral then tostring(v.numeral) else ""))
			if not v.nextCheck then
				break
			end
			t += (v.nextCheck :: number) + 0.02
		end
		Expect.deepEqual(
			seen,
			{ "COOLING", "COOLING3", "COOLING2", "COOLING1", "READY_AGAIN", "READY" }
		)
	end,

	["a press while ready is PRESSED until the simulation answers; its cooldown follows at once"] = function()
		local memory = View.new()
		Expect.equal(View.step(memory, input(10, 0)).state, "READY")
		View.press(memory, 10)
		local v = View.step(memory, input(10, 0))
		Expect.equal(v.state, "PRESSED")
		Expect.near(v.nextCheck :: number, View.PRESS_WINDOW, 1e-9)
		-- The predicted step one frame later: COOLING from (almost) full, never a READY between.
		v = View.step(memory, input(10 + 1 / 60, 10 + 1 / 60 + DASH))
		Expect.equal(v.state, "COOLING")
		Expect.near(v.fraction, 1, 1e-9)
		Expect.equal(v.episode, 1)
	end,

	["a press the simulation ignores falls back to READY when the press window closes"] = function()
		local memory = View.new()
		View.press(memory, 10)
		Expect.equal(View.step(memory, input(10, 0)).state, "PRESSED")
		local v = View.step(memory, input(10 + View.PRESS_WINDOW + 0.01, 0))
		Expect.equal(v.state, "READY", "no wake: nothing cooled")
	end,

	["spam pressed during a cooldown never shows PRESSED, then or after"] = function()
		local memory = View.new()
		View.step(memory, input(10, 10 + DASH))
		View.press(memory, 10.5)
		Expect.equal(View.step(memory, input(10.5, 10 + DASH)).state, "COOLING")
		View.press(memory, 11.1)
		local v = View.step(memory, input(10 + DASH + 0.01, 10 + DASH))
		Expect.equal(v.state, "READY_AGAIN")
	end,

	["a predicted cooldown the server re-times keeps its episode (the wipe never restarts)"] = function()
		local memory = View.new()
		local v = View.step(memory, input(10, 11.2))
		local episode = v.episode
		v = View.step(memory, input(10.05, 11.2 + 2 / 60)) -- the server took it two frames later
		Expect.equal(v.episode, episode)
		Expect.near(v.endsAt, 11.2 + 2 / 60, 1e-9)
		v = View.step(memory, input(10.1, 11.18))
		Expect.equal(v.episode, episode)
		Expect.equal(v.state, "COOLING")
		-- A really new cooldown (the next dash) is a new episode.
		View.step(memory, input(11.3, 11.2))
		Expect.equal(View.step(memory, input(11.4, 12.6)).episode, episode + 1)
	end,

	["a predicted press the server refuses goes straight back to READY, with no wake"] = function()
		local memory = View.new()
		View.step(memory, input(10, 11.2))
		local v = View.step(memory, input(10.1, 4.0)) -- the server's older cooldown end comes back
		Expect.equal(v.state, "READY")
		Expect.equal(v.fraction, 0)
		Expect.equal(v.nextCheck, nil)
	end,

	["a running cooldown reset by the server (a fresh pick) is READY_AGAIN"] = function()
		local memory = View.new()
		View.step(memory, input(10, 17, { duration = 7 }))
		local v = View.step(memory, input(13, 0, { duration = 7 }))
		Expect.equal(v.state, "READY_AGAIN")
	end,

	["a cooldown first seen part-way shows its true share; a longer lockout counts as seen"] = function()
		-- A late snapshot, or the HUD mounted mid-cooldown.
		local v = View.step(View.new(), input(10, 10.6))
		Expect.near(v.fraction, 0.5, 1e-9)
		-- The burst lockout (2 s) on Grab, whose nominal lockout is the 0.6 s re-grab.
		local memory = View.new()
		v = View.step(memory, input(10, 12, { duration = 0.6 }))
		Expect.near(v.total, 2, 1e-9)
		Expect.near(v.fraction, 1, 1e-9)
		Expect.near(View.step(memory, input(11, 12, { duration = 0.6 })).fraction, 0.5, 1e-9)
	end,

	["context forbids → DISABLED over a cooldown; a stun never hides a running cooldown"] = function()
		local memory = View.new()
		local v = View.step(memory, input(10, 11.2, { available = false, reason = "paused" }))
		Expect.equal(v.state, "DISABLED")
		Expect.equal(v.reason, "paused")
		Expect.truthy(v.fraction > 0, "the cooldown keeps running under the veil")
		Expect.equal(v.numeral, nil)
		v = View.step(
			memory,
			input(10.2, 11.2, { free = false, reason = "stunned", freeAt = 10.5 })
		)
		Expect.equal(v.state, "COOLING", "the cooldown already says NOT READY")
		v = View.step(memory, input(12, 11.2, { free = false, reason = "stunned", freeAt = 12.3 }))
		Expect.equal(v.state, "DISABLED")
		Expect.equal(v.reason, "stunned")
		Expect.near(v.nextCheck :: number, 0.3, 1e-9, "re-checked when the stun lifts")
		-- A press while disabled is not a pending press later.
		local pressed = View.new()
		View.press(pressed, 20)
		Expect.equal(View.step(pressed, input(20, 0, { free = false })).state, "DISABLED")
		Expect.equal(View.step(pressed, input(20.05, 0)).state, "READY")
	end,

	["Dash and the attack: off with a menu open or no body; a stun, a ragdoll or the body's own attack disables them"] = function()
		for _, id in { "Dash", "MonsterAttack" } :: { ActionCooldownView.ActionId } do
			Expect.equal(viewOf(id, facts()).state, "READY", id)
			local v = viewOf(id, facts({ inputOn = false }))
			Expect.equal(v.state, "DISABLED", id)
			Expect.equal(v.reason, "paused", id)
			Expect.equal(viewOf(id, facts({ body = false })).reason, "nobody", id)
			v = viewOf(id, facts({ canAct = false, freeAt = 100.3 }))
			Expect.equal(v.state, "DISABLED", id)
			Expect.equal(v.reason, "stunned", id)
			v = viewOf(id, facts({ busy = true }))
			Expect.equal(v.state, "DISABLED", id)
			Expect.equal(v.reason, "busy", id)
		end
		Expect.equal(viewOf("Dash", facts({ dashEnd = 100.5 })).state, "COOLING")
		Expect.equal(viewOf("MonsterAttack", facts({ attackEnd = 104 })).state, "COOLING")
		local noAttack = facts()
		noAttack.attackCarrier = nil -- a body whose monster has no attack
		Expect.equal(viewOf("MonsterAttack", noAttack).reason, "noAttack")
	end,

	["an attack blocked while carrying is DISABLED for its carrier only (the catalog's carrier rule)"] = function()
		for _, rule in { "normal", "variant", "dropsPumpkin" } do
			Expect.equal(
				viewOf("MonsterAttack", facts({ attackCarrier = rule, carrying = true })).state,
				"READY",
				rule
			)
		end
		local blocked =
			viewOf("MonsterAttack", facts({ attackCarrier = "blocked", carrying = true }))
		Expect.equal(blocked.state, "DISABLED")
		Expect.equal(blocked.reason, "carrying")
		Expect.equal(
			viewOf("MonsterAttack", facts({ attackCarrier = "blocked", carrying = false })).state,
			"READY"
		)
		-- Every catalog attack uses a carrier rule the view knows.
		local known = { normal = true, variant = true, dropsPumpkin = true, blocked = true }
		for _, def in AttackCatalog.all() do
			Expect.truthy(known[def.carrier], def.id .. " carrier rule " .. def.carrier)
		end
	end,

	["Grab reads THROW while carrying: no cooldown, no stun check, only the menu stops it"] = function()
		local v = viewOf("GrabThrow", facts({ carrying = true, held = true }))
		Expect.equal(v.state, "CONTEXT")
		Expect.equal(v.context, View.THROW)
		v = viewOf("GrabThrow", facts({ carrying = true, held = true, canAct = false }))
		Expect.equal(v.state, "CONTEXT", "Objective.grabInput throws without a canAct check")
		v = viewOf("GrabThrow", facts({ carrying = true, held = true, lockoutUntil = 101 }))
		Expect.equal(v.state, "CONTEXT", "the re-grab lockout is not a throw cooldown")
		v = viewOf("GrabThrow", facts({ carrying = true, held = true, inputOn = false }))
		Expect.equal(v.state, "DISABLED")
		-- Throw → Grab: the press that threw is answered by the context change, no PRESSED left.
		local memory = View.new()
		View.step(memory, View.input("GrabThrow", facts({ carrying = true, held = true })))
		View.press(memory, 100)
		local after = View.step(memory, View.input("GrabThrow", facts({ lockoutUntil = 100.6 })))
		Expect.equal(after.state, "COOLING")
		Expect.equal(after.context, nil)
	end,

	["Grab is DISABLED with no pumpkin, outside Live, or when someone else holds it"] = function()
		Expect.equal(viewOf("GrabThrow", facts()).state, "READY")
		Expect.equal(viewOf("GrabThrow", facts({ objective = false })).reason, "noPumpkin")
		Expect.equal(viewOf("GrabThrow", facts({ closed = true })).reason, "closed")
		local held = viewOf("GrabThrow", facts({ held = true }))
		Expect.equal(held.state, "DISABLED")
		Expect.equal(held.reason, "held")
		Expect.equal(viewOf("GrabThrow", facts({ canAct = false })).reason, "stunned")
	end,

	["the re-grab lockout and a burst cool Grab; reach never dims it"] = function()
		local v = viewOf("GrabThrow", facts({ lockoutUntil = 100.6 }))
		Expect.equal(v.state, "COOLING")
		Expect.near(v.fraction, 1, 1e-9)
		v = viewOf("GrabThrow", facts({ noGrabUntil = 100.5 }))
		Expect.equal(v.state, "COOLING", "pumpkin just burst: nobody may grab yet")
		v = viewOf("GrabThrow", facts({ noGrabUntil = 100.5, lockoutUntil = 102 }))
		Expect.near(v.remaining, 2, 1e-9, "the burst carrier's longer lockout")
		Expect.near(v.total, 2, 1e-9)
		-- Facts carry no distance at all: how far the pumpkin is, the world shows.
		Expect.equal((facts() :: any).distance, nil)
	end,

	["one model serves every action on every input; the client watches the right attributes"] = function()
		local actions: { [string]: boolean } = {}
		for _, id in View.ACTIONS do
			actions[id] = true
			Expect.truthy(View.HELD[id], id .. " has a held flag")
			Expect.truthy(table.find(View.BODY_ATTRIBUTES, View.HELD[id]), id)
		end
		for _, list in { InputGlyphs.ACTION_ROW, InputGlyphs.TOUCH_ACTIONS } do
			Expect.equal(#list, #View.ACTIONS)
			for _, id in list do
				Expect.truthy(actions[id], id)
			end
		end
		for _, name in { "dCd", "abCd", "lockEnd", "stunEnd", "ragEnd", "hStart", "mon", "atk" } do
			Expect.truthy(table.find(View.BODY_ATTRIBUTES, name), name)
		end
		for _, name in { "holder", "locked", "noGrab" } do
			Expect.truthy(table.find(View.PUMPKIN_ATTRIBUTES, name), name)
		end
		-- Every playable monster's attack is one the catalog times.
		for _, monster in MonsterCatalog.playable() do
			local attack = monster.starterAttack and AttackCatalog.get(monster.starterAttack)
			Expect.truthy(attack, monster.id)
		end
	end,

	["READY AGAIN is a small Candle Wake; Reduced Motion makes it a short fade"] = function()
		local full = MotionPolicy.plan("wake", false, false)
		Expect.equal(full.mode, "full")
		Expect.truthy(full.seconds <= 0.25, "small and quick")
		local reduced = MotionPolicy.plan("wake", true, false)
		Expect.equal(reduced.mode, "fade")
		Expect.truthy(reduced.seconds <= 0.12)
		Expect.equal(MotionPolicy.plan("wake", true, true).mode, "fade", "never a flash")
		Expect.truthy(View.READY_AGAIN_SECONDS <= 0.5, "a short window, not a lingering glow")
	end,
}
