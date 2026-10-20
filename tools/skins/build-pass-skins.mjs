#!/usr/bin/env node
// Midnight Mail pass skins: the upload manifest, its check, and the repaint-only template builder.
//
//   node tools/skins/build-pass-skins.mjs --write-manifest     write assets/skin_manifests/pass_skins_upload.json
//   node tools/skins/build-pass-skins.mjs --check              validate manifest, files, hashes, budgets (no ids needed)
//   node tools/skins/build-pass-skins.mjs <map.json> [--out <dir>] [--force]
//        build the REPAINT-ONLY template (SS_Mm_Skin_Postage_Paid_FBX.rbxmx: the Werewolf default with ONLY the body
//        ColorMap/RoughnessMap swapped) from the Roblox Image ids the owner got from the upload. The six skins that carry an
//        accessory mesh need Studio's 3D Importer (docs/art/battle_pass/BATTLE_PASS_ART.md); this tool never builds those.
//
// <map.json> is { "SS_Mm_Skin_Postage_Paid_Color.png": "123456789", "SS_Mm_Skin_Postage_Paid_Roughness.png": "987654321" }
// (ids from the upload, never invented; a missing, zero, non-numeric or duplicated id is refused).
// Nothing is uploaded and no Roblox call is made. After an upload the lead records the ids in
// src/shared/Catalog/PassArt.luau (the ONE place) and drops the template in assets/skins/.

import { createHash } from "node:crypto";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..", "..");
const MANIFEST = path.join(ROOT, "assets", "skin_manifests", "pass_skins_upload.json");
const SKINS_DIR = path.join(ROOT, "assets", "skins");

// itemId -> the art. `spec` is the midnight_mail spec module; `accessory` false = repaint only.
const SKINS = [
	{ itemId: "mm_skin_dead_letter_clerk", monster: "witch", M: "Witch", spec: "dead_letter_clerk", item: "Dead_Letter_Clerk", display: "Dead Letter Clerk", tier: 1, track: "premium", accessory: true },
	{ itemId: "mm_skin_parcel_post", monster: "skeleton", M: "Skeleton", spec: "parcel_post", item: "Parcel_Post", display: "Parcel Post", tier: 10, track: "premium", accessory: true },
	{ itemId: "mm_skin_special_handling", monster: "vampire", M: "Vampire", spec: "special_handling", item: "Special_Handling", display: "Special Handling", tier: 16, track: "premium", accessory: true, vampire: true },
	{ itemId: "mm_skin_postage_paid", monster: "werewolf", M: "Werewolf", spec: "postage_paid", item: "Postage_Paid", display: "Postage Paid", tier: 16, track: "free", accessory: false },
	{ itemId: "mm_skin_lost_letter", monster: "ghost", M: "Ghost", spec: "lost_letter", item: "Lost_Letter", display: "Lost Letter", tier: 20, track: "premium", accessory: true },
	{ itemId: "mm_skin_airmail", monster: "mummy", M: "Mummy", spec: "airmail", item: "Airmail", display: "Airmail", tier: 26, track: "premium", accessory: true },
	{ itemId: "mm_skin_night_courier", monster: "werewolf", M: "Werewolf", spec: "night_courier", item: "Night_Courier", display: "Night Courier", tier: 30, track: "premium", accessory: true, eyeDecimation: true },
];
const TRI_LIMIT = 8000;

function fail(msg) {
	console.error("build-pass-skins: " + msg);
	process.exit(1);
}
const sha256 = (file) => createHash("sha256").update(fs.readFileSync(file)).digest("hex");
function pngSize(file) {
	const b = fs.readFileSync(file);
	if (b.length < 24 || b.toString("latin1", 1, 4) !== "PNG") fail(`${file} is not a PNG`);
	return [b.readUInt32BE(16), b.readUInt32BE(20)];
}
const rel = (p) => p.replace(/\\/g, "/");
const abs = (p) => path.join(ROOT, p);

// Template name by the SkinTemplates rule (src/shared/Catalog/SkinTemplates.luau): each underscore part capitalised.
export function templateName(itemId) {
	return "SS_" + itemId.split("_").map((p) => p[0].toUpperCase() + p.slice(1)).join("_") + "_FBX";
}

function paths(s) {
	const stem = `SS_Mm_Skin_${s.item}`;
	if (s.vampire) {
		const ex = "art/blender/vampire/skins/export";
		return {
			stem,
			blend: "art/blender/vampire/skins/Vampire_SpecialHandling.blend",
			fbx: `${ex}/SS_Vampire_SpecialHandling.fbx`,
			bodyColor: `${ex}/SS_Vampire_SpecialHandling_Color.png`,
			bodyRough: `${ex}/SS_Vampire_SpecialHandling_Roughness.png`,
			eyes: `${ex}/SS_Vampire_SpecialHandling_Eyes.png`,
			accColor: `${ex}/SS_Mm_Skin_Special_Handling_Accessory_Color.png`,
			accRough: `${ex}/SS_Mm_Skin_Special_Handling_Accessory_Roughness.png`,
			validation: "docs/art/vampire/skins/pass_special_handling_validation.txt",
			report: null,
		};
	}
	const tex = `art/textures/${s.monster}/skins/pass`;
	return {
		stem,
		blend: `art/blender/monsters/${s.monster}/skins/${stem}.blend`,
		fbx: s.accessory ? `art/blender/monsters/${s.monster}/skins/export/${stem}.fbx` : null,
		bodyColor: `${tex}/${stem}_Color.png`,
		bodyRough: `${tex}/${stem}_Roughness.png`,
		eyes: null,
		accColor: s.accessory ? `${tex}/${stem}_Accessory_Color.png` : null,
		accRough: s.accessory ? `${tex}/${stem}_Accessory_Roughness.png` : null,
		validation: `docs/art/${s.monster}/skins/pass_${s.spec}_validation.txt`,
		report: `docs/art/${s.monster}/skins/pass_${s.spec}_report.json`,
	};
}

function pngEntry(p, role, goesIn, size) {
	const a = abs(p);
	if (!fs.existsSync(a)) fail(`missing ${p}`);
	const [w, h] = pngSize(a);
	if (w !== size || h !== size) fail(`${p} is ${w}x${h}, expected ${size}x${size}`);
	return { file: path.basename(p), path: p, role, width: w, height: h, sha256: sha256(a), robloxType: "Image (assetTypeId 1)", goesIn };
}

function stats(validation) {
	const txt = fs.readFileSync(abs(validation), "utf8");
	const lines = txt.split(/\r?\n/);
	const stat = [...lines].reverse().find((l) => l.startsWith("STATS") && /materials=3|materials=2/.test(l));
	const tri = stat ? Number(/triangles=(\d+)/.exec(stat)[1]) : null;
	const result = lines.filter((l) => l.startsWith("RESULT"));
	const acc = lines.find((l) => l.startsWith("ACC triangles"));
	const gap = lines.find((l) => l.startsWith("CARRYSUMMARY"));
	return { tri, result: result[result.length - 1] ?? "", acc, gap, identical: txt.includes("BODY MESH/UV/WEIGHTS: IDENTICAL") };
}

function entryFor(s) {
	const p = paths(s);
	const tpl = templateName(s.itemId);
	const st = stats(p.validation);
	const uploads = [pngEntry(p.bodyColor, "bodyColor", `ColorMap of the SurfaceAppearance under SS_${s.M}_Default_Body`, 1024), pngEntry(p.bodyRough, "bodyRoughness", `RoughnessMap of the SurfaceAppearance under SS_${s.M}_Default_Body`, 512)];
	if (s.accessory) {
		uploads.push(pngEntry(p.accColor, "accessoryColor", "ColorMap of the SurfaceAppearance under the accessory MeshPart", 256));
		uploads.push(pngEntry(p.accRough, "accessoryRoughness", "RoughnessMap of the SurfaceAppearance under the accessory MeshPart", 128));
	}
	const entry = {
		itemId: s.itemId,
		monster: s.monster,
		skin: s.display,
		passTier: s.tier,
		passTrack: s.track,
		kind: s.accessory ? "accessory-skin" : "repaint-only",
		catalogId: s.itemId,
		templateName: tpl,
		defaultTemplate: `SS_${s.M}_Default_FBX`,
		bodyMeshUnchanged: st.identical,
		validator: { result: st.result, trianglesTotal: st.tri, limit: TRI_LIMIT, carry: st.gap ?? null, accessory: st.acc ?? null },
		blend: p.blend,
	};
	if (s.eyeDecimation) entry.eyeDecimation = "The template's Eyes mesh is the premium template's 120-triangle decimated copy (same UVs, vertex group, texture); the default blend and template are untouched.";
	if (s.vampire) entry.eyesTexture = { path: p.eyes, note: "byte-identical to the default's Eyes map (eyelights are their own cosmetic category); reuse the default's existing uploaded Eyes image, do not upload a second copy" };
	if (s.accessory) {
		const fbx = abs(p.fbx);
		if (!fs.existsSync(fbx)) fail(`missing ${p.fbx}`);
		entry.fbx = { path: p.fbx, sha256: sha256(fbx), bytes: fs.statSync(fbx).size };
		entry.import3d = {
			where: "Studio > Avatar > Import 3D, creator RolaWorks",
			settings: "Custom rig (existing skeleton), Scale Unit Stud x1, Front/Top (the FBX is already exported with axis -Z forward, Y up, global scale 0.01); Upload unchecked until the result is inspected",
			expectMeshParts: [`SS_${s.M}_Default_Body`, s.vampire ? "SS_Mm_Skin_Special_Handling_Accessory" : `SS_Mm_Skin_${s.item}_Accessory`, "plus the default's eyes/face/glow mesh and the socket attachments"],
		};
		entry.assemble = `Save the imported model as ${tpl} (root Model named exactly ${tpl}), set the body and accessory SurfaceAppearance maps from the uploaded Image ids above, export it as assets/skins/${tpl}.rbxmx (like docs/art/vampire/skins/README.md).`;
	} else {
		entry.assemble = `node tools/skins/build-pass-skins.mjs <map.json> clones SS_${s.M}_Default_FBX.rbxmx into assets/skins/${tpl}.rbxmx with ONLY the body ColorMap/RoughnessMap swapped (no Studio import needed).`;
	}
	entry.uploads = uploads;
	const reviewNames = ["vs_default", "front", "34", "side", "back", "closeup", "night", "night_34", "night_back", "default_front", "default_34", "default_back"];
	entry.review = reviewNames.map((v) => `docs/art/battle_pass/skins/mm_${s.spec}_${v}.png`).filter((f) => fs.existsSync(abs(f)));
	entry.reviewSheet = "docs/art/battle_pass/MIDNIGHT_MAIL_SKINS_SHEET.png";
	entry.registry = {
		file: "src/shared/Catalog/PassArt.luau",
		where: `SKINS.${s.itemId}`,
		steps: ["drop the assembled template in assets/skins/", `set SKINS.${s.itemId}.final = true (the catalog row becomes FINAL with previewRef ${tpl})`],
	};
	entry.status = "AUTHORED, NOT UPLOADED";
	return entry;
}

function writeManifest() {
	const skins = SKINS.map(entryFor);
	const doc = {
		_comment:
			"Upload manifest for the seven Midnight Mail pass skins (Battle Pass 'midnight_mail' v1). Upload the listed PNGs as Images under RolaWorks, import each FBX in Studio's 3D Importer, assemble SS_Mm_Skin_<Item>_FBX, then record the finish in PassArt.luau. No ids exist; never invent one. Do not upload from this branch without the owner. The catalog rows stay AUTHORED (never FINAL) until the template exists and is seen in Studio.",
		status: "AUTHORED, NOT UPLOADED",
		generator: "node tools/skins/build-pass-skins.mjs --write-manifest",
		skins,
	};
	fs.mkdirSync(path.dirname(MANIFEST), { recursive: true });
	fs.writeFileSync(MANIFEST, JSON.stringify(doc, null, "\t") + "\n");
	console.log(`wrote ${rel(path.relative(ROOT, MANIFEST))} (${skins.length} skins)`);
}

function check() {
	if (!fs.existsSync(MANIFEST)) fail("pass_skins_upload.json is missing (run --write-manifest)");
	const doc = JSON.parse(fs.readFileSync(MANIFEST, "utf8"));
	const errors = [];
	const names = new Set();
	for (const s of SKINS) {
		const e = doc.skins.find((x) => x.itemId === s.itemId);
		if (!e) {
			errors.push(`manifest has no ${s.itemId}`);
			continue;
		}
		if (e.templateName !== templateName(s.itemId)) errors.push(`${s.itemId}: wrong templateName ${e.templateName}`);
		if (names.has(e.templateName)) errors.push(`${e.templateName} is used twice`);
		names.add(e.templateName);
		if (!e.bodyMeshUnchanged) errors.push(`${s.itemId}: the body mesh/UV/weights differ from the default`);
		if (e.validator.trianglesTotal == null || e.validator.trianglesTotal > TRI_LIMIT) errors.push(`${s.itemId}: ${e.validator.trianglesTotal} triangles (limit ${TRI_LIMIT})`);
		for (const u of e.uploads) {
			const a = abs(u.path);
			if (!fs.existsSync(a)) errors.push(`${u.path} does not exist`);
			else if (sha256(a) !== u.sha256) errors.push(`${u.path} changed since the manifest was written (re-run --write-manifest)`);
		}
		if (e.fbx) {
			const a = abs(e.fbx.path);
			if (!fs.existsSync(a)) errors.push(`${e.fbx.path} does not exist`);
			else if (sha256(a) !== e.fbx.sha256) errors.push(`${e.fbx.path} changed since the manifest was written`);
		}
		if (e.status !== "AUTHORED, NOT UPLOADED") errors.push(`${s.itemId}: status ${e.status}`);
		if (JSON.stringify(e).match(/rbxassetid|"assetId"\s*:\s*"?\d{5,}/)) errors.push(`${s.itemId}: the manifest must carry no asset id`);
		if (!fs.existsSync(path.join(SKINS_DIR, `SS_${s.M}_Default_FBX.rbxmx`))) errors.push(`default template SS_${s.M}_Default_FBX.rbxmx missing`);
	}
	if (errors.length) {
		for (const e of errors) console.error("CHECK FAIL: " + e);
		process.exit(1);
	}
	console.log(`CHECK OK: ${SKINS.length} pass skins, files and hashes match, every body mesh unchanged, every skin <= ${TRI_LIMIT} triangles, no ids.`);
}

// ---- repaint-only template (the Postage Paid Werewolf) -------------------------------------------------------------
const RE_COLOR = /(<Content name="ColorMap"><url>)rbxassetid:\/\/[0-9]+(<\/url><\/Content>)/;
const RE_ROUGH = /(<Content name="RoughnessMap"><url>)rbxassetid:\/\/[0-9]+(<\/url><\/Content>)/;
const RE_PACK = /<Content name="TexturePack"><url>rbxassetid:\/\/[0-9]+<\/url><\/Content>/;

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

function buildRepaint(s, colorId, roughId) {
	const src = path.join(SKINS_DIR, `SS_${s.M}_Default_FBX.rbxmx`);
	if (!fs.existsSync(src)) fail(`default template missing: ${rel(path.relative(ROOT, src))}`);
	const xml = fs.readFileSync(src, "utf8");
	const n = xml.indexOf(`<string name="Name">SS_${s.M}_Default_Body</string>`);
	const b0 = n < 0 ? -1 : xml.indexOf('<Item class="SurfaceAppearance"', n);
	const b1 = b0 < 0 ? -1 : xml.indexOf("</Item>", b0);
	if (b1 < 0) fail("no body SurfaceAppearance found in the default template");
	let body = xml.slice(b0, b1 + 7);
	for (const [re, label] of [[RE_COLOR, "ColorMap"], [RE_ROUGH, "RoughnessMap"], [RE_PACK, "TexturePack"]]) if (!re.test(body)) fail(`body SurfaceAppearance has no ${label} url`);
	body = body.replace(RE_COLOR, `$1rbxassetid://${colorId}$2`).replace(RE_ROUGH, `$1rbxassetid://${roughId}$2`).replace(RE_PACK, '<Content name="TexturePack"><null></null></Content>');
	let out = xml.slice(0, b0) + body + xml.slice(b1 + 7);
	const modelName = `<string name="Name">SS_${s.M}_Default_FBX</string>`;
	if (out.split(modelName).length !== 2) fail(`expected exactly one model name line ${modelName}`);
	return out.replace(modelName, `<string name="Name">${templateName(s.itemId)}</string>`);
}

function main() {
	const args = process.argv.slice(2);
	if (args.includes("--write-manifest")) return writeManifest();
	if (args.includes("--check")) return check();
	const mapFile = args.find((a, i) => !a.startsWith("--") && args[i - 1] !== "--out");
	if (!mapFile) fail("usage: build-pass-skins.mjs --write-manifest | --check | <map.json> [--out <dir>] [--force]");
	const outDir = args.includes("--out") ? path.resolve(args[args.indexOf("--out") + 1]) : SKINS_DIR;
	const force = args.includes("--force");
	const map = loadMap(mapFile);
	let built = 0;
	for (const s of SKINS.filter((x) => !x.accessory)) {
		const c = `SS_Mm_Skin_${s.item}_Color.png`;
		const r = `SS_Mm_Skin_${s.item}_Roughness.png`;
		if (!(c in map) || !(r in map)) fail(`${s.itemId}: need BOTH ${c} and ${r} in the map (refusing a half-swapped template)`);
		const dest = path.join(outDir, `${templateName(s.itemId)}.rbxmx`);
		if (fs.existsSync(dest) && !force) fail(`${dest} exists (pass --force to overwrite)`);
		fs.mkdirSync(outDir, { recursive: true });
		fs.writeFileSync(dest, buildRepaint(s, map[c], map[r]));
		console.log(`wrote ${dest}`);
		built++;
	}
	if (built === 0) fail("nothing built");
}

main();
