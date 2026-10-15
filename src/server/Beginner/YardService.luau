--!strict
-- The Beginner place's world and its rounds (docs/architecture/THE_YARD.md). A Beginner server
-- builds THE YARD (Beginner/YardWorld) and, directly north of it, the Beginner Keep arena: the real
-- Crooked Suburb match map at the origin (Maps/MapLoader, as workspace.Map). It then runs the one
-- shared match runtime over that arena (Match/MatchRuntime, the local host: everyone present plays,
-- rounds repeat through Match/MatchCycle). Nothing about the match contracts changes; this module
-- only decides where bodies stand between rounds and runs the graduation beat.
--
--   bodies       between rounds (Waiting, Loadout, Closed) bodies spawn and respawn in the Yard; from
--                the lock to the rewards in the arena (Maps/Yard/Layout.zoneFor). The match service
--                places everyone on the arena's starts at Loading as always; at Closed this module
--                brings everyone back into the Yard (the pumpkin goes home first).
--   displays     the four launch monsters stand at their Monster Hall doors as display bodies
--                (CharacterService.spawnDisplay: never actors, never hit, never scored).
--   doors        per player, on the client, from that player's own published roster
--                (Presentation/Cinematic/YardPresentation over Shared/Maps/Yard/DoorState).
--   graduation   server-authoritative: Platform/BeginnerRuntime.tick asks `release` for each
--                graduation-pending player once no round is in play; the first ask begins their
--                beat (Maps/Yard/YardGraduation), published to them alone in
--                PlayerGui.SpkData.YardGraduation; walking into the open gate's threshold (checked
--                here, on the server) or the timeout releases them, and the platform sends them to
--                the Hub through the existing graduation hand-off (purpose `graduation`, the
--                `graduation` push, the Hub's sequence and `graduation.complete`).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local Loadout = require(Shared.Catalog.Loadout)
local Objective = require(Shared.Gameplay.Objective)
local Simulation = require(Shared.Gameplay.Simulation)
local Layout = require(Shared.Maps.Yard.Layout)
local YardGraduation = require(Shared.Maps.Yard.YardGraduation)
local MatchMapRules = require(Shared.Matchmaking.MatchMapRules)
local ModeCatalog = require(Shared.Modes.ModeCatalog)
local Server = ServerScriptService:WaitForChild("Server")
local CharacterService = require(Server.Characters.CharacterService)
local MapLoader = require(Server.Maps.MapLoader)
local MatchRuntime = require(Server.Match.MatchRuntime)
local PlayerData = require(Server.PlayerData)
local PlatformSystem = require(Server.Systems.PlatformSystem)
local YardWorld = require(script.Parent.YardWorld)

local YardService = {}

YardService.ARENA_MAP = "crooked_suburb"
YardService.DATA_NAME = "YardGraduation" -- PlayerGui.SpkData.YardGraduation (own player only)
YardService.TICK_SECONDS = 0.2
YardService.PLATFORM_WAIT = 30 -- seconds a Beginner server waits for the platform (live config)
-- Arena dressing this close to the Yard is cleared (the woods backdrop rings run through it).
YardService.CLEAR_RECT = table.freeze({ xMin = -84, xMax = 84, zMin = 116, zMax = 320 })

local graduation = YardGraduation.new()
local running = false
local published: { [number]: string } = {}
local spawnIndex = 0

local function serverNow(): number
	return workspace:GetServerTimeNow()
end

local function phase(): string?
	local folder = ReplicatedStorage:FindFirstChild("MatchState")
	local value = folder and folder:GetAttribute("Phase")
	return if typeof(value) == "string" then value else nil
end

local function nextYardSpawn(): CFrame
	spawnIndex += 1
	return YardWorld.spawnFrame(spawnIndex)
end

-- The arena's spawn rules, wrapped: the arena while a round is in play, the Yard otherwise.
local function adjustSpawns(world: Simulation.World)
	local arenaSpawn = world.spawnFor
	local arenaRespawn = world.respawnFor or arenaSpawn
	world.spawnFor = function(id: number): CFrame
		return if Layout.zoneFor(phase()) == "arena" then arenaSpawn(id) else nextYardSpawn()
	end
	world.respawnFor = function(id: number): CFrame
		return if Layout.zoneFor(phase()) == "arena" then arenaRespawn(id) else nextYardSpawn()
	end
end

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

-- Players a round needs: the canonical mode minimum, the private dev universe's declared test
-- value (MatchMapRules), and 1 in an unconfigured Studio session so one developer can play.
local function applyMinPlayers(arena: Instance)
	local mode = ModeCatalog.get("keep_the_pumpkin")
	if not mode then
		return
	end
	local server = PlatformSystem.server()
	local minimum = if server
		then MatchMapRules.minPlayers(mode, "Casual", server.live)
		elseif PlatformSystem.role() == nil and RunService:IsStudio() then 1
		else mode.minPlayers
	if minimum < mode.minPlayers then
		arena:SetAttribute("DevMinPlayers", minimum)
	end
end

-- After a round: the pumpkin goes home, and every body comes back into the Yard.
local function returnToYard()
	if Objective.holderId() ~= 0 then
		Objective.reset(time())
	end
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if character and root and root:IsA("BasePart") then
			character:PivotTo(nextYardSpawn())
			root.AssemblyLinearVelocity = Vector3.zero
		end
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
		publish(player, now)
	end
end

-- The platform's port (Ports.BeginnerYard). Called by BeginnerRuntime.tick; never yields.
local port = {
	release = function(userId: number): boolean
		local now = serverNow()
		local fresh = graduation.beats[userId] == nil
		local released = YardGraduation.release(graduation, userId, phase(), now)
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
	if PlatformSystem.role() ~= nil then
		-- The round's player minimum rides on the platform's live config: wait for it.
		local waited = 0
		while not PlatformSystem.server() and waited < YardService.PLATFORM_WAIT do
			waited += task.wait(0.25)
		end
	end
	local existing = workspace:FindFirstChild("Map")
	if existing and existing:GetAttribute("MapId") ~= YardService.ARENA_MAP then
		existing:Destroy() -- a place file may carry an edit-time map; the Beginner builds its own
	end
	local world = YardWorld.build()
	local arena = MapLoader.build(YardService.ARENA_MAP, {
		offset = Vector3.new(Layout.ARENA_OFFSET.x, Layout.ARENA_OFFSET.y, Layout.ARENA_OFFSET.z),
	})
	if not arena then
		warn("[Yard] the Beginner Keep arena could not be built here: the Yard has no rounds")
		return
	end
	clearArenaOverlap(arena)
	applyMinPlayers(arena)
	MatchRuntime.mount(arena, nil, nil, adjustSpawns)
	MatchRuntime.bindBodies(function()
		return "actor"
	end)
	spawnDisplays(world.displays)
	PlatformSystem.setBeginnerYard(port)

	local function onPhase()
		local current = phase()
		if not YardGraduation.outsideRound(current) then
			YardGraduation.roundStarted(graduation)
		end
		if current == "Closed" then
			returnToYard()
		end
	end
	task.spawn(function()
		local folder = ReplicatedStorage:WaitForChild("MatchState", 30)
		if folder then
			folder:GetAttributeChangedSignal("Phase"):Connect(onPhase)
		else
			warn("[Yard] no MatchState: the match runtime did not start")
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		YardGraduation.leave(graduation, player.UserId)
		published[player.UserId] = nil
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
			"[Yard] Beginner Yard running: %s arena at %s, %d TEMP parts in the Yard",
			YardService.ARENA_MAP,
			string.format(
				"(%d, %d, %d)",
				Layout.ARENA_OFFSET.x,
				Layout.ARENA_OFFSET.y,
				Layout.ARENA_OFFSET.z
			),
			world.tempCount
		)
	)
end

return YardService
