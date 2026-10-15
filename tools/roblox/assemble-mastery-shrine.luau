--!strict
-- Assembles ReplicatedStorage.MasteryKit AFTER the developer has approved and performed the mesh
-- import under RolaWorks (docs/art/mastery/mastery-shrine.md, "Import"). Run once in Roblox
-- Studio, Edit mode (command bar or the Studio MCP), in the place you will save the kit from.
--
-- Input, all imported into Workspace under their default names:
--   art/export/mastery/MASTERY_Shrine.fbx  with "Set Pivot to Scene Origin" (14 MeshParts)
--   art/export/mastery/MASTERY_Wick.fbx    (1 MeshPart)
--   art/export/mastery/MASTERY_Flame.fbx   (1 MeshPart)
-- and ServerStorage.MapKit (any pass-1 Crooked Suburb kit mesh carries the uploaded kit atlas
-- SurfaceAppearance to copy).
-- Output: the contract in src/shared/UX/MasteryShrineView.luau: Folder MasteryKit with Model
-- MasteryShrine (PrimaryPart Mantle; MeshParts Mantle, Rear, MoonGlass, Seal, Candle01-10) and the
-- MeshParts CandleWick and CandleFlame. The kit atlas goes on Mantle, Rear, Seal and CandleWick;
-- MoonGlass, CandleFlame and the candles carry no SurfaceAppearance (runtime colours them). Every
-- part Anchored, no collision, no queries, no shadows. Then save MasteryKit to
-- assets/mastery/MasteryKit.rbxmx and mount it at ReplicatedStorage.MasteryKit in
-- default.project.json (and the test places that mount Top3Kit).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local SHRINE = {
	"Mantle",
	"Rear",
	"MoonGlass",
	"Seal",
	"Candle01",
	"Candle02",
	"Candle03",
	"Candle04",
	"Candle05",
	"Candle06",
	"Candle07",
	"Candle08",
	"Candle09",
	"Candle10",
}
local ATLAS_ON = { Mantle = true, Rear = true, Seal = true, CandleWick = true }

local atlas: SurfaceAppearance? = nil
local mapKit = ServerStorage:FindFirstChild("MapKit")
for _, d in (if mapKit then mapKit:GetDescendants() else {}) do
	if d:IsA("SurfaceAppearance") then
		atlas = d
		break
	end
end
assert(atlas, "ServerStorage.MapKit has no kit SurfaceAppearance to copy")

local function find(container: Instance, name: string): MeshPart
	local found: MeshPart? = nil
	for _, d in container:GetDescendants() do
		if d:IsA("MeshPart") and string.sub(d.Name, -#name - 8) == "MASTERY_" .. name then
			found = d
		end
	end
	if not found and container:IsA("MeshPart") then
		found = container
	end
	assert(found, "no imported MeshPart MASTERY_" .. name)
	return found :: MeshPart
end

local function prepare(part: MeshPart, name: string)
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.TextureID = ""
	for _, old in part:GetChildren() do
		if old:IsA("SurfaceAppearance") then
			old:Destroy()
		end
	end
	if ATLAS_ON[name] then
		(atlas :: SurfaceAppearance):Clone().Parent = part
	end
end

local imported = workspace:FindFirstChild("MASTERY_Shrine")
assert(imported, "import art/export/mastery/MASTERY_Shrine.fbx into Workspace first")
local wickModel = workspace:FindFirstChild("MASTERY_Wick")
local flameModel = workspace:FindFirstChild("MASTERY_Flame")
assert(wickModel and flameModel, "import MASTERY_Wick.fbx and MASTERY_Flame.fbx into Workspace too")

local model = Instance.new("Model")
model.Name = "MasteryShrine"
for _, name in SHRINE do
	local part = find(imported, name)
	prepare(part, name)
	part.Parent = model -- world positions kept: the code finds the pivot from Mantle's centre
end
model.PrimaryPart = model:FindFirstChild("Mantle") :: MeshPart

local wick = find(wickModel, "Wick")
prepare(wick, "CandleWick")
local flame = find(flameModel, "Flame")
prepare(flame, "CandleFlame")

local folder = ReplicatedStorage:FindFirstChild("MasteryKit") or Instance.new("Folder")
folder.Name = "MasteryKit"
for _, old in folder:GetChildren() do
	old:Destroy()
end
model.Parent = folder
wick.Parent = folder
flame.Parent = folder
folder.Parent = ReplicatedStorage
imported:Destroy()
if wickModel ~= wick then
	wickModel:Destroy()
end
if flameModel ~= flame then
	flameModel:Destroy()
end
print("MasteryKit assembled: save it to assets/mastery/MasteryKit.rbxmx")
