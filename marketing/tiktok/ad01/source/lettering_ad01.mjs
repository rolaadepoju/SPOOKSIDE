// SPOOKSIDE TikTok Ad #1 lettering: the ad's words in SPOOKSIDE's own display letterforms
// (the same skeletons, brush, ink outline and dropped shadow as tools/ui-art/lettering.mjs and the
// 2026-10-15 ad's lettering_ad.mjs), drawn large for a 1080x1920 frame. Adds "?" and "." glyphs.
//
// Usage: node marketing/tiktok/ad01/source/lettering_ad01.mjs
// Output: marketing/tiktok/ad01/source/lettering/<name>.png (+ preview sheet)

import { mkdirSync, writeFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

const here = dirname(fileURLToPath(import.meta.url));
const root = resolve(here, "..", "..", "..", "..");
const { Canvas, fbm2, noise1, rng, spline, strokePath } = await import(
	pathToFileURL(join(root, "tools", "ui-art", "raster.mjs")).href
);
const OUT = join(here, "lettering");

const INK = [27, 22, 38]; // Theme.palette.ink
const SHADOW = [14, 16, 24];
const NIGHT = [21, 24, 39];
const BONE = [243, 233, 214];
const CANDLE = [246, 197, 94];

const STROKE = 0.25;
const OUTLINE = 0.075;
const SHADOW_DROP = 0.075;
const TRACKING = 0.1;
const SPACE = 0.42;
const KERN = { T: -0.07, Y: -0.05, V: -0.04, A: -0.025, ".": -0.06, "?": -0.02 };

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
	Y: { w: 0.7, s: [[[0, 0], [0.35, 0.52], [0.7, 0]], [[0.35, 0.52], [0.35, 1]]] },
	"?": {
		w: 0.5,
		s: [
			curve([[0.0, 0.2], [0.1, 0.04], [0.28, 0], [0.46, 0.08], [0.5, 0.25], [0.4, 0.4], [0.26, 0.5], [0.24, 0.66]]),
			[[0.24, 0.99], [0.24, 1]],
		],
	},
	".": { w: 0, s: [[[0, 0.99], [0, 1]]] },
};

// cap = cap height in source pixels. Large: these are scaled down into a 1080-wide frame.
const WORDS = [
	{ name: "who_are_you", face: BONE, text: "WHO ARE YOU", cap: 170, seed: 101, tilt: 1.15 },
	{ name: "picking", face: CANDLE, text: "PICKING?", cap: 230, seed: 102, tilt: 1.2 },
	{ name: "keep_the_pumpkin", face: BONE, text: "KEEP THE PUMPKIN.", cap: 120, seed: 103, tilt: 0.9 },
	{ name: "drops_this_week", face: CANDLE, text: "DROPS THIS WEEK", cap: 120, seed: 104, tilt: 0.9 },
	{ name: "spookside", face: BONE, text: "SPOOKSIDE", cap: 220, seed: 11, tilt: 1 },
];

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
const expand = (stroke) => (Array.isArray(stroke) ? densify(stroke) : spline(stroke.curve, 6));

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
		flip = random() < 0.78 ? -flip : flip;
		const lift = (random() - 0.5) * 0.12 * word.tilt;
		const scale = 0.95 + random() * 0.1;
		const cx = x + glyph.w / 2;
		const cos = Math.cos(rot);
		const sin = Math.sin(rot);
		glyph.s.forEach((stroke, k) => {
			const seed = word.seed * 1000 + index * 37 + k;
			const pts = expand(stroke).map(([gx, gy], i) => {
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

const brush = (base, seed) => (t) => base * (0.95 + 0.1 * (noise1(t * 3, seed) * 0.5 + 0.5));

function renderWord(word) {
	const shape = layout(word);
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
	const { px } = canvas;
	for (let i = 0; i < face.length; i++) {
		const a = Math.min(1, face[i]);
		if (a <= 0) continue;
		const k = 0.94 + 0.06 * (fbm2((i % w) / 9, Math.floor(i / w) / 9, word.seed, 3) * 0.5 + 0.5);
		const o = i * 4;
		const da = px[o + 3];
		const outA = a + da * (1 - a);
		for (let c = 0; c < 3; c++) {
			px[o + c] = ((word.face[c] / 255) * k * a + px[o + c] * da * (1 - a)) / outA;
		}
		px[o + 3] = outA;
	}
	return { shape, canvas };
}

mkdirSync(OUT, { recursive: true });
const rendered = [];
for (const word of WORDS) {
	const r = renderWord(word);
	rendered.push(r);
	writeFileSync(join(OUT, `${word.name}.png`), r.canvas.png());
	console.log(`${word.name}.png ${r.shape.w}x${r.shape.h}`);
}
const gap = 24;
const sw = Math.max(...rendered.map((r) => r.shape.w)) + gap * 2;
const sh = rendered.reduce((sum, r) => sum + r.shape.h, 0) + gap * (rendered.length + 1);
const sheet = new Canvas(sw, sh);
sheet.fill(NIGHT);
let y = gap;
for (const r of rendered) {
	sheet.blit(r.canvas, gap, y);
	y += r.shape.h + gap;
}
writeFileSync(join(OUT, "preview_sheet.png"), sheet.png());
console.log("wrote", OUT);
