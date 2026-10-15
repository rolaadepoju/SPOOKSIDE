// Generates SPOOKSIDE's authored runtime UI texture set (Midnight Paper & Ink) as PNGs in
// assets/ui/ and the manifest assets/ui/ui_art.json that maps each file to its rbxassetid slot.
//
// Everything is drawn here from code (tools/ui-art/raster.mjs: seeded noise, brush strokes, torn
// outlines): no web, Toolbox or AI-generated art. One hand-inked language across the set: a single
// ink colour, brush edges that swell and break like a dip pen, torn deckle on paper, wax and rubber
// stamp textures. Faces are drawn white where the runtime tints them (ImageColor3 multiplies), so
// one texture serves paper, candle and shade materials; the night sheet is baked in its colours.
//
// Nothing is uploaded. Each manifest entry keeps `id: 0` and `status: "pending-upload"` until the
// user approves an upload; then the ids go into the manifest AND src/client/UI/Ink/Art.luau (the
// one runtime registry; tools/tests/ui-static-checks.mjs rule 12 keeps the two in step). While an
// id is 0 the runtime keeps the TEMP Ink/Shapes rendering.
//
// Usage: node tools/ui-art/generate.mjs [--check]
//   --check  regenerate in memory and fail if any PNG or the manifest differs from what is on disk.

import { mkdirSync, readFileSync, writeFileSync, existsSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import {
	Canvas,
	fbm1,
	fbm2,
	fillPolygon,
	hash1,
	maxInto,
	multiply,
	noise2,
	rng,
	roundedRect,
	spline,
	strokePath,
	subtract,
	wobble,
} from "./raster.mjs";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "..", "..");
const OUT = join(root, "assets", "ui");
const CHECK = process.argv.includes("--check");

const INK = [27, 22, 38]; // Theme.palette.ink
const WHITE = [255, 255, 255];
const MOON_BASE = [21, 24, 39];
const MOON_LINE = [58, 66, 96];
const PAPER = [239, 227, 202];
const CANDLE = [246, 197, 94];
const BONE = [243, 233, 214];
const DEEP = [14, 16, 24];

const clamp01 = (v) => Math.max(0, Math.min(1, v));

// ---------------------------------------------------------------------------------------------
// Shared hand-inked helpers

// A torn outline around a rounded rect: low-frequency drift plus a fine fibrous jag. `sides`
// scales the tear per edge normal ({x, y}): a slip tears top and bottom, a sheet all round.
function tornOutline(x, y, w, h, r, seed, o = {}) {
	const amp = o.amp ?? 3;
	const jag = o.jag ?? 1.1;
	const freq = o.freq ?? 0.07;
	const sx = o.sides?.x ?? 1;
	const sy = o.sides?.y ?? 1;
	const pts = roundedRect(x, y, w, h, r, 1.2);
	return pts.map((p, k) => {
		const scale = Math.abs(p.nx) * sx + Math.abs(p.ny) * sy;
		const off =
			scale * (amp * fbm1(k * 1.2 * freq, seed, 4) + jag * (hash1(k, seed + 7) * 2 - 1) * 0.7) -
			(o.inset ?? 0);
		return [p.x + p.nx * off, p.y + p.ny * off];
	});
}

// A dip-pen width along a stroke: swells and thins, never constant.
function penWidth(base, seed, swing = 0.35, freq = 9) {
	return (t) => base * (1 + swing * fbm1(t * freq, seed, 3));
}

// Dry-brush: the ink skips on the paper tooth (holes where the noise peaks).
function dryBrush(mask, w, seed, strength = 0.55, scale = 3.2) {
	multiply(
		mask,
		(x, y) => {
			const n = fbm2(x / scale, y / scale, seed, 3);
			return n > 0.32 ? 1 - strength * clamp01((n - 0.32) / 0.25) : 1;
		},
		w,
	);
}

// Paper mottling multiplied into a face (shows through any tint).
function mottle(canvas, seed, depth = 0.06) {
	canvas.shade((x, y) => 1 - depth * (0.5 + 0.5 * fbm2(x / 38, y / 38, seed, 4)) - 0.025 * Math.max(0, noise2(x / 1.7, y / 1.7, seed + 3)));
}

// Short loose fibres poking out of a torn edge.
function fibres(canvas, outline, seed, count, color, alpha = 0.85) {
	const r = rng(seed);
	const m = canvas.mask();
	for (let k = 0; k < count; k++) {
		const i = Math.floor(r() * outline.length);
		const p = outline[i];
		const q = outline[(i + 2) % outline.length];
		const tx = q[0] - p[0];
		const ty = q[1] - p[1];
		const l = Math.hypot(tx, ty) || 1;
		const nx = ty / l;
		const ny = -tx / l;
		const len = 1.5 + r() * 3.5;
		const bend = (r() - 0.5) * 2;
		strokePath(
			m,
			canvas.w,
			canvas.h,
			[p, [p[0] - nx * len * 0.5 + bend, p[1] - ny * len * 0.5 - bend], [p[0] - nx * len + bend, p[1] - ny * len]],
			() => 0.9,
		);
	}
	canvas.paint(m, color, alpha);
}

// Signed distance to a rounded box (negative inside).
function sdRoundBox(px, py, cx, cy, hw, hh, r) {
	const qx = Math.abs(px - cx) - (hw - r);
	const qy = Math.abs(py - cy) - (hh - r);
	return Math.hypot(Math.max(qx, 0), Math.max(qy, 0)) + Math.min(Math.max(qx, qy), 0) - r;
}

// ---------------------------------------------------------------------------------------------
// Frames (9-slice)

function paperFace({ w, h, inset, r, seed, edge = 5, tear = {}, edgeAlpha = 1, fibresCount = 70 }) {
	const c = new Canvas(w, h);
	const outline = tornOutline(inset, inset, w - inset * 2, h - inset * 2, r, seed, tear);
	const fill = c.mask();
	fillPolygon(fill, w, h, outline);
	c.paint(fill, WHITE);
	mottle(c, seed + 1);
	fibres(c, outline, seed + 2, fibresCount, WHITE);
	const line = c.mask();
	strokePath(line, w, h, wobble(outline, 0.6, seed + 3, 0.08), penWidth(edge, seed + 4), true);
	dryBrush(line, w, seed + 5, 0.45);
	c.paint(line, INK, edgeAlpha);
	return c;
}

function plateSilhouette({ w, h, inset, r, seed, tear = {} }) {
	const c = new Canvas(w, h);
	const outline = tornOutline(inset, inset, w - inset * 2, h - inset * 2, r, seed, tear);
	const fill = c.mask();
	fillPolygon(fill, w, h, outline);
	c.paint(fill, WHITE);
	return c;
}

function nightSheet() {
	const w = 256;
	const h = 256;
	const c = new Canvas(w, h);
	const outline = tornOutline(14, 14, 228, 228, 22, 4101, { amp: 2.2, jag: 0.8 });
	const fill = c.mask();
	fillPolygon(fill, w, h, outline);
	c.paint(fill, MOON_BASE, 0.96);
	// Faint moon grain on the night paper.
	const grain = c.mask();
	for (let i = 0; i < grain.length; i++) {
		const x = i % w;
		const y = Math.floor(i / w);
		grain[i] = fill[i] * 0.09 * clamp01(fbm2(x / 2.2, y / 2.2, 4102, 2) * 2);
	}
	c.paint(grain, MOON_LINE);
	const line = c.mask();
	strokePath(line, w, h, wobble(outline, 0.5, 4103), penWidth(4, 4104), true);
	dryBrush(line, w, 4105, 0.35);
	c.paint(line, MOON_LINE);
	// An inner ruled border, drawn by hand a little off the edge.
	const inner = tornOutline(26, 26, 204, 204, 14, 4106, { amp: 0.8, jag: 0.2 });
	const rule = c.mask();
	strokePath(rule, w, h, wobble(inner, 0.7, 4107), penWidth(2, 4108, 0.5), true);
	dryBrush(rule, w, 4109, 0.7, 2.4);
	c.paint(rule, MOON_LINE, 0.55);
	return c;
}

// Button plates: one silhouette, four inked states.
const BTN = { w: 192, h: 128, inset: 12, r: 20 };

function buttonPlate(state) {
	const { w, h, inset, r } = BTN;
	const seed = 5200;
	const c = new Canvas(w, h);
	const outline = tornOutline(inset, inset, w - inset * 2, h - inset * 2, r, seed, { amp: 1.6, jag: 0.5 });
	const fill = c.mask();
	fillPolygon(fill, w, h, outline);
	c.paint(fill, WHITE);
	mottle(c, seed + 1, 0.05);
	if (state === "press") {
		// Pressed into the plate: the top lip throws an ink shadow inside.
		c.shade((x, y) => 1 - 0.2 * clamp01(1 - (y - inset) / 26));
	}
	if (state === "disabled") {
		c.shade(() => 0.84);
		const hatch = c.mask();
		for (let k = -h; k < w; k += 11) {
			strokePath(hatch, w, h, wobble(spline([[k, h], [k + h, 0]], 8), 0.6, seed + k), () => 1.6);
		}
		for (let i = 0; i < hatch.length; i++) hatch[i] *= fill[i];
		c.paint(hatch, INK, 0.13);
	}
	const base = { rest: 5, hover: 7, press: 8, disabled: 4 }[state];
	if (state === "hover") {
		// Ink bleeding into the paper around a heavier line.
		const bleed = c.mask();
		strokePath(bleed, w, h, outline, () => 15, true);
		for (let i = 0; i < bleed.length; i++) bleed[i] *= fill[i] * 0.22;
		c.paint(bleed, INK);
	}
	const line = c.mask();
	strokePath(line, w, h, wobble(outline, 0.5, seed + 3), penWidth(base, seed + 4, 0.3), true);
	dryBrush(line, w, seed + 5, state === "disabled" ? 0.9 : 0.35, state === "disabled" ? 2.4 : 3.2);
	c.paint(line, INK, state === "disabled" ? 0.6 : 1);
	return c;
}

function tabIndex() {
	const w = 160;
	const h = 112;
	const seed = 5600;
	const c = new Canvas(w, h);
	// The tab's bottom runs past the canvas: it tucks under the ticket.
	const outline = tornOutline(10, 10, 140, 130, 18, seed, { amp: 1.5, jag: 0.5 });
	const fill = c.mask();
	fillPolygon(fill, w, h, outline);
	c.paint(fill, WHITE);
	mottle(c, seed + 1, 0.05);
	const line = c.mask();
	strokePath(line, w, h, wobble(outline, 0.5, seed + 2), penWidth(5, seed + 3), true);
	dryBrush(line, w, seed + 4, 0.35);
	c.paint(line, INK);
	return c;
}

function tabPlate() {
	const c = new Canvas(160, 112);
	const m = c.mask();
	fillPolygon(m, 160, 112, tornOutline(10, 10, 140, 130, 18, 5650, { amp: 1.5, jag: 0.5 }));
	c.paint(m, WHITE);
	return c;
}

function slipTorn() {
	return paperFace({
		w: 256,
		h: 128,
		inset: 14,
		r: 4,
		seed: 5800,
		edge: 3.5,
		tear: { amp: 4.5, jag: 1.6, freq: 0.11, sides: { x: 0.15, y: 1 } },
		fibresCount: 90,
	});
}

function stampFrame() {
	const w = 192;
	const h = 96;
	const seed = 6100;
	const c = new Canvas(w, h);
	const outline = tornOutline(8, 8, 176, 80, 12, seed, { amp: 0.8, jag: 0.3 });
	const fill = c.mask();
	fillPolygon(fill, w, h, outline);
	c.paint(fill, WHITE);
	mottle(c, seed + 1, 0.08);
	const border = c.mask();
	strokePath(border, w, h, wobble(outline, 0.6, seed + 2), penWidth(7, seed + 3, 0.2), true);
	const innerLine = tornOutline(19, 19, 154, 58, 6, seed + 4, { amp: 0.6, jag: 0.2 });
	strokePath(border, w, h, wobble(innerLine, 0.5, seed + 5), penWidth(3, seed + 6, 0.3), true);
	// Rubber-stamp distress: the pad never inks evenly.
	dryBrush(border, w, seed + 7, 0.85, 2.2);
	c.paint(border, INK);
	return c;
}

function focusMat() {
	const w = 224;
	const h = 160;
	const c = new Canvas(w, h);
	const glow = c.mask();
	const crisp = c.mask();
	for (let y = 0; y < h; y++) {
		for (let x = 0; x < w; x++) {
			const d = sdRoundBox(x + 0.5, y + 0.5, w / 2, h / 2, w / 2 - 34, h / 2 - 34, 24);
			const i = y * w + x;
			glow[i] = d > 0 ? 0.62 * Math.exp(-((d / 13) ** 2)) : 0.62 * Math.exp(-((d / 5) ** 2));
			// A hand-drawn candle line: wobbling width along the edge.
			const wob = 3 + 0.9 * fbm2(x / 14, y / 14, 7001, 2);
			crisp[i] = clamp01(wob - Math.abs(d) + 0.5);
		}
	}
	c.paint(glow, WHITE);
	c.paint(crisp, WHITE);
	return c;
}

// ---------------------------------------------------------------------------------------------
// Round pieces

function sealWax() {
	const w = 256;
	const h = 256;
	const seed = 6500;
	const c = new Canvas(w, h);
	const cx = 128;
	const cy = 128;
	const r = rng(seed);
	const lobes = Array.from({ length: 5 }, () => [r() * Math.PI * 2, 6 + r() * 9]);
	const blob = [];
	for (let k = 0; k < 360; k++) {
		const a = (k / 360) * Math.PI * 2;
		let rad = 98 + 6 * fbm1(k * 0.05, seed + 1, 4);
		for (const [la, lh] of lobes) {
			const d = Math.atan2(Math.sin(a - la), Math.cos(a - la));
			rad += lh * Math.exp(-((d / 0.13) ** 2));
		}
		blob.push([cx + Math.cos(a) * rad, cy + Math.sin(a) * rad]);
	}
	const fill = c.mask();
	fillPolygon(fill, w, h, blob);
	c.paint(fill, WHITE);
	// Wax depth: darker towards the squashed rim, a pressed ring around the face.
	c.shade((x, y) => {
		const d = Math.hypot(x - cx, y - cy);
		const rim = clamp01((d - 74) / 30);
		const ring = Math.exp(-(((d - 72) / 4.5) ** 2));
		return (1 - 0.2 * rim) * (1 - 0.26 * ring) * (1 - 0.04 * (0.5 + 0.5 * fbm2(x / 20, y / 20, seed + 2, 3)));
	});
	const hi = c.mask();
	strokePath(hi, w, h, spline(Array.from({ length: 7 }, (_, k) => {
		const a = -2.5 + k * 0.22;
		return [cx + Math.cos(a) * 62, cy + Math.sin(a) * 62];
	}), 8), penWidth(5, seed + 3, 0.5));
	c.paint(hi, WHITE, 0.55);
	const line = c.mask();
	strokePath(line, w, h, wobble(blob, 0.5, seed + 4), penWidth(4.5, seed + 5), true);
	dryBrush(line, w, seed + 6, 0.35);
	c.paint(line, INK);
	return c;
}

function dialCandleRing() {
	const w = 256;
	const h = 256;
	const seed = 6800;
	const c = new Canvas(w, h);
	const cx = 128;
	const cy = 128;
	const ring = [];
	for (let k = 0; k < 240; k++) {
		const a = (k / 240) * Math.PI * 2;
		const rad = 100 + 1.2 * fbm1(k * 0.08, seed, 3);
		ring.push([cx + Math.cos(a) * rad, cy + Math.sin(a) * rad]);
	}
	const m = c.mask();
	strokePath(m, w, h, ring, penWidth(11, seed + 1, 0.25, 14), true);
	// Twelve small flames ride the rim; twelve o'clock carries the tallest.
	for (let i = 0; i < 12; i++) {
		const a = -Math.PI / 2 + (i / 12) * Math.PI * 2;
		const tall = i === 0 ? 22 : 13;
		const base = 106;
		const ux = Math.cos(a);
		const uy = Math.sin(a);
		const vx = -uy;
		const vy = ux;
		const half = i === 0 ? 7 : 5;
		const lean = (hash1(i, seed + 2) - 0.5) * 3;
		const pts = spline(
			[
				[cx + ux * base + vx * half, cy + uy * base + vy * half],
				[cx + ux * (base + tall * 0.45) + vx * half * 0.9, cy + uy * (base + tall * 0.45) + vy * half * 0.9],
				[cx + ux * (base + tall) + vx * lean, cy + uy * (base + tall) + vy * lean],
				[cx + ux * (base + tall * 0.45) - vx * half * 0.9, cy + uy * (base + tall * 0.45) - vy * half * 0.9],
				[cx + ux * base - vx * half, cy + uy * base - vy * half],
			],
			10,
			true,
		);
		fillPolygon(m, w, h, pts);
	}
	dryBrush(m, w, seed + 3, 0.3, 3);
	c.paint(m, WHITE);
	return c;
}

function glowSoft() {
	const w = 128;
	const c = new Canvas(w, w);
	const m = c.mask();
	for (let y = 0; y < w; y++)
		for (let x = 0; x < w; x++) {
			const d = Math.hypot(x + 0.5 - 64, y + 0.5 - 64) / 60;
			m[y * w + x] = clamp01(Math.exp(-((d / 0.5) ** 2)) - 0.02);
		}
	c.paint(m, WHITE);
	return c;
}

// ---------------------------------------------------------------------------------------------
// Overlays and motion sprites

function paperGrain() {
	const w = 256;
	const c = new Canvas(w, w);
	const m = c.mask();
	for (let y = 0; y < w; y++)
		for (let x = 0; x < w; x++) {
			const tooth = clamp01(fbm2(x / 4, y / 4, 7101, 3, 64) * 1.6);
			const cloud = 0.5 + 0.5 * fbm2(x / 32, y / 32, 7102, 3, 8);
			m[y * w + x] = 0.05 * cloud + 0.12 * tooth;
		}
	// Fibres, wrapped at the edges so the tile is seamless.
	const r = rng(7103);
	for (let k = 0; k < 140; k++) {
		const x = r() * w;
		const y = r() * w;
		const a = r() * Math.PI;
		const len = 6 + r() * 16;
		const pts = spline(
			[
				[x, y],
				[x + Math.cos(a) * len * 0.5 + (r() - 0.5) * 4, y + Math.sin(a) * len * 0.5 + (r() - 0.5) * 4],
				[x + Math.cos(a) * len, y + Math.sin(a) * len],
			],
			8,
		);
		for (const [ox, oy] of [[0, 0], [-w, 0], [w, 0], [0, -w], [0, w], [-w, -w], [w, w], [-w, w], [w, -w]]) {
			const f = c.mask();
			strokePath(f, w, w, pts.map(([px, py]) => [px + ox, py + oy]), () => 0.9);
			for (let i = 0; i < m.length; i++) m[i] = Math.max(m[i], f[i] * 0.22);
		}
	}
	c.paint(m, INK);
	return c;
}

function wipeInk() {
	const w = 512;
	const h = 128;
	const c = new Canvas(w, h);
	const m = c.mask();
	for (let y = 0; y < h; y++) {
		const edge = 392 + 34 * fbm1(y * 0.045, 7201, 4) + 10 * fbm1(y * 0.4, 7202, 2);
		for (let x = 0; x < w; x++) {
			// Streaks: the brush drags long thin hairs past its edge.
			const hair = fbm2(x / 60, y / 1.4, 7203, 3);
			const reach = edge + 70 * clamp01(hair * 1.8);
			const cov = x < edge ? 1 : clamp01((reach - x) / 26) * clamp01(hair * 2.4);
			m[y * w + x] = cov;
		}
	}
	dryBrush(m, w, 7204, 0.25, 2.6);
	c.paint(m, INK);
	return c;
}

// ---------------------------------------------------------------------------------------------
// Icons: 128 px, white brush strokes (tinted by the runtime), one pen for all

const ICON = 128;
const PEN = 10;

function iconCanvas() {
	return new Canvas(ICON, ICON);
}

// Straight runs with slightly softened corners (boxes: the locker, the lock body, the candle).
function densify(points, closed) {
	const out = [];
	const n = points.length;
	const spans = closed ? n : n - 1;
	for (let i = 0; i < spans; i++) {
		const a = points[i];
		const b = points[(i + 1) % n];
		const steps = Math.max(2, Math.round(Math.hypot(b[0] - a[0], b[1] - a[1]) / 2));
		for (let s = 0; s < steps; s++) out.push([a[0] + ((b[0] - a[0]) * s) / steps, a[1] + ((b[1] - a[1]) * s) / steps]);
	}
	if (!closed) out.push([...points[n - 1]]);
	return out;
}

function brush(c, mask, points, seed, o = {}) {
	const path = o.straight ? densify(points, o.closed ?? false) : spline(points, o.per ?? 14, o.closed ?? false);
	const pts = wobble(path, o.wobble ?? 0.7, seed, 0.06);
	const base = o.width ?? PEN;
	const taper = o.closed ? () => 1 : (t) => 0.62 + 0.38 * Math.pow(Math.sin(Math.PI * Math.min(1, Math.max(0, t))), 0.45);
	strokePath(mask, c.w, c.h, pts, (t) => base * taper(t) * (1 + 0.18 * fbm1(t * 7, seed + 1, 2)), o.closed ?? false);
}

function solid(c, mask, points, o = {}) {
	fillPolygon(mask, c.w, c.h, spline(points, o.per ?? 12, true));
}

function circlePts(cx, cy, r, n = 10, start = 0) {
	return Array.from({ length: n }, (_, k) => {
		const a = start + (k / n) * Math.PI * 2;
		return [cx + Math.cos(a) * r, cy + Math.sin(a) * r];
	});
}

function finishIcon(c, mask, seed) {
	dryBrush(mask, c.w, seed, 0.25, 2.8);
	c.paint(mask, WHITE);
	return c;
}

const ICONS = {
	locker(c, m) {
		brush(c, m, [[38, 20], [90, 18], [93, 106], [35, 107]], 1, { closed: true, straight: true });
		brush(c, m, [[64, 22], [64.5, 104]], 2, { width: 8 });
		solid(c, m, circlePts(56, 64, 4.5, 8));
		solid(c, m, circlePts(72, 64, 4.5, 8));
		brush(c, m, [[40, 108], [40, 118]], 3, { width: 8 });
		brush(c, m, [[88, 108], [88, 118]], 4, { width: 8 });
	},
	rewards(c, m) {
		brush(c, m, circlePts(64, 48, 25, 12, -1.2), 10, { closed: true });
		brush(c, m, circlePts(64, 48, 11, 8, 0.4), 11, { closed: true, width: 7 });
		brush(c, m, [[50, 70], [40, 112], [52, 104], [58, 114]], 12, { width: 9 });
		brush(c, m, [[78, 70], [88, 112], [76, 104], [70, 114]], 13, { width: 9 });
	},
	profile(c, m) {
		brush(c, m, circlePts(64, 42, 19, 10, -0.9), 20, { closed: true });
		brush(c, m, [[24, 112], [32, 84], [64, 70], [96, 84], [104, 112]], 21);
	},
	ranked(c, m) {
		brush(c, m, [[24, 96], [22, 40], [46, 64], [64, 26], [82, 64], [106, 40], [104, 96]], 30, { per: 3 });
		brush(c, m, [[22, 100], [106, 100]], 31);
		solid(c, m, circlePts(64, 80, 6, 8));
		brush(c, m, [[26, 114], [102, 114]], 32, { width: 7 });
	},
	settings(c, m) {
		brush(c, m, circlePts(64, 64, 30, 14, 0.2), 40, { closed: true });
		brush(c, m, circlePts(64, 64, 11, 8, 0.6), 41, { closed: true, width: 8 });
		for (let k = 0; k < 8; k++) {
			const a = (k / 8) * Math.PI * 2 + 0.2;
			brush(c, m, [[64 + Math.cos(a) * 32, 64 + Math.sin(a) * 32], [64 + Math.cos(a) * 46, 64 + Math.sin(a) * 46]], 42 + k, { width: 12 });
		}
	},
	grab(c, m) {
		// A clawed hand reaching to grab: four fingers hooking inward over a cupped palm.
		brush(c, m, [[30, 72], [32, 100], [64, 114], [96, 100], [100, 70]], 50);
		brush(c, m, [[34, 74], [30, 46], [36, 30], [46, 34]], 51, { width: 9 });
		brush(c, m, [[52, 70], [50, 32], [56, 16], [66, 22]], 52, { width: 9 });
		brush(c, m, [[72, 70], [74, 30], [80, 18], [88, 26]], 53, { width: 9 });
		brush(c, m, [[94, 72], [100, 46], [108, 38], [114, 48]], 54, { width: 9 });
	},
	dash(c, m) {
		brush(c, m, [[60, 26], [100, 64], [60, 102]], 60, { per: 6, width: 12 });
		brush(c, m, [[18, 46], [58, 46]], 61, { width: 8 });
		brush(c, m, [[10, 64], [76, 64]], 62, { width: 9 });
		brush(c, m, [[18, 82], [58, 82]], 63, { width: 8 });
	},
	flame(c, m) {
		brush(c, m, [[64, 112], [36, 96], [32, 70], [48, 44], [56, 16], [74, 40], [86, 30], [96, 66], [92, 96]], 70, { closed: true, per: 10 });
		solid(c, m, [[64, 104], [52, 92], [54, 74], [64, 58], [70, 74], [78, 82], [76, 98]]);
	},
	candle(c, m) {
		brush(c, m, [[44, 60], [84, 58], [86, 112], [42, 113]], 80, { closed: true, straight: true });
		brush(c, m, [[44, 62], [48, 76], [54, 66]], 81, { width: 7 });
		brush(c, m, [[64, 58], [64, 46]], 82, { width: 6 });
		solid(c, m, [[64, 44], [56, 34], [60, 20], [64, 10], [70, 22], [72, 34]]);
		brush(c, m, [[30, 116], [98, 116]], 83, { width: 8 });
	},
	bell(c, m) {
		brush(c, m, [[26, 92], [38, 80], [40, 50], [64, 28], [88, 50], [90, 80], [102, 92]], 90, { per: 10 });
		brush(c, m, [[24, 94], [104, 94]], 91);
		solid(c, m, circlePts(64, 106, 8, 8));
		brush(c, m, circlePts(64, 20, 7, 8), 92, { closed: true, width: 6 });
	},
	lock(c, m) {
		brush(c, m, [[42, 58], [40, 34], [64, 18], [88, 34], [86, 58]], 100, { per: 10 });
		brush(c, m, [[30, 58], [98, 56], [100, 111], [28, 112]], 101, { closed: true, straight: true });
		solid(c, m, circlePts(64, 78, 7, 8));
		brush(c, m, [[64, 82], [64, 98]], 102, { width: 8 });
	},
	check(c, m) {
		brush(c, m, [[22, 66], [34, 74], [52, 98], [70, 66], [92, 38], [110, 22]], 110, { width: 14, per: 10 });
	},
	close(c, m) {
		brush(c, m, [[28, 26], [64, 62], [102, 104]], 120, { width: 13 });
		brush(c, m, [[100, 24], [66, 60], [26, 102]], 121, { width: 13 });
	},
	back(c, m) {
		brush(c, m, [[60, 26], [24, 62], [60, 98]], 130, { width: 13, per: 6 });
		brush(c, m, [[28, 62], [72, 60], [100, 74], [102, 104]], 131, { width: 11 });
	},
};

// ---------------------------------------------------------------------------------------------
// The set and its manifest

const slice = (l, t, r, b) => ({ left: l, top: t, right: r, bottom: b });

const SET = [
	{ name: "frame_panel_torn", draw: () => paperFace({ w: 256, h: 256, inset: 14, r: 22, seed: 4001 }), use: "Shapes panel face (paper, tinted by material)", slice: slice(48, 48, 208, 208), sliceScale: 0.5, tint: "material" },
	{ name: "frame_panel_plate", draw: () => plateSilhouette({ w: 256, h: 256, inset: 14, r: 22, seed: 4051, tear: { amp: 3.4 } }), use: "Shapes panel / sheet plate (tinted ink or scrim)", slice: slice(48, 48, 208, 208), sliceScale: 0.5, tint: "plate" },
	{ name: "frame_sheet_night", draw: nightSheet, use: "Shapes sheet face (night, colours baked)", slice: slice(48, 48, 208, 208), sliceScale: 0.5, tint: "baked" },
	{ name: "button_plate_rest", draw: () => buttonPlate("rest"), use: "Shapes ticket face, rest", slice: slice(36, 36, 156, 92), sliceScale: 0.5, tint: "material" },
	{ name: "button_plate_hover", draw: () => buttonPlate("hover"), use: "Shapes ticket face, hover and gamepad focus", slice: slice(36, 36, 156, 92), sliceScale: 0.5, tint: "material" },
	{ name: "button_plate_press", draw: () => buttonPlate("press"), use: "Shapes ticket face, pressed", slice: slice(36, 36, 156, 92), sliceScale: 0.5, tint: "material" },
	{ name: "button_plate_disabled", draw: () => buttonPlate("disabled"), use: "Shapes ticket face, disabled (hatched, broken edge)", slice: slice(36, 36, 156, 92), sliceScale: 0.5, tint: "material" },
	{ name: "button_plate_shadow", draw: () => plateSilhouette({ ...BTN, seed: 5250, tear: { amp: 1.8, jag: 0.5 } }), use: "Shapes ticket plate", slice: slice(36, 36, 156, 92), sliceScale: 0.5, tint: "plate" },
	{ name: "tab_index", draw: tabIndex, use: "Shapes tab face (Gate Ticket index tabs)", slice: slice(28, 30, 132, 84), sliceScale: 0.5, tint: "material" },
	{ name: "tab_index_plate", draw: tabPlate, use: "Shapes tab plate", slice: slice(28, 30, 132, 84), sliceScale: 0.5, tint: "plate" },
	{ name: "slip_torn", draw: slipTorn, use: "Shapes slip face (tutorial slip, receipts, tooltips)", slice: slice(40, 36, 216, 92), sliceScale: 0.5, tint: "material" },
	{ name: "stamp_frame", draw: stampFrame, use: "Shapes stamp face (rubber stamp, double border)", slice: slice(28, 28, 164, 68), sliceScale: 0.5, tint: "material" },
	{ name: "seal_wax", draw: sealWax, use: "Shapes seal face and plate (round icon buttons)", slice: null, sliceScale: 1, tint: "material" },
	{ name: "dial_candle_ring", draw: dialCandleRing, use: "ActionCooldown dial rim (candle ring, tinted)", slice: null, sliceScale: 1, tint: "material" },
	{ name: "focus_mat", draw: focusMat, use: "Focus mat (gamepad SelectionImageObject, candle glow baked)", slice: slice(56, 56, 168, 104), sliceScale: 0.5, tint: "material" },
	{ name: "glow_soft", draw: glowSoft, use: "Feel candle glow behind hovered / focused controls", slice: null, sliceScale: 1, tint: "material" },
	{ name: "overlay_paper_grain", draw: paperGrain, use: "Paper grain overlay (ScaleType Tile, 128 px tiles)", slice: null, sliceScale: 1, tint: "baked", tile: 128 },
	{ name: "wipe_ink", draw: wipeInk, use: "Motion ink wipe sprite (panel entry and exit)", slice: null, sliceScale: 1, tint: "baked" },
	...Object.keys(ICONS).map((name, k) => ({
		name: `icon_${name}`,
		draw: () => {
			const c = iconCanvas();
			const m = c.mask();
			ICONS[name](c, m);
			return finishIcon(c, m, 9000 + k);
		},
		use: `Icons ${name === "settings" ? "gear" : name} (white, tinted ink on paper / bone on night)`,
		slice: null,
		sliceScale: 1,
		tint: "material",
	})),
];

// Rendered prints: modelled and rendered by a background-Blender builder (never drawn here), listed
// in the same manifest so Ink/Art serves them like the drawn set. This script never rewrites them;
// --check only verifies each file exists at its listed size. Colours are baked (no tint).
const REWARD_BUILDER = "tools/blender/ui/build_reward_art.py";
const RENDERED = [
	{ name: "reward_coin_icon", file: "rewards/reward_coin_icon.png", size: [128, 128], use: "the SPOOKSIDE Coin at 16-64 px (HUD corner, Profile, coin chips)", slice: null, sliceScale: 1, builder: REWARD_BUILDER },
	{ name: "reward_coin_hero", file: "rewards/reward_coin_hero.png", size: [512, 512], use: "the Coin's results print (it stamps down on the prize board)", slice: null, sliceScale: 1, builder: REWARD_BUILDER },
	{ name: "reward_xp_icon", file: "rewards/reward_xp_icon.png", size: [128, 128], use: "the Account XP tally tag at 16-64 px", slice: null, sliceScale: 1, builder: REWARD_BUILDER },
	{ name: "reward_xp_hero", file: "rewards/reward_xp_hero.png", size: [512, 512], use: "the Account XP tally tag's results print (it lands first)", slice: null, sliceScale: 1, builder: REWARD_BUILDER },
	{ name: "reward_board", file: "rewards/reward_board.png", size: [1024, 512], use: "the crooked prize board behind the results prizes (9-slice: the candles stay in the corners)", slice: slice(200, 160, 824, 400), sliceScale: 0.5, builder: REWARD_BUILDER },
];

// A PNG's width and height from its IHDR chunk.
function pngSize(buffer) {
	return [buffer.readUInt32BE(16), buffer.readUInt32BE(20)];
}

function contactSheet(images) {
	const cell = 176;
	const cols = 8;
	const rows = Math.ceil(images.length / cols);
	const sheet = new Canvas(cols * cell, rows * cell * 2);
	// Top half: on night (as the HUD and sheets see them). Bottom half: on paper.
	const night = sheet.mask();
	const paper = sheet.mask();
	for (let i = 0; i < night.length; i++) {
		if (Math.floor(i / sheet.w) < rows * cell) night[i] = 1;
		else paper[i] = 1;
	}
	sheet.paint(night, DEEP);
	sheet.paint(paper, PAPER);
	images.forEach(({ entry, canvas }, k) => {
		const cx = (k % cols) * cell;
		const cy = Math.floor(k / cols) * cell;
		const s = Math.min(1, (cell - 16) / Math.max(canvas.w, canvas.h));
		const small = downscale(canvas, s);
		const ox = Math.floor((cell - small.w) / 2);
		const oy = Math.floor((cell - small.h) / 2);
		const isIcon = entry.name.startsWith("icon_");
		const nightTint =
			entry.tint === "baked" ? WHITE : entry.tint === "plate" ? INK : isIcon ? BONE : entry.name.includes("dial") || entry.name.includes("focus") || entry.name.includes("glow") ? CANDLE : PAPER;
		const paperTint = entry.tint === "baked" ? WHITE : isIcon ? INK : entry.tint === "plate" ? INK : entry.name.includes("dial") || entry.name.includes("focus") || entry.name.includes("glow") ? CANDLE : WHITE;
		sheet.blit(small, cx + ox, cy + oy, nightTint);
		sheet.blit(small, cx + ox, cy + oy + rows * cell, paperTint);
	});
	return sheet;
}

function downscale(src, s) {
	if (s >= 1) return src;
	const w = Math.max(1, Math.round(src.w * s));
	const h = Math.max(1, Math.round(src.h * s));
	const out = new Canvas(w, h);
	for (let y = 0; y < h; y++)
		for (let x = 0; x < w; x++) {
			const x0 = Math.floor(x / s);
			const y0 = Math.floor(y / s);
			const x1 = Math.min(src.w, Math.floor((x + 1) / s));
			const y1 = Math.min(src.h, Math.floor((y + 1) / s));
			let r = 0;
			let g = 0;
			let b = 0;
			let a = 0;
			let n = 0;
			for (let yy = y0; yy < y1; yy++)
				for (let xx = x0; xx < x1; xx++) {
					const o = (yy * src.w + xx) * 4;
					const pa = src.px[o + 3];
					r += src.px[o] * pa;
					g += src.px[o + 1] * pa;
					b += src.px[o + 2] * pa;
					a += pa;
					n++;
				}
			const o = (y * w + x) * 4;
			if (a > 0) {
				out.px[o] = r / a;
				out.px[o + 1] = g / a;
				out.px[o + 2] = b / a;
			}
			out.px[o + 3] = n ? a / n : 0;
		}
	return out;
}

function main() {
	mkdirSync(OUT, { recursive: true });
	mkdirSync(join(OUT, "preview"), { recursive: true });
	const previous = existsSync(join(OUT, "ui_art.json")) ? JSON.parse(readFileSync(join(OUT, "ui_art.json"), "utf8")) : null;
	const known = new Map((previous?.assets ?? []).map((a) => [a.name, a]));
	const images = [];
	const assets = [];
	const stale = [];
	for (const entry of SET) {
		const canvas = entry.draw();
		const png = canvas.png();
		const file = `${entry.name}.png`;
		const path = join(OUT, file);
		if (CHECK) {
			if (!existsSync(path) || !readFileSync(path).equals(png)) stale.push(file);
		} else {
			writeFileSync(path, png);
		}
		images.push({ entry, canvas });
		// An uploaded id survives regeneration (only the user's approved upload sets it).
		const kept = known.get(entry.name);
		const id = kept && Number.isInteger(kept.id) ? kept.id : 0;
		assets.push({
			name: entry.name,
			file,
			size: [canvas.w, canvas.h],
			id,
			status: id === 0 ? "pending-upload" : "uploaded",
			use: entry.use,
			tint: entry.tint,
			sliceCenter: entry.slice,
			sliceScale: entry.sliceScale,
			...(entry.tile ? { tile: entry.tile } : {}),
		});
	}
	for (const entry of RENDERED) {
		const path = join(OUT, entry.file);
		if (!existsSync(path)) {
			stale.push(`${entry.file} (missing: run ${entry.builder})`);
		} else {
			const [w, h] = pngSize(readFileSync(path));
			if (w !== entry.size[0] || h !== entry.size[1]) stale.push(`${entry.file} (${w}x${h}, expected ${entry.size.join("x")}: run ${entry.builder})`);
		}
		const kept = known.get(entry.name);
		const id = kept && Number.isInteger(kept.id) ? kept.id : 0;
		assets.push({
			name: entry.name,
			file: entry.file,
			size: entry.size,
			id,
			status: id === 0 ? "pending-upload" : "uploaded",
			use: entry.use,
			tint: "baked",
			sliceCenter: entry.slice,
			sliceScale: entry.sliceScale,
			builder: entry.builder,
		});
	}
	if (!CHECK && stale.length) {
		console.log(`ui-art: rendered prints missing or the wrong size: ${stale.join(", ")}`);
		process.exit(1);
	}
	const manifest = {
		$comment:
			"Generated by tools/ui-art/generate.mjs. id 0 = pending upload (no upload without approval); the runtime keeps the TEMP Ink/Shapes look until an id is set here AND in src/client/UI/Ink/Art.luau (ui-static-checks rule 12). sliceCenter is in source pixels (2x art, SliceScale 0.5).",
		style: "Midnight Paper & Ink: hand-inked, one ink colour (#1B1626), white faces tinted at runtime",
		generator: "tools/ui-art/generate.mjs",
		assets,
	};
	const json = JSON.stringify(manifest, null, "\t") + "\n";
	const sheetPng = contactSheet(images).png();
	if (CHECK) {
		if (!existsSync(join(OUT, "ui_art.json")) || readFileSync(join(OUT, "ui_art.json"), "utf8") !== json) stale.push("ui_art.json");
		if (stale.length) {
			console.log(`ui-art: out of date: ${stale.join(", ")} (run node tools/ui-art/generate.mjs)`);
			process.exit(1);
		}
		console.log(`ui-art: ${assets.length} textures up to date`);
		return;
	}
	writeFileSync(join(OUT, "ui_art.json"), json);
	writeFileSync(join(OUT, "preview", "contact_sheet.png"), sheetPng);
	console.log(`ui-art: wrote ${assets.length} textures, ui_art.json and preview/contact_sheet.png to assets/ui/`);
}

main();
