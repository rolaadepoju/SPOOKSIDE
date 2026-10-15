// A tiny deterministic software rasterizer for the hand-inked UI art (tools/ui-art/generate.mjs).
// Pure Node (no packages): coverage masks with analytic horizontal + supersampled vertical
// anti-aliasing for fills, distance-field brush strokes with variable width, seeded value noise for
// torn edges, dry-brush breaks and paper grain, and a minimal PNG encoder over node:zlib.
//
// Every output is a pure function of its seed: re-running the generator reproduces the same bytes.

import { deflateSync } from "node:zlib";

// ---------------------------------------------------------------------------------------------
// Noise

export function hash1(i, seed) {
	let x = Math.imul(i | 0, 374761393) + Math.imul(seed | 0, 668265263);
	x = Math.imul(x ^ (x >>> 13), 1274126177);
	return ((x ^ (x >>> 16)) >>> 0) / 4294967295;
}

export function hash2(ix, iy, seed) {
	return hash1(Math.imul(ix | 0, 73856093) ^ Math.imul(iy | 0, 19349663), seed);
}

const smooth = (f) => f * f * (3 - 2 * f);
const lerp = (a, b, t) => a + (b - a) * t;

// 1D value noise in [-1, 1].
export function noise1(x, seed) {
	const i = Math.floor(x);
	const u = smooth(x - i);
	return lerp(hash1(i, seed), hash1(i + 1, seed), u) * 2 - 1;
}

export function fbm1(x, seed, octaves = 4) {
	let sum = 0;
	let amp = 0.5;
	let freq = 1;
	let norm = 0;
	for (let o = 0; o < octaves; o++) {
		sum += amp * noise1(x * freq, seed + o * 101);
		norm += amp;
		amp *= 0.5;
		freq *= 2;
	}
	return sum / norm;
}

// 2D value noise in [-1, 1]; `period` (cells) makes it tile seamlessly.
export function noise2(x, y, seed, period = 0) {
	const ix = Math.floor(x);
	const iy = Math.floor(y);
	const fx = smooth(x - ix);
	const fy = smooth(y - iy);
	const wrap = (v) => (period > 0 ? ((v % period) + period) % period : v);
	const a = hash2(wrap(ix), wrap(iy), seed);
	const b = hash2(wrap(ix + 1), wrap(iy), seed);
	const c = hash2(wrap(ix), wrap(iy + 1), seed);
	const d = hash2(wrap(ix + 1), wrap(iy + 1), seed);
	return lerp(lerp(a, b, fx), lerp(c, d, fx), fy) * 2 - 1;
}

export function fbm2(x, y, seed, octaves = 4, period = 0) {
	let sum = 0;
	let amp = 0.5;
	let freq = 1;
	let norm = 0;
	for (let o = 0; o < octaves; o++) {
		sum += amp * noise2(x * freq, y * freq, seed + o * 131, period > 0 ? period * freq : 0);
		norm += amp;
		amp *= 0.5;
		freq *= 2;
	}
	return sum / norm;
}

export function rng(seed) {
	let s = seed >>> 0;
	return () => {
		s = (s + 0x6d2b79f5) >>> 0;
		let t = s;
		t = Math.imul(t ^ (t >>> 15), t | 1);
		t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
		return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
	};
}

// ---------------------------------------------------------------------------------------------
// Canvas and masks

export class Canvas {
	constructor(w, h) {
		this.w = w;
		this.h = h;
		this.px = new Float32Array(w * h * 4); // straight RGBA, 0..1
	}

	mask() {
		return new Float32Array(this.w * this.h);
	}

	// Paints `color` ([r,g,b] 0..255) through a coverage mask (source-over).
	paint(mask, color, alpha = 1) {
		const [r, g, b] = color.map((c) => c / 255);
		const px = this.px;
		for (let i = 0; i < mask.length; i++) {
			const a = Math.min(1, mask[i]) * alpha;
			if (a <= 0) continue;
			const o = i * 4;
			const da = px[o + 3];
			const outA = a + da * (1 - a);
			if (outA <= 0) continue;
			px[o] = (r * a + px[o] * da * (1 - a)) / outA;
			px[o + 1] = (g * a + px[o + 1] * da * (1 - a)) / outA;
			px[o + 2] = (b * a + px[o + 2] * da * (1 - a)) / outA;
			px[o + 3] = outA;
		}
	}

	// Multiplies colour (not alpha) by a per-pixel factor where the canvas is opaque.
	shade(fn) {
		for (let y = 0; y < this.h; y++) {
			for (let x = 0; x < this.w; x++) {
				const o = (y * this.w + x) * 4;
				if (this.px[o + 3] <= 0) continue;
				const k = fn(x, y);
				this.px[o] *= k;
				this.px[o + 1] *= k;
				this.px[o + 2] *= k;
			}
		}
	}

	// Draws another canvas at (dx, dy), optionally tinted (multiply).
	blit(src, dx, dy, tint = [255, 255, 255]) {
		const t = tint.map((c) => c / 255);
		for (let y = 0; y < src.h; y++) {
			for (let x = 0; x < src.w; x++) {
				const tx = x + dx;
				const ty = y + dy;
				if (tx < 0 || ty < 0 || tx >= this.w || ty >= this.h) continue;
				const so = (y * src.w + x) * 4;
				const a = src.px[so + 3];
				if (a <= 0) continue;
				const o = (ty * this.w + tx) * 4;
				const da = this.px[o + 3];
				const outA = a + da * (1 - a);
				for (let c = 0; c < 3; c++) {
					this.px[o + c] = (src.px[so + c] * t[c] * a + this.px[o + c] * da * (1 - a)) / outA;
				}
				this.px[o + 3] = outA;
			}
		}
	}

	fill(color, alpha = 1) {
		const m = this.mask();
		m.fill(1);
		this.paint(m, color, alpha);
	}

	png() {
		const { w, h, px } = this;
		const raw = Buffer.alloc((w * 4 + 1) * h);
		for (let y = 0; y < h; y++) {
			raw[y * (w * 4 + 1)] = 0;
			for (let x = 0; x < w; x++) {
				const o = (y * w + x) * 4;
				const d = y * (w * 4 + 1) + 1 + x * 4;
				const a = px[o + 3];
				// Fully transparent pixels carry white so filtered edges never fringe dark.
				for (let c = 0; c < 3; c++) {
					raw[d + c] = a <= 0 ? 255 : Math.round(Math.max(0, Math.min(1, px[o + c])) * 255);
				}
				raw[d + 3] = Math.round(Math.max(0, Math.min(1, a)) * 255);
			}
		}
		return encodePng(w, h, raw);
	}
}

// Union of masks (max).
export function maxInto(target, src) {
	for (let i = 0; i < target.length; i++) if (src[i] > target[i]) target[i] = src[i];
}

export function subtract(target, src) {
	for (let i = 0; i < target.length; i++) target[i] = Math.max(0, target[i] - src[i]);
}

export function multiply(target, fn, w) {
	for (let i = 0; i < target.length; i++) {
		if (target[i] <= 0) continue;
		target[i] *= fn(i % w, Math.floor(i / w));
	}
}

// Non-zero-winding polygon fill. `polys` is one ring or an array of rings ([[x, y], ...]).
export function fillPolygon(mask, w, h, polys, ss = 5) {
	const rings = Array.isArray(polys[0][0]) ? polys : [polys];
	let ymin = Infinity;
	let ymax = -Infinity;
	for (const ring of rings)
		for (const [, y] of ring) {
			ymin = Math.min(ymin, y);
			ymax = Math.max(ymax, y);
		}
	const y0 = Math.max(0, Math.floor(ymin));
	const y1 = Math.min(h - 1, Math.ceil(ymax));
	const row = new Float32Array(w + 2);
	for (let py = y0; py <= y1; py++) {
		row.fill(0);
		for (let s = 0; s < ss; s++) {
			const y = py + (s + 0.5) / ss;
			const hits = [];
			for (const ring of rings) {
				for (let k = 0; k < ring.length; k++) {
					const a = ring[k];
					const b = ring[(k + 1) % ring.length];
					if ((a[1] <= y && b[1] > y) || (b[1] <= y && a[1] > y)) {
						const x = a[0] + ((y - a[1]) * (b[0] - a[0])) / (b[1] - a[1]);
						hits.push([x, b[1] > a[1] ? 1 : -1]);
					}
				}
			}
			hits.sort((p, q) => p[0] - q[0]);
			let winding = 0;
			for (let k = 0; k < hits.length - 1; k++) {
				winding += hits[k][1];
				if (winding === 0) continue;
				const xa = Math.max(0, hits[k][0]);
				const xb = Math.min(w, hits[k + 1][0]);
				if (xb <= xa) continue;
				for (let px = Math.floor(xa); px <= Math.min(w - 1, Math.floor(xb)); px++) {
					const cover = Math.min(px + 1, xb) - Math.max(px, xa);
					if (cover > 0) row[px] += cover / ss;
				}
			}
		}
		for (let px = 0; px < w; px++) {
			const i = py * w + px;
			mask[i] = Math.min(1, mask[i] + row[px]);
		}
	}
}

// A brush stroke along a polyline. `width(t)` gives the full width at arc fraction t (0..1).
export function strokePath(mask, w, h, pts, width, closed = false) {
	const n = pts.length;
	if (n < 2) return;
	const lens = [0];
	const segs = closed ? n : n - 1;
	for (let k = 0; k < segs; k++) {
		const a = pts[k];
		const b = pts[(k + 1) % n];
		lens.push(lens[k] + Math.hypot(b[0] - a[0], b[1] - a[1]));
	}
	const total = lens[segs] || 1;
	for (let k = 0; k < segs; k++) {
		const a = pts[k];
		const b = pts[(k + 1) % n];
		const wa = width(lens[k] / total);
		const wb = width(lens[k + 1] / total);
		const r = Math.max(wa, wb) / 2 + 1.5;
		const x0 = Math.max(0, Math.floor(Math.min(a[0], b[0]) - r));
		const x1 = Math.min(w - 1, Math.ceil(Math.max(a[0], b[0]) + r));
		const y0 = Math.max(0, Math.floor(Math.min(a[1], b[1]) - r));
		const y1 = Math.min(h - 1, Math.ceil(Math.max(a[1], b[1]) + r));
		const dx = b[0] - a[0];
		const dy = b[1] - a[1];
		const ll = dx * dx + dy * dy || 1e-9;
		for (let y = y0; y <= y1; y++) {
			for (let x = x0; x <= x1; x++) {
				const px = x + 0.5;
				const py = y + 0.5;
				let t = ((px - a[0]) * dx + (py - a[1]) * dy) / ll;
				t = Math.max(0, Math.min(1, t));
				const d = Math.hypot(px - (a[0] + t * dx), py - (a[1] + t * dy));
				const half = (wa + (wb - wa) * t) / 2;
				const cov = Math.max(0, Math.min(1, half - d + 0.5));
				const i = y * w + x;
				if (cov > mask[i]) mask[i] = cov;
			}
		}
	}
}

// Catmull-Rom through control points, `per` samples per span.
export function spline(points, per = 16, closed = false) {
	const out = [];
	const n = points.length;
	const at = (i) => (closed ? points[((i % n) + n) % n] : points[Math.max(0, Math.min(n - 1, i))]);
	const spans = closed ? n : n - 1;
	for (let i = 0; i < spans; i++) {
		const p0 = at(i - 1);
		const p1 = at(i);
		const p2 = at(i + 1);
		const p3 = at(i + 2);
		for (let s = 0; s < per; s++) {
			const t = s / per;
			const t2 = t * t;
			const t3 = t2 * t;
			const c = (k) =>
				0.5 *
				(2 * p1[k] +
					(-p0[k] + p2[k]) * t +
					(2 * p0[k] - 5 * p1[k] + 4 * p2[k] - p3[k]) * t2 +
					(-p0[k] + 3 * p1[k] - 3 * p2[k] + p3[k]) * t3);
			out.push([c(0), c(1)]);
		}
	}
	if (!closed) out.push([...points[n - 1]]);
	return out;
}

// Wobbles a polyline sideways with low-frequency noise (the hand never draws a true line).
export function wobble(pts, amp, seed, freq = 0.05) {
	let s = 0;
	return pts.map((p, k) => {
		if (k > 0) s += Math.hypot(p[0] - pts[k - 1][0], p[1] - pts[k - 1][1]);
		const prev = pts[Math.max(0, k - 1)];
		const next = pts[Math.min(pts.length - 1, k + 1)];
		let nx = -(next[1] - prev[1]);
		let ny = next[0] - prev[0];
		const l = Math.hypot(nx, ny) || 1;
		nx /= l;
		ny /= l;
		const o = amp * noise1(s * freq, seed);
		return [p[0] + nx * o, p[1] + ny * o];
	});
}

// A rounded rectangle's outline as evenly spaced points with outward normals.
export function roundedRect(x, y, w, h, r, step = 1.5) {
	const pts = [];
	const corners = [
		[x + w - r, y + r, -Math.PI / 2],
		[x + w - r, y + h - r, 0],
		[x + r, y + h - r, Math.PI / 2],
		[x + r, y + r, Math.PI],
	];
	const edges = [
		[[x + r, y], [x + w - r, y], [0, -1]],
		[[x + w, y + r], [x + w, y + h - r], [1, 0]],
		[[x + w - r, y + h], [x + r, y + h], [0, 1]],
		[[x, y + h - r], [x, y + r], [-1, 0]],
	];
	for (let e = 0; e < 4; e++) {
		const [a, b, nrm] = edges[e];
		const len = Math.hypot(b[0] - a[0], b[1] - a[1]);
		const steps = Math.max(1, Math.round(len / step));
		for (let s = 0; s < steps; s++) {
			const t = s / steps;
			pts.push({ x: a[0] + (b[0] - a[0]) * t, y: a[1] + (b[1] - a[1]) * t, nx: nrm[0], ny: nrm[1] });
		}
		const [cx, cy, start] = corners[e];
		const arcSteps = Math.max(2, Math.round((r * Math.PI) / 2 / step));
		for (let s = 0; s < arcSteps; s++) {
			const ang = start + ((s / arcSteps) * Math.PI) / 2;
			pts.push({ x: cx + Math.cos(ang) * r, y: cy + Math.sin(ang) * r, nx: Math.cos(ang), ny: Math.sin(ang) });
		}
	}
	return pts;
}

// ---------------------------------------------------------------------------------------------
// PNG

const CRC = (() => {
	const table = new Uint32Array(256);
	for (let n = 0; n < 256; n++) {
		let c = n;
		for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
		table[n] = c >>> 0;
	}
	return table;
})();

function crc32(buf) {
	let c = 0xffffffff;
	for (let i = 0; i < buf.length; i++) c = CRC[(c ^ buf[i]) & 0xff] ^ (c >>> 8);
	return (c ^ 0xffffffff) >>> 0;
}

function chunk(type, data) {
	const len = Buffer.alloc(4);
	len.writeUInt32BE(data.length);
	const body = Buffer.concat([Buffer.from(type, "ascii"), data]);
	const crc = Buffer.alloc(4);
	crc.writeUInt32BE(crc32(body));
	return Buffer.concat([len, body, crc]);
}

function encodePng(w, h, raw) {
	const ihdr = Buffer.alloc(13);
	ihdr.writeUInt32BE(w, 0);
	ihdr.writeUInt32BE(h, 4);
	ihdr[8] = 8; // bit depth
	ihdr[9] = 6; // RGBA
	ihdr[10] = 0;
	ihdr[11] = 0;
	ihdr[12] = 0;
	return Buffer.concat([
		Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]),
		chunk("IHDR", ihdr),
		chunk("IDAT", deflateSync(raw, { level: 9 })),
		chunk("IEND", Buffer.alloc(0)),
	]);
}
