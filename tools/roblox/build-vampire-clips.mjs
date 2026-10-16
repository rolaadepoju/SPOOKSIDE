// Builds the Vampire's KeyframeSequences (.rbxmx) from the sampled Blender clips.
//
//   node tools/roblox/build-vampire-clips.mjs [--clips <json>] [--template <rbxmx>] [--out <dir>] [--check]
//
// Inputs (defaults):
//   art/blender/monsters/vampire/default/export/SS_Vampire_Clips.json   per-frame bone samples,
//       each bone -> [px, py, pz, qw, qx, qy, qz]: the posed bone head in HumanoidRootPart rest
//       space and the world rotation delta from rest (tools/blender/vampire/export_clips.py), plus
//       loop flags, "upperBodyOnly" and the pose markers.
//   assets/skins_draft/SS_Vampire_Default.rbxmx   the draft skin template (the rest bone hierarchy).
// Output: <out>/SS_Vampire_<Clip>.rbxmx, one KeyframeSequence each (default assets/skins_draft/anims).
//
// This is a pure offline port of WerewolfReview.keyframeSequence (spikes/character/shared), the
// proven Studio conversion, so no Studio session is needed to build the sequences:
//   * Pose.CFrame is each bone's Transform: the delta from its rest local frame that puts it at the
//     Blender world pose: (parentGoal * bone.CFrame)^-1 * goal, with goal = home * world * restRot,
//     home the HumanoidRootPart bone's root-local rest position and restRot each bone's rest
//     rotation relative to it;
//   * one Keyframe per 30 fps frame, the Pose tree mirrors the bone tree under a Weight 0
//     "RootPart" pose, EasingStyle Linear;
//   * a looping clip repeats its first key on the last frame (a duplicate): that last sample is
//     DROPPED so the loop does not hitch (markers on it move to the last kept frame);
//   * the upper-body-only clip (Carry) keys only the upper bones; every bone it does not sample
//     is posed at rest with Weight 0, so the lower-priority Idle/Run tracks keep driving the legs;
//   * pose markers become KeyframeMarkers (Name and Value both the marker name).
//
// PLAYBACK NEEDS UPLOADED ANIMATION ASSETS. A KeyframeSequence file is not playable by itself:
// the lead opens each .rbxmx in Studio (insert it into the draft skin's rig in the Animation
// Editor, or via Insert > Import), publishes it to Roblox under RolaWorks, and pastes the
// resulting rbxassetid into CLIP_IDS in src/client/Presentation/Monsters/Vampire.luau. Nothing is
// uploaded by this tool.

import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "..", "..");

function arg(name, fallback) {
	const index = process.argv.indexOf(name);
	return index >= 0 ? process.argv[index + 1] : fallback;
}
const clipsPath = resolve(root, arg("--clips", "art/blender/monsters/vampire/default/export/SS_Vampire_Clips.json"));
const templatePath = resolve(root, arg("--template", "assets/skins_draft/SS_Vampire_Default.rbxmx"));
const outDir = resolve(root, arg("--out", "assets/skins_draft/anims"));
const checkOnly = process.argv.includes("--check");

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
const ref = () => `RBXVAMPIRE${(++referent).toString(16).toUpperCase().padStart(12, "0")}`;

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
		const marks = (markers.get(index) ?? [])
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
		`<Item class="KeyframeSequence" referent="${ref()}"><Properties>` +
		`<float name="AuthoredHipHeight">2</float><bool name="Loop">${clip.loop}</bool>` +
		`<string name="Name">${name}</string><token name="Priority">${priorityOf(name)}</token></Properties>` +
		`${keyframes.join("")}</Item></roblox>\n`;
	return { xml, frames: frames.length, dropped, deviation, markers: [...markers.values()].flat() };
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
for (const [name, clip] of Object.entries(data.clips).sort()) {
	const built = buildSequence(name, clip, bones, data.fps);
	console.log(
		`${name}: ${built.frames} keys${built.dropped ? " (duplicate loop frame dropped)" : ""}` +
			`${clip.loop ? ", loop" : ", once"}${clip.upperBodyOnly ? ", upper body only" : ""}` +
			`, markers [${built.markers.join(", ")}], max pose offset ${built.deviation.translation.toFixed(2)} studs`,
	);
	if (!checkOnly) writeFileSync(join(outDir, `${name}.rbxmx`), built.xml);
}
if (checkOnly) console.log("check only: nothing written");
