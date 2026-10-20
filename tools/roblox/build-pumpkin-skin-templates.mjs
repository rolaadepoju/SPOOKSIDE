// Writes the pumpkin skin templates into assets/objective/ObjectiveArt.rbxmx: each is a clone of
// HeroPumpkin (same Body/Stem meshes, UVs and StemBase) whose SurfaceAppearances point at the skin's
// own RolaWorks Images (TexturePack cleared so the maps apply). Idempotent: a skin already in the
// file is replaced. The source of truth for ids is assets/objective/pumpkin_skin_images.json.
//   node tools/roblox/build-pumpkin-skin-templates.mjs [--check]
import { readFileSync, writeFileSync } from "node:fs";
import { createHash } from "node:crypto";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "..", "..");
const artFile = resolve(root, "assets/objective/ObjectiveArt.rbxmx");
const ids = JSON.parse(readFileSync(resolve(root, "assets/objective/pumpkin_skin_images.json"), "utf8")).skins;

let s = readFileSync(artFile, "utf8");
const nl = s.includes("\r\n") ? "\r\n" : "\n";
const lines = s.split(nl);
// top-level Models under the folder are at two tabs
function blockOf(name) {
	for (let i = 0; i < lines.length; i++) {
		if (lines[i].startsWith('\t\t<Item class="Model"')) {
			let j = i;
			while (lines[j] !== "\t\t</Item>") j++;
			const block = lines.slice(i, j + 1);
			if (block.some((l) => l.trim() === `<string name="Name">${name}</string>`)) return { start: i, end: j, block };
		}
	}
	return null;
}
const hero = blockOf("HeroPumpkin");
if (!hero) throw new Error("HeroPumpkin missing");

function cloneFor(name, img) {
	let inBody = false;
	let partName = null;
	const out = [];
	for (const raw of hero.block) {
		let l = raw.replace(/referent="RBX([0-9A-F]+)"/, (m, r) => `referent="RBX${createHash("md5").update(name + r).digest("hex").toUpperCase()}"`);
		if (l.trim() === "<string name=\"Name\">HeroPumpkin</string>") l = l.replace("HeroPumpkin", name);
		const pn = l.match(/<string name="Name">(Body|Stem)<\/string>/);
		if (pn) partName = pn[1];
		if (l.includes('<Item class="MeshPart"')) partName = null;
		out.push(l);
	}
	// second pass over SurfaceAppearance contents: which part they belong to is the most recent MeshPart Name
	const res = [];
	let part = null;
	let pendingMask = false;
	for (let i = 0; i < out.length; i++) {
		let l = out[i];
		const pn = l.match(/<string name="Name">(Body|Stem)<\/string>/);
		if (pn) part = pn[1];
		if (l.includes('<Item class="MeshPart"')) {
			// the part's Name comes after its properties; look ahead
			for (let k = i; k < out.length; k++) { const m = out[k].match(/^\t\t\t\t\t<string name="Name">(Body|Stem)<\/string>/); if (m) { part = m[1]; break; } }
		}
		if (l.includes('<Content name="ColorMap">')) l = l.replace(/<url>[^<]*<\/url>/, `<url>rbxassetid://${img.color}</url>`);
		if (l.includes('<Content name="RoughnessMap">')) l = l.replace(/<url>[^<]*<\/url>/, `<url>rbxassetid://${img.roughness}</url>`);
		if (l.includes('<Content name="TexturePack">')) l = l.replace(/<url>[^<]*<\/url>/, "<null></null>");
		if (l.includes('<Content name="EmissiveMaskContent">')) pendingMask = true;
		else if (pendingMask) {
			if (part === "Body") l = l.replace(/<uri>[^<]*<\/uri>|<null><\/null>/, `<uri>rbxassetid://${img.emissiveMask}</uri>`);
			pendingMask = false;
		}
		res.push(l);
	}
	return res;
}

// drop old skin blocks, then append fresh ones after HeroPumpkin
for (const name of Object.keys(ids)) {
	const b = blockOf(name);
	if (b) lines.splice(b.start, b.end - b.start + 1);
}
const heroNow = blockOf("HeroPumpkin");
let insertAt = heroNow.end + 1;
for (const [name, img] of Object.entries(ids)) {
	const c = cloneFor(name, img);
	lines.splice(insertAt, 0, ...c);
	insertAt += c.length;
}
const next = lines.join(nl);
if (process.argv.includes("--check")) {
	if (next !== s) { console.error("ObjectiveArt.rbxmx is stale: run node tools/roblox/build-pumpkin-skin-templates.mjs"); process.exit(1); }
	console.log(`CHECK OK: ${Object.keys(ids).length} pumpkin skin templates`);
} else {
	writeFileSync(artFile, next);
	console.log("wrote", Object.keys(ids).join(", "));
}
