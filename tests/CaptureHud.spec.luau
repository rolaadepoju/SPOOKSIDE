--!strict
-- The Capture the Pumpkin presentation's pure rules: team identity that never relies on hue alone,
-- the HUD view model (pumpkin states, the wax Candle, phases, prompts), the event feed and its
-- cues, the layout on every validation device, the results banner (a draw is never a win) and the
-- Grab/Throw focus pumpkin. The GuiObjects themselves are verified in Studio.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)

local ActionCooldownView = require(Shared.UX.ActionCooldownView)
local CaptureHudView = require(Shared.UX.CaptureHudView)
local CaptureLayout = require(Shared.UX.CaptureLayout)
local CaptureResult = require(Shared.Match.CaptureResult)
local CaptureResultsView = require(Shared.UX.CaptureResultsView)
local CaptureTeamView = require(Shared.UX.CaptureTeamView)
local MatchResult = require(Shared.Match.MatchResult)
local ResultsViews = require(Shared.UX.ResultsViews)
local SoundRegistry = require(Shared.Audio.SoundRegistry)
local UiLayout = require(Shared.UX.UiLayout)

local function names(userId: number): string
	return ({ [11] = "Wren", [12] = "Moth", [21] = "Bram" })[userId] or "A monster"
end

local function ctx(myTeam: number, myUserId: number): CaptureHudView.Context
	return { myTeam = myTeam, myUserId = myUserId, nameOf = names }
end

-- A Capture snapshot as the client decodes the server's JSON (string keys for scores / pumpkins).
local function snapshot(over: { [string]: any }?): { [string]: any }
	local base: { [string]: any } = {
		phase = "REGULATION",
		phaseEndsAt = nil,
		regulationEndsAt = 480,
		scores = { ["1"] = 1, ["2"] = 0 },
		pumpkins = {
			["1"] = { status = "HOME", jostles = 0 },
			["2"] = { status = "HOME", jostles = 0 },
		},
		pending = {},
	}
	for key, value in over or {} do
		base[key] = value
	end
	return base
end

local PALETTE_RESERVED = CaptureTeamView.RESERVED

return {
	-- Team identity ---------------------------------------------------------------------------
	["teams: symbol, pattern and colour all differ, so no team is told apart by hue alone"] = function()
		local moon = CaptureTeamView.kit(1) :: CaptureTeamView.Kit
		local bone = CaptureTeamView.kit(2) :: CaptureTeamView.Kit
		Expect.truthy(moon.symbol ~= bone.symbol, "symbols differ")
		Expect.truthy(moon.pattern ~= bone.pattern, "patterns differ")
		Expect.truthy(moon.fill ~= bone.fill, "fills differ")
		Expect.truthy(
			moon.tone ~= bone.tone,
			"one dark kit, one light kit (luminance survives colour blindness)"
		)
		Expect.equal(CaptureTeamView.kit(0), nil)
		Expect.equal(CaptureTeamView.kit(3), nil)
	end,

	["teams: no team fill uses the reserved objective, danger or candle colours"] = function()
		for _, kit in CaptureTeamView.KITS do
			for _, key in { kit.fill, kit.edge, kit.ink } do
				for _, reserved in PALETTE_RESERVED do
					Expect.truthy(key ~= reserved, kit.name .. " uses reserved " .. reserved)
				end
			end
		end
	end,

	["teams: allies are round and enemies pointed whatever their colour"] = function()
		Expect.equal(CaptureTeamView.tagShape(CaptureTeamView.relation(1, 1)), "rounded")
		Expect.equal(CaptureTeamView.tagShape(CaptureTeamView.relation(1, 2)), "pointed")
		Expect.equal(CaptureTeamView.tagShape(CaptureTeamView.relation(2, 2)), "rounded")
		Expect.equal(CaptureTeamView.relation(0, 1), "neutral")
		Expect.equal(CaptureTeamView.tagShape("neutral"), "plain")
		Expect.equal(CaptureTeamView.ownerText(1, 1), "YOURS")
		Expect.equal(CaptureTeamView.ownerText(1, 2), "BONE")
		Expect.equal(CaptureTeamView.teamOf(2), 2)
		Expect.equal(CaptureTeamView.teamOf("2"), 0)
	end,

	["teams: the Ending stamp names the winning team or a draw from the replicated scores"] = function()
		Expect.equal(CaptureTeamView.endingText({ ["1"] = 3, ["2"] = 1 }), "Moon wins!")
		Expect.equal(CaptureTeamView.endingText({ ["1"] = 0, ["2"] = 2 }), "Bone wins!")
		Expect.equal(CaptureTeamView.endingText({ 2, 1 }), "Moon wins!")
		Expect.equal(CaptureTeamView.endingText({ ["1"] = 1, ["2"] = 1 }), "Draw!")
		Expect.equal(CaptureTeamView.endingText(nil), "Draw!")
	end,

	-- HUD view model -----------------------------------------------------------------------------
	["hud: plates show my team left with captures as pips out of three"] = function()
		local hud = CaptureHudView.build(snapshot(), 2, 100, ctx(2, 21))
		Expect.equal(hud.mine.team, 2)
		Expect.equal(hud.theirs.team, 1)
		Expect.equal(hud.mine.score, 0)
		Expect.equal(hud.theirs.score, 1)
		Expect.equal(#hud.theirs.pips, CaptureHudView.TARGET)
		Expect.equal(hud.theirs.pips[1], true)
		Expect.equal(hud.theirs.pips[2], false)
		Expect.equal(CaptureHudView.TARGET, 3)
	end,

	["hud: scores read the same from string keys and from a JSON array"] = function()
		Expect.equal(CaptureHudView.scoreOf({ ["1"] = 2, ["2"] = 1 }, 1), 2)
		Expect.equal(CaptureHudView.scoreOf({ 2, 1 }, 2), 1) -- {[1]=2,[2]=1} encodes as an array
		Expect.equal(CaptureHudView.scoreOf(nil, 1), 0)
	end,

	["hud: a spectator with no team sees team 1 as mine, never an error"] = function()
		local hud = CaptureHudView.build(snapshot(), 0, 100, ctx(0, 99))
		Expect.equal(hud.mine.team, 1)
		Expect.equal(hud.prompt, nil)
	end,

	["hud: pumpkin states have a word and a shape glyph, never colour alone"] = function()
		local states = {
			HOME = { "home", "pumpkin" },
			HOME_REARMING = { "rearming", "lock" },
			CARRIED = { "carried", "grab" },
			LOOSE = { "loose", "dash" },
			RETURNING = { "returning", "curl" },
		}
		for status, expected in states do
			local hud = CaptureHudView.build(
				snapshot({
					pumpkins = {
						["1"] = { status = status, carrier = 21 },
						["2"] = { status = "HOME" },
					},
				}),
				1,
				10,
				ctx(1, 11)
			)
			Expect.equal(hud.cards.mine.state, expected[1], status)
			Expect.equal(hud.cards.mine.glyph, expected[2], status)
			Expect.truthy(#hud.cards.mine.label > 0, status)
		end
		Expect.equal(CaptureHudView.stateOf("nonsense"), "unknown")
	end,

	["hud: rearming counts as home, loose / carried / returning count as away"] = function()
		Expect.falsy(CaptureHudView.isAway("home"))
		Expect.falsy(CaptureHudView.isAway("rearming"))
		Expect.truthy(CaptureHudView.isAway("carried"))
		Expect.truthy(CaptureHudView.isAway("loose"))
		Expect.truthy(CaptureHudView.isAway("returning"))
	end,

	["hud: who carries is named, and the local carrier is You"] = function()
		local stolen = snapshot({
			pumpkins = { ["1"] = { status = "CARRIED", carrier = 21 }, ["2"] = { status = "HOME" } },
		})
		local mine = CaptureHudView.build(stolen, 1, 10, ctx(1, 11))
		Expect.equal(mine.cards.mine.detail, "Bram has it")
		Expect.equal(mine.cards.mine.carrier, "enemy")
		Expect.equal(mine.cards.mine.label, "STOLEN")
		local theirs = snapshot({
			pumpkins = {
				["1"] = { status = "HOME" },
				["2"] = { status = "CARRIED", carrier = 11, jostles = 1 },
			},
		})
		local you = CaptureHudView.build(theirs, 1, 10, ctx(1, 11))
		Expect.equal(you.cards.theirs.detail, "You have it")
		Expect.truthy(you.carrying)
		Expect.truthy(you.jostled, "one Jostle cracks the carried pumpkin")
		local ally = CaptureHudView.build(theirs, 1, 10, ctx(1, 12))
		Expect.equal(ally.cards.theirs.carrier, "ally")
		Expect.falsy(ally.carrying)
		Expect.falsy(ally.jostled)
	end,

	["candle: a wax stub, a number only in the last ten seconds"] = function()
		Expect.equal(CaptureHudView.candle(nil, 0), nil)
		Expect.equal(CaptureHudView.candle(0, 5), nil)
		local fresh = CaptureHudView.candle(60, 0) :: CaptureHudView.Candle
		Expect.equal(fresh.fraction, 1)
		Expect.equal(fresh.number, nil)
		Expect.falsy(fresh.guttering)
		local half = CaptureHudView.candle(60, 30) :: CaptureHudView.Candle
		Expect.near(half.fraction, 0.5, 0.001)
		Expect.equal(half.number, nil)
		local low = CaptureHudView.candle(60, 50.5) :: CaptureHudView.Candle
		Expect.truthy(low.guttering)
		Expect.equal(low.number, 10)
		local out = CaptureHudView.candle(60, 61) :: CaptureHudView.Candle
		Expect.equal(out.fraction, 0)
		Expect.equal(out.number, 0)
	end,

	["candle: it burns only while the pumpkin is away, and never as a fuse"] = function()
		local snap = snapshot({
			pumpkins = {
				["1"] = { status = "HOME", candleEndsAt = 60 },
				["2"] = { status = "CARRIED", carrier = 11, candleEndsAt = 60 },
			},
		})
		local hud = CaptureHudView.build(snap, 1, 10, ctx(1, 11))
		Expect.equal(hud.cards.mine.candle, nil)
		Expect.truthy(hud.cards.theirs.candle ~= nil)
		-- Wax, never sparks: the view has no fuse stages or heat at all.
		Expect.equal((hud.cards.theirs :: any).fuse, nil)
	end,

	["hud: a loose pumpkin shows its return countdown when the server publishes it"] = function()
		local snap = snapshot({
			pumpkins = {
				["1"] = { status = "LOOSE", looseUntil = 18.2 },
				["2"] = { status = "HOME" },
			},
		})
		local hud = CaptureHudView.build(snap, 1, 10, ctx(1, 11))
		Expect.near(hud.cards.mine.looseSeconds :: number, 8.2, 0.001)
		local none = CaptureHudView.build(
			snapshot({ pumpkins = { ["1"] = { status = "LOOSE" }, ["2"] = { status = "HOME" } } }),
			1,
			10,
			ctx(1, 11)
		)
		Expect.equal(none.cards.mine.looseSeconds, nil)
	end,

	["phase: regulation shows the clock, Last Stand and Sudden Death a state plate with word rule and role"] = function()
		local reg = CaptureHudView.build(snapshot(), 1, 100, ctx(1, 11))
		Expect.equal(reg.phase.kind, "regulation")
		Expect.equal(reg.phase.timer, "6:20")
		Expect.equal(reg.phase.word, nil)
		local last = CaptureHudView.build(
			snapshot({ phase = "LAST_STAND", phaseEndsAt = 520, scores = { ["1"] = 2, ["2"] = 1 } }),
			1,
			500,
			ctx(1, 11)
		)
		Expect.equal(last.phase.kind, "lastStand")
		Expect.equal(last.phase.word, "LAST STAND")
		Expect.equal(last.phase.rule, "Moon's pumpkin is still out")
		Expect.equal(last.phase.role, "Get yours back to win")
		Expect.near(last.phase.bar :: number, 20 / 30, 0.001)
		local trailing = CaptureHudView.build(
			snapshot({ phase = "LAST_STAND", phaseEndsAt = 520, scores = { ["1"] = 2, ["2"] = 1 } }),
			2,
			500,
			ctx(2, 21)
		)
		Expect.equal(trailing.phase.role, "Score now to force Sudden Death")
		local sudden = CaptureHudView.build(
			snapshot({ phase = "OVERTIME", phaseEndsAt = 600, scores = { ["1"] = 2, ["2"] = 2 } }),
			1,
			540,
			ctx(1, 11)
		)
		Expect.equal(sudden.phase.word, "SUDDEN DEATH")
		Expect.equal(sudden.phase.rule, "Next capture wins · home rule off")
		Expect.near(sudden.phase.bar :: number, 0.5, 0.001)
		local done = CaptureHudView.build(snapshot({ phase = "ENDED" }), 1, 700, ctx(1, 11))
		Expect.truthy(done.ended)
	end,

	["prompt: pending capture says why, a stolen pumpkin says so, carrying hints at the throw"] = function()
		local pending = CaptureHudView.build(
			snapshot({
				pumpkins = {
					["1"] = { status = "CARRIED", carrier = 21 },
					["2"] = { status = "CARRIED", carrier = 11 },
				},
				pending = { { carrier = 11, team = 1 } },
			}),
			1,
			10,
			ctx(1, 11)
		)
		Expect.equal((pending.prompt :: CaptureHudView.Prompt).kind, "pending")
		Expect.equal(
			(pending.prompt :: CaptureHudView.Prompt).text,
			"Your pumpkin must be home to score"
		)
		local stolen = CaptureHudView.build(
			snapshot({
				pumpkins = {
					["1"] = { status = "CARRIED", carrier = 21 },
					["2"] = { status = "HOME" },
				},
			}),
			1,
			10,
			ctx(1, 12)
		)
		Expect.equal((stolen.prompt :: CaptureHudView.Prompt).kind, "stolen")
		local carry = CaptureHudView.build(
			snapshot({
				pumpkins = {
					["1"] = { status = "HOME" },
					["2"] = { status = "CARRIED", carrier = 11 },
				},
			}),
			1,
			10,
			ctx(1, 11)
		)
		Expect.equal((carry.prompt :: CaptureHudView.Prompt).kind, "carry")
		local none = CaptureHudView.build(snapshot(), 1, 10, ctx(1, 11))
		Expect.equal(none.prompt, nil)
	end,

	["tips: the rules card and the carry hint show a few times a session, then never"] = function()
		local counts: { [string]: number } = {}
		for _ = 1, CaptureHudView.RULES_LIMIT do
			Expect.truthy(CaptureHudView.rulesCard(counts) ~= nil)
		end
		Expect.equal(CaptureHudView.rulesCard(counts), nil)
		for _ = 1, CaptureHudView.CARRY_PROMPT_LIMIT do
			Expect.truthy(CaptureHudView.carryPrompt(counts))
		end
		Expect.falsy(CaptureHudView.carryPrompt(counts))
		Expect.truthy(string.find(CaptureHudView.RULES.headline, "Steal theirs", 1, true) ~= nil)
		for _, line in CaptureHudView.RULES.lines do
			Expect.truthy(#line <= 40, "rules lines stay short for a phone")
			Expect.equal(
				string.find(string.lower(line), "first to", 1, true),
				nil,
				"no first-to copy"
			)
		end
	end,

	-- Events ----------------------------------------------------------------------------------------
	["events: de-duplicated by seq, a joiner baselines, a new round restarts"] = function()
		local batch = { { seq = 3, kind = "A" }, { seq = 1, kind = "B" }, { seq = 2, kind = "C" } }
		local joined, high = CaptureHudView.fresh(nil, batch)
		Expect.equal(#joined, 0)
		Expect.equal(high, 3)
		local fresh, next = CaptureHudView.fresh(1, batch)
		Expect.equal(#fresh, 2)
		Expect.equal(fresh[1].seq, 2)
		Expect.equal(fresh[2].seq, 3)
		Expect.equal(next, 3)
		local again = CaptureHudView.fresh(3, batch)
		Expect.equal(#again, 0)
		-- The counter restarted (a new round): everything is new.
		local reset, low = CaptureHudView.fresh(50, { { seq = 1 }, { seq = 2 } })
		Expect.equal(#reset, 2)
		Expect.equal(low, 2)
		local empty, still = CaptureHudView.fresh(7, {})
		Expect.equal(#empty, 0)
		Expect.equal(still, 7)
		Expect.equal(#CaptureHudView.fresh(0, "garbage"), 0)
	end,

	["events: steals, captures and returns read from my side with team-relative cues"] = function()
		local mine = ctx(1, 11)
		local stolenMine = CaptureHudView.describe(
			{ seq = 1, kind = "PumpkinStolen", owner = 1, pumpkin = 1, userId = 21, team = 2 },
			mine
		) :: CaptureHudView.Beat
		Expect.equal(stolenMine.text, "Bone stole your pumpkin")
		Expect.equal(stolenMine.cue, "Capture_StolenMine")
		Expect.truthy(stolenMine.banner)
		Expect.equal(stolenMine.tone, "bad")
		local stolenTheirs = CaptureHudView.describe(
			{ seq = 2, kind = "PumpkinStolen", owner = 2, pumpkin = 2, userId = 11, team = 1 },
			mine
		) :: CaptureHudView.Beat
		Expect.equal(stolenTheirs.cue, "Capture_StolenTheirs")
		Expect.falsy(stolenTheirs.banner)
		local scored = CaptureHudView.describe(
			{ seq = 3, kind = "Captured", team = 1, carrier = 11, scores = { 2, 1 } },
			mine
		) :: CaptureHudView.Beat
		Expect.equal(scored.text, "Moon captured · 2–1")
		Expect.equal(scored.cue, "Capture_ScoredMine")
		Expect.equal(scored.detail, "You")
		local conceded = CaptureHudView.describe(
			{ seq = 4, kind = "Captured", team = 2, carrier = 21, scores = { 1, 2 } },
			mine
		) :: CaptureHudView.Beat
		Expect.equal(conceded.text, "Bone captured · 1–2")
		Expect.equal(conceded.cue, "Capture_ScoredTheirs")
		Expect.equal(conceded.tone, "bad")
		-- From the other team the same capture reads the other way round.
		local other = CaptureHudView.describe(
			{ seq = 3, kind = "Captured", team = 1, carrier = 11, scores = { 2, 1 } },
			ctx(2, 21)
		) :: CaptureHudView.Beat
		Expect.equal(other.text, "Moon captured · 1–2")
		Expect.equal(other.cue, "Capture_ScoredTheirs")
	end,

	["events: a scored return is the capture's story, other returns say why"] = function()
		local mine = ctx(1, 11)
		Expect.equal(
			CaptureHudView.describe(
				{ kind = "PumpkinReturned", owner = 1, reason = "scored" },
				mine
			),
			nil
		)
		local recovered = CaptureHudView.describe(
			{ kind = "PumpkinReturned", owner = 1, reason = "recovered" },
			mine
		) :: CaptureHudView.Beat
		Expect.equal(recovered.cue, "Capture_ReturnedMine")
		Expect.truthy(recovered.banner)
		local denied = CaptureHudView.describe(
			{ kind = "PumpkinReturned", owner = 2, reason = "recovered" },
			mine
		) :: CaptureHudView.Beat
		Expect.equal(denied.cue, "Capture_ReturnedTheirs")
		Expect.equal(denied.text, "They took it back")
		local candle = CaptureHudView.describe(
			{ kind = "PumpkinReturned", owner = 2, reason = "candle" },
			mine
		) :: CaptureHudView.Beat
		Expect.equal(candle.text, "The Candle ran out")
	end,

	["events: Last Stand and Sudden Death make a banner, regulation and noise make nothing"] = function()
		local mine = ctx(1, 11)
		local last =
			CaptureHudView.describe({ kind = "PhaseChanged", phase = "LAST_STAND" }, mine) :: CaptureHudView.Beat
		Expect.equal(last.text, "LAST STAND")
		Expect.equal(last.cue, "Capture_LastStand")
		local sudden =
			CaptureHudView.describe({ kind = "PhaseChanged", phase = "OVERTIME" }, mine) :: CaptureHudView.Beat
		Expect.equal(sudden.cue, "Capture_Overtime")
		Expect.equal(
			CaptureHudView.describe({ kind = "PhaseChanged", phase = "REGULATION" }, mine),
			nil
		)
		Expect.equal(CaptureHudView.describe({ kind = "Credit" }, mine), nil)
		Expect.equal(CaptureHudView.describe({ kind = "PumpkinThrown" }, mine), nil)
		Expect.equal(CaptureHudView.describe({ kind = "Jostled", carrier = 12 }, mine), nil)
		local jostle =
			CaptureHudView.describe({ kind = "Jostled", carrier = 11 }, mine) :: CaptureHudView.Beat
		Expect.equal(jostle.cue, "Capture_Jostle")
		local fumble = CaptureHudView.describe(
			{ kind = "PumpkinDropped", carrier = 11, cause = "fumble" },
			mine
		) :: CaptureHudView.Beat
		Expect.equal(fumble.cue, "Capture_Fumble")
		Expect.equal(
			CaptureHudView.describe(
				{ kind = "PumpkinDropped", carrier = 11, cause = "thrown" },
				mine
			),
			nil
		)
		local warn = CaptureHudView.describe(
			{ kind = "CandleWarning", pumpkin = 2, secondsLeft = 10 },
			mine
		) :: CaptureHudView.Beat
		Expect.equal(warn.cue, "Capture_CandleWarn")
	end,

	["audio: every cue the HUD can ask for is registered and silent until its sound exists"] = function()
		for _, name in CaptureHudView.CUES do
			local cue = SoundRegistry.get(name)
			Expect.truthy(cue ~= nil, name .. " is not registered")
			Expect.truthy(SoundRegistry.silent(name), name .. " has no approved sound yet")
			Expect.truthy((cue :: any).pending ~= nil, name .. " names the sound it waits for")
		end
		-- Every cue a beat can carry is one of the listed ones.
		local listed: { [string]: boolean } = {}
		for _, name in CaptureHudView.CUES do
			listed[name] = true
		end
		local events = {
			{ kind = "PumpkinStolen", owner = 1, team = 2 },
			{ kind = "PumpkinStolen", owner = 2, team = 1 },
			{ kind = "Captured", team = 1, scores = { 1, 0 } },
			{ kind = "Captured", team = 2, scores = { 1, 1 } },
			{ kind = "PumpkinReturned", owner = 1, reason = "idle" },
			{ kind = "PumpkinReturned", owner = 2, reason = "idle" },
			{ kind = "CapturePending", carrier = 11 },
		}
		for _, event in events do
			local beat = CaptureHudView.describe(event, ctx(1, 11))
			if beat and beat.cue then
				Expect.truthy(listed[beat.cue], beat.cue)
			end
		end
	end,

	-- Layout ----------------------------------------------------------------------------------------
	["layout: the Capture HUD fits every device at every UI size without overlaps or touch conflicts"] = function()
		for _, device in UiLayout.DEVICES do
			for _, scale in { 0.8, 1, 1.2, 1.4 } do
				local canvas = UiLayout.canvasFor(device, scale)
				local label = string.format("%s @%.1f", device.name, scale)
				local layout = CaptureLayout.hud(canvas)
				local problems = UiLayout.problems(canvas, CaptureLayout.items(canvas, layout))
				if #problems > 0 then
					error(label .. ": " .. table.concat(problems, "; "))
				end
				for index, group in CaptureLayout.slipItems(layout, false) do
					local items = CaptureLayout.items(canvas, layout)
					for _, slip in group do
						table.insert(items, slip)
					end
					local slipProblems = UiLayout.problems(canvas, items)
					-- The feed is optional chrome: judged only where it is shown.
					if
						#slipProblems > 0 and not (group[1].name == "feed" and layout.feed.w == 0)
					then
						error(
							label .. " slip " .. index .. ": " .. table.concat(slipProblems, "; ")
						)
					end
				end
			end
		end
	end,

	["layout: carrying moves the slips right of centre, clear of the held pumpkin's column"] = function()
		for _, device in UiLayout.DEVICES do
			local canvas = UiLayout.canvasFor(device, 1)
			local layout = CaptureLayout.hud(canvas)
			Expect.truthy(layout.carryPlate.x >= canvas.w / 2, device.name)
			Expect.truthy(layout.carryBanner.x >= canvas.w / 2, device.name)
			local hud = UiLayout.hud(canvas)
			Expect.truthy(
				layout.carryPlate.x + layout.carryPlate.w <= canvas.w + 0.5,
				device.name .. " carry plate inside the canvas"
			)
			Expect.truthy(layout.carryPlate.x >= hud.carryObjective.x - 0.5, device.name)
		end
	end,

	["layout: my side is always left and the feed is hidden on phones"] = function()
		local desktop = CaptureLayout.hud(UiLayout.canvasFor(UiLayout.DEVICES[1], 1))
		Expect.truthy(desktop.mine.x < desktop.clock.x and desktop.clock.x < desktop.theirs.x)
		Expect.truthy(desktop.feed.w > 0)
		for _, device in UiLayout.DEVICES do
			local canvas = UiLayout.canvasFor(device, 1)
			local layout = CaptureLayout.hud(canvas)
			Expect.equal(layout.feed.w > 0, not canvas.touch, device.name)
		end
	end,

	-- Results ---------------------------------------------------------------------------------------
	["results: a win names the team the rules named and says whose win it was"] = function()
		local results = {
			mode = "capture_the_pumpkin",
			teamOutcome = {
				kind = "win",
				team = 2,
				reason = "target",
				scores = { ["1"] = 1, ["2"] = 3 },
			},
			board = {},
		}
		local mine = CaptureResultsView.build(results, nil, 2)
		Expect.equal((mine.banner :: CaptureResultsView.Banner).word, "BONE WINS")
		Expect.equal((mine.banner :: CaptureResultsView.Banner).line, "Your team won")
		Expect.equal((mine.banner :: CaptureResultsView.Banner).tone, "won")
		Expect.equal((mine.score :: CaptureResultsView.ScoreLine).text, "BONE 3 – 1 MOON")
		local lost = CaptureResultsView.build(results, nil, 1)
		Expect.equal((lost.banner :: CaptureResultsView.Banner).line, "Your team lost")
		Expect.equal((lost.score :: CaptureResultsView.ScoreLine).text, "MOON 1 – 3 BONE")
		local spectator = CaptureResultsView.build(results, nil, 0)
		Expect.equal((spectator.banner :: CaptureResultsView.Banner).tone, "neutral")
	end,

	["results: a draw is a draw, never a team win, whatever the individual scores say"] = function()
		local results = {
			teamOutcome = { kind = "draw", reason = "overtime", scores = { ["1"] = 2, ["2"] = 2 } },
			board = { { userId = 11, team = 1, score = 40 }, { userId = 21, team = 2, score = 5 } },
		}
		for _, team in { 0, 1, 2 } do
			local view = CaptureResultsView.build(results, nil, team)
			local banner = view.banner :: CaptureResultsView.Banner
			Expect.equal(banner.kind, "draw")
			Expect.equal(banner.word, "DRAW")
			Expect.equal(banner.team, nil)
			Expect.equal(banner.tone, "draw")
			Expect.equal(banner.line, "Neither team won")
		end
	end,

	["results: with no published outcome nothing is guessed; the final snapshot is the fallback"] = function()
		local board =
			{ { userId = 11, team = 1, score = 40 }, { userId = 21, team = 2, score = 5 } }
		local unknown = CaptureResultsView.build({ board = board }, nil, 1)
		Expect.truthy(unknown.isCapture, "team rows make it a team result")
		Expect.equal(unknown.banner, nil, "no winner is inferred from the board")
		local fallback = CaptureResultsView.build({ board = board }, {
			phase = "ENDED",
			outcome = { kind = "win", team = 1, reason = "timer" },
			scores = { ["1"] = 2, ["2"] = 1 },
		}, 1)
		Expect.equal((fallback.banner :: CaptureResultsView.Banner).word, "MOON WINS")
		local notEnded = CaptureResultsView.build(
			{ board = board },
			{ phase = "REGULATION", outcome = { kind = "win", team = 1 } },
			1
		)
		Expect.equal(notEnded.banner, nil, "a live snapshot is not a result")
	end,

	["results: Keep the Pumpkin results pass through untouched"] = function()
		local keep =
			CaptureResultsView.build({ board = { { userId = 1, team = 0, score = 10 } } }, nil, 0)
		Expect.falsy(keep.isCapture)
		Expect.equal(keep.banner, nil)
		Expect.equal(keep.score, nil)
		Expect.falsy(CaptureResultsView.isCapture(nil, nil))
	end,

	["results: per-player counters and the stat line come from the board"] = function()
		local view = CaptureResultsView.build({
			mode = "capture_the_pumpkin",
			board = {
				{ userId = 11, team = 1, captures = 2, returns = 1, carrierStops = 3 },
				{ userId = 21, team = 2 },
			},
		}, nil, 1)
		local stats = view.stats[11]
		Expect.equal(stats.captures, 2)
		Expect.equal(stats.returns, 1)
		Expect.equal(stats.stops, 3)
		Expect.equal(CaptureResultsView.statLine(stats), "Caps 2 · Returns 1 · Stops 3")
		Expect.equal(CaptureResultsView.statLine(view.stats[21]), nil)
		Expect.equal(CaptureResultsView.statLine(nil), nil)
	end,

	["results: the board carries the counters and the team outcome from the frozen result"] = function()
		local function member(userId: number, team: number): any
			return {
				userId = userId,
				actorId = userId,
				monster = "ghost",
				attack = "phase_glide",
				team = team,
				joinedAt = 0,
			}
		end
		local result = CaptureResult.build({
			matchId = "cap-ui-1",
			matchType = "Casual",
			beginner = false,
			map = "last_train",
			startedAt = 0,
			endedAt = 300,
			completion = "target",
			roster = { member(1, 1), member(2, 2) },
			outcome = { kind = "win", team = 1, reason = "target" },
			scores = { [1] = 3, [2] = 1 },
			credit = { [1] = { captures = 3, returns = 1, interceptions = 1, carrierStops = 2 } },
			activity = {},
		})
		local board = ResultsViews.scoreboard(result)
		local first: ResultsViews.ScoreRow? = nil
		for _, row in board do
			if row.userId == 1 then
				first = row
			end
		end
		local row = first :: ResultsViews.ScoreRow
		Expect.equal(row.captures, 3)
		Expect.equal(row.returns, 2, "returns count interceptions too")
		Expect.equal(row.carrierStops, 2)
		local outcome = ResultsViews.teamOutcome(result) :: ResultsViews.TeamOutcomeView
		Expect.equal(outcome.kind, "win")
		Expect.equal(outcome.team, 1)
		Expect.equal(outcome.scores["1"], 3)
		Expect.equal(outcome.scores["2"], 1)
		local draw = CaptureResult.build({
			matchId = "cap-ui-2",
			matchType = "Casual",
			beginner = false,
			map = "last_train",
			startedAt = 0,
			endedAt = 300,
			completion = "draw",
			roster = { member(1, 1), member(2, 2) },
			outcome = { kind = "draw", reason = "overtime" },
			scores = { [1] = 2, [2] = 2 },
			credit = {},
			activity = {},
		})
		local drawn = ResultsViews.teamOutcome(draw) :: ResultsViews.TeamOutcomeView
		Expect.equal(drawn.kind, "draw")
		Expect.equal(drawn.team, nil)
		-- A Keep result has no team outcome.
		Expect.equal(MatchResult.entryFor(draw, 1) ~= nil, true)
	end,

	-- Grab/Throw focus ------------------------------------------------------------------------------
	["focus: one pumpkin (Keep) is always the pumpkin, whatever its state"] = function()
		local keep = { { holder = 0, locked = true, owner = 0, status = nil, distance = 50 } }
		local index, takeable = ActionCooldownView.focus(keep, 0, 7)
		Expect.equal(index, 1)
		Expect.falsy(takeable, "locked: not takeable")
		local open = { { holder = 0, locked = false, owner = 0, status = nil, distance = 5 } }
		local _, can = ActionCooldownView.focus(open, 0, 7)
		Expect.truthy(can)
	end,

	["focus: the pumpkin I hold wins, then the nearest one a press could take"] = function()
		local list: { ActionCooldownView.PumpkinFacts } = {
			{ holder = 0, locked = false, owner = 1, status = "HOME", distance = 4 }, -- my own, at home
			{ holder = 7, locked = false, owner = 2, status = "CARRIED", distance = 0 }, -- I carry it
		}
		local index, takeable = ActionCooldownView.focus(list, 1, 7)
		Expect.equal(index, 2)
		Expect.truthy(takeable)
		-- Not carrying: my own pumpkin at home is not takeable, their pumpkin is.
		list[2].holder = 0
		list[2].status = "HOME"
		list[2].distance = 30
		local steal, canSteal = ActionCooldownView.focus(list, 1, 7)
		Expect.equal(steal, 2)
		Expect.truthy(canSteal)
		-- Mine is loose: sending it home is takeable, and it is the nearest.
		list[1].status = "LOOSE"
		local home, canReturn = ActionCooldownView.focus(list, 1, 7)
		Expect.equal(home, 1)
		Expect.truthy(canReturn)
	end,

	["focus: nothing takeable disables the press instead of offering a no-op"] = function()
		local list: { ActionCooldownView.PumpkinFacts } = {
			{ holder = 0, locked = false, owner = 1, status = "HOME", distance = 4 },
			{ holder = 0, locked = true, owner = 2, status = "HOME_REARMING", distance = 30 },
		}
		local index, takeable = ActionCooldownView.focus(list, 1, 7)
		Expect.truthy(index ~= nil)
		Expect.falsy(takeable)
		-- Someone else holds the nearest one: still not takeable (hit them to make them drop it).
		list[2].holder = 21
		list[2].locked = false
		list[2].status = "CARRIED"
		local held, heldTakeable = ActionCooldownView.focus(list, 1, 7)
		Expect.equal(held, 2)
		Expect.falsy(heldTakeable)
		Expect.equal(ActionCooldownView.focus({}, 1, 7), nil)
	end,
}
