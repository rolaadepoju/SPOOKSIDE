#!/usr/bin/env node
// Normalizes the assembled Shop V2 kit (assets/shop/ShopKit.rbxmx) into ROOM SPACE, the space the
// contract (assets/shop/shop_kit.json) and ShopScenePresenter assume:
//
//   * Studio's 3D Importer brought every mesh in at 1/100 scale (FBX centimetres) around an import
//     origin near (0, -80, -100). The exact origin is derived from SHOP_Room, whose bounds centre
//     the contract records (parts.SHOP_Room.boundsCentreFromPartOrigin; its pivot is the room's). Each MeshPart is scaled by 100 about its piece pivot and moved so the
//     piece pivot sits at the contract's layoutInRoom position (the room, packs, rail, ticket and
//     seal at the origin). The anchor and camera Parts were authored in room space and are kept.
//   * Each piece Model gets an explicit WorldPivot at its pivot (packs: the middle of the base), and
//     its PrimaryPart is cleared: the importer set one whose PivotOffset is rotated 90 degrees about X
//     (and still at import scale), which overrides the WorldPivot, so any PivotTo/ScaleTo turned the
//     piece (the stage dais stood up as an 11.7-stud arch in Studio).
//   * Every atlas part gets the CS_KitAtlas2 SurfaceAppearance (copied from the Crooked Suburb
//     kit2, already uploaded and RolaWorks-owned); the plain parts (flames, moon, moon glass) stay
//     material-free for the presenter to tint.
//
// Idempotent: a kit whose SHOP_Room is already full size is left unchanged.
//
//   node tools/roblox/normalize-shop-kit.mjs [--check]

import fs from "node:fs";
import path from "node:path";
import crypto from "node:crypto";

const ROOT = path.resolve(path.dirname(new URL(import.meta.url).pathname.replace(/^\/(\w:)/, "$1")), "..", "..");
const KIT = path.join(ROOT, "assets/shop/ShopKit.rbxmx");
const CONTRACT = path.join(ROOT, "assets/shop/shop_kit.json");
const ATLAS_SOURCE = path.join(ROOT, "assets/environment/crooked_suburb/kit2/CS_Barrel.rbxmx");

const SCALE = 100;
const PLAIN = new Set([
	"SHOP_Room_Flames",
	"SHOP_Counter_Flames",
	"SHOP_Stage_Flames",
	"SHOP_Room_Moon",
	"SHOP_Room_MoonGlass",
]);

const contract = JSON.parse(fs.readFileSync(CONTRACT, "utf8"));
const layout = contract.layoutInRoom;

// The piece a part belongs to (its Model), and that piece's pivot in room space.
function pivotOf(piece) {
	const at = layout[piece];
	return Array.isArray(at) ? at : [0, 0, 0];
}

const num = (s) => Number.parseFloat(s);
const fmt = (n) => String(Math.round(n * 1e6) / 1e6);

function vecBlock(xml, name) {
	const re = new RegExp(`<Vector3 name="${name}">\\s*<X>([^<]+)</X>\\s*<Y>([^<]+)</Y>\\s*<Z>([^<]+)</Z>\\s*</Vector3>`);
	const m = xml.match(re);
	return m ? { re, v: [num(m[1]), num(m[2]), num(m[3])] } : null;
}

function cfBlock(xml) {
	const re = /<CoordinateFrame name="CFrame">\s*<X>([^<]+)<\/X>\s*<Y>([^<]+)<\/Y>\s*<Z>([^<]+)<\/Z>/;
	const m = xml.match(re);
	return m ? { re, v: [num(m[1]), num(m[2]), num(m[3])] } : null;
}

function atlasTemplate() {
	const src = fs.readFileSync(ATLAS_SOURCE, "utf8");
	const m = src.match(/<Item class="SurfaceAppearance"[\s\S]*?<\/Item>/);
	if (!m || !m[0].includes("CS_KitAtlas2")) {
		throw new Error(`no CS_KitAtlas2 SurfaceAppearance in ${ATLAS_SOURCE}`);
	}
	// Each copy needs its own referent; Roblox regenerates the ids we drop.
	return m[0]
		.replace(/\s*<UniqueId name="(HistoryId|UniqueId)">[^<]*<\/UniqueId>/g, "")
		.replace(/^\s+/gm, "");
}

function referent() {
	return "RBX" + crypto.randomBytes(16).toString("hex").toUpperCase();
}

function pivotXml(p) {
	return `<OptionalCoordinateFrame name="WorldPivotData"><CFrame><X>${fmt(p[0])}</X><Y>${fmt(p[1])}</Y><Z>${fmt(p[2])}</Z><R00>1</R00><R01>0</R01><R02>0</R02><R10>0</R10><R11>1</R11><R12>0</R12><R20>0</R20><R21>0</R21><R22>1</R22></CFrame></OptionalCoordinateFrame>`;
}

const check = process.argv.includes("--check");
let xml = fs.readFileSync(KIT, "utf8");

// The piece Models must pivot on their WorldPivot, never on an importer PrimaryPart. Idempotent.
const PRIMARY_REF = /<Ref name="PrimaryPart">RBX[0-9A-Fa-f]+<\/Ref>/g;
const primaryRefs = (xml.match(PRIMARY_REF) || []).length;
if (primaryRefs > 0) {
	if (check) {
		console.error(`[normalize-shop-kit] ${primaryRefs} piece Models still have a PrimaryPart`);
		process.exit(1);
	}
	xml = xml.replace(PRIMARY_REF, '<Ref name="PrimaryPart">null</Ref>');
	fs.writeFileSync(KIT, xml);
	console.log(`[normalize-shop-kit] cleared ${primaryRefs} importer PrimaryPart refs`);
}

// Already normalized?
const roomPart = xml.match(/<Item class="MeshPart"(?:(?!<Item class=)[\s\S])*?<string name="Name">SHOP_Room<\/string>/);
const roomSize = roomPart ? vecBlock(roomPart[0], "size") : null;
if (roomSize && roomSize.v[0] > 1) {
	console.log("[normalize-shop-kit] kit is already in room space; nothing to do");
	process.exit(0);
}
if (check) {
	console.error("[normalize-shop-kit] kit is NOT normalized (SHOP_Room is import scale)");
	process.exit(1);
}

// The import origin: SHOP_Room's imported centre minus its contract centre at import scale.
const roomCf = cfBlock(roomPart[0]).v;
const roomCentre = contract.pieces.SHOP_Room.parts.SHOP_Room.boundsCentreFromPartOrigin;
const IMPORT_ORIGIN = roomCf.map((v, i) => v - roomCentre[i] / SCALE);
console.log(`[normalize-shop-kit] import origin ${IMPORT_ORIGIN.map(fmt).join(", ")}`);

const sa = atlasTemplate();
let scaled = 0;
let textured = 0;
let pivots = 0;

// Walk the piece Models (direct children of the kit Model): each MeshPart inside takes its piece's
// transform. A MeshPart's own Properties block ends before its children, so we edit property by
// property inside each MeshPart opening chunk.
xml = xml.replace(/<Item class="Model" referent="[^"]+">\s*<Properties>[\s\S]*?<\/Properties>/g, (block) => {
	const name = (block.match(/<string name="Name">([^<]+)<\/string>/) || [])[1];
	if (!name || name === "ShopKit" || !name.startsWith("SHOP_")) return block;
	pivots++;
	return block.replace(/<OptionalCoordinateFrame name="WorldPivotData">[\s\S]*?<\/OptionalCoordinateFrame>/, pivotXml(pivotOf(name)));
});

// Each MeshPart: find its piece by name (the longest SHOP_* piece prefix in the contract).
const pieceNames = Object.keys(contract.pieces).sort((a, b) => b.length - a.length);
function pieceOf(partName) {
	if (partName.startsWith("SHOP_Room")) return "SHOP_Room"; // _Shelves, _Drapes share the room pivot
	return pieceNames.find((p) => partName === p || partName.startsWith(p + "_")) || partName;
}

xml = xml.replace(/<Item class="MeshPart" referent="[^"]+">\s*<Properties>[\s\S]*?<\/Properties>/g, (block) => {
	const name = (block.match(/<string name="Name">([^<]+)<\/string>/) || [])[1];
	const piece = pieceOf(name);
	const pivot = pivotOf(piece);
	const importPivot = pivot.map((v, i) => v + IMPORT_ORIGIN[i]);

	const cf = cfBlock(block);
	const size = vecBlock(block, "size");
	if (!cf || !size) throw new Error(`MeshPart ${name}: missing CFrame or size`);
	const pos = cf.v.map((v, i) => pivot[i] + (v - importPivot[i]) * SCALE);
	const newSize = size.v.map((v) => v * SCALE);
	block = block.replace(cf.re, `<CoordinateFrame name="CFrame"><X>${fmt(pos[0])}</X><Y>${fmt(pos[1])}</Y><Z>${fmt(pos[2])}</Z>`);
	block = block.replace(size.re, `<Vector3 name="size"><X>${fmt(newSize[0])}</X><Y>${fmt(newSize[1])}</Y><Z>${fmt(newSize[2])}</Z></Vector3>`);
	scaled++;

	if (!PLAIN.has(name)) {
		block += "\n" + sa.replace(/referent="[^"]+"/, `referent="${referent()}"`);
		textured++;
	}
	return block;
});

fs.writeFileSync(KIT, xml);
console.log(`[normalize-shop-kit] scaled ${scaled} MeshParts, ${textured} with CS_KitAtlas2, ${pivots} piece pivots set`);
