// SPOOKSIDE Game Pass icons: composes the four transparent 3D renders
// (art/launch/source/gamepass/renders/<key>.png, from render_gamepass.py) into 512x512 plates.
//
//   node art/launch/source/gamepass/gamepass.mjs
//
// Outputs (art/launch/gamepass/): night_patron_512.png, wardrobe_plus_512.png,
// emote_wheel_plus_512.png, showcase_plus_512.png, review_sheet.png.
//
// Pure Node (zlib only, no Playwright / Pillow / ImageMagick): a minimal PNG codec plus float
// compositing, so it runs anywhere Node does. Everything is composed at 1024 and box-filtered to 512.
// Layers: dark midnight-plum rounded plate, soft candle pool, soft drop shadow, ink outline
// (Midnight Paper & Ink ink #1B1626), the render.

import { deflateSync, inflateSync } from "node:zlib";
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const here = dirname(fileURLToPath(import.meta.url));
const REPO = resolve(here, "..", "..", "..", "..");
const RENDERS = join(here, "renders");
const OUT = join(REPO, "art", "launch", "gamepass");
const KEYS = ["night_patron", "wardrobe_plus", "emote_wheel_plus", "showcase_plus"];

// Midnight Paper & Ink tokens (docs/ui/UI_TOKENS_V1.md) as 0..1 rgb
const hex = (h) => [1, 3, 5].map((i) => parseInt(h.slice(i, i + 2), 16) / 255);
const INK = hex("#1B1626");
const CANDLE = hex("#F6C55E");
const PLUM_HI = hex("#3B2552");
const PLUM_LO = hex("#17101F");
const TEAL = hex("#13283A");
const LINE = hex("#3A4260");

// ----------------------------------------------------------------------------- PNG codec

function crc32(buf) {
	let c;
	let crc = 0xffffffff;
	for (let n = 0; n < buf.length; n++) {
		c = (crc ^ buf[n]) & 0xff;
		for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
		crc = (crc >>> 8) ^ c;
	}
	return (crc ^ 0xffffffff) >>> 0;
}

function decodePng(path) {
	const b = readFileSync(path);
	let p = 8;
	let w = 0;
	let h = 0;
	let depth = 8;
	let ctype = 6;
	const idat = [];
	while (p < b.length) {
		const len = b.readUInt32BE(p);
		const type = b.toString("latin1", p + 4, p + 8);
		const data = b.subarray(p + 8, p + 8 + len);
		if (type === "IHDR") {
			w = data.readUInt32BE(0);
			h = data.readUInt32BE(4);
			depth = data[8];
			ctype = data[9];
			if (data[12] !== 0) throw new Error("interlaced PNG not supported");
		} else if (type === "IDAT") idat.push(data);
		p += 12 + len;
	}
	if (ctype !== 6 && ctype !== 2) throw new Error(`unsupported colour type ${ctype}`);
	const ch = ctype === 6 ? 4 : 3;
	const bps = depth / 8;
	const bpp = ch * bps;
	const raw = inflateSync(Buffer.concat(idat));
	const stride = w * bpp;
	const out = Buffer.alloc(h * stride);
	for (let y = 0; y < h; y++) {
		const f = raw[y * (stride + 1)];
		const src = y * (stride + 1) + 1;
		const dst = y * stride;
		for (let x = 0; x < stride; x++) {
			const a = x >= bpp ? out[dst + x - bpp] : 0;
			const up = y > 0 ? out[dst - stride + x] : 0;
			const c = x >= bpp && y > 0 ? out[dst - stride + x - bpp] : 0;
			let v = raw[src + x];
			if (f === 1) v += a;
			else if (f === 2) v += up;
			else if (f === 3) v += (a + up) >> 1;
			else if (f === 4) {
				const pa = Math.abs(up - c);
				const pb = Math.abs(a - c);
				const pc = Math.abs(a + up - 2 * c);
				v += pa <= pb && pa <= pc ? a : pb <= pc ? up : c;
			}
			out[dst + x] = v & 255;
		}
	}
	// -> float premultiplied RGBA
	const px = new Float32Array(w * h * 4);
	for (let i = 0; i < w * h; i++) {
		const o = i * bpp;
		const get = (k) => (bps === 2 ? out.readUInt16BE(o + k * 2) / 65535 : out[o + k] / 255);
		const a = ch === 4 ? get(3) : 1;
		px[i * 4] = get(0) * a;
		px[i * 4 + 1] = get(1) * a;
		px[i * 4 + 2] = get(2) * a;
		px[i * 4 + 3] = a;
	}
	return { w, h, px };
}

function encodePng(img) {
	const { w, h, px } = img;
	const stride = w * 4;
	const raw = Buffer.alloc(h * (stride + 1));
	const line = Buffer.alloc(stride);
	for (let y = 0; y < h; y++) {
		for (let i = 0; i < w; i++) {
			const a = px[(y * w + i) * 4 + 3];
			const k = a > 1e-6 ? 1 / a : 0;
			for (let c = 0; c < 3; c++) line[i * 4 + c] = Math.max(0, Math.min(255, Math.round(px[(y * w + i) * 4 + c] * k * 255)));
			line[i * 4 + 3] = Math.max(0, Math.min(255, Math.round(a * 255)));
		}
		raw[y * (stride + 1)] = 1; // Sub filter
		for (let x = 0; x < stride; x++) raw[y * (stride + 1) + 1 + x] = (line[x] - (x >= 4 ? line[x - 4] : 0)) & 255;
	}
	const chunk = (type, data) => {
		const len = Buffer.alloc(4);
		len.writeUInt32BE(data.length);
		const td = Buffer.concat([Buffer.from(type, "latin1"), data]);
		const crc = Buffer.alloc(4);
		crc.writeUInt32BE(crc32(td));
		return Buffer.concat([len, td, crc]);
	};
	const ihdr = Buffer.alloc(13);
	ihdr.writeUInt32BE(w, 0);
	ihdr.writeUInt32BE(h, 4);
	ihdr[8] = 8;
	ihdr[9] = 6;
	return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk("IHDR", ihdr), chunk("IDAT", deflateSync(raw, { level: 9 })), chunk("IEND", Buffer.alloc(0))]);
}

// ----------------------------------------------------------------------------- image ops (premultiplied float RGBA)

const blank = (w, h) => ({ w, h, px: new Float32Array(w * h * 4) });

// "over": src (premultiplied, with extra opacity) onto dst at integer offset
function over(dst, src, ox, oy, opacity = 1) {
	for (let y = 0; y < src.h; y++) {
		const dy = y + oy;
		if (dy < 0 || dy >= dst.h) continue;
		for (let x = 0; x < src.w; x++) {
			const dx = x + ox;
			if (dx < 0 || dx >= dst.w) continue;
			const s = (y * src.w + x) * 4;
			const sa = src.px[s + 3] * opacity;
			if (sa <= 0) continue;
			const d = (dy * dst.w + dx) * 4;
			const k = 1 - sa;
			dst.px[d] = src.px[s] * opacity + dst.px[d] * k;
			dst.px[d + 1] = src.px[s + 1] * opacity + dst.px[d + 1] * k;
			dst.px[d + 2] = src.px[s + 2] * opacity + dst.px[d + 2] * k;
			dst.px[d + 3] = sa + dst.px[d + 3] * k;
		}
	}
}

function bbox(img, thresh = 0.03) {
	let x0 = img.w;
	let y0 = img.h;
	let x1 = -1;
	let y1 = -1;
	for (let y = 0; y < img.h; y++)
		for (let x = 0; x < img.w; x++)
			if (img.px[(y * img.w + x) * 4 + 3] > thresh) {
				if (x < x0) x0 = x;
				if (x > x1) x1 = x;
				if (y < y0) y0 = y;
				if (y > y1) y1 = y;
			}
	return { x0, y0, x1, y1 };
}

function crop(img, b) {
	const w = b.x1 - b.x0 + 1;
	const h = b.y1 - b.y0 + 1;
	const out = blank(w, h);
	for (let y = 0; y < h; y++) for (let x = 0; x < w * 4; x++) out.px[y * w * 4 + x] = img.px[((y + b.y0) * img.w + b.x0) * 4 + x];
	return out;
}

// area-average resize (premultiplied), good for down-scaling; bilinear when enlarging
function resize(img, nw, nh) {
	const out = blank(nw, nh);
	const sx = img.w / nw;
	const sy = img.h / nh;
	for (let y = 0; y < nh; y++) {
		const y0 = y * sy;
		const y1 = (y + 1) * sy;
		for (let x = 0; x < nw; x++) {
			const x0 = x * sx;
			const x1 = (x + 1) * sx;
			if (sx <= 1 && sy <= 1) {
				// bilinear
				const fx = Math.min(img.w - 1.001, Math.max(0, (x + 0.5) * sx - 0.5));
				const fy = Math.min(img.h - 1.001, Math.max(0, (y + 0.5) * sy - 0.5));
				const ix = Math.floor(fx);
				const iy = Math.floor(fy);
				const tx = fx - ix;
				const ty = fy - iy;
				for (let c = 0; c < 4; c++) {
					const g = (xx, yy) => img.px[(yy * img.w + xx) * 4 + c];
					out.px[(y * nw + x) * 4 + c] = (g(ix, iy) * (1 - tx) + g(ix + 1, iy) * tx) * (1 - ty) + (g(ix, iy + 1) * (1 - tx) + g(ix + 1, iy + 1) * tx) * ty;
				}
				continue;
			}
			let acc = [0, 0, 0, 0];
			let wsum = 0;
			for (let yy = Math.floor(y0); yy < Math.min(img.h, Math.ceil(y1)); yy++) {
				const wy = Math.min(yy + 1, y1) - Math.max(yy, y0);
				for (let xx = Math.floor(x0); xx < Math.min(img.w, Math.ceil(x1)); xx++) {
					const wx = Math.min(xx + 1, x1) - Math.max(xx, x0);
					const wgt = wx * wy;
					const i = (yy * img.w + xx) * 4;
					acc[0] += img.px[i] * wgt;
					acc[1] += img.px[i + 1] * wgt;
					acc[2] += img.px[i + 2] * wgt;
					acc[3] += img.px[i + 3] * wgt;
					wsum += wgt;
				}
			}
			for (let c = 0; c < 4; c++) out.px[(y * nw + x) * 4 + c] = acc[c] / wsum;
		}
	}
	return out;
}

// exact Euclidean distance (squared) to the nearest "on" pixel (Felzenszwalb)
function edt(on, w, h) {
	const INF = 1e12;
	const f = new Float64Array(Math.max(w, h));
	const d = new Float64Array(Math.max(w, h));
	const v = new Int32Array(Math.max(w, h));
	const z = new Float64Array(Math.max(w, h) + 1);
	const g = new Float64Array(w * h);
	for (let i = 0; i < w * h; i++) g[i] = on[i] ? 0 : INF;
	const pass = (n, get, set) => {
		for (let i = 0; i < n; i++) f[i] = get(i);
		let k = 0;
		v[0] = 0;
		z[0] = -INF;
		z[1] = INF;
		for (let q = 1; q < n; q++) {
			let s;
			for (;;) {
				const p = v[k];
				s = (f[q] + q * q - (f[p] + p * p)) / (2 * q - 2 * p);
				if (s <= z[k] && k > 0) k--;
				else break;
			}
			k++;
			v[k] = q;
			z[k] = s;
			z[k + 1] = INF;
		}
		k = 0;
		for (let q = 0; q < n; q++) {
			while (z[k + 1] < q) k++;
			d[q] = (q - v[k]) * (q - v[k]) + f[v[k]];
		}
		for (let i = 0; i < n; i++) set(i, d[i]);
	};
	for (let x = 0; x < w; x++) pass(h, (y) => g[y * w + x], (y, val) => (g[y * w + x] = val));
	for (let y = 0; y < h; y++) pass(w, (x) => g[y * w + x], (x, val) => (g[y * w + x] = val));
	return g;
}

function boxBlurAlpha(a, w, h, r, passes = 3) {
	let src = a;
	for (let p = 0; p < passes; p++) {
		const tmp = new Float32Array(w * h);
		for (let y = 0; y < h; y++) {
			let sum = 0;
			for (let x = -r; x <= r; x++) sum += src[y * w + Math.min(w - 1, Math.max(0, x))];
			for (let x = 0; x < w; x++) {
				tmp[y * w + x] = sum / (2 * r + 1);
				sum += src[y * w + Math.min(w - 1, x + r + 1)] - src[y * w + Math.max(0, x - r)];
			}
		}
		const out = new Float32Array(w * h);
		for (let x = 0; x < w; x++) {
			let sum = 0;
			for (let y = -r; y <= r; y++) sum += tmp[Math.min(h - 1, Math.max(0, y)) * w + x];
			for (let y = 0; y < h; y++) {
				out[y * w + x] = sum / (2 * r + 1);
				sum += tmp[Math.min(h - 1, y + r + 1) * w + x] - tmp[Math.max(0, y - r) * w + x];
			}
		}
		src = out;
	}
	return src;
}

// ----------------------------------------------------------------------------- composition

const S = 1024; // compose size; delivered at 512

function lerp(a, b, t) {
	return a + (b - a) * t;
}
const smooth = (e0, e1, x) => {
	const t = Math.max(0, Math.min(1, (x - e0) / (e1 - e0)));
	return t * t * (3 - 2 * t);
};

// signed distance to a rounded square inset by `inset`
function rrSdf(x, y, half, r) {
	const qx = Math.abs(x - S / 2) - (half - r);
	const qy = Math.abs(y - S / 2) - (half - r);
	return Math.hypot(Math.max(qx, 0), Math.max(qy, 0)) + Math.min(Math.max(qx, qy), 0) - r;
}

function plate(cx, cy, seed) {
	const img = blank(S, S);
	for (let y = 0; y < S; y++)
		for (let x = 0; x < S; x++) {
			const i = (y * S + x) * 4;
			const sd = rrSdf(x + 0.5, y + 0.5, S / 2, S * 0.17);
			const a = 1 - smooth(-1.2, 1.2, sd);
			if (a <= 0) continue;
			// midnight plum, lighter toward the upper centre, teal-dark at the lower rim
			const r = Math.hypot(x - S / 2, y - S * 0.42) / (S * 0.72);
			const t = Math.min(1, r * r);
			let col = [0, 1, 2].map((c) => lerp(PLUM_HI[c], PLUM_LO[c], t));
			const low = smooth(0.55, 1.0, y / S) * 0.5;
			col = col.map((v, c) => lerp(v, TEAL[c], low * 0.6));
			// faint paper grain
			const n = Math.sin(x * 12.9898 + y * 78.233 + seed) * 43758.5453;
			const grain = (n - Math.floor(n) - 0.5) * 0.02;
			// inner rim line
			const rim = (1 - smooth(1.5, 4, Math.abs(sd + 14))) * 0.5;
			col = col.map((v, c) => lerp(v + grain, LINE[c], rim));
			img.px[i] = col[0] * a;
			img.px[i + 1] = col[1] * a;
			img.px[i + 2] = col[2] * a;
			img.px[i + 3] = a;
		}
	return img;
}

// soft candle pool: additive warm glow behind the object, plus a small bright core
function pool(img, cx, cy, r) {
	for (let y = 0; y < S; y++)
		for (let x = 0; x < S; x++) {
			const i = (y * S + x) * 4;
			const a = img.px[i + 3];
			if (a <= 0) continue;
			const d = Math.hypot((x - cx) / 1.0, (y - cy) / 0.92) / r;
			const g = Math.exp(-d * d * 2.4) * 0.62 + Math.exp(-d * d * 9) * 0.22;
			for (let c = 0; c < 3; c++) img.px[i + c] = Math.min(a, img.px[i + c] + CANDLE[c] * g * a * 0.8);
		}
}

function compose(key) {
	const src = decodePng(join(RENDERS, `${key}.png`));
	const trimmed = crop(src, bbox(src));
	// scale the object to ~75% of the plate; keep every pixel (with its outline) inside the circle
	let target = 0.75 * S;
	let obj;
	let b;
	let ox;
	let oy;
	const OUTLINE = 11;
	for (let attempt = 0; attempt < 12; attempt++) {
		const k = target / Math.max(trimmed.w, trimmed.h);
		obj = resize(trimmed, Math.round(trimmed.w * k), Math.round(trimmed.h * k));
		ox = Math.round((S - obj.w) / 2);
		oy = Math.round((S - obj.h) / 2);
		// farthest opaque pixel from the plate centre
		let far = 0;
		for (let y = 0; y < obj.h; y++)
			for (let x = 0; x < obj.w; x++)
				if (obj.px[(y * obj.w + x) * 4 + 3] > 0.2) far = Math.max(far, Math.hypot(x + ox - S / 2, y + oy - S / 2));
		if (far + OUTLINE <= S * 0.47) break;
		target *= 0.965;
	}
	// full-size layers
	const objFull = blank(S, S);
	over(objFull, obj, ox, oy);
	const on = new Uint8Array(S * S);
	for (let i = 0; i < S * S; i++) on[i] = objFull.px[i * 4 + 3] > 0.3 ? 1 : 0;
	const dist2 = edt(on, S, S);
	// ink outline: an offset disc (slightly squarish rim via smoothstep), under the object
	const ink = blank(S, S);
	for (let i = 0; i < S * S; i++) {
		const d = Math.sqrt(dist2[i]);
		const a = 1 - smooth(OUTLINE - 1.2, OUTLINE + 0.6, d);
		ink.px[i * 4] = INK[0] * a;
		ink.px[i * 4 + 1] = INK[1] * a;
		ink.px[i * 4 + 2] = INK[2] * a;
		ink.px[i * 4 + 3] = a;
	}
	// drop shadow: blurred silhouette (with outline), dropped a little, behind everything on the plate
	const alpha = new Float32Array(S * S);
	for (let i = 0; i < S * S; i++) alpha[i] = ink.px[i * 4 + 3];
	const blurred = boxBlurAlpha(alpha, S, S, 14, 3);
	const shadow = blank(S, S);
	for (let y = 0; y < S; y++)
		for (let x = 0; x < S; x++) {
			const sy = Math.max(0, y - 26);
			const a = blurred[sy * S + x] * 0.55;
			const i = (y * S + x) * 4;
			shadow.px[i] = 0.02 * a;
			shadow.px[i + 1] = 0.01 * a;
			shadow.px[i + 2] = 0.04 * a;
			shadow.px[i + 3] = a;
		}
	// object centre of mass for the candle pool
	const cx = ox + obj.w / 2;
	const cy = oy + obj.h / 2 + S * 0.03;
	const base = plate(cx, cy, key.length * 7);
	pool(base, cx, cy, S * 0.4);
	// clip the shadow to the plate
	for (let i = 0; i < S * S; i++) {
		const pa = base.px[i * 4 + 3];
		for (let c = 0; c < 4; c++) shadow.px[i * 4 + c] *= pa;
	}
	over(base, shadow, 0, 0, 1);
	over(base, ink, 0, 0, 1);
	over(base, objFull, 0, 0, 1);
	return resize(base, 512, 512);
}

// ----------------------------------------------------------------------------- review sheet

function circleCrop(img, px) {
	const small = resize(img, px, px);
	const r = px / 2;
	for (let y = 0; y < px; y++)
		for (let x = 0; x < px; x++) {
			const a = 1 - smooth(r - 1.2, r, Math.hypot(x + 0.5 - r, y + 0.5 - r));
			for (let c = 0; c < 4; c++) small.px[(y * px + x) * 4 + c] *= a;
		}
	return small;
}

function sheet(imgs) {
	const pad = 24;
	const W = pad + imgs.length * (512 + pad);
	// row 1: 512 plates; row 2: 150 circles on dark and on light (what Roblox shows), plus 64 / 40 px
	const H = pad + 512 + pad + 150 + pad + 150 + pad;
	const out = blank(W, H);
	const fill = (x0, y0, w, h, col) => {
		for (let y = y0; y < y0 + h; y++)
			for (let x = x0; x < x0 + w; x++) {
				const i = (y * W + x) * 4;
				out.px[i] = col[0];
				out.px[i + 1] = col[1];
				out.px[i + 2] = col[2];
				out.px[i + 3] = 1;
			}
	};
	fill(0, 0, W, pad + 512 + pad, hex("#0C0A12"));
	fill(0, pad + 512 + pad, W, 150 + pad, hex("#17141F"));
	fill(0, pad + 512 + pad + 150 + pad, W, 150 + pad, hex("#ECE6DA"));
	imgs.forEach((img, i) => {
		const x = pad + i * (512 + pad);
		over(out, img, x, pad);
		const y1 = pad + 512 + pad;
		over(out, circleCrop(img, 150), x, y1);
		over(out, circleCrop(img, 64), x + 190, y1 + 43);
		over(out, circleCrop(img, 40), x + 280, y1 + 55);
		over(out, circleCrop(img, 150), x, y1 + 150 + pad);
		over(out, circleCrop(img, 64), x + 190, y1 + 150 + pad + 43);
		over(out, circleCrop(img, 40), x + 280, y1 + 150 + pad + 55);
	});
	return out;
}

// ----------------------------------------------------------------------------- main

mkdirSync(OUT, { recursive: true });
const done = [];
for (const key of KEYS) {
	const img = compose(key);
	writeFileSync(join(OUT, `${key}_512.png`), encodePng({ w: 512, h: 512, px: img.px }));
	done.push(img);
	console.log("gamepass:", key);
}
const s = sheet(done);
writeFileSync(join(OUT, "review_sheet.png"), encodePng(s));
console.log("gamepass: review_sheet");
