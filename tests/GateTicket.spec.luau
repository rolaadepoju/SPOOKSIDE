--!strict
-- The Gate Ticket and the semantic Current Game (Platform/CurrentGame, UX/GateTicketView): the
-- server publishes ids (state, admission, primary action, reason), never copy; the ticket picks
-- the words. Driven through the real Hub Casual state machine (Platform/HubCasualSession), so each
-- state the ticket shows is one the server can actually produce. Same server: no copy anywhere
-- talks about finding, connecting to or travelling to a game.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Expect = require(script.Parent.Expect)

local CurrentGame = require(ReplicatedStorage.Shared.Platform.CurrentGame)
local GateTicketView = require(ReplicatedStorage.Shared.UX.GateTicketView)
local PostmatchView = require(ReplicatedStorage.Shared.UX.PostmatchView)
local SliceViews = require(ReplicatedStorage.Shared.UX.SliceViews)
local HubCasualSession = require(ServerScriptService.Server.Platform.HubCasualSession)

local NOW = 1000

local function round(phase: string, extra: { [string]: any }?): HubCasualSession.Round
	local value: any = {
		matchId = "hub-round-1",
		modeId = "keep_the_pumpkin",
		mapId = "crooked_suburb",
		phase = phase,
		endsAt = NOW + 130,
		liveLeft = if phase == "Live" then 130 else nil,
		joinInProgress = true,
		joinCutoff = 60,
		participants = 11,
		capacity = 16,
		minPlayers = 2,
		ready = {},
		settled = false,
	}
	for key, override in extra or {} do
		value[key] = override
	end
	return value
end

local function ticketFor(session: any, userId: number, r: HubCasualSession.Round?, options: any?)
	local view = HubCasualSession.view(session, userId, r)
	return GateTicketView.build(view :: any, { enabled = true }, NOW, options), view
end

-- Travel and backend words a same-server Casual ticket must never print.
local BANNED = {
	"finding",
	"searching",
	"connecting",
	"teleport",
	"travel",
	"server",
	"heading",
	"joining server",
	"matchmaking",
	"lobby",
	"queue up",
}

local function assertNoTravel(text: string, label: string)
	local lower = string.lower(text)
	for _, word in BANNED do
		Expect.falsy(string.find(lower, word, 1, true), label .. ": '" .. text .. "' says " .. word)
	end
end

return {
	["Gate Ticket renders for a SOCIAL player: PLAY, the kicker, a dot with words"] = function()
		local session = HubCasualSession.new()
		local ticket = ticketFor(session, 1, round("Waiting"))
		Expect.equal(ticket.state, "upcoming")
		Expect.equal(ticket.word, "PLAY")
		Expect.truthy(ticket.enabled)
		Expect.equal(ticket.primary, "JOIN_UPCOMING")
		Expect.equal(ticket.status, "Starting soon · 11 here")
		Expect.equal(ticket.stub, "SOON")
		Expect.equal(ticket.material, "candle")
		-- Never colour alone: every dot tone ships with words.
		Expect.truthy(#ticket.status > 0)
		Expect.equal(
			GateTicketView.kicker("Keep the Pumpkin", "The Crooked Suburb"),
			"KEEP THE PUMPKIN · THE CROOKED SUBURB"
		)
	end,

	["Current Game state maps semantically: server ids in, ticket state and words out"] = function()
		local cases = {
			{ "social", "open", "Waiting", "JOIN_UPCOMING", "upcoming", "PLAY" },
			{ "social", "open", "Loadout", "OPEN_LOADOUT", "loadout", "PLAY" },
			{ "social", "joinInProgress", "Live", "JOIN_CURRENT", "live", "JOIN NOW" },
			{ "social", "closing", "Live", "QUEUE_NEXT", "closing", "NEXT GAME" },
			{ "social", "closed", "Podium", "QUEUE_NEXT", "ending", "NEXT GAME" },
			{ "social", "full", "Live", "QUEUE_NEXT", "full", "NEXT GAME" },
			{ "social", "unavailable", nil, "DISABLED", "resting", "PLAY" },
			{ "queued", "open", "Waiting", "ALREADY_ENROLLED", "enrolled", "YOU'RE IN" },
			{ "loadout", "open", "Loadout", "READY", "picking", "READY" },
			{ "ready", "open", "Loadout", "ALREADY_ENROLLED", "ready", "YOU'RE IN" },
			{ "playing", "joinInProgress", "Live", "ALREADY_ENROLLED", "inGame", "YOU'RE IN" },
			{ "postmatch", "closed", "Closed", "PLAY_NEXT", "inGame", "YOU'RE IN" },
		}
		for _, case in cases do
			local state, admission, phase = case[1], case[2], case[3]
			local primary = CurrentGame.actions(state :: any, admission :: any, phase)
			Expect.equal(primary, case[4], state .. "/" .. admission)
			local ticket = GateTicketView.build({
				state = state,
				admission = admission,
				phase = phase,
				primary = primary,
				participants = 3,
				capacity = 16,
				minPlayers = 2,
				queuedNext = false,
			}, { enabled = true }, NOW)
			Expect.equal(ticket.state, case[5], state .. "/" .. admission)
			Expect.equal(ticket.word, case[6], state .. "/" .. admission)
			Expect.equal(table.find(CurrentGame.ACTION_IDS, ticket.primary) ~= nil, true)
		end
		-- An older snapshot without `primary` derives the same action.
		local legacy = GateTicketView.build({
			state = "social",
			admission = "joinInProgress",
			phase = "Live",
			participants = 3,
			capacity = 16,
		}, nil, NOW)
		Expect.equal(legacy.primary, "JOIN_CURRENT")
	end,

	["the server's Current Game carries ids only: no copy is needed for authority"] = function()
		local session = HubCasualSession.new()
		local ids: { [string]: boolean } = {}
		for _, id in CurrentGame.ACTION_IDS do
			ids[id] = true
		end
		local reasons: { [string]: boolean } = {}
		for _, reason in CurrentGame.REASONS do
			reasons[reason] = true
		end
		for _, r in
			{ round("Waiting"), round("Loadout"), round("Live"), round("Closed"), nil :: any }
		do
			local view: any = HubCasualSession.view(session, 1, r)
			Expect.truthy(ids[view.primary], "primary is an action id")
			Expect.truthy(view.secondary == nil or ids[view.secondary])
			Expect.truthy(view.reason == nil or reasons[view.reason], "reason is a code")
			Expect.equal(view.label, nil)
			Expect.equal(view.buttonLabel, nil)
			Expect.equal(view.detail, nil)
			-- The legacy meaning stays for older clients.
			Expect.truthy(typeof(view.action) == "string")
		end
		-- Every action that sends a request names a request, never copy; the request carries no
		-- action id (casual.join is answered from the server's own state).
		for action, intent in CurrentGame.INTENTS do
			Expect.truthy(ids[action], action)
			Expect.truthy(string.match(intent, "^[%a%.]+$") ~= nil, intent)
		end
		-- PLAY's outcome depends only on the server's round: the same press joins, queues or is
		-- refused by admission, whatever the client showed.
		local live = HubCasualSession.play(HubCasualSession.new(), 1, round("Live"))
		Expect.equal(live.state, "playing")
		local closing =
			HubCasualSession.play(HubCasualSession.new(), 1, round("Live", { liveLeft = 10 }))
		Expect.equal(closing.state, "queued")
		Expect.equal(closing.reason, CurrentGame.REASONS.ROUND_CLOSING)
	end,

	["upcoming PLAY enrolls in this round and the ticket reads YOU'RE IN"] = function()
		local session = HubCasualSession.new()
		local before = ticketFor(session, 1, round("Waiting"))
		Expect.equal(before.primary, "JOIN_UPCOMING")
		local decision = HubCasualSession.play(session, 1, round("Waiting"))
		Expect.truthy(decision.ok)
		Expect.equal(decision.state, "queued")
		local after = ticketFor(session, 1, round("Waiting", { participants = 1 }))
		Expect.equal(after.word, "YOU'RE IN")
		Expect.equal(after.status, "Waiting for players · 1/2")
		Expect.truthy(after.check)
		Expect.equal(after.secondary, "RETURN_SOCIAL")
		-- Loadout opens: the ticket offers READY (monster select is where it is pressed).
		HubCasualSession.update(session, round("Loadout"), NOW)
		local picking = ticketFor(session, 1, round("Loadout"))
		Expect.equal(picking.primary, "READY")
		Expect.equal(picking.word, "READY")
		Expect.equal(picking.status, "Pick your monster · 2:10")
	end,

	["live join-in-progress: JOIN NOW joins this round now and steps in"] = function()
		local session = HubCasualSession.new()
		local live = round("Live")
		local ticket = ticketFor(session, 1, live)
		Expect.equal(ticket.state, "live")
		Expect.equal(ticket.word, "JOIN NOW")
		Expect.equal(ticket.primary, "JOIN_CURRENT")
		Expect.equal(ticket.status, "Live · 2:10 left · 11/16")
		Expect.equal(ticket.stub, "LIVE")
		local decision = HubCasualSession.play(session, 1, live)
		Expect.equal(decision.state, "playing")
		local kinds = {}
		for _, move in decision.moves do
			table.insert(kinds, move.kind)
		end
		Expect.deepEqual(kinds, { "enroll", "enterGameplay" })
		-- Pressed and accepted: STEP IN is the transition word, nothing else.
		local stepping = GateTicketView.build(
			HubCasualSession.view(HubCasualSession.new(), 2, live) :: any,
			{ enabled = true },
			NOW,
			{ pressed = true }
		)
		Expect.equal(stepping.word, "STEP IN")
		Expect.equal(stepping.status, "Into the Gate…")
		Expect.falsy(stepping.enabled)
	end,

	["join closed: NEXT GAME queues for the next round with the reason"] = function()
		local session = HubCasualSession.new()
		local closing = round("Live", { liveLeft = 20 })
		local ticket = ticketFor(session, 1, closing)
		Expect.equal(ticket.word, "NEXT GAME")
		Expect.equal(ticket.primary, "QUEUE_NEXT")
		Expect.equal(ticket.status, "This round is closing · next one soon")
		Expect.equal(ticket.stub, "CLOSING")
		local decision = HubCasualSession.play(session, 1, closing)
		Expect.equal(decision.state, "queued")
		Expect.equal(
			SliceViews.queuedText(decision.reason),
			"This game is nearly over. You're in the next one."
		)
		local noJip =
			ticketFor(HubCasualSession.new(), 1, round("Live", { joinInProgress = false }))
		Expect.equal(noJip.word, "NEXT GAME")
		Expect.equal(noJip.status, "This round is underway · next one soon")
		local full = ticketFor(HubCasualSession.new(), 1, round("Live", { participants = 16 }))
		Expect.equal(full.state, "full")
	end,

	["queued for the next round renders QUEUED with a tick and an explicit Leave queue"] = function()
		local session = HubCasualSession.new()
		HubCasualSession.play(session, 1, round("Podium"))
		local ticket = ticketFor(session, 1, round("Podium"))
		Expect.equal(ticket.state, "queued")
		Expect.equal(ticket.word, "QUEUED")
		Expect.equal(ticket.status, "You're in the next game · we'll bring you")
		Expect.equal(ticket.stub, "IN")
		Expect.truthy(ticket.check)
		Expect.equal(ticket.primary, "ALREADY_ENROLLED")
		Expect.equal(ticket.secondary, "RETURN_SOCIAL")
		-- Leaving is an explicit secondary action, never a second press on the ticket.
		Expect.equal(ticket.leave, "Leave queue")
		local loadout = HubCasualSession.new()
		HubCasualSession.play(loadout, 2, round("Loadout"))
		Expect.equal(ticketFor(loadout, 2, round("Loadout")).leave, "Leave")
		Expect.equal(
			ticketFor(HubCasualSession.new(), 3, round("Waiting")).leave,
			nil,
			"social: no leave"
		)
	end,

	["Ready renders YOU'RE IN with the READY stub and the server's countdown"] = function()
		local session = HubCasualSession.new()
		local loadout = round("Loadout", { endsAt = NOW + 14 })
		HubCasualSession.play(session, 1, loadout)
		loadout.ready[1] = true
		HubCasualSession.update(session, loadout, NOW)
		Expect.equal(HubCasualSession.state(session, 1), "ready")
		local ticket = ticketFor(session, 1, loadout)
		Expect.equal(ticket.state, "ready")
		Expect.equal(ticket.word, "YOU'RE IN")
		Expect.equal(ticket.stub, "READY")
		Expect.equal(ticket.status, "Ready · starts in 0:14")
		Expect.truthy(ticket.check)
	end,

	["resting and blocked tickets are disabled with their reason on the ticket"] = function()
		local resting = GateTicketView.build(nil, nil, NOW)
		Expect.falsy(resting.enabled)
		local none = ticketFor(HubCasualSession.new(), 1, nil)
		Expect.equal(none.state, "resting")
		Expect.equal(none.status, "Games are resting. Back soon.")
		Expect.falsy(none.enabled)
		Expect.equal(none.material, "disabled")
		local view = HubCasualSession.view(HubCasualSession.new(), 1, round("Waiting"))
		local blocked =
			GateTicketView.build(view :: any, { enabled = false, code = "PROFILE_NOT_READY" }, NOW)
		Expect.falsy(blocked.enabled)
		Expect.equal(blocked.status, "Loading your stuff…")
	end,

	["the ticket prints the server's next mode and map, and never a travel word"] = function()
		local view = HubCasualSession.view(HubCasualSession.new(), 1, round("Live"), {
			modeId = "capture_the_pumpkin",
			mapId = "last_train",
		})
		local ticket = GateTicketView.build(view :: any, { enabled = true }, NOW)
		Expect.equal(ticket.nextLine, "Next: Capture the Pumpkin · Last Train")
		assertNoTravel(ticket.nextLine or "", "next line")
	end,

	["no next line when the server names none, an unknown id, or the player is in the round"] = function()
		local bare = GateTicketView.build(
			HubCasualSession.view(HubCasualSession.new(), 1, round("Live")) :: any,
			{ enabled = true },
			NOW
		)
		Expect.equal(bare.nextLine, nil)
		Expect.equal(
			GateTicketView.nextLine({ nextModeId = "nope", nextMapId = "last_train" }),
			nil
		)
		Expect.equal(GateTicketView.nextLine(nil), nil)
		local session = HubCasualSession.new()
		HubCasualSession.play(session, 1, round("Waiting"))
		local inGame = GateTicketView.build(
			HubCasualSession.view(session, 1, round("Live"), {
				modeId = "keep_the_pumpkin",
				mapId = "last_train",
			}) :: any,
			{ enabled = true },
			NOW,
			{ pressed = true }
		)
		Expect.equal(inGame.nextLine, nil, "the stepping ticket carries none")
	end,

	["no Casual copy talks about travel: every ticket word, status and postmatch label"] = function()
		for _, text in GateTicketView.allCopy() do
			assertNoTravel(text, "copy")
		end
		local states = { "social", "queued", "loadout", "ready", "playing", "postmatch" }
		local admissions = { "open", "joinInProgress", "closing", "closed", "full", "unavailable" }
		local phases = { "Waiting", "Loadout", "Live", "Podium", "Closed" }
		for _, state in states do
			for _, admission in admissions do
				for _, phase in phases do
					for _, queuedNext in { false, true } do
						for _, pressed in { false, true } do
							local primary, secondary =
								CurrentGame.actions(state :: any, admission :: any, phase)
							local ticket = GateTicketView.build({
								state = state,
								admission = admission,
								phase = phase,
								primary = primary,
								secondary = secondary,
								participants = 4,
								capacity = 16,
								minPlayers = 2,
								queuedNext = queuedNext,
								endsAt = NOW + 30,
							}, { enabled = true }, NOW, { pressed = pressed })
							local label = state .. "/" .. admission .. "/" .. phase
							assertNoTravel(ticket.word, label)
							assertNoTravel(ticket.status, label)
							assertNoTravel(ticket.stub, label)
						end
					end
				end
			end
		end
		for _, reason in CurrentGame.REASONS do
			assertNoTravel(SliceViews.queuedText(reason), reason)
		end
		local choice = PostmatchView.choice("Hub") :: PostmatchView.Choice
		assertNoTravel(choice.primaryLabel, "postmatch")
		assertNoTravel(choice.secondaryLabel, "postmatch")
		Expect.equal(choice.secondaryLabel, "BACK TO TOWN")
	end,
}
