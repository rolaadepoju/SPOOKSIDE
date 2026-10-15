--!strict
-- Map art and gameplay collision stay separate (art-bible §17): invisible layout parts are the
-- collision, kit meshes are visual. Large kit pieces (buildings, the tower, trees) must still
-- occlude the default camera, and Poppercam only pulls in front of opaque CanCollide parts and
-- casts its rays in the Default group. So those meshes keep CanCollide on in the MapOccluder
-- group, which collides with Default (camera rays, the pumpkin) and never with characters,
-- ragdolls or itself. Every other mesh has no collision and no queries.
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MapLayout = require(ReplicatedStorage.Shared.Maps.MapLayout)

local MapVisuals = {}

MapVisuals.OCCLUDER_GROUP = MapLayout.OCCLUDER_GROUP

-- Idempotent. Groups registered later collide with MapOccluder by default, so the server calls
-- this again after registering its own groups (GameplaySystem).
function MapVisuals.registerGroups()
	local group = MapVisuals.OCCLUDER_GROUP
	if not PhysicsService:IsCollisionGroupRegistered(group) then
		PhysicsService:RegisterCollisionGroup(group)
	end
	for _, other in PhysicsService:GetRegisteredCollisionGroups() do
		PhysicsService:CollisionGroupSetCollidable(group, other.name, other.name == "Default")
	end
end

-- Makes a placed kit model visual-only: anchored, untouchable, an occluder or collision-free.
function MapVisuals.prepare(model: Instance, occluder: boolean)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanTouch = false
			part.CanCollide = occluder
			part.CanQuery = occluder
			part.CollisionGroup = if occluder then MapVisuals.OCCLUDER_GROUP else "Default"
		end
	end
end

return table.freeze(MapVisuals)
