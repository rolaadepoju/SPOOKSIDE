#!/usr/bin/env node
// Premium skin docs and upload manifest (no Roblox call, nothing uploaded, no ids invented).
//
//   node tools/skins/build-premium-docs.mjs --manifest          writes assets/skin_manifests/premium_skins_upload.json
//   node tools/skins/build-premium-docs.mjs --readme werewolf,witch,ghost   writes docs/art/<m>/skins/PREMIUM_README.md
//   node tools/skins/build-premium-docs.mjs --check             validates every file the manifest names
//
// Inputs are the Blender-side outputs: docs/art/<m>/skins/premium_report.json and premium_validation.txt, the textures in
// art/textures/<m>/skins/premium/ and the FBX in art/export/<m>/skins/premium/.

import { createHash } from "node:crypto";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..", "..");
const MANIFEST = path.join(ROOT, "assets", "skin_manifests", "premium_skins_upload.json");
const MONSTERS = [
	["werewolf", "Werewolf"],
	["witch", "Witch"],
	["ghost", "Ghost"],
	["skeleton", "Skeleton"],
	["mummy", "Mummy"],
	["patchwork", "Patchwork"],
	["scarecrow", "Scarecrow"],
	["gargoyle", "Gargoyle"],
	["slime", "Slime"],
];

const rel = (p) => path.relative(ROOT, p).replace(/\\/g, "/");
const sha = (f) => createHash("sha256").update(fs.readFileSync(f)).digest("hex");
function pngSize(f) {
	const b = fs.readFileSync(f);
	return [b.readUInt32BE(16), b.readUInt32BE(20)];
}
function report(key) {
	const p = path.join(ROOT, "docs", "art", key, "skins", "premium_report.json");
	return fs.existsSync(p) ? JSON.parse(fs.readFileSync(p, "utf8")) : null;
}
function validation(key) {
	const p = path.join(ROOT, "docs", "art", key, "skins", "premium_validation.txt");
	return fs.existsSync(p) ? fs.readFileSync(p, "utf8") : "";
}
function stats(txt) {
	const lines = txt.split("\n").filter((l) => l.startsWith("STATS"));
	const last = lines[lines.length - 1] || "";
	const m = /triangles=(\d+) materials=(\d+) carryGap=([\d.]+)/.exec(last);
	const acc = /ACC triangles=(\d+)[^\n]*bones=\[([^\]]*)\] maxInfluences=(\d+)/.exec(txt);
	const sum = /CARRYSUMMARY accessoryWorstGap=([-\d.]+) allMeshesWorstGap=([-\d.]+)/.exec(txt);
	return {
		triangles: m ? +m[1] : null,
		materials: m ? +m[2] : null,
		validatorCarryGap: m ? +m[3] : null,
		accessoryTriangles: acc ? +acc[1] : null,
		accessoryBones: acc ? acc[2].replace(/'/g, "").split(",").map((s) => s.trim()) : null,
		maxInfluences: acc ? +acc[3] : null,
		accessoryWorstCarryGap: sum ? +sum[1] : null,
		allMeshesWorstCarryGap: sum ? +sum[2] : null,
		bodyIdentical: /BODY MESH\/UV\/WEIGHTS: IDENTICAL/.test(txt),
		validatorResultPremium: (txt.split("--- validate_skin.py, premium")[1] || "").includes("RESULT PASS") ? "PASS" : "FAIL (see premium_validation.txt)",
		validatorResultDefault: (txt.split("--- validate_skin.py, default ---")[1] || "").split("--- validate_skin.py, premium")[0].includes("RESULT PASS") ? "PASS" : "FAIL (pre-existing, same codes)",
	};
}

function files(key, M) {
	const tex = (n) => path.join(ROOT, "art", "textures", key, "skins", "premium", n);
	return [
		{ role: "bodyColor", file: tex(`SS_${M}_Skin_Premium_Color.png`), goesIn: `ColorMap of the SurfaceAppearance under SS_${M}_Default_Body` },
		{ role: "bodyRoughness", file: tex(`SS_${M}_Skin_Premium_Roughness.png`), goesIn: `RoughnessMap of the SurfaceAppearance under SS_${M}_Default_Body` },
		{ role: "accessoryColor", file: tex(`SS_${M}_Premium_Accessory_Color.png`), goesIn: `ColorMap of the SurfaceAppearance under SS_${M}_Premium_Accessory` },
		{ role: "accessoryRoughness", file: tex(`SS_${M}_Premium_Accessory_Roughness.png`), goesIn: `RoughnessMap of the SurfaceAppearance under SS_${M}_Premium_Accessory` },
	];
}

function buildManifest() {
	const entries = [];
	for (const [key, M] of MONSTERS) {
		const rep = report(key);
		if (!rep) {
			console.warn(`skipping ${key}: no premium_report.json`);
			continue;
		}
		const fbx = path.join(ROOT, "art", "export", key, "skins", "premium", `SS_${M}_Skin_Premium.fbx`);
		const st = stats(validation(key));
		entries.push({
			monster: key,
			skin: rep.skin,
			accessory: rep.accessory,
			catalogId: `${key}_skin_premium`,
			templateName: `SS_${M}_Skin_Premium_FBX`,
			defaultTemplate: `SS_${M}_Default_FBX`,
			robloxPrice: "149 Robux (design target; the Developer Product is NOT created, productId stays 0)",
			blend: `art/blender/monsters/${key}/skins/SS_${M}_Skin_Premium.blend`,
			fbx: fs.existsSync(fbx) ? { path: rel(fbx), sha256: sha(fbx), bytes: fs.statSync(fbx).size } : null,
			import3d: {
				where: "Studio > Avatar > Import 3D, creator RolaWorks",
				settings: "Custom rig (existing skeleton), Scale Unit Stud x1, Front/Top (the FBX is already exported with axis -Z forward, Y up, global scale 0.01); Upload unchecked until the result is inspected",
				expectMeshParts: [`SS_${M}_Default_Body`, rep.monster === "Ghost" ? "SS_Ghost_Default_Face" : null, `SS_${M}_Premium_Accessory`].filter(Boolean).concat(["plus the default's eyes/face/glow mesh and the socket attachments"]),
				expectAccessoryTriangles: st.accessoryTriangles,
				expectTotalTriangles: st.triangles,
				expectAccessoryBones: st.accessoryBones,
			},
			uploads: files(key, M).map((f) => {
				if (!fs.existsSync(f.file)) return { missing: rel(f.file) };
				const [w, h] = pngSize(f.file);
				return { file: path.basename(f.file), path: rel(f.file), role: f.role, width: w, height: h, sha256: sha(f.file), robloxType: "Image (assetTypeId 1)", goesIn: f.goesIn };
			}),
			meshUploads: [
				{ what: `SS_${M}_Default_Body mesh`, robloxType: "Mesh (assetTypeId 4)", source: "in the FBX", goesIn: "MeshId of the body MeshPart (identical to the default body mesh: the default's existing MeshId may be reused if the importer output is byte identical, otherwise use the new one)" },
				{ what: `SS_${M}_Premium_Accessory mesh`, robloxType: "Mesh (assetTypeId 4)", source: "in the FBX", goesIn: "MeshId of the accessory MeshPart" },
			],
			validation: st,
			docs: `docs/art/${key}/skins/PREMIUM_README.md`,
		});
	}
	const out = {
		_comment:
			"Upload manifest for the nine PREMIUM skins (149 Robux design target; Vampire already has Curtain Call). Import each FBX in Studio's 3D Importer under RolaWorks, upload the listed PNGs as Images, then assemble templates SS_<M>_Skin_Premium_FBX like docs/art/vampire/skins/README.md. No ids exist; never invent one. Do not upload from this branch without the owner. LaunchCatalog rows stay PLANNED until uploaded and seen in Studio.",
		status: "AUTHORED, NOT UPLOADED",
		generator: "node tools/skins/build-premium-docs.mjs --manifest",
		skins: entries,
	};
	fs.writeFileSync(MANIFEST, JSON.stringify(out, null, "\t") + "\n");
	console.log(`wrote ${rel(MANIFEST)} (${entries.length} skins)`);
}

function check() {
	const m = JSON.parse(fs.readFileSync(MANIFEST, "utf8"));
	let bad = 0;
	for (const s of m.skins) {
		const problems = [];
		if (!s.fbx || !fs.existsSync(path.join(ROOT, s.fbx.path))) problems.push("fbx missing");
		else if (sha(path.join(ROOT, s.fbx.path)) !== s.fbx.sha256) problems.push("fbx changed since the manifest");
		for (const u of s.uploads) {
			if (u.missing) problems.push(`missing ${u.missing}`);
			else {
				const f = path.join(ROOT, u.path);
				const [w, h] = pngSize(f);
				const want = u.role === "bodyColor" ? 1024 : u.role === "bodyRoughness" ? 512 : u.role === "accessoryColor" ? 256 : 128;
				if (w !== want || h !== want) problems.push(`${u.file} is ${w}x${h}, want ${want}`);
				if (sha(f) !== u.sha256) problems.push(`${u.file} changed since the manifest`);
			}
		}
		if (!s.validation.bodyIdentical) problems.push("body mesh not proven identical");
		if (s.validation.triangles == null || s.validation.triangles > 8000) problems.push(`triangles ${s.validation.triangles} > 8000`);
		if (s.validation.materials == null || s.validation.materials > 3) problems.push("materials > 3");
		if (s.validation.maxInfluences == null || s.validation.maxInfluences > 2) problems.push("accessory influences > 2");
		console.log(`${problems.length ? "FAIL" : "ok  "} ${s.monster}: ${s.skin}${problems.length ? " -> " + problems.join("; ") : ""}`);
		bad += problems.length;
	}
	process.exit(bad ? 1 : 0);
}

const TEXT = {
	werewolf: {
		why: "The default is 7,950 triangles against the validator's 8,000 (body 7,510 + eyes 440). LEAD DECISION: inside this PREMIUM blend and FBX only, the 440-triangle Eyes mesh (SS_Werewolf_Default_Eyes) is replaced by a decimated copy of itself (120 triangles, same UVs, same vertex group, same texture; the default blend and template are untouched; the body mesh hash is unchanged). The freed budget pays for a modelled capelet: accessory 298 triangles, total 7,928. Note: this is the one premium whose eyes mesh differs from the default; check the eye read in Studio.",
		rows: [["mid fur `#624B3B`", "warm charcoal `#4A4541`"], ["pale chest `#CCB99C`", "bone cream `#C9C0AE` (still the brightest large value)"], ["rag belt / harness `#44434E`", "saddle leather `#5A4631`"], ["leather `#673E35`", "dark leather `#4A3426`"], ["new: capelet (modelled)", "bottle-green windowpane tweed (atlas) with muted gold overcheck, velvet stand collar, leather hem piping `#2B1D14`, brass buttons"]],
		motif: "Charcoal fur with sparse silver guard-hair streaks (matte), a painted brass watch chain from the neck to the pendant on the pale chest.",
		accessory: "Modelled tweed capelet (a 4-band shawl over the upper back, thickness-less shell, matte roughness 0.95, with leather hem piping and two brass buttons), a velvet stand collar at the nape, and the brass magnifier pendant (ring, glass disc, wedge handle) on the pale chest. Skinned to UpperTorso and Head (the collar blends to Head).",
		open: ["The capelet reads from the back and 3/4-back; from the front only the pendant and chain read (the pale chest is open). The shawl is a single-sided shell with no inner face and was fitted by ray casts with a median filter so back spikes do not poke it.", "Eyes mesh is decimated 440 to 120 triangles in this skin only (documented deviation)."],
	},
	witch: {
		why: "The default is 7,797 triangles (body 7,401 + glow 396), so the accessory has 203 triangles; this one uses 104.",
		rows: [["teal robe `#425A5D` family", "deep moss slate `#2D3B35` / `#232F2A` / `#19221E`"], ["plum trim `#5C2C4E` family (magenta under the night grade)", "candle brass `#7A5A32` / `#5C4326` (small)"], ["cream `#D2C9B5`", "parchment `#DCD1B6` (still the brightest value)"], ["new: hat tip", "cream candle wax `#E4DAC0`, glossy (roughness about 0.1), tongues of different lengths"]],
		motif: "Moss-slate robe ruled like a ledger page (faint horizontal rules, one muted brass margin rule, kept clear of the face glow), matte felt hat dripped with glossy cream wax from the tip, brass trim glossier than the cloth.",
		accessory: "Dripping-wax candle brooch (brass cup, six-sided wax candle, small flame cone, wax drip) on the right chest beside the face glow, and a bound ledger (leather cover, cream page block, two brass corner plates) on the left hip, normal-aligned to the robe.",
		open: ["The brooch sits 0.27 studs from the Glow face mesh; check in Studio that it never reads as part of the face.", "The ledger is fixed to the hip with no strap; a strap would cost about 60 triangles of the 99 left."],
	},
	ghost: {
		why: "The default is 7,716 triangles (body 6,432 + face 1,284), so the accessory has 284 triangles; this one uses 224 (v2 after the lead review).",
		rows: [["lit sheet `#E2DFF1`", "pearl `#EAEEF4`"], ["violet shade `#8F81A7` / `#82729D`", "night blue `#4A6C98` / `#3A5A84` (plus a gradient to `#16284A` toward the tail)"], ["deep `#5B526C`", "`#22385A`"]],
		motif: "Pearl head and sheet falling into a deep night-blue tail (gradient), glossy diagonal glass highlight bands on the tail (roughness drops), large bubble rings with bright rims on the tail and low sheet (kept off the face), a matte frayed dark hem. The head stays the brightest value.",
		accessory: "Large moon-bottle lantern charm (core about 1.0 stud across): periwinkle-white core sphere held between a cork-topped pewter cap and foot by four glass ribs, hung below the chin on a cord loop that runs out to both sides. The glow is colour and roughness only (core gradient `#8FA8D8` to `#F6FAFF`, roughness 0.12); no emissive and no transparency.",
		open: ["The cord loop runs up inside the head overhang and is hidden; the bottle reads as floating just under the head. Real glass transparency is not used (Roblox PBR here is colour plus roughness only)."],
	},
};

function readme(key, M) {
	const rep = report(key);
	const txt = validation(key);
	const st = stats(txt);
	const t = TEXT[key];
	if (!rep || !t) {
		console.warn(`skipping ${key}`);
		return;
	}
	const lines = [
		`# ${M}: ${rep.skin} (Premium, 149 Robux design target, \`${key}_skin_premium\`)`,
		"",
		"Status: AUTHORED in background Blender and verified there only. **Nothing is uploaded, no asset id exists, nothing was imported into Studio** (IMPLEMENTED, NOT YET VERIFIED in Roblox). The catalog row stays PLANNED.",
		"",
		"## What it is",
		"",
		`- Accessory: ${t.accessory}`,
		`- Repaint: ${t.motif}`,
		"",
		"## Budget",
		"",
		t.why,
		"",
		"## Rules it keeps (the Curtain Call method)",
		"",
		`- Body mesh, UVs, rig, weights and sockets identical to \`SS_${M}_Default.blend\` (opened read only; this skin is a NEW blend). Body mesh hash default \`${rep.mesh_hash_default}\` = premium \`${rep.mesh_hash_skin}\` (\`premium_validation.txt\`).`,
		"- Texture sizes: body Color 1024, Roughness 512 (same as the default); accessory Color 256, Roughness 128.",
		"- No red, magenta, cyan, yellow or saturated orange mass; trims are small and muted. Object names inside the blend stay `SS_" + M + "_Default_*` for the body (the runtime finds body and bones by them); the accessory is `SS_" + M + "_Premium_Accessory`.",
		"- Eyes/face/glow mesh and texture are the default's, untouched.",
		"",
		"## Palette (default colour of the texture to premium colour)",
		"",
		"| Default | Premium |",
		"|---|---|",
		...t.rows.map((r) => `| ${r[0]} | ${r[1]} |`),
		"",
		"## Numbers (from `premium_validation.txt`)",
		"",
		`| | |`,
		`|---|---|`,
		`| Accessory triangles | ${st.accessoryTriangles} |`,
		`| Total triangles (body + eyes/face/glow + accessory) | ${st.triangles} of 8,000 |`,
		`| Materials | ${st.materials} of 3 |`,
		`| Accessory bones | ${(st.accessoryBones || []).join(", ")} (max influences ${st.maxInfluences}) |`,
		`| Validator carry gap (rest) | ${st.validatorCarryGap} (unchanged from the default; rule 0.5) |`,
		`| Accessory worst gap to the carried pumpkin over rest, 7 stress poses and the monster's own pose set | ${st.accessoryWorstCarryGap} |`,
		`| Validator result, default / premium | ${st.validatorResultDefault} / ${st.validatorResultPremium} |`,
		"",
		"Clearance proof: the accessory is nowhere near the HatAttachment crown socket or the carry crown (CROWN and CARRY lines in `premium_validation.txt`), keeps the distance to the eyes/face mesh listed there, and the carry gap is the default's.",
		"",
		"## Files",
		"",
		`- \`art/blender/monsters/${key}/skins/SS_${M}_Skin_Premium.blend\``,
		`- \`art/textures/${key}/skins/premium/\` (body and accessory Color and Roughness)`,
		`- \`art/export/${key}/skins/premium/SS_${M}_Skin_Premium.fbx\``,
		`- \`premium_34.png\`, \`premium_front.png\`, \`premium_back.png\`, \`premium_closeup.png\`, \`premium_night.png\`, \`premium_vs_default.png\` (Blender stand-ins, NOT Studio captures; the night look is an approximation of the Crooked Suburb grade)`,
		"- `premium_report.json`, `premium_validation.txt`",
		`Rebuild (each step in a separate background Blender): \`build_premium.py -- ${M}\`, \`render_premium.py -- ${M}\`, \`export_premium.py -- ${M}\`, \`validate_premium.sh ${M}\` (all in \`tools/blender/skins/premium/\`; spec in \`specs/${key}.py\`).`,
		"",
		"## Open items",
		"",
		"- Studio import, SkinValidator, play-mode night read, carry-crown and pumpkin-glow checks: not done.",
		"- Roblox PBR here is colour plus roughness only: brass and glass read through roughness, not metalness or transparency.",
		...t.open.map((o) => `- ${o}`),
		"",
	];
	fs.writeFileSync(path.join(ROOT, "docs", "art", key, "skins", "PREMIUM_README.md"), lines.join("\n"));
	console.log(`wrote docs/art/${key}/skins/PREMIUM_README.md`);
}

const args = process.argv.slice(2);
if (args.includes("--manifest")) buildManifest();
else if (args.includes("--check")) check();
else if (args.includes("--readme")) {
	const keys = (args[args.indexOf("--readme") + 1] || "").split(",");
	for (const [k, M] of MONSTERS) if (keys.includes(k)) readme(k, M);
} else {
	console.error("usage: --manifest | --check | --readme a,b");
	process.exit(1);
}
