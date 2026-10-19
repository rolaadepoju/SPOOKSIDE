// Shared rules for SPOOKSIDE's audio asset ids (docs/audio/AUDIO_RUNTIME.md §Shipping a sound).
//
// The owner's approval record (assets/audio/audio_approval_*.json) is the only list of sounds that
// may ever hold a Roblox asset id, and only its chosen take. The ids live in exactly two places that
// must agree: the ASSETS table of src/shared/Audio/SoundRegistry.luau (the runtime) and the
// robloxId of each master in assets/audio/audio_manifest.json (the record). Upload maps
// (assets/audio/audio_uploads_*.json, { ids: { "<SPK name>": assetId } }) are what the uploader
// verified; a non-zero id must match them.
//
// Used by tools/audio/apply-uploads.mjs (writes and --check) and tools/tests/ui-static-checks.mjs
// (rule 14, so CI enforces it).

import { readdirSync, readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";

export const REGISTRY_REL = "src/shared/Audio/SoundRegistry.luau";
export const MANIFEST_REL = "assets/audio/audio_manifest.json";
const AUDIO_DIR = "assets/audio";

// SPK_* are sound effects; SS_* are the original music stems (assets/audio/music, docs/audio/MUSIC_DESIGN.md).
const ASSET_LINE = /^(\s*)((?:SPK|SS)_\w+) = asset\((\d+), "(\w+)", (-?[\d.]+), (-?[\d.]+)\),\s*$/;

function readJson(path) {
	return JSON.parse(readFileSync(path, "utf8"));
}

function filesMatching(root, prefix) {
	return readdirSync(join(root, AUDIO_DIR))
		.filter((name) => name.startsWith(prefix) && name.endsWith(".json"))
		.sort()
		.map((name) => join(root, AUDIO_DIR, name));
}

// name -> approval entry (verdict "approve" only), merged over every approval record.
export function loadApproved(root) {
	const approved = new Map();
	for (const path of filesMatching(root, "audio_approval_")) {
		for (const sound of readJson(path).sounds ?? []) {
			if (sound.verdict === "approve") approved.set(sound.name, sound);
			else approved.delete(sound.name);
		}
	}
	return approved;
}

// name -> asset id from every verified upload map.
export function loadUploads(root) {
	const uploads = new Map();
	for (const path of filesMatching(root, "audio_uploads_")) {
		const data = readJson(path);
		for (const [name, id] of Object.entries(data.ids ?? data)) uploads.set(name, id);
	}
	return uploads;
}

// The registry's ASSETS rows: name -> { id, group, lufs, peak, line }.
export function parseRegistry(root) {
	const lines = readFileSync(join(root, REGISTRY_REL), "utf8").split(/\r?\n/);
	const assets = new Map();
	lines.forEach((line, index) => {
		const m = line.match(ASSET_LINE);
		if (m) assets.set(m[2], { id: Number(m[3]), group: m[4], lufs: Number(m[5]), peak: Number(m[6]), line: index });
	});
	return assets;
}

// Every problem with the ids, as strings (empty = clean).
export function checkAudioIds(root) {
	const problems = [];
	const approved = loadApproved(root);
	const uploads = loadUploads(root);
	const assets = parseRegistry(root);
	const manifest = readJson(join(root, MANIFEST_REL));
	const registryText = readFileSync(join(root, REGISTRY_REL), "utf8");

	if (approved.size === 0) problems.push("no approval record (assets/audio/audio_approval_*.json)");
	for (const name of assets.keys()) {
		if (!approved.has(name)) problems.push(`${REGISTRY_REL}: ${name} is in ASSETS but not approved`);
	}
	for (const [name, sound] of approved) {
		const row = assets.get(name);
		if (!row) {
			problems.push(`${REGISTRY_REL}: approved ${name} is missing from ASSETS`);
			continue;
		}
		if (row.group !== sound.group) problems.push(`${REGISTRY_REL}: ${name} group ${row.group} ≠ approval ${sound.group}`);
		if (Math.abs(row.lufs - sound.lufs) > 0.05) problems.push(`${REGISTRY_REL}: ${name} lufs ${row.lufs} ≠ approval ${sound.lufs}`);
	}
	// Ids: only on approved sounds, matching the manifest and the verified upload map.
	const masters = new Map((manifest.masters ?? []).map((m) => [m.name, m]));
	for (const [name, row] of assets) {
		const master = masters.get(name);
		if (!master) {
			problems.push(`${MANIFEST_REL}: no master for ${name}`);
			continue;
		}
		if ((master.robloxId ?? 0) !== row.id) problems.push(`${name}: registry id ${row.id} ≠ manifest robloxId ${master.robloxId}`);
		if (row.id !== 0 && uploads.has(name) && uploads.get(name) !== row.id) {
			problems.push(`${name}: registry id ${row.id} ≠ verified upload ${uploads.get(name)}`);
		}
		if (approved.has(name) && master.status !== "approved") problems.push(`${MANIFEST_REL}: ${name} is approved but status is ${master.status}`);
	}
	for (const master of manifest.masters ?? []) {
		if (approved.has(master.name)) continue;
		if ((master.robloxId ?? 0) !== 0) problems.push(`${MANIFEST_REL}: ${master.name} is not approved but has robloxId ${master.robloxId}`);
		if (master.status === "approved") problems.push(`${MANIFEST_REL}: ${master.name} is marked approved without an approval record`);
	}
	for (const entry of manifest.notCopied ?? []) {
		if ((entry.robloxId ?? 0) !== 0) problems.push(`${MANIFEST_REL}: notCopied ${entry.name} has a robloxId`);
	}
	// Every literal cue source names an approved sound; no stray asset ids in the registry.
	for (const m of registryText.matchAll(/source = "(\w+)"(?!\s*\.\.)/g)) {
		if (!approved.has(m[1])) problems.push(`${REGISTRY_REL}: cue source ${m[1]} is not approved`);
	}
	if (/rbxassetid:\/\/\d/.test(registryText)) problems.push(`${REGISTRY_REL}: a literal rbxassetid (ids belong in ASSETS)`);
	return problems;
}

// Writes `ids` (name -> asset id) into the registry and the manifest. Throws, writing nothing, on any
// name that is not approved or any id that is not a positive integer.
export function applyIds(root, ids) {
	const approved = loadApproved(root);
	const refused = [];
	for (const [name, id] of Object.entries(ids)) {
		if (!approved.has(name)) refused.push(`${name}: not approved in the approval record`);
		else if (!Number.isSafeInteger(id) || id <= 0) refused.push(`${name}: id ${id} is not a positive integer`);
	}
	if (refused.length > 0) throw new Error(`refused:\n  ${refused.join("\n  ")}`);

	const registryPath = join(root, REGISTRY_REL);
	const text = readFileSync(registryPath, "utf8");
	const newline = text.includes("\r\n") ? "\r\n" : "\n";
	const lines = text.split(/\r?\n/);
	const seen = new Set();
	for (let i = 0; i < lines.length; i++) {
		const m = lines[i].match(ASSET_LINE);
		if (m && Object.hasOwn(ids, m[2])) {
			lines[i] = lines[i].replace(`asset(${m[3]},`, `asset(${ids[m[2]]},`);
			seen.add(m[2]);
		}
	}
	const missing = Object.keys(ids).filter((name) => !seen.has(name));
	if (missing.length > 0) throw new Error(`not in the registry's ASSETS: ${missing.join(", ")}`);

	// The manifest: textual edits inside each master's block, so the rest of the file is untouched.
	const manifestPath = join(root, MANIFEST_REL);
	let manifest = readFileSync(manifestPath, "utf8");
	for (const [name, sound] of approved) {
		const start = manifest.indexOf(`"name": "${name}",`);
		if (start < 0) throw new Error(`${MANIFEST_REL}: no master ${name}`);
		const next = manifest.indexOf('"files": [', start);
		let block = manifest.slice(start, next);
		block = block.replace(/"status": "[^"]*"/, '"status": "approved"');
		if (Object.hasOwn(ids, name)) block = block.replace(/"robloxId": \d+/, `"robloxId": ${ids[name]}`);
		if (!block.includes('"chosenTake"')) {
			block = block.replace(
				/("robloxId": \d+,)(\r?\n)(\s*)/,
				`$1$2$3"chosenTake": ${sound.take},$2$3"chosenFile": "${sound.file}",$2$3`,
			);
		}
		manifest = manifest.slice(0, start) + block + manifest.slice(next);
	}
	writeFileSync(registryPath, lines.join(newline));
	writeFileSync(manifestPath, manifest);
	return seen.size;
}
