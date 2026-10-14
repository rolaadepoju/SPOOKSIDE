--!strict
-- Hub-hosted public Casual (Platform/HubCasualSession): the participation state machine of one Hub
-- server's rotation. SOCIAL players stay social until they press PLAY; PLAY joins THIS server's
-- round (or queues for the next one, never silently); the round's phases move enrolled players in
-- and out of the gameplay region; Play Next and Return to Hub stay on the same server.
local ServerScriptService = game:GetService("ServerScriptService")
local Expect = require(script.Parent.Expect)

local HubCasualSession = require(ServerScriptService.Server.Platform.HubCasualSession)

local function round(phase: string, extra: { [string]: any }?): HubCasualSession.Round
	local value: any = {
		matchId = "hub-round-1",
		modeId = "keep_the_pumpkin",
		mapId = "crooked_suburb",
		phase = phase,
		endsAt = nil,
		liveLeft = nil,
		joinInProgress = true,
		joinCutoff = 99,
		participants = 0,
		capacity = 16,
		minPlayers = 1,
		ready = {},
		settled = false,
	}
	for key, override in extra or {} do
		value[key] = override
	end
	return value
end

local function kinds(moves: { HubCasualSession.Move }, userId: number): { string }
	local out = {}
	for _, move in moves do
		if move.userId == userId then
			table.insert(out, move.kind)
		end
	end
	return out
end

return {
	["players start SOCIAL and nothing enrolls them but their own PLAY"] = function()
		local session = HubCasualSession.new()
		Expect.equal(HubCasualSession.state(session, 1), "social")
		-- The round moves on without them: still social, no moves.
		for _, phase in { "Waiting", "Loadout", "Locked", "Live", "Closed" } do
			Expect.deepEqual(HubCasualSession.update(session, round(phase), 0), {})
			Expect.equal(HubCasualSession.state(session, 1), "social")
		end
	end,

	["PLAY while the round forms enrolls into THIS server's round, with no travel"] = function()
		local session = HubCasualSession.new()
		local decision = HubCasualSession.play(session, 1, round("Waiting"))
		Expect.truthy(decision.ok)
		Expect.equal(decision.state, "queued")
		Expect.deepEqual(kinds(decision.moves, 1), { "enroll" })
		local entry = HubCasualSession.entry(session, 1) :: HubCasualSession.Entry
		Expect.equal(entry.matchId, "hub-round-1")
		Expect.falsy(entry.next)
		-- During the loadout PLAY opens the loadout at once.
		local late = HubCasualSession.play(session, 2, round("Loadout"))
		Expect.equal(late.state, "loadout")
	end,

	["loadout, Ready and the lock happen on the same server"] = function()
		local session = HubCasualSession.new()
		HubCasualSession.play(session, 1, round("Waiting"))
		HubCasualSession.update(session, round("Loadout"), 0)
		Expect.equal(HubCasualSession.state(session, 1), "loadout")
		HubCasualSession.update(session, round("Loadout", { ready = { [1] = true } }), 1)
		Expect.equal(HubCasualSession.state(session, 1), "ready")
		local moves = HubCasualSession.update(session, round("Locked"), 2)
		Expect.equal(HubCasualSession.state(session, 1), "playing")
		Expect.deepEqual(kinds(moves, 1), { "enterGameplay" })
		-- Only once: later phases do not move them again.
		Expect.deepEqual(HubCasualSession.update(session, round("Live"), 3), {})
	end,

	["a participant enters the gameplay region; a social player stays in the Hub"] = function()
		local session = HubCasualSession.new()
		HubCasualSession.play(session, 1, round("Loadout"))
		local moves = HubCasualSession.update(session, round("Loading"), 0)
		Expect.deepEqual(kinds(moves, 1), { "enterGameplay" })
		Expect.deepEqual(kinds(moves, 2), {})
		Expect.equal(HubCasualSession.state(session, 2), "social")
	end,

	["an emptied loadout falls back to waiting without losing the enrollment"] = function()
		local session = HubCasualSession.new()
		HubCasualSession.play(session, 1, round("Loadout"))
		HubCasualSession.update(session, round("Waiting"), 0)
		Expect.equal(HubCasualSession.state(session, 1), "queued")
	end,

	["PLAY while join-in-progress is open joins the current round now"] = function()
		local session = HubCasualSession.new()
		local decision =
			HubCasualSession.play(session, 3, round("Live", { liveLeft = 200, participants = 2 }))
		Expect.equal(decision.state, "playing")
		Expect.deepEqual(kinds(decision.moves, 3), { "enroll", "enterGameplay" })
		Expect.truthy(decision.moves[1].joiner)
		Expect.truthy((HubCasualSession.entry(session, 3) :: HubCasualSession.Entry).joiner)
	end,

	["PLAY past the join cut-off queues for the next round with a reason"] = function()
		local session = HubCasualSession.new()
		local decision = HubCasualSession.play(session, 4, round("Live", { liveLeft = 30 }))
		Expect.truthy(decision.ok, "never a silent failure")
		Expect.equal(decision.state, "queued")
		Expect.equal(decision.reason, "ROUND_CLOSING")
		Expect.deepEqual(decision.moves, {}, "nothing moves; certainly no travel")
		Expect.truthy((HubCasualSession.entry(session, 4) :: HubCasualSession.Entry).next)
	end,

	["results, a full round and a mode without join-in-progress also queue for the next"] = function()
		local cases = {
			{ round("Podium"), "ROUND_ENDING" },
			{ round("Closed"), "ROUND_ENDING" },
			{ round("Loadout", { participants = 16 }), "ROUND_FULL" },
			{ round("Live", { liveLeft = 200, joinInProgress = false }), "JOIN_CLOSED" },
		}
		for index, case in cases do
			local session = HubCasualSession.new()
			local decision = HubCasualSession.play(session, index, case[1])
			Expect.equal(decision.state, "queued", case[2])
			Expect.equal(decision.reason, case[2])
		end
	end,

	["no round on this server: PLAY is refused with a code, not a teleport"] = function()
		local session = HubCasualSession.new()
		local decision = HubCasualSession.play(session, 1, nil)
		Expect.falsy(decision.ok)
		Expect.equal(decision.code, "QUEUE_MODE_UNAVAILABLE")
		Expect.equal(HubCasualSession.state(session, 1), "social")
	end,

	["the end of the round starts the results, then the choice window"] = function()
		local session = HubCasualSession.new()
		HubCasualSession.play(session, 1, round("Loadout"))
		HubCasualSession.update(session, round("Live"), 0)
		HubCasualSession.update(session, round("Ending"), 10)
		Expect.equal(HubCasualSession.state(session, 1), "postmatch")
		HubCasualSession.update(session, round("Closed"), 20)
		local entry = HubCasualSession.entry(session, 1) :: HubCasualSession.Entry
		Expect.equal(entry.decideBy, 20 + HubCasualSession.POSTMATCH_SECONDS)
	end,

	["Return to Hub restores SOCIAL and never enrolls"] = function()
		local session = HubCasualSession.new()
		HubCasualSession.play(session, 1, round("Loadout"))
		HubCasualSession.update(session, round("Live"), 0)
		HubCasualSession.update(session, round("Closed"), 10)
		local decision = HubCasualSession.returnToSocial(session, 1, round("Closed"))
		Expect.truthy(decision.ok)
		Expect.equal(decision.state, "social")
		Expect.deepEqual(kinds(decision.moves, 1), { "toSocial" })
		Expect.falsy((HubCasualSession.entry(session, 1) :: HubCasualSession.Entry).next)
	end,

	["Return before the lock withdraws from the roster; mid-match it is refused"] = function()
		local session = HubCasualSession.new()
		HubCasualSession.play(session, 1, round("Loadout"))
		local before = HubCasualSession.returnToSocial(session, 1, round("Loadout"))
		Expect.deepEqual(kinds(before.moves, 1), { "withdraw" })
		HubCasualSession.play(session, 2, round("Loadout"))
		HubCasualSession.update(session, round("Live"), 0)
		local during = HubCasualSession.returnToSocial(session, 2, round("Live"))
		Expect.falsy(during.ok)
		Expect.equal(during.code, "CASUAL_IN_MATCH")
		Expect.equal(HubCasualSession.state(session, 2), "playing")
	end,

	["Play Next queues the next round and goes back to the Hub while it forms"] = function()
		local session = HubCasualSession.new()
		HubCasualSession.play(session, 1, round("Loadout"))
		HubCasualSession.update(session, round("Live"), 0)
		HubCasualSession.update(session, round("Closed"), 10)
		local decision = HubCasualSession.playNext(session, 1, round("Closed"))
		Expect.equal(decision.state, "queued")
		Expect.deepEqual(kinds(decision.moves, 1), { "toSocial" })
		Expect.truthy((HubCasualSession.entry(session, 1) :: HubCasualSession.Entry).next)
	end,

	["no choice in time defaults to SOCIAL in the Hub"] = function()
		local session = HubCasualSession.new()
		HubCasualSession.play(session, 1, round("Loadout"))
		HubCasualSession.update(session, round("Live"), 0)
		HubCasualSession.update(session, round("Closed"), 10)
		Expect.deepEqual(HubCasualSession.update(session, round("Closed"), 30), {})
		local moves = HubCasualSession.update(session, round("Closed"), 10 + 45)
		Expect.deepEqual(kinds(moves, 1), { "toSocial" })
		Expect.equal(HubCasualSession.state(session, 1), "social")
	end,

	["the next round waits for settlement and every result choice"] = function()
		local session = HubCasualSession.new()
		HubCasualSession.play(session, 1, round("Loadout"))
		HubCasualSession.play(session, 2, round("Loadout"))
		HubCasualSession.update(session, round("Live"), 0)
		HubCasualSession.update(session, round("Closed"), 10)
		Expect.falsy(HubCasualSession.canStartNextRound(session, round("Closed")), "not settled")
		local settled = round("Closed", { settled = true })
		Expect.falsy(HubCasualSession.canStartNextRound(session, settled), "choices pending")
		HubCasualSession.playNext(session, 1, settled)
		HubCasualSession.returnToSocial(session, 2, settled)
		Expect.truthy(HubCasualSession.canStartNextRound(session, settled))
	end,

	["the next round has a new matchId and takes exactly the queued players"] = function()
		local session = HubCasualSession.new()
		HubCasualSession.play(session, 1, round("Loadout"))
		HubCasualSession.play(session, 2, round("Loadout"))
		HubCasualSession.update(session, round("Live"), 0)
		HubCasualSession.update(session, round("Closed"), 10)
		local closed = round("Closed", { settled = true })
		HubCasualSession.playNext(session, 1, closed)
		HubCasualSession.returnToSocial(session, 2, closed)
		HubCasualSession.play(session, 3, closed) -- pressed PLAY in the Hub during the results
		local nextRound = round("Waiting", { matchId = "hub-round-2" })
		local moves = HubCasualSession.startRound(session, nextRound)
		Expect.deepEqual(kinds(moves, 1), { "enroll" })
		Expect.deepEqual(kinds(moves, 3), { "enroll" })
		Expect.deepEqual(kinds(moves, 2), {}, "Return to Hub is never enrolled")
		for _, userId in { 1, 3 } do
			local entry = HubCasualSession.entry(session, userId) :: HubCasualSession.Entry
			Expect.equal(entry.matchId, "hub-round-2")
			Expect.falsy(entry.next)
		end
	end,

	["two consecutive rounds run on the same server"] = function()
		local session = HubCasualSession.new()
		local first = round("Loadout")
		HubCasualSession.play(session, 1, first)
		for _, phase in { "Locked", "Live", "Ending", "Closed" } do
			HubCasualSession.update(session, round(phase), 0)
		end
		HubCasualSession.playNext(session, 1, round("Closed", { settled = true }))
		local second = round("Loadout", { matchId = "hub-round-2" })
		HubCasualSession.startRound(session, second)
		Expect.equal(HubCasualSession.state(session, 1), "loadout")
		local moves =
			HubCasualSession.update(session, round("Locked", { matchId = "hub-round-2" }), 1)
		Expect.deepEqual(kinds(moves, 1), { "enterGameplay" })
	end,

	["the Current Game view is semantic and per player"] = function()
		local session = HubCasualSession.new()
		local forming = round("Waiting", { participants = 1 })
		local socialView = HubCasualSession.view(session, 9, forming)
		Expect.equal(socialView.state, "social")
		Expect.equal(socialView.admission, "open")
		Expect.equal(socialView.action, "play")
		HubCasualSession.play(session, 1, forming)
		Expect.equal(HubCasualSession.view(session, 1, forming).action, "youreIn")
		local live = round("Live", { liveLeft = 200 })
		Expect.equal(HubCasualSession.view(session, 9, live).action, "joinNow")
		local closing = round("Live", { liveLeft = 10 })
		local view = HubCasualSession.view(session, 9, closing)
		Expect.equal(view.action, "closing")
		Expect.equal(view.reason, "ROUND_CLOSING")
		Expect.equal(HubCasualSession.view(session, 9, round("Podium")).action, "nextGame")
		Expect.equal(HubCasualSession.view(session, 9, nil).action, "unavailable")
	end,

	["leaving the server forgets the player"] = function()
		local session = HubCasualSession.new()
		HubCasualSession.play(session, 1, round("Loadout"))
		HubCasualSession.leave(session, 1)
		Expect.equal(HubCasualSession.state(session, 1), "social")
	end,
}
