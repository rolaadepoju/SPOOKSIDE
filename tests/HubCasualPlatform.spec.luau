--!strict
-- Public Casual through the platform gateway on a Hub (docs/architecture/HUB_HOSTED_CASUAL.md):
-- PLAY, Play Next and Return to Hub go to THIS server's Casual host and never reach the
-- TeleportCoordinator, a server reservation or the external Casual listings. Ranked and Customs
-- still travel to a fresh reserved Match server.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Server = game:GetService("ServerScriptService").Server
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)

local LiveConfig = require(ReplicatedStorage.Shared.Flags.LiveConfig)
local CasualStore = require(Server.Platform.CasualStore)
local MatchDirectory = require(Server.Platform.MatchDirectory)
local PlatformRuntime = require(Server.Platform.PlatformRuntime)

local LIVE = LiveConfig.resolve(nil, { ["custom.allowDevMaps"] = true }, nil)

-- No travel of any kind happened on this server.
local function noTravel(hub: any, label: string)
	Expect.equal(#hub.ctx.teleport.calls, 0, label .. ": no teleport")
	Expect.equal(hub.ctx.reservations.count, 0, label .. ": no reserved server")
	Expect.equal(hub.ctx.stores.casual.calls, 0, label .. ": no external Casual discovery")
end

-- A dedicated Casual match listed in the shared store, as another server would have made it.
local function externalListing(ctx: any)
	MatchDirectory.register(ctx, {
		matchId = "casual-elsewhere-1",
		matchType = "Casual",
		modeId = "keep_the_pumpkin",
		mapId = "greybox_arena",
		placeId = 103,
		accessCode = "ACCESS-elsewhere",
		privateServerId = "ps-elsewhere",
		capacity = 16,
		createdAt = ctx.clock.now(),
		closed = false,
	})
	CasualStore.heartbeat(ctx, {
		record = {
			matchId = "casual-elsewhere-1",
			matchType = "Casual",
			mode = "keep_the_pumpkin",
			map = "greybox_arena",
			phase = "Waiting",
			players = 2,
			capacity = 16,
			joinPolicy = "open",
			heartbeatAt = ctx.clock.now(),
		},
		liveEndsAt = ctx.clock.now() + 200,
	}, LIVE)
end

return {
	["PLAY joins this Hub server's round: no teleport, no reservation, no discovery"] = function()
		local hub = Fakes.platform()
		hub.join(1)
		local played = hub.request(1, "casual.join", {})
		Expect.truthy(played.ok, tostring(played.code))
		Expect.equal(played.data.state, "queued")
		Expect.equal(hub.server.casualHost.moves[1].kind, "enroll")
		noTravel(hub, "PLAY")
	end,

	["PLAY during the loadout opens it on the same server"] = function()
		local hub = Fakes.platform()
		hub.server.casualHost.round.phase = "Loadout"
		hub.join(1)
		Expect.equal(hub.request(1, "casual.join", {}).data.state, "loadout")
		noTravel(hub, "loadout")
	end,

	["PLAY past the cut-off queues the next round with a reason, still without travel"] = function()
		local hub = Fakes.platform()
		local round = hub.server.casualHost.round
		round.phase = "Live"
		round.liveLeft = 20
		hub.join(1)
		local played = hub.request(1, "casual.join", {})
		Expect.truthy(played.ok, "never a silent failure")
		Expect.equal(played.data.state, "queued")
		Expect.equal(played.data.reason, "ROUND_CLOSING")
		noTravel(hub, "closing")
	end,

	["Play Next and Return to Hub stay on the same server"] = function()
		local hub = Fakes.platform()
		local host = hub.server.casualHost
		host.round.phase = "Loadout"
		hub.join(1)
		hub.join(2)
		hub.request(1, "casual.join", {})
		hub.request(2, "casual.join", {})
		host.round.phase = "Live"
		local HubCasualSession = require(Server.Platform.HubCasualSession)
		HubCasualSession.update(host.session, host.round, 0)
		host.round.phase = "Closed"
		HubCasualSession.update(host.session, host.round, 1)
		local nextGame = hub.request(1, "casual.playAgain", {})
		Expect.truthy(nextGame.ok, tostring(nextGame.code))
		Expect.equal(nextGame.data.state, "queued")
		local back = hub.request(2, "hub.return", {})
		Expect.truthy(back.ok, tostring(back.code))
		Expect.equal(back.data.state, "social")
		noTravel(hub, "Play Next / Return")
	end,

	["a Hub without a running Casual host refuses PLAY with a code and never travels"] = function()
		local hub = Fakes.platform({ casualHost = false })
		hub.join(1)
		Expect.equal(hub.request(1, "casual.join", {}).code, "QUEUE_MODE_UNAVAILABLE")
		Expect.equal(hub.request(1, "casual.playAgain", {}).code, "QUEUE_MODE_UNAVAILABLE")
		local view = hub.request(1, "query.hub").data
		Expect.equal(view.currentGame.action, "unavailable")
		Expect.equal(view.actions["casual.join"].code, "QUEUE_MODE_UNAVAILABLE")
		noTravel(hub, "no host")
	end,

	["an external Casual listing can never hijack public PLAY"] = function()
		local hub = Fakes.platform()
		externalListing(hub.ctx)
		hub.ctx.stores.casual.calls = 0
		hub.join(1)
		Expect.truthy(hub.request(1, "casual.join", {}).ok)
		PlatformRuntime.tick(hub.server) -- the Hub no longer refreshes external listings
		local view = hub.request(1, "query.hub").data.currentGame
		Expect.equal(view.matchId, "hub-round-1")
		noTravel(hub, "external listing")
	end,

	["query.hub shows this Hub server's round, semantically, per player"] = function()
		local hub = Fakes.platform()
		hub.join(1)
		hub.join(2)
		hub.request(1, "casual.join", {})
		local mine = hub.request(1, "query.hub").data
		local theirs = hub.request(2, "query.hub").data
		Expect.equal(mine.currentGame.state, "queued")
		Expect.equal(mine.currentGame.action, "youreIn")
		Expect.equal(theirs.currentGame.state, "social")
		Expect.equal(theirs.currentGame.action, "play")
		Expect.truthy(theirs.actions["casual.join"].enabled)
		Expect.equal(theirs.currentGame.modeId, "keep_the_pumpkin")
		Expect.equal(theirs.currentGame.mapId, "crooked_suburb")
	end,

	["Customs still create a fresh reserved Match server"] = function()
		local hub = Fakes.platform()
		hub.join(1)
		local created = hub.request(1, "custom.create", {
			config = { modeId = "keep_the_pumpkin", mapId = "greybox_arena", maxPlayers = 4 },
		})
		Expect.truthy(created.ok, tostring(created.code))
		Expect.equal(hub.ctx.reservations.count, 1, "a dedicated server")
		hub.join(2)
		Expect.truthy(hub.request(2, "custom.join", { code = created.data.code }).ok)
		local call = hub.ctx.teleport.calls[#hub.ctx.teleport.calls]
		Expect.equal(call.target.placeId, 103, "the Match place")
		Expect.truthy(call.target.accessCode)
	end,

	["Ranked still forms on a fresh reserved Match server"] = function()
		local clock = Fakes.clock()
		local shared =
			{ clock = clock, stores = Fakes.stores(clock), reservations = Fakes.reservations() }
		local function hubServer(jobId: string)
			return Fakes.platform({
				clock = clock,
				stores = shared.stores,
				reservations = shared.reservations,
				jobId = jobId,
				idPrefix = jobId .. "-",
			})
		end
		local a, b = hubServer("hub-a"), hubServer("hub-b")
		for id = 1, 16 do
			local hub = if id <= 8 then a else b
			hub.join(id, Fakes.rankedReady)
			assert(hub.request(id, "ranked.queue", { modeId = "keep_the_pumpkin" }).ok, "queue")
		end
		PlatformRuntime.tick(a.server)
		PlatformRuntime.tick(b.server)
		Expect.truthy(shared.reservations.count >= 1, "Ranked reserves its own server")
		local travelled = #a.ctx.teleport.calls + #b.ctx.teleport.calls
		Expect.truthy(travelled >= 1, "and the players travel to it")
		for _, hub in { a, b } do
			for _, call in hub.ctx.teleport.calls do
				Expect.equal(call.target.placeId, 103)
				Expect.equal(call.data.purpose, "ranked")
			end
		end
	end,
}
