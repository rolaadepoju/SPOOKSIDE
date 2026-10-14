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
--   * `/spk status` (chat) prints the snapshot; `/spk <intent>` sends one allow-listed intent for
--     the speaker through the platform gateway exactly like a client request (every gate applies),
--     because the Hub/Match screens that would send them are not built yet;
--   * developers see a small "DEV · <role> place <id>" label, so it is always clear which place
--     they are in.
-- Only developers can use the command or see the label (Studio, the creator, or rank 254+ in the
-- creator group). The command is read from both chat systems (TextChatService commands, and
-- Player.Chatted for places still on legacy chat, as the dev places are).
-- Nothing here writes a profile, grants anything, or reads another player's data for a client,
-- except `/spk test-level5`: it hands the speaker's own profile to Profile/DevTestProfile, which
-- has its own guards (live dev-universe server, `dev` store, allow-listed UserId) and raises the
-- level to 5 for the Router → Hub test.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local TextChatService = game:GetService("TextChatService")

local Server = script.Parent.Parent
local MatchService = require(Server.Match.MatchService)
local DevTestProfile = require(Server.Profile.DevTestProfile)
local ProfileService = require(Server.Profile.ProfileService)
local PlatformSystem = require(script.Parent.PlatformSystem)

local DevInspectorSystem = {}

DevInspectorSystem.FOLDER = "SpooksideDevInspector"
DevInspectorSystem.TICK_SECONDS = 2
DevInspectorSystem.MIN_GROUP_RANK = 254

-- Intents a developer may send for themselves from chat (all are ordinary client intents).
local INTENTS: { [string]: boolean } = {
	["query.state"] = true,
	["query.hub"] = true,
	["query.beginner"] = true,
	["casual.join"] = true,
	["hub.return"] = true,
	["beginner.next"] = true,
	["graduation.complete"] = true,
	["ranked.cancel"] = true,
}

local function enabled(): boolean
	if RunService:IsStudio() then
		return true
	end
	local environment = PlatformSystem.environment()
	return environment ~= nil and environment.name == "private-dev"
end

local function isDeveloper(player: Player): boolean
	if RunService:IsStudio() then
		return true
	end
	if game.CreatorType == Enum.CreatorType.User then
		return player.UserId == game.CreatorId
	end
	local ok, rank = pcall(function()
		return player:GetRankInGroup(game.CreatorId)
	end)
	return ok and typeof(rank) == "number" and rank >= DevInspectorSystem.MIN_GROUP_RANK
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
		facts.rp = profile.Ranked.RP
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

-- A second line above the place label with the last command's outcome (developers only).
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
		created.Size = UDim2.fromOffset(0, 22)
		created.AutomaticSize = Enum.AutomaticSize.X
		created.BackgroundColor3 = Color3.new(0, 0, 0)
		created.BackgroundTransparency = 0.2
		created.TextColor3 = Color3.fromRGB(255, 220, 120)
		created.Font = Enum.Font.Code
		created.TextSize = 14
		created.TextXAlignment = Enum.TextXAlignment.Left
		created.Parent = gui
		label = created
	end
	(label :: TextLabel).Text = " " .. text .. " "
end

local function onCommand(userId: number, text: string)
	local player = Players:GetPlayerByUserId(userId)
	if not player or not isDeveloper(player) then
		return
	end
	local argument = string.match(text, "^/spk%s+(%S+)") or "status"
	if argument == "status" then
		print("[DevInspector] " .. HttpService:JSONEncode(snapshot()))
		return
	end
	if argument == DevTestProfile.COMMAND then
		local result = DevTestProfile.run({
			studio = RunService:IsStudio(),
			gameId = game.GameId,
			storeName = ProfileService.adapterName(),
			port = ProfileService.port(),
			log = print,
		}, player.UserId)
		notify(player, result.summary)
		return
	end
	if not INTENTS[argument] then
		print("[DevInspector] /spk: not an allowed intent: " .. argument)
		return
	end
	local result = PlatformSystem.request(userId, argument, {})
	if result == nil then
		print("[DevInspector] /spk: the platform is inert on this server")
		return
	end
	print(
		string.format(
			"[DevInspector] %s for %d -> ok=%s code=%s",
			argument,
			userId,
			tostring(result.ok),
			tostring(result.code)
		)
	)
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
	local folder = Instance.new("Folder")
	folder.Name = DevInspectorSystem.FOLDER
	folder.Parent = ServerStorage
	-- One message can reach both paths (TextChatService may also fire Chatted): run it once.
	local recent: { [number]: { text: string, at: number } } = {}
	local function handle(userId: number, text: string)
		local last = recent[userId]
		local now = os.clock()
		if last and last.text == text and now - last.at < 2 then
			return
		end
		recent[userId] = { text = text, at = now }
		local ok, err = pcall(function(): any
			onCommand(userId, text)
			return nil
		end)
		if not ok then
			warn("[DevInspector] command failed: " .. tostring(err))
		end
	end
	local command = Instance.new("TextChatCommand")
	command.Name = "SpooksideDevCommand"
	command.PrimaryAlias = "/spk"
	command.Parent = TextChatService
	command.Triggered:Connect(function(source: TextSource, text: string)
		handle(source.UserId, text)
	end)
	local function listen(player: Player)
		player.Chatted:Connect(function(message: string)
			if message == "/spk" or string.sub(message, 1, 5) == "/spk " then
				handle(player.UserId, message)
			end
		end)
	end
	Players.PlayerAdded:Connect(listen)
	for _, player in Players:GetPlayers() do
		listen(player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		recent[player.UserId] = nil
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
