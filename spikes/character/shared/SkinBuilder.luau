--!strict
-- Character-framework spike: skin attachment variants under test. Throwaway.
--
-- V1 (rigid): visual parts follow gameplay parts.
--   server-built: parts welded to the gameplay parts, inside a "Skin" container model.
--   client-built: anchored local parts whose CFrame follows the gameplay parts every frame,
--                 or ("V1clientWeld") local parts welded to the replicated gameplay parts.
-- V2 (skinned): an imported skinned mesh bound to Bones placed in the gameplay parts.
--
-- Every visual part is sanitized at build time so it cannot affect gameplay physics or hits,
-- whatever the asset says.

local RunService = game:GetService("RunService")

local SpikeConfig = require(script.Parent.SpikeConfig)

local SkinBuilder = {}

-- Gameplay body parts that a skin follows (R15).
local BODY_PARTS = {
	"Head",
	"UpperTorso",
	"LowerTorso",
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
SkinBuilder.BODY_PARTS = BODY_PARTS

export type Piece = {
	name: string,
	bone: string, -- gameplay part it follows
	shape: Enum.PartType,
	size: Vector3,
	offset: CFrame, -- relative to the gameplay part
	color: Color3,
	transparency: number?,
}

-- Placeholder rigid skin, ugly on purpose: chunky boxes per body part, a tall cone-ish hat
-- (stacked cylinder + block) and a tail block. "scale" grows everything for the Oversize test.
local function placeholderPieces(model: Model, scale: number): { Piece }
	local pieces: { Piece } = {}
	local purple = Color3.fromRGB(110, 70, 160)
	for _, name in BODY_PARTS do
		local part = model:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			local grow = if name == "Head"
				then Vector3.new(1.35, 1.25, 1.35)
				else Vector3.new(1.2, 1.08, 1.2)
			table.insert(pieces, {
				name = "SEG_" .. name,
				bone = name,
				shape = Enum.PartType.Block,
				size = part.Size * grow * scale,
				offset = CFrame.identity,
				color = if name == "Head" then Color3.fromRGB(200, 190, 120) else purple,
			})
		end
	end
	-- Hat: brim + tall crown on the Head (the "witch hat" carry-clearance probe).
	table.insert(pieces, {
		name = "ACC_HatBrim",
		bone = "Head",
		shape = Enum.PartType.Cylinder,
		size = Vector3.new(0.2, 2.6, 2.6) * scale,
		offset = CFrame.new(0, 0.75 * scale, 0) * CFrame.Angles(0, 0, math.rad(90)),
		color = Color3.fromRGB(25, 15, 35),
	})
	table.insert(pieces, {
		name = "ACC_HatCrown",
		bone = "Head",
		shape = Enum.PartType.Block,
		size = Vector3.new(0.9, 2.2, 0.9) * scale,
		offset = CFrame.new(0, 1.95 * scale, 0.1) * CFrame.Angles(math.rad(-8), 0, 0),
		color = Color3.fromRGB(25, 15, 35),
	})
	-- Tail block off the lower torso.
	table.insert(pieces, {
		name = "X_Tail_01",
		bone = "LowerTorso",
		shape = Enum.PartType.Block,
		size = Vector3.new(0.4, 0.4, 2.0) * scale,
		offset = CFrame.new(0, -0.1, 1.3 * scale) * CFrame.Angles(math.rad(25), 0, 0),
		color = Color3.fromRGB(80, 50, 120),
	})
	return pieces
end

-- Forces gameplay neutrality on a visual part, whatever the asset set.
function SkinBuilder.sanitize(part: BasePart)
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
	part.CollisionGroup = SpikeConfig.COSMETIC_GROUP
	part.CastShadow = true
end

-- Strips anything a skin must never carry: scripts, humanoids, constraints other than the
-- skin's own welds, sounds, prompts and click detectors. Returns the number removed.
function SkinBuilder.strip(root: Instance): number
	local removed = 0
	for _, descendant in root:GetDescendants() do
		if
			descendant:IsA("LuaSourceContainer")
			or descendant:IsA("Humanoid")
			or descendant:IsA("Sound")
			or descendant:IsA("ProximityPrompt")
			or descendant:IsA("ClickDetector")
			or (descendant:IsA("Constraint") and descendant.Name ~= "SkinWeld")
			or (descendant:IsA("JointInstance") and descendant.Name ~= "SkinWeld")
		then
			descendant:Destroy()
			removed += 1
		end
	end
	return removed
end

local function makePart(piece: Piece): Part
	local part = Instance.new("Part")
	part.Name = piece.name
	part.Shape = piece.shape
	part.Size = piece.size
	part.Color = piece.color
	part.Material = Enum.Material.SmoothPlastic
	part.Transparency = piece.transparency or 0
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	SkinBuilder.sanitize(part)
	part:SetAttribute("bone", piece.bone)
	part:SetAttribute("offset", piece.offset)
	return part
end

local function skinScale(): number
	local value = workspace:GetAttribute("SkinScale")
	return if typeof(value) == "number" then value else 1
end

-- Shows or hides the gameplay body. Server-side uses Transparency (replicated); client-side
-- uses LocalTransparencyModifier.
local function setBodyHidden(model: Model, hidden: boolean, viaLocal: boolean)
	for _, name in BODY_PARTS do
		local part = model:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			if viaLocal then
				part.LocalTransparencyModifier = if hidden then 1 else 0
			else
				part.Transparency = if hidden then 1 else 0
			end
		end
	end
	local head = model:FindFirstChild("Head")
	local face = head and head:FindFirstChildOfClass("Decal")
	if face then
		if viaLocal then
			face.LocalTransparencyModifier = if hidden then 1 else 0
		else
			face.Transparency = if hidden then 1 else 0
		end
	end
end
SkinBuilder.setBodyHidden = setBodyHidden

local function mode(): string
	local value = workspace:GetAttribute("SkinMode")
	return if typeof(value) == "string" then value else "none"
end
SkinBuilder.mode = mode

-- Server-built V1 / V2 --------------------------------------------------------------------------

local function buildServerV1(model: Model): Model
	local container = Instance.new("Model")
	container.Name = SpikeConfig.SKIN_CONTAINER
	for _, piece in placeholderPieces(model, skinScale()) do
		local target = model:FindFirstChild(piece.bone) :: BasePart?
		if target then
			local part = makePart(piece)
			part.CFrame = target.CFrame * piece.offset
			local weld = Instance.new("WeldConstraint")
			weld.Name = "SkinWeld"
			weld.Part0 = target
			weld.Part1 = part
			weld.Parent = part
			part.Parent = container
		end
	end
	container.Parent = model
	return container
end

-- V2: a skinned placeholder (SpikeMeshes/<SkinAsset>, default SS_Placeholder_A) rebuilt with
-- EditableMesh and bound to Bones placed in the gameplay parts. See SkinV2.
local SkinV2 = require(script.Parent.SkinV2)
local SkinImported = require(script.Parent.SkinImported)

function SkinBuilder.buildV2(
	model: Model,
	parentContainer: Instance?,
	buildMode: string?
): Instance?
	local meshes = script.Parent:FindFirstChild("SpikeMeshes")
	local assetName = workspace:GetAttribute("SkinAsset")
	local name = if typeof(assetName) == "string" then assetName else "SS_Placeholder_A"
	local source = meshes and meshes:FindFirstChild(name)
	if not source then
		return nil
	end
	return SkinV2.build(model, source, parentContainer, buildMode)
end

function SkinBuilder.applyServer(model: Model)
	local existing = model:FindFirstChild(SpikeConfig.SKIN_CONTAINER)
	if existing then
		existing:Destroy()
	end
	SkinV2.remove(model)
	local current = mode()
	if current == "V1server" then
		buildServerV1(model)
		setBodyHidden(model, true, false)
	elseif current == "V2server" then
		local built = SkinBuilder.buildV2(model, model)
		setBodyHidden(model, built ~= nil, false)
	else
		setBodyHidden(model, false, false)
	end
end

-- Client-built V1 -----------------------------------------------------------------------------

type ClientSkin = {
	mode: string,
	parts: { { part: BasePart, target: BasePart, offset: CFrame } },
	root: Instance,
	template: string?, -- V2import: the imported template it was built from
}

local clientSkins: { [Model]: ClientSkin } = {}
local clientFolder: Folder? = nil

-- Per-frame drift between each visual part and where it should be (studs). For server-built
-- skins this measures how welded parts track the gameplay body as seen on this client.
SkinBuilder.stats = {
	frames = 0,
	maxDrift = 0,
	sumDrift = 0,
	samples = 0,
}

function SkinBuilder.resetStats()
	SkinBuilder.stats.frames = 0
	SkinBuilder.stats.maxDrift = 0
	SkinBuilder.stats.sumDrift = 0
	SkinBuilder.stats.samples = 0
end

local function folder(): Folder
	if clientFolder and clientFolder.Parent then
		return clientFolder
	end
	local created = Instance.new("Folder")
	created.Name = SpikeConfig.CLIENT_SKIN_FOLDER
	created.Parent = workspace
	clientFolder = created
	return created
end

local function destroyClientSkin(model: Model)
	local skin = clientSkins[model]
	if skin then
		if skin.mode == "V2client" or skin.mode == "V2driven" then
			SkinV2.remove(model)
		elseif skin.mode == "V2import" then
			SkinImported.remove(model)
		else
			skin.root:Destroy()
		end
		clientSkins[model] = nil
	end
end

local function buildClientV1(model: Model, weld: boolean): ClientSkin
	local container = Instance.new("Model")
	container.Name = model.Name .. "_Skin"
	local entries = {}
	for _, piece in placeholderPieces(model, skinScale()) do
		local target = model:FindFirstChild(piece.bone) :: BasePart?
		if target then
			local part = makePart(piece)
			part.CFrame = target.CFrame * piece.offset
			if weld then
				local joint = Instance.new("WeldConstraint")
				joint.Name = "SkinWeld"
				joint.Part0 = target
				joint.Part1 = part
				joint.Parent = part
			else
				part.Anchored = true
			end
			part.Parent = container
			table.insert(entries, { part = part, target = target, offset = piece.offset })
		end
	end
	container.Parent = folder()
	return { mode = mode(), parts = entries, root = container }
end

-- Client: keep every actor's client-built skin in sync with the current mode.
function SkinBuilder.syncClient(models: { Model })
	local current = mode()
	local seen: { [Model]: boolean } = {}
	for _, model in models do
		seen[model] = true
		local skin = clientSkins[model]
		local wantClient = current == "V1client"
			or current == "V1clientWeld"
			or current == "V2client"
			or current == "V2driven"
			or current == "V2import"
		if
			skin
			and (
				skin.mode ~= current
				or (current == "V2import" and skin.template ~= SkinImported.templateFor(model))
			)
		then
			destroyClientSkin(model)
			skin = nil
		end
		if wantClient and not skin then
			if current == "V2import" then
				local built = SkinImported.build(model, folder())
				clientSkins[model] = {
					mode = current,
					parts = {},
					root = built or folder(),
					template = SkinImported.templateFor(model),
				}
			elseif current == "V2client" or current == "V2driven" then
				-- Recorded BEFORE building: CreateMeshPartAsync yields, and the per-frame sync
				-- would otherwise start a second build. Also stops a failing build retrying.
				clientSkins[model] = { mode = current, parts = {}, root = folder() }
				task.spawn(
					SkinBuilder.buildV2,
					model,
					folder(),
					if current == "V2driven" then "driven" else nil
				)
			else
				clientSkins[model] = buildClientV1(model, current == "V1clientWeld")
			end
		end
		setBodyHidden(model, wantClient, true)
	end
	for model in clientSkins do
		if not seen[model] then
			destroyClientSkin(model)
		end
	end
end

-- Client per-frame: move anchored client skins and measure drift for every skin variant.
function SkinBuilder.followAndMeasure(models: { Model })
	local stats = SkinBuilder.stats
	stats.frames += 1
	local current = mode()
	for _, model in models do
		local entries: { { part: BasePart, target: BasePart, offset: CFrame } } = {}
		local skin = clientSkins[model]
		if skin then
			entries = skin.parts
		elseif current == "V1server" then
			local container = model:FindFirstChild(SpikeConfig.SKIN_CONTAINER)
			if container then
				for _, part in container:GetChildren() do
					if part:IsA("BasePart") then
						local bone = part:GetAttribute("bone")
						local offset = part:GetAttribute("offset")
						local target = if typeof(bone) == "string"
							then model:FindFirstChild(bone)
							else nil
						if target and target:IsA("BasePart") and typeof(offset) == "CFrame" then
							table.insert(entries, { part = part, target = target, offset = offset })
						end
					end
				end
			end
		end
		for _, entry in entries do
			local goal = entry.target.CFrame * entry.offset
			if entry.part.Anchored then
				entry.part.CFrame = goal
			end
			local drift = (entry.part.Position - goal.Position).Magnitude
			stats.samples += 1
			stats.sumDrift += drift
			if drift > stats.maxDrift then
				stats.maxDrift = drift
			end
		end
	end
end

-- Ghost-style transparency test: applies one transparency to every visual part of a model.
function SkinBuilder.setSkinTransparency(model: Model, amount: number)
	local skin = clientSkins[model]
	local roots: { Instance } = {}
	if skin then
		table.insert(roots, skin.root)
	end
	local container = model:FindFirstChild(SpikeConfig.SKIN_CONTAINER)
	if container then
		table.insert(roots, container)
	end
	for _, root in roots do
		for _, descendant in root:GetDescendants() do
			if descendant:IsA("BasePart") then
				descendant.LocalTransparencyModifier = amount
			end
		end
	end
end

SkinBuilder.isClient = RunService:IsClient()

SkinBuilder.SkinV2 = SkinV2
SkinBuilder.SkinImported = SkinImported
return SkinBuilder
