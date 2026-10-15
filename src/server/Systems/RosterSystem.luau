--!strict
-- The launch roster on every place (Meta/MonsterRoster, docs/architecture/
-- PLAYER_DATA_AND_PROGRESSION.md §2.1), twice a second per present player:
--
--   sync      the automatic unlocks (the last launch monster at Level 4, the whole roster at
--             graduation) through the normal profile port, never while the player's round is in
--             play (MatchService.inPlay): a player who levels mid-round finishes the round first
--   publish   the player's own roster (PlayerGui.SpkData.Roster, MonsterRoster.view) whenever it
--             changes: owned and locked monsters, "Unlocks at Level N", and the open choice with
--             whether it can be made right now. Monster Select, the Beginner choice screen and the
--             future Yard doors read it (client: Platform/RosterClient). Display data only.
--   choose    places without the platform (local test places) get the match-side remote
--             `ChooseMonster` for the same rules (Platform/Handlers/RosterHandlers.settle); every
--             configured place uses the `roster.choose` intent instead.
--
-- The choice itself is always made by the player; nothing here picks for them.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MonsterRoster = require(ReplicatedStorage.Shared.Meta.MonsterRoster)
local Server = script.Parent.Parent
local AnalyticsService = require(Server.Analytics.AnalyticsService)
local MatchService = require(Server.Match.MatchService)
local PlayerData = require(Server.PlayerData)
local ProfileService = require(Server.Profile.ProfileService)
local RateLimiter = require(Server.Platform.RateLimiter)
local RosterHandlers = require(Server.Platform.Handlers.RosterHandlers)
local Remotes = require(Server.Remotes)
local PlatformSystem = require(script.Parent.PlatformSystem)

local RosterSystem = {}

RosterSystem.TICK_SECONDS = 0.5
RosterSystem.DATA_NAME = "Roster" -- PlayerGui.SpkData.Roster
RosterSystem.REMOTE = "ChooseMonster" -- local test places only (no platform)

local published: { [number]: string } = {}
local limiter = RateLimiter.new()

-- Applies any automatic unlock that is due and publishes the player's roster if it changed.
function RosterSystem.refresh(player: Player)
	local userId = player.UserId
	local profile = ProfileService.get(userId)
	if not profile then
		return
	end
	local inPlay = MatchService.inPlay(userId)
	if
		not inPlay
		and not ProfileService.isReadOnly(userId)
		and MonsterRoster.needsSync(profile)
	then
		local granted: { MonsterRoster.Grant } = {}
		ProfileService.port().update(userId, function(live)
			granted = MonsterRoster.sync(live)
			return nil
		end)
		RosterHandlers.announce(AnalyticsService.sink(), userId, profile.Progression.Level, granted)
	end
	local view = MonsterRoster.view(profile, inPlay)
	local encoded = HttpService:JSONEncode(view)
	if published[userId] ~= encoded then
		published[userId] = encoded
		task.spawn(PlayerData.set, player, RosterSystem.DATA_NAME, view)
	end
end

-- The match-side remote on places without the platform: same rules as roster.choose.
local function onChoose(player: Player, payload: unknown): (boolean, string?)
	local userId = player.UserId
	if not RateLimiter.take(limiter, userId, "reward", os.clock()) then
		return false, "rateLimited"
	end
	if typeof(payload) ~= "table" then
		return false, "malformed"
	end
	if MatchService.inPlay(userId) then
		return false, "inPlay"
	end
	local result = RosterHandlers.settle({
		profiles = ProfileService.port(),
		analytics = AnalyticsService.sink(),
	}, userId, (payload :: any).monster)
	task.spawn(RosterSystem.refresh, player)
	return result.ok, result.code
end

function RosterSystem.start()
	if PlatformSystem.role() == nil then
		Remotes.handle(RosterSystem.REMOTE, onChoose)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		published[player.UserId] = nil
		RateLimiter.forget(limiter, player.UserId)
	end)
	while true do
		for _, player in Players:GetPlayers() do
			local ok, problem = pcall(RosterSystem.refresh, player)
			if not ok then
				warn("[Roster] refresh failed for " .. player.UserId .. ": " .. tostring(problem))
			end
		end
		task.wait(RosterSystem.TICK_SECONDS)
	end
end

return RosterSystem
