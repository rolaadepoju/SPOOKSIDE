// Writes the PIECES and SCENERY tables of src/shared/UX/ShopMerchView.luau from the Blender build's
// manifest (assets/shop/shop_kit.json "merch"). `--check` only compares (the static UI checks run it).
//
//   node tools/shop/sync-merch-view.mjs [--check]
import { readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const root = join(dirname(fileURLToPath(import.meta.url)), "..", "..");
const manifestPath = join(root, "assets", "shop", "shop_kit.json");
const modulePath = join(root, "src", "shared", "UX", "ShopMerchView.luau");

const TINT = {
	SHOP_Pass_Plinth: "plum", SHOP_Pass_Key: "brass", SHOP_Pass_Plaque: "wood", SHOP_Pass_Keyring: "brass",
	SHOP_Pass_TicketRack: "wood", SHOP_Pass_MusicBox: "wood", SHOP_Pass_Cabinet: "wood", SHOP_Pass_Scrapbook: "plum",
	SHOP_Bundle_Box: "plum", SHOP_Parcel: "wax", SHOP_Mannequin: "wax", SHOP_WardrobeRack: "wood", SHOP_TitleBoard: "wood",
	SHOP_FrameWall: "plum", SHOP_BannerRack: "plum", SHOP_BadgeBoard: "plum", SHOP_Register: "brass", SHOP_CrateCorner: "wood",
	SHOP_TicketRoll: "wax", SHOP_CandleStand: "brass", SHOP_Sign: "wood", SHOP_BPBoard: "teal", SHOP_EmoteStage: "plum", SHOP_Shelf: "wood",
};

export function generate() {
	const m = JSON.parse(readFileSync(manifestPath, "utf8"));
	const merch = m.merch;
	const names = new Set();
	for (const e of merch.scenery) names.add(e.piece);
	for (const list of Object.values(merch.passShelf.props)) for (const n of list) names.add(n);
	names.add(merch.passShelf.plinth);
	names.add(merch.bundlePackage.box);
	names.add(merch.bundlePackage.parcel);
	const f = (n) => Number(n.toFixed(2));
	let out = "local PIECES: { [string]: Piece } = {\n";
	for (const n of [...names].sort()) {
		const [x, y, z] = m.pieces[n].parts[n].sizeStuds;
		out += `\t${n} = { size = { ${f(x)}, ${f(y)}, ${f(z)} }, tint = "${TINT[n] ?? "wood"}", triangles = ${m.pieces[n].triangles} },\n`;
	}
	out += "}\n\nlocal SCENERY: { Placement } = {\n";
	for (const e of merch.scenery) {
		out += `\t{ piece = "${e.piece}", position = { ${e.position.map(f).join(", ")} }, yaw = ${e.yawDeg}, scale = ${e.scale}, group = "${e.group}" },\n`;
	}
	out += "}\n";
	return out;
}

const begin = "-- BEGIN GENERATED\n";
const end = "-- END GENERATED";

export function splice(source, data) {
	const a = source.indexOf(begin);
	const b = source.indexOf(end);
	if (a < 0 || b < 0) throw new Error("ShopMerchView.luau lost its GENERATED markers");
	return source.slice(0, a + begin.length) + data + source.slice(b);
}

// Whitespace-insensitive (StyLua reflows the generated lines).
export function normalise(text) {
	return text.replace(/\s+/g, "").replace(/,\}/g, "}").replace(/,\)/g, ")");
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
	const source = readFileSync(modulePath, "utf8");
	const data = generate();
	if (process.argv.includes("--check")) {
		const a = source.indexOf(begin) + begin.length;
		const b = source.indexOf(end);
		if (normalise(source.slice(a, b)) !== normalise(data)) {
			console.error("ShopMerchView.luau drifted from assets/shop/shop_kit.json: run node tools/shop/sync-merch-view.mjs");
			process.exit(1);
		}
		console.log("sync-merch-view: in step with the manifest");
	} else {
		writeFileSync(modulePath, splice(source, data));
		console.log("sync-merch-view: wrote ShopMerchView.luau");
	}
}
