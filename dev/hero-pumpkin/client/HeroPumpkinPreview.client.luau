--!strict
-- DEV ONLY (hero-pumpkin-preview.project.json): builds the v2 hero pumpkin on this client from the
-- Blender export (HeroPumpkinPreviewData, tools/blender/objective/export_pumpkin_preview_luau.py)
-- with EditableMesh and EditableImage, and hands it to the shared presenter
-- (PumpkinPresenter.useDevPreview). It lets Studio verify the real mesh's scale, carry poses,
-- tumble and Lit Fuse beats with NO asset upload. Never mounted in production; Studio only.
-- It has no SurfaceAppearance, so the emissive seams don't show here (the Blender renders cover
-- them); the Fuse light, squash, burst and respawn beats do.

local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

if not RunService:IsStudio() then
	return
end

type PartData = { centre: { number }, verts: { number }, tris: { number }, uvs: { number } }

local data = require(script.Parent:WaitForChild("HeroPumpkinPreviewData")) :: any
local client = (Players.LocalPlayer :: Player):WaitForChild("PlayerScripts"):WaitForChild("Client")
local presenter = require(
	client:WaitForChild("Presentation"):WaitForChild("Objective"):WaitForChild("PumpkinPresenter")
) :: any

local image: EditableImage? = nil

local function texture(): EditableImage?
	if image then
		return image
	end
	local size = data.texture.size :: number
	local hex = data.texture.hex :: string
	local pixels = buffer.create(size * size * 4)
	for i = 0, size * size - 1 do
		local at = i * 6 + 1
		buffer.writeu8(pixels, i * 4, tonumber(string.sub(hex, at, at + 1), 16) :: number)
		buffer.writeu8(pixels, i * 4 + 1, tonumber(string.sub(hex, at + 2, at + 3), 16) :: number)
		buffer.writeu8(pixels, i * 4 + 2, tonumber(string.sub(hex, at + 4, at + 5), 16) :: number)
		buffer.writeu8(pixels, i * 4 + 3, 255)
	end
	local ok, created = pcall(function()
		return AssetService:CreateEditableImage({ Size = Vector2.new(size, size) })
	end)
	if not ok or not created then
		warn("[DevHeroPumpkin] EditableImage unavailable: " .. tostring(created))
		return nil
	end
	created:WritePixelsBuffer(Vector2.zero, Vector2.new(size, size), pixels)
	image = created
	return created
end

local function meshPart(name: string, part: PartData): MeshPart
	local em = AssetService:CreateEditableMesh()
	local verts = part.verts
	local ids = table.create(#verts // 3)
	for i = 1, #verts // 3 do
		ids[i] = em:AddVertex(Vector3.new(verts[i * 3 - 2], verts[i * 3 - 1], verts[i * 3]))
	end
	local white = (em :: any):AddColor(Color3.new(1, 1, 1), 1)
	local tris, uvs = part.tris, part.uvs
	for i = 1, #tris, 3 do
		local face = em:AddTriangle(ids[tris[i]], ids[tris[i + 1]], ids[tris[i + 2]]);
		(em :: any):SetFaceColors(face, { white, white, white })
		local corner = {}
		for k = 0, 2 do
			local at = (i + k - 1) * 2
			table.insert(corner, em:AddUV(Vector2.new(uvs[at + 1], uvs[at + 2])))
		end
		em:SetFaceUVs(face, corner)
	end
	local mesh = AssetService:CreateMeshPartAsync(Content.fromObject(em))
	mesh.Name = name
	local tex = texture()
	if tex then
		(mesh :: any).TextureContent = Content.fromObject(tex)
	end
	local c = part.centre
	mesh.CFrame = CFrame.new(c[1], c[2], c[3])
	return mesh
end

local function build(): Model?
	local model = Instance.new("Model")
	model.Name = "HeroPumpkinDevPreview"
	meshPart("Body", data.Body).Parent = model
	local stem = meshPart("Stem", data.Stem)
	local base = Instance.new("Attachment")
	base.Name = "StemBase"
	local b, c = data.stemBase, data.Stem.centre
	base.Position = Vector3.new(b[1] - c[1], b[2] - c[2], b[3] - c[3])
	base.Parent = stem
	stem.Parent = model
	model.WorldPivot = CFrame.new() -- the ball centre
	model:SetAttribute("DevPreview", true)
	return model
end

presenter.useDevPreview(build)
print("[DevHeroPumpkin] DEV preview registered (local EditableMesh, no upload)")
