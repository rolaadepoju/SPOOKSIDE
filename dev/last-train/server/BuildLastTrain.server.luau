--!strict
-- DEV ONLY: builds LAST TRAIN (workspace.Map) for last-train.project.json through the production
-- loader (Server/Maps/MapLoader -> LastTrainBuilder). The kit is not imported yet, so the map is a
-- correct greybox: real collision for both variants, every visible piece marked TEMP (attribute
-- TempArt, name prefix TEMP_). Drop the imported kit templates into
-- assets/environment/last_train/kit (ServerStorage.LastTrainKit) and they replace the greybox
-- piece by piece.
--
-- KEEP THE PUMPKIN is the default. To test CAPTURE THE PUMPKIN set the Workspace attribute DevMode to
-- "capture_the_pumpkin" (in last-train.project.json under Workspace.$attributes, or in Studio before
-- Play); Match/MatchService honours it on this unconfigured Studio place only, and the map carries
-- both marker sets (CaptureHome 1/2, teamA/teamB spawns, 16 ffa spawns).

local ServerScriptService = game:GetService("ServerScriptService")

local Server = ServerScriptService:WaitForChild("Server")
local MapLoader = require(Server:WaitForChild("Maps"):WaitForChild("MapLoader"))

local map = MapLoader.build("last_train", { dev = true })
assert(map, "last_train did not build: see the [LastTrainBuilder] warnings above")
print(
	string.format(
		"[LastTrain] dev map ready, mode %s",
		tostring(map:GetAttribute("DevMode") or "keep_the_pumpkin")
	)
)
