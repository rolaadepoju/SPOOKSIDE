--!strict
-- Character-framework spike: Studio review rig for the production Werewolf. Throwaway.
--
-- Builds the Werewolf on the frozen gameplay template with the spike's EditableMesh path
-- (SkinV2 "driven"; no 3D Importer, no upload) and poses it from Blender samples
-- (SpikeMeshes/SS_Werewolf_Poses, tools/blender/werewolf/export_studio_poses.py). Posing moves
-- the anchored gameplay parts exactly as the bones did in Blender, then derives the skin's bones
-- from those parts, the same mapping SkinV2.drive uses at runtime. Edit-mode review only.

local Players = game:GetService("Players")

local SpikeConfig = require(script.Parent.SpikeConfig)
local SkinV2 = require(script.Parent.SkinV2)

local WerewolfReview = {}

local FOLDER = "WW_Review"

type Sample = { [string]: { number } }
type PoseData = {
	poses: { [string]: Sample },
	clips: { [string]: { fps: number, frames: { Sample }, markers: { { any } } } },
}

local meshes = script.Parent:WaitForChild("SpikeMeshes")
local skinSource = meshes:WaitForChild("SS_Werewolf_Default")
local poseData = (require :: any)(meshes:WaitForChild("SS_Werewolf_Poses")) :: PoseData
local skinData = (
		require :: any
	)(skinSource) :: { bones: { { name: string, parent: string, pos: { number } } } }

local restPos: { [string]: Vector3 } = {}
local parentOf: { [string]: string } = {}
for _, bone in skinData.bones do
	restPos[bone.name] = Vector3.new(bone.pos[1], bone.pos[2], bone.pos[3])
	parentOf[bone.name] = bone.parent
end

local function folder(): Folder
	local existing = workspace:FindFirstChild(FOLDER)
	if existing and existing:IsA("Folder") then
		return existing
	end
	local created = Instance.new("Folder")
	created.Name = FOLDER
	created.Parent = workspace
	return created
end

function WerewolfReview.clear()
	local existing = workspace:FindFirstChild(FOLDER)
	if existing then
		for _, model in existing:GetChildren() do
			if model:IsA("Model") then
				SkinV2.remove(model)
			end
		end
		existing:Destroy()
	end
end

local function template(): Model
	local description = Instance.new("HumanoidDescription")
	for property, value in SpikeConfig.TEMPLATE_SCALES do
		(description :: any)[property] = value
	end
	local model = Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R15)
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("WrapTarget") then
			descendant:Destroy()
		end
	end
	return model
end

-- Spawns a Werewolf whose HumanoidRootPart sits at `home`. `skinned` false leaves the bare
-- gameplay body (the neutrality reference). Returns the model.
function WerewolfReview.spawn(name: string, home: CFrame, skinned: boolean?): Model
	local model = template()
	model.Name = name
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Anchored = true
		end
	end
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	model:PivotTo(home * root.CFrame:ToObjectSpace(model:GetPivot()))
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			part:SetAttribute("restRel", root.CFrame:ToObjectSpace(part.CFrame))
		end
	end
	model:SetAttribute("home", home)
	model.Parent = folder()
	if skinned ~= false then
		local built = SkinV2.build(model, skinSource, nil, "driven")
		if built then
			-- Review rigs are posed by CFrame: the skin parts are anchored and placed explicitly.
			for _, weld in model:GetDescendants() do
				if weld:IsA("WeldConstraint") and weld.Name == "SkinWeld" then
					(weld.Parent :: BasePart).Anchored = true
					weld:Destroy()
				end
			end
			WerewolfReview.bind(model)
			for _, part in model:GetChildren() do
				if part:IsA("BasePart") and not part:HasTag(SkinV2.SKIN_TAG) then
					part.Transparency = 1
				end
			end
			for _, decal in model:GetDescendants() do
				if decal:IsA("Decal") then
					decal.Transparency = 1
				end
			end
		end
	end
	return model
end

local function boneWorld(sample: Sample, name: string): CFrame?
	local v = sample[name]
	if not v then
		return nil
	end
	return CFrame.new(v[1], v[2], v[3], v[5], v[6], v[7], v[4])
end

-- Applies one Blender sample: gameplay parts first, then the skin's bones from them.
function WerewolfReview.apply(model: Model, sample: Sample)
	local home = model:GetAttribute("home") :: CFrame
	for _, part in model:GetChildren() do
		local world = part:IsA("BasePart") and boneWorld(sample, part.Name)
		local rel = part:GetAttribute("restRel")
		if world and typeof(rel) == "CFrame" and restPos[part.Name] then
			(part :: BasePart).CFrame = home * world * CFrame.new(-restPos[part.Name]) * rel
		end
	end
	local mesh = model:FindFirstChild("SkinMesh") :: MeshPart?
	if not mesh then
		return
	end
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	mesh.CFrame = root.CFrame * (root:GetAttribute("meshRel") :: CFrame? or CFrame.identity)
	for _, bone in mesh:GetDescendants() do
		if not bone:IsA("Bone") then
			continue
		end
		local world = boneWorld(sample, bone.Name)
		if not world then
			continue
		end
		local parentBone = bone.Parent
		if parentBone and parentBone:IsA("Bone") then
			local parentWorld = boneWorld(sample, parentBone.Name) :: CFrame
			bone.CFrame = parentWorld:Inverse() * world
		else
			bone.CFrame = mesh.CFrame:ToObjectSpace(home * world)
		end
	end
	local head = model:FindFirstChild("Head") :: BasePart
	for _, name in { "SkinEyes", "SkinPupils" } do
		local part = model:FindFirstChild(name) :: BasePart?
		if part then
			part.CFrame = head.CFrame * (part:GetAttribute("headRel") :: CFrame? or CFrame.identity)
		end
	end
end

-- Records the skin parts' rest offsets (call once after spawn, at rest).
function WerewolfReview.bind(model: Model)
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	local head = model:FindFirstChild("Head") :: BasePart
	local mesh = model:FindFirstChild("SkinMesh")
	if mesh and mesh:IsA("BasePart") then
		root:SetAttribute("meshRel", root.CFrame:ToObjectSpace(mesh.CFrame))
	end
	for _, name in { "SkinEyes", "SkinPupils" } do
		local part = model:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			part:SetAttribute("headRel", head.CFrame:ToObjectSpace(part.CFrame))
		end
	end
end

function WerewolfReview.pose(model: Model, name: string)
	WerewolfReview.apply(model, poseData.poses[name])
end

function WerewolfReview.frame(model: Model, clip: string, index: number)
	local frames = poseData.clips[clip].frames
	WerewolfReview.apply(model, frames[math.clamp(index, 1, #frames)])
end

function WerewolfReview.clipInfo(): { [string]: { frames: number, markers: { { any } } } }
	local info = {}
	for name, clip in poseData.clips do
		info[name] = { frames = #clip.frames, markers = clip.markers }
	end
	return info
end

-- Real 3D Importer output: places a clone of `template` with its HumanoidRootPart bone at `home`
-- and returns it. Its bones are posed directly from Blender samples (the same joint frames
-- SkinImported.drive derives from gameplay parts at runtime).
function WerewolfReview.spawnImported(name: string, template: Model, home: CFrame): Model
	local model = template:Clone()
	model.Name = name
	local root = model:FindFirstChild("RootPart") :: BasePart
	local hrp = root:FindFirstChild("HumanoidRootPart", true) :: Bone
	local offset = root.CFrame:ToObjectSpace(CFrame.new(hrp.WorldPosition))
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Anchored = descendant == root
		end
	end
	root.Transparency = 1
	root.CFrame = home * offset:Inverse()
	model:SetAttribute("home", home)
	model.Parent = folder()
	for _, bone in model:GetDescendants() do
		if bone:IsA("Bone") then
			local rest = home:ToObjectSpace(bone.TransformedWorldCFrame)
			bone:SetAttribute("restRot", rest - rest.Position)
		end
	end
	return model
end

function WerewolfReview.applyImported(model: Model, sample: Sample)
	local home = model:GetAttribute("home") :: CFrame
	local root = model:FindFirstChild("RootPart") :: BasePart
	local goals: { [Instance]: CFrame } = {}
	local function place(bone: Bone)
		local world = boneWorld(sample, bone.Name)
		local restRot = bone:GetAttribute("restRot")
		if world and typeof(restRot) == "CFrame" then
			local goal = home * world * restRot
			local parent = bone.Parent
			local parentWorld = if parent and parent:IsA("Bone")
				then goals[parent] or parent.TransformedWorldCFrame
				else root.CFrame
			bone.CFrame = parentWorld:ToObjectSpace(goal)
			goals[bone] = goal
		end
		for _, child in bone:GetChildren() do
			if child:IsA("Bone") then
				place(child)
			end
		end
	end
	for _, child in root:GetChildren() do
		if child:IsA("Bone") then
			place(child)
		end
	end
end

function WerewolfReview.poseImported(model: Model, name: string)
	WerewolfReview.applyImported(model, poseData.poses[name])
end

function WerewolfReview.frameImported(model: Model, clip: string, index: number)
	local frames = poseData.clips[clip].frames
	WerewolfReview.applyImported(model, frames[math.clamp(index, 1, #frames)])
end

-- Lighting presets for the read tests. The place's own values are kept in Lighting attributes
-- on first use and restored by "restore".
local LIGHT_PROPS = {
	"ClockTime",
	"Brightness",
	"Ambient",
	"OutdoorAmbient",
	"ExposureCompensation",
	"FogEnd",
	"FogColor",
}
local PRESETS: { [string]: { [string]: any } } = {
	night = {
		ClockTime = 0,
		Brightness = 1.2,
		Ambient = Color3.fromRGB(28, 30, 48),
		OutdoorAmbient = Color3.fromRGB(46, 52, 80),
		ExposureCompensation = 0,
		FogEnd = 220,
		FogColor = Color3.fromRGB(18, 20, 34),
	},
	dark = {
		ClockTime = 0,
		Brightness = 0.6,
		Ambient = Color3.fromRGB(14, 15, 26),
		OutdoorAmbient = Color3.fromRGB(24, 26, 42),
		ExposureCompensation = 0,
		FogEnd = 160,
		FogColor = Color3.fromRGB(10, 11, 20),
	},
}

function WerewolfReview.lighting(preset: string)
	local lighting = game:GetService("Lighting")
	if lighting:GetAttribute("ww_saved") == nil then
		for _, prop in LIGHT_PROPS do
			lighting:SetAttribute("ww_" .. prop, (lighting :: any)[prop])
		end
		lighting:SetAttribute("ww_saved", true)
	end
	if preset == "restore" then
		for _, prop in LIGHT_PROPS do
			(lighting :: any)[prop] = lighting:GetAttribute("ww_" .. prop)
		end
		return
	end
	for prop, value in PRESETS[preset] do
		(lighting :: any)[prop] = value
	end
end

WerewolfReview.parentOf = parentOf

return WerewolfReview
