--!strict
-- Boots the platform layer (routing, matchmaking, parties, Customs, reconnect, rewards, remotes)
-- on Router, Tutorial, Beginner, Hub and Match places. INERT until `Platform/Roblox/PlaceConfig` lists this
-- place's id: no remotes, no MemoryStore traffic and no receipt handler on unconfigured places
-- (Studio test places, the greybox and character harnesses).
--
-- Profiles come from the persistence layer through Platform/Roblox/ProfileBridge; until it is
-- provided, profile-dependent requests answer PROFILE_NOT_READY.
--
-- NOT verified in Studio from the cloud session; see docs/testing/PLATFORM_STUDIO_VERIFICATION.md.

local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

local Platform = ServerScriptService.Server.Platform
local AnalyticsService = require(ServerScriptService.Server.Analytics.AnalyticsService)
local DevStoreSwitch = require(Platform.DevStoreSwitch)
local GamePassService = require(Platform.GamePassService)
local LiveConfigLoader = require(Platform.LiveConfigLoader)
local PassHandlers = require(Platform.Handlers.PassHandlers)
local FeatureFlags = require(game:GetService("ReplicatedStorage").Shared.Flags.FeatureFlags)
local LiveConfig = require(game:GetService("ReplicatedStorage").Shared.Flags.LiveConfig)
local MatchAdmission = require(Platform.MatchAdmission)
local MembershipService = require(Platform.MembershipService)
local PlaceConfig = require(Platform.Roblox.PlaceConfig)
local PlaceDirectory = require(Platform.PlaceDirectory)
local Ports = require(Platform.Ports)
local PlatformRemotes = require(Platform.Roblox.PlatformRemotes)
local PlatformRuntime = require(Platform.PlatformRuntime)
local PlatformServer = require(Platform.PlatformServer)
local PostMatch = require(Platform.PostMatch)
local ProfileBridge = require(Platform.Roblox.ProfileBridge)
local ReceiptRouter = require(Platform.ReceiptRouter)
local RemoteGateway = require(Platform.RemoteGateway)
local RobloxLeaderboards = require(Platform.Roblox.RobloxLeaderboards)
local RobloxServices = require(Platform.Roblox.RobloxServices)
local RobloxFeedback = require(Platform.Roblox.RobloxFeedback)
local PromoCampaigns = require(Platform.PromoCampaigns)
local RobloxStores = require(Platform.Roblox.RobloxStores)
local StagingPublisher = require(Platform.StagingPublisher)

export type ReceiptRuntime = {
	ctx: Ports.Context,
	server: PlatformServer.Server,
	launchProducts: { [number]: any },
}

local PlatformSystem = {}

PlatformSystem.TICK_SECONDS = 2
PlatformSystem.CONFIG_RELOAD_SECONDS = 60

local running: PlatformServer.Server? = nil
local placeRole: string? = nil
local gateway: RemoteGateway.Gateway? = nil
-- This universe's PlaceConfig environment (nil: Studio's unpublished places, other universes).
local environment: PlaceDirectory.Environment? = nil
local roles: { [string]: any } = PlaceDirectory.rolesFor({}, 0)

-- A player the Match server admitted (MatchAdmission.arrive said yes). The match service rosters
-- only these on a platform Match server, so a refused joiner never reaches gameplay or results.
export type AdmissionListener = (userId: number, admission: MatchAdmission.Admission) -> ()
local admissionListeners: { AdmissionListener } = {}

-- Every arrival decision on a Router, Tutorial, Beginner or Hub server (after the profile loaded).
-- The First Knock (Tutorial/FirstKnockService) starts a session when a Tutorial server keeps a
-- player who still needs it.
export type ArrivalListener = (userId: number, decision: any) -> ()
local arrivalListeners: { ArrivalListener } = {}

-- The running server state (nil when inert). The match service sets `match.phase` through it.
function PlatformSystem.server(): PlatformServer.Server?
	return running
end

-- Hub: this server's own public Casual rotation (Casual/HubCasualHost), handed to the platform
-- whenever both exist, so PLAY, Play Next and Return to Hub reach it (Handlers/MatchHandlers).
local casualHost: PlatformServer.CasualHost? = nil

function PlatformSystem.setCasualHost(host: PlatformServer.CasualHost)
	casualHost = host
	local server = running
	if server then
		server.casualHost = host
	end
end

-- Beginner: the Yard's graduation beat (Beginner/YardService), handed to the platform whenever
-- both exist, so BeginnerRuntime.tick waits for each graduate's gate beat before the hand-off.
local beginnerYard: PlatformServer.BeginnerYard? = nil

function PlatformSystem.setBeginnerYard(yard: PlatformServer.BeginnerYard)
	beginnerYard = yard
	local server = running
	if server then
		server.beginnerYard = yard
	end
end

-- Match (Custom): the runtime side of a host's mode/map change (Match/CustomRounds), handed to the
-- platform whenever both exist.
local customRounds: PlatformServer.CustomRounds? = nil

function PlatformSystem.setCustomRounds(rounds: PlatformServer.CustomRounds)
	customRounds = rounds
	local server = running
	if server then
		server.customRounds = rounds
	end
end

PlatformSystem.IDENTIFY_ATTEMPTS = 6 -- TUNABLE: directory reads before a Match server gives up
PlatformSystem.IDENTIFY_BACKOFF = 3 -- seconds between them (about 15 s in all)

local identifying = false
local pendingDecline: string? = nil

-- True while a Match server is still reading its directory entry (arrivals wait for it).
function PlatformSystem.identifying(): boolean
	return identifying
end

-- Review P0-2: this Match server cannot run its reserved match. Closes the listing and the
-- directory entry, refuses arrivals and sends everyone back to the Hub (PlatformRuntime.declineMatch).
-- Idempotent; safe before the platform started (applied when it does).
function PlatformSystem.declineMatch(reason: string)
	local server = running
	if not server then
		pendingDecline = pendingDecline or reason
		return
	end
	if PlatformRuntime.declineMatch(server, reason) then
		warn("[Platform] Match server declined its match: " .. reason)
	end
end

-- This place's role from PlaceConfig (nil = inert). Known after init, before any start().
function PlatformSystem.role(): string?
	return placeRole
end

-- This universe's PlaceConfig environment (nil = none: Studio's unpublished places, harnesses).
function PlatformSystem.environment(): PlaceDirectory.Environment?
	return environment
end

-- Sends one intent through this server's gateway exactly as a client request would arrive (every
-- gate applies). For the dev-only harness (Systems/DevInspectorSystem); nil while inert.
function PlatformSystem.request(userId: number, intent: string, payload: { [string]: any }?): any
	local current = gateway
	if not current then
		return nil
	end
	return RemoteGateway.handle(current, userId, intent, payload or {})
end

-- What the post-match step (Platform/PostMatch) runs with on this server: the platform's ports
-- once it runs; on inert places (Studio, test places) local profile progression and analytics
-- with no leaderboard writes; nil while a configured platform is still starting (callers wait).
function PlatformSystem.postMatchDeps(): PostMatch.Deps?
	local server = running
	if server then
		return PostMatch.deps(server)
	end
	if placeRole == nil then
		return PostMatch.localDeps(
			ProfileBridge.port(),
			AnalyticsService.sink(),
			RobloxServices.clock()
		)
	end
	return nil
end

function PlatformSystem.onAdmitted(listener: AdmissionListener)
	table.insert(admissionListeners, listener)
end

function PlatformSystem.onArrival(listener: ArrivalListener)
	table.insert(arrivalListeners, listener)
end

function PlatformSystem.init()
	environment = PlaceDirectory.environmentFor(PlaceConfig, game.GameId)
	roles = PlaceDirectory.rolesFor(PlaceConfig, game.GameId)
	local diagnosis = PlaceDirectory.diagnose(roles, game.PlaceId)
	placeRole = diagnosis.role
	-- The role is not a secret: clients read it to pick their screens (Hub HUD vs match screens).
	game:GetService("ReplicatedStorage"):SetAttribute("PlaceRole", placeRole or "")
	if placeRole == "Router" then
		-- A Router only routes: nobody gets a character in its empty world while they wait.
		game:GetService("Players").CharacterAutoLoads = false
	end
	if environment then
		-- Not a secret: the dev gates (Flags/DevTestGate) read the environment name from here.
		game:GetService("ReplicatedStorage"):SetAttribute("SS_Environment", environment.name)
		print(
			string.format("[Platform] environment %s (universe %d)", environment.name, game.GameId)
		)
		-- Dev universe only: event names in the F9 server log (analytics is not delivered yet).
		AnalyticsService.setLogNames(environment.name == "private-dev")
	end
	if #diagnosis.problems > 0 then
		warn("[Platform] " .. diagnosis.summary)
	else
		print("[Platform] " .. diagnosis.summary)
	end
end

-- Teleport data hints (clients can read and forge teleport data, so these only ever ask the
-- server to re-check something): the party to rebuild, and Casual Play Again's auto-join.
local function joinHints(player: Player): (string?, boolean)
	local ok, data = pcall(function()
		return player:GetJoinData().TeleportData
	end)
	if not ok or typeof(data) ~= "table" then
		return nil, false
	end
	local partyId = if typeof(data.partyId) == "string" then data.partyId else nil
	return partyId, data.autoJoin == true and data.purpose == "results"
end

-- Studio only: Workspace attribute DevStorePreview = true (set before Play) opens the Curiosity
-- Shop PROTOTYPE (flag storePreview, docs/architecture/STORE_PROTOTYPE.md) without touching the
-- live config document. A live server never reads it. The shop is read-only either way.
--
-- DEV STORE (Platform/DevStoreSwitch, docs/architecture/LAUNCH_STORE.md): Workspace attribute
-- DevStoreEnable = true, or the private-dev environment's `devStore = true`, also turns on
-- launchStore and launchReceipts. It only works in the private dev universe (or Studio with no
-- environment); in any other environment it is ignored.
local function devStoreRequest(): DevStoreSwitch.Request
	return {
		isStudio = game:GetService("RunService"):IsStudio(),
		environmentName = if environment then environment.name else nil,
		environmentDevStore = if environment then environment.devStore == true else nil,
		attribute = workspace:GetAttribute(DevStoreSwitch.ATTRIBUTE) == true,
	}
end

local function withStudioFlags(config: LiveConfig.Config): LiveConfig.Config
	local isStudio = game:GetService("RunService"):IsStudio()
	local result = DevStoreSwitch.apply(config, devStoreRequest())
	if not isStudio or workspace:GetAttribute("DevStorePreview") ~= true then
		return result
	end
	local flags: { [string]: any } = table.clone(result.flags)
	flags.storePreview = true
	local out = table.clone(result)
	out.flags = FeatureFlags.resolve(flags)
	return table.freeze(out)
end

function PlatformSystem.start()
	local places = RobloxServices.places(roles)
	local role = placeRole
	if not role then
		return -- inert; init logged why
	end
	-- ProcessReceipt is bound as EARLY as possible: where the dev store switch is on (private dev,
	-- Studio) the callback is installed BEFORE the live config read below (which yields), so a
	-- receipt can never arrive at an unbound callback. Until the platform finishes starting it
	-- answers NotProcessedYet ("platformStarting"); Roblox re-delivers on the player's next join
	-- or the next receipt delivery. Everywhere else it binds after the flags are known (below).
	local receiptRuntime: ReceiptRuntime? = nil
	local receiptsBound = false
	local function bindReceipts(early: boolean, launchPackCount: number)
		receiptsBound = true
		print(
			string.format(
				"[Platform] ProcessReceipt bound (%d Coin packs%s)",
				launchPackCount,
				if early then ", early: platform still starting" else ""
			)
		)
		game:GetService("MarketplaceService").ProcessReceipt = function(receipt: any)
			local runtime = receiptRuntime
			if not runtime then
				warn("[Platform] receipt arrived before the platform started: NotProcessedYet")
				return Enum.ProductPurchaseDecision.NotProcessedYet
			end
			local decision, reason = ReceiptRouter.handle(
				runtime.ctx,
				runtime.server.env,
				runtime.launchProducts,
				receipt,
				{
					log = function(line: string)
						if string.find(line, "decision=granted", 1, true) then
							print(line)
						else
							warn(line)
						end
					end,
					sleep = function(seconds: number)
						task.wait(seconds)
					end,
				}
			)
			if decision ~= "granted" then
				warn(
					"[Platform] receipt not processed yet, Roblox will retry: " .. tostring(reason)
				)
			end
			return if decision == "granted"
				then Enum.ProductPurchaseDecision.PurchaseGranted
				else Enum.ProductPurchaseDecision.NotProcessedYet
		end
	end
	-- Bind early wherever receipts are expected: the dev switch, or the launch defaults with at
	-- least one product configured for this universe (Economy/ProductIds). If the live config then
	-- turns `launchReceipts` off, the callback stays bound with no launch products, so a receipt is
	-- "unknownProduct" -> NotProcessedYet (kept by Roblox, never granted) until it is back on.
	local defaultProducts = ReceiptRouter.launchProducts(FeatureFlags.DEFAULTS)
	if
		DevStoreSwitch.enabled(devStoreRequest())
		or next(defaultProducts) ~= nil
		or next(ReceiptRouter.cosmeticProducts(FeatureFlags.DEFAULTS)) ~= nil
		or next(ReceiptRouter.passAndBundleProducts(FeatureFlags.DEFAULTS)) ~= nil
	then
		bindReceipts(true, 0)
	end

	local configSource = RobloxServices.configSource("PlatformLiveConfig", "current")
	local loaded = LiveConfigLoader.load(configSource)
	if #loaded.problems > 0 then
		warn("[Platform] live config:", table.concat(loaded.problems, "; "))
	end
	local ctx = {
		clock = RobloxServices.clock(),
		ids = RobloxServices.ids(),
		jobId = game.JobId,
		placeId = game.PlaceId,
		places = places,
		stores = RobloxStores.all(),
		teleport = RobloxServices.teleport(),
		reservations = RobloxServices.reservations(),
		premium = RobloxServices.premium(),
		groups = RobloxServices.groups(),
		friends = RobloxServices.friends(),
		players = RobloxServices.players(),
		profiles = ProfileBridge.port(),
		analytics = AnalyticsService.sink(),
		push = PlatformRemotes.push(),
		leaderboards = RobloxLeaderboards.new(),
		reports = RobloxServices.reports("PlatformReports"),
		feedback = RobloxFeedback.port(),
		bodies = RobloxServices.bodies(),
		policy = RobloxServices.policy(),
		gamePasses = RobloxServices.gamePasses(),
		badges = RobloxServices.badges(),
	}
	-- The universe's code-side match rules ride on the live config (Matchmaking/MatchMapRules).
	local matchEnvironment = PlaceDirectory.matchEnvironment(environment)
	local server = PlatformServer.new(
		ctx,
		role,
		withStudioFlags(LiveConfig.withEnvironment(loaded.config, matchEnvironment)),
		nil,
		Random.new()
	)
	running = server
	-- The promo codes this server honours (Platform/PromoCampaigns, server only), rebuilt on every
	-- live-config reload so the public-launch moment opens MIDNIGHTMAIL without a restart.
	local function refreshCampaigns()
		local live = server.live
		server.env.campaigns = PromoCampaigns.build(
			live.settings.firstNight.launchAt,
			if live.environment then live.environment.name else nil
		)
	end
	refreshCampaigns()
	-- Badge checks yield (BadgeService): run them off the calling path.
	server.badges.spawn = function(fn: () -> ())
		task.spawn(fn)
	end
	server.casualHost = casualHost
	server.beginnerYard = beginnerYard
	server.customRounds = customRounds
	if role == "Match" then
		-- Close the entry and listing on shutdown (review P2-3). pcall: a store failure here
		-- must not cost the profile saves that share the shutdown budget.
		game:BindToClose(function()
			local ok, problem = pcall(PlatformRuntime.closeForShutdown, server)
			if not ok then
				warn("[Platform] shutdown close failed: " .. tostring(problem))
			end
		end)
	end
	local created = RemoteGateway.new(server, {
		require(Platform.Handlers.PartyHandlers).routes(),
		require(Platform.Handlers.MatchHandlers).routes(),
		require(Platform.Handlers.RewardHandlers).routes(),
		require(Platform.Handlers.QueryHandlers).routes(),
		require(Platform.Handlers.ProgressHandlers).routes(),
		require(Platform.Handlers.ModerationHandlers).routes(),
		require(Platform.Handlers.HubHandlers).routes(),
		require(Platform.Handlers.LoadoutHandlers).routes(),
		require(Platform.Handlers.FeedbackHandlers).routes(),
		require(Platform.Handlers.TutorialHandlers).routes(),
		require(Platform.Handlers.RosterHandlers).routes(),
		require(Platform.Handlers.StoreHandlers).routes(),
		require(Platform.Handlers.PassHandlers).routes(),
		require(Platform.Handlers.CustomHandlers).routes(),
		require(Platform.Handlers.SocialHandlers).routes(),
		require(Platform.Handlers.UxReportHandlers).routes(),
	})
	gateway = created
	PlatformRemotes.bind(
		created,
		game:GetService("RunService"):IsStudio()
			or (environment ~= nil and environment.name == "private-dev")
	)

	if pendingDecline then
		PlatformRuntime.declineMatch(server, pendingDecline)
	end
	-- Review P1-2: one failed read is not "no match". Retry for a short while; a decline that came
	-- first (no map, no identity in time) is applied as soon as the entry is known.
	if role == "Match" and game.PrivateServerId ~= "" then
		identifying = true
		task.spawn(function()
			for attempt = 1, PlatformSystem.IDENTIFY_ATTEMPTS do
				local match = MatchAdmission.identify(ctx, game.PrivateServerId, server.live)
				if match then
					server.match = match
					print(
						string.format("[Platform] Match server identified: %s", match.entry.matchId)
					)
					if server.declined then
						PlatformRuntime.declineMatch(server, server.declined)
					end
					break
				end
				if attempt < PlatformSystem.IDENTIFY_ATTEMPTS then
					task.wait(PlatformSystem.IDENTIFY_BACKOFF)
				end
			end
			identifying = false
			if not server.match then
				warn(
					"[Platform] reserved server with no directory entry: arrivals go back to the Hub"
				)
			end
		end)
	end

	local function sendHome(userId: number, reason: string?)
		PlatformRuntime.refuse(server, userId, reason) -- retried each tick until they leave (P1-3)
	end

	local function onPlayer(player: Player)
		local userId = player.UserId
		local partyHint, autoJoin = joinHints(player)
		PlatformRuntime.playerAdded(server, userId, partyHint)
		if role == "Match" then
			local waited = 0
			while identifying and not server.match and waited < 30 and player.Parent do
				waited += task.wait(0.5) -- the directory read is still going
			end
			local match = server.match
			local admission = match and MatchAdmission.arrive(ctx, match, userId, server.live)
			print(
				string.format(
					"[Platform] arrival %d on Match %s: %s%s",
					userId,
					if match then match.entry.matchId else "(no identity)",
					if admission and admission.admit then "admitted" else "refused",
					if admission and admission.reason
						then " (" .. tostring(admission.reason) .. ")"
						else ""
				)
			)
			if not admission or not admission.admit then
				sendHome(
					userId,
					if not match
						then "noIdentity"
						elseif server.declined then "declined"
						else admission and admission.reason
				)
				return
			end
			if not admission.spectator then
				StagingPublisher.admitted(server, userId, admission.reconnect)
			end
			for _, listener in admissionListeners do
				task.spawn(listener, userId, admission)
			end
			return
		end
		task.spawn(function()
			-- Waits for the profile as long as the player is here; a Router retries failed
			-- teleports instead of keeping anyone (PlatformRuntime.arrive).
			local settled = PlatformRuntime.arrive(server, userId, function(seconds: number)
				task.wait(seconds)
			end, function(decision)
				print(
					string.format(
						"[Platform] arrival %d on %s: %s%s (%s)",
						userId,
						role,
						decision.action,
						if decision.purpose then " " .. decision.purpose else "",
						decision.reason
					)
				)
				for _, listener in arrivalListeners do
					task.spawn(listener, userId, decision)
				end
			end)
			-- Game Passes: ask Roblox which the player owns (cached for the session) and give the
			-- identity marks of any owned pass, once. A failure here only means "not owned yet":
			-- pass.status and the purchase-finished event ask again.
			if settled and (role == "Hub" or role == "Beginner") then
				local okSync, problem = pcall(GamePassService.sync, ctx, server.passes, userId)
				if not okSync then
					warn("[Platform] game pass sync failed: " .. tostring(problem))
				end
			end
			-- Play Again from a Casual match: the next Current Game, as if the player pressed PLAY
			-- (an ordinary casual.join: rate limits, party rules, profile readiness all apply).
			if autoJoin and role == "Hub" and settled and settled.action == "stay" then
				local joined = RemoteGateway.handle(created, userId, "casual.join", {})
				print(
					string.format(
						"[Platform] auto-join for %d after Play Again: ok=%s code=%s",
						userId,
						tostring(joined.ok),
						tostring(joined.code)
					)
				)
			end
		end)
	end

	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		local match = server.match
		if role == "Match" and match then
			MatchAdmission.leave(ctx, match, player.UserId, server.live)
		end
		PlatformRuntime.playerRemoving(server, player.UserId)
	end)
	Players.PlayerMembershipChanged:Connect(function(player: Player)
		MembershipService.forget(server.membership, player.UserId)
	end)

	-- Game Passes: ownership is verified by the server (never the client). A pass counted as
	-- owned the first time Roblox confirms it this session is reported once (`gamepass_owned`,
	-- the pass id only); the purchase prompt closing re-reads that player's passes, gives the
	-- identity marks and tells their client (`pass.updated`). `wasPurchased` is never trusted.
	server.passes.onOwned = function(userId: number, passId: string)
		ctx.analytics.emit("gamepass_owned", { userId = userId, kind = passId })
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		GamePassService.forget(server.passes, player.UserId)
	end)
	game:GetService("MarketplaceService").PromptGamePassPurchaseFinished
		:Connect(function(player: Player, gamePassId: number, _wasPurchased: boolean)
			local userId = player.UserId
			task.spawn(function()
				GamePassService.refresh(server.passes, userId, gamePassId)
				GamePassService.sync(ctx, server.passes, userId)
				local profile = ctx.profiles.get(userId)
				if profile then
					ctx.push.send(
						userId,
						"pass.updated",
						PassHandlers.viewFor(server, userId, profile) :: any
					)
				end
			end)
		end)

	-- Developer products: bound only when real products are configured, so this system never
	-- takes over ProcessReceipt in a place that does not sell anything through it. Launch Coin
	-- packs join only when the `launchReceipts` flag is on and a pack has a real productId (all are
	-- 0 today), so nothing here touches MarketplaceService by default.
	local launchProducts = ReceiptRouter.launchProducts(server.live.flags)
	local packCount = 0
	for _ in launchProducts do
		packCount += 1
	end
	-- Premium (Robux) cosmetics for this universe (Economy/ProductIds; none while every id is 0).
	local configuredProducts = server.env.products
	server.env.products = ReceiptRouter.withCosmetics(
		ReceiptRouter.withCosmetics(
			configuredProducts,
			ReceiptRouter.passAndBundleProducts(server.live.flags)
		),
		ReceiptRouter.cosmeticProducts(server.live.flags)
	)
	receiptRuntime = { ctx = ctx, server = server, launchProducts = launchProducts }
	if receiptsBound then
		print(string.format("[Platform] ProcessReceipt live (%d Coin packs)", packCount))
	elseif ReceiptRouter.shouldBind(server.env, launchProducts) then
		bindReceipts(false, packCount)
	end

	-- Beginner: observe the local match's published phase (read-only; the match service owns it)
	-- so graduation waits until the match has closed.
	local function observedPhase(): string?
		local folder = game:GetService("ReplicatedStorage"):FindFirstChild("MatchState")
		local phase = folder and folder:GetAttribute("Phase")
		return if typeof(phase) == "string" then phase else nil
	end

	local sinceReload = 0
	while true do
		task.wait(PlatformSystem.TICK_SECONDS)
		if role == "Beginner" then
			server.localPhase = observedPhase()
		end
		local ok, err = pcall(PlatformRuntime.tick, server)
		if not ok then
			warn("[Platform] tick failed:", err)
		end
		sinceReload += PlatformSystem.TICK_SECONDS
		if sinceReload >= PlatformSystem.CONFIG_RELOAD_SECONDS then
			sinceReload = 0
			PlatformServer.setLive(
				server,
				withStudioFlags(
					LiveConfig.withEnvironment(
						LiveConfigLoader.load(configSource).config,
						matchEnvironment
					)
				)
			)
			refreshCampaigns()
			-- A live kill switch (launchReceipts off / back on) applies to receipts too.
			local runtime = receiptRuntime
			if runtime then
				runtime.launchProducts = ReceiptRouter.launchProducts(server.live.flags)
			end
			server.env.products = ReceiptRouter.withCosmetics(
				ReceiptRouter.withCosmetics(
					configuredProducts,
					ReceiptRouter.passAndBundleProducts(server.live.flags)
				),
				ReceiptRouter.cosmeticProducts(server.live.flags)
			)
			if
				not receiptsBound
				and ReceiptRouter.shouldBind(
					server.env,
					if runtime then runtime.launchProducts else {}
				)
			then
				bindReceipts(false, 0)
			end
		end
	end
end

return PlatformSystem
