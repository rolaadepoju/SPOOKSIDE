--!strict
-- Assembles the hero pumpkin template AFTER the developer has approved and performed the upload
-- (docs/art/objective/hero-pumpkin.md, "Import"). Run once in Roblox Studio, in Edit mode (command
-- bar or the Studio MCP), with the place open that you will save the template from.
--
-- Input: the 3D Importer's model for art/export/objective/SPK_HeroPumpkin_v2.fbx, left in
-- Workspace with its default name, and the three uploaded texture image ids below.
-- Output: ReplicatedStorage.ObjectiveArt.HeroPumpkin, the contract in
-- src/shared/Pumpkin/PumpkinVisual.luau: a Model whose WorldPivot is the ball centre, with Body and
-- Stem MeshParts, their SurfaceAppearances (the Body's carries the groove emissive mask), and the
-- Stem's StemBase attachment. Then save ObjectiveArt to assets/objective/ObjectiveArt.rbxmx and
-- mount it (ReplicatedStorage.ObjectiveArt) in default.project.json.
--
-- Numbers: assets/objective/hero_pumpkin.json (validation.parts / stemBaseFromBody, Roblox axes).

local IMAGES = {
	color = 0, -- art/textures/objective/SPK_HeroPumpkin_v2_Color.png
	roughness = 0, -- art/textures/objective/SPK_HeroPumpkin_v2_Roughness.png
	emissiveMask = 0, -- art/textures/objective/SPK_HeroPumpkin_v2_EmissiveMask.png
}
local BODY_CENTRE = Vector3.new(-0.088, -0.163, 0.041)
local STEM_CENTRE = Vector3.new(-0.174, 0.954, 0)
local STEM_BASE = Vector3.new(-0.09, 0.538, 0)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

for key, id in IMAGES do
	assert(id > 0, "fill in the uploaded image id for " .. key)
end
local imported = workspace:FindFirstChild("SPK_HeroPumpkin_v2")
assert(imported, "import art/export/objective/SPK_HeroPumpkin_v2.fbx into Workspace first")

local function find(suffix: string): MeshPart
	for _, d in imported:GetDescendants() do
		if d:IsA("MeshPart") and string.sub(d.Name, -#suffix) == suffix then
			return d
		end
	end
	error("no imported MeshPart ending in " .. suffix)
end

local function surface(part: MeshPart, emissive: boolean)
	for _, old in part:GetChildren() do
		if old:IsA("SurfaceAppearance") then
			old:Destroy()
		end
	end
	part.TextureID = ""
	local sa = Instance.new("SurfaceAppearance")
	sa.ColorMap = "rbxassetid://" .. IMAGES.color
	sa.RoughnessMap = "rbxassetid://" .. IMAGES.roughness
	if emissive then
		sa.EmissiveMaskContent = Content.fromUri("rbxassetid://" .. IMAGES.emissiveMask)
	end
	sa.EmissiveStrength = 0 -- NORMAL is cold; the presenter drives the Lit Fuse
	sa.EmissiveTint = Color3.new(1, 1, 1)
	sa.Parent = part
end

local function prepare(part: MeshPart, name: string, centre: Vector3): MeshPart
	local copy = part:Clone()
	copy.Name = name
	copy.CFrame = CFrame.new(centre)
	copy.Anchored = true
	copy.CanCollide = false
	copy.CanQuery = false
	copy.CanTouch = false
	copy.Massless = true
	copy.CastShadow = true
	return copy
end

local model = Instance.new("Model")
model.Name = "HeroPumpkin"
local body = prepare(find("_Body"), "Body", BODY_CENTRE)
surface(body, true)
body.Parent = model
local stem = prepare(find("_Stem"), "Stem", STEM_CENTRE)
surface(stem, false)
local base = Instance.new("Attachment")
base.Name = "StemBase"
base.Position = STEM_BASE - STEM_CENTRE
base.Parent = stem
stem.Parent = model
model.WorldPivot = CFrame.new() -- the ball centre
model:SetAttribute("Source", "SPK_HeroPumpkin_v2")
model:SetAttribute("Manifest", "assets/objective/hero_pumpkin.json")

local folder = ReplicatedStorage:FindFirstChild("ObjectiveArt") or Instance.new("Folder")
folder.Name = "ObjectiveArt"
local old = folder:FindFirstChild("HeroPumpkin")
if old then
	old:Destroy()
end
model.Parent = folder
folder.Parent = ReplicatedStorage
print("[HeroPumpkin] template assembled at ReplicatedStorage.ObjectiveArt.HeroPumpkin")
