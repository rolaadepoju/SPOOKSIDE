--!strict
-- Runs the gameplay simulation on this client for its own character (Server Authority prediction).
-- Dormant without a production map, like GameplaySystem on the server. A Hub builds its public
-- Casual map after it starts, so the wait is generous; the client simulates only its own actor
-- (a social body is never one).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Gameplay = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Gameplay")
local MapWorld = require(Gameplay:WaitForChild("MapWorld"))
local Simulation = require(Gameplay:WaitForChild("Simulation"))

local GameplayController = {}

function GameplayController.start()
	-- StreamingEnabled: the map container may arrive shortly after the client starts.
	local map = workspace:WaitForChild("Map", 60)
	if not map then
		return
	end
	Simulation.init(MapWorld.fromMap(map, "keep_the_pumpkin"))
end

return GameplayController
