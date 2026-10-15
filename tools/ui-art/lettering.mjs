// Generates SPOOKSIDE's display lettering: the fallback for a custom typeface Roblox cannot load
// (docs/ui/CUSTOM_FONT_FEASIBILITY.md). Each hero word (logo, PLAY, READY, results words, monster
// names, stamps) is drawn here from code as a PNG for the runtime and an SVG for editing and
// review, in assets/ui/lettering/, with the manifest assets/ui/lettering/lettering.json.
//
// The letterforms are SPOOKSIDE's own: a single-stroke capital skeleton per letter, drawn with a
// fat round brush (chunky, slightly bubbly), each letter tilted, lifted and scaled a little
// differently (crooked, hand-cut), faceted curves like scissor-cut paper, a hand wobble, an ink
// outline and a dropped ink shadow. Readable first: plain capitals, generous counters, no drips,
// no blackletter, no thin strokes. Faces are white so the runtime tints them (ImageColor3), like
// the rest of the Midnight Paper & Ink set (tools/ui-art/generate.mjs).
//
// Nothing is uploaded. Every manifest entry keeps `id: 0` and `status: "pending-upload"` until the
// owner approves an upload. The runtime registry is src/shared/UX/Lettering.luau; --check also
// keeps its names in step with the manifest.
//
// Usage: node tools/ui-art/lettering.mjs [--check]
//   --check  regenerate in memory and fail if any file differs from what is on disk.

import { mkdirSync, readFileSync, writeFileSync, existsSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { Canvas, fbm2, noise1, rng, spline, strokePath } from "./raster.mjs";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "..", "..");
const OUT = join(root, "assets", "ui", "lettering");
const REGISTRY = join(root, "src", "shared", "UX", "Lettering.luau");
const CHECK = process.argv.includes("--check");

const INK = [27, 22, 38]; // Theme.palette.ink
const SHADOW = [14, 16, 24];
const WHITE = [255, 255, 255];
const NIGHT = [21, 24, 39];
const PAPER = [239, 227, 202];
const CANDLE = [246, 197, 94];
const BONE = [243, 233, 214];

// Proportions in em (cap height = 1).
const STROKE = 0.25; // the brush: chunky
const OUTLINE = 0.075; // ink outline each side
const SHADOW_DROP = 0.075; // the ink shadow's drop
const TRACKING = 0.1;
const SPACE = 0.42;
// Open letters sit closer to their neighbours so words read evenly.
const KERN = { T: -0.07, Y: -0.05, V: -0.04, A: -0.025 }; // each side of the letter

// ---------------------------------------------------------------------------------------------
// Letter skeletons: x in [0, width], y in [0, 1] (top to bottom). A stroke is a polyline, a
// { curve } (Catmull-Rom through the points) or an { arc } (an ellipse span, degrees, y down).

const deg = Math.PI / 180;

function arc(cx, cy, rx, ry, from, to, steps = 14) {
	const pts = [];
	for (let s = 0; s <= steps; s++) {
		const a = (from + ((to - from) * s) / steps) * deg;
		pts.push([cx + rx * Math.cos(a), cy + ry * Math.sin(a)]);
	}
	return pts;
}

const curve = (points) => ({ curve: points });

const GLYPHS = {
	A: { w: 0.8, s: [[[0, 1], [0.4, 0], [0.8, 1]], [[0.2, 0.64], [0.6, 0.64]]] },
	B: {
		w: 0.62,
		s: [
			[[0, 0], [0, 1]],
			curve([[0, 0], [0.38, 0], [0.56, 0.13], [0.48, 0.4], [0.04, 0.48]]),
			curve([[0.04, 0.48], [0.48, 0.5], [0.64, 0.74], [0.48, 0.97], [0, 1]]),
		],
	},
	C: { w: 0.74, s: [arc(0.42, 0.5, 0.42, 0.5, -48, -312)] },
	D: { w: 0.68, s: [[[0, 0], [0, 1]], curve([[0, 0], [0.3, 0], [0.62, 0.18], [0.68, 0.5], [0.62, 0.82], [0.3, 1], [0, 1]])] },
	E: { w: 0.56, s: [[[0.56, 0], [0, 0], [0, 1], [0.56, 1]], [[0, 0.5], [0.44, 0.5]]] },
	F: { w: 0.56, s: [[[0.56, 0], [0, 0], [0, 1]], [[0, 0.5], [0.44, 0.5]]] },
	G: { w: 0.8, s: [[...arc(0.42, 0.5, 0.42, 0.5, -45, -340), [0.8, 0.55], [0.48, 0.55]]] },
	H: { w: 0.64, s: [[[0, 0], [0, 1]], [[0.64, 0], [0.64, 1]], [[0, 0.5], [0.64, 0.5]]] },
	I: { w: 0, s: [[[0, 0], [0, 1]]] },
	J: { w: 0.52, s: [curve([[0.52, 0], [0.52, 0.66], [0.42, 0.94], [0.18, 1], [0, 0.84]])] },
	K: { w: 0.62, s: [[[0, 0], [0, 1]], [[0.6, 0], [0.04, 0.58]], [[0.22, 0.44], [0.62, 1]]] },
	L: { w: 0.52, s: [[[0, 0], [0, 1], [0.52, 1]]] },
	M: { w: 0.82, s: [[[0, 1], [0.05, 0], [0.41, 0.6], [0.77, 0], [0.82, 1]]] },
	N: { w: 0.66, s: [[[0, 1], [0, 0], [0.66, 1], [0.66, 0]]] },
	O: { w: 0.86, s: [arc(0.43, 0.5, 0.43, 0.5, 0, 360, 22)] },
	P: { w: 0.6, s: [[[0, 1], [0, 0]], curve([[0, 0], [0.36, 0], [0.58, 0.14], [0.56, 0.38], [0.34, 0.54], [0.02, 0.54]])] },
	Q: { w: 0.86, s: [arc(0.43, 0.5, 0.43, 0.5, 0, 360, 22), [[0.54, 0.74], [0.9, 1.04]]] },
	R: {
		w: 0.64,
		s: [
			[[0, 1], [0, 0]],
			curve([[0, 0], [0.36, 0], [0.58, 0.14], [0.56, 0.38], [0.34, 0.54], [0.02, 0.54]]),
			[[0.3, 0.54], [0.64, 1]],
		],
	},
	S: {
		w: 0.62,
		s: [
			curve([[0.58, 0.1], [0.4, 0], [0.14, 0.03], [0.04, 0.24], [0.2, 0.44], [0.44, 0.54], [0.61, 0.73], [0.52, 0.95], [0.26, 1], [0.02, 0.9]]),
		],
	},
	T: { w: 0.7, s: [[[0, 0], [0.7, 0]], [[0.35, 0], [0.35, 1]]] },
	U: { w: 0.66, s: [curve([[0, 0], [0, 0.62], [0.09, 0.9], [0.33, 1], [0.57, 0.9], [0.66, 0.62], [0.66, 0]])] },
	V: { w: 0.74, s: [[[0, 0], [0.37, 1], [0.74, 0]]] },
	W: { w: 0.98, s: [[[0, 0], [0.22, 1], [0.49, 0.38], [0.76, 1], [0.98, 0]]] },
	X: { w: 0.68, s: [[[0, 0], [0.68, 1]], [[0.68, 0], [0, 1]]] },
	Y: { w: 0.7, s: [[[0, 0], [0.35, 0.52], [0.7, 0]], [[0.35, 0.52], [0.35, 1]]] },
	Z: { w: 0.62, s: [[[0, 0], [0.62, 0], [0, 1], [0.62, 1]]] },
	"!": { w: 0, s: [[[0, 0], [0, 0.6]], [[0, 0.99], [0, 1]]] },
	"'": { w: 0, s: [[[0, 0], [0, 0.26]]] },
};

// ---------------------------------------------------------------------------------------------
// The words. `cap` is the cap height in source pixels (2x art), chosen so every image stays
// within Roblox's 1024 px upload limit per side; `tilt` scales the crookedness
// (stamps lean more); `seed` fixes each word's hand.

export const WORDS = [
	{ name: "logo_spookside", text: "SPOOKSIDE", cap: 104, seed: 11, tilt: 1, use: "Logo wordmark (title, loading, Hub sign)" },
	{ name: "button_play", text: "PLAY", cap: 120, seed: 21, tilt: 0.8, use: "PLAY button face" },
	{ name: "button_ready", text: "READY", cap: 120, seed: 22, tilt: 0.8, use: "READY button face" },
	{ name: "button_play_next", text: "PLAY NEXT", cap: 96, seed: 23, tilt: 0.8, use: "Results Play Next" },
	{ name: "result_top_keepers", text: "TOP KEEPERS", cap: 92, seed: 31, tilt: 1, use: "Results Top 3 header" },
	{ name: "result_the_bell", text: "THE BELL!", cap: 120, seed: 32, tilt: 1.1, use: "Round-end hero word" },
	{ name: "result_through_the_gate", text: "THROUGH THE GATE", cap: 64, seed: 33, tilt: 0.9, use: "Graduation hero line" },
	{ name: "monster_werewolf", text: "WEREWOLF", cap: 110, seed: 41, tilt: 1, use: "Monster name (Monster Select, doors, results)" },
	{ name: "monster_witch", text: "WITCH", cap: 110, seed: 42, tilt: 1, use: "Monster name" },
	{ name: "monster_ghost", text: "GHOST", cap: 110, seed: 43, tilt: 1, use: "Monster name" },
	{ name: "monster_skeleton", text: "SKELETON", cap: 110, seed: 44, tilt: 1, use: "Monster name" },
	{ name: "stamp_mastered", text: "MASTERED", cap: 84, seed: 51, tilt: 1.4, use: "Mastery stamp (all ten candles)" },
	{ name: "stamp_unlocked", text: "UNLOCKED", cap: 84, seed: 52, tilt: 1.4, use: "Unlock stamp" },
	{ name: "stamp_locked", text: "LOCKED", cap: 84, seed: 53, tilt: 1.4, use: "Locked stamp" },
	{ name: "stamp_new", text: "NEW", cap: 84, seed: 54, tilt: 1.4, use: "New-item stamp" },
];

// ---------------------------------------------------------------------------------------------
// Layout: each letter's strokes in pixels, with its own crooked tilt, lift and size.

function expand(stroke) {
	if (Array.isArray(stroke)) return densify(stroke);
	return spline(stroke.curve, 6); // coarse spans: faceted like scissor-cut paper
}

// Straight runs get intermediate points so the hand wobble can bend them.
function densify(pts) {
	const out = [];
	for (let k = 0; k < pts.length - 1; k++) {
		const [a, b] = [pts[k], pts[k + 1]];
		const n = Math.max(1, Math.round(Math.hypot(b[0] - a[0], b[1] - a[1]) / 0.12));
		for (let s = 0; s < n; s++) out.push([a[0] + ((b[0] - a[0]) * s) / n, a[1] + ((b[1] - a[1]) * s) / n]);
	}
	out.push([...pts[pts.length - 1]]);
	return out;
}

function layout(word) {
	const random = rng(word.seed * 7919);
	const H = word.cap;
	const pad = (STROKE / 2 + OUTLINE + SHADOW_DROP + 0.16) * H;
	const strokes = [];
	let x = 0;
	let flip = random() < 0.5 ? 1 : -1;
	let index = 0;
	for (const ch of word.text) {
		if (ch === " ") {
			x += SPACE;
			continue;
		}
		const glyph = GLYPHS[ch];
		if (!glyph) throw new Error(`no letter ${ch} in ${word.name}`);
		if (index > 0) x += KERN[ch] ?? 0;
		const rot = flip * (2.5 + random() * 5) * word.tilt * deg;
		flip = random() < 0.78 ? -flip : flip; // mostly alternating: letters that bounce
		const lift = (random() - 0.5) * 0.12 * word.tilt;
		const scale = 0.95 + random() * 0.1;
		const cx = x + glyph.w / 2;
		const cos = Math.cos(rot);
		const sin = Math.sin(rot);
		glyph.s.forEach((stroke, k) => {
			const seed = word.seed * 1000 + index * 37 + k;
			const pts = expand(stroke).map(([gx, gy], i, all) => {
				// A hand that never draws a true line: low-frequency sideways drift.
				const drift = noise1(i * 0.35, seed) * 0.018;
				const lx = (gx - glyph.w / 2) * scale + drift;
				const ly = (gy - 0.5) * scale + noise1(i * 0.35 + 50, seed) * 0.018;
				return [cx + lx * cos - ly * sin, 0.5 + lift + lx * sin + ly * cos];
			});
			strokes.push({ seed, pts });
		});
		x += glyph.w + STROKE + TRACKING + (KERN[ch] ?? 0);
		index += 1;
	}
	const inkWidth = x - STROKE - TRACKING;
	const w = Math.ceil(inkWidth * H + 2 * pad + STROKE * H);
	const h = Math.ceil(H + 2 * pad);
	const ox = pad + (STROKE / 2) * H;
	const toPx = (p) => [ox + p[0] * H, pad + p[1] * H];
	return { w, h, H, strokes: strokes.map((s) => ({ seed: s.seed, pts: s.pts.map(toPx) })) };
}

// ---------------------------------------------------------------------------------------------
// Rendering

const brush = (base, seed) => (t) => base * (0.95 + 0.1 * (noise1(t * 3, seed) * 0.5 + 0.5));

function renderPng(word, shape) {
	const { w, h, H, strokes } = shape;
	const canvas = new Canvas(w, h);
	const outlineW = (STROKE + 2 * OUTLINE) * H;
	const drop = SHADOW_DROP * H;
	const shadow = canvas.mask();
	const outline = canvas.mask();
	const face = canvas.mask();
	for (const { seed, pts } of strokes) {
		const dropped = pts.map(([px, py]) => [px + drop * 0.35, py + drop]);
		strokePath(shadow, w, h, dropped, brush(outlineW, seed), false);
		strokePath(outline, w, h, pts, brush(outlineW, seed), false);
		strokePath(face, w, h, pts, brush(STROKE * H, seed), false);
	}
	canvas.paint(shadow, SHADOW, 0.9);
	canvas.paint(outline, INK);
	paintFace(canvas, face, word.seed);
	return canvas;
}

// Cut-paper face: white (tinted at runtime) with a faint fibre grain.
function paintFace(canvas, face, seed) {
	const { w, px } = canvas;
	for (let i = 0; i < face.length; i++) {
		const a = Math.min(1, face[i]);
		if (a <= 0) continue;
		const k = 0.94 + 0.06 * (fbm2((i % w) / 9, Math.floor(i / w) / 9, seed, 3) * 0.5 + 0.5);
		const o = i * 4;
		const da = px[o + 3];
		const outA = a + da * (1 - a);
		for (let c = 0; c < 3; c++) {
			px[o + c] = ((WHITE[c] / 255) * k * a + px[o + c] * da * (1 - a)) / outA;
		}
		px[o + 3] = outA;
	}
}

function render(word) {
	const shape = layout(word);
	return { shape, canvas: renderPng(word, shape) };
}

const hex = (c) => "#" + c.map((v) => v.toString(16).padStart(2, "0")).join("").toUpperCase();
const fmt = (v) => (Math.round(v * 10) / 10).toString();

function svgFor(word, shape) {
	const { w, h, H, strokes } = shape;
	const d = (pts) => "M" + pts.map(([x, y]) => `${fmt(x)} ${fmt(y)}`).join(" L");
	const paths = strokes.map((s) => `<path d="${d(s.pts)}"/>`).join("");
	const outlineW = fmt((STROKE + 2 * OUTLINE) * H);
	const drop = SHADOW_DROP * H;
	return [
		`<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}">`,
		`<title>${word.text}</title>`,
		`<desc>SPOOKSIDE display lettering, generated by tools/ui-art/lettering.mjs. White face is tinted at runtime.</desc>`,
		`<g fill="none" stroke-linecap="round" stroke-linejoin="round">`,
		`<g stroke="${hex(SHADOW)}" stroke-opacity="0.9" stroke-width="${outlineW}" transform="translate(${fmt(drop * 0.35)} ${fmt(drop)})">${paths}</g>`,
		`<g stroke="${hex(INK)}" stroke-width="${outlineW}">${paths}</g>`,
		`<g stroke="${hex(WHITE)}" stroke-width="${fmt(STROKE * H)}">${paths}</g>`,
		`</g></svg>`,
		"",
	].join("\n");
}

// A review sheet: every word tinted the way the runtime will (paper, candle, bone) on the night.
function sheet(rendered) {
	const gap = 24;
	const width = Math.max(...rendered.map((r) => r.shape.w)) + gap * 2;
	const height = rendered.reduce((sum, r) => sum + r.shape.h, 0) + gap * (rendered.length + 1);
	const canvas = new Canvas(width, height);
	canvas.fill(NIGHT);
	const tints = [PAPER, CANDLE, BONE];
	let y = gap;
	rendered.forEach((r, k) => {
		canvas.blit(r.canvas, gap, y, tints[k % tints.length]);
		y += r.shape.h + gap;
	});
	return canvas;
}

// ---------------------------------------------------------------------------------------------
// Output

const files = new Map();
const rendered = [];
const entries = [];
// Uploaded ids (and their status) are kept from the current manifest, as tools/ui-art/generate.mjs
// does for the UI textures: regenerating never forgets an upload.
const previous = existsSync(join(OUT, "lettering.json"))
	? JSON.parse(readFileSync(join(OUT, "lettering.json"), "utf8"))
	: null;
const known = new Map((previous?.assets ?? []).map((a) => [a.name, a]));
for (const word of WORDS) {
	const r = render(word);
	rendered.push(r);
	files.set(`${word.name}.png`, r.canvas.png());
	files.set(`${word.name}.svg`, Buffer.from(svgFor(word, r.shape)));
	entries.push({
		name: word.name,
		text: word.text,
		file: `${word.name}.png`,
		svg: `${word.name}.svg`,
		size: [r.shape.w, r.shape.h],
		capHeight: word.cap,
		id: known.get(word.name)?.id ?? 0,
		status: known.get(word.name)?.status ?? "pending-upload",
		use: word.use,
	});
}
files.set("preview/lettering_sheet.png", sheet(rendered).png());
const manifest = {
	$comment:
		"Generated by tools/ui-art/lettering.mjs. id 0 = pending upload (no upload without the owner's approval). Faces are white: tint with ImageColor3. Sizes are source pixels (2x art). Runtime registry: src/shared/UX/Lettering.luau.",
	style: "SPOOKSIDE display lettering: chunky, crooked, slightly bubbly, hand-cut; ink outline and drop shadow",
	generator: "tools/ui-art/lettering.mjs",
	assets: entries,
};
files.set("lettering.json", Buffer.from(JSON.stringify(manifest, null, "\t") + "\n"));

const problems = [];
// The registry must name exactly the manifest's words.
if (existsSync(REGISTRY)) {
	const source = readFileSync(REGISTRY, "utf8");
	const named = new Set([...source.matchAll(/name = "([a-z0-9_]+)"/g)].map((m) => m[1]));
	for (const e of entries) if (!named.has(e.name)) problems.push(`Lettering.luau: no entry for ${e.name}`);
	for (const n of named) if (!entries.some((e) => e.name === n)) problems.push(`Lettering.luau: ${n} is not in lettering.json`);
	const sized = new Map(
		[...source.matchAll(/name = "([a-z0-9_]+)",\s*text = "[^"]*",\s*id = \d+,\s*w = (\d+),\s*h = (\d+)/g)].map((m) => [
			m[1],
			[Number(m[2]), Number(m[3])],
		]),
	);
	for (const e of entries) {
		const wh = sized.get(e.name);
		if (wh && (wh[0] !== e.size[0] || wh[1] !== e.size[1]))
			problems.push(`Lettering.luau: ${e.name} is ${wh.join("x")}, lettering.json says ${e.size.join("x")}`);
		else if (!wh) problems.push(`Lettering.luau: ${e.name} has no w/h`);
	}
} else {
	problems.push("src/shared/UX/Lettering.luau is missing");
}

if (CHECK) {
	for (const [rel, bytes] of files) {
		const path = join(OUT, rel);
		if (!existsSync(path) || !readFileSync(path).equals(bytes)) problems.push(`${rel} is stale (run node tools/ui-art/lettering.mjs)`);
	}
} else {
	for (const [rel, bytes] of files) {
		const path = join(OUT, rel);
		mkdirSync(dirname(path), { recursive: true });
		writeFileSync(path, bytes);
	}
	console.log(`lettering: wrote ${files.size} files to assets/ui/lettering/`);
}
if (problems.length > 0) {
	for (const p of problems) console.error(p);
	process.exit(1);
}
if (CHECK) console.log(`lettering: up to date (${entries.length} words)`);
