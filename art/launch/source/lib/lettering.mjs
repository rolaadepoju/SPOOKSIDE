// SPOOKSIDE display lettering for launch art, as SVG groups that compose into larger pieces.
//
// The alphabet is SPOOKSIDE's own: the glyph skeletons are read straight out of
// tools/ui-art/lettering.mjs (the brand source), so a change there carries into launch art. This
// file only adds what the ads need and the brand file lacks ("?", "."), and returns vector strokes
// with a baked face colour instead of a white runtime-tinted face.

import { readFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { noise1, rng, spline } from "../../../../tools/ui-art/raster.mjs";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "..", "..", "..", "..");
const BRAND = join(root, "tools", "ui-art", "lettering.mjs");

// Same proportions as the brand lettering (cap height = 1).
const STROKE = 0.25;
const OUTLINE = 0.075;
const SHADOW_DROP = 0.075;
const TRACKING = 0.1;
const SPACE = 0.42;
const KERN = { T: -0.07, Y: -0.05, V: -0.04, A: -0.025 };
const KERN_AFTER_V2 = { L: -0.1 };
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

// Pull GLYPHS, BOWL_V2 and GLYPHS_V2 out of the brand file so there is one alphabet.
function loadBrandGlyphs() {
	const src = readFileSync(BRAND, "utf8");
	const start = src.indexOf("const GLYPHS = {");
	const end = src.indexOf("const glyphFor");
	if (start < 0 || end < 0) throw new Error("tools/ui-art/lettering.mjs: glyph table not found");
	const body = src.slice(start, end) + "\nreturn { GLYPHS, GLYPHS_V2 };";
	return new Function("arc", "curve", body)(arc, curve);
}
const { GLYPHS, GLYPHS_V2 } = loadBrandGlyphs();

// Launch-only punctuation, drawn in the same single-stroke hand.
const EXTRA = {
	"?": { w: 0.52, s: [curve([[0.02, 0.2], [0.14, 0.03], [0.36, 0], [0.52, 0.16], [0.46, 0.36], [0.26, 0.5], [0.24, 0.66]]), [[0.24, 0.99], [0.24, 1]]] },
	".": { w: 0, s: [[[0, 0.99], [0, 1]]] },
	",": { w: 0, s: [[[0.02, 0.96], [-0.06, 1.12]]] },
	"#": { w: 0.6, s: [[[0.2, 0.08], [0.14, 0.92]], [[0.46, 0.08], [0.4, 0.92]], [[0, 0.36], [0.6, 0.36]], [[0, 0.64], [0.6, 0.64]]] },
};

const glyphFor = (ch, forms) => EXTRA[ch] ?? ((forms === 2 && GLYPHS_V2[ch]) || GLYPHS[ch]);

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

// Lay a line of text out in em units. Returns strokes plus the ink box.
function layout(text, { seed = 1, tilt = 1, forms = 2 } = {}) {
	const random = rng(seed * 7919);
	const strokes = [];
	let x = 0;
	let flip = random() < 0.5 ? 1 : -1;
	let index = 0;
	for (const ch of text) {
		if (ch === " ") {
			x += SPACE;
			continue;
		}
		const glyph = glyphFor(ch, forms);
		if (!glyph) throw new Error(`no letter ${ch} in "${text}"`);
		if (index > 0) x += KERN[ch] ?? 0;
		const punct = ch === "." || ch === "," || ch === "?" || ch === "!";
		const rot = punct ? 0 : flip * (2.5 + random() * 5) * tilt * deg;
		flip = random() < 0.78 ? -flip : flip;
		const lift = punct ? 0 : (random() - 0.5) * 0.12 * tilt;
		const scale = 0.95 + random() * 0.1;
		const cx = x + glyph.w / 2;
		const cos = Math.cos(rot);
		const sin = Math.sin(rot);
		glyph.s.forEach((stroke, k) => {
			const s = seed * 1000 + index * 37 + k;
			const pts = expand(stroke).map(([gx, gy], i) => {
				const drift = noise1(i * 0.35, s) * 0.018;
				const lx = (gx - glyph.w / 2) * scale + drift;
				const ly = (gy - 0.5) * scale + noise1(i * 0.35 + 50, s) * 0.018;
				return [cx + lx * cos - ly * sin, 0.5 + lift + lx * sin + ly * cos];
			});
			strokes.push(pts);
		});
		x += glyph.w + STROKE + TRACKING + (KERN[ch] ?? 0) + (forms === 2 ? (KERN_AFTER_V2[ch] ?? 0) : 0);
		index += 1;
	}
	return { strokes, width: x - STROKE - TRACKING };
}

const f = (v) => (Math.round(v * 10) / 10).toString();

// An SVG <g> with the word centred on (cx, cy) at cap height `cap` px.
// opts: face, ink, shadow, shadowOpacity, seed, tilt, rotate (deg), outline (em), drop (em)
export function wordSvg(text, cx, cy, cap, opts = {}) {
	const { face = "#F3E9D6", ink = "#1B1626", shadow = "#0E1018", shadowOpacity = 0.9, rotate = 0 } = opts;
	const outline = opts.outline ?? OUTLINE;
	const drop = (opts.drop ?? SHADOW_DROP) * cap;
	const { strokes, width } = layout(text, opts);
	const ox = cx - (width * cap) / 2;
	const oy = cy - cap / 2;
	const d = strokes
		.map((pts) => "M" + pts.map(([x, y]) => `${f(ox + x * cap)} ${f(oy + y * cap)}`).join(" L"))
		.join(" ");
	const ow = f((STROKE + 2 * outline) * cap);
	const fw = f(STROKE * cap);
	return [
		`<g fill="none" stroke-linecap="round" stroke-linejoin="round" transform="rotate(${rotate} ${f(cx)} ${f(cy)})">`,
		shadowOpacity > 0
			? `<path d="${d}" stroke="${shadow}" stroke-opacity="${shadowOpacity}" stroke-width="${ow}" transform="translate(${f(drop * 0.35)} ${f(drop)})"/>`
			: "",
		`<path d="${d}" stroke="${ink}" stroke-width="${ow}"/>`,
		`<path d="${d}" stroke="${face}" stroke-width="${fw}"/>`,
		`</g>`,
	].join("");
}

// Width in px of a line at cap height `cap` (for fitting text to a box).
export function wordWidth(text, cap, opts = {}) {
	return (layout(text, opts).width + STROKE + 2 * (opts.outline ?? OUTLINE)) * cap;
}
