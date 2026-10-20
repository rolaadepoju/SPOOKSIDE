--!strict
-- Watching the Hub's own live Casual round from the plaza (Shared/Match/HubSpectating): who may
-- watch, entering and leaving, the round ending, and that a watcher never touches the round's
-- session (no seat, no actor body, no result). The engine side (Casual/HubCasualHost: attribute,
-- replication focus; the Watching bar and spectate camera) is verified in Studio.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Expect = require(script.Parent.Expect)

local Shared = ReplicatedStorage.Shared
local CameraPolicy = require(Shared.UX.CameraPolicy)
local ErrorCodes = require(Shared.Platform.ErrorCodes)
local GateTicketView = require(Shared.UX.GateTicketView)
local HubSpectating = require(Shared.Match.HubSpectating)
local Intents = require(Shared.Platform.Intents)
local SliceViews = require(Shared.UX.SliceViews)
local UiRoute = require(Shared.UX.UiRoute)
local HubCasualSession = require(ServerScriptService.Server.Platform.HubCasualSession)

local function facts(extra: { [string]: any }?): HubSpectating.Facts
	local value: any = {
		hasRound = true,
		phase = "Live",
		matchId = "hub-round-1",
		participants = 6,
		state = "social",
		queuedNext = false,
	}
	for key, override in extra or {} do
		value[key] = override
	end
	return value
end

local function round(phase: string): HubCasualSession.Round
	return {
		matchId = "hub-round-1",
		modeId = "keep_the_pumpkin",
		mapId = "crooked_suburb",
		phase = phase :: any,
		endsAt = 1100,
		liveLeft = if phase == "Live" then 100 else nil,
		joinInProgress = true,
		joinCutoff = 60,
		participants = 6,
		capacity = 16,
		minPlayers = 2,
		ready = {},
		settled = false,
	}
end

return {
	["a social player may watch a live round that has players in it"] = function()
		local ok, why = HubSpectating.mayWatch(facts())
		Expect.truthy(ok)
		Expect.equal(why, nil)
	end,

	["nothing to watch: no round, not live, or nobody in it"] = function()
		for _, case in
			{
				facts({ hasRound = false, phase = nil, matchId = nil }),
				facts({ phase = "Waiting" }),
				facts({ phase = "Loadout" }),
				facts({ phase = "Countdown" }),
				facts({ phase = "Ending" }),
				facts({ phase = "Closed" }),
				facts({ participants = 0 }),
			}
		do
			local ok, why = HubSpectating.mayWatch(case)
			Expect.equal(ok, false)
			Expect.equal(why, "WATCH_UNAVAILABLE")
		end
	end,

	["players in the round never watch it; a player queued for the next round may"] = function()
		for _, state in { "loadout", "ready", "playing", "postmatch" } do
			local ok, why = HubSpectating.mayWatch(facts({ state = state }))
			Expect.equal(ok, false, state)
			Expect.equal(why, "CASUAL_IN_MATCH", state)
		end
		-- Queued for THIS round (not the next) is enrolled: not a viewer.
		Expect.equal(HubSpectating.mayWatch(facts({ state = "queued", queuedNext = false })), false)
		Expect.truthy(HubSpectating.mayWatch(facts({ state = "queued", queuedNext = true })))
	end,

	["watch and stop: idempotent, only the watcher is affected"] = function()
		local set = HubSpectating.new()
		Expect.truthy(HubSpectating.watch(set, 1, facts()).ok)
		Expect.truthy(HubSpectating.watch(set, 1, facts()).ok, "watching twice is fine")
		Expect.truthy(HubSpectating.isWatching(set, 1))
		Expect.equal(HubSpectating.isWatching(set, 2), false)
		Expect.equal(HubSpectating.count(set), 1)
		Expect.equal(HubSpectating.stop(set, 2), false)
		Expect.truthy(HubSpectating.stop(set, 1))
		Expect.equal(HubSpectating.stop(set, 1), false, "already stopped")
		Expect.equal(HubSpectating.count(set), 0)
	end,

	["a refused watch leaves nothing behind"] = function()
		local set = HubSpectating.new()
		local decision = HubSpectating.watch(set, 1, facts({ phase = "Ending" }))
		Expect.equal(decision.ok, false)
		Expect.equal(decision.code, "WATCH_UNAVAILABLE")
		Expect.equal(HubSpectating.count(set), 0)
	end,

	["the ticket offers WATCH only while the round is live and the viewer is not watching"] = function()
		local set = HubSpectating.new()
		Expect.truthy(HubSpectating.offered(set, 1, facts()))
		Expect.equal(HubSpectating.offered(set, 1, facts({ phase = "Ending" })), false)
		Expect.equal(HubSpectating.offered(set, 1, facts({ state = "playing" })), false)
		HubSpectating.watch(set, 1, facts())
		Expect.equal(HubSpectating.offered(set, 1, facts()), false, "already watching")
	end,

	["the round ending, a new round or no round expires every watcher"] = function()
		local set = HubSpectating.new()
		HubSpectating.watch(set, 3, facts())
		HubSpectating.watch(set, 1, facts())
		Expect.deepEqual(
			HubSpectating.expired(set, { matchId = "hub-round-1", phase = "Live" }),
			{}
		)
		Expect.deepEqual(
			HubSpectating.expired(set, { matchId = "hub-round-1", phase = "Ending" }),
			{ 1, 3 }
		)
		Expect.deepEqual(
			HubSpectating.expired(set, { matchId = "hub-round-2", phase = "Live" }),
			{ 1, 3 },
			"another round is not the one they watched"
		)
		Expect.deepEqual(HubSpectating.expired(set, nil), { 1, 3 })
		-- Expiring does not change the set; the host stops each.
		Expect.equal(HubSpectating.count(set), 2)
	end,

	["a watcher never enters the round: no entry, no moves, no actor body, same view state"] = function()
		local session = HubCasualSession.new()
		local current = round("Live")
		local set = HubSpectating.new()
		Expect.truthy(HubSpectating.watch(set, 9, facts()).ok)
		-- Nothing the watch did touched the session: they are not an entry, the round's updates move
		-- nobody for them, and the view still says SOCIAL (a social body that stays in the plaza).
		Expect.equal(HubCasualSession.entry(session, 9), nil)
		Expect.deepEqual(HubCasualSession.update(session, current, 1050), {})
		Expect.equal(HubCasualSession.state(session, 9), "social")
		Expect.equal(HubCasualSession.bodyKind(HubCasualSession.state(session, 9)), "social")
		local view = HubCasualSession.view(session, 9, current)
		Expect.equal(view.state, "social")
		Expect.equal(view.ready, false)
		-- The round runs through its results and closes without ever listing them.
		for _, phase in { "Ending", "Podium", "Scoreboard", "Rewards", "Closed" } do
			Expect.deepEqual(HubCasualSession.update(session, round(phase), 1200), {})
			Expect.equal(HubCasualSession.entry(session, 9), nil)
		end
	end,

	["PLAY after watching joins like anyone else, as a joiner when the round allows it"] = function()
		local session = HubCasualSession.new()
		local set = HubSpectating.new()
		HubSpectating.watch(set, 9, facts())
		HubSpectating.stop(set, 9) -- what the host does on PLAY
		local decision = HubCasualSession.play(session, 9, round("Live"))
		Expect.truthy(decision.ok)
		Expect.equal(decision.state, "playing")
	end,

	["the Gate Ticket prints WATCH from the server's offer, never with Leave, never in a round"] = function()
		local view: { [string]: any } = {
			state = "social",
			admission = "joinInProgress",
			phase = "Live",
			primary = "JOIN_CURRENT",
			participants = 6,
			capacity = 16,
			watch = true,
		}
		local ticket = GateTicketView.build(view, { enabled = true }, 1000)
		Expect.equal(ticket.watch, GateTicketView.WATCH)
		Expect.equal(ticket.state, "live")
		view.watch = false
		Expect.equal(GateTicketView.build(view, { enabled = true }, 1000).watch, nil)
		view.watch = nil
		Expect.equal(GateTicketView.build(view, { enabled = true }, 1000).watch, nil)
		-- Past the join cut-off the ticket still offers it next to NEXT GAME.
		local closing: { [string]: any } = {
			state = "social",
			admission = "closing",
			phase = "Live",
			primary = "QUEUE_NEXT",
			watch = true,
		}
		Expect.equal(GateTicketView.build(closing, { enabled = true }, 1000).watch, "Watch")
		-- Players in the round or leaving a queue have their own chip.
		local inRound: { [string]: any } = {
			state = "playing",
			admission = "joinInProgress",
			phase = "Live",
			primary = "ALREADY_ENROLLED",
			watch = true,
		}
		Expect.equal(GateTicketView.build(inRound, { enabled = true }, 1000).watch, nil)
		local queued: { [string]: any } = {
			state = "queued",
			queuedNext = true,
			admission = "closing",
			phase = "Live",
			primary = "ALREADY_ENROLLED",
			secondary = "RETURN_SOCIAL",
			watch = true,
		}
		Expect.equal(GateTicketView.build(queued, { enabled = true }, 1000).watch, nil)
	end,

	["the request is a known empty-payload intent with a worded refusal"] = function()
		Expect.truthy(ErrorCodes.isCode("WATCH_UNAVAILABLE"))
		Expect.truthy(
			SliceViews.errorText("WATCH_UNAVAILABLE") ~= SliceViews.errorText(nil),
			"WATCH_UNAVAILABLE has its own copy"
		)
		Expect.truthy(Intents.isIntent("casual.watch"))
		Expect.truthy(Intents.parse("casual.watch", {}) ~= nil)
		Expect.equal(Intents.parse("casual.watch", { userId = 5 }), nil, "no extra authority")
	end,

	["a watcher on the Hub sees only the Watching bar and the spectate camera; PLAY states never do"] = function()
		local route = UiRoute.route({ role = "Hub", casual = "social", spectating = true })
		Expect.equal(route.match, "watch")
		Expect.equal(route.hubChrome, false)
		Expect.truthy(route.settingsSeal)
		-- Back to the plain Hub as soon as the attribute clears (Leave, round end).
		local back = UiRoute.route({ role = "Hub", casual = "social", spectating = false })
		Expect.equal(back.match, "none")
		Expect.truthy(back.hubChrome)
		-- A stale attribute never overrides a round the player is in.
		local playing = UiRoute.route({
			role = "Hub",
			casual = "playing",
			phase = "Live",
			spectating = true,
		})
		Expect.equal(playing.match, "hud")
		-- The camera follows another player's body from the plaza body (not an actor).
		local decision = CameraPolicy.decide({
			actor = false,
			cinematic = false,
			route = "watch",
			modal = false,
			pointer = false,
			systemMenu = false,
			device = "keyboard",
			knocked = false,
			settling = false,
			spectating = true,
		})
		Expect.equal(decision.mode, "spectate")
		local ended = CameraPolicy.decide({
			actor = false,
			cinematic = false,
			route = nil,
			modal = false,
			pointer = false,
			systemMenu = false,
			device = "keyboard",
			knocked = false,
			settling = false,
			spectating = false,
		})
		Expect.equal(ended.mode, "standard")
	end,
}
