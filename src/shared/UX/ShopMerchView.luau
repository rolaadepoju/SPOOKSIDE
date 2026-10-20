--!strict
-- The Curiosity Shop's MERCHANDISING contract, pure (nothing here touches the engine): the Blender
-- merchandising pieces (tools/blender/store/shop_kit/shop_merch.py, manifest assets/shop/
-- shop_kit.json "merch"), where the room's scenery stands, and how each Game Pass is staged on the
-- Patron plinth.
--
--   Pieces    natural size (studs, Roblox axes: x, height, depth), a tint key for the TEMP greybox
--             (Presentation/Shop/ShopTempKit builds the marked stand-in until the mesh is uploaded)
--             and the triangle count. One mesh, many instances.
--   Scenery   modular room dressing placed by DATA in Roblox room space (the SHOP_Room pivot): the
--             skin mannequins, wardrobe rack, hanging title boards, profile frame wall, banner rack,
--             badge board, coin register, crate corner, ticket roll, candle stands, signs, Battle
--             Pass board, emote stage, shelving and parcel stacks. It keeps clear of the existing
--             camera framings (counter, stage, window) and inside the triangle budget.
--   Passes    each Game Pass stands on SHOP_Pass_Plinth with its props (a pass is shown as objects,
--             not an icon card): the layout is in plinth space (u right, v up from the plinth top,
--             d away from the viewer), like UX/IdentityDisplayView.
--
-- The tables between the GENERATED markers are written from the manifest by the Blender build's
-- companion script; tools/tests/ui-static-checks.mjs compares them with assets/shop/shop_kit.json.

local GamePassCatalog = require(script.Parent.Parent.Catalog.GamePassCatalog)

local ShopMerchView = {}

export type Piece = {
	size: { number }, -- x, height, depth in studs at scale 1
	tint: string, -- greybox colour key: wood | plum | brass | wax | teal
	triangles: number,
}

export type Placement = {
	piece: string,
	position: { number }, -- Roblox room space; the piece stands on y
	yaw: number, -- degrees about +Y (0: the front, -Z, faces the camera)
	scale: number,
	group: string,
}

-- BEGIN GENERATED
local PIECES: { [string]: Piece } = {
	SHOP_BPBoard = { size = { 5.23, 4.65, 1.16 }, tint = "teal", triangles = 768 },
	SHOP_BadgeBoard = { size = { 3.83, 3.91, 1 }, tint = "plum", triangles = 700 },
	SHOP_BannerRack = { size = { 3.61, 4.6, 1.6 }, tint = "plum", triangles = 256 },
	SHOP_Bundle_Box = { size = { 3.28, 1.92, 3.75 }, tint = "plum", triangles = 440 },
	SHOP_CandleStand = { size = { 2.23, 4.03, 1.36 }, tint = "brass", triangles = 536 },
	SHOP_CrateCorner = { size = { 4.5, 2.96, 3.08 }, tint = "wood", triangles = 436 },
	SHOP_EmoteStage = { size = { 6.2, 5.35, 4.25 }, tint = "plum", triangles = 992 },
	SHOP_FrameWall = { size = { 4.23, 3.6, 0.37 }, tint = "plum", triangles = 384 },
	SHOP_Mannequin = { size = { 2, 5.04, 2.01 }, tint = "wax", triangles = 352 },
	SHOP_Parcel = { size = { 1.65, 1.1, 1.31 }, tint = "wax", triangles = 172 },
	SHOP_Pass_Cabinet = { size = { 4.92, 5.42, 2.08 }, tint = "wood", triangles = 960 },
	SHOP_Pass_Key = { size = { 2.29, 3.97, 1.4 }, tint = "brass", triangles = 604 },
	SHOP_Pass_Keyring = { size = { 2.15, 3.95, 1.63 }, tint = "brass", triangles = 668 },
	SHOP_Pass_MusicBox = { size = { 3.92, 2.99, 2.91 }, tint = "wood", triangles = 860 },
	SHOP_Pass_Plaque = { size = { 5.3, 3.5, 1.24 }, tint = "wood", triangles = 924 },
	SHOP_Pass_Plinth = { size = { 6.41, 1.03, 5.4 }, tint = "plum", triangles = 620 },
	SHOP_Pass_Scrapbook = { size = { 3.6, 3.8, 1.68 }, tint = "plum", triangles = 372 },
	SHOP_Pass_TicketRack = { size = { 4.8, 4.45, 0.84 }, tint = "wood", triangles = 996 },
	SHOP_Register = { size = { 2.28, 2.07, 1.9 }, tint = "brass", triangles = 572 },
	SHOP_Shelf = { size = { 4.52, 5.06, 1 }, tint = "wood", triangles = 636 },
	SHOP_Sign = { size = { 2.36, 2.63, 0.78 }, tint = "wood", triangles = 280 },
	SHOP_TicketRoll = { size = { 1.3, 1.15, 1.17 }, tint = "wax", triangles = 268 },
	SHOP_TitleBoard = { size = { 3.9, 2.77, 0.34 }, tint = "wood", triangles = 284 },
	SHOP_WardrobeRack = { size = { 4.6, 4.48, 1.5 }, tint = "wood", triangles = 344 },
}

local SCENERY: { Placement } = {
	{
		piece = "SHOP_Mannequin",
		position = { 19.2, 0, 2.2 },
		yaw = 78,
		scale = 1,
		group = "wardrobe",
	},
	{
		piece = "SHOP_Mannequin",
		position = { 16.4, 0, 4.6 },
		yaw = 62,
		scale = 0.92,
		group = "wardrobe",
	},
	{
		piece = "SHOP_WardrobeRack",
		position = { 19, 0, 8 },
		yaw = 90,
		scale = 1,
		group = "wardrobe",
	},
	{
		piece = "SHOP_TitleBoard",
		position = { 20.4, 7.6, 5.8 },
		yaw = 90,
		scale = 1,
		group = "titles",
	},
	{
		piece = "SHOP_TitleBoard",
		position = { 20.4, 8.2, 9.6 },
		yaw = 90,
		scale = 0.9,
		group = "titles",
	},
	{
		piece = "SHOP_CandleStand",
		position = { 14.6, 0, -0.4 },
		yaw = 0,
		scale = 1,
		group = "light",
	},
	{
		piece = "SHOP_FrameWall",
		position = { -20.9, 3, 6.6 },
		yaw = -90,
		scale = 1,
		group = "profile",
	},
	{
		piece = "SHOP_BannerRack",
		position = { -18.6, 0, 2.2 },
		yaw = -70,
		scale = 1,
		group = "profile",
	},
	{
		piece = "SHOP_BadgeBoard",
		position = { -19, 0, 12.4 },
		yaw = -90,
		scale = 0.95,
		group = "profile",
	},
	{ piece = "SHOP_Sign", position = { -18.4, 4.2, -1.8 }, yaw = -80, scale = 1, group = "signs" },
	{ piece = "SHOP_Register", position = { -6.2, 3.7, 9.6 }, yaw = 8, scale = 1, group = "coins" },
	{
		piece = "SHOP_CrateCorner",
		position = { -12.8, 0, 14 },
		yaw = 200,
		scale = 1,
		group = "crates",
	},
	{
		piece = "SHOP_TicketRoll",
		position = { -14.6, 3.7, 8.4 },
		yaw = 0,
		scale = 1,
		group = "coins",
	},
	{
		piece = "SHOP_BPBoard",
		position = { -18, 0.4, 15.3 },
		yaw = 0,
		scale = 0.95,
		group = "pass",
	},
	{
		piece = "SHOP_EmoteStage",
		position = { 17.6, 0, 13.4 },
		yaw = 165,
		scale = 0.9,
		group = "emotes",
	},
	{
		piece = "SHOP_Pass_Plinth",
		position = { -10.6, 0, -3.6 },
		yaw = 0,
		scale = 0.8,
		group = "patron",
	},
	{
		piece = "SHOP_CandleStand",
		position = { -14.4, 0, -3 },
		yaw = 0,
		scale = 0.9,
		group = "patron",
	},
	{ piece = "SHOP_Shelf", position = { -2.6, 0, 15.2 }, yaw = 0, scale = 1, group = "shelving" },
	{ piece = "SHOP_Parcel", position = { 0.2, 0, 14.4 }, yaw = 12, scale = 1, group = "parcels" },
	{
		piece = "SHOP_Parcel",
		position = { -1.2, 0, 14.2 },
		yaw = -20,
		scale = 0.8,
		group = "parcels",
	},
	{
		piece = "SHOP_Parcel",
		position = { -0.4, 0.9, 14.3 },
		yaw = 35,
		scale = 0.7,
		group = "parcels",
	},
	{
		piece = "SHOP_Parcel",
		position = { 15.2, 0, 14.8 },
		yaw = -8,
		scale = 1.1,
		group = "parcels",
	},
	{
		piece = "SHOP_Parcel",
		position = { 13.7, 0, 15 },
		yaw = 24,
		scale = 0.85,
		group = "parcels",
	},
}
-- END GENERATED

ShopMerchView.PIECES = table.freeze(PIECES)
ShopMerchView.SCENERY = table.freeze(SCENERY)

-- The most scenery triangles the room may show at once, on top of the kit's own landing view
-- (assets/shop/shop_kit.json triangleSummary: about 17k): the whole scene stays under 32k.
ShopMerchView.SCENERY_BUDGET = 12000
-- Inside the room (assets/shop/shop_kit.json room meta: 44 wide, open front at z = -9, back wall 16).
ShopMerchView.ROOM = table.freeze({ halfWidth = 21.6, front = -8.5, back = 15.9, height = 13 })

ShopMerchView.PLINTH = "SHOP_Pass_Plinth"
ShopMerchView.PLINTH_TOP = 0.95 -- studs above the plinth's base at scale 1 (manifest meta)
ShopMerchView.BUNDLE_BOX = "SHOP_Bundle_Box"
ShopMerchView.BUNDLE_LID = "SHOP_Bundle_Box_Lid"
ShopMerchView.PARCEL = "SHOP_Parcel"

function ShopMerchView.piece(name: string): Piece?
	return PIECES[name]
end

-- The pieces the room scenery uses, each once, in name order.
function ShopMerchView.sceneryPieces(): { string }
	local seen: { [string]: boolean } = {}
	local out: { string } = {}
	for _, placement in SCENERY do
		if not seen[placement.piece] then
			seen[placement.piece] = true
			table.insert(out, placement.piece)
		end
	end
	table.sort(out)
	return out
end

function ShopMerchView.sceneryTriangles(): number
	local total = 0
	for _, placement in SCENERY do
		local piece = PIECES[placement.piece]
		total += if piece then piece.triangles else 0
	end
	return total
end

-- The TEMP greybox room (Presentation/Shop/ShopTempKit) is smaller and faces the other way (its
-- camera looks along -Z from z = +6.6, its back wall is at z = -6.5), so the scenery is carried over
-- into it: the authored room's x and z map linearly into the greybox interior (mirrored in x, since
-- the greybox camera looks the opposite way), pieces shrink to 0.75 and turn to face +Z.
ShopMerchView.TEMP_ROOM = table.freeze({
	centreX = -1,
	halfWidth = 17,
	front = 7, -- the greybox interior's near edge (authored z = front)
	back = -6, -- and its far edge (authored z = back)
	scale = 0.75,
})

export type Temp = { position: { number }, yaw: number, scale: number }

function ShopMerchView.tempPlacement(placement: Placement): Temp
	local room, temp = ShopMerchView.ROOM, ShopMerchView.TEMP_ROOM
	local x, y, z = placement.position[1], placement.position[2], placement.position[3]
	local depth = (z - room.front) / (room.back - room.front)
	return {
		position = {
			temp.centreX - x * temp.halfWidth / room.halfWidth,
			y * temp.scale,
			temp.front + (temp.back - temp.front) * depth,
		},
		yaw = 180 - placement.yaw,
		scale = placement.scale * temp.scale,
	}
end

-- Pass staging ---------------------------------------------------------------------------------

export type PassProp = {
	piece: string,
	u: number, -- right of the plinth's centre
	d: number, -- away from the viewer
	scale: number,
	yaw: number,
}

-- Plinth space: the plinth's top surface is v = 0. Heights end near 3.4 studs so the four displays
-- read at one size; the plinth is 5.4 studs across, so a prop stays inside its rim.
local PASS_PROPS: { [string]: { PassProp } } = {
	night_patron = {
		{ piece = "SHOP_Pass_Plaque", u = 0.9, d = 0.5, scale = 0.7, yaw = -6 },
		{ piece = "SHOP_Pass_Key", u = -1.35, d = -0.2, scale = 0.86, yaw = 8 },
	},
	wardrobe_plus = {
		{ piece = "SHOP_Pass_TicketRack", u = 1.0, d = 0.4, scale = 0.7, yaw = -5 },
		{ piece = "SHOP_Pass_Keyring", u = -1.4, d = -0.2, scale = 0.84, yaw = 6 },
	},
	emote_wheel_plus = {
		{ piece = "SHOP_Pass_MusicBox", u = 0, d = 0.1, scale = 1.0, yaw = 0 },
	},
	showcase_plus = {
		{ piece = "SHOP_Pass_Cabinet", u = -1.0, d = 0.4, scale = 0.6, yaw = 4 },
		{ piece = "SHOP_Pass_Scrapbook", u = 1.45, d = -0.2, scale = 0.72, yaw = -8 },
	},
}

function ShopMerchView.passProps(passId: string): { PassProp }
	return PASS_PROPS[passId] or {}
end

-- The camera on a pass display: the point looked at (plinth space) and the distance for a
-- vertical field of view and the viewport's aspect, so the plinth and the props fill the frame.
export type PassShot = { u: number, v: number, d: number, distance: number, fov: number }

ShopMerchView.PASS_FOV = 32
ShopMerchView.PASS_MARGIN = 1.12

function ShopMerchView.passShot(passId: string, aspect: number): PassShot
	local fov = ShopMerchView.PASS_FOV
	local top = 0
	for _, prop in ShopMerchView.passProps(passId) do
		local piece = PIECES[prop.piece]
		if piece then
			top = math.max(top, piece.size[2] * prop.scale)
		end
	end
	local plinth = PIECES[ShopMerchView.PLINTH]
	local width = if plinth then plinth.size[1] else 5.4
	local height = top + 0.4 -- the plinth's rim is just under v = 0
	local t = math.tan(math.rad(fov) / 2)
	local needH = height / (2 * t)
	local needW = width / (2 * t * math.max(aspect, 0.3))
	return {
		u = 0,
		v = height / 2 - 0.2,
		d = 0,
		distance = math.max(needH, needW) * ShopMerchView.PASS_MARGIN,
		fov = fov,
	}
end

-- Problems with the contract (specs): every name is a known piece, the scenery is inside the room,
-- inside the budget and really reuses its meshes, and every Game Pass has props to stand on the
-- plinth.
function ShopMerchView.validate(): { string }
	local problems: { string } = {}
	local function bad(message: string)
		table.insert(problems, message)
	end
	for _, placement in SCENERY do
		local piece = PIECES[placement.piece]
		if not piece then
			bad("scenery names unknown piece " .. placement.piece)
			continue
		end
		local x, y, z = placement.position[1], placement.position[2], placement.position[3]
		local room = ShopMerchView.ROOM
		if math.abs(x) > room.halfWidth or z < room.front or z > room.back then
			bad(placement.piece .. " stands outside the room")
		end
		if y < 0 or y + piece.size[2] * placement.scale > room.height then
			bad(placement.piece .. " stands through the floor or the ceiling")
		end
		if placement.scale < 0.4 or placement.scale > 1.6 then
			bad(placement.piece .. " is scaled out of range")
		end
	end
	if ShopMerchView.sceneryTriangles() > ShopMerchView.SCENERY_BUDGET then
		bad("scenery is over its triangle budget")
	end
	if #SCENERY <= #ShopMerchView.sceneryPieces() then
		bad("the scenery reuses no mesh (one mesh, many instances)")
	end
	for _, pass in GamePassCatalog.PASSES do
		local props = PASS_PROPS[pass.id]
		if props == nil or #props == 0 then
			bad(pass.id .. " has no props on the plinth")
		else
			for _, prop in props do
				if not PIECES[prop.piece] then
					bad(pass.id .. " names unknown prop " .. prop.piece)
				end
			end
		end
	end
	for _, name in { ShopMerchView.PLINTH, ShopMerchView.BUNDLE_BOX, ShopMerchView.PARCEL } do
		if not PIECES[name] then
			bad("missing piece " .. name)
		end
	end
	return problems
end

return table.freeze(ShopMerchView)
