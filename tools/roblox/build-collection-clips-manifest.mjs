// Writes assets/skin_manifests/collection_clips_upload.json: the thirty Monster Collection clips (ten monsters x the Coin social
// idle, READY animation and result pose; src/shared/Catalog/CollectionArt.luau, the Monster Trunk pool) authored by
// tools/blender/<monster>/collection_animations.py, with the KeyframeSequence file to "Save to Roblox" (Studio, creator RolaWorks) and
// the item it is recorded under. Same shape as collection_clips_upload.json. Nothing here is uploaded; every id is null until uploaded,
// and the catalog rows stay PLANNED (not sold, never rolled) until a well-formed id is registered in CollectionArt.
//   node tools/roblox/build-collection-clips-manifest.mjs [--check]
import { existsSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "..", "..");

const MONSTERS = ["werewolf", "witch", "ghost", "skeleton", "vampire", "mummy", "patchwork", "scarecrow", "gargoyle", "slime"];
// The three Collection roles: item id suffix, clip role (SS_<M>_Collection_<Role>), catalog kind, runtime context, priority.
const RUNGS = [
	{ suffix: "idle_coin", role: "SocialIdle", kind: "socialIdle", context: "SocialIdle", priority: "Idle" },
	{ suffix: "ready_coin", role: "Ready", kind: "readyAnim", context: "Ready", priority: "Action2" },
	{ suffix: "pose_coin", role: "Pose", kind: "resultPose", context: "ResultPose", priority: "Action2" },
];

const file = resolve(root, "assets/skin_manifests/collection_clips_upload.json");
const previousManifest = existsSync(file) ? JSON.parse(readFileSync(file, "utf8")) : { clips: [] };
const previous = Object.fromEntries((previousManifest.clips ?? []).map((c) => [c.clip, c]));
const previousUploaded = previousManifest.uploaded;

function build() {
	const clips = [];
	for (const monster of MONSTERS) {
		const title = monster[0].toUpperCase() + monster.slice(1);
		const sourceJson = `art/blender/monsters/${monster}/anim/export/SS_${title}_Collection_Clips.json`;
		const path = resolve(root, sourceJson);
		if (!existsSync(path)) throw new Error(`missing ${sourceJson}`);
		const data = JSON.parse(readFileSync(path, "utf8"));
		for (const rung of RUNGS) {
			const clip = `SS_${title}_Collection_${rung.role}`;
			const d = data.clips[clip];
			if (!d) throw new Error(`${clip} not in ${sourceJson}`);
			const itemId = `${monster}_${rung.suffix}`;
			const rbxmx = `assets/skins_draft/anims/${monster}/${clip}.rbxmx`;
			clips.push({
				monster,
				context: rung.context,
				clip,
				itemId,
				kind: rung.kind,
				file: rbxmx,
				fileExists: existsSync(resolve(root, rbxmx)),
				sourceJson,
				registryKey: { table: "CollectionArt.CLIPS", itemId, monster, role: rung.role },
				loop: d.loop,
				keyframes: d.loop ? d.frames.length - 1 : d.frames.length,
				seconds: Number(((d.frames.length - 1) / 30).toFixed(2)),
				priority: rung.priority,
				markers: d.markers.map(([f, n]) => `${n}@${f}`),
				uploadCreator: "RolaWorks (group 446344096)",
				assetTypeId: 24,
				// an uploaded id (and its status) recorded in the manifest is carried forward
				assetId: previous[clip]?.assetId ?? null,
				status: previous[clip]?.assetId ? previous[clip].status : "PENDING_OWNER_UPLOAD",
			});
		}
	}
	const result = {
		schema: "spookside-collection-clips-upload-v1",
		generatedBy: "tools/roblox/build-collection-clips-manifest.mjs",
		howTo:
			"Studio: insert the .rbxmx (a KeyframeSequence), right-click it > Save to Roblox as an Animation under RolaWorks, then record the id in assetId. Registering the id in Catalog/CollectionArt makes the item FINAL (sold and in the crates); nothing is registered or uploaded by this file.",
		count: clips.length,
		clips,
	};
	if (previousUploaded) result.uploaded = previousUploaded;
	return result;
}

const out = build();
const missing = out.clips.filter((c) => !c.fileExists).map((c) => c.clip);
if (process.argv.includes("--check")) {
	if (!existsSync(file)) {
		console.error("collection_clips_upload.json is missing (run node tools/roblox/build-collection-clips-manifest.mjs)");
		process.exit(1);
	}
	const have = JSON.parse(readFileSync(file, "utf8"));
	// An uploaded id recorded in the manifest is accepted (the regenerated manifest carries it forward), so staleness is judged on the
	// regenerated content alone.
	if (JSON.stringify(have) !== JSON.stringify(out)) {
		console.error("collection_clips_upload.json is stale (run node tools/roblox/build-collection-clips-manifest.mjs)");
		process.exit(1);
	}
	const bad = have.clips.filter((c) => c.assetId !== null && !(Number.isInteger(c.assetId) && c.assetId > 0));
	if (missing.length || bad.length) {
		console.error("CHECK FAIL: missing files or a malformed assetId", missing, bad.map((c) => c.clip));
		process.exit(1);
	}
	const uploaded = have.clips.filter((c) => c.assetId !== null).length;
	console.log(`CHECK OK: ${out.count} collection clips, all files exist, ${uploaded} uploaded.`);
} else {
	writeFileSync(file, JSON.stringify(out, null, "\t") + "\n");
	console.log("clips", out.count, "missing files", missing);
}
