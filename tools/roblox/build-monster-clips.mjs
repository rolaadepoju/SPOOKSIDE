// Builds a monster's KeyframeSequences (.rbxmx) from its sampled Blender clips: the generalized
// form of build-vampire-clips.mjs (same conventions; byte-identical output for the Vampire).
//
//   node tools/roblox/build-monster-clips.mjs <monster> [--check] [--studio-stage]
//        [--clips <json>] [--template <rbxmx>] [--out <dir>]
//
//   <monster>        patchwork | slime | scarecrow | gargoyle | mummy | vampire | ... (a folder under
//                    art/blender/monsters/)
//   --check          build in memory only; report the largest pose offset per clip, write nothing
//   --studio-stage   also write <out>/SS_<M>_Clips_Staging.rbxmx: ONE Folder holding every
//                    KeyframeSequence of the monster, to drop into Studio and publish in one go
//
// Inputs (defaults; <m> lower case, <M> capitalized):
//   art/blender/monsters/<m>/default/export/SS_<M>_Clips.json   per-frame bone samples
//       ([px, py, pz, qw, qx, qy, qz] per bone: the posed bone head in HumanoidRootPart rest space and
//       the world rotation delta from rest), loop flags, per-clip "upperBodyOnly" and pose markers.
//   assets/skins_draft/SS_<M>_Default.rbxmx   the Studio-imported skin template: the rest bone
//       hierarchy (bone names, the X_ bones, rest CFrames). It comes from the Studio FBX import of the
//       monster and is not derivable offline; the tool skips the monster with a message (exit 3) if
//       the template or the JSON is missing.
// Output: <out>/<clip name>.rbxmx (clip names already read SS_<M>_<Clip>); default out is
//   assets/skins_draft/anims/<m>/.
//
// Conventions (derivation in build-vampire-clips.mjs): Pose.CFrame is each bone's Transform; one
// Keyframe per 30 fps frame under a Weight 0 "RootPart" pose; looping clips drop the duplicate last
// frame; clips flagged "upperBodyOnly" in the JSON pose every unsampled bone at rest with Weight 0;
// pose markers become KeyframeMarkers. Clips whose name ends in _Preview are DEV previews, not
// implemented abilities: they get a KeyframeMarker "DEV_ANIMATION_PREVIEW" on the first key and an
// XML comment.
//
// PLAYBACK NEEDS UPLOADED ANIMATION ASSETS; nothing is uploaded by this tool.

import { existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "..", "..");

function arg(name, fallback) {
	const index = process.argv.indexOf(name);
	return index >= 0 ? process.argv[index + 1] : fallback;
}
const monster = process.argv[2];
if (!monster || monster.startsWith("--")) {
	console.error("usage: node tools/roblox/build-monster-clips.mjs <monster> [--check] [--studio-stage]");
	process.exit(2);
}
const lower = monster.toLowerCase();
const title = lower[0].toUpperCase() + lower.slice(1);
const clipsPath = resolve(root, arg("--clips", `art/blender/monsters/${lower}/default/export/SS_${title}_Clips.json`));
const templatePath = resolve(root, arg("--template", `assets/skins_draft/SS_${title}_Default.rbxmx`));
const outDir = resolve(root, arg("--out", `assets/skins_draft/anims/${lower}`));
const checkOnly = process.argv.includes("--check");
const stage = process.argv.includes("--studio-stage");
for (const [label, path] of [
	["clips JSON", clipsPath],
	["skin template", templatePath],
]) {
	if (!existsSync(path)) {
		console.error(`SKIP ${title}: ${label} missing (${path})`);
		process.exit(3);
	}
}

// ---- CFrame algebra: { p: [x,y,z], r: row-major 3x3 } -----------------------------------------

const IDENTITY = { p: [0, 0, 0], r: [1, 0, 0, 0, 1, 0, 0, 0, 1] };

function mulMat(a, b) {
	const out = new Array(9);
	for (let i = 0; i < 3; i++) {
		for (let j = 0; j < 3; j++) {
			out[i * 3 + j] = a[i * 3] * b[j] + a[i * 3 + 1] * b[3 + j] + a[i * 3 + 2] * b[6 + j];
		}
	}
	return out;
}
const transpose = (m) => [m[0], m[3], m[6], m[1], m[4], m[7], m[2], m[5], m[8]];
const applyMat = (m, v) => [
	m[0] * v[0] + m[1] * v[1] + m[2] * v[2],
	m[3] * v[0] + m[4] * v[1] + m[5] * v[2],
	m[6] * v[0] + m[7] * v[1] + m[8] * v[2],
];
function mul(a, b) {
	const t = applyMat(a.r, b.p);
	return { p: [a.p[0] + t[0], a.p[1] + t[1], a.p[2] + t[2]], r: mulMat(a.r, b.r) };
}
function inverse(a) {
	const rt = transpose(a.r);
	const t = applyMat(rt, a.p);
	return { p: [-t[0], -t[1], -t[2]], r: rt };
}
// CFrame.new(x, y, z, qx, qy, qz, qw)
function fromQuat(p, qx, qy, qz, qw) {
	const n = Math.hypot(qx, qy, qz, qw) || 1;
	const [x, y, z, w] = [qx / n, qy / n, qz / n, qw / n];
	return {
		p,
		r: [
			1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w),
			2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w),
			2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y),
		],
	};
}
const rotationOnly = (c) => ({ p: [0, 0, 0], r: c.r });

// ---- the rest bone hierarchy from the template ------------------------------------------------

function parseTemplate(text) {
	const lines = text.split(/\r?\n/);
	const stack = [];
	const bones = []; // parents before children
	let frame = null; // CFrame being read
	let name = null;
	for (let i = 0; i < lines.length; i++) {
		const line = lines[i].trim();
		const open = line.match(/^<Item class="([A-Za-z0-9]+)"/);
		if (open) {
			stack.push({ cls: open[1], name: null, cframe: null, children: [], parent: stack.at(-1) ?? null });
			continue;
		}
		if (line === "</Item>") {
			const done = stack.pop();
			if (done.cls === "Bone") {
				if (!done.name || !done.cframe) throw new Error("bone without name or CFrame");
				bones.push(done);
				if (done.parent) done.parent.children.push(done);
			}
			continue;
		}
		const top = stack.at(-1);
		if (!top) continue;
		const nm = line.match(/^<string name="Name">([^<]*)<\/string>/);
		if (nm && top.name === null) top.name = nm[1];
		if (line.startsWith('<CoordinateFrame name="CFrame">')) {
			frame = {};
			continue;
		}
		if (frame) {
			if (line === "</CoordinateFrame>") {
				const f = frame;
				top.cframe = { p: [f.X, f.Y, f.Z], r: [f.R00, f.R01, f.R02, f.R10, f.R11, f.R12, f.R20, f.R21, f.R22] };
				frame = null;
			} else {
				const field = line.match(/^<([A-Z0-9]+)>([^<]+)<\/\1>/);
				if (field) frame[field[1]] = Number(field[2]);
			}
		}
	}
	// Bone order: a depth-first walk so parents precede children, matching the Pose nesting.
	const roots = bones.filter((b) => !b.parent || b.parent.cls !== "Bone");
	const order = [];
	const walk = (b) => {
		order.push(b);
		for (const c of b.children) walk(c);
	};
	for (const r of roots) walk(r);
	return order;
}

// ---- the sequences ----------------------------------------------------------------------------

const PRIORITY = { Idle: 0, Movement: 1, Action: 2, Action2: 3 };
function priorityOf(clip) {
	if (/_Idle$|_Select$|_TopKeepers$/.test(clip)) return PRIORITY.Idle;
	if (/_Run$/.test(clip)) return PRIORITY.Movement;
	if (/_Carry|_Emote_/.test(clip)) return PRIORITY.Action; // a Hub emote yields to Action2 effects
	return PRIORITY.Action2; // BatBurst, BatBurstHop2, Ready, Mastery
}

const fmt = (n) => {
	const v = Math.abs(n) < 1e-9 ? 0 : n;
	return String(Number(v.toPrecision(8)));
};

let referent = 0;
const ref = () => `RBX${title.toUpperCase()}${(++referent).toString(16).toUpperCase().padStart(12, "0")}`;

function cframeXml(c) {
	const [x, y, z] = c.p;
	const r = c.r;
	return (
		`<CoordinateFrame name="CFrame"><X>${fmt(x)}</X><Y>${fmt(y)}</Y><Z>${fmt(z)}</Z>` +
		`<R00>${fmt(r[0])}</R00><R01>${fmt(r[1])}</R01><R02>${fmt(r[2])}</R02>` +
		`<R10>${fmt(r[3])}</R10><R11>${fmt(r[4])}</R11><R12>${fmt(r[5])}</R12>` +
		`<R20>${fmt(r[6])}</R20><R21>${fmt(r[7])}</R21><R22>${fmt(r[8])}</R22></CoordinateFrame>`
	);
}

function poseXml(name, cframe, weight, children) {
	return (
		`<Item class="Pose" referent="${ref()}"><Properties>` +
		`${cframeXml(cframe)}<token name="EasingDirection">0</token><token name="EasingStyle">0</token>` +
		`<string name="Name">${name}</string><float name="Weight">${weight}</float></Properties>${children}</Item>`
	);
}

function buildSequence(name, clip, bones, fps) {
	const hrp = bones.find((b) => b.name === "HumanoidRootPart");
	if (!hrp) throw new Error("template has no HumanoidRootPart bone");
	// Root-local rest chain per bone, then the rest frames relative to `home`.
	const chain = new Map();
	for (const bone of bones) {
		const parent = bone.parent && bone.parent.cls === "Bone" ? chain.get(bone.parent) : IDENTITY;
		chain.set(bone, mul(parent, bone.cframe));
	}
	const home = { p: [...chain.get(hrp).p], r: IDENTITY.r };
	const homeInv = inverse(home);
	const restRot = new Map();
	for (const bone of bones) restRot.set(bone, rotationOnly(mul(homeInv, chain.get(bone))));

	let frames = clip.frames;
	const dropped = clip.loop && frames.length > 1;
	if (dropped) frames = frames.slice(0, -1); // the duplicate last loop frame
	const markers = new Map();
	for (const [frame, markerName] of clip.markers ?? []) {
		const index = Math.min(Math.max(frame, 0), frames.length - 1);
		if (!markers.has(index)) markers.set(index, []);
		markers.get(index).push(markerName);
	}

	let deviation = { translation: 0, rotation: 0 };
	const keyframes = frames.map((sample, index) => {
		const goals = new Map();
		const poseOf = new Map(); // bone -> its XML builder pieces
		const childXml = new Map();
		const make = (bone) => {
			const parent = bone.parent && bone.parent.cls === "Bone" ? bone.parent : null;
			const parentGoal = parent ? goals.get(parent) : IDENTITY;
			const rest = mul(parentGoal, bone.cframe);
			const v = sample[bone.name];
			let goal;
			let weight = 1;
			if (v) {
				const world = fromQuat([v[0], v[1], v[2]], v[4], v[5], v[6], v[3]);
				goal = mul(mul(home, world), restRot.get(bone));
			} else {
				goal = rest;
				if (clip.upperBodyOnly) weight = 0; // left to the lower-priority tracks
			}
			goals.set(bone, goal);
			const local = mul(inverse(rest), goal);
			if (v) {
				deviation.translation = Math.max(deviation.translation, Math.hypot(...local.p));
				deviation.rotation = Math.max(deviation.rotation, Math.abs(local.r[0] + local.r[4] + local.r[8] - 3));
			}
			const kids = bone.children.map((c) => make(c)).join("");
			return poseXml(bone.name, local, weight, kids);
		};
		const roots = bones.filter((b) => !b.parent || b.parent.cls !== "Bone");
		const tree = roots.map((b) => make(b)).join("");
		const rootPose = poseXml("RootPart", IDENTITY, 0, tree);
		const names = [...(markers.get(index) ?? [])];
		if (index === 0 && /_Preview$/.test(name)) names.push("DEV_ANIMATION_PREVIEW");
		const marks = names
			.map(
				(m) =>
					`<Item class="KeyframeMarker" referent="${ref()}"><Properties><string name="Name">${m}</string>` +
					`<string name="Value">${m}</string></Properties></Item>`,
			)
			.join("");
		return (
			`<Item class="Keyframe" referent="${ref()}"><Properties><string name="Name">Keyframe</string>` +
			`<float name="Time">${fmt(index / fps)}</float></Properties>${rootPose}${marks}</Item>`
		);
	});

	const xml =
		`<?xml version="1.0" encoding="utf-8"?>\n<roblox version="4">` +
		(/_Preview$/.test(name) ? "<!-- DEV_ANIMATION_PREVIEW: not an implemented ability -->" : "") +
		`<Item class="KeyframeSequence" referent="${ref()}"><Properties>` +
		`<float name="AuthoredHipHeight">2</float><bool name="Loop">${clip.loop}</bool>` +
		`<string name="Name">${name}</string><token name="Priority">${priorityOf(name)}</token></Properties>` +
		`${keyframes.join("")}</Item></roblox>\n`;
	return { xml, item: xml.slice(xml.indexOf('<Item class="KeyframeSequence"'), xml.lastIndexOf("</roblox>")), frames: frames.length, dropped, deviation, markers: [...markers.values()].flat() };
}

// ---- main -------------------------------------------------------------------------------------

const data = JSON.parse(readFileSync(clipsPath, "utf8"));
const bones = parseTemplate(readFileSync(templatePath, "utf8"));
const known = new Set(bones.map((b) => b.name));
for (const name of data.bones) {
	if (!known.has(name)) throw new Error(`clip bone ${name} is not in the template`);
}
if (!checkOnly) mkdirSync(outDir, { recursive: true });

console.log(`template bones: ${bones.length}; clips: ${Object.keys(data.clips).length}; fps ${data.fps}`);
const staged = [];
for (const [name, clip] of Object.entries(data.clips).sort()) {
	const built = buildSequence(name, clip, bones, data.fps);
	console.log(
		`${name}: ${built.frames} keys${built.dropped ? " (duplicate loop frame dropped)" : ""}` +
			`${clip.loop ? ", loop" : ", once"}${clip.upperBodyOnly ? ", upper body only" : ""}` +
			`, markers [${built.markers.join(", ")}], max pose offset ${built.deviation.translation.toFixed(2)} studs`,
	);
	if (!checkOnly) writeFileSync(join(outDir, `${name}.rbxmx`), built.xml);
	staged.push(built.item);
}
if (stage && !checkOnly) {
	const folder =
		`<?xml version="1.0" encoding="utf-8"?>\n<roblox version="4"><Item class="Folder" referent="${ref()}"><Properties>` +
		`<string name="Name">SS_${title}_Clips_Staging</string></Properties>${staged.join("")}</Item></roblox>\n`;
	writeFileSync(join(outDir, `SS_${title}_Clips_Staging.rbxmx`), folder);
	console.log(`staging folder: SS_${title}_Clips_Staging.rbxmx (${staged.length} KeyframeSequences)`);
}
if (checkOnly) console.log("check only: nothing written");
