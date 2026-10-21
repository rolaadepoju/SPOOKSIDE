--!strict
-- A Custom session's next mode and map on its reserved Match server (docs/modes/CUSTOM_MATCHES.md):
-- the runtime side of a host's change (Platform/Ports.CustomRounds). The platform plans the change
-- and records it (Platform/CustomLobbyHost); this builds the new map beside the one in play,
-- then hands both to the one match runtime, exactly as a Hub's rotation does between rounds
-- (Casual/HubCasualHost): MatchService swaps the map and stages the mode when its fresh round
-- begins, and the old map is destroyed there (one detailed map in memory once the swap is done).
--
-- Only ever between rounds: the platform refuses a change outside its lobby, and
-- MatchService.restageCustom refuses one mid-round.

local Players = game:GetService("Players")

local Server = script.Parent.Parent
local MapLoader = require(Server.Maps.MapLoader)
local Ports = require(Server.Platform.Ports)
local MatchRuntime = require(script.Parent.MatchRuntime)
local MatchService = require(script.Parent.MatchService)

local CustomRounds = {}

-- Where a new map is built: two regions far from the first map (built at the origin) and from
-- each other, used in turn, so a new map never overlaps the one it replaces.
CustomRounds.REGIONS = table.freeze({ Vector3.new(4096, 0, 4096), Vector3.new(4096, 0, 0) })
CustomRounds.RETIRING = "MapRetiring"

local prepared: Instance? = nil
local region = 0

-- Drops a built map that will not be played; the map in play keeps its name.
local function discard()
	local map = prepared
	prepared = nil
	if map then
		map:Destroy()
		local old = workspace:FindFirstChild(CustomRounds.RETIRING)
		if old then
			old.Name = "Map"
		end
	end
end

local function currentMapId(): string?
	local map = MatchService.currentMap()
	local id = map and map:GetAttribute("MapId")
	return if typeof(id) == "string" then id else nil
end

local function prepare(_modeId: string, mapId: string): (boolean, string?)
	discard()
	if currentMapId() == mapId then
		return true, nil -- same map: only the mode is staged anew
	end
	if not MapLoader.canBuild(mapId) then
		return false, "mapUnavailable"
	end
	local old = workspace:FindFirstChild("Map")
	if old then
		old.Name = CustomRounds.RETIRING
	end
	region = region % #CustomRounds.REGIONS + 1
	local ok, map = pcall(MapLoader.build, mapId, { offset = CustomRounds.REGIONS[region] })
	if not ok or not map then
		if old then
			old.Name = "Map"
		end
		warn(string.format("[Custom] %s could not be built here: %s", mapId, tostring(map)))
		return false, "mapUnavailable"
	end
	MatchRuntime.prepare(map)
	prepared = map
	return true, nil
end

local function commit(modeId: string): boolean
	local map = prepared
	prepared = nil
	MatchService.prepareNext(modeId, map)
	if not MatchService.restageCustom() then
		return false
	end
	if map then
		-- Bodies stood on the old map: everyone respawns on the new one (MatchRuntime.bindBodies
		-- dresses them; the simulation places them on its safe spawns).
		for _, player in Players:GetPlayers() do
			task.spawn(function()
				player:LoadCharacter()
			end)
		end
	end
	print(string.format("[Custom] lobby now plays %s on %s", modeId, tostring(currentMapId())))
	return true
end

function CustomRounds.port(): Ports.CustomRounds
	return {
		prepare = prepare,
		commit = commit,
		discard = discard,
	}
end

return table.freeze(CustomRounds)
