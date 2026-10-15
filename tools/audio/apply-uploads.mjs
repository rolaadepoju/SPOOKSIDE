// Applies uploaded Roblox audio asset ids to the runtime registry and the manifest, refusing any
// sound the owner has not approved (tools/audio/audio-ids.mjs has the rules).
//
//   node tools/audio/apply-uploads.mjs <map.json>   map: { "ids": { "<SPK name>": assetId } } or
//                                                   { "<SPK name>": assetId }
//   node tools/audio/apply-uploads.mjs --check      fails when an id sits on an unapproved sound or
//                                                   the registry, manifest and upload maps disagree
//
// Every cue whose `source` is that sound plays it from then on (the cue's id is its source's id).

import { readFileSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { applyIds, checkAudioIds } from "./audio-ids.mjs";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "..", "..");
const arg = process.argv[2];

function check() {
	const problems = checkAudioIds(root);
	if (problems.length > 0) {
		console.log(problems.join("\n"));
		process.exit(1);
	}
	console.log("audio ids: clean");
}

if (arg === "--check") {
	check();
} else if (arg) {
	const data = JSON.parse(readFileSync(resolve(arg), "utf8"));
	const ids = data.ids ?? data;
	try {
		const count = applyIds(root, ids);
		console.log(`applied ${count} ids`);
	} catch (error) {
		console.log(String(error.message ?? error));
		process.exit(1);
	}
	check();
} else {
	console.log("usage: node tools/audio/apply-uploads.mjs <map.json> | --check");
	process.exit(2);
}
