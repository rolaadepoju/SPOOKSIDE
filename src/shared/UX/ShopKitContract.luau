--!strict
-- The Curiosity Shop v2 kit contract (docs/design/SHOP_PRESENTATION_V2.md, docs/ui/
-- SHOP_V2_RUNTIME.md): the Blender-authored pieces and anchors the 3D shop scene needs, and a
-- validator for them. Pure; nothing here touches the engine.
--
--   Kit        ReplicatedStorage.ShopKit (imported from the Blender shop kit, manifest
--              assets/shop/shop_kit.json). Pieces are direct children (Model or MeshPart) named as
--              below; the anchors are Parts (or Attachments) found anywhere under the kit by name.
--   Pieces     REQUIRED ones are drawn by the 3D scene. The three PAPER pieces (tag rail, ticket,
--              wax seal) are authored art for the paper layer: listed so the kit stays complete, not
--              needed by the scene.
--   Sub-parts  a coin pack may carry a `_Lid` (the lid of a chest or lockbox) and a `_Spill` (loose
--              coins that move on their own when the pack lands). Optional; never validated.
--   Anchors    HeroAnchor (the selected pack), Slot1..Slot5 (the tray, in CoinPacks order),
--              CameraMain and CameraPhone (a Part whose CFrame is the camera; its LookVector is
--              the view direction; an optional FieldOfView attribute overrides the default).
--   Fallback   until the real meshes are imported the client builds a TEMP greybox from this
--              contract (Presentation/Shop/ShopTempKit, centralised and marked TempArt). The
--              greybox's anchors and cameras are TEMP_LAYOUT below; the authored kit's replace them.
--
-- Space: Roblox's, in studs. Cameras look along -Z by default; the viewer's right is +X.

local ShopKitContract = {}

ShopKitContract.KIT = "ShopKit"
ShopKitContract.MANIFEST_PATH = "assets/shop/shop_kit.json"

export type Vec = { number }

export type PieceKind = "scene" | "paper"

export type Piece = { name: string, kind: PieceKind }

-- Contract order (the scene draws them in this order).
ShopKitContract.PIECES = table.freeze({
	{ name = "SHOP_Room", kind = "scene" },
	{ name = "SHOP_Counter", kind = "scene" },
	{ name = "SHOP_Coin_Pocket", kind = "scene" },
	{ name = "SHOP_Coin_Pouch", kind = "scene" },
	{ name = "SHOP_Coin_Stash", kind = "scene" },
	{ name = "SHOP_Coin_Haul", kind = "scene" },
	{ name = "SHOP_Coin_Vault", kind = "scene" },
	{ name = "SHOP_Coin_Single", kind = "scene" },
	{ name = "SHOP_PackTray", kind = "scene" },
	{ name = "SHOP_Stage", kind = "scene" },
	{ name = "SHOP_TagRail", kind = "paper" },
	{ name = "SHOP_Ticket", kind = "paper" },
	{ name = "SHOP_WaxSeal", kind = "paper" },
} :: { Piece })

-- CoinPacks id -> the piece that shows it.
ShopKitContract.PACK_PIECE = table.freeze({
	POCKET = "SHOP_Coin_Pocket",
	POUCH = "SHOP_Coin_Pouch",
	STASH = "SHOP_Coin_Stash",
	HAUL = "SHOP_Coin_Haul",
	VAULT = "SHOP_Coin_Vault",
} :: { [string]: string })

-- The tray's order (Slot1..Slot5), the CoinPacks order.
ShopKitContract.PACK_ORDER = table.freeze({ "POCKET", "POUCH", "STASH", "HAUL", "VAULT" })

-- Optional sub-parts per coin piece, named "<piece>_<suffix>".
ShopKitContract.SUB_PARTS = table.freeze({
	SHOP_Coin_Pocket = { "Spill" },
	SHOP_Coin_Pouch = { "Spill" },
	SHOP_Coin_Stash = { "Lid" },
	SHOP_Coin_Haul = { "Spill" },
	SHOP_Coin_Vault = { "Lid", "Spill" },
} :: { [string]: { string } })

ShopKitContract.ANCHORS = table.freeze({
	"HeroAnchor",
	"Slot1",
	"Slot2",
	"Slot3",
	"Slot4",
	"Slot5",
	"CameraMain",
	"CameraPhone",
})

function ShopKitContract.pieceFor(packId: string): string?
	return ShopKitContract.PACK_PIECE[packId]
end

function ShopKitContract.subPartName(piece: string, suffix: string): string
	return piece .. "_" .. suffix
end

function ShopKitContract.slotName(index: number): string
	return "Slot" .. tostring(index)
end

-- The names a kit must carry, in contract order: scene pieces, then anchors.
function ShopKitContract.required(): { string }
	local out: { string } = {}
	for _, piece in ShopKitContract.PIECES do
		if piece.kind == "scene" then
			table.insert(out, piece.name)
		end
	end
	for _, anchor in ShopKitContract.ANCHORS do
		table.insert(out, anchor)
	end
	return out
end

-- Every name in the contract (paper pieces included), for a manifest that lists everything.
function ShopKitContract.all(): { string }
	local out: { string } = {}
	for _, piece in ShopKitContract.PIECES do
		table.insert(out, piece.name)
	end
	for _, anchor in ShopKitContract.ANCHORS do
		table.insert(out, anchor)
	end
	return out
end

-- The required names `have` (name -> true: the kit's children and anchors together) lacks.
-- Empty when the real kit can be used.
function ShopKitContract.missing(have: { [string]: boolean }): { string }
	local out: { string } = {}
	for _, name in ShopKitContract.required() do
		if not have[name] then
			table.insert(out, name)
		end
	end
	return out
end

-- A name -> true set from a list or a map (a manifest may write either).
local function nameSet(value: any): { [string]: boolean }
	local out: { [string]: boolean } = {}
	if typeof(value) ~= "table" then
		return out
	end
	for key, entry in value do
		if typeof(key) == "string" then
			out[key] = true
		elseif typeof(entry) == "string" then
			out[entry] = true
		elseif typeof(entry) == "table" and typeof(entry.name) == "string" then
			out[entry.name] = true
		end
	end
	return out
end

-- Problems with a decoded assets/shop/shop_kit.json: it must name every required piece and
-- anchor (`pieces` and `anchors` may each be a list of names or a map keyed by name). Empty when
-- the manifest satisfies the contract.
function ShopKitContract.validateManifest(manifest: any): { string }
	if typeof(manifest) ~= "table" then
		return { "the manifest is not a table" }
	end
	local have = nameSet(manifest.pieces)
	for name in nameSet(manifest.anchors) do
		have[name] = true
	end
	local problems: { string } = {}
	for _, name in ShopKitContract.missing(have) do
		table.insert(problems, "missing " .. name)
	end
	return problems
end

-- TEMP layout -----------------------------------------------------------------------------------
-- The greybox's anchors, cameras and hero heights. TEMP until the authored kit supplies its own
-- anchors; the framing numbers are also what the headless specs project to prove the tray and the
-- hero land on screen and clear of the paper layer on every test device.

export type Camera = { pos: Vec, forward: Vec, fov: number }

ShopKitContract.TEMP_LAYOUT = table.freeze({
	anchors = table.freeze({
		HeroAnchor = table.freeze({ -1.2, 3.5, -2.3 }),
		Slot1 = table.freeze({ -2.8, 3.6, 0.3 }),
		Slot2 = table.freeze({ -2.0, 3.6, 0.3 }),
		Slot3 = table.freeze({ -1.2, 3.6, 0.3 }),
		Slot4 = table.freeze({ -0.4, 3.6, 0.3 }),
		Slot5 = table.freeze({ 0.4, 3.6, 0.3 }),
	} :: { [string]: Vec }),
	cameras = table.freeze({
		main = table.freeze({
			pos = table.freeze({ -0.3, 6.6, 6.6 }),
			forward = table.freeze({ 0.04, -0.36, -1 }),
			fov = 42,
		}),
		phone = table.freeze({
			pos = table.freeze({ -0.5, 6.0, 5.4 }),
			forward = table.freeze({ 0.19, -0.34, -1 }),
			fov = 40,
		}),
	} :: { [string]: Camera }),
	-- Hero height in studs (the pack on the pad); the tray shows the same objects at TRAY_SCALE.
	heroHeight = table.freeze({
		POCKET = 1.2,
		POUCH = 1.6,
		STASH = 1.9,
		HAUL = 2.2,
		VAULT = 2.6,
	} :: { [string]: number }),
	-- The "tiny camera adjust" when the hero changes: dolly along the view (negative: in) and
	-- pitch up in degrees. A pocket comes closer, the vault steps back.
	adjust = table.freeze({
		POCKET = table.freeze({ dolly = -0.3, pitch = 0.5 }),
		POUCH = table.freeze({ dolly = -0.15, pitch = 0.25 }),
		STASH = table.freeze({ dolly = 0, pitch = 0 }),
		HAUL = table.freeze({ dolly = 0.15, pitch = -0.25 }),
		VAULT = table.freeze({ dolly = 0.25, pitch = -0.5 }),
	} :: { [string]: { dolly: number, pitch: number } }),
	-- The landing's featured stage (the Vampire) steps the camera back and up.
	stageAdjust = table.freeze({ dolly = 2.2, pitch = -2.0, lift = 0.6 }),
})

-- The tray shows every pack at one uniform fraction of its hero size (the kit's miniScale,
-- assets/shop/shop_kit.json conventions).
ShopKitContract.TRAY_SCALE = 0.33

-- Projection (pure) -----------------------------------------------------------------------------

local function normalize(v: Vec): Vec
	local l = math.sqrt(v[1] * v[1] + v[2] * v[2] + v[3] * v[3])
	if l < 1e-9 then
		return { 0, 0, -1 }
	end
	return { v[1] / l, v[2] / l, v[3] / l }
end

local function cross(a: Vec, b: Vec): Vec
	return {
		a[2] * b[3] - a[3] * b[2],
		a[3] * b[1] - a[1] * b[3],
		a[1] * b[2] - a[2] * b[1],
	}
end

local function dot(a: Vec, b: Vec): number
	return a[1] * b[1] + a[2] * b[2] + a[3] * b[3]
end

-- Where a world point lands in a viewport as a fraction of its size (0,0 top-left), through a
-- camera at `pos` looking along `forward` with vertical field of view `fov` (degrees). Nil when
-- the point is behind the camera.
function ShopKitContract.project(
	camera: Camera,
	aspect: number,
	point: Vec
): (number?, number?, number?)
	local forward = normalize(camera.forward)
	local right = normalize(cross(forward, { 0, 1, 0 }))
	local up = cross(right, forward)
	local d = {
		point[1] - camera.pos[1],
		point[2] - camera.pos[2],
		point[3] - camera.pos[3],
	}
	local depth = dot(d, forward)
	if depth <= 0.01 then
		return nil, nil, nil
	end
	local t = math.tan(math.rad(camera.fov) / 2)
	local x = 0.5 + 0.5 * dot(d, right) / depth / (t * aspect)
	local y = 0.5 - 0.5 * dot(d, up) / depth / t
	return x, y, depth
end

-- The camera moved by a dolly (along the view; negative is toward the scene) and a pitch (degrees,
-- positive looks up), with an optional lift.
function ShopKitContract.adjusted(
	camera: Camera,
	dolly: number,
	pitch: number,
	lift: number?
): Camera
	local forward = normalize(camera.forward)
	local flat = math.sqrt(forward[1] * forward[1] + forward[3] * forward[3])
	local angle = math.atan2(forward[2], flat) + math.rad(pitch)
	local scale = math.cos(angle) / math.max(flat, 1e-6)
	local nextForward = { forward[1] * scale, math.sin(angle), forward[3] * scale }
	return {
		pos = {
			camera.pos[1] - forward[1] * dolly,
			camera.pos[2] - forward[2] * dolly + (lift or 0),
			camera.pos[3] - forward[3] * dolly,
		},
		forward = nextForward,
		fov = camera.fov,
	}
end

return table.freeze(ShopKitContract)
