--!strict
-- One server's platform state: the injected ports, the live config, the teleport coordinator,
-- this server's parties, rate limits, membership cache and (on Match servers) the admission
-- state. Built once per server by the Roblox bootstrap (Roblox/PlatformBootstrap) or by specs
-- with fakes. Engine-free.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local BattlePass = require(Shared.Seasons.BattlePass)
local CasualMatchRegistry = require(Shared.Matchmaking.CasualMatchRegistry)
local CosmeticCatalog = require(Shared.Catalog.CosmeticCatalog)
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local Milestones = require(Shared.Meta.Milestones)
local LiveConfig = require(Shared.Flags.LiveConfig)
local FirstNight = require(ReplicatedStorage.Shared.Meta.FirstNight)
local PassCatalog = require(ReplicatedStorage.Shared.Seasons.PassCatalog)
local PartyRegistry = require(Shared.Parties.PartyRegistry)
local PromoRewards = require(Shared.Entitlements.PromoRewards)
local SeasonCatalog = require(Shared.Seasons.SeasonCatalog)
local ReportPolicy = require(Shared.Moderation.ReportPolicy)
local BadgeAwarder = require(script.Parent.BadgeAwarder)
local FeedbackPolicy = require(script.Parent.FeedbackPolicy)
local GamePassService = require(script.Parent.GamePassService)
local CasualStore = require(script.Parent.CasualStore)
local MatchAdmission = require(script.Parent.MatchAdmission)
local MembershipService = require(script.Parent.MembershipService)
local PageCache = require(script.Parent.PageCache)
local Ports = require(script.Parent.Ports)
local PurchaseEntitlements = require(script.Parent.PurchaseEntitlements)
local RankedStore = require(script.Parent.RankedStore)
local RateLimiter = require(script.Parent.RateLimiter)
local TeleportCoordinator = require(script.Parent.TeleportCoordinator)

-- Content and commerce facts configured per experience (empty/nil until real data exists).
export type Environment = {
	seasonId: string?, -- current Ranked season id
	currentPass: BattlePass.Pass?,
	-- The configured pass (live config battlePass.passId) and whether premium prompts may open now
	-- (inside the window, before sales close). Set by refreshPass.
	passDef: PassCatalog.Definition?,
	passWindow: PassCatalog.Window?,
	passSalesOpen: boolean?,
	-- DEV ONLY QA window for the launch pass on THIS server (Platform/DevPassWindow, set only by
	-- `/spk test-pass`, which refuses outside Studio and the private-dev environment). In memory,
	-- never written anywhere; while set it wins over live config in refreshPass.
	devPassWindow: PassCatalog.Window?,
	campaigns: { PromoRewards.Campaign },
	products: { [number]: PurchaseEntitlements.Product },
	cosmetics: CosmeticCatalog.Catalog,
	milestones: { Milestones.Milestone },
	isCosmetic: (id: string) -> boolean,
}

export type CasualHost = Ports.CasualHost
export type BeginnerYard = Ports.BeginnerYard
export type CustomRounds = Ports.CustomRounds

export type Server = {
	ctx: Ports.Context,
	role: string, -- this place's role: Router | Beginner | Hub | Match | Tutorial
	live: LiveConfig.Config,
	env: Environment,
	limiter: RateLimiter.Limiter,
	coordinator: TeleportCoordinator.Coordinator,
	membership: MembershipService.Service,
	passes: GamePassService.Service, -- Game Pass ownership: server-verified, cached per session
	badges: BadgeAwarder.Awarder, -- Roblox badges: server-decided, retried until confirmed
	parties: PartyRegistry.Registry,
	queued: { [number]: { modeId: string, since: number, refreshedAt: number } }, -- Ranked leaders here
	match: MatchAdmission.State?, -- Match servers only
	-- Match servers: why the match was declined before the server knew its entry (a late identity
	-- is declined at once), and arrivals refused here, re-sent home each tick until they leave.
	declined: string?,
	refused: { [number]: string }, -- userId → the refusal code sent home with them
	reports: ReportPolicy.Ledger,
	feedback: FeedbackPolicy.Ledger, -- per-player cooldown and session cap
	passPendingSaves: { [number]: boolean }?, -- retry an expiry archive's failed durable commit
	pages: PageCache.Cache, -- leaderboard pages
	beats: { signature: string, listingAt: number, directoryAt: number }, -- Match heartbeat throttle
	-- Hub: the cached Casual listings of the retired external Current Game portal (HubPortal).
	-- Public Casual runs on the Hub itself now (`casualHost`); nothing refreshes these on a Hub.
	portal: { listings: { CasualMatchRegistry.Listing }, refreshedAt: number, ok: boolean },
	-- Hub: this server's own public Casual rotation, set once the host is running (nil until
	-- then, or when the Hub cannot host Casual: PLAY then answers QUEUE_MODE_UNAVAILABLE).
	casualHost: Ports.CasualHost?,
	-- Beginner: the phase of the match running on this server (observed from the match service's
	-- published state; nil when no match runs). Graduation waits for it to close.
	localPhase: string?,
	-- Beginner: the Yard's graduation beat, set once the Yard is built (nil: hand off at once).
	beginnerYard: Ports.BeginnerYard?,
	-- Match (Custom): carries a host's mode/map change out on the match runtime (nil elsewhere, and
	-- until the runtime mounts: such a change then answers SERVICE_UNAVAILABLE).
	customRounds: Ports.CustomRounds?,
	-- Per-player staging stage last pushed (StagingPublisher) and, on Match servers, when the
	-- match closed (post-match hand-off timer).
	staging: {
		players: { [number]: { signature: string, arrivedAt: number, afterLock: boolean } },
		closedAt: number?,
	},
	random: { NextInteger: (any, number, number) -> number },
	-- Tutorial servers: each present player's First Knock session (Tutorial/TutorialSessions owns
	-- the shape; kept loose here so the platform core does not depend on the tutorial).
	tutorial: { sessions: { [number]: any } },
}

local PlatformServer = {}

-- `now` (server wall time): the Ranked season running then (Seasons/SeasonCatalog), so Ranked
-- matches are queued and settled under it. Without `now` there is no season (specs).
function PlatformServer.defaultEnvironment(now: number?): Environment
	return {
		seasonId = if now then SeasonCatalog.rankedSeasonAt(SeasonCatalog.SEASONS, now) else nil,
		currentPass = nil,
		campaigns = {},
		products = {},
		cosmetics = CosmeticCatalog.DEFAULT,
		milestones = Milestones.DEFAULT,
		-- A purchasable cosmetic id: the reward catalog's, or a launch catalog item (premium Robux
		-- cosmetics are LaunchCatalog items; both own into Inventory.Cosmetics).
		isCosmetic = function(id: string)
			return CosmeticCatalog.get(CosmeticCatalog.DEFAULT, id) ~= nil
				or LaunchCatalog.get(LaunchCatalog.DEFAULT, id) ~= nil
		end,
	}
end

function PlatformServer.new(
	ctx: Ports.Context,
	role: string,
	live: LiveConfig.Config,
	env: Environment?,
	random: { NextInteger: (any, number, number) -> number }
): Server
	local server: Server = {
		ctx = ctx,
		role = role,
		live = live,
		env = env or PlatformServer.defaultEnvironment(ctx.clock.now()),
		limiter = RateLimiter.new(),
		coordinator = TeleportCoordinator.new(ctx),
		membership = MembershipService.new(ctx),
		passes = GamePassService.new(ctx.gamePasses, nil, ctx.clock.now),
		badges = BadgeAwarder.new(ctx.badges, ctx.profiles, ctx.analytics, ctx.clock.now),
		parties = PartyRegistry.new(ctx.jobId),
		queued = {},
		match = nil,
		reports = ReportPolicy.newLedger(),
		feedback = FeedbackPolicy.newLedger(),
		pages = PageCache.new(30, 200),
		beats = { signature = "", listingAt = -math.huge, directoryAt = -math.huge },
		portal = { listings = {}, refreshedAt = -math.huge, ok = true },
		casualHost = nil,
		localPhase = nil,
		beginnerYard = nil,
		customRounds = nil,
		staging = { players = {}, closedAt = nil },
		declined = nil,
		refused = {},
		random = random,
		tutorial = { sessions = {} },
	}
	-- Cleanup when a teleport gives up (TeleportPolicy).
	local coordinator = server.coordinator
	local function releaseSeats(pending: TeleportCoordinator.Pending)
		local request = pending.request
		if request.matchId and request.holdToken and request.purpose == "casual" then
			CasualStore.releaseHold(ctx, request.matchId, request.holdToken, server.live)
		end
	end
	TeleportCoordinator.onGiveUp(coordinator, "casual", function(pending, userId)
		server.staging.players[userId] = nil
		releaseSeats(pending)
		ctx.push.send(userId, "teleportFailed", { code = "TELEPORT_FAILED" })
	end)
	TeleportCoordinator.onGiveUp(coordinator, "custom", function(_pending, userId)
		server.staging.players[userId] = nil
		ctx.push.send(userId, "teleportFailed", { code = "TELEPORT_FAILED" })
	end)
	TeleportCoordinator.onGiveUp(coordinator, "ranked", function(pending, userId)
		server.staging.players[userId] = nil
		if pending.request.matchId then
			RankedStore.markTeleportFailed(ctx, pending.request.matchId, userId)
		end
		RankedStore.releasePlayer(ctx, userId)
		server.queued[userId] = nil
		-- The ticket is spent (the lobby went on without them, excused: no result, no penalty).
		-- The player is told and is free to queue again at once.
		ctx.push.send(userId, "queue", { state = "idle", reason = "teleportFailed" })
		ctx.push.send(userId, "teleportFailed", { code = "TELEPORT_FAILED" })
	end)
	for _, purpose in { "reconnect", "toHub", "graduation", "results", "toBeginner", "toTutorial" } do
		TeleportCoordinator.onGiveUp(coordinator, purpose :: any, function(_pending, userId)
			server.staging.players[userId] = nil
			ctx.push.send(userId, "teleportFailed", { code = "TELEPORT_FAILED" })
		end)
	end
	FirstNight.configureLaunch(live.settings.firstNight.launchAt)
	PlatformServer.refreshPass(server)
	return server
end

-- Swaps in newly loaded live config (the loader runs periodically).
function PlatformServer.setLive(server: Server, live: LiveConfig.Config)
	server.live = live
	FirstNight.configureLaunch(live.settings.firstNight.launchAt)
	PlatformServer.refreshPass(server)
end

-- The running pass from the owner's window (live config). Without a window nothing changes (no
-- pass runs in production; specs may install one directly).
function PlatformServer.refreshPass(server: Server)
	local settings = server.live.settings.battlePass
	local override = server.env.devPassWindow
	if override then
		-- DEV QA window (Platform/DevPassWindow): wins over live config until it is closed, so a
		-- config refresh never drops or half-keeps it. Premium prompts stay closed (the QA path
		-- grants premium through /spk test-pass-premium, never a purchase).
		local now = server.ctx.clock.now()
		server.env.passDef = PassCatalog.MIDNIGHT_MAIL
		server.env.passWindow = override
		server.env.currentPass = if PassCatalog.running(override, now)
			then PassCatalog.build(PassCatalog.MIDNIGHT_MAIL, nil, override)
			else nil
		server.env.passSalesOpen = false
		return
	end
	local def = PassCatalog.get(settings.passId)
	local window = PassCatalog.window(settings.startsAt, settings.endsAt)
	if not def or not window then
		server.env.passWindow = nil
		-- Preserve an explicitly injected unscheduled pass in engine-free harnesses. Every
		-- shipped active pass is windowed and must stop when its configuration is removed.
		if server.env.currentPass and server.env.currentPass.endsAt then
			server.env.currentPass = nil
		end
		server.env.passSalesOpen = false
		return
	end
	local now = server.ctx.clock.now()
	server.env.passDef = def
	server.env.passWindow = window
	server.env.currentPass = if PassCatalog.running(window, now)
		then PassCatalog.build(def, nil, window)
		else nil
	server.env.passSalesOpen = PassCatalog.salesOpen(window, now, settings.closeSalesSeconds)
end

return table.freeze(PlatformServer)
