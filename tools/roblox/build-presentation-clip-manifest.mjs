// Writes assets/skin_manifests/presentation_clips_upload.json: every Select / Ready / TopKeepers / Mastery clip and Hub emote
// clip authored by tools/blender/presentation, with the KeyframeSequence file to "Save to Roblox" (Studio, creator RolaWorks)
// and the registry key it will be registered under. Nothing here is uploaded; every id is null until the owner uploads.
//   node tools/roblox/build-presentation-clip-manifest.mjs
import { existsSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "..", "..");
const CONTEXT_KEY = { Select: "select", Ready: "ready", TopKeepers: "topKeepers", Mastery: "mastery" };
const MONSTERS = ["werewolf", "witch", "ghost", "skeleton", "mummy", "patchwork", "scarecrow", "gargoyle", "slime"];
const PRIORITY = (name) => (/_Select$|_TopKeepers$/.test(name) ? "Idle" : /_Emote_/.test(name) ? "Action" : "Action2");
const clips = [];
for (const m of MONSTERS) {
	const title = m[0].toUpperCase() + m.slice(1);
	for (const [file, kind] of [[`SS_${title}_Presentation_Clips.json`, "presentation"], [`SS_${title}_Emote_Clips.json`, "emote"]]) {
		const path = resolve(root, `art/blender/monsters/${m}/anim/export/${file}`);
		if (!existsSync(path)) continue;
		const data = JSON.parse(readFileSync(path, "utf8"));
		for (const [name, c] of Object.entries(data.clips).sort()) {
			const rbxmx = `assets/skins_draft/anims/${m}/${name}.rbxmx`;
			const suffix = name.replace(`SS_${title}_`, "");
			const emote = kind === "emote";
			const frames = c.loop ? c.frames.length - 1 : c.frames.length;
			clips.push({
				monster: m,
				context: emote ? "emote" : suffix,
				clip: name,
				file: rbxmx,
				fileExists: existsSync(resolve(root, rbxmx)),
				sourceJson: `art/blender/monsters/${m}/anim/export/${file}`,
				registryKey: emote ? { table: "EmoteClips.CLIPS", itemId: `${m}_emote_coin`, monster: m, seconds: Number(((c.frames.length - 1) / 30).toFixed(2)) } : { table: `Monsters/${title}.luau CLIP_IDS`, key: CONTEXT_KEY[suffix] },
				loop: c.loop,
				keyframes: frames,
				seconds: Number(((c.frames.length - 1) / 30).toFixed(2)),
				priority: PRIORITY(name),
				markers: c.markers.map(([f, n]) => `${n}@${f}`),
				uploadCreator: "RolaWorks (group 446344096)",
				assetTypeId: 24,
				assetId: null,
				status: "PENDING_OWNER_UPLOAD",
			});
		}
	}
}
const out = {
	schema: "spookside-presentation-clips-upload-v1",
	generatedBy: "tools/roblox/build-presentation-clip-manifest.mjs",
	howTo: "Studio: insert the .rbxmx (a KeyframeSequence), right-click it > Save to Roblox as an Animation under RolaWorks, then record the id in assetId. The lead registers ids in src (CLIP_IDS / EmoteClips); nothing is registered or uploaded by this file.",
	count: clips.length,
	clips,
};
writeFileSync(resolve(root, "assets/skin_manifests/presentation_clips_upload.json"), JSON.stringify(out, null, "\t") + "\n");
console.log("clips", clips.length, "missing files", clips.filter((c) => !c.fileExists).map((c) => c.clip));
