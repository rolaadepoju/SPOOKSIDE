--!strict
-- DEV ONLY diagnostics for persistence and place-flow verification
-- (docs/testing/PERSISTENCE_STUDIO_VERIFICATION.md). Runs only in Studio and in the private dev
-- universe (PlaceConfig environment "private-dev"); everywhere else it does nothing at all.
--
-- Read-only by design, with one narrow exception (below):
--   * every 2 s it writes a JSON snapshot to ServerStorage.SpooksideDevInspector (server-only, never
--     replicated): this server's place role and environment, the profile backend, the match
--     identity and settlement state, and per loaded profile its lease, dirty flag, last write,
--     inbox counts and a few progression facts and recent settlement ledger keys;
--   * it prints one line whenever a profile's lease state changes, so live servers can be followed
--     in the Developer Console's server log;
--   * `/spk` developer commands (Dev/DevCommands) arrive through one server-side TextChatCommand
--     (the places run TextChatService), so the message is never broadcast and the speaker comes
--     from the server's TextSource. `/spk status` answers safe facts about the speaker's own
--     place and profile; `/spk <intent>` sends one allow-listed intent for the speaker through the
--     platform gateway exactly like a client request (every gate applies); `/spk help`;
--   * answers reach the speaker only: as a chat system message (Controllers/DevChatController,
--     through the SpooksideDevReply remote) and on a line above the DEV label;
--   * developers see a small "DEV · <role> place <id>" label, so it is always clear which place
--     they are in.
-- Who counts as a developer (DevCommands.mayUse): anyone in Studio, and on live servers only the
-- allow-listed UserIds in the private dev universe. (Group rank is not used: the developer's
-- account is a rank-1 member of the owning group, which silenced every command live.)
-- Nothing here writes a profile, grants anything, or reads another player's data for a client,
-- except `/spk test-level5`: it hands the speaker's own profile to Profile/DevTestProfile, which
-- has its own guards (live dev-universe server, `dev` store, allow-listed UserId, owned session)
-- and raises the level to 5 for the Router → Hub test; `/spk test-level2|3|4`
-- (Profile/DevLevelProfile) for the launch roster's unlock path; `/spk test-fresh`
-- (Profile/DevFreshProfile, the same guards as the tutorial tools) for replaying the
-- brand-new-player path with the speaker's own profile; and `/spk tutorial-reset` /
-- `tutorial-complete` (Profile/DevTutorialProfile, the same guards; Studio only with
-- session-memory profiles) for replaying The First Knock; and `/spk test-mastery`,
-- `test-mastery-near` / `test-mastery-reset` (Profile/DevMasteryProfile, the same guards) for
-- testing the Mastery candles of the speaker's saved monster; and `/spk test-pass` /
-- `test-pass-off` (Platform/DevPassWindow: an in-memory QA window for the launch pass on this
-- server only, private-dev or Studio only) with `test-pass-xp`, `-xp-max`, `-premium`, `-reset`
-- (Profile/DevPassProfile, the same guards as Mastery) for QA of the Pass Book.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local TextChatService = game:GetService("TextChatService")

local Server = script.Parent.Parent
local DevCommands = require(Server.Dev.DevCommands)
local MatchService = require(Server.Match.MatchService)
local HubCasualHost = require(Server.Casual.HubCasualHost)
local DevCoinsProfile = require(Server.Profile.DevCoinsProfile)
local DevFreshProfile = require(Server.Profile.DevFreshProfile)
local DevLevelProfile = require(Server.Profile.DevLevelProfile)
local DevLaunchMonsterProfile = require(Server.Profile.DevLaunchMonsterProfile)
local DevVampireProfile = require(Server.Profile.DevVampireProfile)
local DevMasteryProfile = require(Server.Profile.DevMasteryProfile)
local DevPassProfile = require(Server.Profile.DevPassProfile)
local DevPassWindow = require(Server.Platform.DevPassWindow)
local DevRankedProfile = require(Server.Profile.DevRankedProfile)
local DevTestProfile = require(Server.Profile.DevTestProfile)
local DevTutorialProfile = require(Server.Profile.DevTutorialProfile)
local FirstKnockService = require(Server.Tutorial.FirstKnockService)
local ProfileService = require(Server.Profile.ProfileService)
local PlatformSystem = require(script.Parent.PlatformSystem)
local PlayerData = require(Server.PlayerData)
local MonsterMastery = require(ReplicatedStorage.Shared.Meta.MonsterMastery)

local DevInspectorSystem = {}

DevInspectorSystem.FOLDER = "SpooksideDevInspector"
DevInspectorSystem.REPLY_REMOTE = "SpooksideDevReply" -- read by Controllers/DevChatController
DevInspectorSystem.CLIENT_LOG_REMOTE = "SpooksideClientLog" -- fed by Controllers/DevChatController
DevInspectorSystem.TICK_SECONDS = 2

local replyRemote: RemoteEvent? = nil
local limiter = DevCommands.limiter()

local function enabled(): boolean
	if RunService:IsStudio() then
		return true
	end
	local environment = PlatformSystem.environment()
	return environment ~= nil and environment.name == "private-dev"
end

local function isDeveloper(player: Player): boolean
	return DevCommands.mayUse({
		studio = RunService:IsStudio(),
		gameId = game.GameId,
		userId = player.UserId,
	})
end

local function recentMatchKeys(profile: any): { string }
	local keys = {}
	for key, entry in profile.Entitlements do
		if string.sub(key, 1, 6) == "match:" or string.sub(key, 1, 7) == "ranked:" then
			table.insert(keys, { key = key, at = tonumber(entry.At) or 0 })
		end
	end
	table.sort(keys, function(a, b)
		if a.at ~= b.at then
			return a.at > b.at
		end
		return a.key < b.key
	end)
	local out = {}
	for index = 1, math.min(8, #keys) do
		table.insert(out, keys[index].key)
	end
	return out
end

local function profileFacts(userId: number): { [string]: any }?
	local inspection = ProfileService.inspect(userId)
	if not inspection then
		return nil
	end
	local facts: { [string]: any } = table.clone(inspection) :: any
	facts.present = Players:GetPlayerByUserId(userId) ~= nil
	local profile = ProfileService.get(userId)
	if profile then
		local latest = profile.MatchHistory[1]
		facts.level = profile.Progression.Level
		facts.lifetimeXp = profile.Progression.LifetimeXP
		facts.coins = profile.Wallet.Coins
		facts.playtimeSeconds = profile.PlaytimeRewards.Seconds
		facts.rating = profile.Ranked.MMR
		facts.placements = profile.Ranked.PlacementsPlayed
		facts.rank = profile.Ranked.Rank
		facts.graduated = profile.Beginner.Graduated
		facts.casualMatches = profile.CasualStats.Matches
		facts.history = #profile.MatchHistory
		facts.latestMatch = if latest then latest.MatchId else nil
		facts.recentMatchKeys = recentMatchKeys(profile)
	end
	return facts
end

local function snapshot(): { [string]: any }
	local environment = PlatformSystem.environment()
	local profiles: { [string]: any } = {}
	for _, userId in ProfileService.users() do
		profiles[tostring(userId)] = profileFacts(userId)
	end
	return {
		at = os.time(),
		server = {
			role = PlatformSystem.role() or "inert",
			environment = if environment then environment.name else "none",
			gameId = game.GameId,
			placeId = game.PlaceId,
			jobId = game.JobId,
			reservedServer = game.PrivateServerId ~= "",
			profileStore = ProfileService.adapterName(),
			studio = RunService:IsStudio(),
		},
		match = MatchService.debugState(),
		profiles = profiles,
	}
end

local function put(folder: Folder, name: string, value: any)
	local holder = folder:FindFirstChild(name)
	if not holder then
		local created = Instance.new("StringValue")
		created.Name = name
		created.Parent = folder
		holder = created
	end
	(holder :: StringValue).Value = HttpService:JSONEncode(value)
end

-- One line per profile whose lease state changed since the last tick.
local lastSeen: { [number]: string } = {}
local function logChanges(current: { [string]: any })
	for key, facts in current do
		local userId = tonumber(key) :: number
		local line = string.format(
			"%s lease=%s dirty=%s savedAt=%d inbox=%d consumed=%d failed=%d",
			tostring(facts.state),
			tostring(facts.sessionId),
			tostring(facts.dirty),
			math.floor(facts.savedAt or 0),
			facts.inboxSeen or 0,
			facts.consumed or 0,
			facts.failed or 0
		)
		if lastSeen[userId] ~= line then
			lastSeen[userId] = line
			print(string.format("[DevInspector] profile %d %s", userId, line))
		end
	end
	for userId in table.clone(lastSeen) do
		if current[tostring(userId)] == nil then
			lastSeen[userId] = nil
			print(string.format("[DevInspector] profile %d released from this server", userId))
		end
	end
end

-- The last answer, on a line above the place label (developers only).
local function notify(player: Player, text: string)
	local playerGui = player:FindFirstChild("PlayerGui")
	local gui = playerGui and playerGui:FindFirstChild("SpooksideDevBanner")
	if not gui then
		return
	end
	local label = gui:FindFirstChild("Notice") :: TextLabel?
	if not label then
		local created = Instance.new("TextLabel")
		created.Name = "Notice"
		created.AnchorPoint = Vector2.new(0, 1)
		created.Position = UDim2.new(0, 8, 1, -34)
		-- Fits its text, so it never runs across the screens behind it (it covered the results
		-- footer in the Studio review); explicit line breaks still stack.
		created.Size = UDim2.new()
		created.AutomaticSize = Enum.AutomaticSize.XY
		created.BackgroundColor3 = Color3.new(0, 0, 0)
		created.BackgroundTransparency = 0.2
		created.TextColor3 = Color3.fromRGB(255, 220, 120)
		created.Font = Enum.Font.Code
		created.TextSize = 14
		created.TextXAlignment = Enum.TextXAlignment.Left
		created.Parent = gui
		label = created
	end
	(label :: TextLabel).Text = text
end

-- An answer for the speaker only: chat system message + the line above the DEV label + log.
local function reply(player: Player, text: string)
	print(string.format("[DevInspector] reply to %d: %s", player.UserId, text))
	notify(player, text)
	local remote = replyRemote
	if remote then
		remote:FireClient(player, text)
	end
end

local function statusFor(player: Player): string
	local userId = player.UserId
	local state = ProfileService.status(userId)
	local inspection = ProfileService.inspect(userId)
	local profile = ProfileService.get(userId)
	return DevCommands.statusText({
		role = PlatformSystem.role(),
		placeId = game.PlaceId,
		storeName = ProfileService.adapterName(),
		state = state,
		owned = state == "active" and inspection ~= nil and inspection.sessionId ~= nil,
		level = if profile then profile.Progression.Level else nil,
		graduated = if profile then profile.Beginner.Graduated else nil,
		roster = if profile then DevLevelProfile.rosterLine(profile) else nil,
		casual = HubCasualHost.statusFor(userId) :: any,
	})
end

-- One `/spk` message. `source` is the server's TextSource for the speaker: the only identity used.
local function onCommand(source: TextSource, text: string)
	local player = Players:GetPlayerByUserId(source.UserId)
	if not player then
		return
	end
	if not isDeveloper(player) then
		print(string.format("[DevInspector] ignored /spk from %d (not a developer)", source.UserId))
		return
	end
	if not DevCommands.allow(limiter, player.UserId, os.clock()) then
		reply(player, "SPK: too fast, wait a moment and try again.")
		return
	end
	local command = DevCommands.parse(text)
	if command.kind == "status" then
		print("[DevInspector] " .. HttpService:JSONEncode(snapshot()))
		reply(player, statusFor(player))
	elseif command.kind == "level5" then
		local result = DevTestProfile.run({
			studio = RunService:IsStudio(),
			gameId = game.GameId,
			storeName = ProfileService.adapterName(),
			port = ProfileService.port(),
			log = print,
		}, player.UserId)
		reply(player, result.summary)
	elseif command.kind == "level" then
		local result = DevLevelProfile.run({
			studio = RunService:IsStudio(),
			gameId = game.GameId,
			storeName = ProfileService.adapterName(),
			port = ProfileService.port(),
			log = print,
		}, player.UserId, command.level)
		reply(player, result.summary)
	elseif command.kind == "rankedReady" then
		local server = PlatformSystem.server()
		local result = DevRankedProfile.run({
			studio = RunService:IsStudio(),
			gameId = game.GameId,
			storeName = ProfileService.adapterName(),
			port = ProfileService.port(),
			live = if server then server.live else nil,
			log = print,
		}, player.UserId)
		reply(player, result.summary)
	elseif command.kind == "launchMonsters" then
		local result = DevLaunchMonsterProfile.run({
			studio = RunService:IsStudio(),
			gate = DevLaunchMonsterProfile.gate(),
			storeName = ProfileService.adapterName(),
			port = ProfileService.port(),
			log = print,
		}, player.UserId)
		reply(player, result.summary)
	elseif command.kind == "vampire" then
		local result = DevVampireProfile.run({
			studio = RunService:IsStudio(),
			gate = DevVampireProfile.gate(),
			storeName = ProfileService.adapterName(),
			port = ProfileService.port(),
			log = print,
		}, player.UserId)
		reply(player, result.summary)
	elseif command.kind == "vampirePremium" then
		local result = DevVampireProfile.runPremium({
			studio = RunService:IsStudio(),
			gate = DevVampireProfile.gate(),
			storeName = ProfileService.adapterName(),
			port = ProfileService.port(),
			log = print,
		}, player.UserId)
		reply(player, result.summary)
	elseif command.kind == "coins" then
		local result = DevCoinsProfile.run({
			studio = RunService:IsStudio(),
			gameId = game.GameId,
			storeName = ProfileService.adapterName(),
			port = ProfileService.port(),
			log = print,
		}, player.UserId, command.amount)
		reply(player, result.summary)
	elseif command.kind == "fresh" then
		local result = DevFreshProfile.run({
			studio = RunService:IsStudio(),
			gameId = game.GameId,
			storeName = ProfileService.adapterName(),
			port = ProfileService.port(),
			log = print,
		}, player.UserId)
		reply(player, result.summary)
	elseif command.kind == "tutorial" then
		local result = DevTutorialProfile.run({
			studio = RunService:IsStudio(),
			gameId = game.GameId,
			storeName = ProfileService.adapterName(),
			port = ProfileService.port(),
			log = print,
			now = os.time(),
		}, player.UserId, command.action)
		local summary = result.summary
		if command.action == "status" and PlatformSystem.role() == "Tutorial" then
			local session = FirstKnockService.debugState()
			summary ..= string.format(
				" | here: stage %s, completion %s, transfer %s",
				tostring(session.stage),
				tostring(session.completion),
				tostring(session.transfer)
			)
		end
		reply(player, summary)
	elseif command.kind == "mastery" then
		local result = DevMasteryProfile.run({
			studio = RunService:IsStudio(),
			gameId = game.GameId,
			storeName = ProfileService.adapterName(),
			port = ProfileService.port(),
			log = print,
		}, player.UserId, command.action)
		local profile = ProfileService.get(player.UserId)
		if result.ok and profile then
			-- The candles the player sees (Locker, Monster Select) follow at once.
			PlayerData.set(player, MonsterMastery.DATA_NAME, MonsterMastery.snapshot(profile))
		end
		reply(player, result.summary)
	elseif command.kind == "passWindow" then
		local environment = PlatformSystem.environment()
		local result = DevPassWindow.run(PlatformSystem.server(), {
			studio = RunService:IsStudio(),
			environmentName = if environment then environment.name else nil,
		}, command.action, print)
		reply(player, result.summary)
	elseif command.kind == "pass" then
		local server = PlatformSystem.server()
		local result = DevPassProfile.run({
			studio = RunService:IsStudio(),
			gameId = game.GameId,
			storeName = ProfileService.adapterName(),
			port = ProfileService.port(),
			log = print,
			def = if server and server.env.currentPass then server.env.passDef else nil,
			now = os.time(),
		}, player.UserId, command.action)
		reply(player, result.summary)
	elseif command.kind == "short" then
		local shortened = MatchService.devShortenLive(DevCommands.SHORT_SECONDS)
		reply(
			player,
			if shortened
				then string.format(
					"SPK: this match ends in %d s (dev test).",
					DevCommands.SHORT_SECONDS
				)
				else "SPK: no live Casual, Custom or Capture regulation to shorten here."
		)
	elseif command.kind == "intent" then
		local result = PlatformSystem.request(player.UserId, command.intent, {})
		if result == nil then
			reply(player, "SPK " .. command.intent .. ": the platform is inert on this server.")
		else
			reply(
				player,
				string.format(
					"SPK %s: ok=%s code=%s",
					command.intent,
					tostring(result.ok),
					tostring(result.code)
				)
			)
		end
	else
		reply(player, DevCommands.helpText(command))
	end
end

-- A small DEV label naming this server's place role and id, for developers only (a Router and a
-- Beginner place can look alike, which made a working Router → Beginner hand-off read as a
-- failure in the first live test). Diagnostics, not product UI.
local function showPlaceBanner(player: Player)
	if not isDeveloper(player) then
		return
	end
	local playerGui = player:WaitForChild("PlayerGui", 10)
	if not playerGui then
		return
	end
	local environment = PlatformSystem.environment()
	local gui = Instance.new("ScreenGui")
	gui.Name = "SpooksideDevBanner"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 1000
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0, 1)
	label.Position = UDim2.new(0, 8, 1, -8)
	label.Size = UDim2.fromOffset(380, 22)
	label.BackgroundColor3 = Color3.new(0, 0, 0)
	label.BackgroundTransparency = 0.35
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Font = Enum.Font.Code
	label.TextSize = 14
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Text = string.format(
		" DEV · %s place %d · %s",
		PlatformSystem.role() or "unconfigured",
		game.PlaceId,
		if environment then environment.name else "no environment"
	)
	label.Parent = gui
	gui.Parent = playerGui
end

function DevInspectorSystem.start()
	if not enabled() then
		return
	end
	Players.PlayerAdded:Connect(showPlaceBanner)
	for _, player in Players:GetPlayers() do
		task.spawn(showPlaceBanner, player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		DevCommands.forget(limiter, player.UserId)
	end)
	local folder = Instance.new("Folder")
	folder.Name = DevInspectorSystem.FOLDER
	folder.Parent = ServerStorage

	local remote = Instance.new("RemoteEvent")
	remote.Name = DevInspectorSystem.REPLY_REMOTE
	remote.Parent = ReplicatedStorage
	replyRemote = remote

	-- DEV ONLY client log relay (Controllers/DevChatController): a developer's client script errors
	-- and `[Shop]` lines land in the server log, the one log readable on a live private-dev server.
	local logRemote = Instance.new("RemoteEvent")
	logRemote.Name = DevInspectorSystem.CLIENT_LOG_REMOTE
	logRemote.Parent = ReplicatedStorage
	local logBudget: { [number]: { count: number, since: number } } = {}
	logRemote.OnServerEvent:Connect(function(player: Player, message: unknown)
		if typeof(message) ~= "string" or #message > 600 or not isDeveloper(player) then
			return
		end
		local now = os.clock()
		local budget = logBudget[player.UserId]
		if not budget or now - budget.since > 10 then
			budget = { count = 0, since = now }
			logBudget[player.UserId] = budget
		end
		budget.count += 1
		if budget.count <= 20 then
			print(string.format("[ClientLog %d] %s", player.UserId, message))
		end
	end)

	if TextChatService.ChatVersion ~= Enum.ChatVersion.TextChatService then
		warn("[DevInspector] this place is not on TextChatService: /spk commands will not arrive")
	end
	local command = Instance.new("TextChatCommand")
	command.Name = "SpooksideDevCommand"
	command.PrimaryAlias = DevCommands.PREFIX
	command.Parent = TextChatService
	command.Triggered:Connect(function(source: TextSource, text: string)
		local ok, err = pcall(function(): any
			onCommand(source, text)
			return nil
		end)
		if not ok then
			warn("[DevInspector] command failed: " .. tostring(err))
		end
	end)
	print("[DevInspector] enabled (dev-only diagnostics)")
	while true do
		local ok, result = pcall(snapshot)
		if ok then
			put(folder, "Snapshot", result)
			logChanges(result.profiles)
		else
			warn("[DevInspector] snapshot failed: " .. tostring(result))
		end
		task.wait(DevInspectorSystem.TICK_SECONDS)
	end
end

return DevInspectorSystem
