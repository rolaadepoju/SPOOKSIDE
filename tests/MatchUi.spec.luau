--!strict
-- The match-side runtime UI's rules, headless: one route at a time (UX/UiRoute), the Keep HUD from
-- the server's real scores (UX/KeepHudView), the Lit Fuse in three wordy stages, monster select
-- with exactly one canonical attack per monster (UX/MonsterSelectView), the postmatch sequence
-- from frozen results and settled rewards (UX/PostmatchView), Ink Snap under Reduced Motion
-- (UX/MotionPolicy), live input glyphs (UX/InputGlyphs) and the focus contracts.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Expect = require(script.Parent.Expect)

local Shared = ReplicatedStorage.Shared
local AttackCatalog = require(Shared.Catalog.AttackCatalog)
local CurrentGame = require(Shared.Platform.CurrentGame)
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)
local InputGlyphs = require(Shared.UX.InputGlyphs)
local KeepHudView = require(Shared.UX.KeepHudView)
local MonsterSelectView = require(Shared.UX.MonsterSelectView)
local MotionPolicy = require(Shared.UX.MotionPolicy)
local PostmatchView = require(Shared.UX.PostmatchView)
local SliceFocusMaps = require(Shared.UX.SliceFocusMaps)
local UiRoute = require(Shared.UX.UiRoute)
local HubCasualSession = require(ServerScriptService.Server.Platform.HubCasualSession)

local function names(userId: number): string
	return ({ [1] = "Nightowl", [7] = "BoneDaddy", [9] = "hexley" })[userId] or "A monster"
end

local function hub(casual: string?, phase: string?, extra: { [string]: any }?): UiRoute.Route
	local facts: any = { role = "Hub", casual = casual, phase = phase }
	for key, value in extra or {} do
		facts[key] = value
	end
	return UiRoute.route(facts)
end

return {
	["PLAYING suppresses the Hub chrome; social and queued players keep it"] = function()
		for _, phase in { "Waiting", "Loadout", "Live", "Podium", "Closed" } do
			Expect.truthy(hub("social", phase).hubChrome, "social " .. phase)
			Expect.truthy(hub("queued", phase).hubChrome, "queued " .. phase)
			Expect.truthy(hub(nil, phase).hubChrome, "no state yet " .. phase)
		end
		for _, phase in
			{
				"Locked",
				"Intro",
				"Countdown",
				"Live",
				"Ending",
				"Podium",
				"Scoreboard",
				"Rewards",
				"Closed",
			}
		do
			Expect.falsy(hub("playing", phase).hubChrome, "playing " .. phase)
			Expect.falsy(hub("postmatch", phase).hubChrome, "postmatch " .. phase)
		end
	end,

	["a social player on the Hub never receives the Keep HUD or any match screen"] = function()
		for _, casual in { "social", "queued" } do
			for _, phase in
				{
					"Waiting",
					"Loadout",
					"Live",
					"Ending",
					"Podium",
					"Scoreboard",
					"Rewards",
					"Closed",
				}
			do
				Expect.equal(hub(casual, phase).match, "none", casual .. " " .. phase)
			end
		end
		Expect.equal(UiRoute.route({ role = "Router", phase = "Live" }).match, "none")
	end,

	["a Keep participant receives the Keep HUD (and the quick select once as a joiner)"] = function()
		Expect.equal(hub("playing", "Live").match, "hud")
		Expect.equal(hub("playing", "Live", { quickLoadout = true }).match, "quickSelect")
		Expect.equal(UiRoute.route({ role = "Match", phase = "Live" }).match, "hud")
		-- THE YARD follows the player's own state like the Hub: a social Yard player has no HUD.
		Expect.equal(UiRoute.route({ role = "Beginner", phase = "Live" }).match, "none")
		Expect.equal(
			UiRoute.route({ role = "Beginner", casual = "playing", phase = "Live" }).match,
			"hud"
		)
		Expect.equal(UiRoute.route({ role = "", phase = "Live" }).match, "hud")
		Expect.equal(hub("playing", "Countdown").match, "cinematic")
	end,

	["return to social restores the Hub UI; tucking monster select away shows the ticket"] = function()
		Expect.falsy(hub("postmatch", "Closed").hubChrome)
		local back = hub("social", "Closed")
		Expect.truthy(back.hubChrome)
		Expect.equal(back.match, "none")
		Expect.equal(hub("loadout", "Loadout").match, "select")
		Expect.falsy(hub("loadout", "Loadout").hubChrome)
		local tucked = hub("loadout", "Loadout", { selectHidden = true })
		Expect.truthy(tucked.hubChrome)
		Expect.equal(tucked.match, "none")
		Expect.equal(hub("ready", "Loadout").match, "select")
	end,

	["old and new UI are never up together: one route, one match view"] = function()
		local casuals = { "social", "queued", "loadout", "ready", "playing", "postmatch" }
		local phases = {
			"Waiting",
			"Loadout",
			"Locked",
			"Live",
			"Ending",
			"Outro",
			"Podium",
			"Scoreboard",
			"Rewards",
			"Closed",
		}
		local views: { [string]: boolean } = {}
		for _, view in
			{
				"none",
				"waiting",
				"select",
				"quickSelect",
				"cinematic",
				"hud",
				"ending",
				"top3",
				"scoreboard",
				"rewards",
				"choice",
			}
		do
			views[view] = true
		end
		for _, casual in casuals do
			for _, phase in phases do
				for _, hidden in { false, true } do
					local route = hub(casual, phase, { selectHidden = hidden })
					Expect.truthy(views[route.match], route.match)
					-- The Hub chrome and a match screen never show at once.
					Expect.falsy(route.hubChrome and route.match ~= "none", casual .. " " .. phase)
				end
			end
		end
		-- A local skip moves results forward only, never into the choice before Closed.
		Expect.equal(
			UiRoute.route({ role = "Match", phase = "Podium", skippedTo = "scoreboard" }).match,
			"scoreboard"
		)
		Expect.equal(
			UiRoute.route({ role = "Match", phase = "Scoreboard", skippedTo = "top3" }).match,
			"scoreboard"
		)
		Expect.equal(UiRoute.skipTarget("rewards"), nil)
		Expect.equal(UiRoute.skipTarget("top3"), "scoreboard")
	end,

	["Keep HUD reads the runtime's real scores, place, leader and carrier"] = function()
		local rows = { { u = 7, s = 31.8 }, { u = 1, s = 12.4 }, { u = 9, s = 2 } }
		local hud = KeepHudView.build(rows, 1, 7, 2, 130, names)
		Expect.equal(hud.you.score, "12")
		Expect.equal(hud.you.place, 2)
		Expect.equal(hud.timer, "2:10")
		local leader = hud.leader :: any
		Expect.equal(leader.name, "BoneDaddy")
		Expect.equal(leader.score, "31")
		Expect.equal(leader.label, "LEADER")
		Expect.equal(hud.objective.kind, "other")
		Expect.equal(hud.objective.text, "BoneDaddy has it")
		Expect.falsy(hud.carrying)
		local mine = KeepHudView.build(rows, 7, 7, 1, 10, names)
		Expect.truthy(mine.carrying)
		Expect.equal(mine.objective.text, "You have it")
		Expect.equal((mine.leader :: any).label, "YOU LEAD")
		Expect.equal((mine.leader :: any).score, "by 19")
		local loose = KeepHudView.build({}, 3, 0, 3, 0, names)
		Expect.equal(loose.you.score, "0")
		Expect.equal(loose.leader, nil)
		Expect.equal(loose.objective.text, "Grab the pumpkin!")
		Expect.equal(loose.objective.fuse.stage, 0, "no carrier, no fuse")
	end,

	["Keep HUD shows the score alone: no target, no denominator (timer-based Keep)"] = function()
		local none = KeepHudView.build({ { u = 1, s = 860 } }, 1, 0, 0, 60, names)
		Expect.equal(none.you.score, "860")
		Expect.equal((none.you :: any).target, nil)
		local big = KeepHudView.build({ { u = 1, s = 1240 } }, 1, 0, 0, 60, names)
		Expect.equal(big.you.score, "1,240")
		Expect.equal(string.find(big.you.score, "/", 1, true), nil)
	end,

	["Lit Fuse has three visual stages with words: LIT, HOT, POP!"] = function()
		Expect.equal(KeepHudView.FUSE_STAGES, 3)
		Expect.deepEqual(KeepHudView.fuse(0).pips, { false, false, false })
		Expect.equal(KeepHudView.fuse(0).word, nil)
		Expect.deepEqual(KeepHudView.fuse(1).pips, { true, false, false })
		Expect.equal(KeepHudView.fuse(1).word, "LIT")
		Expect.equal(KeepHudView.fuse(2).word, "HOT")
		Expect.deepEqual(KeepHudView.fuse(3).pips, { true, true, true })
		Expect.equal(KeepHudView.fuse(3).word, "POP!")
		Expect.truthy(KeepHudView.fuse(3).urgent)
		Expect.falsy(KeepHudView.fuse(2).urgent)
		Expect.equal(KeepHudView.fuse(9).stage, 3, "clamped")
		-- Urgent but not obnoxious: nothing pulses past the caps.
		Expect.equal(MotionPolicy.pulseHz(5, false), 3)
		Expect.equal(MotionPolicy.pulseHz(5, true), 1)
	end,

	["Lit Fuse never shows a number"] = function()
		for stage = 0, 3 do
			local fuse = KeepHudView.fuse(stage)
			for _, text in { fuse.word or "" } do
				Expect.equal(string.match(text, "%d"), nil, "stage " .. stage)
			end
			local hud = KeepHudView.build({ { u = 1, s = 3 } }, 1, 1, stage, 30, names)
			Expect.equal(string.match(hud.objective.text, "%d"), nil)
		end
	end,

	["contextual tips show on the first 3 triggers only"] = function()
		local counts = {}
		for _ = 1, 3 do
			Expect.equal(KeepHudView.tip("hot", counts), "Too hot? Throw it!")
		end
		Expect.equal(KeepHudView.tip("hot", counts), nil)
		Expect.equal(KeepHudView.tip("carry", counts), "Keep it! Holding it scores.")
		local loose = KeepHudView.build({}, 1, 0, 0, 0, names).objective
		local carrying = KeepHudView.build({}, 1, 1, 0, 0, names).objective
		local hot = KeepHudView.build({}, 1, 1, 2, 0, names).objective
		Expect.equal(KeepHudView.tipEvent(loose, carrying), "carry")
		Expect.equal(KeepHudView.tipEvent(carrying, hot), "hot")
		Expect.equal(KeepHudView.tipEvent(hot, loose), "loose")
		Expect.equal(KeepHudView.tipEvent(hot, hot), nil)
		-- A tip adds something: it never repeats the objective plaque under it (Studio check).
		Expect.truthy(KeepHudView.tip("loose", {}) ~= loose.text)
	end,

	["monster select shows exactly the canonical attack per monster; no attack selector"] = function()
		local expected = {
			werewolf = { "The Hunchback Hunter", "Pounce" },
			witch = { "The Hat That Walks", "Hex Gust" },
			ghost = { "The Taffy Phantom", "Phase Glide" },
			skeleton = { "The Rattle Bruiser", "Rattle Apart" },
		}
		local seen = 0
		for _, def in MonsterCatalog.playable() do
			local hero = MonsterSelectView.hero(def.id) :: MonsterSelectView.Hero
			local attack = hero.attack :: MonsterSelectView.AttackCard
			Expect.equal(attack.id, def.starterAttack, def.id)
			Expect.equal(
				attack.name,
				(AttackCatalog.get(def.starterAttack :: string) :: any).displayName
			)
			local launch = expected[def.id]
			if launch then
				seen += 1
				Expect.equal(hero.epithet, launch[1])
				Expect.equal(attack.name, launch[2])
			end
		end
		Expect.equal(seen, 4, "the four launch monsters")
		Expect.equal(MonsterSelectView.attack("werewolf").carrierTag, "Weaker while carrying")
		Expect.equal(MonsterSelectView.attack("skeleton").carrierTag, "Drops the pumpkin")
		Expect.equal(MonsterSelectView.attack("witch").carrierTag, nil)
		-- One card, one attack: the select's focus contract has no attack node.
		for _, id in { "LS-01", "LS-01-HUB", "JIP-01" } do
			local screen = SliceFocusMaps.get(id) :: any
			Expect.equal(screen.nodes.attack, nil, id)
		end
	end,

	["monster selection keeps the preview, the selection and READY's commitment apart"] = function()
		local selection = MonsterSelectView.newSelection(nil, "werewolf")
		MonsterSelectView.preview(selection, "witch") -- browsing
		local shown, selected = {}, {}
		for _, entry in MonsterSelectView.rail(selection) do
			if entry.shown then
				table.insert(shown, entry.id)
			end
			if entry.selected then
				table.insert(selected, entry.id)
			end
		end
		Expect.deepEqual(shown, { "witch" }, "the hero previews what is browsed")
		Expect.deepEqual(selected, { "werewolf" }, "browsing only previews")
		Expect.equal(MonsterSelectView.ready(selection), "werewolf")
		Expect.equal(MonsterSelectView.step("werewolf", 1), "witch")
		Expect.equal(
			MonsterSelectView.step("werewolf", -1),
			MonsterCatalog.playable()[#MonsterCatalog.playable()].id
		)
		-- 8 per page by default; a 20-monster roster pages, nothing is cut.
		Expect.equal(MonsterSelectView.pages(20), 3)
		Expect.equal(MonsterSelectView.pages(4), 1)
		Expect.equal(MonsterSelectView.readyLine(8, 12), "8/12 ready")
		Expect.equal(MonsterSelectView.readyLine(nil, 12), nil)
	end,

	["the Ready flow still works: loadout → READY → ready → in at the lock"] = function()
		local session = HubCasualSession.new()
		local loadout: any = {
			matchId = "m1",
			modeId = "keep_the_pumpkin",
			mapId = "crooked_suburb",
			phase = "Loadout",
			joinInProgress = true,
			joinCutoff = 60,
			participants = 2,
			capacity = 16,
			minPlayers = 2,
			ready = {},
			settled = false,
		}
		HubCasualSession.play(session, 1, loadout)
		Expect.equal(HubCasualSession.state(session, 1), "loadout")
		Expect.equal(HubCasualSession.view(session, 1, loadout).primary, "READY")
		Expect.equal(CurrentGame.INTENTS.READY, "ReadyUp")
		loadout.ready[1] = true -- the server accepted ReadyUp
		HubCasualSession.update(session, loadout, 0)
		Expect.equal(HubCasualSession.state(session, 1), "ready")
		loadout.phase = "Locked"
		local moves = HubCasualSession.update(session, loadout, 0)
		Expect.equal(HubCasualSession.state(session, 1), "playing")
		Expect.equal(moves[1].kind, "enterGameplay")
		Expect.equal(
			UiRoute.route({ role = "Hub", casual = "playing", phase = "Locked" }).match,
			"cinematic"
		)
	end,

	["Top 3 receives real placement data from the frozen board"] = function()
		local results = {
			top = {
				{ placement = 2, userId = 1, monster = "werewolf", score = 31.8 },
				{ placement = 1, userId = 7, monster = "skeleton", score = 48 },
				{ placement = 3, userId = 9, monster = "witch", score = 22.5 },
			},
		}
		local slots = PostmatchView.top3(results, 1, names)
		Expect.equal(#slots, 3)
		Expect.equal(slots[1].placement, 1)
		Expect.equal(slots[1].name, "BoneDaddy")
		Expect.equal(slots[1].score, "48")
		Expect.equal(slots[1].scale, PostmatchView.WINNER_SCALE)
		Expect.equal(slots[1].plinth, "1")
		Expect.equal(slots[2].score, "31.8")
		Expect.truthy(slots[2].isMe)
		Expect.equal(slots[2].scale, 1)
		Expect.equal(slots[2].rank, 2)
		Expect.equal(slots[2].plinth, "2")
		Expect.deepEqual(PostmatchView.REVEAL_ORDER, { 3, 2, 1 })
		Expect.equal(PostmatchView.TOP3_AUTO_SECONDS, 6)
		Expect.equal(#PostmatchView.top3(nil, 1, names), 0, "no board, no invented podium")
		Expect.equal(#PostmatchView.top3({ top = { results.top[2] } }, 1, names), 1)
	end,

	["the scoreboard highlights exactly one YOU row and reads the real board"] = function()
		local results = {
			board = {
				{
					placement = 1,
					userId = 7,
					monster = "skeleton",
					score = 48,
					possession = 48.2,
					steals = 6,
					left = false,
				},
				{
					placement = 2,
					userId = 1,
					monster = "werewolf",
					score = 31.8,
					possession = 31,
					left = false,
				},
				{
					placement = 3,
					userId = 9,
					monster = "witch",
					score = 0,
					possession = 0,
					left = true,
				},
			},
		}
		local board = PostmatchView.scoreboard(results, 1, names)
		local mine = 0
		for _, row in board.rows do
			if row.isMe then
				mine += 1
			end
		end
		Expect.equal(mine, 1)
		Expect.equal(board.youIndex, 2)
		Expect.equal(board.header, "You placed 2nd of 3")
		Expect.equal(board.rows[1].held, "0:48")
		Expect.equal(board.rows[1].steals, "6")
		Expect.equal(
			board.rows[2].steals,
			nil,
			"a board without steals shows none, never a made-up 0"
		)
		Expect.equal(board.rows[2].held, "0:31")
		Expect.equal(board.rows[3].place, "–")
		Expect.truthy(board.rows[3].left)
		Expect.truthy(board.rows[1].podium)
		local stranger = PostmatchView.scoreboard(results, 55, names)
		Expect.equal(stranger.youIndex, nil)
		Expect.equal(stranger.header, nil)
	end,

	["rewards use this match's settled result only, and never double up"] = function()
		local settled = {
			matchId = "m1",
			state = "saved",
			official = true,
			placement = 2,
			players = 12,
			lines = { { kind = "xp", amount = 180 }, { kind = "coins", amount = 120 } },
			withheld = {},
			levelTo = 8,
		}
		local view = PostmatchView.rewards(settled, "m1", "Keep the Pumpkin")
		Expect.equal(view.title, "Nice haunting!")
		Expect.equal(view.kicker, "2ND OF 12 · KEEP THE PUMPKIN")
		Expect.equal(#view.tiles, 2)
		Expect.equal(view.tiles[1].amount, 180)
		Expect.equal(view.tiles[2].label, "COINS")
		Expect.equal(view.levelUp, 8)
		Expect.equal(view.emptyHaul, false)
		Expect.deepEqual(
			PostmatchView.rewards(settled, "m1", "Keep the Pumpkin"),
			view,
			"same input, same tiles"
		)
		-- Another match's result, or none yet: nothing is shown as earned.
		Expect.equal(#PostmatchView.rewards(settled, "m2", nil).tiles, 0)
		local waiting = PostmatchView.rewards(nil, "m1", nil)
		Expect.equal(waiting.state, "waiting")
		Expect.deepEqual(waiting.notes, { "Saving your haul…" })
		Expect.equal(waiting.emptyHaul, false, "saving is never stamped NO HAUL")
		-- Still being saved: no amounts until the server says saved.
		local pending = PostmatchView.rewards(
			{ matchId = "m1", state = "pending", lines = settled.lines, withheld = {} },
			"m1",
			nil
		)
		Expect.equal(#pending.tiles, 0)
		Expect.deepEqual(pending.notes, { "Saving your rewards…" })
		Expect.equal(pending.emptyHaul, false)
		local withheld = PostmatchView.rewards({
			matchId = "m1",
			state = "saved",
			official = true,
			lines = {},
			withheld = { "insufficient participation" },
		}, "m1", nil)
		Expect.deepEqual(withheld.notes, { "Grab the pumpkin to earn from a match!" })
		-- An empty haul never celebrates (Studio check): no "Nice haunting!", no "Here's your haul."
		Expect.equal(withheld.title, "No haul this time")
		Expect.equal(withheld.marginNote, nil)
		-- The saved empty haul is the one the inked NO HAUL slip is for.
		Expect.equal(withheld.emptyHaul, true)
	end,

	["Play Next queues this Hub's next round on the same server; Back to Town is social"] = function()
		local choice = PostmatchView.choice("Hub") :: PostmatchView.Choice
		Expect.equal(choice.primary, "PLAY_NEXT")
		Expect.equal(choice.primaryLabel, "PLAY NEXT")
		Expect.equal(choice.secondary, "RETURN_SOCIAL")
		Expect.equal(choice.secondaryLabel, "BACK TO TOWN")
		Expect.equal(CurrentGame.INTENTS.PLAY_NEXT, "casual.playAgain")
		Expect.equal(CurrentGame.INTENTS.RETURN_SOCIAL, "hub.return")
		local session = HubCasualSession.new()
		local closed: any = {
			matchId = "m1",
			modeId = "keep_the_pumpkin",
			mapId = "crooked_suburb",
			phase = "Closed",
			joinInProgress = true,
			joinCutoff = 60,
			participants = 2,
			capacity = 16,
			minPlayers = 2,
			ready = {},
			settled = true,
		}
		session.entries[1] = { state = "postmatch", matchId = "m1", next = false, joiner = false }
		Expect.equal(HubCasualSession.view(session, 1, closed).primary, "PLAY_NEXT")
		local again = HubCasualSession.playNext(session, 1, closed)
		Expect.equal(again.state, "queued")
		Expect.truthy((HubCasualSession.entry(session, 1) :: any).next, "queued for the NEXT round")
		Expect.equal(again.moves[1].kind, "toSocial", "back in the plaza while it forms, no travel")
		session.entries[2] = { state = "postmatch", matchId = "m1", next = false, joiner = false }
		local back = HubCasualSession.returnToSocial(session, 2, closed)
		Expect.equal(back.state, "social")
		-- THE YARD offers the same choice with Yard wording; nothing starts by itself.
		local yard = PostmatchView.choice("Beginner") :: PostmatchView.Choice
		Expect.equal(yard.primaryLabel, "PLAY NEXT")
		Expect.equal(yard.secondaryLabel, "BACK TO THE YARD")
		Expect.equal(PostmatchView.choice(""), nil, "test places repeat their own rounds")
	end,

	["Reduced Motion suppresses large UI motion; Reduced Flash removes flashes"] = function()
		for _, kind in { "panel", "modal", "toast", "reveal", "curl" } do
			local plan = MotionPolicy.plan(kind :: any, true, false)
			Expect.equal(plan.mode, "fade", kind)
			Expect.truthy(plan.seconds <= 0.12, kind)
		end
		for _, kind in { "stamp", "squash", "flip", "count", "press", "focus", "select" } do
			Expect.equal(MotionPolicy.plan(kind :: any, true, false).mode, "instant", kind)
		end
		Expect.equal(MotionPolicy.plan("shake", true, false).mode, "none")
		Expect.equal(MotionPolicy.plan("pulse", true, false).mode, "none")
		Expect.equal(MotionPolicy.plan("inkDarken", false, true).mode, "none")
		Expect.equal(MotionPolicy.plan("pulse", false, true).mode, "none")
		Expect.equal(MotionPolicy.plan("stamp", false, false).mode, "full")
		Expect.equal(MotionPolicy.plan("panel", false, false).seconds, 0.2)
	end,

	["every major panel has an authored entry and exit that snaps under Reduced Motion"] = function()
		local entrances = { paperSlide = true, unfold = true, stamp = true, inkWipe = true }
		for _, panel in
			{
				"book",
				"monsterSelect",
				"scoreboard",
				"rewards",
				"settings",
				"feedback",
				"tutorialSheet",
				"rosterChoice",
				"travel",
			}
		do
			Expect.truthy(entrances[MotionPolicy.entrance(panel :: any)], panel)
		end
		-- Full motion: the exit is quicker than the entry (things leave faster than they came).
		Expect.equal(MotionPolicy.plan("exit", false, false).mode, "full")
		Expect.truthy(
			MotionPolicy.plan("exit", false, false).seconds
				< MotionPolicy.plan("panel", false, false).seconds
		)
		-- Reduced Motion: panels fade or snap in, and simply go.
		Expect.equal(MotionPolicy.plan("panel", true, false).mode, "fade")
		Expect.equal(MotionPolicy.plan("exit", true, false).mode, "instant")
	end,

	["idle micro-motion stays under the pulse cap and stops under Reduced Motion / Flash"] = function()
		Expect.equal(MotionPolicy.plan("idle", false, false).mode, "full")
		Expect.equal(MotionPolicy.plan("flicker", false, false).mode, "full")
		-- One leg of either is at least half a second: never faster than the 1 Hz UI pulse cap.
		Expect.truthy(MotionPolicy.plan("idle", false, false).seconds >= 0.5)
		Expect.truthy(MotionPolicy.plan("flicker", false, false).seconds >= 0.5)
		Expect.equal(MotionPolicy.plan("idle", true, false).mode, "none")
		Expect.equal(MotionPolicy.plan("flicker", true, false).mode, "none")
		Expect.equal(
			MotionPolicy.plan("flicker", false, true).mode,
			"none",
			"a flicker is a light change"
		)
		Expect.equal(MotionPolicy.plan("idle", false, true).mode, "full", "a sway is not a flash")
	end,

	["controller focus maps exist and are sound for every major screen"] = function()
		for _, id in
			{
				"HUB-01",
				"HUB-01-YARD",
				"HUB-PANEL",
				"GRAD-01",
				"LS-01",
				"LS-01-HUB",
				"JIP-01",
				"PM-10",
				"PM-20",
				"PM-40",
				"ST-01",
			}
		do
			local screen = SliceFocusMaps.get(id)
			Expect.truthy(screen, id)
			Expect.falsy((screen :: any).planned, id .. " is built")
		end
		Expect.deepEqual(SliceFocusMaps.problems(), {})
		Expect.equal((SliceFocusMaps.get("PM-10") :: any).back.target, "skip")
		Expect.equal((SliceFocusMaps.get("LS-01-HUB") :: any).back.kind, "close")
	end,

	["touch shows no desktop glyphs; keyboard and gamepad show their real bindings"] = function()
		for _, id in InputGlyphs.ACTION_ROW do
			local glyph = InputGlyphs.forAction(id, "touch")
			Expect.falsy(glyph.show, id)
			Expect.equal(glyph.label, nil)
		end
		Expect.falsy(InputGlyphs.menu("confirm", "touch").show)
		Expect.falsy(InputGlyphs.menu("back", "keyboard").show, "no unbound key promised")
		Expect.equal(InputGlyphs.menu("confirm", "gamepad").label, "A")
		Expect.equal(InputGlyphs.menu("settings", "gamepad").label, "View")
		Expect.equal(InputGlyphs.forAction("GrabThrow", "keyboard").label, "E")
		Expect.equal(InputGlyphs.forAction("MonsterAttack", "keyboard").label, "Q")
		Expect.equal(InputGlyphs.forAction("Dash", "keyboard").label, "Shift")
		Expect.equal(InputGlyphs.forAction("GrabThrow", "gamepad").label, "X")
		Expect.equal(InputGlyphs.forAction("MonsterAttack", "gamepad").label, "Y")
		Expect.equal(InputGlyphs.forAction("Dash", "gamepad").label, "B")
		Expect.equal(
			InputGlyphs.forAction("GrabThrow", "keyboard", "F").label,
			"F",
			"a rebinding wins"
		)
		Expect.equal(InputGlyphs.mode("Touch", nil), "touch")
		Expect.equal(InputGlyphs.mode("Gamepad", nil), "gamepad")
		Expect.equal(InputGlyphs.mode(nil, "Gamepad1"), "gamepad")
		Expect.equal(InputGlyphs.mode(nil, "MouseButton1"), "keyboard")
		-- Every touch action binds to a server-built InputAction.
		for _, id in InputGlyphs.TOUCH_ACTIONS do
			Expect.truthy(InputGlyphs.actionName(id), id)
		end
	end,
}
