--!strict
-- Casual registry, Ranked queue/roster and reconnect sessions.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)

local CasualMatchRegistry = require(Shared.Matchmaking.CasualMatchRegistry)
local LiveConfig = require(Shared.Flags.LiveConfig)
local RankedQueue = require(Shared.Matchmaking.RankedQueue)
local RankedRoster = require(Shared.Matchmaking.RankedRoster)
local ReconnectSessions = require(Shared.Sessions.ReconnectSessions)

-- Dev maps on, so the greybox arena stands in for a live production map.
-- A test environment whose Match place carries the greybox arena (Matchmaking/MatchMapRules).
local TEST_ENVIRONMENT = { name = "test", matchMaps = { greybox_arena = true } }
local CONFIG = LiveConfig.withEnvironment(
	LiveConfig.resolve(nil, { ["custom.allowDevMaps"] = true }, nil),
	TEST_ENVIRONMENT
)

local function listing(id: string, overrides: { [string]: any }?): CasualMatchRegistry.Listing
	local record: { [string]: any } = {
		matchId = id,
		matchType = "Casual",
		mode = "keep_the_pumpkin",
		map = "greybox_arena",
		phase = "Waiting",
		players = 6,
		capacity = 16,
		joinPolicy = "open",
		heartbeatAt = 100,
	}
	local extra: { [string]: any } = {}
	for key, value in overrides or {} do
		if key == "region" or key == "liveEndsAt" then
			extra[key] = value
		else
			record[key] = value
		end
	end
	return { record = record :: any, region = extra.region, liveEndsAt = extra.liveEndsAt }
end

local SOLO = { partySize = 1 }

local function eligible()
	return {
		eligible = true,
		failed = {},
		level = { current = 10, target = 10 },
		casualMatches = { current = 10, target = 10 },
		tutorialComplete = true,
	}
end

local function ticket(userId: number, mmr: number, members: { number }?)
	local list = members or { userId }
	local eligibility = {}
	for _, id in list do
		eligibility[id] = eligible()
	end
	return {
		userId = userId,
		members = list,
		modeId = "keep_the_pumpkin",
		mmr = mmr,
		eligibility = eligibility,
	}
end

local function reserved(players: { number })
	return RankedQueue.reserve(
		{ modeId = "keep_the_pumpkin", tickets = {}, players = players, averageMmr = 1000 },
		"ranked-match-1",
		"greybox_arena",
		"S1",
		CONFIG
	)
end

return {
	-- Casual registry ---------------------------------------------------------------------------
	["full, ending and non-joinable matches are rejected"] = function()
		local now = 105
		Expect.equal(
			CasualMatchRegistry.evaluate(listing("m-full-01", { players = 16 }), SOLO, CONFIG, now),
			"full"
		)
		Expect.equal(
			CasualMatchRegistry.evaluate(
				listing("m-ending-1", { phase = "Ending" }),
				SOLO,
				CONFIG,
				now
			),
			"ending"
		)
		Expect.equal(
			CasualMatchRegistry.evaluate(
				listing("m-scores-1", { phase = "Scoreboard" }),
				SOLO,
				CONFIG,
				now
			),
			"ending"
		)
		Expect.equal(
			CasualMatchRegistry.evaluate(
				listing("m-closed-1", { joinPolicy = "closed" }),
				SOLO,
				CONFIG,
				now
			),
			"notJoinable"
		)
		Expect.equal(
			CasualMatchRegistry.evaluate(
				listing("m-fresh-01", { phase = "Live", joinPolicy = "freshOnly" }),
				SOLO,
				CONFIG,
				now
			),
			"notJoinable"
		)
		Expect.equal(
			CasualMatchRegistry.evaluate(
				listing("m-ranked-1", { matchType = "Ranked" }),
				SOLO,
				CONFIG,
				now
			),
			"notCasual"
		)
		Expect.equal(
			CasualMatchRegistry.evaluate(listing("m-stale-01"), SOLO, CONFIG, 200),
			"stale"
		)
		Expect.equal(
			CasualMatchRegistry.evaluate(
				listing("m-party-01", { players = 14 }),
				{ partySize = 3 },
				CONFIG,
				now
			),
			"noRoomForParty"
		)
		Expect.equal(
			CasualMatchRegistry.evaluate(
				listing("m-late-001", { phase = "Live", liveEndsAt = 120 }),
				SOLO,
				CONFIG,
				now
			),
			"joinCutoff"
		)
		Expect.equal(
			CasualMatchRegistry.evaluate(
				listing("m-planned1", { map = "crooked_suburb" }),
				SOLO,
				CONFIG,
				now
			),
			"contentDisabled"
		)
	end,

	["a bogus party size still takes at least one seat"] = function()
		Expect.equal(
			CasualMatchRegistry.evaluate(
				listing("m-last-001", { players = 15 }),
				{ partySize = 0 },
				CONFIG,
				105
			),
			nil
		)
		Expect.equal(
			CasualMatchRegistry.evaluate(
				listing("m-full-02", { players = 16 }),
				{ partySize = -3 },
				CONFIG,
				105
			),
			"full"
		)
		Expect.equal(
			CasualMatchRegistry.evaluate(
				listing("m-full-03", { players = 15 }),
				{ partySize = 1.5 },
				CONFIG,
				105
			),
			nil
		)
	end,

	["a valid match is selected: region, then fresh lobby, then fuller"] = function()
		local now = 105
		local decision, rejected = CasualMatchRegistry.select({
			listing("m-full-01", { players = 16 }),
			listing("m-live-001", { phase = "Live", players = 12, liveEndsAt = 400 }),
			listing("m-fresh-a1", { players = 4 }),
			listing("m-fresh-b1", { players = 9 }),
		}, SOLO, CONFIG, now)
		Expect.equal(decision.kind, "join")
		Expect.equal(decision.matchId, "m-fresh-b1")
		Expect.falsy(decision.inProgress)
		Expect.equal(rejected["m-full-01"], "full")

		local regional = CasualMatchRegistry.select({
			listing("m-fresh-b1", { players = 9, region = "eu" }),
			listing(
				"m-live-001",
				{ phase = "Live", players = 12, liveEndsAt = 400, region = "us" }
			),
		}, { partySize = 1, region = "us" }, CONFIG, now)
		Expect.equal(regional.matchId, "m-live-001")
		Expect.truthy(regional.inProgress)
	end,

	["no suitable match produces a creation request"] = function()
		local decision = CasualMatchRegistry.select(
			{ listing("m-full-01", { players = 16 }) },
			SOLO,
			CONFIG,
			105
		)
		Expect.equal(decision.kind, "create")
		Expect.equal(decision.modeId, "keep_the_pumpkin")
		Expect.equal(decision.mapId, "greybox_arena")
		-- Production defaults create on the live launch map.
		local prod = CasualMatchRegistry.select({}, SOLO, LiveConfig.default(), 105)
		Expect.equal(prod.kind, "create")
		Expect.equal(prod.mapId, "crooked_suburb")
		-- With every live map switched off the Hub is told it cannot create one.
		local none = CasualMatchRegistry.select(
			{},
			SOLO,
			LiveConfig.resolve({ map_crooked_suburb = false, map_last_train = false }, nil, nil),
			105
		)
		Expect.equal(none.kind, "unavailable")
		Expect.equal(none.reason, "noPlayableMap")
	end,

	["join-in-progress closes when a joiner could no longer earn (C-59)"] = function()
		local cutoff = CasualMatchRegistry.joinCutoffSeconds(CONFIG)
		-- 0.35 of the 240 s Live (84 s) plus the travel margin; above the old 30 s LiveConfig floor.
		Expect.equal(cutoff, 84 + CasualMatchRegistry.JOIN_TRAVEL_MARGIN_SECONDS)
		local now = 105 -- listings heartbeat at 100
		local function liveListing(left: number)
			return listing("m-jip-0001", { phase = "Live", liveEndsAt = now + left })
		end
		Expect.equal(
			CasualMatchRegistry.evaluate(liveListing(cutoff - 1), SOLO, CONFIG, now),
			"joinCutoff",
			"too little time left to reach the participation threshold"
		)
		Expect.equal(CasualMatchRegistry.evaluate(liveListing(cutoff + 1), SOLO, CONFIG, now), nil)
		-- A larger LiveConfig value still wins (it is a floor, never lowered by the derivation).
		local strict = LiveConfig.resolve(
			nil,
			{ ["custom.allowDevMaps"] = true, ["casual.joinCutoffSeconds"] = 150 },
			nil
		) -- the cut-off needs no environment
		Expect.equal(CasualMatchRegistry.joinCutoffSeconds(strict), 150)
	end,

	["join-in-progress can be switched off live"] = function()
		local off = LiveConfig.withEnvironment(
			LiveConfig.resolve({ joinInProgress = false }, { ["custom.allowDevMaps"] = true }, nil),
			TEST_ENVIRONMENT
		)
		Expect.equal(
			CasualMatchRegistry.evaluate(
				listing("m-live-001", { phase = "Live", liveEndsAt = 400 }),
				SOLO,
				off,
				105
			),
			"notJoinable"
		)
	end,

	["registry heartbeats, prunes and rejects malformed stored listings"] = function()
		local registry = CasualMatchRegistry.new()
		CasualMatchRegistry.heartbeat(registry, listing("m-aaaa-01"), 100)
		CasualMatchRegistry.heartbeat(registry, listing("m-bbbb-01"), 140)
		Expect.equal(CasualMatchRegistry.prune(registry, CONFIG, 150), 1)
		Expect.equal(#CasualMatchRegistry.list(registry), 1)
		Expect.truthy(CasualMatchRegistry.parseListing(listing("m-cccc-01")))
		Expect.equal(CasualMatchRegistry.parseListing({ record = { matchId = "x" } }), nil)
		Expect.equal(CasualMatchRegistry.parseListing(listing("m-dddd-01", { capacity = 40 })), nil)
		Expect.equal(CasualMatchRegistry.parseListing("nope"), nil)
	end,

	-- Ranked queue ------------------------------------------------------------------------------
	["ineligible players are rejected, eligible ones accepted"] = function()
		local queue = RankedQueue.new()
		local bad = ticket(1, 1000)
		bad.eligibility[1] = { eligible = false, failed = { "level" } } :: any
		local _, why = RankedQueue.enqueue(queue, bad :: any, 0)
		Expect.equal(why, "ineligible")
		local entry = RankedQueue.enqueue(queue, ticket(2, 1000) :: any, 0)
		Expect.truthy(entry)
		local _, again = RankedQueue.enqueue(queue, ticket(2, 1000) :: any, 1)
		Expect.equal(again, "alreadyQueued")
	end,

	["FFA Ranked rejects parties; team Ranked accepts them up to a team"] = function()
		local queue = RankedQueue.new()
		local _, why = RankedQueue.enqueue(queue, ticket(1, 1000, { 1, 2 }) :: any, 0)
		Expect.equal(why, "partyNotAllowed")
		local team = ticket(3, 1000, { 3, 4 })
		team.modeId = "capture_the_pumpkin"
		Expect.truthy(RankedQueue.enqueue(queue, team :: any, 0))
		local hoard = ticket(5, 1000)
		hoard.modeId = "pumpkin_hoard"
		local _, notRanked = RankedQueue.enqueue(queue, hoard :: any, 0)
		Expect.equal(notRanked, "modeNotRanked")
	end,

	["a full lobby forms at once from the closest MMR"] = function()
		local queue = RankedQueue.new()
		for userId = 1, 17 do
			RankedQueue.enqueue(queue, ticket(userId, 1000 + userId * 5) :: any, 0)
		end
		local formed = RankedQueue.formMatches(queue, "keep_the_pumpkin", CONFIG, 1)
		Expect.equal(#formed, 1)
		Expect.equal(#formed[1].players, 16)
		Expect.equal(formed[1].players[16], 16) -- 17 is the farthest from the anchor
		Expect.equal(queue.entries[17].state, "queued")
		Expect.equal(queue.entries[1], nil)
	end,

	["a target lobby (8) forms after targetAfterSeconds and respects rating windows"] = function()
		local rules = CONFIG.settings.ranked
		local queue = RankedQueue.new()
		for userId = 1, 8 do
			RankedQueue.enqueue(queue, ticket(userId, 1000) :: any, 0)
		end
		RankedQueue.enqueue(queue, ticket(99, 3000) :: any, 0)
		Expect.equal(#RankedQueue.formMatches(queue, "keep_the_pumpkin", CONFIG, 0), 0)
		local early = rules.targetAfterSeconds - 1
		Expect.equal(#RankedQueue.formMatches(queue, "keep_the_pumpkin", CONFIG, early), 0)
		local formed =
			RankedQueue.formMatches(queue, "keep_the_pumpkin", CONFIG, rules.targetAfterSeconds)
		Expect.equal(#formed, 1)
		Expect.equal(#formed[1].players, 8)
		Expect.equal(queue.entries[99].state, "queued")
	end,

	["launch population: 4 players start after fillAfterSeconds; 3 never do"] = function()
		local rules = CONFIG.settings.ranked
		Expect.equal(rules.lobbyMin, 4)
		Expect.equal(rules.lobbyTarget, 8)
		Expect.equal(rules.lobbyMax, 16)
		local queue = RankedQueue.new()
		for userId = 1, 3 do
			RankedQueue.enqueue(queue, ticket(userId, 1000) :: any, 0)
		end
		Expect.equal(#RankedQueue.formMatches(queue, "keep_the_pumpkin", CONFIG, 600), 0)
		RankedQueue.enqueue(queue, ticket(4, 1000) :: any, 0)
		Expect.equal(
			#RankedQueue.formMatches(queue, "keep_the_pumpkin", CONFIG, rules.fillAfterSeconds - 1),
			0
		)
		local formed =
			RankedQueue.formMatches(queue, "keep_the_pumpkin", CONFIG, rules.fillAfterSeconds)
		Expect.equal(#formed, 1)
		Expect.equal(#formed[1].players, 4)
		Expect.equal(
			RankedQueue.reserve(formed[1], "m-launch-4", "crooked_suburb", "S1", CONFIG).minPlayersToStart,
			4
		)
	end,

	["the rating window widens with waiting time, up to its cap"] = function()
		local rules = CONFIG.settings.ranked
		local queue = RankedQueue.new()
		local entry = RankedQueue.enqueue(queue, ticket(1, 1000) :: any, 100) :: any
		Expect.equal(RankedQueue.window(entry, CONFIG, 100), rules.mmrWindowStart)
		Expect.equal(
			RankedQueue.window(entry, CONFIG, 110),
			rules.mmrWindowStart + 10 * rules.mmrWindowGrowth
		)
		Expect.equal(RankedQueue.window(entry, CONFIG, 100000), rules.mmrWindowMax)
		-- A 4th player 350 away joins only once both windows reach 350.
		for userId = 2, 3 do
			RankedQueue.enqueue(queue, ticket(userId, 1000) :: any, 100)
		end
		RankedQueue.enqueue(queue, ticket(4, 1350) :: any, 100)
		local reach = (350 - rules.mmrWindowStart) / rules.mmrWindowGrowth
		local wait = math.max(reach, rules.fillAfterSeconds)
		Expect.equal(
			#RankedQueue.formMatches(
				queue,
				"keep_the_pumpkin",
				CONFIG,
				100 + rules.fillAfterSeconds - 1
			),
			0
		)
		if reach > rules.fillAfterSeconds then
			Expect.equal(
				#RankedQueue.formMatches(queue, "keep_the_pumpkin", CONFIG, 100 + reach - 1),
				0
			)
		end
		local formed = RankedQueue.formMatches(queue, "keep_the_pumpkin", CONFIG, 100 + wait)
		Expect.equal(#formed, 1)
		Expect.equal(#formed[1].players, 4)
	end,

	["direct requeue goes straight back in, and re-checks eligibility"] = function()
		local queue = RankedQueue.new()
		local state, entry =
			RankedQueue.playAgain(queue, 7, "keep_the_pumpkin", 1000, nil, eligible() :: any, 10)
		Expect.equal(state, "requeued")
		Expect.truthy(entry and entry.directRequeue)
		local denied = RankedQueue.playAgain(
			queue,
			8,
			"keep_the_pumpkin",
			1000,
			nil,
			{ eligible = false } :: any,
			10
		)
		Expect.equal(denied, "ineligible")
		Expect.truthy(RankedQueue.cancel(queue, 7))
		Expect.falsy(RankedQueue.cancel(queue, 7))
	end,

	["the reserved config is closed to joiners and never carries an access code"] = function()
		local config = reserved({ 1, 2, 3 })
		Expect.equal(config.joinPolicy, "closed")
		Expect.equal(config.capacity, 3)
		Expect.equal((config :: any).accessCode, nil)
		Expect.equal(RankedQueue.matchFound(config).players, 3)
	end,

	-- Ranked roster and reconnect ---------------------------------------------------------------
	["random late joiners are rejected; the original player reclaims their slot"] = function()
		local roster = RankedRoster.new(reserved({ 1, 2, 3, 4 }), 0)
		for _, userId in { 1, 2, 3, 4 } do
			Expect.truthy((RankedRoster.arrive(roster, userId, 1)))
		end
		Expect.equal(RankedRoster.startDecision(roster, 2), "start")
		Expect.deepEqual(RankedRoster.lock(roster), {})
		local ok, why = RankedRoster.arrive(roster, 50, 3)
		Expect.falsy(ok)
		Expect.equal(why, "notExpected")

		RankedRoster.leave(roster, 2, 10)
		Expect.equal(RankedRoster.abandonment(roster, 2, 20), "disconnected")
		Expect.truthy(ReconnectSessions.holdsSlot(roster.sessions, 2, 20))
		Expect.truthy((RankedRoster.arrive(roster, 2, 60)))
		Expect.equal(RankedRoster.abandonment(roster, 2, 61), "none")
	end,

	["a different user can never claim someone else's Ranked slot"] = function()
		local roster = RankedRoster.new(reserved({ 1, 2 }), 0)
		RankedRoster.arrive(roster, 1, 0)
		RankedRoster.arrive(roster, 2, 0)
		RankedRoster.lock(roster)
		RankedRoster.leave(roster, 2, 10)
		local claim = ReconnectSessions.claimSlot(roster.sessions, 3, 2, 11)
		Expect.falsy(claim.ok)
		Expect.equal(claim.reason, "notSlotOwner")
		-- Even an expected teammate cannot take it.
		Expect.equal(ReconnectSessions.claimSlot(roster.sessions, 1, 2, 11).reason, "notSlotOwner")
		Expect.equal(roster.sessions.sessions[2].state, "disconnected")
	end,

	["after the window a Ranked disconnect is an abandon"] = function()
		local roster = RankedRoster.new(reserved({ 1, 2 }), 0)
		RankedRoster.arrive(roster, 1, 0)
		RankedRoster.arrive(roster, 2, 0)
		RankedRoster.lock(roster)
		RankedRoster.leave(roster, 2, 10)
		Expect.equal(RankedRoster.abandonment(roster, 2, 10 + 91), "abandoned")
		local ok, why = RankedRoster.arrive(roster, 2, 102)
		Expect.falsy(ok)
		Expect.equal(why, "abandoned")
	end,

	["load timeout starts with enough players and marks no-shows; too few aborts"] = function()
		local players = {}
		for userId = 1, 10 do
			table.insert(players, userId)
		end
		local roster = RankedRoster.new(reserved(players), 0)
		for userId = 1, 8 do
			RankedRoster.arrive(roster, userId, 1)
		end
		Expect.equal(RankedRoster.startDecision(roster, 10), "wait")
		Expect.equal(RankedRoster.startDecision(roster, 46), "start")
		Expect.deepEqual(RankedRoster.lock(roster, 46), { 9, 10 })
		-- A slow loader keeps the reconnect window to take the slot instead of being charged.
		Expect.equal(RankedRoster.abandonment(roster, 9, 47), "disconnected")
		Expect.truthy((RankedRoster.arrive(roster, 9, 100)))
		Expect.equal(RankedRoster.abandonment(roster, 9, 101), "none")
		-- Never arriving inside the window is a no-show.
		Expect.equal(RankedRoster.abandonment(roster, 10, 46 + 91), "noShow")
		Expect.falsy((RankedRoster.arrive(roster, 10, 46 + 92)))

		local thin = RankedRoster.new(reserved(players), 0)
		RankedRoster.arrive(thin, 1, 1)
		Expect.equal(RankedRoster.startDecision(thin, 46), "abort")
	end,

	["Casual and Custom reconnect rules"] = function()
		local casual = ReconnectSessions.new("casual-match-1", "Casual")
		local session = ReconnectSessions.register(
			casual,
			5,
			0,
			{ monster = "ghost", attack = "phase_glide", skin = "ghost_default" }
		)
		Expect.equal(ReconnectSessions.register(casual, 5, 0, nil), session)
		ReconnectSessions.disconnect(casual, 5, 0, 120)
		local back = ReconnectSessions.claim(casual, 5, 100)
		Expect.truthy(back.ok)
		Expect.equal(
			back.session and back.session.previousLoadout and back.session.previousLoadout.monster,
			"ghost"
		)
		ReconnectSessions.disconnect(casual, 5, 200, 120)
		Expect.equal(ReconnectSessions.claim(casual, 5, 400).reason, "windowExpired")
		Expect.equal(ReconnectSessions.claim(casual, 6, 400).reason, "noSession")

		local custom = ReconnectSessions.new("custom-match-1", "Custom", false)
		ReconnectSessions.register(custom, 9, 0, nil)
		ReconnectSessions.disconnect(custom, 9, 0, 60)
		Expect.equal(ReconnectSessions.claim(custom, 9, 10).reason, "rejoinDisabled")
		local open = ReconnectSessions.new("custom-match-2", "Custom", true)
		ReconnectSessions.register(open, 9, 0, nil)
		ReconnectSessions.disconnect(open, 9, 0, 60)
		Expect.truthy(ReconnectSessions.claim(open, 9, 10).ok)
		ReconnectSessions.close(open)
		Expect.equal(ReconnectSessions.claim(open, 9, 11).reason, "matchClosed")
	end,
}
