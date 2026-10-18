// Hand-drawn geometry for launch art: crooked closed shapes and strokes as smooth SVG paths.
// Everything is deterministic (seeded) so a rebuild gives the same art.

import { noise1 } from "../../../../tools/ui-art/raster.mjs";

export const TAU = Math.PI * 2;
export const DEG = Math.PI / 180;
const f = (v) => (Math.round(v * 100) / 100).toString();

// Catmull-Rom through points -> cubic Bezier path data. `closed` joins the ends.
export function smoothPath(pts, closed = true, tension = 1) {
	const n = pts.length;
	if (n < 2) return "";
	const at = (i) => (closed ? pts[(i + n) % n] : pts[Math.max(0, Math.min(n - 1, i))]);
	let d = `M${f(pts[0][0])} ${f(pts[0][1])}`;
	const last = closed ? n : n - 1;
	for (let i = 0; i < last; i++) {
		const p0 = at(i - 1);
		const p1 = at(i);
		const p2 = at(i + 1);
		const p3 = at(i + 2);
		const c1 = [p1[0] + ((p2[0] - p0[0]) / 6) * tension, p1[1] + ((p2[1] - p0[1]) / 6) * tension];
		const c2 = [p2[0] - ((p3[0] - p1[0]) / 6) * tension, p2[1] - ((p3[1] - p1[1]) / 6) * tension];
		d += ` C${f(c1[0])} ${f(c1[1])} ${f(c2[0])} ${f(c2[1])} ${f(p2[0])} ${f(p2[1])}`;
	}
	return closed ? d + " Z" : d;
}

export const polyPath = (pts, closed = true) =>
	"M" + pts.map(([x, y]) => `${f(x)} ${f(y)}`).join(" L") + (closed ? " Z" : "");

// A crooked closed form around (cx, cy): radius r(θ) from `profile` (a multiplier, default 1),
// wobbled by low-frequency noise and leaned by `lean` degrees.
export function blob(cx, cy, rx, ry, { seed = 1, wob = 0.035, n = 72, profile, lean = 0, phase = -90 } = {}) {
	const pts = [];
	const c = Math.cos(lean * DEG);
	const s = Math.sin(lean * DEG);
	for (let i = 0; i < n; i++) {
		const t = (i / n) * TAU + phase * DEG;
		const k = (profile ? profile(t) : 1) * (1 + wob * noise1((i / n) * 6, seed));
		const x = Math.cos(t) * rx * k;
		const y = Math.sin(t) * ry * k;
		pts.push([cx + x * c - y * s, cy + x * s + y * c]);
	}
	return pts;
}

// Nudge every point of a polyline a little (a confident hand, never a ruler).
export function jitter(pts, amp, seed) {
	return pts.map(([x, y], i) => [x + noise1(i * 0.7, seed) * amp, y + noise1(i * 0.7 + 31, seed) * amp]);
}

// Subdivide a polygon's edges so jitter can bend them.
export function subdivide(pts, step, closed = true) {
	const out = [];
	const n = pts.length;
	const last = closed ? n : n - 1;
	for (let i = 0; i < last; i++) {
		const a = pts[i];
		const b = pts[(i + 1) % n];
		const k = Math.max(1, Math.round(Math.hypot(b[0] - a[0], b[1] - a[1]) / step));
		for (let j = 0; j < k; j++) out.push([a[0] + ((b[0] - a[0]) * j) / k, a[1] + ((b[1] - a[1]) * j) / k]);
	}
	if (!closed) out.push(pts[n - 1]);
	return out;
}

export function transform(pts, { dx = 0, dy = 0, rot = 0, sx = 1, sy = 1, ox = 0, oy = 0 } = {}) {
	const c = Math.cos(rot * DEG);
	const s = Math.sin(rot * DEG);
	return pts.map(([x, y]) => {
		const lx = (x - ox) * sx;
		const ly = (y - oy) * sy;
		return [ox + lx * c - ly * s + dx, oy + lx * s + ly * c + dy];
	});
}

// An Archimedean spiral (the Curl) from the centre out, as points.
export function curlPoints(cx, cy, r, turns = 1.6, { seed = 3, start = 0, dir = 1, steps = 60, inner = 0.12 } = {}) {
	const pts = [];
	for (let i = 0; i <= steps; i++) {
		const t = i / steps;
		const a = start * DEG + dir * t * turns * TAU;
		const rr = r * (inner + (1 - inner) * t) * (1 + 0.03 * noise1(t * 5, seed));
		pts.push([cx + Math.cos(a) * rr, cy + Math.sin(a) * rr]);
	}
	return pts;
}

// A candle flame: a leaning teardrop whose tip curls over (the Curl, small). Centre of the base
// bulb at (cx, cy), height h. Returns closed path data.
export function flamePath(cx, cy, h, { lean = 8, curl = 1, seed = 5 } = {}) {
	const w = h * 0.36;
	const pts = [];
	const n = 40;
	for (let i = 0; i < n; i++) {
		const t = (i / n) * TAU;
		// teardrop: round bottom, pointed top
		const u = Math.sin(t / 2);
		const x = Math.sin(t) * w * (0.55 + 0.45 * Math.cos(t / 2) ** 0) * (1 - 0.15 * Math.cos(t));
		const y = -Math.cos(t) * h * 0.5 * (Math.cos(t) > 0 ? 1.15 : 0.55);
		pts.push([x * (0.65 + 0.35 * u), y]);
	}
	// Bend the upper half sideways so the tip hooks over.
	const bent = pts.map(([x, y]) => {
		const up = Math.max(0, -y / (h * 0.575));
		return [x + curl * up * up * h * 0.22 + noise1(y * 0.05, seed) * h * 0.01, y + h * 0.1];
	});
	return smoothPath(transform(bent, { dx: cx, dy: cy, rot: lean }), true);
}

export { f as fmt };
