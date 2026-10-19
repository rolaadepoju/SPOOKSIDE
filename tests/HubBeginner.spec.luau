--!strict
-- The Hub state/action layer (query.hub, HubPortal) and the Beginner place runtime (arrival,
-- graduation after the match closes, next match, re-entry prevention).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Server = game:GetService("ServerScriptService").Server
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)

local LiveConfig = require(ReplicatedStorage.Shared.Flags.LiveConfig)
local PartyRegistry = require(ReplicatedStorage.Shared.Parties.PartyRegistry)
local BeginnerRuntime = require(Server.Platform.BeginnerRuntime)
local CasualStore = require(Server.Platform.CasualStore)
local HubPortal = require(Server.Platform.HubPortal)
local MatchDirectory = require(Server.Platform.MatchDirectory)
local PlatformRuntime = require(Server.Platform.PlatformRuntime)

local LIVE = LiveConfig.resolve(nil, { ["custom.allowDevMaps"] = true }, nil)

local function leaks(value: any, keys: { string }): string?
	if typeof(value) ~= "table" then
		return nil
	end
	for key, inner in value do
		if typeof(key) == "string" and table.find(keys, key) then
			return key
		end
		local found = leaks(inner, keys)
		if found then
			return found
		end
	end
	return nil
end

local function listMatch(ctx: any, matchId: string, players: number, phase: string)
	MatchDirectory.register(ctx, {
		matchId = matchId,
		matchType = "Casual",
		modeId = "keep_the_pumpkin",
		mapId = "greybox_arena",
		placeId = 103,
		accessCode = "ACCESS-" .. matchId,
		privateServerId = "ps-" .. matchId,
		capacity = 16,
		createdAt = ctx.clock.now(),
		closed = false,
	})
	CasualStore.heartbeat(ctx, {
		record = {
			matchId = matchId,
			matchType = "Casual",
			mode = "keep_the_pumpkin",
			map = "greybox_arena",
			phase = phase,
			players = players,
			capacity = 16,
			joinPolicy = "open",
			heartbeatAt = ctx.clock.now(),
		},
		liveEndsAt = ctx.clock.now() + 200,
	}, LIVE)
end

local function party(server: any, leader: number, members: { number })
	for _, member in members do
		local invitation =
			assert(PartyRegistry.invite(server.parties, leader, member, server.live, 1))
		assert(PartyRegistry.accept(server.parties, member, invitation.partyId, server.live, 1))
	end
end

local function level(profile: any, value: number, graduated: boolean?)
	profile.Progression.Level = value
	profile.Beginner.Graduated = graduated == true
end

return {
	["query.hub: not ready without a profile; Hub and the Yard answer, other roles do not"] = function()
		local hub = Fakes.platform()
		hub.ctx.players.join(1)
		Expect.equal(hub.request(1, "query.hub").code, "PROFILE_NOT_READY")
		-- THE YARD (Beginner role) is a same-server social space with the Hub's shell.
		local beginner = Fakes.platform({ role = "Beginner" })
		beginner.ctx.players.join(1)
		Expect.equal(beginner.request(1, "query.hub").code, "PROFILE_NOT_READY")
		beginner.join(2)
		local yard = beginner.request(2, "query.hub")
		Expect.truthy(yard.ok, tostring(yard.code))
		Expect.truthy(yard.data.yard, "the Yard variant")
		Expect.truthy(yard.data.yard.firstVisit, "no Yard round played yet: PLAY wakes")
		hub.join(3)
		Expect.equal(hub.request(3, "query.hub").data.yard, nil, "the Hub has no Yard variant")
		local match = Fakes.platform({ role = "Match" })
		match.join(4)
		Expect.equal(match.request(4, "query.hub").code, "NOT_AVAILABLE_HERE")
	end,

	["query.hub: every section, versioned, and nothing private"] = function()
		local hub = Fakes.platform()
		hub.join(1, function(p)
			level(p, 6, true)
			p.Wallet.Coins = 42
		end)
		local result = hub.request(1, "query.hub")
		Expect.truthy(result.ok)
		local state = result.data
		Expect.equal(state.version, 2)
		for _, section in
			{
				"profile",
				"arrival",
				"currentGame",
				"ranked",
				"customs",
				"locker",
				"shop",
				"rewards",
				"quests",
				"mastery",
				"settings",
				"actions",
			}
		do
			Expect.truthy(state[section] ~= nil, "missing section " .. section)
		end
		Expect.equal(state.profile.coins, 42)
		Expect.equal(state.arrival.graduation, "graduated")
		Expect.equal(
			leaks(state, { "MMR", "accessCode", "Entitlements", "privateServerId", "holdToken" }),
			nil
		)
		Expect.falsy(state.shop.open, "no products configured")
		Expect.truthy(
			state.rewards.group.configured,
			"RolaWorks is the default group (launch directive)"
		)
	end,

	["actions explain themselves: Ranked locked for a new player, party members cannot start"] = function()
		local hub = Fakes.platform()
		hub.join(1)
		hub.join(2)
		local actions = hub.request(1, "query.hub").data.actions
		Expect.equal(actions["ranked.queue"].code, "QUEUE_NOT_ELIGIBLE")
		Expect.truthy(actions["casual.join"].enabled)
		Expect.equal(actions["graduation.complete"].code, "GRADUATION_NOT_PENDING")
		party(hub.server, 1, { 2 })
		local member = hub.request(2, "query.hub").data.actions
		Expect.truthy(
			member["casual.join"].enabled,
			"PLAY is per player: parties do not travel into matches"
		)
		Fakes.rankedReady(hub.ctx.profiles.get(3) or hub.join(3))
		Expect.truthy(hub.request(3, "query.hub").data.actions["ranked.queue"].enabled)
	end,

	["the retired external portal still reads listings, but PLAY's Current Game is this Hub's own round"] = function()
		local hub = Fakes.platform()
		hub.join(1)
		HubPortal.refresh(hub.server, true)
		Expect.equal(HubPortal.view(hub.server, 1).kind, "newGame")
		listMatch(hub.ctx, "casual-lobby-1", 15, "Waiting")
		Expect.falsy(HubPortal.refresh(hub.server), "throttled: no extra store read")
		Expect.equal(HubPortal.view(hub.server, 1).kind, "newGame", "still the cached snapshot")
		HubPortal.refresh(hub.server, true)
		local solo = HubPortal.view(hub.server, 1)
		Expect.equal(solo.kind, "lobby")
		Expect.equal(solo.players, 15)
		Expect.equal(solo.capacity, 16)
		Expect.equal(HubPortal.view(hub.server, 2).kind, "newGame", "a pair no longer fits")
		-- An external Casual listing can never hijack public PLAY: the Hub shows its own round.
		local view = hub.request(1, "query.hub").data.currentGame
		Expect.equal(view.kind, nil)
		Expect.equal(view.matchId, "hub-round-1")
		Expect.equal(view.state, "social")
		Expect.equal(view.action, "play")
		Expect.equal(view.modeId, "keep_the_pumpkin")
	end,

	["Current Game portal: a store outage keeps the last snapshot and says so"] = function()
		local hub = Fakes.platform()
		listMatch(hub.ctx, "casual-live-1", 8, "Live")
		HubPortal.refresh(hub.server, true)
		Expect.equal(HubPortal.view(hub.server, 1).kind, "inProgress")
		hub.ctx.stores.casual.down = true
		HubPortal.refresh(hub.server, true)
		local view = HubPortal.view(hub.server, 1)
		Expect.equal(view.kind, "inProgress")
		Expect.truthy(view.stale)
	end,

	["graduation.complete: Hub only, Level 5+ only, once"] = function()
		local hub = Fakes.platform()
		hub.join(1, function(p)
			level(p, 3)
		end)
		Expect.equal(hub.request(1, "graduation.complete").code, "GRADUATION_NOT_PENDING")
		hub.join(2, function(p)
			level(p, 5)
		end)
		Expect.truthy(hub.request(2, "graduation.complete").ok)
		Expect.truthy(hub.ctx.profiles.get(2).Beginner.Graduated)
		Expect.equal(hub.ctx.analytics.count("beginner_graduated"), 1)
		Expect.equal(hub.request(2, "graduation.complete").code, "GRADUATION_NOT_PENDING")
		local beginner = Fakes.platform({ role = "Beginner" })
		beginner.join(3, function(p)
			level(p, 5)
		end)
		Expect.equal(beginner.request(3, "graduation.complete").code, "NOT_AVAILABLE_HERE")
	end,

	["Beginner: Level 5 mid-match is never moved; sent to graduation after the match closes"] = function()
		local beginner = Fakes.platform({ role = "Beginner" })
		beginner.join(1, function(p)
			level(p, 5)
		end)
		beginner.join(2, function(p)
			level(p, 3)
		end)
		for _, phase in { "Loadout", "Live", "Ending", "Podium", "Scoreboard", "Rewards" } do
			beginner.server.localPhase = phase
			Expect.deepEqual(BeginnerRuntime.tick(beginner.server), {}, phase)
		end
		Expect.equal(#beginner.ctx.teleport.calls, 0)
		beginner.server.localPhase = "Closed"
		Expect.deepEqual(BeginnerRuntime.tick(beginner.server), { 1 })
		local call = beginner.ctx.teleport.calls[1]
		Expect.equal(call.target.placeId, 102)
		Expect.deepEqual(call.userIds, { 1 })
		Expect.deepEqual(BeginnerRuntime.tick(beginner.server), {}, "no duplicate teleport")
		Expect.truthy(beginner.ctx.push.last(1, "graduation"))
	end,

	["Beginner: graduation waits in the lobby too when no match runs, and needs the Hub id"] = function()
		local beginner =
			Fakes.platform({ role = "Beginner", places = Fakes.places({ Beginner = 101 }) })
		beginner.join(1, function(p)
			level(p, 6)
		end)
		beginner.server.localPhase = nil
		Expect.deepEqual(BeginnerRuntime.tick(beginner.server), {}, "Hub not configured: inert")
		local configured = Fakes.platform({ role = "Beginner" })
		configured.join(1, function(p)
			level(p, 6)
		end)
		configured.server.localPhase = "Waiting"
		Expect.deepEqual(BeginnerRuntime.tick(configured.server), { 1 })
	end,

	["Beginner: higher levels arriving are re-routed at once; levels 1-4 stay"] = function()
		local beginner = Fakes.platform({ role = "Beginner" })
		beginner.join(7, function(p)
			level(p, 9, true)
		end)
		beginner.server.localPhase = "Live" -- even mid-match: they were never part of it
		local decision = PlatformRuntime.route(beginner.server, 7)
		Expect.equal(decision.action, "teleport")
		Expect.equal(beginner.ctx.teleport.calls[1].target.placeId, 102)
		beginner.join(8, function(p)
			level(p, 2)
		end)
		Expect.equal(PlatformRuntime.route(beginner.server, 8).action, "stay")
	end,

	["Hub arrival sends levels 1-4 to the Beginner place"] = function()
		local hub = Fakes.platform()
		hub.join(9, function(p)
			level(p, 2)
		end)
		local decision = PlatformRuntime.route(hub.server, 9)
		Expect.equal(decision.action, "teleport")
		Expect.equal(decision.purpose, "toBeginner")
		Expect.equal(hub.ctx.teleport.calls[1].target.placeId, 101)
	end,

	["beginner.next while the caller's profile is still loading answers PROFILE_NOT_READY"] = function()
		-- Found in Studio on a real loading profile: it answered NOT_AVAILABLE_HERE.
		local beginner = Fakes.platform({ role = "Beginner" })
		beginner.ctx.players.join(31) -- on the server, profile not loaded yet
		beginner.server.localPhase = "Closed"
		Expect.equal(beginner.request(31, "beginner.next").code, "PROFILE_NOT_READY")
		Expect.equal(#beginner.ctx.teleport.calls, 0, "nobody travels")
	end,

	["beginner.next: refused mid-match; the party's Beginner members travel together"] = function()
		local beginner = Fakes.platform({ role = "Beginner" })
		beginner.join(1, function(p)
			level(p, 2)
		end)
		beginner.join(2, function(p)
			level(p, 3)
		end)
		beginner.join(3, function(p)
			level(p, 6)
		end)
		party(beginner.server, 1, { 2, 3 })
		beginner.server.localPhase = "Live"
		Expect.equal(beginner.request(1, "beginner.next").code, "MATCH_IN_PROGRESS")
		beginner.server.localPhase = "Closed"
		Expect.equal(beginner.request(2, "beginner.next").code, "PARTY_NOT_LEADER")
		local result = beginner.request(1, "beginner.next")
		Expect.truthy(result.ok)
		Expect.equal(result.data.travellers, 2)
		local call = beginner.ctx.teleport.calls[1]
		Expect.equal(call.target.placeId, 101)
		Expect.deepEqual(call.userIds, { 1, 2 }, "the Level 6 member is left for the Hub")
		local hub = Fakes.platform()
		hub.join(4)
		Expect.equal(hub.request(4, "beginner.next").code, "NOT_AVAILABLE_HERE")
	end,

	["query.beginner: tutorial first, then play, then graduate"] = function()
		local beginner = Fakes.platform({ role = "Beginner" })
		beginner.join(1, function(p)
			level(p, 1)
		end)
		local view = beginner.request(1, "query.beginner").data
		Expect.equal(view.next, "tutorial")
		Expect.equal(view.tutorial.stage, "intro")
		Expect.equal(view.levelsToGo, 4)
		beginner.ctx.profiles.get(1).Tutorial.Completed = true
		Expect.equal(beginner.request(1, "query.beginner").data.next, "play")
		beginner.server.localPhase = "Live"
		Expect.equal(beginner.request(1, "query.beginner").data.next, "wait")
		level(beginner.ctx.profiles.get(1), 5)
		beginner.server.localPhase = "Closed"
		Expect.equal(beginner.request(1, "query.beginner").data.next, "graduate")
	end,
}
