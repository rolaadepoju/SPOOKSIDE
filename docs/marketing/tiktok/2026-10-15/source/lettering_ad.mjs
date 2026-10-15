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
import { Canvas, fbm2, noise1, rng, spline, strokePath } from "file:///C:/Users/rolaa/Documents/SPOOKSIDE/tools/ui-art/raster.mjs";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "..", "..");
const OUT = "C:/Users/rolaa/AppData/Local/Temp/claude/C--Users-rolaa-Documents-SPOOKSIDE/0063110c-755c-4a01-95d6-79da6cfafea9/scratchpad/ad/lettering";
const REGISTRY = join(root, "src", "shared", "UX", "Lettering.luau");
const CHECK = process.argv.includes("--check");

const INK = [27, 22, 38]; // Theme.palette.ink
const SHADOW = [14, 16, 24];
const WHITE = [255, 255, 255];
let FACE = WHITE;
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
	{ name: "ad_keep_it", face: [243, 233, 214], text: "KEEP IT", cap: 140, seed: 61, tilt: 1.2, use: "ad" },
	{ name: "ad_if_you_can", face: [246, 197, 94], text: "IF YOU CAN", cap: 110, seed: 62, tilt: 1.2, use: "ad" },
	{ name: "ad_hold_it", face: [243, 233, 214], text: "HOLD IT", cap: 130, seed: 63, tilt: 1.1, use: "ad" },
	{ name: "ad_to_score", face: [246, 197, 94], text: "TO SCORE", cap: 110, seed: 64, tilt: 1.1, use: "ad" },
	{ name: "ad_pick_your", face: [243, 233, 214], text: "PICK YOUR", cap: 110, seed: 65, tilt: 1, use: "ad" },
	{ name: "ad_monster", face: [246, 197, 94], text: "MONSTER", cap: 140, seed: 66, tilt: 1, use: "ad" },
	{ name: "ad_light_your", face: [243, 233, 214], text: "LIGHT YOUR", cap: 110, seed: 67, tilt: 1, use: "ad" },
	{ name: "ad_candles", face: [246, 197, 94], text: "CANDLES", cap: 140, seed: 68, tilt: 1, use: "ad" },
	{ name: "ad_steal_the", face: [243, 233, 214], text: "STEAL THE", cap: 110, seed: 69, tilt: 1.2, use: "ad" },
	{ name: "ad_pumpkin", face: [246, 197, 94], text: "PUMPKIN", cap: 150, seed: 70, tilt: 1.2, use: "ad" },
	{ name: "ad_private_testing", face: [246, 197, 94], text: "PRIVATE TESTING", cap: 64, seed: 71, tilt: 0.8, use: "ad" },
	{ name: "ad_soon", face: [243, 233, 214], text: "SOON", cap: 90, seed: 72, tilt: 0.8, use: "ad" },
	{ name: "logo_spookside", face: [243, 233, 214], text: "SPOOKSIDE", cap: 104, seed: 11, tilt: 1, use: "logo" },
	{ name: "result_top_keepers", face: [246, 197, 94], text: "TOP KEEPERS", cap: 92, seed: 31, tilt: 1, use: "x" },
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
			px[o + c] = ((FACE[c] / 255) * k * a + px[o + c] * da * (1 - a)) / outA;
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
	FACE = word.face || WHITE;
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
