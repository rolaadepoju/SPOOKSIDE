--!strict
-- A Custom session across rounds (docs/modes/CUSTOM_MATCHES.md "Session and rounds"): the mode/map
-- matrix the server offers, the host's all-or-nothing mode and map changes, results → PLAY AGAIN
-- keeping the code, host and friends, the idle closeout, and joins between rounds. Production map
-- rules (LiveConfig.default: live catalog maps only), on fakes; the runtime side of a change
-- (Ports.CustomRounds) is a recording fake.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Server = game:GetService("ServerScriptService").Server
local Platform = Server.Platform
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)
local Fixtures = require(script.Parent.Fixtures)

local CustomGameConfig = require(Shared.CustomGames.CustomGameConfig)
local CustomLobby = require(Shared.CustomGames.CustomLobby)
local CustomView = require(Shared.UX.CustomView)
local LiveConfig = require(Shared.Flags.LiveConfig)
local PostmatchView = require(Shared.UX.PostmatchView)
local MatchResult = require(Shared.Match.MatchResult)
local Staging = require(Shared.Platform.Staging)
local MatchAdmission = require(Platform.MatchAdmission)
local PlatformRuntime = require(Platform.PlatformRuntime)
local StagingPublisher = require(Platform.StagingPublisher)
local PlayerSettlement = require(Server.Match.PlayerSettlement)

local KEEP = "keep_the_pumpkin"
local CAPTURE = "capture_the_pumpkin"
local LIVE = LiveConfig.default()

local function ids(list: { { id: string } }): { string }
	local out = {}
	for _, item in list do
		table.insert(out, item.id)
	end
	return out
end

-- A recording runtime: `prepareOk` false fails the build; `during` runs inside prepare (another
-- request racing the change while the map is being built).
local function fakeRounds()
	local rounds: any = { calls = {}, prepareOk = true, commitOk = true, during = nil }
	function rounds.prepare(modeId: string, mapId: string)
		table.insert(rounds.calls, "prepare " .. modeId .. " " .. mapId)
		local during = rounds.during
		if during then
			rounds.during = nil
			during()
		end
		return rounds.prepareOk, if rounds.prepareOk then nil else "mapUnavailable"
	end
	function rounds.commit(modeId: string)
		table.insert(rounds.calls, "commit " .. modeId)
		return rounds.commitOk
	end
	function rounds.discard()
		table.insert(rounds.calls, "discard")
	end
	return rounds
end

-- One Hub, the Custom it created (Keep on Crooked Suburb), and that Custom's Match server with
-- `players` arrived (1 is the host).
local function session(players: { number }, extra: { [string]: any }?)
	local clock = Fakes.clock()
	local stores = Fakes.stores(clock)
	local hub = Fakes.platform({
		clock = clock,
		stores = stores,
		reservations = Fakes.reservations(),
		jobId = "hub-a",
		live = LIVE,
	})
	hub.join(1)
	local raw: { [string]: any } = { modeId = KEEP, mapId = "crooked_suburb", maxPlayers = 8 }
	for key, value in extra or {} do
		raw[key] = value
	end
	local created = hub.request(1, "custom.create", { config = raw })
	Expect.truthy(created.ok, tostring(created.code))
	local code = created.data.code
	local _, record = stores.customs.get("c:" .. code)
	local match = Fakes.platform({
		clock = clock,
		stores = stores,
		role = "Match",
		jobId = "match-1",
		live = LIVE,
	})
	local state = MatchAdmission.identify(match.ctx, record.privateServerId, LIVE)
	Expect.truthy(state, "the Custom's server identifies itself")
	match.server.match = state
	local rounds = fakeRounds()
	match.server.customRounds = rounds
	local s: any = {
		hub = hub,
		match = match,
		state = state,
		lobby = (state :: any).custom,
		code = code,
		clock = clock,
		stores = stores,
		rounds = rounds,
	}
	function s.arrive(userId: number)
		match.join(userId)
		return MatchAdmission.arrive(match.ctx, state :: any, userId, LIVE)
	end
	function s.leave(userId: number)
		MatchAdmission.leave(match.ctx, state :: any, userId, LIVE)
		match.ctx.players.leave(userId)
	end
	function s.ask(userId: number, intent: string, payload: any?)
		return match.request(userId, intent, payload or {})
	end
	-- The runtime played a whole round: START → Live → Closed, seen by the platform tick.
	function s.playRound()
		s.clock.advance(90) -- a round takes minutes (and the host's requests are rate-limited)
		local started = s.ask(1, "custom.start")
		Expect.truthy(started.ok, "START: " .. tostring(started.code))
		s.state.phase = "Live"
		PlatformRuntime.tick(match.server)
		s.state.phase = "Closed"
		PlatformRuntime.tick(match.server)
	end
	-- The runtime began the lobby's fresh round (MatchService.beginRound): Waiting again.
	function s.freshRound()
		s.state.phase = "Waiting"
		PlatformRuntime.tick(match.server)
	end
	function s.record(): any
		local _, value = stores.customs.get("c:" .. code)
		return value
	end
	for _, userId in players do
		local admitted = s.arrive(userId)
		Expect.truthy(admitted.admit, "admitted " .. userId)
	end
	return s
end

return {
	["the mode/map matrix: Keep on both launch maps, Capture only on Last Train"] = function()
		local options = CustomGameConfig.options(LIVE)
		Expect.deepEqual(ids(options), { KEEP, CAPTURE })
		Expect.deepEqual(ids(options[1].maps), { "crooked_suburb", "last_train" })
		Expect.deepEqual(ids(options[2].maps), { "last_train" })
		-- Standard is each mode's own official round.
		Expect.equal(CustomGameConfig.durationSeconds("standard", KEEP), 240)
		Expect.equal(CustomGameConfig.durationSeconds("standard", CAPTURE), 480)
		Expect.equal(options[2].minPlayers, 4, "Capture shows its real start minimum")
		Expect.equal(options[2].limitMin, 4)
		-- Capture never plays with Lit Fuse; a config asking for it is refused.
		local capture = CustomGameConfig.defaults(1, CAPTURE, "last_train")
		Expect.falsy(capture.litFuse)
		Expect.equal(capture.roundTime, 480)
		Expect.deepEqual(CustomGameConfig.validate(capture, LIVE), {})
		capture.litFuse = true
		Expect.truthy(#CustomGameConfig.validate(capture, LIVE) > 0)
		local crooked = CustomGameConfig.defaults(1, CAPTURE, "crooked_suburb")
		Expect.truthy(
			table.find(CustomGameConfig.validate(crooked, LIVE), "map unavailable for mode")
		)
		-- A Hub's CREATE answer carries every mode from the same rule.
		local hub = Fakes.platform({ live = LIVE })
		hub.join(1)
		local answer = hub.request(1, "custom.options", {})
		Expect.truthy(answer.ok)
		Expect.deepEqual(ids(answer.data.modes), { KEEP, CAPTURE })
		-- CREATE as Capture on Crooked Suburb is refused (a forged request).
		local forged = hub.request(1, "custom.create", {
			config = { modeId = CAPTURE, mapId = "crooked_suburb" },
		})
		Expect.equal(forged.code, "CUSTOM_CONFIG_INVALID")
	end,

	["the host changes map, then mode: one recorded change, broadcast to everyone"] = function()
		local s = session({ 1, 2 })
		-- Keep / Crooked → Keep / Last Train.
		local moved = s.ask(1, "custom.settings", { mapId = "last_train" })
		Expect.truthy(moved.ok, tostring(moved.code))
		Expect.equal(moved.data.mapId, "last_train")
		Expect.deepEqual(s.rounds.calls, { "prepare " .. KEEP .. " last_train", "commit " .. KEEP })
		Expect.equal(s.state.entry.mapId, "last_train", "this server's entry follows")
		Expect.equal(s.record().entry.config.mapId, "last_train", "the Hub-side record follows")
		local pushed = s.match.ctx.push.last(2, "customLobby")
		Expect.equal(pushed.mapId, "last_train", "the guest sees the change")
		Expect.falsy(pushed.isHost)
		-- Keep / Last Train → Capture / Last Train: the map stays, Capture's own rules apply.
		table.clear(s.rounds.calls)
		local capture = s.ask(1, "custom.settings", { modeId = CAPTURE })
		Expect.truthy(capture.ok, tostring(capture.code))
		Expect.equal(capture.data.modeId, CAPTURE)
		Expect.equal(capture.data.mapId, "last_train")
		Expect.equal(capture.data.roundTime, 480, "Standard is Capture's own regulation")
		Expect.equal(capture.data.minPlayers, 4)
		Expect.falsy(capture.data.canStart, "two players cannot start Capture")
		Expect.equal(s.state.entry.modeId, CAPTURE)
		Expect.falsy(s.record().entry.config.litFuse, "Capture is recorded without Lit Fuse")
		Expect.equal(s.ask(1, "custom.start").code, "CUSTOM_NEED_PLAYERS")
		-- Short stays Short across a mode change (in the new mode's own lengths).
		Expect.truthy(s.ask(1, "custom.settings", { duration = "short" }).ok)
		local keep = s.ask(1, "custom.settings", { modeId = KEEP })
		Expect.equal(keep.data.roundTime, 120)
	end,

	["forged, stale or non-host changes are refused and change nothing"] = function()
		local s = session({ 1, 2 })
		local before = table.clone(s.lobby.settings)
		Expect.equal(
			s.ask(1, "custom.settings", { modeId = CAPTURE, mapId = "crooked_suburb" }).code,
			"REQUEST_INVALID"
		)
		Expect.equal(
			s.ask(1, "custom.settings", { mapId = "greybox_arena" }).code,
			"REQUEST_INVALID"
		)
		Expect.equal(
			s.ask(1, "custom.settings", { modeId = "pumpkin_hoard" }).code,
			"REQUEST_INVALID"
		)
		Expect.equal(s.ask(2, "custom.settings", { mapId = "last_train" }).code, "CUSTOM_NOT_HOST")
		Expect.equal(s.ask(2, "custom.start").code, "CUSTOM_NOT_HOST")
		Expect.deepEqual(s.lobby.settings, before)
		Expect.deepEqual(s.rounds.calls, {})
		-- After START, settings are closed until the round's results reopen the lobby.
		Expect.truthy(s.ask(1, "custom.start").ok)
		Expect.equal(s.ask(1, "custom.settings", { mapId = "last_train" }).code, "CUSTOM_STARTED")
	end,

	["a failed map build or record write leaves the lobby, entry and record as they were"] = function()
		local s = session({ 1, 2 })
		s.rounds.prepareOk = false
		Expect.equal(
			s.ask(1, "custom.settings", { mapId = "last_train" }).code,
			"SERVICE_UNAVAILABLE"
		)
		Expect.equal(s.lobby.settings.mapId, "crooked_suburb")
		Expect.equal(s.state.entry.mapId, "crooked_suburb")
		Expect.falsy(s.lobby.pending, "the lobby is free again")
		s.rounds.prepareOk = true
		table.clear(s.rounds.calls)
		s.stores.customs.failNext(1) -- the Hub-side record cannot be written
		Expect.equal(
			s.ask(1, "custom.settings", { mapId = "last_train" }).code,
			"SERVICE_UNAVAILABLE"
		)
		Expect.deepEqual(s.rounds.calls, { "prepare " .. KEEP .. " last_train", "discard" })
		Expect.equal(s.lobby.settings.mapId, "crooked_suburb")
		Expect.equal(s.state.entry.mapId, "crooked_suburb")
		Expect.equal(s.record().entry.config.mapId, "crooked_suburb")
		-- No runtime to carry a map change: unavailable, never half applied.
		s.match.server.customRounds = nil
		Expect.equal(
			s.ask(1, "custom.settings", { mapId = "last_train" }).code,
			"SERVICE_UNAVAILABLE"
		)
		Expect.truthy(
			s.ask(1, "custom.settings", { maxPlayers = 6 }).ok,
			"plain settings still work"
		)
	end,

	["START or a second change racing a change in flight waits for it"] = function()
		local s = session({ 1, 2 })
		local raced: any = nil
		local second: any = nil
		s.rounds.during = function()
			raced = s.ask(1, "custom.start")
			second = s.ask(1, "custom.settings", { duration = "long" })
		end
		Expect.truthy(s.ask(1, "custom.settings", { mapId = "last_train" }).ok)
		Expect.equal(raced.code, "CUSTOM_BUSY")
		Expect.equal(second.code, "CUSTOM_BUSY")
		Expect.equal(s.lobby.state, "lobby", "START did not slip in mid-change")
		Expect.truthy(s.ask(1, "custom.start").ok, "and works once the change landed")
		Expect.equal(s.ask(1, "custom.start").code, "CUSTOM_STARTED", "a repeated START is refused")
	end,

	["results → PLAY AGAIN keeps the code, host and friends for three rounds"] = function()
		local s = session({ 1, 2, 3 })
		for round = 1, 3 do
			s.playRound()
			Expect.equal(s.lobby.state, "results", "round " .. round)
			Expect.equal(s.lobby.round, round)
			-- The code stays joinable between rounds (the session did not close).
			local hubState = s.record()
			Expect.equal(hubState.entry.state, "lobby", "the code is alive after round " .. round)
			-- A guest stays; the host reopens; a double press is harmless.
			Expect.truthy(s.ask(2, "custom.rematch").ok)
			Expect.equal(s.lobby.state, "results", "a guest alone does not reopen the lobby")
			Expect.truthy(s.ask(1, "custom.rematch").ok)
			Expect.truthy(s.ask(1, "custom.rematch").ok, "double PLAY AGAIN")
			Expect.equal(s.lobby.state, "lobby")
			-- START waits for the runtime's fresh round.
			Expect.equal(s.ask(1, "custom.start").code, "CUSTOM_BUSY")
			s.freshRound()
			Expect.deepEqual(s.lobby.members, { 1, 2, 3 }, "the same friends")
			Expect.equal(s.lobby.hostUserId, 1)
		end
		Expect.equal(s.ask(1, "custom.rematch").ok, true)
		Expect.equal(s.ask(2, "custom.rematch").code, nil)
		-- Every round is a Custom: nothing settles, whichever round id it carries.
		for round = 1, 3 do
			local result = MatchResult.freeze(Fixtures.result("Custom", {
				Fixtures.entry(1, { score = 50 + round }),
			}))
			local settler = PlayerSettlement.new({
				now = function()
					return 1000 + round
				end,
				isPresent = function()
					return true
				end,
				after = function()
					error("a Custom round must not reach the post-match step")
				end,
				log = function() end,
			})
			Expect.equal(
				PlayerSettlement.settle(settler, { result = result, userId = 1 }).route,
				"skipped"
			)
		end
	end,

	["the results reopen by themselves; an idle lobby closes and sends everyone home"] = function()
		local s = session({ 1, 2 })
		s.playRound()
		s.clock.advance(CustomLobby.RESULTS_SECONDS + 1)
		PlatformRuntime.tick(s.match.server)
		Expect.equal(s.lobby.state, "lobby", "the lobby reopened without the host")
		s.freshRound()
		local view = s.ask(2, "custom.lobby").data
		Expect.truthy(typeof(view.closesAt) == "number", "the idle closeout is shown")
		s.clock.advance(CustomLobby.IDLE_SECONDS + 1)
		PlatformRuntime.tick(s.match.server)
		Expect.equal(s.lobby.state, "closed")
		Expect.equal(s.lobby.closedReason, "idle")
		Expect.equal(s.match.server.refused[1], "CUSTOM_CLOSED", "sent home with a reason")
		Expect.equal(s.match.server.refused[2], "CUSTOM_CLOSED")
		s.hub.join(9)
		Expect.equal(s.hub.request(9, "custom.join", { code = s.code }).code, "CUSTOM_CLOSED")
	end,

	["the host leaving in the lobby, mid-round or on the results hands the seat on"] = function()
		local s = session({ 1, 2, 3 })
		s.leave(1) -- lobby
		Expect.equal(s.lobby.hostUserId, 2)
		s.arrive(1)
		Expect.truthy(s.ask(2, "custom.start").ok)
		s.state.phase = "Live"
		s.leave(2) -- live round
		Expect.equal(s.lobby.hostUserId, 3)
		s.state.phase = "Closed"
		PlatformRuntime.tick(s.match.server)
		Expect.equal(s.lobby.state, "results")
		s.leave(3) -- results: RETURN TO HUB is personal, the session goes on
		Expect.equal(s.lobby.hostUserId, 1)
		Expect.equal(s.lobby.state, "results")
		Expect.truthy(s.ask(1, "custom.rematch").ok)
		Expect.equal(s.lobby.state, "lobby")
		-- Everyone gone between rounds: the session closes and its code retires.
		s.leave(1)
		Expect.equal(s.lobby.state, "closed")
	end,

	["a friend joins between rounds as a player; the hand-off never ends the session"] = function()
		local s = session({ 1, 2 })
		s.playRound()
		-- Joining by code while the results show: admitted as a player of the next round.
		s.hub.join(5)
		Expect.truthy(s.hub.request(5, "custom.join", { code = s.code }).ok)
		local admitted = s.arrive(5)
		Expect.truthy(admitted.admit)
		Expect.falsy(admitted.spectator)
		Expect.truthy(CustomLobby.isMember(s.lobby, 5))
		-- Long after Closed nobody is sent home: the results offer the session's own choices.
		s.clock.advance(StagingPublisher.AUTO_RETURN_SECONDS + 5)
		Expect.deepEqual(StagingPublisher.tickMatch(s.match.server), {})
		local host = s.match.ctx.push.last(1, "staging")
		local guest = s.match.ctx.push.last(2, "staging")
		Expect.equal(host.stage, "postMatch")
		Expect.deepEqual(host.options, Staging.customOptions(true))
		Expect.deepEqual(guest.options, { "playAgain", "returnHub" })
		Expect.truthy(host.lobbyReturn)
		Expect.equal(#s.match.ctx.teleport.calls, 0, "no one was sent home")
		-- A fresh round's close starts its own window (no stale closedAt).
		Expect.truthy(s.ask(1, "custom.rematch").ok)
		s.freshRound()
		Expect.equal(s.match.server.staging.closedAt, nil)
	end,

	["UI words: modes, the real start minimum, results and the idle warning"] = function()
		local hub = Fakes.platform({ live = LIVE })
		hub.join(1)
		local options = hub.request(1, "custom.options", {}).data
		local keep = CustomView.create(options, "crooked_suburb", "standard", KEEP)
		Expect.deepEqual(ids(keep.modes), { KEEP, CAPTURE })
		Expect.truthy(keep.modes[1].selected)
		Expect.equal(keep.durations[2].label, "Standard · 4:00")
		Expect.equal(keep.limitMin, 2)
		local capture = CustomView.create(options, "last_train", "standard", CAPTURE)
		Expect.deepEqual(ids(capture.maps), { "last_train" }, "Capture never offers Crooked Suburb")
		Expect.equal(capture.durations[2].label, "Standard · 8:00")
		Expect.equal(capture.limitMin, 4)
		Expect.truthy(string.find(capture.rules, "Needs 4 players to start", 1, true))
		-- The lobby per state.
		local s = session({ 1, 2 })
		local function lobbyView(viewer: number, now: number?)
			return CustomView.lobby(CustomLobby.view(s.lobby, viewer), viewer, function(userId)
				return "P" .. userId
			end, function(id)
				return id
			end, function(id)
				return id
			end, now)
		end
		Expect.equal(lobbyView(1).mode, KEEP)
		Expect.equal(lobbyView(1).start.hint, "")
		s.playRound()
		Expect.equal(lobbyView(1).status, "Round over. Play again, or change the mode or map.")
		Expect.equal(lobbyView(2).status, "Round over. Waiting for P1.")
		Expect.truthy(s.ask(1, "custom.rematch").ok)
		local closesAt = CustomLobby.view(s.lobby, 1).closesAt :: number
		Expect.equal(lobbyView(2, closesAt - 600).warning, nil, "no warning long before")
		Expect.equal(
			lobbyView(2, closesAt - 90).warning,
			"This lobby closes in 1:30 unless the host starts."
		)
		-- The results' choice: the host gets four ways on, a guest two.
		local hostChoice = PostmatchView.customChoice(true)
		Expect.equal(hostChoice.primaryLabel, "PLAY AGAIN")
		Expect.equal(#(hostChoice.extra :: any), 2)
		Expect.equal(PostmatchView.customChoice(false).extra, nil)
		Expect.equal(PostmatchView.customCountdown(32, false, "P1"), "Back to the lobby in 0:32")
		Expect.equal(
			PostmatchView.customCountdown(10, true, "P1"),
			"You're in. Waiting for P1 · lobby opens in 0:10"
		)
		for _, code in { "CUSTOM_BUSY", "CUSTOM_NOT_RESULTS", "REQUEST_INVALID" } do
			Expect.falsy(string.find(CustomView.errorText(code), "_", 1, true), code)
		end
	end,
}
