--!strict
-- Assembles ReplicatedStorage.Top3Kit.Top3Stage AFTER the developer has approved and performed the
-- mesh upload (docs/art/top3/top3-stage.md, "Import"). Run once in Roblox Studio, Edit mode
-- (command bar or the Studio MCP), in the place you will save the kit from.
--
-- Input: the 3D Importer's model for art/export/top3/TOP3_Stage.fbx, imported with "Set Pivot to
-- Scene Origin" and left in Workspace under its default name, and ServerStorage.MapKit (any pass-1
-- Crooked Suburb kit mesh carries the uploaded kit atlas SurfaceAppearance to copy).
-- Output: the contract in src/shared/UX/Top3StageView.luau: Model Top3Stage, PrimaryPart Floor,
-- MeshParts Floor, Backdrop, Plinth1-3, Arch, Lanterns, Candles, and on Floor the Attachments
-- StageOrigin (the stage pivot) and Place1-3 (plinth tops, yawed toward the centre). Then save
-- Top3Kit to assets/top3/Top3Kit.rbxmx and mount it at ReplicatedStorage.Top3Kit in
-- default.project.json.
--
-- Numbers: assets/top3/stage.json "places" (Roblox model space from the pivot).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local PLACES = {
	Place1 = { top = Vector3.new(-0.16, 6.0, 0), yaw = 0 },
	Place2 = { top = Vector3.new(7.999, 4.6, 0.776), yaw = 7 },
	Place3 = { top = Vector3.new(-7.978, 3.6, 0.775), yaw = -8 },
}
local NAMES =
	{ "Floor", "Backdrop", "Plinth1", "Plinth2", "Plinth3", "Arch", "Lanterns", "Candles" }

local imported = workspace:FindFirstChild("TOP3_Stage")
assert(
	imported and imported:IsA("Model"),
	"import art/export/top3/TOP3_Stage.fbx into Workspace first"
)
-- The importer's pivot keeps Blender's Z-up rotation (its LookVector points up): keep its position
-- (the scene origin: deck centre on the ground) on world axes, front -Z.
local pivot = CFrame.new(imported:GetPivot().Position)

local atlas: SurfaceAppearance? = nil
local kit = ServerStorage:FindFirstChild("MapKit")
for _, d in (if kit then kit:GetDescendants() else {}) do
	if d:IsA("SurfaceAppearance") then
		atlas = d
		break
	end
end
assert(atlas, "ServerStorage.MapKit has no kit SurfaceAppearance to copy")

local model = Instance.new("Model")
model.Name = "Top3Stage"
for _, name in NAMES do
	local part: MeshPart? = nil
	for _, d in imported:GetDescendants() do
		if d:IsA("MeshPart") and string.sub(d.Name, -#name - 5) == "TOP3_" .. name then
			part = d
		end
	end
	assert(part, "no imported MeshPart TOP3_" .. name)
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.TextureID = ""
	for _, old in part:GetChildren() do
		if old:IsA("SurfaceAppearance") then
			old:Destroy()
		end
	end
	atlas:Clone().Parent = part
	part.Parent = model
end
local floor = model:FindFirstChild("Floor") :: MeshPart
model.PrimaryPart = floor
floor.PivotOffset = floor.CFrame:Inverse() * pivot -- with a PrimaryPart, the pivot lives here
local function attach(name: string, cf: CFrame)
	local a = Instance.new("Attachment")
	a.Name = name
	a.Parent = floor -- parent first: WorldCFrame is only world-relative once parented
	a.WorldCFrame = pivot * cf
end
attach("StageOrigin", CFrame.identity)
for name, p in PLACES do
	attach(name, CFrame.new(p.top) * CFrame.Angles(0, math.rad(p.yaw), 0))
end
local folder = ReplicatedStorage:FindFirstChild("Top3Kit") or Instance.new("Folder")
folder.Name = "Top3Kit"
local old = folder:FindFirstChild("Top3Stage")
if old then
	old:Destroy()
end
model.Parent = folder
folder.Parent = ReplicatedStorage
imported:Destroy()
print("Top3Kit.Top3Stage assembled: save Top3Kit to assets/top3/Top3Kit.rbxmx")
