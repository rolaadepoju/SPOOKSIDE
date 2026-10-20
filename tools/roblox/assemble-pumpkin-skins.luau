--!strict
-- Assembles the three pumpkin skin templates AFTER the developer has approved and performed the
-- texture upload (docs/art/objective/pumpkin-skins.md). Run once in Roblox Studio, in Edit mode
-- (command bar or the Studio MCP), in a place that already has ReplicatedStorage.ObjectiveArt.HeroPumpkin
-- (mount assets/objective/ObjectiveArt.rbxmx).
--
-- The skins share the hero pumpkin's geometry exactly (same Body and Stem meshes, same UVs, same
-- StemBase), so each skin template is a clone of HeroPumpkin whose two SurfaceAppearances point at
-- the skin's own three uploaded images. Nothing here needs a new mesh upload. (If the lead prefers
-- to import the FBX files instead, build the Model like assemble-hero-pumpkin.luau and name it
-- PumpkinSkin_<Name>.)
--
-- Fill in the image ids (Images, uploaded under RolaWorks), run, check ownership with
-- tools/roblox/audit-asset-ownership.luau, then Save ObjectiveArt to assets/objective/ObjectiveArt.rbxmx
-- and flip the three catalog rows (Catalog/LaunchCatalog, pumpkinSkin) from IN_PROGRESS to FINAL.

local IMAGES: { [string]: { color: number, roughness: number, emissiveMask: number } } = {
	-- art/textures/objective/SPK_PumpkinSkin_<Name>_{Color,Roughness,EmissiveMask}.png
	PumpkinSkin_Tallow = { color = 0, roughness = 0, emissiveMask = 0 },
	PumpkinSkin_Inkwell = { color = 0, roughness = 0, emissiveMask = 0 },
	PumpkinSkin_Patchwork = { color = 0, roughness = 0, emissiveMask = 0 },
}

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local folder = ReplicatedStorage:FindFirstChild("ObjectiveArt")
assert(
	folder,
	"ReplicatedStorage.ObjectiveArt is missing: mount assets/objective/ObjectiveArt.rbxmx"
)
local hero = folder:FindFirstChild("HeroPumpkin")
assert(hero and hero:IsA("Model"), "ObjectiveArt.HeroPumpkin is missing")

local function retexture(
	part: Instance,
	ids: { color: number, roughness: number, emissiveMask: number },
	emissive: boolean
)
	local sa = part:FindFirstChildWhichIsA("SurfaceAppearance")
	assert(sa, part.Name .. " has no SurfaceAppearance")
	sa.ColorMap = "rbxassetid://" .. ids.color
	sa.RoughnessMap = "rbxassetid://" .. ids.roughness
	if emissive then
		sa.EmissiveMaskContent = Content.fromUri("rbxassetid://" .. ids.emissiveMask)
	end
	sa.EmissiveStrength = 0 -- NORMAL is cold; the presenter drives the Lit Fuse
end

for name, ids in IMAGES do
	for key, id in ids do
		assert(id > 0, "fill in the uploaded image id for " .. name .. "." .. key)
	end
	local old = folder:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local skin = hero:Clone()
	skin.Name = name
	retexture(skin:WaitForChild("Body"), ids, true)
	retexture(skin:WaitForChild("Stem"), ids, false)
	skin:SetAttribute("Manifest", "assets/objective/pumpkin_skins.json")
	skin.Parent = folder
	print("[PumpkinSkins] assembled ReplicatedStorage.ObjectiveArt." .. name)
end
