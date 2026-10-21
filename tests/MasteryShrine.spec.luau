--!strict
-- The Mastery shrine's pure rules (UX/MasteryShrineView, docs/art/mastery/mastery-shrine.md):
-- roman numerals, candle states from the server's track, the supporting copy, which candle the
-- postmatch ignites and its beats (full, Reduced Motion, Reduced Flash, the tenth candle), the
-- kit contract, the lighting, and the framing/projection/hit targets against the numbers the
-- Blender builder wrote into assets/mastery/shrine.json.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)

local Shared = ReplicatedStorage.Shared
local MasteryConfig = require(Shared.Economy.MasteryConfig)
local MasteryView = require(Shared.UX.MasteryView)
local MasteryShrineView = require(Shared.UX.MasteryShrineView)

local LEVEL_XP = MasteryConfig.LEVEL_XP

local function moment(before: number, after: number, cBefore: number?, cAfter: number?)
	return MasteryView.postmatch({
		matchId = "m-shrine",
		state = "saved",
		official = true,
		mastery = {
			monster = "werewolf",
			xpBefore = before,
			xpAfter = after,
			added = after - before,
			candlesBefore = cBefore,
			candlesAfter = cAfter,
		},
	}, "m-shrine")
end

local function kinds(ignition: MasteryShrineView.Ignition): { string }
	local out = {}
	for _, beat in ignition.beats do
		table.insert(out, beat.kind)
	end
	return out
end

local function has(list: { string }, value: string): boolean
	return table.find(list, value) ~= nil
end

return {
	["roman numerals for every candle, nothing outside the range"] = function()
		local expected = { "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X" }
		for n, text in expected do
			Expect.equal(MasteryShrineView.roman(n), text)
		end
		Expect.equal(MasteryShrineView.roman(14), "XIV")
		Expect.equal(MasteryShrineView.roman(1999), "MCMXCIX")
		Expect.equal(MasteryShrineView.roman(0), "")
		Expect.equal(MasteryShrineView.roman(-3), "")
		Expect.equal(MasteryShrineView.roman(0 / 0), "")
		Expect.equal(MasteryShrineView.roman(4000), "")
		Expect.equal(MasteryShrineView.stampText(3), "CANDLE III LIT")
		Expect.equal(MasteryShrineView.stampText(10), "CANDLE X LIT")
	end,

	["candle states: lit below the XP, the next one current with its ember, the rest unlit"] = function()
		-- Two candles lit, halfway to the third.
		local xp = LEVEL_XP[2] + math.floor((LEVEL_XP[3] - LEVEL_XP[2]) / 2)
		local state = MasteryShrineView.state(MasteryView.track("werewolf", xp))
		Expect.equal(state.lit, 2)
		Expect.equal(state.current, 3)
		Expect.falsy(state.awake)
		Expect.equal(state.candles[1].state, "lit")
		Expect.equal(state.candles[2].state, "lit")
		Expect.equal(state.candles[3].state, "current")
		Expect.near(state.candles[3].ember, 0.15 + 0.85 * 0.5, 0.01)
		Expect.equal(state.candles[4].state, "unlit")
		Expect.equal(state.candles[4].ember, 0)
		Expect.equal(state.candles[3].numeral, "III")
		Expect.truthy(state.candles[5].milestone)
		Expect.truthy(state.candles[10].milestone)
		-- A fresh monster: candle I is current with a faint ember, never dark.
		local fresh = MasteryShrineView.state(MasteryView.track("ghost", 0))
		Expect.equal(fresh.candles[1].state, "current")
		Expect.equal(fresh.candles[1].ember, MasteryShrineView.EMBER_FLOOR)
		-- All ten: the shrine wakes, no current candle.
		local all = MasteryShrineView.state(MasteryView.track("witch", LEVEL_XP[10] + 1))
		Expect.truthy(all.awake)
		Expect.equal(all.current, nil)
		for _, c in all.candles do
			Expect.equal(c.state, "lit")
		end
	end,

	["supporting copy: name, the count, the way to the next candle, MASTERED"] = function()
		local track = MasteryView.track("werewolf", LEVEL_XP[2] + 250)
		local labels = MasteryShrineView.labels(track)
		Expect.equal(labels.name, "Werewolf")
		Expect.equal(labels.count, "2 / 10 candles")
		Expect.equal(
			labels.next,
			string.format(
				"%s Mastery XP to candle III: %s",
				MasteryView.number(LEVEL_XP[3] - LEVEL_XP[2] - 250),
				MasteryView.rewardName("werewolf", 3) :: string
			)
		)
		Expect.equal(labels.mastered, nil)
		local done = MasteryShrineView.labels(MasteryView.track("werewolf", LEVEL_XP[10]))
		Expect.equal(done.count, "10 / 10 candles")
		Expect.equal(done.next, nil)
		Expect.equal(done.mastered, "MASTERED")
		local function reward(index: number): string
			return MasteryView.rewardName("werewolf", index) :: string
		end
		Expect.equal(MasteryShrineView.tooltip(track, 1), "Candle I  ·  lit  ·  " .. reward(1))
		Expect.equal(
			MasteryShrineView.tooltip(track, 3),
			string.format(
				"Candle III  ·  %s Mastery XP to go  ·  %s",
				MasteryView.number(LEVEL_XP[3] - LEVEL_XP[2] - 250),
				reward(3)
			)
		)
		Expect.equal(
			MasteryShrineView.tooltip(track, 7),
			string.format(
				"Candle VII  ·  lights at %s Mastery XP  ·  %s",
				MasteryView.number(LEVEL_XP[7]),
				reward(7)
			)
		)
		Expect.equal(MasteryShrineView.tooltip(track, 11), nil)
	end,

	["ignition: no candle lit this match, no sequence"] = function()
		Expect.equal(MasteryShrineView.ignition(nil, false, true), nil)
		local quiet = moment(600, 700, 1, 1)
		Expect.equal(MasteryShrineView.ignition(quiet, false, true), nil)
	end,

	["ignition: one new candle focuses it, sparks, catches, warms, reacts and stamps"] = function()
		local m = moment(LEVEL_XP[3] - 20, LEVEL_XP[3] + 40, 2, 3)
		local ignition = MasteryShrineView.ignition(m, false, true) :: MasteryShrineView.Ignition
		Expect.equal(ignition.candle, 3)
		Expect.deepEqual(ignition.chain, {})
		Expect.falsy(ignition.mastered)
		Expect.equal(ignition.stamp, "CANDLE III LIT")
		Expect.deepEqual(
			kinds(ignition),
			{ "focus", "wick", "spark", "flame", "light", "react", "stamp", "settle", "continue" }
		)
		local last = -1
		for _, beat in ignition.beats do
			Expect.truthy(beat.at >= last, "beats in time order")
			last = beat.at
		end
		Expect.equal(ignition.continueAt, MasteryShrineView.IGNITION.continue)
		Expect.truthy(
			ignition.total > ignition.continueAt,
			"it closes by itself after Continue shows"
		)
		Expect.truthy(ignition.total <= 5, "a few seconds, never a long cutscene")
	end,

	["ignition under Reduced Motion: no push, no settle, no reaction, no spark; ignition kept"] = function()
		local m = moment(LEVEL_XP[3] - 20, LEVEL_XP[3] + 40, 2, 3)
		local ignition = MasteryShrineView.ignition(m, true, true) :: MasteryShrineView.Ignition
		local list = kinds(ignition)
		Expect.deepEqual(list, { "wick", "flame", "light", "stamp", "continue" })
		Expect.truthy(
			ignition.beats[1].at > 0,
			"the ignition still plays as a short fade, not a cut"
		)
		-- Reduced Flash alone keeps the camera but drops the spark.
		local noFlash = MasteryShrineView.ignition(m, false, false) :: MasteryShrineView.Ignition
		Expect.falsy(has(kinds(noFlash), "spark"))
		Expect.truthy(has(kinds(noFlash), "focus"))
	end,

	["ignition: two candles in one match catch the earlier one first, then focus the highest"] = function()
		local m = moment(LEVEL_XP[1] - 10, LEVEL_XP[2] + 10, 0, 2)
		local ignition = MasteryShrineView.ignition(m, false, true) :: MasteryShrineView.Ignition
		Expect.equal(ignition.candle, 2)
		Expect.deepEqual(ignition.chain, { 1 })
		Expect.equal(ignition.beats[1].kind, "chain")
		Expect.equal(ignition.beats[1].candle, 1)
		Expect.equal(ignition.beats[1].at, 0)
	end,

	["ignition: the tenth candle wakes the shrine and seals the plaque"] = function()
		local m = moment(LEVEL_XP[10] - 40, LEVEL_XP[10] + 60, 9, 10)
		local ignition = MasteryShrineView.ignition(m, false, true) :: MasteryShrineView.Ignition
		Expect.equal(ignition.candle, 10)
		Expect.truthy(ignition.mastered)
		Expect.equal(ignition.stamp, "CANDLE X LIT")
		local list = kinds(ignition)
		Expect.truthy(has(list, "wake"))
		Expect.truthy(has(list, "seal"))
		Expect.equal(ignition.continueAt, MasteryShrineView.IGNITION.masteredContinue)
		local plain =
			MasteryShrineView.ignition(moment(LEVEL_XP[3] - 1, LEVEL_XP[3], 2, 3), false, true)
		Expect.truthy(
			ignition.total > (plain :: MasteryShrineView.Ignition).total,
			"stronger, a little longer"
		)
		Expect.truthy(ignition.total <= 6, "still tasteful")
		local reduced = MasteryShrineView.ignition(m, true, false) :: MasteryShrineView.Ignition
		local rlist = kinds(reduced)
		Expect.falsy(has(rlist, "wake"), "no flame ripple under Reduced Motion / Flash")
		Expect.truthy(has(rlist, "seal"), "the seal still lands")
	end,

	["the kit contract names every part and both templates"] = function()
		local all: { [string]: boolean } = {}
		for _, name in MasteryShrineView.PARTS do
			all[name] = true
		end
		Expect.deepEqual(MasteryShrineView.missing(all), { "CandleWick", "CandleFlame" })
		all.CandleWick = true
		all.CandleFlame = true
		Expect.deepEqual(MasteryShrineView.missing(all), {})
		all.Candle07 = nil
		Expect.deepEqual(MasteryShrineView.missing(all), { "Candle07" })
		Expect.equal(MasteryShrineView.partName(7), "Candle07")
		Expect.equal(#MasteryShrineView.GEOMETRY.candles, MasteryShrineView.CANDLES)
	end,

	["lighting warms with the candles lit and the moon warms when the shrine wakes"] = function()
		local cold = MasteryShrineView.lighting(0, false)
		local some = MasteryShrineView.lighting(4, false)
		local all = MasteryShrineView.lighting(10, true)
		Expect.deepEqual(cold.light, MasteryShrineView.COLD.light)
		Expect.truthy(
			some.light[3] < cold.light[3] and some.light[1] >= cold.light[1],
			"warmer, less blue"
		)
		Expect.truthy(all.light[3] < some.light[3])
		Expect.deepEqual(all.moon, MasteryShrineView.WARM.moon)
		local track = MasteryView.track("werewolf", LEVEL_XP[2] + 1)
		local view = MasteryShrineView.state(track).candles[3]
		local wax = MasteryShrineView.waxFor(view)
		Expect.truthy(wax[1] > MasteryShrineView.WAX.unlit[1], "the current candle's wax warms")
	end,

	["framing matches the Blender builder's cameras (assets/mastery/shrine.json at16x9)"] = function()
		local portrait = MasteryShrineView.camera("portrait", 16 / 9)
		Expect.near(portrait.eye[1], -1.411, 0.01)
		Expect.near(portrait.eye[2], 6.676, 0.01)
		Expect.near(portrait.eye[3], -20.979, 0.01)
		local focus = MasteryShrineView.camera("focus", 16 / 9, 3)
		Expect.near(focus.eye[1], 4.125, 0.01)
		Expect.near(focus.eye[2], 4.286, 0.01)
		Expect.near(focus.eye[3], -10.654, 0.01)
		Expect.near(focus.target[1], 2.814, 0.01)
		-- A narrower screen moves the camera back so the shrine's width still fits.
		local phone = MasteryShrineView.camera("portrait", 1.2)
		Expect.truthy(phone.eye[3] < portrait.eye[3])
		-- A wild aspect falls back to 16:9 instead of an absurd distance.
		Expect.near(MasteryShrineView.camera("portrait", 0).eye[3], portrait.eye[3], 0.001)
	end,

	["hit targets match the builder's and stay at least 44 px wide on a phone"] = function()
		local camera = MasteryShrineView.camera("portrait", 16 / 9)
		local boxes = MasteryShrineView.hitBoxes(camera, 16 / 9, 0.0275)
		Expect.equal(#boxes, 10)
		-- From shrine.json ui.hitBoxesPortrait16x9 (v up there; v down here).
		Expect.near(boxes[1].u0, 0.1466, 0.004)
		Expect.near(boxes[1].u1, 0.2016, 0.004)
		Expect.near(boxes[1].v0, 1 - 0.6279, 0.006)
		Expect.near(boxes[1].v1, 1 - 0.4047, 0.006)
		Expect.near(boxes[10].u0, 0.8052, 0.004)
		Expect.near(boxes[10].v0, 1 - 0.7541, 0.006)
		-- Reading order: candle I on the viewer's left, X on the right, never overlapping much.
		for i = 2, 10 do
			Expect.truthy(boxes[i].u0 > boxes[i - 1].u0, "left to right")
		end
		-- A 390 px wide phone view: every target at least 44 px.
		local width = 390
		local phoneBoxes = MasteryShrineView.hitBoxes(camera, 16 / 9, 22 / width)
		for _, box in phoneBoxes do
			Expect.truthy((box.u1 - box.u0) * width >= 44 - 1e-6)
		end
		-- Behind the camera never projects.
		local _, _, ahead = MasteryShrineView.project(camera, 16 / 9, { 0, 5, -40 })
		Expect.falsy(ahead)
	end,

	["a growing flame keeps its base on the wick tip"] = function()
		local G = MasteryShrineView.GEOMETRY
		for _, scale in { 1, MasteryShrineView.MILESTONE_FLAME } do
			for _, grow in { 0.2, 1, 1.35 } do
				local flame = MasteryShrineView.flameOffset(scale, grow)
				Expect.near(flame[2] - G.flameSize[2] * scale * grow / 2, 0, 1e-6)
				local core = MasteryShrineView.flameOffset(scale, grow, true)
				local coreH = G.flameSize[2] * scale * MasteryShrineView.CORE * grow
				Expect.near(core[2] - coreH / 2, 0, 1e-6)
			end
		end
		-- At rest it is the template's own centre.
		Expect.deepEqual(MasteryShrineView.flameOffset(1, 1), { 0.003, 0.275, 0 })
	end,

	["the plaque lettering hides for the camera push and returns on Continue"] = function()
		local m = moment(LEVEL_XP[3] - 10, LEVEL_XP[3] + 10, 2, 3)
		local ignition = MasteryShrineView.ignition(m, false, true) :: MasteryShrineView.Ignition
		local held = false
		local heldDuringStamp = false
		for _, beat in ignition.beats do
			held = MasteryShrineView.plaqueHeld(held, beat.kind)
			if beat.kind == "stamp" then
				heldDuringStamp = held
			end
		end
		Expect.truthy(heldDuringStamp, "hidden while the camera is pushed in")
		Expect.falsy(held, "shown again once Continue is up")
		-- Reduced Motion never pushes, so it never hides.
		local reduced = MasteryShrineView.ignition(m, true, true) :: MasteryShrineView.Ignition
		held = false
		for _, beat in reduced.beats do
			held = MasteryShrineView.plaqueHeld(held, beat.kind)
			Expect.falsy(held)
		end
	end,

	["idle motion per monster, with a gentle default"] = function()
		Expect.equal(MasteryShrineView.idle("werewolf").kind, "breathe")
		Expect.equal(MasteryShrineView.idle("witch").kind, "sway")
		Expect.equal(MasteryShrineView.idle("ghost").kind, "float")
		Expect.equal(MasteryShrineView.idle("skeleton").kind, "rattle")
		Expect.equal(MasteryShrineView.idle("pumpkinhead"), MasteryShrineView.DEFAULT_IDLE)
	end,
}
