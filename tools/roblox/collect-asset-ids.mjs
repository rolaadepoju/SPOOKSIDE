// Collects every Roblox asset id the shipped game can load, for the RolaWorks ownership audit
// (docs/LAUNCH_DASHBOARD.md, OWNERSHIP). Sources:
//   * a built place file (default: spookside-prod-router.rbxlx; all production places share it):
//     every rbxassetid:// / asset?id= reference in properties (meshes, textures, sounds, packs);
//   * src/: every rbxassetid:// string and every `id = <digits>` / `Id = <digits>` style literal in
//     the asset-manifest modules (animation clips, sounds), plus assets/**/*_assets.json manifests.
// Writes the sorted unique id list to tools/roblox/output/asset-ids.json. The Studio half of the
// audit (tools/roblox/audit-asset-ownership.luau) calls MarketplaceService:GetProductInfo on each
// id and reports any creator that is not the RolaWorks group (446344096).
//
//   node tools/roblox/collect-asset-ids.mjs [place.rbxlx]
import { mkdirSync, readdirSync, readFileSync, statSync, writeFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "..", "..");
const placeFile = process.argv[2] ?? "spookside-prod-router.rbxlx";

const ids = new Map(); // id -> first source
// The RolaWorks group id itself appears in config; it is not an asset.
const add = (id, source) => {
	if (id.length >= 6 && id !== "446344096" && !ids.has(id)) {
		ids.set(id, source);
	}
};

const place = readFileSync(join(root, placeFile), "utf8");
for (const m of place.matchAll(/rbxassetid:\/\/(\d+)/g)) add(m[1], placeFile);
for (const m of place.matchAll(/asset\/?\?id=(\d+)/g)) add(m[1], placeFile);

const walk = (dir, out) => {
	for (const name of readdirSync(dir)) {
		const path = join(dir, name);
		if (statSync(path).isDirectory()) walk(path, out);
		else out.push(path);
	}
	return out;
};

for (const file of walk(join(root, "src"), [])) {
	if (!file.endsWith(".luau")) continue;
	const text = readFileSync(file, "utf8").replace(/--.*$/gm, "");
	const rel = file.slice(root.length + 1);
	for (const m of text.matchAll(/rbxassetid:\/\/(\d+)/g)) add(m[1], rel);
	// Asset-id literals in manifest-style modules (animation and sound ids are plain numbers).
	if (/Presentation[\\/]Monsters|Audio[\\/]SoundRegistry|Emote|Cosmetic|Skin/.test(rel)) {
		for (const m of text.matchAll(/\b(?:[A-Za-z]*[Ii]d|[A-Z][A-Za-z]+)\s*=\s*(\d{9,})\b/g)) add(m[1], rel);
	}
}

for (const file of walk(join(root, "assets"), [])) {
	if (!/_assets\.json$|audio_manifest\.json$/.test(file)) continue;
	const rel = file.slice(root.length + 1);
	for (const m of readFileSync(file, "utf8").matchAll(/"(?:[A-Za-z]*[Ii]d|assetId)"\s*:\s*"?(\d{9,})"?/g)) add(m[1], rel);
}

const list = [...ids.keys()].sort();
mkdirSync(join(root, "tools/roblox/output"), { recursive: true });
writeFileSync(
	join(root, "tools/roblox/output/asset-ids.json"),
	JSON.stringify({ placeFile, count: list.length, ids: list, sources: Object.fromEntries(ids) }, null, "\t"),
);
const template = readFileSync(join(root, "tools/roblox/audit-asset-ownership.luau"), "utf8");
writeFileSync(
	join(root, "tools/roblox/output/audit-asset-ownership.generated.luau"),
	template.replace("\"__IDS__\"", JSON.stringify(list.join(","))),
);
console.log(`${list.length} asset ids -> tools/roblox/output/ (asset-ids.json, audit-asset-ownership.generated.luau)`);
