--!strict
-- Keep the Pumpkin core rules. The Lit Fuse and grab cases replay the greybox's recorded
-- mechanical results (docs/greybox/monster-abilities.md, "Lit Fuse").
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)

local GrabArbiter = require(Shared.Pumpkin.GrabArbiter)
local KeepThePumpkin = require(Shared.Modes.KeepThePumpkin)
local LitFuse = require(Shared.Pumpkin.LitFuse)
local PossessionTracker = require(Shared.Pumpkin.PossessionTracker)

local FUSE = { FUSE_TIME = KeepThePumpkin.FUSE_TIME, FUSE_PERSIST = KeepThePumpkin.FUSE_PERSIST }

local function hold(state: LitFuse.State, seconds: number, rate: number?): boolean
	local burst = false
	for _ = 1, math.floor(seconds * 60 + 0.5) do
		burst = LitFuse.advance(state, 1 / 60, rate or 1, FUSE) or burst
		if burst then
			break
		end
	end
	return burst
end

local function request(overrides: { [string]: any }): GrabArbiter.Request
	local base: { [string]: any } = {
		now = 10,
		hasObjective = true,
		held = false,
		noGrabUntil = 0,
		lockoutUntil = 0,
		canAct = true,
		distance = 3,
		range = KeepThePumpkin.GRAB_RANGE,
	}
	for key, value in overrides do
		base[key] = value
	end
	return base :: any
end

return {
	["first grab starts a fresh fuse"] = function()
		local fuse = LitFuse.new()
		Expect.equal(LitFuse.setHolder(fuse, 1, 0, FUSE), "fresh")
		Expect.equal(fuse.heat, 0)
	end,

	["self re-grab within the persist window restores heat"] = function()
		local fuse = LitFuse.new()
		LitFuse.setHolder(fuse, 1, 0, FUSE)
		hold(fuse, 4)
		LitFuse.setHolder(fuse, 0, 4, FUSE)
		Expect.equal(LitFuse.setHolder(fuse, 1, 4.8, FUSE), "restored")
		Expect.near(fuse.heat, 4, 0.02)
	end,

	["self re-grab after the window starts fresh"] = function()
		local fuse = LitFuse.new()
		LitFuse.setHolder(fuse, 1, 0, FUSE)
		hold(fuse, 4)
		LitFuse.setHolder(fuse, 0, 4, FUSE)
		Expect.equal(LitFuse.setHolder(fuse, 1, 7.6, FUSE), "fresh")
		Expect.equal(fuse.heat, 0)
	end,

	["a different carrier always starts fresh"] = function()
		local fuse = LitFuse.new()
		LitFuse.setHolder(fuse, 1, 0, FUSE)
		hold(fuse, 5)
		LitFuse.setHolder(fuse, 0, 5, FUSE)
		Expect.equal(LitFuse.setHolder(fuse, 2, 5.1, FUSE), "fresh")
		Expect.equal(fuse.heat, 0)
	end,

	["repeated quick self-throws keep accumulating until a burst"] = function()
		local fuse = LitFuse.new()
		local now = 0
		local burst = false
		for _ = 1, 10 do
			LitFuse.setHolder(fuse, 1, now, FUSE)
			burst = hold(fuse, 2)
			now += 2
			if burst then
				break
			end
			LitFuse.setHolder(fuse, 0, now, FUSE)
			now += 0.5
		end
		Expect.truthy(burst, "expected the accumulated fuse to burst")
	end,

	["burst at FUSE_TIME, and the burster's heat is never restored"] = function()
		local fuse = LitFuse.new()
		LitFuse.setHolder(fuse, 1, 0, FUSE)
		Expect.falsy(hold(fuse, FUSE.FUSE_TIME - 0.1))
		Expect.truthy(hold(fuse, 0.2))
		LitFuse.burst(fuse)
		Expect.equal(fuse.holder, 0)
		Expect.equal(LitFuse.setHolder(fuse, 1, 9.5, FUSE), "fresh")
	end,

	["a phased Ghost heats the fuse twice as fast"] = function()
		local fuse = LitFuse.new()
		LitFuse.setHolder(fuse, 1, 0, FUSE)
		hold(fuse, 1, 2)
		Expect.near(fuse.heat, 2, 0.02)
		Expect.near(LitFuse.fraction(fuse, FUSE), 2 / FUSE.FUSE_TIME, 0.01)
	end,

	["prune drops records that can no longer be restored"] = function()
		local fuse = LitFuse.new()
		LitFuse.setHolder(fuse, 1, 0, FUSE)
		LitFuse.setHolder(fuse, 0, 1, FUSE)
		LitFuse.prune(fuse, 10, FUSE)
		Expect.equal(next(fuse.records), nil)
	end,

	["grab denials follow the proven priority"] = function()
		Expect.equal(GrabArbiter.denial(request({})), nil)
		Expect.equal(GrabArbiter.denial(request({ hasObjective = false })), "no objective")
		-- Outside Live the pumpkin is locked, ahead of every other reason (intro safety).
		Expect.equal(
			GrabArbiter.denial(request({ closed = true, held = true, distance = 99 })),
			"match not live"
		)
		Expect.equal(GrabArbiter.denial(request({ closed = false })), nil)
		Expect.equal(GrabArbiter.denial(request({ held = true, distance = 99 })), "already held")
		Expect.equal(
			GrabArbiter.denial(request({ noGrabUntil = 11, lockoutUntil = 11 })),
			"pumpkin just burst"
		)
		Expect.equal(GrabArbiter.denial(request({ lockoutUntil = 10.5 })), "lockout")
		Expect.equal(GrabArbiter.denial(request({ canAct = false })), "stunned/ragdolled")
		Expect.equal(GrabArbiter.denial(request({ distance = 7.01 })), "out of range")
	end,

	["closest grabber wins regardless of order"] = function()
		local a = { { id = 4, distance = 2 }, { id = 9, distance = 1.5 }, { id = 1, distance = 6 } }
		local b = { a[3], a[1], a[2] }
		Expect.equal(GrabArbiter.pickWinner(a, 100, KeepThePumpkin.GRAB_TIE_EPSILON), 9)
		Expect.equal(GrabArbiter.pickWinner(b, 100, KeepThePumpkin.GRAB_TIE_EPSILON), 9)
	end,

	["ties are a deterministic, order-independent coin flip among the tied"] = function()
		local eps = KeepThePumpkin.GRAB_TIE_EPSILON
		local seen: { [number]: boolean } = {}
		for step = 1, 64 do
			local forward =
				{ { id = 3, distance = 2 }, { id = 7, distance = 2.01 }, { id = 5, distance = 9 } }
			local backward = { forward[3], forward[2], forward[1] }
			local winner = GrabArbiter.pickWinner(forward, step, eps)
			Expect.equal(GrabArbiter.pickWinner(backward, step, eps), winner, "order independence")
			Expect.truthy(winner == 3 or winner == 7, "only tied candidates can win")
			seen[winner] = true
		end
		Expect.truthy(seen[3] and seen[7], "both tied candidates should win some steps")
	end,

	["possession scores, longest possession and steals"] = function()
		local t = PossessionTracker.new()
		Expect.equal(PossessionTracker.gain(t, 1, 0, KeepThePumpkin), "recovery")
		for _ = 1, 300 do
			PossessionTracker.tick(t, 1 / 60)
		end
		PossessionTracker.release(t, 5, "forcedDrop", 2, nil, KeepThePumpkin)
		Expect.equal(PossessionTracker.gain(t, 2, 6, KeepThePumpkin), "steal")
		PossessionTracker.release(t, 7, "throw", nil, 0.9, KeepThePumpkin)
		Expect.equal(PossessionTracker.gain(t, 1, 7.5, KeepThePumpkin), "grab")
		PossessionTracker.finish(t, 8)

		local one = PossessionTracker.stats(t, 1)
		local two = PossessionTracker.stats(t, 2)
		Expect.near(one.score, 5, 0.01)
		Expect.near(one.longestPossession, 5, 0.01)
		Expect.equal(one.timesDropped, 1)
		Expect.equal(two.forcedDrops, 1)
		Expect.equal(two.steals, 1)
		Expect.equal(two.chargedThrows, 1)
		Expect.equal(one.grabs, 2)
	end,

	["picking up your own forced drop is not a steal"] = function()
		local t = PossessionTracker.new()
		PossessionTracker.gain(t, 1, 0, KeepThePumpkin)
		PossessionTracker.release(t, 1, "forcedDrop", 2, nil, KeepThePumpkin)
		Expect.equal(PossessionTracker.gain(t, 1, 1.5, KeepThePumpkin), "grab")
		Expect.equal(PossessionTracker.stats(t, 1).steals, 0)
	end,

	["the fuse is presented as four stages, rising with heat, never as a number"] = function()
		Expect.equal(LitFuse.stage(0), 0, "cold")
		Expect.equal(LitFuse.stage(0.01), 0)
		Expect.equal(LitFuse.stage(0.3), 1, "warming")
		Expect.equal(LitFuse.stage(0.6), 2, "hot")
		Expect.equal(LitFuse.stage(0.95), 3, "about to burst")
		Expect.equal(LitFuse.stage(1), 3)
		local last = 0
		for i = 0, 100 do
			local stage = LitFuse.stage(i / 100)
			Expect.truthy(stage >= last, "never falls as heat rises")
			last = stage
		end
	end,
}
