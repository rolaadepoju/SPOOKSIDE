--!strict
-- A real imported skin (Blender → FBX → Studio 3D Importer) driven by the shared gameplay rig, on
-- each client. Proven in the character spike (SkinImported); this is its production home.
--
-- The importer produces: Model { MeshPart... (Motor6D to RootPart), RootPart { Bone tree },
-- AnimationController, InitialPoses }. Each client clones the template into a local folder,
-- places RootPart on the gameplay HumanoidRootPart every frame and sets each contract bone to its
-- gameplay joint frame, keeping the bone's imported rest rotation. X_ bones follow their parent.
-- Nothing is parented to the character, so nothing can enter the gameplay assembly, hitbox or
-- carry point (rig contract: a skin is purely visual).

local SkinRig = {}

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
	-- Presentation-only hip turn (radians about the gameplay root's up axis, Presentation/Stride):
	-- the skin leads a strafe while the gameplay body keeps facing the camera.
	yaw: number,
	worlds: { [Bone]: CFrame }, -- reused every frame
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

-- The R15 rig attachment each contract bone sits on (the bone's pivot on its gameplay part).
local BONE_ANCHOR: { [string]: string } = {
	HumanoidRootPart = "",
	LowerTorso = "RootRigAttachment",
	UpperTorso = "WaistRigAttachment",
	Head = "NeckRigAttachment",
	LeftUpperArm = "LeftShoulderRigAttachment",
	LeftLowerArm = "LeftElbowRigAttachment",
	LeftHand = "LeftWristRigAttachment",
	RightUpperArm = "RightShoulderRigAttachment",
	RightLowerArm = "RightElbowRigAttachment",
	RightHand = "RightWristRigAttachment",
	LeftUpperLeg = "LeftHipRigAttachment",
	LeftLowerLeg = "LeftKneeRigAttachment",
	LeftFoot = "LeftAnkleRigAttachment",
	RightUpperLeg = "RightHipRigAttachment",
	RightLowerLeg = "RightKneeRigAttachment",
	RightFoot = "RightAnkleRigAttachment",
}
SkinRig.BONE_ANCHOR = table.freeze(BONE_ANCHOR)
SkinRig.ORDER = table.freeze(ORDER)

-- Template prep, run once on raw 3D Importer output before it becomes a skin template: the
-- importer leaves every part collidable, touchable, queryable and with mass. `build` sanitizes
-- again; this makes the stored template itself pass the Studio validator.
function SkinRig.prepareTemplate(template: Model)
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

-- Clones `template` for the gameplay body `model` into `parent`. Nil if either is unusable.
function SkinRig.build(model: Model, template: Instance, parent: Instance): Model?
	local gameplayRoot = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (template:IsA("Model") and gameplayRoot) then
		return nil
	end
	SkinRig.remove(model)
	local skin = template:Clone()
	local root = skin:FindFirstChild("RootPart") :: BasePart?
	if not root then
		skin:Destroy()
		return nil
	end
	for _, descendant in skin:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.CanCollide = false
			descendant.CanTouch = false
			descendant.CanQuery = false
			descendant.Massless = true
			descendant.Anchored = descendant == root
		elseif descendant:IsA("LuaSourceContainer") then
			descendant:Destroy() -- a skin never carries code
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
			local anchorName = BONE_ANCHOR[name]
			local attachment = if anchorName ~= "" then part:FindFirstChild(anchorName) else nil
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
	skin.Name = model.Name .. "_Skin"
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
		yaw = 0,
		worlds = {},
	}
	return skin
end

-- Per frame, before render. Drops skins whose gameplay body left or streamed out (the caller
-- rebuilds them when the body streams back in).
function SkinRig.drive()
	for model, record in records do
		if not record.skin.Parent or not model.Parent or record.gameplayRoot.Parent ~= model then
			record.skin:Destroy()
			records[model] = nil
			continue
		end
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
		-- The hip turn only while clips own the pose (scaled by the blend back from a ragdoll);
		-- the root bone carries it and every presented bone follows it.
		local yaw = record.yaw * blend
		local base = if yaw ~= 0
			then record.gameplayRoot.CFrame * CFrame.Angles(0, yaw, 0)
			else record.gameplayRoot.CFrame
		record.root.CFrame = base * record.rootOffset
		local worlds = record.worlds
		for _, entry in record.entries do
			local frame = if entry.parent == nil and entry.part == record.gameplayRoot
				then base
				else entry.part.CFrame
			local goal = frame * CFrame.new(entry.anchor) * entry.restRotation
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
function SkinRig.setPresentation(model: Model, enabled: boolean)
	local record = records[model]
	if record then
		record.presentation = enabled
		if not enabled then
			record.yaw = 0
		end
	end
end

-- The skin's hip turn for this model (Presentation/Stride via MonsterAnimBase): presentation
-- only, applied while clips own the pose.
function SkinRig.setYaw(model: Model, yaw: number)
	local record = records[model]
	if record then
		record.yaw = yaw
	end
end

function SkinRig.get(model: Model): Model?
	local record = records[model]
	return record and record.skin
end

function SkinRig.remove(model: Model)
	local record = records[model]
	if record then
		record.skin:Destroy()
		records[model] = nil
	end
end

function SkinRig.count(): number
	local n = 0
	for _ in records do
		n += 1
	end
	return n
end

return SkinRig
