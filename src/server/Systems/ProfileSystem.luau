--!strict
-- Owns the player profile lifecycle on every place: picks the storage backend
-- (Profile/ProfileStoreConfig), loads on join, autosaves, releases on leave, releases everything
-- on shutdown, and hands the platform its only profile access
-- (Platform/Roblox/ProfileBridge.provide). Match settlement and platform services both work on the
-- profiles loaded here; neither loads, locks or releases on its own.
--
-- A player whose profile cannot be loaded (storage outage, session never freed, corrupt record,
-- failed migration) is sent away with a reason code rather than left playing on data that can
-- never be saved. A player whose session moves to another server is sent away too.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local ServerScriptService = game:GetService("ServerScriptService")

local Server = ServerScriptService.Server
local AnalyticsService = require(Server.Analytics.AnalyticsService)
local PlayerSettlement = require(Server.Match.PlayerSettlement)
local FeatureFlags = require(game:GetService("ReplicatedStorage").Shared.Flags.FeatureFlags)
local MonsterMastery = require(game:GetService("ReplicatedStorage").Shared.Meta.MonsterMastery)
local CosmeticLook = require(game:GetService("ReplicatedStorage").Shared.Meta.CosmeticLook)
local EventCatalog = require(game:GetService("ReplicatedStorage").Shared.LiveOps.EventCatalog)
local RewardModifiers = require(game:GetService("ReplicatedStorage").Shared.LiveOps.RewardModifiers)
local DataStoreRecordStore = require(Server.Profile.Roblox.DataStoreRecordStore)
local IdentityFlair = require(Server.Platform.IdentityFlair)
local PlaceConfig = require(Server.Platform.Roblox.PlaceConfig)
local PlaceDirectory = require(Server.Platform.PlaceDirectory)
local PlatformSystem = require(Server.Systems.PlatformSystem)
local PostMatch = require(Server.Platform.PostMatch)
local ProfileBridge = require(Server.Platform.Roblox.ProfileBridge)
local ProfileService = require(Server.Profile.ProfileService)
local PlayerData = require(Server.PlayerData)
local ProfileStoreConfig = require(Server.Profile.ProfileStoreConfig)
local RobloxServices = require(Server.Platform.Roblox.RobloxServices)
local SettlementRelay = require(Server.Profile.SettlementRelay)

local ProfileSystem = {}

ProfileSystem.AUTOSAVE_TICK_SECONDS = 5

local KICK_MESSAGES: { [string]: string } = {
	unavailable = "We couldn't load your SPOOKSIDE data. Please rejoin in a minute. (%s)",
	lost = "Your SPOOKSIDE data was opened on another server. Please rejoin. (%s)",
}

local function kick(userId: number, template: string, reason: string?)
	local player = Players:GetPlayerByUserId(userId)
	if player then
		player:Kick(string.format(template, reason or "unknown"))
	end
end

local function utcNow(): number
	return DateTime.now().UnixTimestampMillis / 1000
end

function ProfileSystem.init()
	local problems = ProfileStoreConfig.problems()
	if #problems > 0 then
		warn("[Profile] config: " .. table.concat(problems, "; "))
	end
	local isStudio = RunService:IsStudio()
	local environment = PlaceDirectory.environmentFor(PlaceConfig, game.GameId)
	local backend = ProfileStoreConfig.select({
		isStudio = isStudio,
		placeConfigured = RobloxServices.places(PlaceDirectory.rolesFor(PlaceConfig, game.GameId))
			.roleOf(game.PlaceId) ~= nil,
		-- Studio opt-in from the place itself (never from this repo): ServerStorage attribute.
		studioMode = if isStudio
			then ProfileStoreConfig.studioOverride(
				game:GetService("ServerStorage")
					:GetAttribute(ProfileStoreConfig.STUDIO_OVERRIDE_ATTRIBUTE)
			)
			else nil,
		dataScope = if environment then environment.dataScope else nil,
	})
	local store = if backend.kind == "datastore"
		then DataStoreRecordStore.new(ProfileStoreConfig.DATASTORE_NAME, backend.scope)
		else ProfileService.memoryStore()
	ProfileService.configure({
		store = store,
		now = utcNow,
		wait = function(seconds: number)
			task.wait(seconds)
		end,
		newSessionId = function()
			return HttpService:GenerateGUID(false)
		end,
		jobId = game.JobId,
		placeId = game.PlaceId,
		isPresent = function(userId: number)
			return Players:GetPlayerByUserId(userId) ~= nil
		end,
	})
	print(string.format("[Profile] storage: %s (%s)", store.name, backend.reason))

	ProfileService.handle(
		SettlementRelay.KIND,
		SettlementRelay.handler({
			pass = function()
				local server = PlatformSystem.server()
				if server and FeatureFlags.enabled(server.live.flags, "battlePass") then
					return server.env.currentPass
				end
				return nil
			end,
			modifiers = function(result)
				local server = PlatformSystem.server()
				if not server then
					return RewardModifiers.NONE
				end
				return RewardModifiers.forMatch(
					server.live,
					EventCatalog.EVENTS,
					result.matchType,
					utcNow()
				)
			end,
			firstOfDay = function()
				local server = PlatformSystem.server()
				return server ~= nil and FeatureFlags.enabled(server.live.flags, "firstOfDayBonus")
			end,
			-- A relayed settlement is applied only once this server can run the whole post-match
			-- step; until then the message waits in the inbox (ProfileService retries it).
			ready = function()
				return PlatformSystem.postMatchDeps() ~= nil
			end,
			after = function(result, userId, grants, summary)
				local deps = PlatformSystem.postMatchDeps()
				if deps then
					PostMatch.run(deps, result, userId, grants, summary)
				end
				-- The relayed match moved their Mastery: refresh their own candles snapshot.
				local player = Players:GetPlayerByUserId(userId)
				local profile = ProfileService.get(userId)
				if player and profile then
					task.spawn(
						PlayerData.set,
						player,
						MonsterMastery.DATA_NAME,
						MonsterMastery.snapshot(profile)
					)
				end
				for _, event in PlayerSettlement.rankedEvents(result, userId, summary) do
					AnalyticsService.emit(event.name, event.payload)
				end
			end,
			now = utcNow,
		})
	)
	ProfileService.onSessionLost(function(userId: number, reason: string)
		task.defer(kick, userId, KICK_MESSAGES.lost, reason)
	end)
	ProfileBridge.provide(ProfileService.port())
end

local function loadFor(player: Player)
	local userId = player.UserId
	ProfileService.load(userId)
	local state, reason = ProfileService.status(userId)
	if state == "unavailable" and player.Parent then
		kick(userId, KICK_MESSAGES.unavailable, reason)
	elseif (state == "active" or state == "readOnly") and player.Parent then
		-- The player's own comfort settings for their screens (cosmetic; never trusted back).
		local profile = ProfileService.get(userId)
		if profile then
			PlayerData.set(player, "Settings", profile.Settings)
			-- Their own Mastery candles (Monster Select, Locker): read-only display data.
			PlayerData.set(player, MonsterMastery.DATA_NAME, MonsterMastery.snapshot(profile))
			-- The overhead plate other players see (equipped, owned title and nameplate only).
			IdentityFlair.apply(player, IdentityFlair.values(profile))
			-- Their equipped social idle / READY animation / result pose (server-verified Player attributes).
			CosmeticLook.applyClips(player, CosmeticLook.clipsOf(profile))
		end
		player:SetAttribute("SpkProfileReady", true)
	end
end

function ProfileSystem.start()
	Players.PlayerAdded:Connect(loadFor)
	for _, player in Players:GetPlayers() do
		task.spawn(loadFor, player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		ProfileService.release(player.UserId)
	end)
	game:BindToClose(function()
		local users = ProfileService.beginShutdown()
		for _, userId in users do
			task.spawn(ProfileService.release, userId)
		end
		local deadline = os.clock() + ProfileStoreConfig.SHUTDOWN_BUDGET_SECONDS
		while ProfileService.heldCount() > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
		if ProfileService.heldCount() > 0 then
			warn("[Profile] shutdown ended with unreleased profiles; their leases will go stale")
		end
	end)
	while true do
		task.wait(ProfileSystem.AUTOSAVE_TICK_SECONDS)
		if ProfileService.isClosing() then
			break
		end
		local ok, written, retry = pcall(ProfileService.autosave)
		if not ok then
			warn("[Profile] autosave failed: " .. tostring(written))
			continue
		end
		for _, userId in retry do
			local player = Players:GetPlayerByUserId(userId)
			if player then
				task.spawn(loadFor, player)
			end
		end
	end
end

return ProfileSystem
