#!/usr/bin/env node
// Coin finish skin templates: clone SS_<M>_Default_FBX.rbxmx into SS_<M>_Skin_Alt_FBX.rbxmx with ONLY the body
// SurfaceAppearance ColorMap and RoughnessMap swapped to the uploaded finish textures, and the body TexturePack dropped
// (the same pattern as SS_Vampire_Skin_Alt_FBX.rbxmx versus SS_Vampire_Default_FBX.rbxmx). Meshes, Eyes/Face/Glow,
// rig, attachments and every id other than those two are copied byte for byte.
//
//   node tools/skins/build-finish-templates.mjs <map.json> [--out <dir>] [--only werewolf,ghost] [--force]
//   node tools/skins/build-finish-templates.mjs --check [<map.json>]
//   node tools/skins/build-finish-templates.mjs --write-manifest
//
// Every command takes --kind coin (default: the nine Coin finishes, SS_<M>_Skin_Alt_FBX) or --kind mastered (the ten candle-10
// MASTERED skins, SS_<M>_Skin_Mastered_FBX, files SS_<M>_Skin_Mastered_{Color,Roughness}.png, manifest
// assets/skin_manifests/mastered_skins_upload.json). The mastered kind includes the Vampire (same SS_Vampire_Default_FBX
// template layout) and builds only from an ids map, so nothing is generated before the owner has uploaded the PNGs:
//   node tools/skins/build-finish-templates.mjs --kind mastered <mastered_ids.json>
//
// <map.json> is { "SS_Werewolf_Skin_Alt_Color.png": "123456789", "SS_Werewolf_Skin_Alt_Roughness.png": "987654321", ... }
// (the Roblox image asset ids the owner got from the upload, never invented). The tool refuses a missing, zero,
// non-numeric or duplicated id, and refuses to write a template unless BOTH of its ids are present.
// Default output: assets/skins/. Nothing is uploaded and no Roblox call is made.
//
// --check validates (no map needed): the manifest, the PNGs (exist, 1024 Color / 512 Roughness like the defaults), the
// default templates (one body SurfaceAppearance with ColorMap, RoughnessMap and TexturePack) and, for any finish template
// already on disk, that it differs from its default in exactly the model name, ColorMap, RoughnessMap and TexturePack
// lines. With a map it also validates the map against the manifest.

import { createHash } from "node:crypto";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..", "..");
const SKINS_DIR = path.join(ROOT, "assets", "skins");

// monsterKey -> display name used in the files; finish names are the design names (docs/art/skins/COIN_FINISHES.md).
const COIN_MONSTERS = [
	["werewolf", "Werewolf", "Rainwalker"],
	["witch", "Witch", "Tea & Ink"],
	["ghost", "Ghost", "Moonwash"],
	["skeleton", "Skeleton", "Aged Ivory"],
	["mummy", "Mummy", "Tea-Stained Linen"],
	["patchwork", "Patchwork", "Sunday Stitch"],
	["scarecrow", "Scarecrow", "Blue Harvest"],
	["gargoyle", "Gargoyle", "Mossed Slate"],
	["slime", "Slime", "Blackberry"],
];
// the MASTERED finish: one design name for all ten (docs/art/skins/MASTERED_SKINS.md)
const MASTERED_MONSTERS = [...COIN_MONSTERS.map(([k, M]) => [k, M, "Candle-Gilt"]), ["vampire", "Vampire", "Candle-Gilt"]];
const KINDS = {
	coin: { monsters: COIN_MONSTERS, suffix: "Alt", folder: "alt", manifest: "coin_finishes_upload.json", label: "nine Coin finish", catalogSuffix: "skin_alt" },
	mastered: { monsters: MASTERED_MONSTERS, suffix: "Mastered", folder: "mastered", manifest: "mastered_skins_upload.json", label: "ten MASTERED", catalogSuffix: "skin_mastered", metal: true },
};
const argvKind = process.argv.includes("--kind") ? process.argv[process.argv.indexOf("--kind") + 1] : "coin";
if (!KINDS[argvKind]) fail("--kind must be coin or mastered");
const K = KINDS[argvKind];
const MONSTERS = K.monsters;
const MANIFEST = path.join(ROOT, "assets", "skin_manifests", K.manifest);
const SIZES = { color: 1024, roughness: 512, metalness: 512 };
const ROLE_NAME = { color: "Color", roughness: "Roughness", metalness: "Metalness" };
const ROLE_MAP = { color: "ColorMap", roughness: "RoughnessMap", metalness: "MetalnessMap" };
const roles = () => (K.metal ? ["color", "roughness", "metalness"] : ["color", "roughness"]);

function fail(msg) {
	console.error("build-finish-templates: " + msg);
	process.exit(1);
}

function pngSize(file) {
	const b = fs.readFileSync(file);
	if (b.length < 24 || b.toString("latin1", 1, 4) !== "PNG") fail(`${file} is not a PNG`);
	return [b.readUInt32BE(16), b.readUInt32BE(20)];
}

function sha256(file) {
	return createHash("sha256").update(fs.readFileSync(file)).digest("hex");
}

function pngPath(key, M, role) {
	return `art/textures/${key}/skins/${K.folder}/SS_${M}_Skin_${K.suffix}_${ROLE_NAME[role]}.png`;
}

function writeManifest() {
	const files = [];
	for (const [key, M, finish] of MONSTERS) {
		for (const role of roles()) {
			const rel = pngPath(key, M, role);
			const abs = path.join(ROOT, rel);
			if (!fs.existsSync(abs)) fail(`missing ${rel}`);
			const [w, h] = pngSize(abs);
			files.push({
				file: path.basename(rel),
				path: rel,
				role,
				monster: key,
				finish,
				catalogId: `${key}_${K.catalogSuffix}`,
				templateName: `SS_${M}_Skin_${K.suffix}_FBX`,
				defaultTemplate: `SS_${M}_Default_FBX`,
				width: w,
				height: h,
				sha256: sha256(abs),
				robloxType: "Image (assetTypeId 1)",
				goesIn: `${ROLE_MAP[role]} of the SurfaceAppearance under SS_${M}_Default_Body`,
			});
		}
	}
	const doc = {
		_comment:
			`Upload manifest for the ${K.label} skins. Upload each PNG as an Image under the owner's creator (RolaWorks), then write { fileName: assetId } and run node tools/skins/build-finish-templates.mjs --kind ${argvKind} <map.json>. No ids exist yet; never invent one.`,
		status: argvKind === "mastered" ? "PENDING_OWNER_UPLOAD" : "AUTHORED, NOT UPLOADED",
		generator: `node tools/skins/build-finish-templates.mjs --kind ${argvKind} --write-manifest`,
		files,
	};
	fs.mkdirSync(path.dirname(MANIFEST), { recursive: true });
	fs.writeFileSync(MANIFEST, JSON.stringify(doc, null, "\t") + "\n");
	console.log(`wrote ${path.relative(ROOT, MANIFEST)} (${files.length} files)`);
}

function loadManifest() {
	if (!fs.existsSync(MANIFEST)) fail(`${path.relative(ROOT, MANIFEST)} is missing (run --write-manifest)`);
	return JSON.parse(fs.readFileSync(MANIFEST, "utf8"));
}

function loadMap(file) {
	if (!fs.existsSync(file)) fail(`map file not found: ${file}`);
	const raw = JSON.parse(fs.readFileSync(file, "utf8"));
	const map = {};
	const seen = new Map();
	for (const [name, value] of Object.entries(raw)) {
		if (name.startsWith("_")) continue;
		const id = String(value).trim();
		if (!/^[1-9][0-9]{5,19}$/.test(id)) fail(`id for ${name} is missing, zero or not a Roblox asset id: ${JSON.stringify(value)}`);
		if (seen.has(id)) fail(`asset id ${id} is used for both ${seen.get(id)} and ${name}`);
		seen.set(id, name);
		map[name] = id;
	}
	return map;
}

// Locate the body SurfaceAppearance block of a template: the first SurfaceAppearance Item after the Name line of the
// body MeshPart. Returns [startIndex, endIndex] of that Item's text.
function bodyBlock(xml, M) {
	const nameLine = `<string name="Name">SS_${M}_Default_Body</string>`;
	const n = xml.indexOf(nameLine);
	if (n < 0) return null;
	const s = xml.indexOf('<Item class="SurfaceAppearance"', n);
	if (s < 0) return null;
	const e = xml.indexOf("</Item>", s);
	if (e < 0) return null;
	return [s, e + "</Item>".length];
}

const RE_COLOR = /(<Content name="ColorMap"><url>)rbxassetid:\/\/[0-9]+(<\/url><\/Content>)/;
const RE_ROUGH = /(<Content name="RoughnessMap"><url>)rbxassetid:\/\/[0-9]+(<\/url><\/Content>)/;
const RE_METAL = /(<Content name="MetalnessMap">)(?:<null><\/null>|<url>rbxassetid:\/\/[0-9]+<\/url>)(<\/Content>)/;
const RE_PACK = /<Content name="TexturePack"><url>rbxassetid:\/\/[0-9]+<\/url><\/Content>/;

function buildTemplate(M, colorId, roughId, metalId) {
	// the model keeps the default template's structure; only its name and the two body ids change
	const src = path.join(SKINS_DIR, `SS_${M}_Default_FBX.rbxmx`);
	if (!fs.existsSync(src)) fail(`default template missing: ${path.relative(ROOT, src)}`);
	const xml = fs.readFileSync(src, "utf8");
	const blk = bodyBlock(xml, M);
	if (!blk) fail(`no body SurfaceAppearance found in ${path.basename(src)}`);
	let body = xml.slice(blk[0], blk[1]);
	for (const [re, label] of [[RE_COLOR, "ColorMap"], [RE_ROUGH, "RoughnessMap"], [RE_PACK, "TexturePack"]]) {
		if (!re.test(body)) fail(`${path.basename(src)} body SurfaceAppearance has no ${label} url`);
	}
	body = body
		.replace(RE_COLOR, `$1rbxassetid://${colorId}$2`)
		.replace(RE_ROUGH, `$1rbxassetid://${roughId}$2`)
		.replace(RE_PACK, '<Content name="TexturePack"><null></null></Content>');
	if (metalId) {
		if (!RE_METAL.test(body)) fail(`${path.basename(src)} body SurfaceAppearance has no MetalnessMap`);
		body = body.replace(RE_METAL, `$1<url>rbxassetid://${metalId}</url>$2`);
	}
	let out = xml.slice(0, blk[0]) + body + xml.slice(blk[1]);
	const modelName = `<string name="Name">SS_${M}_Default_FBX</string>`;
	if (out.split(modelName).length !== 2) fail(`expected exactly one model name line ${modelName}`);
	out = out.replace(modelName, `<string name="Name">SS_${M}_Skin_${K.suffix}_FBX</string>`);
	return out;
}

// Lines that differ between a default template and a finish template (used by --check).
function diffLines(a, b) {
	const la = a.split("\n");
	const lb = b.split("\n");
	if (la.length !== lb.length) return ["line count differs"];
	const out = [];
	for (let i = 0; i < la.length; i++) if (la[i] !== lb[i]) out.push(lb[i].trim());
	return out;
}

function check(mapFile) {
	const manifest = loadManifest();
	const errors = [];
	const entries = manifest.files ?? [];
	for (const [key, M] of MONSTERS) {
		for (const role of roles()) {
			const e = entries.find((x) => x.monster === key && x.role === role);
			if (!e) {
				errors.push(`manifest has no ${key} ${role}`);
				continue;
			}
			if (e.templateName !== `SS_${M}_Skin_${K.suffix}_FBX`) errors.push(`${e.file}: wrong templateName ${e.templateName}`);
			const abs = path.join(ROOT, e.path);
			if (!fs.existsSync(abs)) {
				errors.push(`${e.path} does not exist`);
				continue;
			}
			const [w, h] = pngSize(abs);
			const want = SIZES[role];
			if (w !== want || h !== want) errors.push(`${e.path} is ${w}x${h}, expected ${want}x${want}`);
			if (e.sha256 !== sha256(abs)) errors.push(`${e.path} changed since the manifest was written (re-run --write-manifest)`);
		}
		const dflt = path.join(SKINS_DIR, `SS_${M}_Default_FBX.rbxmx`);
		if (!fs.existsSync(dflt)) {
			errors.push(`default template missing: SS_${M}_Default_FBX.rbxmx`);
			continue;
		}
		const xml = fs.readFileSync(dflt, "utf8");
		const blk = bodyBlock(xml, M);
		if (!blk) errors.push(`SS_${M}_Default_FBX.rbxmx: body SurfaceAppearance not found`);
		else {
			const body = xml.slice(blk[0], blk[1]);
			if (!RE_COLOR.test(body) || !RE_ROUGH.test(body) || !RE_PACK.test(body)) errors.push(`SS_${M}_Default_FBX.rbxmx: body ColorMap/RoughnessMap/TexturePack not all set`);
		}
		const alt = path.join(SKINS_DIR, `SS_${M}_Skin_${K.suffix}_FBX.rbxmx`);
		if (fs.existsSync(alt)) {
			const d = diffLines(xml, fs.readFileSync(alt, "utf8"));
			const bad = d.filter((l) => !/^<string name="Name">SS_.*_FBX<\/string>$|name="ColorMap"|name="RoughnessMap"|name="MetalnessMap"|name="TexturePack"/.test(l));
			if (bad.length || d.length > (K.metal ? 5 : 4)) errors.push(`SS_${M}_Skin_${K.suffix}_FBX.rbxmx differs from its default beyond name/ColorMap/RoughnessMap/MetalnessMap/TexturePack: ${bad.join(" | ")}`);
		}
	}
	if (mapFile) {
		const map = loadMap(mapFile);
		const names = new Set(entries.map((e) => e.file));
		for (const n of Object.keys(map)) if (!names.has(n)) errors.push(`map entry ${n} is not in the manifest`);
		for (const n of names) if (!(n in map)) errors.push(`map is missing ${n}`);
	}
	if (errors.length) {
		for (const e of errors) console.error("CHECK FAIL: " + e);
		process.exit(1);
	}
	console.log(`CHECK OK: ${entries.length} PNGs (${MONSTERS.length} ${argvKind} finishes), default templates intact${mapFile ? ", map complete" : ""}.`);
}

function main() {
	const args = process.argv.slice(2);
	if (args.includes("--write-manifest")) return writeManifest();
	if (args.includes("--check")) return check(args.find((a) => !a.startsWith("--") && args[args.indexOf(a) - 1] !== "--kind"));
	const mapFile = args.find((a) => !a.startsWith("--") && !["--out", "--only", "--kind"].includes(args[args.indexOf(a) - 1]));
	if (!mapFile) fail("usage: build-finish-templates.mjs [--kind coin|mastered] <map.json> [--out <dir>] [--only a,b] [--force] | --check [<map.json>] | --write-manifest");
	const outDir = args.includes("--out") ? path.resolve(args[args.indexOf("--out") + 1]) : SKINS_DIR;
	const only = args.includes("--only") ? args[args.indexOf("--only") + 1].split(",") : null;
	const force = args.includes("--force");
	const manifest = loadManifest();
	const map = loadMap(mapFile);
	const known = new Set(manifest.files.map((e) => e.file));
	for (const n of Object.keys(map)) if (!known.has(n)) fail(`map entry ${n} is not in the manifest (${path.relative(ROOT, MANIFEST)})`);
	fs.mkdirSync(outDir, { recursive: true });
	let built = 0;
	for (const [key, M] of MONSTERS) {
		if (only && !only.includes(key)) continue;
		const cName = `SS_${M}_Skin_${K.suffix}_Color.png`;
		const rName = `SS_${M}_Skin_${K.suffix}_Roughness.png`;
		const mName = `SS_${M}_Skin_${K.suffix}_Metalness.png`;
		if (!(cName in map) || !(rName in map) || (K.metal && !(mName in map))) fail(`${key}: need ${cName}, ${rName}${K.metal ? " and " + mName : ""} in the map (refusing a half-swapped template)`);
		const dest = path.join(outDir, `SS_${M}_Skin_${K.suffix}_FBX.rbxmx`);
		if (fs.existsSync(dest) && !force) fail(`${dest} exists (pass --force to overwrite)`);
		fs.writeFileSync(dest, buildTemplate(M, map[cName], map[rName], K.metal ? map[mName] : null));
		console.log(`wrote ${dest}`);
		built++;
	}
	if (built === 0) fail("nothing built (check --only)");
}

main();
