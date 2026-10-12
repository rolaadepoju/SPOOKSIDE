--!strict
-- Character-framework spike: a REAL imported skin (Studio 3D Importer, FBX) driven by the
-- gameplay rig. Throwaway.
--
-- The importer produces: Model { MeshPart... (Motor6D to RootPart), RootPart { Bone tree },
-- AnimationController, InitialPoses }. Each client clones it into a local folder, places
-- RootPart on the gameplay HumanoidRootPart every frame and sets each contract bone to its
-- gameplay joint frame, keeping the bone's imported rest rotation. X_ bones follow their parent.
-- Nothing is parented to the character, so nothing can enter the gameplay assembly.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SkinV2 = require(script.Parent.SkinV2)
local SpikeConfig = require(script.Parent.SpikeConfig)

local SkinImported = {}

type Entry = {
	bone: Bone,
	part: BasePart,
	anchor: Vector3,
	restRotation: CFrame,
	restLocal: CFrame,
	parent: Bone?,
}
type Record = {
	skin: Model,
	root: BasePart,
	gameplayRoot: BasePart,
	entries: { Entry },
	rootOffset: CFrame,
	presentation: boolean,
	wasPresentation: boolean,
	blendStart: number,
}

-- Presentation mode (the client's presentation clips own the pose): the root bone follows the
-- gameplay root and every other contract bone holds its rest frame, so the skin's Animator
-- Transforms define the pose instead of stacking on the gameplay body. While the gameplay body
-- is ragdolled (ragEnd > 0) the bones follow the physics parts again; on recovery they blend
-- back to rest over PRESENTATION_BLEND seconds as the presentation tracks fade in.
local PRESENTATION_BLEND = 0.25

local records: { [Model]: Record } = {}

-- Contract bones in parent-before-child order.
local ORDER = {
	"HumanoidRootPart",
	"LowerTorso",
	"UpperTorso",
	"Head",
	"LeftUpperArm",
	"LeftLowerArm",
	"LeftHand",
	"RightUpperArm",
	"RightLowerArm",
	"RightHand",
	"LeftUpperLeg",
	"LeftLowerLeg",
	"LeftFoot",
	"RightUpperLeg",
	"RightLowerLeg",
	"RightFoot",
}

-- Template prep, run once on raw 3D Importer output before it becomes a skin template: the
-- importer leaves every part collidable, touchable, queryable and with mass. The runtime build
-- sanitizes again; this makes the stored template itself pass the Studio validator.
function SkinImported.prepareTemplate(template: Model)
	for _, descendant in template:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.CanCollide = false
			descendant.CanTouch = false
			descendant.CanQuery = false
			descendant.Massless = true
			descendant.Anchored = false
		end
	end
end

-- The imported template an actor wears, first match wins: the actor's own "SkinImport"
-- attribute, the workspace attribute "SkinImport_<monster>" (per monster, e.g. the Witch), the
-- workspace attribute "SkinImport", then placeholder A.
function SkinImported.templateFor(model: Model): string
	local own = model:GetAttribute("SkinImport")
	if typeof(own) == "string" then
		return own
	end
	local monster = model:GetAttribute("mon")
	local perMonster = if typeof(monster) == "string"
		then workspace:GetAttribute("SkinImport_" .. monster)
		else nil
	if typeof(perMonster) == "string" then
		return perMonster
	end
	local global = workspace:GetAttribute("SkinImport")
	return if typeof(global) == "string" then global else "SS_Placeholder_A_FBX"
end

function SkinImported.build(model: Model, parent: Instance): Model?
	local assets = ReplicatedStorage:FindFirstChild("SpikeAssets")
	local template = assets and assets:FindFirstChild(SkinImported.templateFor(model))
	local gameplayRoot = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (template and template:IsA("Model") and gameplayRoot) then
		return nil
	end
	SkinImported.remove(model)
	local skin = template:Clone()
	local root = skin:FindFirstChild("RootPart") :: BasePart
	for _, descendant in skin:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.CanCollide = false
			descendant.CanTouch = false
			descendant.CanQuery = false
			descendant.Massless = true
			descendant.CollisionGroup = SpikeConfig.COSMETIC_GROUP
			descendant.Anchored = descendant == root
		end
	end
	root.Transparency = 1
	-- Rest data. The imported RootPart sits at the ground with the HumanoidRootPart bone above it
	-- (3.19 studs on the contract rig), so each frame the root goes that far below the gameplay
	-- HumanoidRootPart. The bones are driven in world space either way; the offset keeps the
	-- skin's own sockets (Attachments on RootPart, e.g. SS_TrailTop, HatAttachment) where authored.
	local hrpBone = root:FindFirstChild("HumanoidRootPart", true) :: Bone?
	local rootOffset = if hrpBone
		then CFrame.new(-root.CFrame:PointToObjectSpace(hrpBone.TransformedWorldCFrame.Position))
		else CFrame.identity
	local entries: { Entry } = {}
	for _, name in ORDER do
		local bone = root:FindFirstChild(name, true) :: Bone?
		local part = model:FindFirstChild(name) :: BasePart?
		if bone and part then
			local anchorName = SkinV2.BONE_ANCHOR[name]
			local attachment = if anchorName and anchorName ~= ""
				then part:FindFirstChild(anchorName)
				else nil
			local restWorld = root.CFrame:ToObjectSpace(bone.TransformedWorldCFrame)
			table.insert(entries, {
				bone = bone,
				part = part,
				anchor = if attachment and attachment:IsA("Attachment")
					then attachment.Position
					else Vector3.zero,
				restRotation = restWorld - restWorld.Position,
				restLocal = bone.CFrame,
				parent = if bone.Parent and bone.Parent:IsA("Bone") then bone.Parent else nil,
			})
		end
	end
	skin.Name = model.Name .. "_ImportedSkin"
	skin.Parent = parent
	records[model] = {
		skin = skin,
		root = root,
		gameplayRoot = gameplayRoot,
		entries = entries,
		rootOffset = rootOffset,
		presentation = false,
		wasPresentation = false,
		blendStart = 0,
	}
	return skin
end

-- Per frame, before render.
function SkinImported.drive()
	for model, record in records do
		if not record.skin.Parent or not model.Parent then
			record.skin:Destroy()
			records[model] = nil
			continue
		end
		record.root.CFrame = record.gameplayRoot.CFrame * record.rootOffset
		local ragEnd = model:GetAttribute("ragEnd")
		local usePresentation = record.presentation
			and not (typeof(ragEnd) == "number" and ragEnd > 0)
		if usePresentation and not record.wasPresentation then
			record.blendStart = os.clock()
		end
		record.wasPresentation = usePresentation
		local blend = if usePresentation
			then math.clamp((os.clock() - record.blendStart) / PRESENTATION_BLEND, 0, 1)
			else 0
		local worlds: { [Bone]: CFrame } = {}
		for _, entry in record.entries do
			local goal = entry.part.CFrame * CFrame.new(entry.anchor) * entry.restRotation
			local parentWorld = if entry.parent then worlds[entry.parent] else record.root.CFrame
			if entry.parent and not parentWorld then
				parentWorld = entry.parent.TransformedWorldCFrame
			end
			local physicsLocal = (parentWorld :: CFrame):ToObjectSpace(goal)
			entry.bone.CFrame = if entry.parent and blend > 0
				then physicsLocal:Lerp(entry.restLocal, blend)
				else physicsLocal
			worlds[entry.bone] = goal
		end
	end
end

-- Hands the pose to (or takes it back from) the client presentation layer for this model.
function SkinImported.setPresentation(model: Model, enabled: boolean)
	local record = records[model]
	if record then
		record.presentation = enabled
	end
end

function SkinImported.get(model: Model): Model?
	local record = records[model]
	return record and record.skin
end

function SkinImported.remove(model: Model)
	local record = records[model]
	if record then
		record.skin:Destroy()
		records[model] = nil
	end
end

return SkinImported
