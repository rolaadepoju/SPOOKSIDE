--!strict
-- THE YARD (the Beginner place; "Beginner" is internal terminology only): docs/architecture/
-- THE_YARD.md. A Yard server builds the Yard (Beginner/YardWorld) and, directly north of it, the
-- Yard's Keep arena: the real Crooked Suburb match map at the origin (Maps/MapLoader, as
-- workspace.Map). The Yard is a SOCIAL space with the Hub's exact player flow: it runs the one
-- shared same-server round host (Casual/HubCasualHost over Platform/HubCasualSession) with the
-- Yard's options, never a second implementation:
--
--   SOCIAL ──PLAY──▶ QUEUED / LOADOUT ──READY──▶ PLAYING (the arena) ──▶ POSTMATCH ──▶ SOCIAL
--
--   nobody is enrolled by anything but their own PLAY: no auto-queue, no auto-start, no
--   auto-requeue (Play Next is a press; after a progression moment only BACK TO THE YARD)
--
--   bodies       social in the Yard (CharacterService.prepareSocial: their monster on show, never an
--                actor, never hit, never scored), spawned at the Yard's arrivals (YardWorld
--                SpawnLocations); a round actor only while the player is in the round (the host)
--   displays     the four launch monsters stand at their Monster Hall doors as display bodies
--   doors        per player, on the client, from that player's own published roster
--   policy       Maps/Yard/YardFlow: a round that crossed a roster milestone (Level 2, 3, 4 or 5)
--                ends back in the social Yard so the moment is seen (the platform refuses a
--                graduate's PLAY itself)
--   graduation   server-authoritative: Platform/BeginnerRuntime.tick asks `release` for each
--                graduation-pending player once THEIR round is over (they are social again; other
--                players' rounds never hold them); the first ask begins their beat, published to
--                them alone in PlayerGui.SpkData.YardGraduation; walking into the open gate's
--                threshold (checked here) or the timeout releases them, and the platform sends them
--                to the Hub through the existing graduation hand-off.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local Loadout = require(Shared.Catalog.Loadout)
local Layout = require(Shared.Maps.Yard.Layout)
local YardFlow = require(Shared.Maps.Yard.YardFlow)
local YardGraduation = require(Shared.Maps.Yard.YardGraduation)
local Server = ServerScriptService:WaitForChild("Server")
local CharacterService = require(Server.Characters.CharacterService)
local HubCasualHost = require(Server.Casual.HubCasualHost)
local MapLoader = require(Server.Maps.MapLoader)
local PlayerData = require(Server.PlayerData)
local ProfileService = require(Server.Profile.ProfileService)
local PlatformSystem = require(Server.Systems.PlatformSystem)
local YardWorld = require(script.Parent.YardWorld)

local YardService = {}

YardService.ARENA_MAP = "crooked_suburb"
YardService.DATA_NAME = "YardGraduation" -- PlayerGui.SpkData.YardGraduation (own player only)
YardService.TICK_SECONDS = 0.2
-- Arena dressing this close to the Yard is cleared (the woods backdrop rings run through it).
YardService.CLEAR_RECT = table.freeze({ xMin = -84, xMax = 84, zMin = 116, zMax = 320 })

local graduation = YardGraduation.new()
local running = false
local published: { [number]: string } = {}
local levelAtEntry: { [number]: number } = {} -- the account level as the player's round began

local function serverNow(): number
	return workspace:GetServerTimeNow()
end

local function levelOf(userId: number): number?
	local profile = ProfileService.get(userId)
	return if profile then profile.Progression.Level else nil
end

-- Whether this player takes part in a round right now (anything but SOCIAL).
local function inRound(userId: number): boolean
	return HubCasualHost.stateOf(userId) ~= "social"
end

-- The Yard's rules on top of the shared flow (HubCasualSession.Policy over Maps/Yard/YardFlow).
-- (A graduate's PLAY is refused by the platform itself: Handlers/MatchHandlers, YardFlow.playBlock.)
local policy = {
	holdAfter = function(userId: number): boolean
		return YardFlow.holdNext(levelAtEntry[userId], levelOf(userId))
	end,
}

-- The woods backdrop of the arena runs through the Yard's ground: clear the pieces that stand in it.
local function clearArenaOverlap(arena: Instance)
	local r = YardService.CLEAR_RECT
	local cleared = 0
	for _, holder in { arena:FindFirstChild("Dressing"), arena:FindFirstChild("Ground") } do
		if not holder then
			continue
		end
		for _, child in holder:GetChildren() do
			if child:IsA("Model") then
				local at = child:GetPivot().Position
				if at.X >= r.xMin and at.X <= r.xMax and at.Z >= r.zMin and at.Z <= r.zMax then
					child:Destroy()
					cleared += 1
				end
			end
		end
	end
	if cleared > 0 then
		print(string.format("[Yard] cleared %d arena dressing piece(s) inside the Yard", cleared))
	end
end

local function publish(player: Player, now: number)
	local view = YardGraduation.view(graduation, player.UserId, now)
	-- `stage` and the beat's start are the signature: the times inside never change mid-beat.
	local signature = view.stage .. ":" .. tostring(view.startedAt)
	if published[player.UserId] ~= signature then
		published[player.UserId] = signature
		task.spawn(PlayerData.set, player, YardService.DATA_NAME, view)
	end
end

local function tick()
	local now = serverNow()
	for userId in graduation.beats do
		local player = Players:GetPlayerByUserId(userId)
		local character = player and player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			local at = root.Position
			if
				Layout.inGradThreshold(at.X, at.Z) and YardGraduation.cross(graduation, userId, now)
			then
				print(string.format("[Yard] %d walked through the Graduation Gate", userId))
			end
		end
	end
	for _, player in Players:GetPlayers() do
		local userId = player.UserId
		-- The level a round began at, for its progression moment (YardFlow.holdNext).
		local state = HubCasualHost.stateOf(userId)
		if state == "playing" then
			if levelAtEntry[userId] == nil then
				levelAtEntry[userId] = levelOf(userId)
			end
		elseif state ~= "postmatch" then
			levelAtEntry[userId] = nil
		end
		publish(player, now)
	end
end

-- The platform's port (Ports.BeginnerYard). Called by BeginnerRuntime.tick; never yields.
local port = {
	release = function(userId: number): boolean
		local now = serverNow()
		local fresh = graduation.beats[userId] == nil
		local released = YardGraduation.releaseFor(graduation, userId, inRound(userId), now)
		if fresh and graduation.beats[userId] then
			print(string.format("[Yard] graduation beat for %d: the gate opens", userId))
			local player = Players:GetPlayerByUserId(userId)
			if player then
				publish(player, now)
			end
		end
		return released
	end,
}

local function spawnDisplays(displays: { [string]: CFrame })
	for monster, at in displays do
		local loadout = Loadout.defaultFor(monster)
		if loadout then
			CharacterService.spawnDisplay("YardDisplay_" .. monster, monster, loadout.skin, at)
		end
	end
end

function YardService.isRunning(): boolean
	return running
end

function YardService.start()
	if running then
		return
	end
	running = true
	local existing = workspace:FindFirstChild("Map")
	if existing and existing:GetAttribute("MapId") ~= YardService.ARENA_MAP then
		existing:Destroy() -- a place file may carry an edit-time map; the Yard builds its own
	end
	local world = YardWorld.build()
	local arena = MapLoader.build(YardService.ARENA_MAP, {
		offset = Vector3.new(Layout.ARENA_OFFSET.x, Layout.ARENA_OFFSET.y, Layout.ARENA_OFFSET.z),
	})
	if arena then
		clearArenaOverlap(arena)
	else
		warn("[Yard] the Yard's Keep arena could not be built here: PLAY answers unavailable")
	end
	-- The display monsters need the gameplay template whether or not rounds can run.
	CharacterService.installTemplate()
	spawnDisplays(world.displays)
	PlatformSystem.setBeginnerYard(port)
	Players.PlayerRemoving:Connect(function(player: Player)
		YardGraduation.leave(graduation, player.UserId)
		published[player.UserId] = nil
		levelAtEntry[player.UserId] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(YardService.TICK_SECONDS)
			local ok, err = pcall(tick)
			if not ok then
				warn("[Yard] tick failed: " .. tostring(err))
			end
		end
	end)
	print(
		string.format(
			"[Yard] the Yard is up: a social space, %s arena at (%d, %d, %d), %d TEMP parts",
			YardService.ARENA_MAP,
			Layout.ARENA_OFFSET.x,
			Layout.ARENA_OFFSET.y,
			Layout.ARENA_OFFSET.z,
			world.tempCount
		)
	)
	if arena then
		-- The Hub's own same-server host with the Yard's arena and policy (it waits for the
		-- platform: PLAY is a platform intent). Social bodies from now on; no round until a PLAY.
		HubCasualHost.start({ label = "Yard", map = arena, policy = policy })
	end
end

return YardService
