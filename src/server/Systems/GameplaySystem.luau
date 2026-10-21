--!strict
-- Starts this place's gameplay through the one shared match runtime (Match/MatchRuntime), by place
-- role (docs/architecture/HUB_HOSTED_CASUAL.md), never because a map exists:
--   * Hub: hosts its own public Casual rotation (Casual/HubCasualHost). Only players who press PLAY
--     take part; everyone else stays a social body in the plaza.
--   * Match: a dedicated server (Ranked, Custom) builds the map its reservation names (Maps/MapLoader)
--     and never plays any other.
--   * Beginner: THE YARD (Beginner/YardService, docs/architecture/THE_YARD.md) builds the Yard and
--     the Beginner Keep arena (Crooked Suburb via Maps/MapLoader) and runs consecutive local Keep
--     rounds in the arena. Everyone on the server plays. In an unconfigured Studio session, set the
--     workspace attribute `DevYard` = true to build the Yard the same way.
--   * Places outside PlaceConfig: the map a place script provides (`workspace.Map`, see
--     Gameplay/MapWorld); dormant without one. Everyone on the server plays.
--   * Tutorial: The First Knock (Tutorial/FirstKnockService) builds its own world and runs the real
--     simulation without a match: one solo runner, no match service, no settlement.
--   * Router: no gameplay.

local Server = script.Parent.Parent
local CustomRounds = require(Server.Match.CustomRounds)
local FirstKnockService = require(Server.Tutorial.FirstKnockService)
local HubCasualHost = require(Server.Casual.HubCasualHost)
local MapLoader = require(Server.Maps.MapLoader)
local MatchRuntime = require(Server.Match.MatchRuntime)
local PlaceDirectory = require(Server.Platform.PlaceDirectory)
local PlatformSystem = require(script.Parent.PlatformSystem)
local YardService = require(Server.Beginner.YardService)
local RunService = game:GetService("RunService")

local GameplaySystem = {}

local MAP_NAME = "Map"
local MAP_WAIT = 5 -- seconds; a dev or map-loading script may still be placing the map
local IDENTITY_WAIT = 40 -- seconds a Match server waits for its directory entry

-- A Match server's map: the one its directory entry names, built by the production loader. Nil
-- when this server is not a registered match (Studio, a stray public server) or the map cannot be
-- built here; no match runs then and admission sends arrivals back to the Hub.
local function reservedMap(): Instance?
	local waited = 0
	while waited < IDENTITY_WAIT do
		local server = PlatformSystem.server()
		local match = server and server.match
		if match then
			local mapId = match.entry.mapId
			local map = MapLoader.build(mapId)
			print(
				string.format(
					"[Gameplay] Match place: reserved map %s %s",
					mapId,
					if map then "built" else "could not be built"
				)
			)
			if not map then
				PlatformSystem.declineMatch("reserved map " .. mapId .. " could not be built here")
			end
			return map
		end
		waited += task.wait(0.5)
	end
	print("[Gameplay] Match place without a registered match: no map, no match")
	PlatformSystem.declineMatch("no registered match")
	return nil
end

function GameplaySystem.start()
	local role = PlatformSystem.role()
	if PlaceDirectory.hostsPublicCasual(role) then
		HubCasualHost.start()
		return
	end
	if PlaceDirectory.runsTutorial(role) then
		FirstKnockService.start()
		return
	end
	if
		role == "Beginner"
		or (role == nil and RunService:IsStudio() and workspace:GetAttribute("DevYard") == true)
	then
		YardService.start()
		return
	end
	-- The place role decides (Platform/PlaceDirectory.runsMatchRuntime), never the map: a Router
	-- with map-like geometry must not become a match place.
	if not PlaceDirectory.runsMatchRuntime(role) then
		print(string.format("[Gameplay] %s place: no match runtime", tostring(role)))
		return
	end
	local map = if role == "Match"
		then reservedMap()
		else workspace:WaitForChild(MAP_NAME, MAP_WAIT)
	if not map then
		print("[Gameplay] no workspace.Map in this place; gameplay stays idle")
		return
	end
	MatchRuntime.mount(map)
	MatchRuntime.bindBodies(function()
		return "actor"
	end)
	-- A Custom session's host may change the mode and map between rounds (Match/CustomRounds).
	local server = PlatformSystem.server()
	if role == "Match" and server and server.match and server.match.custom then
		PlatformSystem.setCustomRounds(CustomRounds.port())
	end
end

return GameplaySystem
