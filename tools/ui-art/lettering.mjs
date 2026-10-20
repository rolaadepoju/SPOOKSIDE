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
// Nothing is uploaded here. A new word, or a word whose PNG comes out different from the one on
// disk, gets `id: 0` and `status: "pending-upload"` (the old upload shows the old art, so its id
// must not be kept); an unchanged word keeps its uploaded id. The runtime registry is
// src/shared/UX/Lettering.luau; --check also keeps its names, sizes and ids in step with the
// manifest.
//
// Letterforms v2 (`forms: 2`, 2026-10-15 review): open P and R bowls (v1's counters closed to a
// sliver at stamp sizes) and an L that lets its neighbour in (v1 read "UNL OCKED"). Words already
// wired and uploaded on v1 keep v1 until they are re-cut together, so their uploads stay valid.
//
// Map signs (SIGNS): the map-intro title treatment (Presentation/Cinematic/MapTitle): a crooked
// painted paper banner with swallow-tail ends and two nails, the map's name in plum lettering.
// Unlike the words these carry their own colours (`baked`: the runtime does not tint them).
//
// Usage: node tools/ui-art/lettering.mjs [--check]
//   --check  regenerate in memory and fail if any file differs from what is on disk.

import { mkdirSync, readFileSync, writeFileSync, existsSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { Canvas, fbm2, fillPolygon, noise1, rng, spline, strokePath, wobble } from "./raster.mjs";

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
const PLUM = [59, 37, 82]; // Theme.palette.plumHaze
const PAPER_SHADE = [217, 201, 168]; // Theme.palette.paperShade
const PAPER_LINE = [188, 169, 134]; // Theme.palette.paperLine
const CANDLE_DEEP = [201, 142, 42]; // Theme.palette.candleDeep

// Proportions in em (cap height = 1).
const STROKE = 0.25; // the brush: chunky
const OUTLINE = 0.075; // ink outline each side
const SHADOW_DROP = 0.075; // the ink shadow's drop
const TRACKING = 0.1;
const SPACE = 0.42;
// Open letters sit closer to their neighbours so words read evenly.
const KERN = { T: -0.07, Y: -0.05, V: -0.04, A: -0.025 }; // each side of the letter
// Letterforms v2: an open right side lets the next letter in (after the letter only).
const KERN_AFTER_V2 = { L: -0.1 };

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

// Letterforms v2 overrides: P and R with open bowls (taller and wider than v1's, so the counter
// stays open at stamp sizes under the fat brush and its outline).
const BOWL_V2 = curve([[0, 0], [0.4, 0], [0.66, 0.15], [0.64, 0.42], [0.4, 0.61], [0.02, 0.61]]);
const GLYPHS_V2 = {
	P: { w: 0.68, s: [[[0, 1], [0, 0]], BOWL_V2] },
	R: { w: 0.7, s: [[[0, 1], [0, 0]], BOWL_V2, [[0.34, 0.61], [0.7, 1]]] },
};
const glyphFor = (ch, forms) => (forms === 2 && GLYPHS_V2[ch]) || GLYPHS[ch];

// ---------------------------------------------------------------------------------------------
// The words. `cap` is the cap height in source pixels (2x art), chosen so every image stays
// within Roblox's 1024 px upload limit per side; `tilt` scales the crookedness
// (stamps lean more); `seed` fixes each word's hand.

export const WORDS = [
	{ name: "logo_spookside", text: "SPOOKSIDE", cap: 104, seed: 11, tilt: 1, use: "Logo wordmark (title, loading, Hub sign)" },
	{ name: "button_play", text: "PLAY", cap: 120, seed: 21, tilt: 0.8, forms: 2, use: "PLAY: the Gate Ticket face" },
	{ name: "button_ready", text: "READY", cap: 120, seed: 22, tilt: 0.8, forms: 2, use: "READY: Monster Select, the Gate Ticket, the Ready lock stamp" },
	{ name: "button_play_next", text: "PLAY NEXT", cap: 96, seed: 23, tilt: 0.8, forms: 2, use: "Results Play Next" },
	{ name: "button_jump_in", text: "JUMP IN", cap: 120, seed: 24, tilt: 0.8, forms: 2, use: "JUMP IN: the join-in-progress select" },
	{ name: "button_join_now", text: "JOIN NOW", cap: 110, seed: 25, tilt: 0.8, forms: 2, use: "JOIN NOW: the Gate Ticket face" },
	{ name: "button_youre_in", text: "YOU'RE IN", cap: 110, seed: 26, tilt: 0.8, forms: 2, use: "YOU'RE IN: the Gate Ticket face" },
	{ name: "result_top_keepers", text: "TOP KEEPERS", cap: 92, seed: 31, tilt: 1, use: "Results Top 3 header" },
	{ name: "result_the_bell", text: "THE BELL!", cap: 120, seed: 32, tilt: 1.1, use: "Round-end hero word" },
	{ name: "result_through_the_gate", text: "THROUGH THE GATE", cap: 64, seed: 33, tilt: 0.9, use: "Graduation hero line" },
	{ name: "monster_werewolf", text: "WEREWOLF", cap: 110, seed: 41, tilt: 1, use: "Monster name (Monster Select, doors, results)" },
	{ name: "monster_witch", text: "WITCH", cap: 110, seed: 42, tilt: 1, use: "Monster name" },
	{ name: "monster_ghost", text: "GHOST", cap: 110, seed: 43, tilt: 1, use: "Monster name" },
	{ name: "monster_skeleton", text: "SKELETON", cap: 110, seed: 44, tilt: 1, use: "Monster name" },
	{ name: "stamp_mastered", text: "MASTERED", cap: 84, seed: 51, tilt: 1.4, forms: 2, use: "Mastery stamp (all ten candles)" },
	{ name: "stamp_unlocked", text: "UNLOCKED", cap: 84, seed: 52, tilt: 1.4, forms: 2, use: "Unlock stamp" },
	{ name: "stamp_locked", text: "LOCKED", cap: 84, seed: 53, tilt: 1.4, forms: 2, use: "Locked stamp" },
	{ name: "stamp_new", text: "NEW", cap: 84, seed: 54, tilt: 1.4, forms: 2, use: "New-item stamp" },
	{ name: "stamp_equipped", text: "EQUIPPED", cap: 84, seed: 55, tilt: 1.4, forms: 2, use: "Locker EQUIPPED stamp" },
	{ name: "stamp_picked", text: "PICKED", cap: 84, seed: 56, tilt: 1.4, forms: 2, use: "Monster Select PICKED stamp" },
];

// Map signs: `lines` top to bottom (a small kicker line over the name), each with its own cap
// height, crookedness and baked face colour.
export const SIGNS = [
	{
		name: "map_crooked_suburb",
		text: "THE CROOKED SUBURB",
		seed: 61,
		lines: [
			{ text: "THE", cap: 40, tilt: 0.7, face: CANDLE_DEEP },
			{ text: "CROOKED SUBURB", cap: 58, tilt: 0.8, face: PLUM },
		],
		use: "Map intro title sign (Presentation/Cinematic/MapTitle)",
	},
	{
		name: "map_last_train",
		text: "THE LAST TRAIN",
		seed: 73,
		lines: [
			{ text: "THE", cap: 40, tilt: 0.7, face: CANDLE_DEEP },
			{ text: "LAST TRAIN", cap: 62, tilt: 0.8, face: PLUM },
		],
		use: "Map intro title sign (Presentation/Cinematic/MapTitle)",
	},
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
		const glyph = glyphFor(ch, word.forms);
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
		x += glyph.w + STROKE + TRACKING + (KERN[ch] ?? 0) + (word.forms === 2 ? (KERN_AFTER_V2[ch] ?? 0) : 0);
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

// `look` (signs only) bakes the colours: { face, shadow, shadowAlpha }. Words keep a white face
// and the ink shadow.
function renderPng(word, shape, look) {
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
	canvas.paint(shadow, look?.shadow ?? SHADOW, look?.shadowAlpha ?? 0.9);
	canvas.paint(outline, INK);
	paintFace(canvas, face, word.seed, look?.face ?? WHITE);
	return canvas;
}

// Cut-paper face: white (tinted at runtime) or a baked colour, with a faint fibre grain.
function paintFace(canvas, face, seed, color = WHITE, grain = 0.06, scale = 9) {
	const { w, px } = canvas;
	for (let i = 0; i < face.length; i++) {
		const a = Math.min(1, face[i]);
		if (a <= 0) continue;
		const k = 1 - grain + grain * (fbm2((i % w) / scale, Math.floor(i / w) / scale, seed, 3) * 0.5 + 0.5);
		const o = i * 4;
		const da = px[o + 3];
		const outA = a + da * (1 - a);
		for (let c = 0; c < 3; c++) {
			px[o + c] = ((color[c] / 255) * k * a + px[o + c] * da * (1 - a)) / outA;
		}
		px[o + 3] = outA;
	}
}

// ---------------------------------------------------------------------------------------------
// Map signs: a crooked painted paper banner with swallow-tail ends, fold creases, an ink edge, an
// ink plate dropped under it and two nails; the lines of lettering centred on it.

function signLayout(sign) {
	const lines = sign.lines.map((line, k) => {
		const word = { name: sign.name, text: line.text, cap: line.cap, seed: sign.seed * 10 + k, tilt: line.tilt, forms: 2 };
		const shape = layout(word);
		return { line, word, shape, ink: shape.w - 2 * ((STROKE / 2 + SHADOW_DROP + 0.16) * line.cap) };
	});
	const main = sign.lines[sign.lines.length - 1].cap;
	const gap = 0.22 * main;
	const lineH = (l) => l.line.cap * (1 + STROKE + 2 * OUTLINE + 0.12);
	const textH = lines.reduce((sum, l) => sum + lineH(l), 0) + gap * (lines.length - 1);
	const textW = Math.max(...lines.map((l) => l.ink));
	const tail = Math.round(main * 0.8); // each swallow-tail end
	const padX = Math.round(main * 0.3);
	const padY = Math.round(main * 0.42);
	const M = 18; // room for the plate drop, the wobble and the nails
	const bw = Math.ceil(textW + 2 * (padX + tail));
	const bh = Math.ceil(textH + 2 * padY);
	const W = bw + 2 * M;
	const Hh = bh + 2 * M;
	const x0 = M;
	const x1 = M + bw;
	const y0 = M;
	const y1 = M + bh;
	const mid = (y0 + y1) / 2;
	const notch = tail * 0.95;
	// Crooked: the top edge rises to the right, the bottom sags a little on the left.
	const corners = [
		[x0, y0 + 7],
		[x1, y0],
		[x1 - notch, mid + 2],
		[x1, y1 - 3],
		[x0, y1 + 1],
		[x0 + notch, mid - 1],
	];
	const poly = [];
	for (let k = 0; k < corners.length; k++) {
		const a = corners[k];
		const b = corners[(k + 1) % corners.length];
		const n = Math.max(2, Math.round(Math.hypot(b[0] - a[0], b[1] - a[1]) / 6));
		for (let s = 0; s < n; s++) poly.push([a[0] + ((b[0] - a[0]) * s) / n, a[1] + ((b[1] - a[1]) * s) / n]);
	}
	const edge = wobble(poly, 2.4, sign.seed, 0.09);
	let y = y0 + padY;
	const placed = lines.map((l) => {
		const h = lineH(l);
		const cy = y + h / 2;
		y += h + gap;
		return { ...l, cx: (x0 + x1) / 2, cy };
	});
	const folds = [
		[[x0 + tail, y0 + 9], [x0 + tail - 2, y1 - 6]],
		[[x1 - tail, y0 + 6], [x1 - tail + 2, y1 - 8]],
	];
	const nails = [
		[x0 + tail + 16, y0 + 18],
		[x1 - tail - 16, y0 + 15],
	];
	return { w: W, h: Hh, H: main, edge, placed, folds, nails };
}

const SIGN_LOOK = { shadow: PAPER_LINE, shadowAlpha: 0.95 };

function renderSign(sign, s) {
	const { w, h } = s;
	const canvas = new Canvas(w, h);
	const plate = canvas.mask();
	fillPolygon(plate, w, h, s.edge.map(([x, y]) => [x + 6, y + 10]));
	canvas.paint(plate, SHADOW, 0.85);
	const paper = canvas.mask();
	fillPolygon(paper, w, h, s.edge);
	// Painted paper: a low fibre grain and a few broad brush passes, warmer toward the bottom (the
	// candle light below), never a flat fill.
	const { px } = canvas;
	for (let i = 0; i < paper.length; i++) {
		const a = Math.min(1, paper[i]);
		if (a <= 0) continue;
		const x = i % w;
		const y = Math.floor(i / w);
		const fibre = fbm2(x / 7, y / 7, s.H + 3, 3) * 0.5 + 0.5;
		const wash = fbm2(x / 90, y / 22, s.H + 9, 3) * 0.5 + 0.5;
		const k = 0.9 + 0.05 * fibre + 0.05 * wash;
		const warm = (y / h) * 0.05;
		const col = [PAPER[0] * k, PAPER[1] * (k - warm * 0.4), PAPER[2] * (k - warm)];
		const o = i * 4;
		const da = px[o + 3];
		const outA = a + da * (1 - a);
		for (let c = 0; c < 3; c++) px[o + c] = ((col[c] / 255) * a + px[o + c] * da * (1 - a)) / outA;
		px[o + 3] = outA;
	}
	const creases = canvas.mask();
	for (const fold of s.folds) strokePath(creases, w, h, densify(fold).map(([x, y]) => [x, y]), () => 3, false);
	canvas.paint(creases, PAPER_SHADE, 0.9);
	const rim = canvas.mask();
	strokePath(rim, w, h, s.edge, brush(5, s.H), true);
	canvas.paint(rim, INK);
	for (const l of s.placed) {
		const letters = renderPng(l.word, l.shape, { ...SIGN_LOOK, face: l.line.face });
		canvas.blit(letters, Math.round(l.cx - l.shape.w / 2), Math.round(l.cy - l.shape.h / 2));
	}
	const heads = canvas.mask();
	const shine = canvas.mask();
	for (const [nx, ny] of s.nails) {
		strokePath(heads, w, h, [[nx - 0.5, ny], [nx + 0.5, ny]], () => 13, false);
		strokePath(shine, w, h, [[nx - 2.5, ny - 2.5], [nx - 2, ny - 2.5]], () => 4, false);
	}
	canvas.paint(heads, INK);
	canvas.paint(shine, CANDLE, 0.9);
	return canvas;
}

function signSvg(sign, s) {
	const d = (pts, close) => "M" + pts.map(([x, y]) => `${fmt(x)} ${fmt(y)}`).join(" L") + (close ? " Z" : "");
	const groups = s.placed.map((l) => {
		const dx = fmt(l.cx - l.shape.w / 2);
		const dy = fmt(l.cy - l.shape.h / 2);
		const paths = l.shape.strokes.map((k) => `<path d="${d(k.pts)}"/>`).join("");
		const H = l.line.cap;
		return [
			`<g transform="translate(${dx} ${dy})" fill="none" stroke-linecap="round" stroke-linejoin="round">`,
			`<g stroke="${hex(INK)}" stroke-width="${fmt((STROKE + 2 * OUTLINE) * H)}">${paths}</g>`,
			`<g stroke="${hex(l.line.face)}" stroke-width="${fmt(STROKE * H)}">${paths}</g>`,
			`</g>`,
		].join("");
	});
	return [
		`<svg xmlns="http://www.w3.org/2000/svg" width="${s.w}" height="${s.h}" viewBox="0 0 ${s.w} ${s.h}">`,
		`<title>${sign.text}</title>`,
		`<desc>SPOOKSIDE map sign, generated by tools/ui-art/lettering.mjs. Baked colours (not tinted).</desc>`,
		`<path d="${d(s.edge, true)}" fill="${hex(SHADOW)}" fill-opacity="0.85" transform="translate(6 10)"/>`,
		`<path d="${d(s.edge, true)}" fill="${hex(PAPER)}" stroke="${hex(INK)}" stroke-width="5" stroke-linejoin="round"/>`,
		...groups,
		...s.nails.map(([x, y]) => `<circle cx="${fmt(x)}" cy="${fmt(y)}" r="6.5" fill="${hex(INK)}"/>`),
		`</svg>`,
		"",
	].join("\n");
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
		canvas.blit(r.canvas, gap, y, r.baked ? WHITE : tints[k % tints.length]);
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
// does for the UI textures: regenerating never forgets an upload. But an id belongs to the image
// that was uploaded: a word whose PNG changes (new letterforms, a new size) goes back to pending,
// so the old upload is never shown as the new art.
const previous = existsSync(join(OUT, "lettering.json"))
	? JSON.parse(readFileSync(join(OUT, "lettering.json"), "utf8"))
	: null;
const known = new Map((previous?.assets ?? []).map((a) => [a.name, a]));
const reset = [];
function upload(name, file, png) {
	const prior = known.get(name);
	const path = join(OUT, file);
	const same = existsSync(path) && readFileSync(path).equals(png);
	if (prior && prior.id !== 0 && !same) reset.push(name);
	return same && prior ? { id: prior.id, status: prior.status } : { id: 0, status: "pending-upload" };
}
for (const word of WORDS) {
	const r = render(word);
	rendered.push(r);
	const png = r.canvas.png();
	files.set(`${word.name}.png`, png);
	files.set(`${word.name}.svg`, Buffer.from(svgFor(word, r.shape)));
	entries.push({
		name: word.name,
		text: word.text,
		file: `${word.name}.png`,
		svg: `${word.name}.svg`,
		size: [r.shape.w, r.shape.h],
		capHeight: word.cap,
		...upload(word.name, `${word.name}.png`, png),
		use: word.use,
	});
}
const signs = [];
for (const sign of SIGNS) {
	const shape = signLayout(sign);
	if (shape.w > 1024 || shape.h > 1024) throw new Error(`${sign.name} is ${shape.w}x${shape.h}, over 1024`);
	const canvas = renderSign(sign, shape);
	signs.push({ shape, canvas, baked: true });
	const png = canvas.png();
	files.set(`${sign.name}.png`, png);
	files.set(`${sign.name}.svg`, Buffer.from(signSvg(sign, shape)));
	entries.push({
		name: sign.name,
		text: sign.text,
		file: `${sign.name}.png`,
		svg: `${sign.name}.svg`,
		size: [shape.w, shape.h],
		capHeight: shape.H,
		baked: true,
		...upload(sign.name, `${sign.name}.png`, png),
		use: sign.use,
	});
}
files.set("preview/lettering_sheet.png", sheet([...rendered, ...signs]).png());
const manifest = {
	$comment:
		"Generated by tools/ui-art/lettering.mjs. id 0 = pending upload (no upload without the owner's approval); a word whose image changes goes back to 0. Word faces are white: tint with ImageColor3; `baked` signs carry their own colours. Sizes are source pixels (2x art). Runtime registry: src/shared/UX/Lettering.luau.",
	style: "SPOOKSIDE display lettering: chunky, crooked, slightly bubbly, hand-cut; ink outline and drop shadow",
	generator: "tools/ui-art/lettering.mjs",
	assets: entries,
};
files.set("lettering.json", Buffer.from(JSON.stringify(manifest, null, "\t") + "\n"));

const problems = [];
// The registry must name exactly the manifest's words, at the manifest's sizes and ids.
if (existsSync(REGISTRY)) {
	const source = readFileSync(REGISTRY, "utf8");
	const named = new Set([...source.matchAll(/name = "([a-z0-9_]+)"/g)].map((m) => m[1]));
	for (const e of entries) if (!named.has(e.name)) problems.push(`Lettering.luau: no entry for ${e.name}`);
	for (const n of named) if (!entries.some((e) => e.name === n)) problems.push(`Lettering.luau: ${n} is not in lettering.json`);
	const listed = new Map(
		[...source.matchAll(/name = "([a-z0-9_]+)",\s*text = "[^"]*",\s*id = (\d+),\s*w = (\d+),\s*h = (\d+)/g)].map((m) => [
			m[1],
			{ id: Number(m[2]), w: Number(m[3]), h: Number(m[4]) },
		]),
	);
	for (const e of entries) {
		const r = listed.get(e.name);
		if (!r) problems.push(`Lettering.luau: ${e.name} has no id/w/h`);
		else {
			if (r.w !== e.size[0] || r.h !== e.size[1])
				problems.push(`Lettering.luau: ${e.name} is ${r.w}x${r.h}, lettering.json says ${e.size.join("x")}`);
			if (r.id !== e.id) problems.push(`Lettering.luau: ${e.name} id ${r.id}, lettering.json says ${e.id}`);
		}
	}
} else {
	problems.push("src/shared/UX/Lettering.luau is missing");
}
if (reset.length > 0) console.log(`lettering: changed art, back to pending upload: ${reset.join(", ")}`);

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
