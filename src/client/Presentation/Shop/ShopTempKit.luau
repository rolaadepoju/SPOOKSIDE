--!strict
-- THE shop's kit: ReplicatedStorage.ShopKit when it is imported and complete, otherwise a TEMP
-- GREYBOX built from the contract (UX/ShopKitContract). This is the ONLY module that builds shop
-- geometry from code. Code-built geometry is allowed here only as a temporary placeholder (art bible
-- §17: every visible shop piece must become a Blender mesh): every part it makes carries the
-- attribute TempArt = "shopGreybox" and tools/tests/ui-static-checks.mjs fails if any other shop
-- module builds parts.
--
-- Both sources answer the same shape (`Kit`): detached templates to clone, the anchors as plain
-- vectors and the cameras as pure ShopKitContract cameras, so the scene and the UI layout never
-- care which one they got. The authored kit is all-or-nothing: one missing piece or anchor and the
-- whole greybox is used (one warning names what is missing).
--
-- Piece convention: the room, counter and tray are authored in WORLD space beside the anchors;
-- the coin packs, the single coin and the stage are origin-at-the-centre-of-their-base pieces the
-- scene places on an anchor. A template is a Model (a bare MeshPart in the kit is wrapped in one).
-- Coin packs may carry "<piece>_Lid" and "<piece>_Spill" descendants.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ShopKitContract = require(Shared:WaitForChild("UX"):WaitForChild("ShopKitContract"))
local IdentityDisplayView = require(Shared:WaitForChild("UX"):WaitForChild("IdentityDisplayView"))
local ShopMerchView = require(Shared:WaitForChild("UX"):WaitForChild("ShopMerchView"))

local ShopTempKit = {}

-- The authored stage's StandPoint from its pivot (assets/shop/shop_kit.json, SHOP_Stage anchors).
local STAGE_STAND = Vector3.new(0, 1.06, 0)

ShopTempKit.TEMP_ATTRIBUTE = "TempArt"
ShopTempKit.TEMP_VALUE = "shopGreybox"

export type Kit = {
	temp: boolean,
	room: Model,
	counter: Model,
	tray: Model,
	stage: Model,
	-- Where a monster stands on the stage. nil: the greybox stage, which the scene puts on the
	-- HeroAnchor itself. The authored stage stays where the kit placed it (its own dais by the
	-- counter) and the figure stands on its StandPoint (assets/shop/shop_kit.json).
	stageStand: Vector3?,
	single: Model,
	packs: { [string]: Model },
	anchors: { [string]: Vector3 },
	frame: {
		anchors: { [string]: ShopKitContract.Vec },
		cameras: { [string]: ShopKitContract.Camera },
	},
}

local warned: { [string]: boolean } = {}

local function warnOnce(key: string, message: string)
	if not warned[key] then
		warned[key] = true
		warn("[ShopKit] " .. message)
	end
end

-- Palette (matches UI/Theme's primitives; 3D cannot read the UI tokens) --------------------------
local C = {
	moon = Color3.fromHex("#151827"),
	plum = Color3.fromHex("#3B2552"),
	plumDeep = Color3.fromHex("#24162F"),
	teal = Color3.fromHex("#13283A"),
	tealBright = Color3.fromHex("#5BB8B0"),
	wood = Color3.fromHex("#5A3B28"),
	woodDark = Color3.fromHex("#3A261A"),
	brass = Color3.fromHex("#C98E2A"),
	iron = Color3.fromHex("#3A4260"),
	burlap = Color3.fromHex("#9C7B4F"),
	copper = Color3.fromHex("#D08A45"),
	patina = Color3.fromHex("#7CC9AE"),
	candle = Color3.fromHex("#F6C55E"),
	candleBright = Color3.fromHex("#FFE29A"),
	wax = Color3.fromHex("#EFE3CA"),
	moonGlow = Color3.fromHex("#B9C0D8"),
}
ShopTempKit.COLORS = table.freeze(C)

local function vec(v: ShopKitContract.Vec): Vector3
	return Vector3.new(v[1], v[2], v[3])
end

-- Greybox parts -----------------------------------------------------------------------------------

local function mark(part: BasePart)
	part:SetAttribute(ShopTempKit.TEMP_ATTRIBUTE, ShopTempKit.TEMP_VALUE)
end

local function make(
	parent: Instance?,
	name: string,
	shape: Enum.PartType,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?,
	transparency: number?
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = shape
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material or Enum.Material.Wood
	part.Transparency = transparency or 0
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	mark(part)
	part.Parent = parent
	return part
end

local BLOCK = Enum.PartType.Block
local BALL = Enum.PartType.Ball
local CYL = Enum.PartType.Cylinder
-- A Roblox cylinder's axis is X; this turns it to stand on Y.
local UPRIGHT = CFrame.Angles(0, 0, math.rad(90))

local function disc(
	parent: Instance,
	name: string,
	radius: number,
	thick: number,
	at: Vector3,
	color: Color3,
	material: Enum.Material?
): Part
	return make(
		parent,
		name,
		CYL,
		Vector3.new(thick, radius * 2, radius * 2),
		CFrame.new(at) * UPRIGHT,
		color,
		material or Enum.Material.Metal
	)
end

local function flame(parent: Instance, name: string, at: Vector3, size: number): Part
	return make(
		parent,
		name,
		BALL,
		Vector3.new(size, size * 1.5, size),
		CFrame.new(at),
		C.candleBright,
		Enum.Material.Neon
	)
end

local function candle(parent: Instance, name: string, at: Vector3, height: number)
	disc(
		parent,
		name .. "Wax",
		0.11,
		height,
		at + Vector3.new(0, height / 2, 0),
		C.wax,
		Enum.Material.SmoothPlastic
	)
	flame(parent, name .. "Flame", at + Vector3.new(0, height + 0.16, 0), 0.13)
	make(
		parent,
		name .. "Halo",
		BALL,
		Vector3.new(0.9, 0.9, 0.9),
		CFrame.new(at + Vector3.new(0, height + 0.16, 0)),
		C.candle,
		Enum.Material.Neon,
		0.9
	)
end

local function newModel(name: string): Model
	local model = Instance.new("Model")
	model.Name = name
	return model
end

local function pivotAtOrigin(model: Model)
	model.WorldPivot = CFrame.new()
end

-- Coin packs (each is built standing on y = 0 with its base centre at the origin) ----------------

local function coinsRing(
	parent: Instance,
	prefix: string,
	centre: Vector3,
	count: number,
	radius: number
)
	for i = 1, count do
		local a = (i / count) * math.pi * 2
		disc(
			parent,
			prefix .. i,
			0.2,
			0.05,
			centre + Vector3.new(math.cos(a) * radius, 0.03 * (i % 3), math.sin(a) * radius * 0.7),
			if i % 2 == 0 then C.copper else C.patina
		)
	end
end

local function pocket(): Model
	local m = newModel("SHOP_Coin_Pocket")
	make(
		m,
		"Pouch",
		BALL,
		Vector3.new(0.95, 0.85, 0.95),
		CFrame.new(0, 0.42, 0),
		C.tealBright,
		Enum.Material.Fabric
	)
	make(
		m,
		"Neck",
		CYL,
		Vector3.new(0.3, 0.32, 0.32),
		CFrame.new(0, 0.9, 0) * UPRIGHT,
		C.teal,
		Enum.Material.Fabric
	)
	make(m, "Tie", CYL, Vector3.new(0.06, 0.4, 0.4), CFrame.new(0, 0.82, 0) * UPRIGHT, C.brass)
	local spill = newModel("SHOP_Coin_Pocket_Spill")
	coinsRing(spill, "Coin", Vector3.new(0.65, 0.03, 0.35), 3, 0.18)
	spill.Parent = m
	pivotAtOrigin(m)
	return m
end

local function pouch(): Model
	local m = newModel("SHOP_Coin_Pouch")
	make(
		m,
		"Pouch",
		BALL,
		Vector3.new(1.4, 1.25, 1.3),
		CFrame.new(0, 0.62, 0),
		C.plum,
		Enum.Material.Fabric
	)
	make(
		m,
		"Neck",
		CYL,
		Vector3.new(0.45, 0.5, 0.5),
		CFrame.new(0, 1.3, 0) * UPRIGHT,
		C.plumDeep,
		Enum.Material.Fabric
	)
	make(m, "Cord", CYL, Vector3.new(0.08, 0.6, 0.6), CFrame.new(0, 1.15, 0) * UPRIGHT, C.brass)
	make(
		m,
		"Patch",
		BLOCK,
		Vector3.new(0.4, 0.4, 0.05),
		CFrame.new(0, 0.6, -0.64),
		C.candle,
		Enum.Material.Fabric
	)
	local spill = newModel("SHOP_Coin_Pouch_Spill")
	coinsRing(spill, "Coin", Vector3.new(0.95, 0.03, 0.25), 5, 0.3)
	spill.Parent = m
	pivotAtOrigin(m)
	return m
end

local function stash(): Model
	local m = newModel("SHOP_Coin_Stash")
	make(m, "Box", BLOCK, Vector3.new(1.8, 0.95, 1.15), CFrame.new(0, 0.475, 0), C.wood)
	for _, sx in { -1, 1 } do
		make(
			m,
			"Band",
			BLOCK,
			Vector3.new(0.12, 1.0, 1.2),
			CFrame.new(sx * 0.62, 0.5, 0),
			C.brass,
			Enum.Material.Metal
		)
	end
	make(
		m,
		"Lock",
		BLOCK,
		Vector3.new(0.26, 0.3, 0.1),
		CFrame.new(0, 0.86, -0.6),
		C.brass,
		Enum.Material.Metal
	)
	local lid = newModel("SHOP_Coin_Stash_Lid")
	make(lid, "LidTop", BLOCK, Vector3.new(1.85, 0.3, 1.2), CFrame.new(0, 1.1, 0), C.woodDark)
	lid.Parent = m
	for i = 1, 3 do
		disc(m, "StackA" .. i, 0.22, 0.06, Vector3.new(1.2, 0.03 + 0.06 * (i - 1), -0.3), C.copper)
	end
	for i = 1, 2 do
		disc(m, "StackB" .. i, 0.22, 0.06, Vector3.new(1.2, 0.03 + 0.06 * (i - 1), 0.1), C.patina)
	end
	pivotAtOrigin(m)
	return m
end

local function haul(): Model
	local m = newModel("SHOP_Coin_Haul")
	make(
		m,
		"Sack",
		BALL,
		Vector3.new(1.9, 1.8, 1.8),
		CFrame.new(0, 0.9, 0),
		C.burlap,
		Enum.Material.Fabric
	)
	make(
		m,
		"Neck",
		CYL,
		Vector3.new(0.5, 0.75, 0.75),
		CFrame.new(0, 1.85, 0) * UPRIGHT,
		C.burlap,
		Enum.Material.Fabric
	)
	make(m, "Rope", CYL, Vector3.new(0.1, 0.85, 0.85), CFrame.new(0, 1.65, 0) * UPRIGHT, C.woodDark)
	for i = 1, 4 do
		disc(
			m,
			"Pile" .. i,
			0.26,
			0.06,
			Vector3.new(-1.0 + 0.1 * i, 0.03 + 0.06 * (i % 2), 0.3 * ((i % 2) * 2 - 1)),
			C.copper
		)
	end
	local spill = newModel("SHOP_Coin_Haul_Spill")
	coinsRing(spill, "Coin", Vector3.new(1.15, 0.03, 0.3), 6, 0.34)
	spill.Parent = m
	pivotAtOrigin(m)
	return m
end

local function vault(): Model
	local m = newModel("SHOP_Coin_Vault")
	make(
		m,
		"Chest",
		BLOCK,
		Vector3.new(2.4, 1.25, 1.55),
		CFrame.new(0, 0.625, 0),
		C.iron,
		Enum.Material.Metal
	)
	for _, sx in { -0.85, 0, 0.85 } do
		make(
			m,
			"Band",
			BLOCK,
			Vector3.new(0.14, 1.3, 1.6),
			CFrame.new(sx, 0.65, 0),
			C.woodDark,
			Enum.Material.Metal
		)
	end
	make(
		m,
		"Heap",
		BALL,
		Vector3.new(2.0, 1.1, 1.2),
		CFrame.new(0, 1.3, 0),
		C.copper,
		Enum.Material.Metal
	)
	local lid = newModel("SHOP_Coin_Vault_Lid")
	make(
		lid,
		"LidTop",
		BLOCK,
		Vector3.new(2.45, 0.2, 1.6),
		CFrame.new(0, 1.7, 0.95) * CFrame.Angles(math.rad(-75), 0, 0),
		C.iron,
		Enum.Material.Metal
	)
	lid.Parent = m
	local spill = newModel("SHOP_Coin_Vault_Spill")
	coinsRing(spill, "Coin", Vector3.new(0.5, 0.03, -1.05), 8, 0.5)
	spill.Parent = m
	pivotAtOrigin(m)
	return m
end

local function single(): Model
	local m = newModel("SHOP_Coin_Single")
	disc(m, "Coin", 0.22, 0.05, Vector3.new(0, 0.03, 0), C.copper)
	pivotAtOrigin(m)
	return m
end

-- The room, counter, tray and stage ---------------------------------------------------------------

local function room(): Model
	local m = newModel("SHOP_Room")
	make(m, "Floor", BLOCK, Vector3.new(34, 1, 20), CFrame.new(-1, -0.5, -2), C.woodDark)
	make(
		m,
		"BackWall",
		BLOCK,
		Vector3.new(34, 14, 1),
		CFrame.new(-1, 7, -6.5),
		C.plum,
		Enum.Material.WoodPlanks
	)
	make(
		m,
		"LeftWall",
		BLOCK,
		Vector3.new(1, 14, 14),
		CFrame.new(-12, 7, 0),
		C.teal,
		Enum.Material.WoodPlanks
	)
	make(
		m,
		"RightWall",
		BLOCK,
		Vector3.new(1, 14, 14),
		CFrame.new(10, 7, 0),
		C.teal,
		Enum.Material.WoodPlanks
	)
	-- Crooked beams across the ceiling (hand-hewn, never square).
	for i, x in { -8, -3, 2, 7 } do
		make(
			m,
			"Beam" .. i,
			BLOCK,
			Vector3.new(0.7, 0.7, 14),
			CFrame.new(x, 11.4 + 0.1 * i, -1)
				* CFrame.Angles(0, math.rad(2 * (i - 2.5)), math.rad(1.5 * (i % 2 * 2 - 1))),
			C.woodDark
		)
	end
	-- The moonlit window with its cross.
	make(
		m,
		"MoonWindow",
		CYL,
		Vector3.new(0.2, 3.2, 3.2),
		CFrame.new(3.4, 7.2, -5.9) * CFrame.Angles(0, math.rad(90), 0),
		C.moonGlow,
		Enum.Material.Neon
	)
	make(
		m,
		"WindowBarV",
		BLOCK,
		Vector3.new(0.16, 3.4, 0.2),
		CFrame.new(3.4, 7.2, -5.75),
		C.woodDark
	)
	make(
		m,
		"WindowBarH",
		BLOCK,
		Vector3.new(3.4, 0.16, 0.2),
		CFrame.new(3.4, 7.2, -5.75),
		C.woodDark
	)
	-- Drapes either side of it.
	for i, x in { 1.2, 5.6 } do
		make(
			m,
			"Drape" .. i,
			BLOCK,
			Vector3.new(1.0, 6, 0.4),
			CFrame.new(x, 6.6, -5.7),
			C.plumDeep,
			Enum.Material.Fabric
		)
	end
	-- Candle niches in the back wall and a pair of hanging lanterns.
	for i, x in { -6.5, -2.5 } do
		make(
			m,
			"Niche" .. i,
			BLOCK,
			Vector3.new(1.4, 1.8, 0.5),
			CFrame.new(x, 5.4, -6.0),
			C.woodDark
		)
		candle(m, "NicheCandle" .. i, Vector3.new(x, 4.5, -5.85), 0.5)
	end
	for i, x in { -5, 6.5 } do
		make(
			m,
			"LanternChain" .. i,
			BLOCK,
			Vector3.new(0.05, 3, 0.05),
			CFrame.new(x, 10, -3),
			C.iron
		)
		make(
			m,
			"Lantern" .. i,
			BALL,
			Vector3.new(0.7, 0.9, 0.7),
			CFrame.new(x, 8.2, -3),
			C.candle,
			Enum.Material.Neon,
			0.1
		)
	end
	pivotAtOrigin(m)
	return m
end

-- The counter and the tray are authored in WORLD space (like the room), so the anchors line up:
-- the hero's pad is on the counter top at HeroAnchor, the tray lies along the Slot anchors.
local function counter(): Model
	local m = newModel("SHOP_Counter")
	local width, depth = 10, 4.1
	local hero = ShopKitContract.TEMP_LAYOUT.anchors.HeroAnchor
	local at = Vector3.new(hero[1], 0, hero[3] + 1.15)
	make(
		m,
		"Body",
		BLOCK,
		Vector3.new(width, 3.5, depth),
		CFrame.new(at + Vector3.new(0, 1.75, 0)),
		C.wood
	)
	make(
		m,
		"Top",
		BLOCK,
		Vector3.new(width + 0.3, 0.14, depth + 0.3),
		CFrame.new(at + Vector3.new(0, 3.43, 0)),
		C.woodDark
	)
	make(
		m,
		"Front",
		BLOCK,
		Vector3.new(width - 0.8, 2.2, 0.12),
		CFrame.new(at + Vector3.new(0, 1.7, depth / 2 + 0.05)),
		C.plumDeep,
		Enum.Material.Fabric
	)
	make(
		m,
		"Pad",
		CYL,
		Vector3.new(0.06, 3.4, 3.4),
		CFrame.new(vec(hero)) * UPRIGHT,
		C.plum,
		Enum.Material.Fabric
	)
	candle(m, "CounterCandleA", Vector3.new(hero[1] - 3.4, 3.5, hero[3] + 0.4), 0.6)
	candle(m, "CounterCandleB", Vector3.new(hero[1] + 2.7, 3.5, hero[3] - 0.2), 0.45)
	return m
end

local function tray(): Model
	local m = newModel("SHOP_PackTray")
	local slots = ShopKitContract.TEMP_LAYOUT.anchors
	local first, last = slots.Slot1, slots.Slot5
	local mid = Vector3.new((first[1] + last[1]) / 2, last[2] - 0.1, (first[3] + last[3]) / 2)
	make(
		m,
		"Board",
		BLOCK,
		Vector3.new(4.6, 0.1, 1.1),
		CFrame.new(mid + Vector3.new(0, 0.05, 0)),
		C.woodDark
	)
	make(
		m,
		"Velvet",
		BLOCK,
		Vector3.new(4.4, 0.04, 0.9),
		CFrame.new(mid + Vector3.new(0, 0.12, 0)),
		C.plum,
		Enum.Material.Fabric
	)
	return m
end

local function stage(): Model
	local m = newModel("SHOP_Stage")
	disc(m, "Dais", 2.1, 0.5, Vector3.new(0, 0.25, 0), C.plum, Enum.Material.Fabric)
	disc(m, "Rim", 2.2, 0.12, Vector3.new(0, 0.06, 0), C.brass)
	for i, a in { 0.4, 1.9, 3.4, 4.9 } do
		make(
			m,
			"Post" .. i,
			CYL,
			Vector3.new(1.0, 0.18, 0.18),
			CFrame.new(math.cos(a) * 2.5, 0.5, math.sin(a) * 2.2) * UPRIGHT,
			C.brass
		)
	end
	pivotAtOrigin(m)
	return m
end

-- The greybox stage, for the merchandise props (the scene itself builds it through tempKit).
function ShopTempKit.stageGreybox(): Model
	return stage()
end

-- The candle ring that marks the chosen tray slot (a thin Neon disc, standing on the tray).
function ShopTempKit.ring(): Part
	local ring = make(
		nil,
		"SlotRing",
		CYL,
		Vector3.new(0.03, 0.62, 0.62),
		CFrame.new(),
		C.candleBright,
		Enum.Material.Neon,
		0.35
	)
	return ring
end

-- Anchors and cameras of the greybox, as engine vectors.
local function tempAnchors(): { [string]: Vector3 }
	local out: { [string]: Vector3 } = {}
	for name, v in ShopKitContract.TEMP_LAYOUT.anchors do
		out[name] = vec(v)
	end
	return out
end

local function tempKit(): Kit
	local packs: { [string]: Model } = {
		POCKET = pocket(),
		POUCH = pouch(),
		STASH = stash(),
		HAUL = haul(),
		VAULT = vault(),
	}
	return {
		temp = true,
		room = room(),
		counter = counter(),
		tray = tray(),
		stage = stage(),
		single = single(),
		packs = packs,
		anchors = tempAnchors(),
		frame = {
			anchors = ShopKitContract.TEMP_LAYOUT.anchors,
			cameras = ShopKitContract.TEMP_LAYOUT.cameras,
		},
	}
end

-- The imported kit ------------------------------------------------------------------------------------

local function asModel(instance: Instance): Model
	if instance:IsA("Model") then
		return instance:Clone()
	end
	local wrap = Instance.new("Model")
	wrap.Name = instance.Name
	local copy = instance:Clone()
	copy.Parent = wrap
	return wrap
end

-- Origin at the centre of the base, so a piece stands on the anchor it is placed at.
local function standOnBase(model: Model)
	local cf, size = model:GetBoundingBox()
	model.WorldPivot = CFrame.new(cf.Position - Vector3.new(0, size.Y / 2, 0))
end

local function anchorPoint(found: Instance): Vector3?
	if found:IsA("BasePart") then
		return found.Position
	elseif found:IsA("Attachment") then
		return found.WorldPosition
	end
	return nil
end

local function realKit(): Kit?
	local folder = ReplicatedStorage:FindFirstChild(ShopKitContract.KIT)
	if not folder then
		return nil
	end
	local have: { [string]: boolean } = {}
	for _, name in ShopKitContract.required() do
		if folder:FindFirstChild(name, true) then
			have[name] = true
		end
	end
	local missing = ShopKitContract.missing(have)
	if #missing > 0 then
		warnOnce(
			"contract",
			"ReplicatedStorage.ShopKit is missing "
				.. table.concat(missing, ", ")
				.. ": the TEMP greybox stays"
		)
		return nil
	end
	local function piece(name: string): Model
		local model = asModel(folder:FindFirstChild(name, true) :: Instance)
		standOnBase(model)
		return model
	end
	-- The room, counter and tray are authored in world space (like the anchors): kept as they are.
	local function world(name: string): Model
		return asModel(folder:FindFirstChild(name, true) :: Instance)
	end
	local anchors: { [string]: Vector3 } = {}
	local frameAnchors: { [string]: ShopKitContract.Vec } = {}
	for _, name in ShopKitContract.ANCHORS do
		local at = anchorPoint(folder:FindFirstChild(name, true) :: Instance)
		if not at then
			warnOnce(
				"anchor:" .. name,
				name .. " is not a Part or Attachment: the TEMP greybox stays"
			)
			return nil
		end
		anchors[name] = at
		frameAnchors[name] = { at.X, at.Y, at.Z }
	end
	local cameras: { [string]: ShopKitContract.Camera } = {}
	for key, name in { main = "CameraMain", phone = "CameraPhone", stage = "CameraStage" } do
		local cam = folder:FindFirstChild(name, true) :: Instance
		if cam == nil then
			continue -- CameraStage is optional: stage shots fall back to the main camera
		end
		local cf = if cam:IsA("BasePart")
			then cam.CFrame
			elseif cam:IsA("Attachment") then cam.WorldCFrame
			else CFrame.new()
		local fov = cam:GetAttribute("FieldOfView")
		cameras[key] = {
			pos = { cf.Position.X, cf.Position.Y, cf.Position.Z },
			forward = { cf.LookVector.X, cf.LookVector.Y, cf.LookVector.Z },
			fov = if typeof(fov) == "number"
				then fov
				else (
					ShopKitContract.TEMP_LAYOUT.cameras[key]
					or ShopKitContract.TEMP_LAYOUT.cameras.main
				).fov,
		}
	end
	local packs: { [string]: Model } = {}
	for _, id in ShopKitContract.PACK_ORDER do
		packs[id] = piece(ShopKitContract.PACK_PIECE[id])
	end
	return {
		temp = false,
		room = world("SHOP_Room"),
		counter = world("SHOP_Counter"),
		tray = world("SHOP_PackTray"),
		stage = world("SHOP_Stage"),
		stageStand = world("SHOP_Stage"):GetPivot().Position + STAGE_STAND,
		single = piece("SHOP_Coin_Single"),
		packs = packs,
		anchors = anchors,
		frame = { anchors = frameAnchors, cameras = cameras },
	}
end

-- The merchandise props (Presentation/Shop/IdentityDisplay) ------------------------------------------
-- The paper pieces of the authored kit (the rail, its hanging tags, the ticket, the wax seal), each
-- one MeshPart at natural size, and the stage. A piece the kit lacks is a TEMP greybox block of the
-- same natural size (marked TempArt like every other greybox part) so the display still reads.

export type Props = {
	temp: boolean, -- some piece is the TEMP greybox
	pieces: { [string]: BasePart }, -- by kit name; clone one per use
	stage: Model, -- origin on the floor, natural size
	stageSize: Vector3, -- the stage's natural footprint and height
	stageGround: number, -- the standing height above the stage's origin, natural size
}

local PROP_SIZE: { [string]: Vector3 } = {
	SHOP_TagRail = Vector3.new(13.04, 0.5, 0.34),
	SHOP_Ticket = Vector3.new(5.6, 2.1, 0.13),
	SHOP_WaxSeal = Vector3.new(1.76, 1.72, 0.3),
	-- The bundle's packaging (UX/IdentityDisplayView BOX / LID / PARCEL).
	SHOP_Bundle_Box = Vector3.new(
		IdentityDisplayView.BOX[1],
		IdentityDisplayView.BOX[2],
		IdentityDisplayView.BOX[3]
	),
	SHOP_Bundle_Box_Lid = Vector3.new(
		IdentityDisplayView.LID[1],
		IdentityDisplayView.LID[2],
		IdentityDisplayView.LID[3]
	),
	SHOP_Parcel = Vector3.new(
		IdentityDisplayView.PARCEL[1],
		IdentityDisplayView.PARCEL[2],
		IdentityDisplayView.PARCEL[3]
	),
}
for name, width in IdentityDisplayView.TAGS do
	PROP_SIZE[name] = Vector3.new(width, 1.06, 0.1)
end

local PROP_COLOR: { [string]: Color3 } = {
	SHOP_TagRail = C.woodDark,
	SHOP_Ticket = C.wax,
	SHOP_WaxSeal = C.plum,
	SHOP_Bundle_Box = C.plum,
	SHOP_Bundle_Box_Lid = C.plum,
	SHOP_Parcel = C.wax,
}

local function tempProp(name: string): BasePart
	local part = make(
		nil,
		name,
		BLOCK,
		PROP_SIZE[name],
		CFrame.new(),
		PROP_COLOR[name] or C.wax,
		if name == "SHOP_WaxSeal" then Enum.Material.SmoothPlastic else Enum.Material.Fabric
	)
	return part
end

-- The MeshPart (not its wrapping Model) the kit holds under `name`.
local function meshNamed(folder: Instance, name: string): MeshPart?
	for _, d in folder:GetDescendants() do
		if d.Name == name and d:IsA("MeshPart") then
			return d
		end
	end
	return nil
end

function ShopTempKit.props(): Props
	local folder = ReplicatedStorage:FindFirstChild(ShopKitContract.KIT)
	local pieces: { [string]: BasePart } = {}
	local temp = false
	for name in PROP_SIZE do
		local mesh = if folder then meshNamed(folder, name) else nil
		if mesh then
			pieces[name] = mesh:Clone()
		else
			temp = true
			warnOnce(
				"prop:" .. name,
				name .. " is not in ShopKit: its TEMP greybox block stands in"
			)
			pieces[name] = tempProp(name)
		end
	end
	local authored = if folder then folder:FindFirstChild("SHOP_Stage", true) else nil
	local dais: Model
	local ground: number
	if authored then
		dais = asModel(authored)
		ground = STAGE_STAND.Y
	else
		temp = true
		dais = ShopTempKit.stageGreybox()
		local _, size = dais:GetBoundingBox()
		ground = size.Y
	end
	local _, stageSize = dais:GetBoundingBox()
	return {
		temp = temp,
		pieces = pieces,
		stage = dais,
		stageSize = stageSize,
		stageGround = ground,
	}
end

function ShopTempKit.destroyProps(props: Props)
	for _, part in props.pieces do
		part:Destroy()
	end
	props.stage:Destroy()
end

-- The merchandising pieces (UX/ShopMerchView: the Game Pass props, the plinth, the scenery) ------------
-- One template per piece, base-centred at the origin: the imported mesh when the kit holds it, else
-- ONE marked TEMP greybox block of the same natural size (the contract's size and tint). Callers
-- clone the template once per instance (one mesh, many instances) and destroy it when done.

local MERCH_COLOR: { [string]: Color3 } = {
	wood = C.wood,
	plum = C.plum,
	brass = C.brass,
	wax = C.wax,
	teal = C.teal,
}
local MERCH_MATERIAL: { [string]: Enum.Material } = {
	wood = Enum.Material.WoodPlanks,
	plum = Enum.Material.Fabric,
	brass = Enum.Material.Metal,
	wax = Enum.Material.SmoothPlastic,
	teal = Enum.Material.Fabric,
}

-- The template of a merchandising piece and whether it is the TEMP greybox. nil: not a piece of the
-- contract.
function ShopTempKit.merchPiece(name: string): (Model?, boolean)
	local def = ShopMerchView.piece(name)
	if not def then
		return nil, false
	end
	local folder = ReplicatedStorage:FindFirstChild(ShopKitContract.KIT)
	local authored = if folder then folder:FindFirstChild(name, true) else nil
	if authored and (authored:IsA("Model") or authored:IsA("MeshPart")) then
		local model = asModel(authored)
		standOnBase(model)
		return model, false
	end
	warnOnce("merch:" .. name, name .. " is not in ShopKit: its TEMP greybox block stands in")
	local model = newModel(name)
	local size = Vector3.new(def.size[1], def.size[2], def.size[3])
	local block = make(
		model,
		name,
		BLOCK,
		size,
		CFrame.new(0, size.Y / 2, 0),
		MERCH_COLOR[def.tint] or C.wood,
		MERCH_MATERIAL[def.tint] or Enum.Material.Wood
	)
	model.PrimaryPart = block
	model.WorldPivot = CFrame.new()
	return model, true
end

-- The kit the scene uses: the authored one, or the TEMP greybox. Never nil, never an error.
function ShopTempKit.load(): Kit
	local ok, kit = pcall(realKit)
	if ok and kit then
		return kit
	end
	if not ok then
		warnOnce(
			"real",
			"the imported ShopKit failed to load (" .. tostring(kit) .. "): the TEMP greybox stays"
		)
	end
	return tempKit()
end

-- Destroys a kit's templates (the scene keeps clones).
function ShopTempKit.destroy(kit: Kit)
	kit.room:Destroy()
	kit.counter:Destroy()
	kit.tray:Destroy()
	kit.stage:Destroy()
	kit.single:Destroy()
	for _, model in kit.packs do
		model:Destroy()
	end
end

-- Whether the imported kit is present and complete in this place (the greybox otherwise).
function ShopTempKit.authored(): boolean
	local ok, kit = pcall(realKit)
	if ok and kit then
		ShopTempKit.destroy(kit)
		return true
	end
	return false
end

return ShopTempKit
