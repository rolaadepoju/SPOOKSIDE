--!strict
-- Custom Matches end to end on fakes (docs/modes/CUSTOM_MATCHES.md): join codes, CREATE sending the
-- host to their own lobby, JOIN validation, the lobby on the reserved Match server (host-only
-- settings and START, host migration, closing), and the locked anti-farm rule.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Server = game:GetService("ServerScriptService").Server
local Platform = Server.Platform
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)
local Fixtures = require(script.Parent.Fixtures)

local ChallengeService = require(Shared.Challenges.ChallengeService)
local CustomGameCode = require(Shared.CustomGames.CustomGameCode)
local CustomGameConfig = require(Shared.CustomGames.CustomGameConfig)
local CustomLobby = require(Shared.CustomGames.CustomLobby)
local CustomView = require(Shared.UX.CustomView)
local Eligibility = require(Shared.Match.Eligibility)
local EventCatalog = require(Shared.LiveOps.EventCatalog)
local Intents = require(Shared.Platform.Intents)
local LiveConfig = require(Shared.Flags.LiveConfig)
local MatchResult = require(Shared.Match.MatchResult)
local MatchSettlement = require(Shared.Profile.MatchSettlement)
local PlaytimeRewards = require(Shared.Meta.PlaytimeRewards)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local ProgressionPolicy = require(Shared.Meta.ProgressionPolicy)
local ResultsViews = require(Shared.UX.ResultsViews)
local RewardModifiers = require(Shared.LiveOps.RewardModifiers)
local SliceViews = require(Shared.UX.SliceViews)
local MatchAdmission = require(Platform.MatchAdmission)
local PlatformRuntime = require(Platform.PlatformRuntime)
local PostMatch = require(Platform.PostMatch)
local PlayerSettlement = require(Server.Match.PlayerSettlement)

local KEEP = "keep_the_pumpkin"

local function config(extra: { [string]: any }?): { [string]: any }
	local raw: { [string]: any } = { modeId = KEEP, mapId = "greybox_arena" }
	for key, value in extra or {} do
		raw[key] = value
	end
	return { config = raw }
end

-- One Hub and the backend it shares with the Custom's Match server.
local function hubWith(options: { [string]: any }?): (any, any)
	local clock = Fakes.clock()
	local opts: { [string]: any } = {
		clock = clock,
		stores = Fakes.stores(clock),
		reservations = Fakes.reservations(),
		jobId = "hub-a",
	}
	for key, value in options or {} do
		opts[key] = value
	end
	return Fakes.platform(opts), clock
end

-- The reserved Match server of `code`, identified from server data only.
local function matchServer(hub: any, clock: any, code: string, live: any?): any
	local _, record = hub.ctx.stores.customs.get("c:" .. code)
	local match = Fakes.platform({
		clock = clock,
		stores = hub.ctx.stores,
		role = "Match",
		jobId = "match-1",
		live = live,
	})
	local state = MatchAdmission.identify(match.ctx, record.privateServerId, match.server.live)
	Expect.truthy(state, "the Custom's server identifies itself")
	match.server.match = state
	match.state = state
	function match.arrive(userId: number)
		match.join(userId)
		return MatchAdmission.arrive(match.ctx, state, userId, match.server.live)
	end
	function match.leave(userId: number)
		MatchAdmission.leave(match.ctx, state, userId, match.server.live)
		match.ctx.players.leave(userId)
	end
	return match
end

local function created(hub: any, host: number, extra: { [string]: any }?): string
	hub.join(host)
	local result = hub.request(host, "custom.create", config(extra))
	Expect.truthy(result.ok, tostring(result.code))
	return result.data.code
end

return {
	["a Custom result is final at once: no reward wait, the unofficial line"] = function()
		local result = MatchResult.freeze(Fixtures.result("Custom", {
			Fixtures.entry(1, { score = 120 }),
			Fixtures.entry(2, { score = 5 }),
		}))
		-- Customs never settle, so no route ever arrives ("pending" until the live fix).
		local view = ResultsViews.forPlayer(result, 1, "pending")
		Expect.equal(view.state, "saved")
		Expect.equal(view.official, false)
		Expect.deepEqual(SliceViews.rewardLines(view), { "Custom games don't award progress." })
		-- a practice Casual round is never called a Custom game
		local practice = table.clone(view :: any)
		practice.practice = true
		Expect.deepEqual(
			SliceViews.rewardLines(practice),
			{ "Practice rounds don't award progress." }
		)
	end,

	["codes: six characters from the unambiguous alphabet, unique, case-insensitive"] = function()
		for _, banned in { "0", "O", "1", "I", "L" } do
			Expect.falsy(string.find(CustomGameCode.ALPHABET, banned, 1, true), banned)
		end
		Expect.equal(CustomGameCode.LENGTH, 6)
		local random = Random.new(11)
		local seen: { [string]: boolean } = {}
		for _ = 1, 500 do
			local code = CustomGameCode.generate(random, function(candidate)
				return seen[candidate] == true
			end) :: string
			Expect.equal(#code, 6)
			Expect.falsy(seen[code], "a taken code is never issued twice")
			Expect.equal(CustomGameCode.normalize(string.lower(code)), code)
			for index = 1, #code do
				local char = string.sub(code, index, index)
				Expect.truthy(string.find(CustomGameCode.ALPHABET, char, 1, true), char)
			end
			seen[code] = true
		end
		-- Every candidate taken: no code rather than a duplicate.
		Expect.equal(
			CustomGameCode.generate(random, function()
				return true
			end),
			nil
		)
		Expect.equal(CustomGameCode.normalize("ABC DEF GHJ"), nil, "too long")
		Expect.equal(CustomGameCode.normalize("ABCDE!"), nil)
	end,

	["CREATE sends the host to their own lobby; the code expires with its TTL"] = function()
		local hub, clock = hubWith()
		hub.join(1)
		local result = hub.request(1, "custom.create", config({ maxPlayers = 6 }))
		Expect.truthy(result.ok)
		Expect.truthy(result.data.travelling)
		Expect.equal(result.data.display, CustomGameCode.display(result.data.code))
		local call = hub.ctx.teleport.calls[1]
		Expect.deepEqual(call.userIds, { 1 })
		Expect.equal(call.data.purpose, "custom")
		Expect.equal(hub.ctx.push.last(1, "staging").flow, "custom")
		-- The directory entry carries the host and length for the reserved server.
		local match = matchServer(hub, clock, result.data.code)
		Expect.equal(match.state.entry.customHostUserId, 1)
		Expect.equal(match.state.entry.customRoundTime, 240)
		Expect.equal((match.state.custom :: any).settings.maxPlayers, 6)
		hub.join(2)
		clock.advance(LiveConfig.default().settings.custom.codeTtlSeconds + 1)
		Expect.equal(
			hub.request(2, "custom.join", { code = result.data.code }).code,
			"CUSTOM_NOT_FOUND"
		)
	end,

	["CREATE offers only maps the Match place runs, and the length presets"] = function()
		local hub = hubWith()
		hub.join(1)
		local options = hub.request(1, "custom.options", {})
		Expect.truthy(options.ok)
		local ids = {}
		for _, map in options.data.maps do
			table.insert(ids, map.id)
		end
		Expect.deepEqual(ids, CustomGameConfig.maps(KEEP, hub.server.live))
		Expect.truthy(#ids > 0)
		Expect.equal(#options.data.durations, 3)
		-- Production rules (no environment, no dev maps): the live launch map is offered, and a
		-- CREATE on a dev map is refused.
		local production = hubWith({ live = LiveConfig.default() })
		production.join(1)
		local prodMaps = production.request(1, "custom.options", {}).data.maps
		Expect.equal(#prodMaps, 2)
		Expect.equal(prodMaps[1].id, "crooked_suburb")
		Expect.equal(prodMaps[2].id, "last_train")
		Expect.equal(
			production.request(1, "custom.create", config({ mapId = "greybox_arena" })).code,
			"CUSTOM_CONFIG_INVALID"
		)
		-- A universe whose Match place builds Crooked Suburb (private dev) may create on it.
		local dev = hubWith({
			live = LiveConfig.withEnvironment(LiveConfig.default(), {
				name = "private-dev",
				matchMaps = { crooked_suburb = true },
			}),
		})
		dev.join(1)
		local devMaps = dev.request(1, "custom.options", {}).data.maps
		Expect.equal(#devMaps, 1)
		Expect.equal(devMaps[1].id, "crooked_suburb")
		Expect.truthy(#created(dev, 1, { mapId = "crooked_suburb" }) == 6)
	end,

	["JOIN validates the code: shape, unknown, case and rate limit"] = function()
		local hub = hubWith()
		local code = created(hub, 1)
		hub.join(2)
		Expect.equal(hub.request(2, "custom.join", { code = "!!" }).code, "REQUEST_INVALID")
		Expect.equal(hub.request(2, "custom.join", { code = "ABC" }).code, "CUSTOM_CODE_INVALID")
		Expect.equal(hub.request(2, "custom.join", { code = "222222" }).code, "CUSTOM_NOT_FOUND")
		Expect.truthy(hub.request(2, "custom.join", { code = string.lower(code) }).ok)
		hub.join(3)
		local last: any = nil
		for _ = 1, 12 do
			last = hub.request(3, "custom.join", { code = "234567" })
		end
		Expect.equal(last.code, "RATE_LIMITED")
		-- Lobby intents carry no authority: unknown keys and out-of-range values never parse.
		Expect.equal(Intents.parse("custom.settings", { maxPlayers = 17 }), nil)
		Expect.equal(Intents.parse("custom.settings", { maxPlayers = 0 / 0 }), nil)
		Expect.equal(Intents.parse("custom.settings", { duration = "forever" }), nil)
		Expect.equal(Intents.parse("custom.start", { hostUserId = 2 }), nil)
		Expect.equal(Intents.parse("custom.lobby", { code = code }), nil)
	end,

	["only the host changes settings or STARTs, and only in the lobby"] = function()
		local hub, clock = hubWith()
		local code = created(hub, 1)
		local match = matchServer(hub, clock, code)
		Expect.truthy(match.arrive(1).admit)
		-- Alone: START needs the mode's minimum (2 outside the private dev universe).
		Expect.equal(match.request(1, "custom.start", {}).code, "CUSTOM_NEED_PLAYERS")
		Expect.truthy(match.arrive(2).admit)
		local view = match.request(2, "custom.lobby", {})
		Expect.truthy(view.ok)
		Expect.falsy(view.data.isHost)
		Expect.equal(view.data.hostUserId, 1)
		Expect.equal(view.data.code, code)
		Expect.equal(match.request(2, "custom.start", {}).code, "CUSTOM_NOT_HOST")
		Expect.equal(
			match.request(2, "custom.settings", { maxPlayers = 8 }).code,
			"CUSTOM_NOT_HOST"
		)
		Expect.equal(
			match.request(1, "custom.settings", { maxPlayers = 2 }).ok,
			true,
			"a limit equal to the players here is fine"
		)
		match.arrive(3)
		Expect.falsy(match.state.present[3], "the limit is enforced at admission")
		Expect.truthy(match.request(1, "custom.settings", { maxPlayers = 8, duration = "long" }).ok)
		local lobby = match.state.custom :: CustomLobby.Lobby
		Expect.equal(lobby.settings.roundTime, 480)
		Expect.equal(match.state.entry.capacity, 8)
		-- The Hub-side record follows (joins check the new limit).
		local _, record = hub.ctx.stores.customs.get("c:" .. code)
		Expect.equal(record.entry.config.maxPlayers, 8)
		Expect.equal(record.entry.config.roundTime, 480)
		-- Every player hears about it, each with their own view.
		Expect.truthy(match.ctx.push.last(1, "customLobby").isHost)
		Expect.falsy(match.ctx.push.last(2, "customLobby").isHost)
		Expect.equal(match.ctx.push.last(2, "customLobby").maxPlayers, 8)

		Expect.truthy(match.request(1, "custom.start", {}).ok)
		Expect.equal(lobby.state, "started")
		Expect.equal(match.request(1, "custom.start", {}).code, "CUSTOM_STARTED")
		Expect.equal(
			match.request(1, "custom.settings", { duration = "short" }).code,
			"CUSTOM_STARTED"
		)
		-- Not a Custom server: the lobby intents answer nothing.
		local other = hubWith()
		other.join(9)
		Expect.equal(other.request(9, "custom.start", {}).code, "NOT_AVAILABLE_HERE")
	end,

	["a limit below the players already here is refused"] = function()
		local hub, clock = hubWith()
		local code = created(hub, 1)
		local match = matchServer(hub, clock, code)
		for id = 1, 3 do
			match.arrive(id)
		end
		Expect.equal(
			match.request(1, "custom.settings", { maxPlayers = 2 }).code,
			"CUSTOM_LIMIT_TOO_LOW"
		)
		Expect.equal(match.request(1, "custom.settings", {}).code, "REQUEST_INVALID")
	end,

	["the private dev universe may START alone (devMinPlayers); production may not"] = function()
		local live = LiveConfig.withEnvironment(
			LiveConfig.resolve(nil, { ["custom.allowDevMaps"] = true }, nil),
			{ name = "private-dev", matchMaps = { greybox_arena = true }, devMinPlayers = 1 }
		)
		local hub, clock = hubWith({ live = live })
		local code = created(hub, 1)
		local match = matchServer(hub, clock, code, live)
		match.arrive(1)
		Expect.truthy(match.request(1, "custom.start", {}).ok)
	end,

	["host leaving promotes the next player; an emptied lobby closes and retires its code"] = function()
		local hub, clock = hubWith()
		local code = created(hub, 1)
		local match = matchServer(hub, clock, code)
		for id = 1, 3 do
			match.arrive(id)
		end
		local lobby = match.state.custom :: CustomLobby.Lobby
		match.leave(1)
		Expect.equal(lobby.hostUserId, 2, "next by arrival order")
		Expect.truthy(match.ctx.push.last(2, "customLobby").isHost)
		local _, record = hub.ctx.stores.customs.get("c:" .. code)
		Expect.equal(record.entry.hostUserId, 2)
		-- The old host may create a Custom of their own again.
		local _, hostKey = hub.ctx.stores.customs.get("h:1")
		Expect.equal(hostKey, nil)
		Expect.truthy(match.request(2, "custom.start", {}).ok, "the new host starts it")
		-- Before the lock, dropping below the minimum reopens the lobby for the host.
		match.state.phase = "Loadout"
		match.leave(3)
		Expect.equal(lobby.state, "lobby")
		match.leave(2)
		Expect.equal(lobby.state, "closed")
		Expect.equal(match.arrive(4).reason, "notJoinable")
		PlatformRuntime.tick(match.server)
		hub.join(5)
		Expect.equal(hub.request(5, "custom.join", { code = code }).code, "CUSTOM_CLOSED")
	end,

	["a creator who never arrives hands the host seat on after the grace"] = function()
		local hub, clock = hubWith()
		local code = created(hub, 1)
		local match = matchServer(hub, clock, code)
		match.arrive(7)
		local lobby = match.state.custom :: CustomLobby.Lobby
		Expect.equal(lobby.hostUserId, 1, "the creator's trip may still be landing")
		Expect.equal(match.request(7, "custom.start", {}).code, "CUSTOM_NOT_HOST")
		clock.advance(CustomLobby.HOST_GRACE_SECONDS + 1)
		PlatformRuntime.tick(match.server)
		Expect.equal(lobby.hostUserId, 7)
		Expect.truthy(match.ctx.push.last(7, "customLobby").isHost)
		-- The creator arriving late joins as a player.
		match.arrive(1)
		Expect.equal(lobby.hostUserId, 7)
		Expect.truthy(match.request(7, "custom.start", {}).ok)
	end,

	["the lobby's own rules: limits, presets and the view carry no secrets"] = function()
		local lobby = CustomLobby.new({
			code = "7XQ4MP",
			modeId = KEEP,
			mapId = "greybox_arena",
			hostUserId = 1,
			maxPlayers = 4,
			roundTime = 240,
			minPlayers = 2,
			now = 0,
		})
		CustomLobby.join(lobby, 1, 0)
		Expect.equal(
			select(2, CustomLobby.applySettings(lobby, 1, { maxPlayers = 1 }, 0)),
			"invalidSettings"
		)
		Expect.equal(
			select(2, CustomLobby.applySettings(lobby, 1, { maxPlayers = 2.5 }, 0)),
			"invalidSettings"
		)
		Expect.equal(
			select(2, CustomLobby.applySettings(lobby, 1, { duration = "x" }, 0)),
			"invalidSettings"
		)
		Expect.truthy(CustomLobby.applySettings(lobby, 1, { duration = "short" }, 0))
		Expect.equal(lobby.settings.roundTime, 120)
		local view = CustomLobby.view(lobby, 1) :: any
		Expect.equal(view.duration, "short")
		Expect.equal(view.display, "7XQ 4MP")
		Expect.equal(view.accessCode, nil)
		Expect.falsy(view.canStart)
		-- Every preset stays inside the mode's Custom range.
		for _, preset in CustomGameConfig.DURATIONS do
			Expect.equal(CustomGameConfig.durationSeconds(preset.id, KEEP), preset.seconds)
		end
	end,

	["ANTI-FARM: a Custom grants nothing through any path"] = function()
		-- The policy is the one rule: no channel at all.
		for _, channel in ProgressionPolicy.CHANNELS do
			Expect.falsy(ProgressionPolicy.allowsMatch("Custom", channel), channel)
		end
		local result = MatchResult.freeze(Fixtures.result("Custom", {
			Fixtures.entry(1, { score = 120, possession = 120, grabs = 9, steals = 4 }),
			Fixtures.entry(2, { score = 5 }),
		}))
		-- 1. Settlement never even loads the profile: skipped before MatchSettlement, the
		--    post-match step (challenges, playtime, Mastery, milestones, boards) or a relay.
		local afterCalls = 0
		local settler = PlayerSettlement.new({
			now = function()
				return 1000
			end,
			isPresent = function()
				return true
			end,
			after = function()
				afterCalls += 1
			end,
			log = function() end,
		})
		local outcome = PlayerSettlement.settle(settler, { result = result, userId = 1 })
		Expect.equal(outcome.route, "skipped")
		Expect.equal(outcome.summary, nil)
		Expect.equal(afterCalls, 0)
		Expect.equal(PlayerSettlement.pendingCount(settler), 0, "nothing relayed")
		-- 2. Defence in depth: each downstream step grants nothing for a Custom on its own.
		local player = { level = 30, graduated = true }
		local grants = Eligibility.evaluate(result, result.entries[1], player)
		for key, value in grants :: any do
			if typeof(value) == "boolean" then
				Expect.falsy(value, key)
			end
		end
		local profile = ProfileSchema.default()
		local before = {
			level = profile.Progression.Level,
			xp = profile.Progression.XP,
			coins = profile.Wallet.Coins,
			placements = profile.Ranked.PlacementsPlayed,
			mmr = profile.Ranked.MMR,
		}
		local summary = MatchSettlement.settle(profile, result, 1, player, nil, 1000)
		Expect.equal(summary.rewards, nil)
		Expect.equal(profile.Progression.Level, before.level)
		Expect.equal(profile.Progression.XP, before.xp, "no account XP")
		Expect.equal(profile.Wallet.Coins, before.coins, "no Coins")
		Expect.equal(profile.Ranked.PlacementsPlayed, before.placements, "no placement progress")
		Expect.equal(profile.Ranked.MMR, before.mmr, "no hidden rating")
		Expect.equal(next(profile.Entitlements), nil, "no ledger key, no first-win key")
		Expect.deepEqual(ChallengeService.applyMatch(profile, 1, result, grants, 1000), {})
		Expect.equal(
			PlaytimeRewards.creditMatch(profile, result, result.entries[1], grants, 1000),
			0
		)
		local hub = hubWith()
		hub.join(1)
		local post = PostMatch.apply(hub.server, result, 1, grants, summary)
		Expect.deepEqual(post.challengesCompleted, {})
		Expect.equal(post.masteryLevel, nil, "no Mastery")
		Expect.equal(post.leaderboardWrites, 0)
		Expect.equal(post.playtimeSeconds, 0)
		-- Live economy scales and events never reach a Custom either.
		Expect.truthy(
			RewardModifiers.isNone(
				RewardModifiers.forMatch(hub.server.live, EventCatalog.EVENTS, "Custom", 0)
			)
		)
	end,

	["UI words: the code box keeps only code characters; the lobby view per viewer"] = function()
		Expect.equal(CustomView.sanitizeInput("7x q-4m p0o1"), "7XQ4MP")
		Expect.equal(CustomView.sanitizeInput("abcdefgh"), "ABCDEF")
		Expect.equal(CustomView.sanitizeInput("0O1IL"), "")
		Expect.falsy(CustomView.codeEntry("7XQ").ready)
		Expect.equal(CustomView.codeEntry("7XQ").hint, "3 more")
		Expect.equal(CustomView.codeEntry("7xq4mp").code, "7XQ4MP")
		-- Every code a screen can receive reads as plain words, never a code or backend term.
		for _, code in
			{
				"CUSTOM_CODE_INVALID",
				"CUSTOM_NOT_FOUND",
				"CUSTOM_FULL",
				"CUSTOM_NOT_HOST",
				"CUSTOM_STARTED",
				"CUSTOM_NEED_PLAYERS",
				"CUSTOM_LIMIT_TOO_LOW",
				"SERVICE_UNAVAILABLE",
				"NOPE",
			}
		do
			local text = CustomView.errorText(code)
			Expect.falsy(string.find(text, "_", 1, true), code)
			Expect.falsy(string.find(string.lower(text), "server", 1, true), code)
		end
		local lobby = CustomLobby.new({
			code = "7XQ4MP",
			modeId = KEEP,
			mapId = "greybox_arena",
			hostUserId = 1,
			maxPlayers = 8,
			roundTime = 240,
			minPlayers = 2,
			now = 0,
		})
		CustomLobby.join(lobby, 1, 0)
		local function names(userId: number): string
			return "P" .. userId
		end
		local function map(id: string): string
			return id
		end
		local host = CustomView.lobby(CustomLobby.view(lobby, 1), 1, names, map)
		Expect.truthy(host.editable)
		Expect.truthy(host.start.visible)
		Expect.falsy(host.start.enabled)
		Expect.equal(host.start.hint, "Needs 2 players to start")
		Expect.equal(host.code, "7XQ 4MP")
		Expect.equal(host.length, "Standard · 4:00")
		Expect.equal(host.count, "1 / 8 players")
		CustomLobby.join(lobby, 2, 0)
		local guest = CustomView.lobby(CustomLobby.view(lobby, 2), 2, names, map)
		Expect.falsy(guest.editable)
		Expect.falsy(guest.start.visible)
		Expect.equal(guest.status, "Waiting for P1 to start.")
		Expect.truthy(guest.roster[1].host)
		Expect.truthy(guest.roster[2].you)
		Expect.truthy(CustomView.lobby(CustomLobby.view(lobby, 1), 1, names, map).start.enabled)
		local options = CustomView.create({
			maps = { { id = "greybox_arena", name = "Greybox Arena" } },
			durations = { { id = "short", label = "Short", seconds = 120 } },
			minPlayers = 2,
			maxPlayers = 16,
		}, "greybox_arena", "short")
		Expect.truthy(options.open)
		Expect.truthy(options.maps[1].selected)
		Expect.equal(options.durations[1].label, "Short · 2:00")
		Expect.falsy(CustomView.create(nil, nil, nil).open)
	end,
}
