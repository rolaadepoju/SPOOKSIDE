--!strict
-- Greybox/spike compatibility facade over the production gameplay simulation
-- (src/shared/Gameplay/Simulation, mounted at ReplicatedStorage.Shared). The proven greybox Sim
-- was migrated there on 2026-10-12; this module only supplies the greybox arena as the World
-- (floor, out of bounds, eight-slot ring spawns, the "SpikeInput" context and test monster keys)
-- so the greybox and character-spike harnesses keep their API: init(), getActors(), stats, mode…

local Simulation = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("Gameplay")
		:WaitForChild("Simulation")
)
local SimConfig = require(script.Parent.SimConfig)

-- The greybox arena's ring of spawn points (test harness geometry, not production spawning).
local function spawnFor(id: number): CFrame
	local angle = (id % 8) * (math.pi / 4)
	local origin = SimConfig.ARENA_ORIGIN
	local pos = origin + Vector3.new(math.cos(angle) * 30, 5, math.sin(angle) * 30)
	return CFrame.lookAt(pos, Vector3.new(origin.X, pos.Y, origin.Z))
end

local Sim = table.clone(Simulation)

Sim.spawnFor = spawnFor

function Sim.init()
	Simulation.init({
		floorY = SimConfig.ARENA_ORIGIN.Y,
		oobDepth = SimConfig.OOB_DEPTH,
		spawnFor = spawnFor,
		inputContext = "SpikeInput",
		debugMonsterKeys = SimConfig.MONSTERS,
	})
end

return Sim
