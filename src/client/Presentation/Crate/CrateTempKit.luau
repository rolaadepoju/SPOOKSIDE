--!strict
-- THE crate reveal's kit: ReplicatedStorage.CrateKit.CRATE_Trunk when the Blender kit is imported and
-- complete, otherwise a TEMP GREYBOX built from the contract (UX/CrateRevealView.KIT_*). This is the
-- ONLY module that builds crate geometry from code. Code-built geometry is allowed here only as a
-- temporary placeholder (art bible §17: the trunk is a Blender asset, tools/blender/crate/trunk.py,
-- assets/crate/crate_kit.json): every part it makes carries TempArt = "crateGreybox", and
-- tools/tests/ui-static-checks.mjs fails if any other crate module builds parts.
--
-- Both sources answer the same shape: a Model holding one child per contract part name (a Model in
-- the greybox, a MeshPart in the kit). Every piece's PIVOT is its swing point (the lid's hinge, the
-- lock's staple bar, the seal's centre), so the stage animates either with `PivotTo`. The anchors are
-- plain vectors (CrateRevealView.KIT_ANCHOR_POS), the same numbers as the manifest's.
--
-- The crate family (UX/CrateTypes): `load(crateType)` takes that crate's own Model
-- (ReplicatedStorage.CrateKit.CRATE_Curio, _Monster, _Parcel, _Seasonal; tools/blender/crate/
-- crate_family.py) when it is imported and complete. Until then the wardrobe trunk stands in (once
-- warned), and the returned `crate` says which crate the stage is really showing.
--
-- The room around the trunk, the item card that rises out of it and the dust are TEMP too (the room
-- and the card have no Blender art yet; the real item's own preview replaces the card through the
-- `itemPreview` option of CrateReveal.play).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CrateRevealView = require(Shared:WaitForChild("UX"):WaitForChild("CrateRevealView"))
local CrateTypes = require(Shared:WaitForChild("UX"):WaitForChild("CrateTypes"))

local CrateTempKit = {}

CrateTempKit.TEMP_ATTRIBUTE = "TempArt"
CrateTempKit.TEMP_VALUE = "crateGreybox"

export type Kit = {
	temp: boolean,
	trunk: Model, -- children named by crate.parts
	anchors: { [string]: Vector3 },
	crate: CrateTypes.CrateType, -- the crate this kit really is (the wardrobe trunk when it stood in)
}

local warned: { [string]: boolean } = {}

local function warnOnce(key: string, message: string)
	if not warned[key] then
		warned[key] = true
		warn("[CrateKit] " .. message)
	end
end

-- Palette (matches UI/Theme's primitives; 3D cannot read the UI tokens): Midnight Paper & Ink.
local C = {
	ink = Color3.fromHex("#2A2038"),
	plumBark = Color3.fromHex("#4A2F48"),
	plumLid = Color3.fromHex("#5A3C6C"),
	plumDeep = Color3.fromHex("#24162F"),
	iron = Color3.fromHex("#2A2A38"),
	gold = Color3.fromHex("#C98E2A"),
	wax = Color3.fromHex("#8A2A3A"),
	candle = Color3.fromHex("#F6C55E"),
	candleBright = Color3.fromHex("#FFE29A"),
	amber = Color3.fromHex("#FF9A2E"),
	paper = Color3.fromHex("#EFE3CA"),
	moon = Color3.fromHex("#151827"),
	night = Color3.fromHex("#0E1018"),
	moonGlow = Color3.fromHex("#B9C0D8"),
	wall = Color3.fromHex("#241A32"),
}
CrateTempKit.COLORS = table.freeze(C)

local BLOCK = Enum.PartType.Block
local BALL = Enum.PartType.Ball
local CYL = Enum.PartType.Cylinder

-- The ONE constructor of greybox parts: marks them TempArt.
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
	part:SetAttribute(CrateTempKit.TEMP_ATTRIBUTE, CrateTempKit.TEMP_VALUE)
	part.Parent = parent
	return part
end

local function vec(t: { number }): Vector3
	return Vector3.new(t[1], t[2], t[3])
end

local function newPiece(parent: Instance, name: string, pivot: Vector3): Model
	local model = Instance.new("Model")
	model.Name = name
	model.WorldPivot = CFrame.new(pivot)
	model.Parent = parent
	return model
end

-- Geometry of the trunk (the same dimensions as tools/blender/crate/trunk.py), in Roblox space ----
local W, D = 7.2, 4.4 -- width (x) and depth (z)
local Z0 = 0.42 -- the underside of the body (the feet are this tall)
local H = 2.8 -- the wall height
local TOP = Z0 + H -- the rim and the lid's hinge height
local RISE = 1.75 -- how far the arched lid rises over the rim

local A = CrateRevealView.KIT_ANCHOR_POS

local function buildBody(trunk: Model)
	local body = newPiece(trunk, CrateRevealView.KIT_PARTS.body, Vector3.zero)
	local planks = { C.ink, C.plumBark }
	for i = 0, 3 do
		local y = Z0 + 0.35 + 0.7 * i
		local c = planks[(i % 2) + 1]
		make(
			body,
			"FrontPlank" .. i,
			BLOCK,
			Vector3.new(W - 0.8, 0.67, 0.2),
			CFrame.new(0, y, -D / 2 + 0.1),
			c
		)
		for _, sx in { -1, 1 } do
			make(
				body,
				"SidePlank" .. i,
				BLOCK,
				Vector3.new(0.2, 0.67, D - 0.8),
				CFrame.new(sx * (W / 2 - 0.1), y, 0),
				planks[((i + 1) % 2) + 1]
			)
		end
	end
	for i = 0, 1 do
		make(
			body,
			"BackBoard" .. i,
			BLOCK,
			Vector3.new(W - 0.8, 1.37, 0.2),
			CFrame.new(0, Z0 + 0.7 + i * 1.4, D / 2 - 0.1),
			planks[i + 1]
		)
	end
	-- The lining: a plum floor and four thin walls just inside the planks.
	make(
		body,
		"LiningFloor",
		BLOCK,
		Vector3.new(W - 0.64, 0.12, D - 0.64),
		CFrame.new(0, Z0 + 0.62, 0),
		C.plumDeep,
		Enum.Material.Fabric
	)
	for _, sz in { -1, 1 } do
		make(
			body,
			"LiningZ",
			BLOCK,
			Vector3.new(W - 0.66, H - 0.7, 0.06),
			CFrame.new(0, Z0 + 0.62 + (H - 0.7) / 2, sz * (D / 2 - 0.23)),
			C.plumDeep,
			Enum.Material.Fabric
		)
	end
	for _, sx in { -1, 1 } do
		make(
			body,
			"LiningX",
			BLOCK,
			Vector3.new(0.06, H - 0.7, D - 0.66),
			CFrame.new(sx * (W / 2 - 0.23), Z0 + 0.62 + (H - 0.7) / 2, 0),
			C.plumDeep,
			Enum.Material.Fabric
		)
	end
	-- The iron rim the lid closes on.
	for _, sz in { -1, 1 } do
		make(
			body,
			"RimZ",
			BLOCK,
			Vector3.new(W + 0.1, 0.22, 0.34),
			CFrame.new(0, TOP - 0.1, sz * (D / 2 - 0.12)),
			C.iron,
			Enum.Material.Metal
		)
	end
	for _, sx in { -1, 1 } do
		make(
			body,
			"RimX",
			BLOCK,
			Vector3.new(0.34, 0.22, D - 0.5),
			CFrame.new(sx * (W / 2 - 0.12), TOP - 0.1, 0),
			C.iron,
			Enum.Material.Metal
		)
	end
	-- Corner posts, gold caps and feet.
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local x, z = sx * (W / 2 - 0.12), sz * (D / 2 - 0.12)
			make(
				body,
				"Post",
				BLOCK,
				Vector3.new(0.46, H + 0.06, 0.46),
				CFrame.new(x, Z0 + H / 2, z),
				C.iron,
				Enum.Material.Metal
			)
			make(
				body,
				"PostCap",
				BLOCK,
				Vector3.new(0.56, 0.2, 0.56),
				CFrame.new(x, Z0 + 0.18, z),
				C.gold,
				Enum.Material.Metal
			)
			make(
				body,
				"Foot",
				CYL,
				Vector3.new(Z0 + 0.04, 0.6, 0.6),
				CFrame.new(x, (Z0 + 0.04) / 2 - 0.02, z) * CFrame.Angles(0, 0, math.rad(90)),
				C.iron,
				Enum.Material.Metal
			)
		end
	end
	-- Front straps (vertical), a low band, rivets.
	for _, sx in { -1, 1 } do
		make(
			body,
			"Strap",
			BLOCK,
			Vector3.new(0.52, H - 0.1, 0.09),
			CFrame.new(sx * 1.95, Z0 + H / 2 - 0.05, -D / 2 - 0.045),
			C.iron,
			Enum.Material.Metal
		)
		for k = 0, 2 do
			make(
				body,
				"Rivet",
				BLOCK,
				Vector3.new(0.15, 0.15, 0.1),
				CFrame.new(sx * 1.95, Z0 + 0.55 + k * 0.85, -D / 2 - 0.1),
				C.gold,
				Enum.Material.Metal
			)
		end
	end
	make(
		body,
		"Band",
		BLOCK,
		Vector3.new(W - 0.9, 0.3, 0.08),
		CFrame.new(0, Z0 + 0.82, -D / 2 - 0.04),
		C.iron,
		Enum.Material.Metal
	)
	-- The hasp: a gold plate and the staple bar the padlock hangs on.
	make(
		body,
		"HaspPlate",
		BLOCK,
		Vector3.new(1.1, 1.18, 0.1),
		CFrame.new(0, TOP - 0.74, -D / 2 - 0.05),
		C.gold,
		Enum.Material.Metal
	)
	make(
		body,
		"StapleBar",
		BLOCK,
		Vector3.new(0.72, 0.1, 0.1),
		CFrame.new(vec(A.LockHang)),
		C.iron,
		Enum.Material.Metal
	)
end

local function arch(
	parent: Instance,
	name: string,
	x: number,
	width: number,
	scale: number,
	thick: number,
	color: Color3,
	material: Enum.Material
)
	local hinge = vec(A.LidHinge)
	local centre = Vector3.new(0, hinge.Y, hinge.Z - D / 2)
	local steps = 8
	local function at(k: number): Vector3
		local t = math.rad(180 * k / steps)
		return Vector3.new(
			x,
			centre.Y + RISE * scale * math.sin(t),
			centre.Z + (D / 2) * scale * math.cos(t)
		)
	end
	for k = 0, steps - 1 do
		local p, q = at(k), at(k + 1)
		local mid = (p + q) / 2
		make(
			parent,
			name,
			BLOCK,
			Vector3.new(width, thick, (q - p).Magnitude + 0.04),
			CFrame.lookAt(mid, q),
			color,
			material
		)
	end
end

local function buildLid(trunk: Model)
	local lid = newPiece(trunk, CrateRevealView.KIT_PARTS.lid, vec(A.LidHinge))
	arch(lid, "Dome", 0, W - 0.1, 1.0, 0.2, C.plumLid, Enum.Material.Wood)
	for _, x in { -2.55, -1.2, 1.2, 2.55 } do
		arch(lid, "Band", x, 0.44, 1.045, 0.24, C.iron, Enum.Material.Metal)
	end
	for _, sx in { -1, 1 } do
		arch(lid, "EndBand", sx * (W / 2 - 0.1), 0.2, 1.07, 0.26, C.iron, Enum.Material.Metal)
	end
	local hinge = vec(A.LidHinge)
	make(
		lid,
		"Lining",
		BLOCK,
		Vector3.new(W - 0.5, 0.08, D - 0.5),
		CFrame.new(0, hinge.Y - 0.02, hinge.Z - D / 2),
		C.plumDeep,
		Enum.Material.Fabric
	)
	make(
		lid,
		"Tongue",
		BLOCK,
		Vector3.new(0.96, 1.0, 0.1),
		CFrame.new(0, hinge.Y + 0.02, hinge.Z - D - 0.06),
		C.gold,
		Enum.Material.Metal
	)
	for _, x in { -1.9, 1.9 } do
		make(
			lid,
			"Knuckle",
			CYL,
			Vector3.new(0.7, 0.4, 0.4),
			CFrame.new(x, hinge.Y, hinge.Z + 0.02),
			C.iron,
			Enum.Material.Metal
		)
	end
end

local function buildLock(trunk: Model)
	local at = vec(A.LockHang)
	local lock = newPiece(trunk, CrateRevealView.KIT_PARTS.lock, at)
	make(
		lock,
		"Case",
		BLOCK,
		Vector3.new(1.0, 0.86, 0.5),
		CFrame.new(at + Vector3.new(0, -0.54, -0.0)),
		C.gold,
		Enum.Material.Metal
	)
	make(
		lock,
		"BandTop",
		BLOCK,
		Vector3.new(1.04, 0.16, 0.54),
		CFrame.new(at + Vector3.new(0, -0.34, 0)),
		C.iron,
		Enum.Material.Metal
	)
	make(
		lock,
		"BandBottom",
		BLOCK,
		Vector3.new(1.04, 0.16, 0.54),
		CFrame.new(at + Vector3.new(0, -0.78, 0)),
		C.iron,
		Enum.Material.Metal
	)
	for _, sx in { -1, 1 } do
		make(
			lock,
			"ShackleLeg",
			BLOCK,
			Vector3.new(0.13, 0.34, 0.13),
			CFrame.new(at + Vector3.new(sx * 0.34, 0.07, 0)),
			C.iron,
			Enum.Material.Metal
		)
	end
	make(
		lock,
		"ShackleTop",
		BLOCK,
		Vector3.new(0.81, 0.13, 0.13),
		CFrame.new(at + Vector3.new(0, 0.235, 0)),
		C.iron,
		Enum.Material.Metal
	)
	make(
		lock,
		"Keyhole",
		BLOCK,
		Vector3.new(0.2, 0.34, 0.06),
		CFrame.new(at + Vector3.new(0, -0.58, -0.27)),
		C.iron,
		Enum.Material.Metal
	)
end

local function buildSeal(trunk: Model)
	local at = vec(A.SealCentre)
	for _, side in { { key = "sealL", sx = -1 }, { key = "sealR", sx = 1 } } do
		local seal = newPiece(trunk, CrateRevealView.KIT_PARTS[side.key], at)
		local x = side.sx * 0.45
		make(
			seal,
			"Wax",
			CYL,
			Vector3.new(0.28, 1.5, 1.5),
			CFrame.new(at + Vector3.new(x, 0, 0)) * CFrame.Angles(0, math.rad(90), 0),
			C.wax,
			Enum.Material.SmoothPlastic
		)
		make(
			seal,
			"Boss",
			CYL,
			Vector3.new(0.14, 0.95, 0.95),
			CFrame.new(at + Vector3.new(x, 0, -0.18)) * CFrame.Angles(0, math.rad(90), 0),
			C.wax,
			Enum.Material.SmoothPlastic
		)
	end
end

local function buildLights(trunk: Model)
	local glowPiece = newPiece(trunk, CrateRevealView.KIT_PARTS.glow, vec(A.GlowCentre))
	make(
		glowPiece,
		"Plate",
		BLOCK,
		Vector3.new(W - 0.84, 0.02, D - 0.84),
		CFrame.new(vec(A.GlowCentre)),
		C.amber,
		Enum.Material.Neon,
		1
	)
	local seam = newPiece(trunk, CrateRevealView.KIT_PARTS.seamGlow, Vector3.zero)
	make(
		seam,
		"SeamFront",
		BLOCK,
		Vector3.new(W - 0.7, 0.07, 0.06),
		CFrame.new(0, TOP + 0.01, -D / 2),
		C.amber,
		Enum.Material.Neon,
		1
	)
	for _, sx in { -1, 1 } do
		make(
			seam,
			"SeamSide",
			BLOCK,
			Vector3.new(0.06, 0.07, D - 0.5),
			CFrame.new(sx * (W / 2), TOP + 0.01, 0),
			C.amber,
			Enum.Material.Neon,
			1
		)
	end
	local candles = newPiece(trunk, CrateRevealView.KIT_PARTS.candles, Vector3.zero)
	local flames = newPiece(trunk, CrateRevealView.KIT_PARTS.flames, Vector3.zero)
	for i, sx in { -1, 1 } do
		local x, z = sx * (W / 2 + 1.05), 0.9
		local height = if i == 1 then 1.25 else 0.9
		make(
			candles,
			"Holder",
			CYL,
			Vector3.new(0.14, 0.7, 0.7),
			CFrame.new(x, 0.07, z) * CFrame.Angles(0, 0, math.rad(90)),
			C.gold,
			Enum.Material.Metal
		)
		make(
			candles,
			"Wax",
			CYL,
			Vector3.new(height, 0.34, 0.34),
			CFrame.new(x, 0.14 + height / 2, z) * CFrame.Angles(0, 0, math.rad(90)),
			C.paper,
			Enum.Material.SmoothPlastic
		)
		make(
			flames,
			"Flame",
			BALL,
			Vector3.new(0.2, 0.34, 0.2),
			CFrame.new(x, 0.14 + height + 0.18, z),
			C.candleBright,
			Enum.Material.Neon
		)
	end
end

local function greybox(): Kit
	local trunk = Instance.new("Model")
	trunk.Name = CrateRevealView.KIT_PIECE
	trunk.WorldPivot = CFrame.new()
	buildBody(trunk)
	buildLid(trunk)
	buildLock(trunk)
	buildSeal(trunk)
	buildLights(trunk)
	local crate = CrateTypes.get(CrateTypes.DEFAULT)
	local anchors: { [string]: Vector3 } = {}
	for name, pos in crate.anchors do
		anchors[name] = vec(pos)
	end
	return { temp = true, trunk = trunk, anchors = anchors, crate = crate }
end

-- The imported kit ------------------------------------------------------------------------------

-- The crate's imported Model, when CrateKit has it with every part the stage cannot play without
-- (crate.required; the rest, such as candles, flames and the seam glow, are dressing).
local function realKit(crate: CrateTypes.CrateType): Kit?
	local folder = ReplicatedStorage:FindFirstChild(CrateRevealView.KIT_FOLDER)
	local found = folder and folder:FindFirstChild(crate.piece)
	if not (found and found:IsA("Model")) then
		return nil
	end
	for _, key in crate.required do
		local name = crate.parts[key]
		if not found:FindFirstChild(name) then
			warnOnce(
				"part:" .. name,
				"CrateKit." .. crate.piece .. " has no " .. name .. ": it cannot be played"
			)
			return nil
		end
	end
	local anchors: { [string]: Vector3 } = {}
	for name, pos in crate.anchors do
		anchors[name] = vec(pos)
	end
	return { temp = false, trunk = found:Clone(), anchors = anchors, crate = crate }
end

local function tryReal(crate: CrateTypes.CrateType): Kit?
	local ok, kit = pcall(realKit, crate)
	if ok then
		return kit
	end
	warnOnce(
		"load:" .. crate.id,
		"the imported CrateKit." .. crate.piece .. " failed to load (" .. tostring(kit) .. ")"
	)
	return nil
end

-- The kit the reveal uses for `crateType` (UX/CrateTypes; nil is the wardrobe trunk): that crate's
-- authored Model, else the authored wardrobe trunk, else the TEMP greybox. Never nil, never an error.
function CrateTempKit.load(crateType: string?): Kit
	local crate = CrateTypes.get(crateType)
	if crate.id ~= CrateTypes.DEFAULT then
		local kit = tryReal(crate)
		if kit then
			return kit
		end
		warnOnce(
			"type:" .. crate.id,
			"CrateKit has no complete " .. crate.piece .. " yet: the wardrobe trunk stands in"
		)
	end
	return tryReal(CrateTypes.get(CrateTypes.DEFAULT)) or greybox()
end

-- Whether `crateType`'s own imported Model is present and complete in this place.
function CrateTempKit.authored(crateType: string?): boolean
	local kit = tryReal(CrateTypes.get(crateType))
	if kit then
		kit.trunk:Destroy()
		return true
	end
	return false
end

-- The room, the card and the dust (all TEMP) ----------------------------------------------------

-- The room around the trunk: a floor, a plum back wall with a moon window, two dark posts near the
-- lens (they slide across the frame as the camera moves: real parallax) and a rug. TEMP.
function CrateTempKit.room(parent: Instance): Model
	local room = Instance.new("Model")
	room.Name = "Room"
	room.Parent = parent
	make(
		room,
		"Floor",
		BLOCK,
		Vector3.new(60, 0.4, 60),
		CFrame.new(0, -0.2, 0),
		C.moon,
		Enum.Material.Slate
	)
	make(
		room,
		"Rug",
		BLOCK,
		Vector3.new(13, 0.06, 9),
		CFrame.new(0, 0.03, -0.4),
		C.plumDeep,
		Enum.Material.Fabric
	)
	make(
		room,
		"RugBorder",
		BLOCK,
		Vector3.new(13.6, 0.04, 9.6),
		CFrame.new(0, 0.02, -0.4),
		C.gold,
		Enum.Material.Fabric
	)
	make(
		room,
		"BackWall",
		BLOCK,
		Vector3.new(60, 26, 0.5),
		CFrame.new(0, 12, 8.5),
		C.wall,
		Enum.Material.Plaster
	)
	make(
		room,
		"MoonFrame",
		BLOCK,
		Vector3.new(6.4, 8.4, 0.2),
		CFrame.new(5.5, 10.5, 8.2),
		C.iron,
		Enum.Material.Metal
	)
	make(
		room,
		"MoonWindow",
		BLOCK,
		Vector3.new(5.6, 7.6, 0.2),
		CFrame.new(5.5, 10.5, 8.08),
		C.night,
		Enum.Material.Neon
	)
	make(
		room,
		"Moon",
		BALL,
		Vector3.new(2.6, 2.6, 0.4),
		CFrame.new(5.9, 11.4, 7.95),
		C.moonGlow,
		Enum.Material.Neon
	)
	for _, sx in { -1, 1 } do
		make(
			room,
			"SideWall",
			BLOCK,
			Vector3.new(0.5, 26, 30),
			CFrame.new(sx * 14, 12, -2),
			C.plumDeep,
			Enum.Material.Plaster
		)
		make(
			room,
			"ForegroundPost",
			BLOCK,
			Vector3.new(1.6, 18, 1.6),
			CFrame.new(sx * 8.4, 8, -8.2),
			C.night,
			Enum.Material.Wood
		)
	end
	return room
end

-- The item that rises out of the trunk when the caller supplies no preview of its own: a paper card
-- with a gold edge and a wax dot, pivot at its centre. TEMP.
function CrateTempKit.itemCard(parent: Instance): Model
	local card = Instance.new("Model")
	card.Name = "ItemCard"
	card.WorldPivot = CFrame.new()
	card.Parent = parent
	make(
		card,
		"Edge",
		BLOCK,
		Vector3.new(2.6, 3.4, 0.1),
		CFrame.new(0, 0, 0.04),
		C.gold,
		Enum.Material.Metal
	)
	make(
		card,
		"Face",
		BLOCK,
		Vector3.new(2.4, 3.2, 0.12),
		CFrame.new(0, 0, 0),
		C.paper,
		Enum.Material.SmoothPlastic
	)
	make(
		card,
		"Wax",
		CYL,
		Vector3.new(0.12, 0.7, 0.7),
		CFrame.new(0, -1.05, -0.08) * CFrame.Angles(0, math.rad(90), 0),
		C.wax,
		Enum.Material.SmoothPlastic
	)
	make(
		card,
		"Curl",
		BLOCK,
		Vector3.new(1.2, 0.12, 0.05),
		CFrame.new(0, 0.9, -0.08),
		C.iron,
		Enum.Material.Metal
	)
	return card
end

-- Dust motes in the beam: small Neon specks (positions are the stage's to tween).
function CrateTempKit.dust(parent: Instance, count: number): { BasePart }
	local out: { BasePart } = {}
	for i = 1, count do
		local a = (i / count) * math.pi * 2
		local at =
			Vector3.new(math.cos(a * 3) * 2.4, 3.4 + (i % 5) * 0.55, math.sin(a * 2) * 1.3 - 0.2)
		out[i] = make(
			parent,
			"Mote" .. i,
			BALL,
			Vector3.new(0.07, 0.07, 0.07),
			CFrame.new(at),
			C.candleBright,
			Enum.Material.Neon,
			1
		)
	end
	return out
end

return CrateTempKit
