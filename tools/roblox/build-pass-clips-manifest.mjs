// Writes assets/skin_manifests/pass_clips_upload.json: the nine Midnight Mail pass clips (emotes, READY animations, result poses)
// authored by tools/blender/<monster>/pass_animations.py, with the KeyframeSequence file to "Save to Roblox" (Studio, creator
// RolaWorks) and the registry entry it will be recorded under. Same shape as presentation_clips_upload.json. Nothing here is
// uploaded; every id is null until the owner uploads, and the catalog rows stay PLANNED until src/shared/Catalog/PassArt.luau
// carries a well-formed id.
//   node tools/roblox/build-pass-clips-manifest.mjs [--check]
import { existsSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "..", "..");

// itemId -> the authored clip. role: emote (Hub emote wheel), ready (READY animation), result (result pose).
export const PASS_CLIPS = [
	{ itemId: "mm_emote_lick_and_stamp", monster: "witch", clip: "SS_Witch_Emote_LickAndStamp", role: "emote", tier: 5, track: "premium" },
	{ itemId: "mm_pose_signed_receipt", monster: "witch", clip: "SS_Witch_Pose_SignedReceipt", role: "result", tier: 8, track: "premium" },
	{ itemId: "mm_emote_special_delivery", monster: "ghost", clip: "SS_Ghost_Emote_SpecialDelivery", role: "emote", tier: 12, track: "free" },
	{ itemId: "mm_emote_return_to_sender", monster: "skeleton", clip: "SS_Skeleton_Emote_ReturnToSender", role: "emote", tier: 13, track: "premium" },
	{ itemId: "mm_ready_night_sorting", monster: "skeleton", clip: "SS_Skeleton_Ready_NightSorting", role: "ready", tier: 18, track: "premium" },
	{ itemId: "mm_emote_couriers_courtesy", monster: "werewolf", clip: "SS_Werewolf_Emote_CouriersCourtesy", role: "emote", tier: 23, track: "premium" },
	{ itemId: "mm_pose_signed_sealed", monster: "ghost", clip: "SS_Ghost_Pose_SignedSealed", role: "result", tier: 24, track: "premium" },
	{ itemId: "mm_pose_parcel_presented", monster: "skeleton", clip: "SS_Skeleton_Pose_ParcelPresented", role: "result", tier: 24, track: "free" },
	{ itemId: "mm_ready_final_delivery", monster: "werewolf", clip: "SS_Werewolf_Ready_FinalDelivery", role: "ready", tier: 28, track: "premium" },
];
// Emotes play at Action, READY and result poses at Action2 (the runtime sets Looped per role: results loop as a hold).
const PRIORITY = { emote: "Action", ready: "Action2", result: "Action2" };

// The ids already recorded (an upload is never forgotten by a regeneration).
const manifestFile = resolve(root, "assets/skin_manifests/pass_clips_upload.json");
const previousManifest = existsSync(manifestFile) ? JSON.parse(readFileSync(manifestFile, "utf8")) : { clips: [] };
const previous = Object.fromEntries((previousManifest.clips ?? []).map((c) => [c.clip, c]));
const previousUploaded = previousManifest.uploaded;

function build() {
	const clips = [];
	for (const c of PASS_CLIPS) {
		const title = c.monster[0].toUpperCase() + c.monster.slice(1);
		const sourceJson = `art/blender/monsters/${c.monster}/anim/export/SS_${title}_Pass_Clips.json`;
		const path = resolve(root, sourceJson);
		if (!existsSync(path)) throw new Error(`missing ${sourceJson}`);
		const data = JSON.parse(readFileSync(path, "utf8"));
		const d = data.clips[c.clip];
		if (!d) throw new Error(`${c.clip} not in ${sourceJson}`);
		const rbxmx = `assets/skins_draft/anims/${c.monster}/${c.clip}.rbxmx`;
		clips.push({
			monster: c.monster,
			context: c.role === "emote" ? "emote" : c.role === "ready" ? "Ready" : "ResultPose",
			clip: c.clip,
			itemId: c.itemId,
			passTier: c.tier,
			passTrack: c.track,
			file: rbxmx,
			fileExists: existsSync(resolve(root, rbxmx)),
			sourceJson,
			registryKey: { table: "PassArt.CLIPS", itemId: c.itemId, monster: c.monster, role: c.role },
			loop: d.loop,
			keyframes: d.loop ? d.frames.length - 1 : d.frames.length,
			seconds: Number(((d.frames.length - 1) / 30).toFixed(2)),
			priority: PRIORITY[c.role],
			markers: d.markers.map(([f, n]) => `${n}@${f}`),
			uploadCreator: "RolaWorks (group 446344096)",
			assetTypeId: 24,
			// an uploaded id (and its status) recorded in the manifest is carried forward
			assetId: previous[c.clip]?.assetId ?? null,
			status: previous[c.clip]?.assetId ? previous[c.clip].status : "PENDING_OWNER_UPLOAD",
		});
	}
	return {
		schema: "spookside-pass-clips-upload-v1",
		generatedBy: "tools/roblox/build-pass-clips-manifest.mjs",
		howTo:
			"Studio: insert the .rbxmx (a KeyframeSequence), right-click it > Save to Roblox as an Animation under RolaWorks, then record the id in assetId and in src/shared/Catalog/PassArt.luau (CLIPS[itemId].id = \"rbxassetid://<digits>\"), which is the ONE place the client (EmoteClips) and the catalog (art = FINAL) read. Nothing is registered or uploaded by this file.",
		count: clips.length,
		clips,
	};
	if (previousUploaded) result.uploaded = previousUploaded;
	return result;
}

const out = build();
const missing = out.clips.filter((c) => !c.fileExists).map((c) => c.clip);
const file = resolve(root, "assets/skin_manifests/pass_clips_upload.json");
if (process.argv.includes("--check")) {
	const have = JSON.parse(readFileSync(file, "utf8"));
	if (JSON.stringify(have) !== JSON.stringify(out)) {
		console.error("pass_clips_upload.json is stale (run node tools/roblox/build-pass-clips-manifest.mjs)");
		process.exit(1);
	}
	const bad = have.clips.filter((c) => c.assetId !== null && !(Number.isInteger(c.assetId) && c.assetId > 0));
	if (missing.length || bad.length) {
		console.error("CHECK FAIL: missing files or a malformed assetId", missing, bad.map((c) => c.clip));
		process.exit(1);
	}
	const uploaded = have.clips.filter((c) => c.assetId !== null).length;
	console.log(`CHECK OK: ${out.count} pass clips, all files exist, ${uploaded} uploaded.`);
} else {
	writeFileSync(file, JSON.stringify(out, null, "\t") + "\n");
	console.log("clips", out.count, "missing files", missing);
}
