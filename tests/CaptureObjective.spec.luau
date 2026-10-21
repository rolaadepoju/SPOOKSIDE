--!strict
-- Capture the Pumpkin objective state machine: grabs, steals, returns, captures, the Candle,
-- Jostle/Fumble, Last Stand and overtime bounds, credit gates and same-step ordering.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)

local CaptureObjective = require(Shared.Modes.CaptureObjective)
local CaptureThePumpkin = require(Shared.Modes.CaptureThePumpkin)

local RULES = CaptureThePumpkin
-- Team 1: players 11, 12. Team 2: players 21, 22. Pumpkin N belongs to team N.
local function fresh(rules: any?): any
	return CaptureObjective.new(rules or RULES, 2)
end

local function step(state: any, now: number): { { [string]: any } }
	CaptureObjective.step(state, now)
	return CaptureObjective.drainEvents(state)
end

local function find(events: { { [string]: any } }, kind: string): { [string]: any }?
	for _, event in events do
		if event.kind == kind then
			return event
		end
	end
	return nil
end

local function count(
	events: { { [string]: any } },
	kind: string,
	field: string?,
	value: any?
): number
	local n = 0
	for _, event in events do
		if event.kind == kind and (field == nil or event[field] == value) then
			n += 1
		end
	end
	return n
end

local function stat(state: any, userId: number, key: string): number
	local row = CaptureObjective.result(state).modeStats[userId]
	return if row then (row :: any)[key] else 0
end

local function steal(state: any, owner: number, userId: number, team: number, now: number)
	Expect.truthy(CaptureObjective.grab(state, owner, userId, team, now, "stand"))
	return step(state, now)
end

-- Team 1's player 11 steals pumpkin 2 at `t` and takes it `distance` studs away.
local function stealAndRun(state: any, t: number, distance: number?)
	steal(state, 2, 11, 1, t)
	CaptureObjective.moved(state, 2, distance or 25, t)
	step(state, t)
end

local function pumpkin(state: any, owner: number): { [string]: any }
	return CaptureObjective.snapshot(state).pumpkins[owner]
end

local function walk(value: any, path: string)
	local kind = typeof(value)
	if kind == "function" or kind == "userdata" or kind == "thread" then
		error("snapshot holds a non-plain value at " .. path)
	elseif kind == "table" then
		Expect.equal(getmetatable(value), nil, path .. " metatable")
		for key, inner in value do
			walk(inner, path .. "." .. tostring(key))
		end
	end
end

return {
	["steal: an enemy grabs the home pumpkin, the Candle starts and protection is on"] = function()
		local state = fresh()
		local events = steal(state, 2, 11, 1, 5)
		Expect.equal(CaptureObjective.pumpkinState(state, 2), "CARRIED")
		Expect.truthy(find(events, "PumpkinStolen"))
		Expect.equal(CaptureObjective.carrying(state, 11), 2)
		local snap = pumpkin(state, 2)
		Expect.equal(snap.carrier, 11)
		Expect.near(snap.candleEndsAt, 65, 1e-9, "candle 60 s from the steal")
		Expect.near(snap.protectedUntil, 5.8, 1e-9, "pickup protection 0.8 s")
		Expect.equal(CaptureObjective.pumpkinState(state, 1), "HOME")
	end,

	["grab legality: own home pumpkin, double carry, carried, rearming, returning"] = function()
		local state = fresh()
		local ok, why = CaptureObjective.canGrab(state, 1, 12, 1)
		Expect.falsy(ok)
		Expect.equal(why, "ownHome")
		steal(state, 2, 11, 1, 0)
		ok, why = CaptureObjective.canGrab(state, 2, 12, 1)
		Expect.equal(why, "carried")
		-- one carried pumpkin per player: 11 cannot take a second pumpkin
		steal(state, 1, 21, 2, 1)
		CaptureObjective.drop(state, 21, 2)
		step(state, 2) -- pumpkin 1 is loose
		ok, why = CaptureObjective.canGrab(state, 1, 12, 1)
		Expect.truthy(ok)
		Expect.equal(why, "return")
		ok, why = CaptureObjective.canGrab(state, 1, 11, 1)
		Expect.falsy(ok)
		Expect.equal(why, "alreadyCarrying", "11 already holds pumpkin 2")
	end,

	["owner grab-return sends the pumpkin home, never carried; travel then rearm blocks grabs"] = function()
		local state = fresh()
		stealAndRun(state, 0)
		CaptureObjective.drop(state, 11, 5)
		step(state, 5)
		Expect.equal(CaptureObjective.pumpkinState(state, 2), "LOOSE")
		CaptureObjective.grab(state, 2, 21, 2, 6, "loose", { distance = 30 })
		local events = step(state, 6)
		Expect.equal(CaptureObjective.pumpkinState(state, 2), "RETURNING")
		Expect.equal((find(events, "PumpkinReturned") :: any).reason, "recovered")
		Expect.equal(CaptureObjective.carrying(state, 21), nil, "the returner never carries it")
		local ok, why = CaptureObjective.canGrab(state, 2, 12, 1)
		Expect.equal(why, "returning")
		step(state, 7)
		Expect.equal(CaptureObjective.pumpkinState(state, 2), "RETURNING", "1.25 s travel")
		local home = step(state, 7.25)
		Expect.equal(CaptureObjective.pumpkinState(state, 2), "HOME_REARMING")
		Expect.near((find(home, "PumpkinHome") :: any).rearmUntil, 10.25, 1e-9, "3 s rearm")
		ok, why = CaptureObjective.canGrab(state, 2, 12, 1)
		Expect.falsy(ok)
		Expect.equal(why, "rearming")
		CaptureObjective.grab(state, 2, 12, 1, 8, "stand")
		step(state, 8)
		Expect.equal(CaptureObjective.pumpkinState(state, 2), "HOME_REARMING", "rearm blocks grabs")
		step(state, 10.3)
		Expect.equal(CaptureObjective.pumpkinState(state, 2), "HOME")
		ok = CaptureObjective.canGrab(state, 2, 12, 1)
		Expect.truthy(ok)
	end,

	["a loose pumpkin nobody grabs returns after 12 s"] = function()
		local state = fresh()
		stealAndRun(state, 0)
		CaptureObjective.drop(state, 11, 4)
		step(state, 4)
		step(state, 15.9)
		Expect.equal(CaptureObjective.pumpkinState(state, 2), "LOOSE")
		local events = step(state, 16)
		Expect.equal((find(events, "PumpkinReturned") :: any).reason, "idle")
	end,

	["throw and catch: LOOSE in flight, a teammate catch continues the same Candle"] = function()
		local state = fresh()
		steal(state, 2, 11, 1, 0)
		local candle = pumpkin(state, 2).candleEndsAt
		CaptureObjective.throw(state, 11, 10, 0.5)
		step(state, 10)
		Expect.equal(CaptureObjective.pumpkinState(state, 2), "LOOSE")
		Expect.truthy(pumpkin(state, 2).inFlight)
		CaptureObjective.grab(state, 2, 12, 1, 11, "catch")
		local events = step(state, 11)
		Expect.equal((find(events, "PumpkinPickedUp") :: any).from, "catch")
		Expect.equal(pumpkin(state, 2).carrier, 12)
		Expect.equal(pumpkin(state, 2).candleEndsAt, candle, "throw/catch never reset the Candle")
		Expect.equal(count(events, "PumpkinStolen"), 0, "a catch is a pickup, not a steal")
	end,

	["the Candle is per away-run: handoffs, drops and re-pickups cannot reset it"] = function()
		local state = fresh()
		steal(state, 2, 11, 1, 0)
		CaptureObjective.drop(state, 11, 20)
		step(state, 20)
		CaptureObjective.grab(state, 2, 12, 1, 25, "loose")
		step(state, 25)
		CaptureObjective.throw(state, 12, 40)
		step(state, 40)
		CaptureObjective.grab(state, 2, 11, 1, 45, "catch")
		step(state, 45)
		Expect.near(pumpkin(state, 2).candleEndsAt, 60, 1e-9)
		local warn = step(state, 50)
		Expect.near((find(warn, "CandleWarning") :: any).secondsLeft, 10, 1e-9)
		Expect.equal(count(step(state, 55), "CandleWarning"), 0, "the warning fires once")
		local events = step(state, 60)
		Expect.equal((find(events, "PumpkinReturned") :: any).reason, "candle")
		Expect.equal(CaptureObjective.pumpkinState(state, 2), "RETURNING")
		Expect.equal(CaptureObjective.carrying(state, 11), nil, "the carrier is released")
		-- a new steal after the pumpkin is home again starts a NEW run
		step(state, 61.25)
		step(state, 64.3)
		steal(state, 2, 12, 1, 70)
		Expect.near(pumpkin(state, 2).candleEndsAt, 130, 1e-9)
	end,

	["capture: the carrier in their own Hearth scores, the pumpkin goes home and rearms 6 s"] = function()
		local state = fresh()
		stealAndRun(state, 0)
		CaptureObjective.inHearth(state, 11, 10)
		local events = step(state, 10)
		local captured = find(events, "Captured") :: any
		Expect.equal(captured.team, 1)
		Expect.equal(captured.carrier, 11)
		Expect.equal(CaptureObjective.snapshot(state).scores[1], 1)
		Expect.equal(CaptureObjective.pumpkinState(state, 2), "RETURNING")
		local returned = find(events, "PumpkinReturned") :: any
		Expect.equal(returned.reason, "scored")
		Expect.equal(CaptureObjective.carrying(state, 11), nil)
		local home = step(state, 11.25)
		Expect.near((find(home, "PumpkinHome") :: any).rearmUntil, 17.25, 1e-9)
		Expect.equal(CaptureObjective.pumpkinState(state, 2), "HOME_REARMING")
		step(state, 17.3)
		Expect.equal(CaptureObjective.pumpkinState(state, 2), "HOME")
	end,

	["a loose pumpkin in a Hearth, or a carrier outside it, never captures"] = function()
		local state = fresh()
		stealAndRun(state, 0)
		step(state, 10) -- not reported in a Hearth
		Expect.equal(CaptureObjective.snapshot(state).scores[1], 0)
		CaptureObjective.drop(state, 11, 11)
		CaptureObjective.inHearth(state, 11, 11)
		step(state, 11)
		Expect.equal(CaptureObjective.snapshot(state).scores[1], 0)
	end,

	["pending capture waits for the own pumpkin and fires on the first step it is home"] = function()
		local state = fresh()
		steal(state, 1, 21, 2, 0) -- team 2 holds pumpkin 1 (team 1's own pumpkin is away)
		stealAndRun(state, 1) -- team 1's 11 takes pumpkin 2
		CaptureObjective.inHearth(state, 11, 2)
		local events = step(state, 2)
		Expect.equal(count(events, "CapturePending"), 1)
		Expect.equal(CaptureObjective.snapshot(state).scores[1], 0)
		CaptureObjective.inHearth(state, 11, 3)
		Expect.equal(count(step(state, 3), "CapturePending"), 0, "reported once")
		-- team 2's carrier loses pumpkin 1; team 1's 12 grab-returns it
		CaptureObjective.drop(state, 21, 4)
		step(state, 4)
		CaptureObjective.inHearth(state, 11, 5)
		CaptureObjective.grab(state, 1, 12, 1, 5, "loose", { distance = 30 })
		local ret = step(state, 5)
		Expect.equal(
			CaptureObjective.snapshot(state).scores[1],
			0,
			"returning still counts as away"
		)
		Expect.truthy(find(ret, "PumpkinReturned"))
		-- arrives home (rearming counts as home): the very same step captures
		CaptureObjective.inHearth(state, 11, 6.25)
		local fired = step(state, 6.25)
		Expect.equal(CaptureObjective.pumpkinState(state, 1), "HOME_REARMING")
		Expect.equal((find(fired, "CaptureReleased") :: any).reason, "captured")
		Expect.truthy(find(fired, "Captured"))
		Expect.equal(CaptureObjective.snapshot(state).scores[1], 1)
	end,

	["pending capture ends with a CaptureReleased when the carrier leaves the Hearth"] = function()
		local state = fresh()
		steal(state, 1, 21, 2, 0)
		stealAndRun(state, 1)
		CaptureObjective.inHearth(state, 11, 2)
		step(state, 2)
		local events = step(state, 3) -- not reported inside
		Expect.equal((find(events, "CaptureReleased") :: any).reason, "left")
		Expect.equal(#CaptureObjective.snapshot(state).pending, 0)
	end,

	["a pending carrier who is dropped loses the pending state"] = function()
		local state = fresh()
		steal(state, 1, 21, 2, 0)
		stealAndRun(state, 1)
		CaptureObjective.inHearth(state, 11, 3)
		step(state, 3)
		CaptureObjective.hit(state, 11, 21, 2, true, false, 4)
		local events = step(state, 4)
		Expect.equal((find(events, "CaptureReleased") :: any).reason, "lost")
	end,

	["double steal: the Candle of the first-stolen pumpkin resolves the standoff"] = function()
		local state = fresh()
		steal(state, 2, 11, 1, 0) -- team 1 steals pumpkin 2 first
		steal(state, 1, 21, 2, 5) -- team 2 steals pumpkin 1
		for t = 10, 55, 5 do
			CaptureObjective.inHearth(state, 11, t)
			CaptureObjective.inHearth(state, 21, t)
			step(state, t)
		end
		local scores = CaptureObjective.snapshot(state).scores
		Expect.equal(scores[1] + scores[2], 0, "neither team may capture under the home rule")
		CaptureObjective.inHearth(state, 11, 60)
		CaptureObjective.inHearth(state, 21, 60)
		local at60 = step(state, 60) -- pumpkin 2's Candle runs out; 11 is released
		Expect.equal(count(at60, "PumpkinReturned", "reason", "candle"), 1)
		CaptureObjective.inHearth(state, 21, 61.25)
		local after = step(state, 61.25) -- pumpkin 2 lands home, 21's pending capture fires
		Expect.equal((find(after, "Captured") :: any).team, 2)
		Expect.equal(CaptureObjective.snapshot(state).scores[2], 1)
		Expect.equal(CaptureObjective.snapshot(state).scores[1], 0)
	end,

	["same-step order is fixed: reporting order never changes the outcome"] = function()
		local function build(reversed: boolean): any
			local state = fresh()
			steal(state, 2, 11, 1, 0)
			steal(state, 1, 21, 2, 0)
			CaptureObjective.moved(state, 2, 30, 0)
			step(state, 0)
			local reports: { () -> () } = {
				function()
					CaptureObjective.hit(state, 11, 22, 2, false, false, 3)
				end,
				function()
					CaptureObjective.hit(state, 11, 21, 2, false, false, 3)
				end,
				function()
					CaptureObjective.hit(state, 21, 12, 1, true, false, 3)
				end,
				function()
					CaptureObjective.inHearth(state, 11, 3)
				end,
				function()
					CaptureObjective.removePlayer(state, 99, 3)
				end,
			}
			if reversed then
				for index = #reports, 1, -1 do
					reports[index]()
				end
			else
				for _, report in reports do
					report()
				end
			end
			return step(state, 3)
		end
		local forward, backward = build(false), build(true)
		Expect.equal(#forward, #backward)
		for index, event in forward do
			Expect.equal(event.kind, backward[index].kind, "event " .. index)
			Expect.equal(event.seq, backward[index].seq)
			Expect.equal(event.carrier, backward[index].carrier)
			Expect.equal(event.by, backward[index].by)
		end
		for index, event in forward do
			Expect.equal(event.seq, index + (forward[1].seq - 1), "seq increases by one")
		end
	end,

	["same-step grabs on one pumpkin: lowest rank wins, then lowest userId"] = function()
		local state = fresh()
		CaptureObjective.grab(state, 2, 12, 1, 0, "stand", { rank = 3 })
		CaptureObjective.grab(state, 2, 11, 1, 0, "stand", { rank = 3 })
		CaptureObjective.grab(state, 2, 13, 1, 0, "stand", { rank = 1 })
		step(state, 0)
		Expect.equal(pumpkin(state, 2).carrier, 13)
		local second = fresh()
		CaptureObjective.grab(second, 2, 12, 1, 0, "stand")
		CaptureObjective.grab(second, 2, 11, 1, 0, "stand")
		step(second, 0)
		Expect.equal(pumpkin(second, 2).carrier, 11)
	end,

	["same-step: a heavy hit and a light hit on one carrier give the stop to the heavy hitter"] = function()
		local state = fresh()
		stealAndRun(state, 0)
		CaptureObjective.hit(state, 11, 22, 2, false, false, 5)
		CaptureObjective.hit(state, 11, 21, 2, true, false, 5)
		local events = step(state, 5)
		Expect.equal(count(events, "PumpkinDropped"), 1)
		Expect.equal((find(events, "PumpkinDropped") :: any).by, 21)
		Expect.equal(stat(state, 21, "carrierStops"), 1)
		Expect.equal(stat(state, 22, "carrierStops"), 0)
	end,

	["same-step: a capture on the final step counts, and drops resolve before captures"] = function()
		local state = fresh()
		stealAndRun(state, 470)
		CaptureObjective.inHearth(state, 11, 480)
		step(state, 480)
		Expect.equal(CaptureObjective.snapshot(state).scores[1], 1)
		Expect.equal(CaptureObjective.snapshot(state).phase, "ENDED", "1-0 with own pumpkin home")
		local s2 = fresh()
		stealAndRun(s2, 0)
		CaptureObjective.hit(s2, 11, 21, 2, true, false, 5)
		CaptureObjective.inHearth(s2, 11, 5)
		step(s2, 5)
		Expect.equal(CaptureObjective.snapshot(s2).scores[1], 0, "the drop came first")
	end,

	["fumble: two enemy light hits inside the window drop the carrier; first Jostle is an event"] = function()
		local state = fresh()
		stealAndRun(state, 0)
		CaptureObjective.hit(state, 11, 21, 2, false, false, 5)
		local first = step(state, 5)
		local jostled = find(first, "Jostled") :: any
		Expect.equal(jostled.count, 1)
		Expect.equal(jostled.by, 21)
		Expect.equal(CaptureObjective.pumpkinState(state, 2), "CARRIED")
		Expect.equal(pumpkin(state, 2).jostles, 1)
		CaptureObjective.hit(state, 11, 22, 2, false, false, 7.9)
		local second = step(state, 7.9)
		Expect.equal((find(second, "Jostled") :: any).count, 2)
		local dropped = find(second, "PumpkinDropped") :: any
		Expect.equal(dropped.cause, "fumble")
		Expect.equal(dropped.by, 22)
		Expect.equal(CaptureObjective.pumpkinState(state, 2), "LOOSE")
		Expect.equal(stat(state, 22, "carrierStops"), 1, "finishing hit")
		Expect.equal(stat(state, 21, "assists"), 1, "the first Jostler assists")
	end,

	["fumble: Jostles expire after 3 s"] = function()
		local state = fresh()
		stealAndRun(state, 0)
		CaptureObjective.hit(state, 11, 21, 2, false, false, 5)
		step(state, 5)
		CaptureObjective.hit(state, 11, 22, 2, false, false, 8.0)
		local events = step(state, 8.0)
		Expect.equal((find(events, "Jostled") :: any).count, 1, "the first expired exactly at 3.0")
		Expect.equal(CaptureObjective.pumpkinState(state, 2), "CARRIED")
	end,

	["fumble: the same attacker twice fumbles, with a stop and no assist"] = function()
		local state = fresh()
		stealAndRun(state, 0)
		CaptureObjective.hit(state, 11, 21, 2, false, false, 5)
		CaptureObjective.hit(state, 11, 21, 2, false, false, 5.5)
		step(state, 5.5)
		Expect.equal(CaptureObjective.pumpkinState(state, 2), "LOOSE")
		Expect.equal(stat(state, 21, "carrierStops"), 1)
		Expect.equal(stat(state, 21, "assists"), 0)
	end,

	["hits during pickup protection, while immune, or from a teammate do nothing"] = function()
		local state = fresh()
		steal(state, 2, 11, 1, 0)
		CaptureObjective.hit(state, 11, 21, 2, true, false, 0.5)
		CaptureObjective.hit(state, 11, 21, 2, false, false, 0.7)
		local protected = step(state, 0.7)
		Expect.equal(count(protected, "Jostled"), 0)
		Expect.equal(CaptureObjective.pumpkinState(state, 2), "CARRIED")
		CaptureObjective.hit(state, 11, 21, 2, true, true, 2) -- immune (phased Ghost)
		CaptureObjective.hit(state, 11, 21, 2, false, true, 2)
		CaptureObjective.hit(state, 11, 12, 1, true, false, 2) -- friendly heavy
		CaptureObjective.hit(state, 11, 12, 1, false, false, 2) -- friendly light
		CaptureObjective.hit(state, 11, 13, 1, false, false, 2.1)
		local ignored = step(state, 2.1)
		Expect.equal(count(ignored, "Jostled"), 0)
		Expect.equal(count(ignored, "PumpkinDropped"), 0)
		Expect.equal(CaptureObjective.pumpkinState(state, 2), "CARRIED")
		-- protection ends at 0.8: a hit at 0.9 counts
		local s2 = fresh()
		steal(s2, 2, 11, 1, 0)
		CaptureObjective.hit(s2, 11, 21, 2, false, false, 0.9)
		Expect.equal(count(step(s2, 0.9), "Jostled"), 1)
	end,

	["a heavy hit drops the carrier (qualified drop) with stop credit"] = function()
		local state = fresh()
		stealAndRun(state, 0)
		CaptureObjective.hit(state, 11, 21, 2, true, false, 3)
		local events = step(state, 3)
		Expect.equal((find(events, "PumpkinDropped") :: any).cause, "heavy")
		Expect.equal(stat(state, 21, "carrierStops"), 1)
		Expect.equal(stat(state, 21, "assists"), 0)
	end,

	["a pickup gives pickup protection again"] = function()
		local state = fresh()
		stealAndRun(state, 0)
		CaptureObjective.drop(state, 11, 4)
		step(state, 4)
		CaptureObjective.grab(state, 2, 12, 1, 5, "loose")
		step(state, 5)
		CaptureObjective.hit(state, 12, 21, 2, true, false, 5.5)
		step(state, 5.5)
		Expect.equal(CaptureObjective.pumpkinState(state, 2), "CARRIED")
	end,

	["regulation end: lead of two wins, a lead of one with the leader's pumpkin home wins, tie goes to overtime"] = function()
		local two = fresh()
		two.scores[1] = 2
		step(two, 479.9)
		Expect.equal(CaptureObjective.snapshot(two).phase, "REGULATION")
		step(two, 480)
		local outcome = CaptureObjective.snapshot(two).outcome
		Expect.equal(outcome.team, 1)
		Expect.equal(outcome.reason, "timer")

		local home = fresh()
		home.scores[2] = 1
		step(home, 480)
		Expect.equal(CaptureObjective.snapshot(home).outcome.team, 2)

		local tie = fresh()
		step(tie, 480)
		local snap = CaptureObjective.snapshot(tie)
		Expect.equal(snap.phase, "OVERTIME")
		Expect.near(snap.phaseEndsAt, 600, 1e-9)
	end,

	["Last Stand: a live run of the trailing team extends 30 s and the leader wins on timeout"] = function()
		local state = fresh()
		stealAndRun(state, 10)
		CaptureObjective.inHearth(state, 11, 20)
		step(state, 20) -- 1-0
		step(state, 40)
		steal(state, 1, 21, 2, 450)
		local events = step(state, 480)
		Expect.equal(CaptureObjective.snapshot(state).phase, "LAST_STAND")
		Expect.equal((find(events, "PhaseChanged") :: any).phase, "LAST_STAND")
		Expect.near(CaptureObjective.snapshot(state).phaseEndsAt, 510, 1e-9)
		step(state, 509.9)
		Expect.equal(CaptureObjective.snapshot(state).phase, "LAST_STAND")
		step(state, 510)
		local outcome = CaptureObjective.snapshot(state).outcome
		Expect.equal(outcome.team, 1)
		Expect.equal(outcome.reason, "lastStand")
	end,

	["Last Stand: the leader's pumpkin leaving the away state ends it with a leader win"] = function()
		local state = fresh()
		stealAndRun(state, 10)
		CaptureObjective.inHearth(state, 11, 20)
		step(state, 20)
		steal(state, 1, 21, 2, 450)
		step(state, 480)
		Expect.equal(CaptureObjective.snapshot(state).phase, "LAST_STAND")
		CaptureObjective.hit(state, 21, 11, 1, true, false, 485)
		step(state, 485)
		CaptureObjective.grab(state, 1, 12, 1, 486, "loose", { distance = 40 })
		step(state, 486)
		local outcome = CaptureObjective.snapshot(state).outcome
		Expect.equal(outcome.team, 1)
		Expect.equal(outcome.reason, "lastStand")
	end,

	["Last Stand: the trailing capture ties it and starts overtime at once; overtime times out to a draw"] = function()
		local state = fresh()
		stealAndRun(state, 10)
		CaptureObjective.inHearth(state, 11, 20)
		step(state, 20)
		step(state, 40)
		steal(state, 1, 21, 2, 450)
		step(state, 480)
		CaptureObjective.inHearth(state, 21, 485)
		local events = step(state, 485)
		Expect.truthy(find(events, "Captured"))
		local snap = CaptureObjective.snapshot(state)
		Expect.equal(snap.phase, "OVERTIME")
		Expect.near(snap.phaseEndsAt, 605, 1e-9)
		step(state, 604.9)
		Expect.equal(CaptureObjective.snapshot(state).phase, "OVERTIME")
		local done = step(state, 605)
		local outcome = CaptureObjective.snapshot(state).outcome
		Expect.equal(outcome.kind, "draw")
		Expect.equal(outcome.team, nil, "a draw never names a team")
		Expect.equal((find(done, "MatchEnded") :: any).completion, "draw")
	end,

	["overtime: the home requirement is relaxed and the next capture wins"] = function()
		local state = fresh()
		step(state, 480)
		steal(state, 1, 21, 2, 481) -- team 1's own pumpkin is away
		stealAndRun(state, 482)
		CaptureObjective.inHearth(state, 11, 490)
		local events = step(state, 490)
		Expect.truthy(find(events, "Captured"))
		local outcome = CaptureObjective.snapshot(state).outcome
		Expect.equal(outcome.team, 1)
		Expect.equal(outcome.reason, "overtime")
	end,

	["overtime: a same-step double capture stays tied and play continues"] = function()
		local state = fresh()
		step(state, 480)
		steal(state, 2, 11, 1, 481)
		steal(state, 1, 21, 2, 481)
		CaptureObjective.inHearth(state, 11, 490)
		CaptureObjective.inHearth(state, 21, 490)
		local events = step(state, 490)
		Expect.equal(count(events, "Captured"), 2)
		Expect.equal(CaptureObjective.snapshot(state).phase, "OVERTIME")
		Expect.equal(CaptureObjective.snapshot(state).scores[1], 1)
		Expect.equal(CaptureObjective.snapshot(state).scores[2], 1)
		Expect.near(CaptureObjective.snapshot(state).phaseEndsAt, 600, 1e-9, "same clock")
	end,

	["overtime disabled: a tie at regulation end is a draw"] = function()
		local rules: any = table.clone(RULES)
		rules.OVERTIME = table.freeze({ enabled = false, duration = 0 })
		local state = fresh(rules)
		step(state, 480)
		local outcome = CaptureObjective.snapshot(state).outcome
		Expect.equal(outcome.kind, "draw")
		Expect.equal(outcome.team, nil)
	end,

	["hard bound: no state outlives 480 + 30 + 120 s"] = function()
		local bound = RULES.MATCH_DURATION + RULES.LAST_STAND.duration + RULES.OVERTIME.duration
		Expect.equal(bound, 630)
		-- a stalled tie
		local tie = fresh()
		for t = 1, 700 do
			step(tie, t)
		end
		local endedAt = CaptureObjective.snapshot(tie).endedAt :: number
		Expect.truthy(endedAt <= bound, "tie ended by the bound")
		Expect.equal(CaptureObjective.snapshot(tie).outcome.kind, "draw")
		-- a Last Stand that rolls into a stalled overtime (the carrier keeps waiting in the Hearth)
		local state = fresh()
		stealAndRun(state, 10)
		CaptureObjective.inHearth(state, 11, 20)
		step(state, 20)
		step(state, 40)
		steal(state, 1, 21, 2, 450)
		for t = 450, 700 do
			CaptureObjective.hit(state, 21, 11, 1, false, false, t)
			step(state, t)
		end
		local snap = CaptureObjective.snapshot(state)
		Expect.equal(snap.phase, "ENDED")
		Expect.truthy(snap.endedAt <= bound)
		-- a step far past every bound still resolves in one call
		local late = fresh()
		step(late, 5000)
		Expect.equal(CaptureObjective.snapshot(late).phase, "ENDED")
	end,

	["reaching three captures ends the match at once; later reports are refused"] = function()
		local state = fresh()
		local t = 0
		for _ = 1, 3 do
			stealAndRun(state, t)
			CaptureObjective.inHearth(state, 11, t + 5)
			step(state, t + 5)
			step(state, t + 7) -- the pumpkin comes home
			step(state, t + 20) -- and rearms
			t += 30
		end
		local outcome = CaptureObjective.snapshot(state).outcome
		Expect.equal(outcome.team, 1)
		Expect.equal(outcome.reason, "target")
		Expect.equal(CaptureObjective.snapshot(state).scores[1], 3)
		local ok, why = CaptureObjective.canGrab(state, 2, 12, 1)
		Expect.falsy(ok)
		Expect.equal(why, "ended")
		Expect.falsy((CaptureObjective.grab(state, 2, 12, 1, 100, "stand")))
	end,

	["out of bounds sends a carried or loose pumpkin home"] = function()
		local state = fresh()
		stealAndRun(state, 0)
		CaptureObjective.outOfBounds(state, 2, 5)
		local events = step(state, 5)
		Expect.equal((find(events, "PumpkinReturned") :: any).reason, "outOfBounds")
		Expect.equal(CaptureObjective.carrying(state, 11), nil)
		step(state, 7)
		step(state, 11)
		steal(state, 2, 12, 1, 12)
		CaptureObjective.drop(state, 12, 14)
		step(state, 14)
		CaptureObjective.outOfBounds(state, 2, 15, "noRest")
		Expect.equal((find(step(state, 15), "PumpkinReturned") :: any).reason, "noRest")
	end,

	["carrier disconnect: the pumpkin drops loose, no credit, teams untouched"] = function()
		local state = fresh()
		stealAndRun(state, 0)
		CaptureObjective.removePlayer(state, 12, 4) -- not a carrier: a no-op
		step(state, 4)
		Expect.equal(CaptureObjective.pumpkinState(state, 2), "CARRIED")
		CaptureObjective.removePlayer(state, 11, 5)
		local events = step(state, 5)
		Expect.equal((find(events, "PumpkinDropped") :: any).cause, "disconnect")
		Expect.equal(CaptureObjective.pumpkinState(state, 2), "LOOSE")
		Expect.equal(CaptureObjective.carrying(state, 11), nil)
		Expect.equal(count(events, "Credit"), 0)
		local snap = CaptureObjective.snapshot(state)
		Expect.equal(snap.scores[1], 0)
		Expect.equal(snap.scores[2], 0)
		-- a disconnecting carrier cannot capture in the same step
		local s2 = fresh()
		stealAndRun(s2, 0)
		CaptureObjective.inHearth(s2, 11, 5)
		CaptureObjective.removePlayer(s2, 11, 5)
		step(s2, 5)
		Expect.equal(CaptureObjective.snapshot(s2).scores[1], 0)
	end,

	["credit: steal needs the pumpkin 20 studs from its stand, once per run"] = function()
		local state = fresh()
		steal(state, 2, 11, 1, 0)
		CaptureObjective.moved(state, 2, 12, 1)
		step(state, 1)
		Expect.equal(stat(state, 11, "steals"), 0)
		CaptureObjective.moved(state, 2, 21, 2)
		step(state, 2)
		Expect.equal(stat(state, 11, "steals"), 1)
		-- a pickup inside the same run is not a second steal, and the credit is not repeated
		CaptureObjective.drop(state, 11, 3)
		step(state, 3)
		CaptureObjective.grab(state, 2, 11, 1, 4, "loose")
		CaptureObjective.moved(state, 2, 40, 4)
		step(state, 4)
		Expect.equal(stat(state, 11, "steals"), 1)
	end,

	["credit: steal-return loops over one pumpkin earn one steal per cooldown"] = function()
		local state = fresh()
		stealAndRun(state, 0)
		Expect.equal(stat(state, 11, "steals"), 1)
		CaptureObjective.outOfBounds(state, 2, 2)
		step(state, 2)
		step(state, 3.25)
		step(state, 7)
		steal(state, 2, 11, 1, 8)
		CaptureObjective.moved(state, 2, 30, 8)
		local events = step(state, 8)
		Expect.equal(stat(state, 11, "steals"), 1, "inside STEAL_CREDIT_COOLDOWN")
		Expect.equal((find(events, "CreditDenied") :: any).gate, "cooldown")
		-- after the cooldown a steal earns again
		CaptureObjective.outOfBounds(state, 2, 9)
		step(state, 9)
		step(state, 10.25)
		step(state, 14)
		stealAndRun(state, 20)
		Expect.equal(stat(state, 11, "steals"), 2)
	end,

	["credit: a return needs 15 studs; idle returns earn nothing"] = function()
		local close = fresh()
		stealAndRun(close, 0)
		CaptureObjective.hit(close, 11, 22, 2, true, false, 5)
		step(close, 5)
		CaptureObjective.grab(close, 2, 21, 2, 6, "loose", { distance = 10 })
		local events = step(close, 6)
		Expect.equal(stat(close, 21, "returns"), 0)
		Expect.equal((find(events, "CreditDenied") :: any).gate, "distance")
		local far = fresh()
		stealAndRun(far, 0)
		CaptureObjective.hit(far, 11, 22, 2, true, false, 5)
		step(far, 5)
		CaptureObjective.grab(far, 2, 21, 2, 6, "loose", { distance = 16 })
		step(far, 6)
		Expect.equal(stat(far, 21, "returns"), 1)
		local none = fresh()
		stealAndRun(none, 0)
		CaptureObjective.hit(none, 11, 22, 2, true, false, 5)
		step(none, 5)
		CaptureObjective.grab(none, 2, 21, 2, 6, "loose")
		step(none, 6)
		Expect.equal(stat(none, 21, "returns"), 0, "a missing distance is not credited")
		local idle = fresh()
		stealAndRun(idle, 0)
		CaptureObjective.drop(idle, 11, 4)
		step(idle, 4)
		step(idle, 16)
		Expect.equal(CaptureObjective.result(idle).modeStats[21], nil)
	end,

	["credit: no return credit for a pumpkin just self-dropped (a friend feeding the returner)"] = function()
		local state = fresh()
		stealAndRun(state, 0)
		CaptureObjective.drop(state, 11, 5)
		step(state, 5)
		CaptureObjective.grab(state, 2, 21, 2, 7, "loose", { distance = 30 })
		local events = step(state, 7)
		Expect.equal(stat(state, 21, "returns"), 0)
		Expect.equal((find(events, "CreditDenied") :: any).gate, "selfRelease")
		-- a drop caused by a hit is fine
		local hit = fresh()
		stealAndRun(hit, 0)
		CaptureObjective.hit(hit, 11, 22, 2, true, false, 5)
		step(hit, 5)
		CaptureObjective.grab(hit, 2, 21, 2, 7, "loose", { distance = 30 })
		step(hit, 7)
		Expect.equal(stat(hit, 21, "returns"), 1)
	end,

	["credit: interception is a grab-return of a pumpkin in flight"] = function()
		local state = fresh()
		stealAndRun(state, 0)
		CaptureObjective.throw(state, 11, 10)
		step(state, 10)
		CaptureObjective.grab(state, 2, 21, 2, 11, "catch", { distance = 30 })
		local events = step(state, 11)
		Expect.truthy((find(events, "PumpkinReturned") :: any).interception)
		Expect.equal(stat(state, 21, "interceptions"), 1)
		Expect.equal(stat(state, 21, "returns"), 1)
		-- once landed it is a plain return
		local landed = fresh()
		stealAndRun(landed, 0)
		CaptureObjective.throw(landed, 11, 10)
		step(landed, 10)
		CaptureObjective.landed(landed, 2, 11)
		step(landed, 11)
		CaptureObjective.grab(landed, 2, 21, 2, 12, "loose", { distance = 30 })
		step(landed, 12)
		Expect.equal(stat(landed, 21, "interceptions"), 0)
		Expect.equal(stat(landed, 21, "returns"), 1)
	end,

	["credit: a (giver, taker) pair earns at most two credited stops per window"] = function()
		local state = fresh()
		local t = 0
		for _ = 1, 3 do
			stealAndRun(state, t)
			CaptureObjective.hit(state, 11, 21, 2, true, false, t + 2)
			step(state, t + 2)
			-- the pumpkin runs out of loose time and the next round starts
			step(state, t + 15)
			step(state, t + 16.5)
			step(state, t + 20)
			t += 20
		end
		Expect.equal(
			stat(state, 21, "carrierStops"),
			2,
			"the third stop inside the window is denied"
		)
	end,

	["credit: a quick capture scores for the team but earns no individual credit"] = function()
		local state = fresh()
		steal(state, 2, 11, 1, 0)
		CaptureObjective.inHearth(state, 11, 1)
		local events = step(state, 1)
		Expect.equal(CaptureObjective.snapshot(state).scores[1], 1)
		Expect.equal(stat(state, 11, "captures"), 0)
		Expect.equal((find(events, "CreditDenied") :: any).gate, "tooFast")
		local slow = fresh()
		stealAndRun(slow, 0)
		CaptureObjective.inHearth(slow, 11, 3)
		step(slow, 3)
		Expect.equal(stat(slow, 11, "captures"), 1)
	end,

	["credit: capture assists go to the stealer and to carriers who held 2 s"] = function()
		local state = fresh()
		steal(state, 2, 11, 1, 0)
		CaptureObjective.moved(state, 2, 25, 1)
		step(state, 1)
		CaptureObjective.throw(state, 11, 2)
		step(state, 2)
		CaptureObjective.grab(state, 2, 12, 1, 3, "catch") -- holds 5 s
		step(state, 3)
		CaptureObjective.throw(state, 12, 8)
		step(state, 8)
		CaptureObjective.grab(state, 2, 13, 1, 9, "catch") -- holds only 0.5 s
		step(state, 9)
		CaptureObjective.throw(state, 13, 9.5)
		step(state, 9.5)
		CaptureObjective.grab(state, 2, 14, 1, 10, "catch")
		step(state, 10)
		CaptureObjective.inHearth(state, 14, 11)
		local events = step(state, 11)
		local captured = find(events, "Captured") :: any
		Expect.equal(#captured.assists, 2)
		Expect.equal(stat(state, 14, "captures"), 1)
		Expect.equal(stat(state, 11, "assists"), 1, "stealer")
		Expect.equal(stat(state, 12, "assists"), 1, "held 5 s")
		Expect.equal(stat(state, 13, "assists"), 0, "held 0.5 s")
	end,

	["credit: a capturer who was also the stealer gets no assist for themselves"] = function()
		local state = fresh()
		stealAndRun(state, 0)
		CaptureObjective.inHearth(state, 11, 5)
		local events = step(state, 5)
		Expect.equal(#(find(events, "Captured") :: any).assists, 0)
		Expect.equal(stat(state, 11, "assists"), 0)
	end,

	["result: every modeStats key is present and team scores match"] = function()
		local state = fresh()
		stealAndRun(state, 0)
		CaptureObjective.inHearth(state, 11, 5)
		step(state, 5)
		local result = CaptureObjective.result(state)
		Expect.equal(result.scores[1], 1)
		Expect.equal(result.scores[2], 0)
		local row = result.modeStats[11]
		Expect.equal(row.captures, 1)
		Expect.equal(row.steals, 1)
		for _, key in
			{ "captures", "returns", "steals", "carrierStops", "assists", "interceptions" }
		do
			Expect.equal(typeof((row :: any)[key]), "number", key)
		end
	end,

	["snapshot is a plain replicable table"] = function()
		local state = fresh()
		stealAndRun(state, 0)
		CaptureObjective.hit(state, 11, 21, 2, false, false, 5)
		step(state, 5)
		walk(CaptureObjective.snapshot(state), "snapshot")
		walk(CaptureObjective.drainEvents(state), "events")
		local snap = CaptureObjective.snapshot(state)
		Expect.equal(snap.phase, "REGULATION")
		Expect.equal(snap.pumpkins[2].status, "CARRIED")
		Expect.equal(snap.pumpkins[2].jostles, 1)
		Expect.equal(snap.pumpkins[1].status, "HOME")
	end,

	["events are sequence-numbered and drained once"] = function()
		local state = fresh()
		steal(state, 2, 11, 1, 0)
		CaptureObjective.drop(state, 11, 2)
		CaptureObjective.step(state, 2)
		local events = CaptureObjective.drainEvents(state)
		Expect.truthy(#events >= 1)
		for index = 2, #events do
			Expect.equal(events[index].seq, events[index - 1].seq + 1)
		end
		Expect.equal(#CaptureObjective.drainEvents(state), 0)
	end,

	["the DEV shortcut only brings regulation forward"] = function()
		local state = fresh()
		local ends = state.regulationEndsAt
		Expect.falsy(CaptureObjective.shortenRegulation(state, ends + 10), "never longer")
		Expect.truthy(CaptureObjective.shortenRegulation(state, 20))
		Expect.equal(state.regulationEndsAt, 20)
		step(state, 19)
		Expect.equal(state.phase, "REGULATION")
		step(state, 20) -- tied at 0-0: overtime, as at the real end of regulation
		Expect.equal(state.phase, "OVERTIME")
		Expect.falsy(CaptureObjective.shortenRegulation(state, 21), "only in regulation")
	end,

	["tunables carry the owner's locks"] = function()
		Expect.equal(RULES.MATCH_DURATION, 480)
		Expect.equal(RULES.CAPTURES_TO_WIN, 3)
		Expect.equal(RULES.LOOSE_RETURN, 12)
		Expect.equal(RULES.CANDLE_TIME, 60)
		Expect.equal(RULES.PICKUP_PROTECTION, 0.8)
		Expect.equal(RULES.FUMBLE_HITS, 2)
		Expect.equal(RULES.FUMBLE_WINDOW, 3.0)
		Expect.equal(RULES.MIN_PLAYERS, 4)
		Expect.equal(RULES.LIT_FUSE, false)
		Expect.equal(RULES.TEAM_SIZE, 8)
		Expect.equal(RULES.LAST_STAND.duration, 30)
		Expect.equal(RULES.OVERTIME.duration, 120)
	end,
}
