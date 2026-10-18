// Hand-drawn digits 0-9 and the thousands comma in the SPOOKSIDE lettering hand, for coin amounts.
// The brand alphabet (tools/ui-art/lettering.mjs) has no digits yet, so these are drawn here with
// the same proportions as lib/lettering.mjs (cap height 1, stroke 0.25, ink outline 0.075, a
// dropped ink shadow, per-glyph lean and lift), like `one()` in art/launch/source/progression.mjs.
// Seeded, so a rebuild is stable. LAUNCH ART ONLY: if the brand ever gets digits, use those.

import { noise1, rng } from "../../../../tools/ui-art/raster.mjs";
import { smoothPath } from "../lib/shapes.mjs";

const STROKE = 0.25;
const OUTLINE = 0.075;
const DROP = 0.075;
const TRACK = 0.08;
const deg = Math.PI / 180;

// Skeletons in em (x right, y down, 0..1 cap). `c` is a smooth curve, `l` a straight polyline.
const D = {
	0: { w: 0.52, s: [{ c: [[0.26, 0], [0.47, 0.12], [0.53, 0.5], [0.45, 0.88], [0.25, 1], [0.06, 0.88], [-0.01, 0.5], [0.06, 0.13], [0.26, 0], [0.4, 0.06]] }] },
	1: { w: 0.26, s: [{ l: [[0, 0.2], [0.2, 0.01], [0.21, 1]] }] },
	2: { w: 0.5, s: [{ c: [[0.03, 0.22], [0.18, 0.02], [0.4, 0.04], [0.48, 0.26], [0.34, 0.54], [0.02, 0.99]] }, { l: [[0.02, 0.99], [0.52, 0.97]] }] },
	3: { w: 0.5, s: [{ c: [[0.03, 0.12], [0.25, 0], [0.45, 0.12], [0.42, 0.34], [0.2, 0.46], [0.45, 0.58], [0.5, 0.82], [0.3, 1], [0.02, 0.9]] }] },
	4: { w: 0.54, s: [{ l: [[0.38, 1], [0.39, 0.01], [0.02, 0.66], [0.55, 0.65]] }] },
	5: { w: 0.5, s: [{ l: [[0.48, 0.02], [0.09, 0.04], [0.05, 0.45]] }, { c: [[0.05, 0.45], [0.26, 0.38], [0.47, 0.5], [0.5, 0.78], [0.3, 1], [0.02, 0.92]] }] },
	6: { w: 0.5, s: [{ c: [[0.44, 0.05], [0.22, 0.04], [0.05, 0.3], [0.02, 0.7], [0.2, 1], [0.44, 0.93], [0.5, 0.68], [0.3, 0.5], [0.05, 0.62]] }] },
	7: { w: 0.5, s: [{ l: [[0.01, 0.04], [0.52, 0.02], [0.19, 1]] }] },
	8: { w: 0.5, s: [{ c: [[0.26, 0.46], [0.07, 0.31], [0.1, 0.06], [0.3, 0], [0.46, 0.12], [0.41, 0.32], [0.26, 0.46], [0.04, 0.64], [0.06, 0.9], [0.28, 1], [0.5, 0.87], [0.48, 0.63], [0.26, 0.46]] }] },
	9: { w: 0.5, s: [{ c: [[0.48, 0.38], [0.3, 0.5], [0.06, 0.42], [0.04, 0.16], [0.26, 0], [0.48, 0.14], [0.47, 0.52], [0.34, 1]] }] },
	",": { w: 0.04, s: [{ l: [[0.06, 0.93], [-0.04, 1.12]] }], punct: true },
};

function layout(text, seed) {
	const random = rng(seed * 4517);
	const strokes = [];
	let x = 0;
	let flip = 1;
	let i = 0;
	for (const ch of text) {
		const g = D[ch];
		if (!g) throw new Error(`no digit ${ch}`);
		const rot = g.punct ? 0 : flip * (2 + random() * 4) * deg;
		flip = random() < 0.75 ? -flip : flip;
		const lift = g.punct ? 0 : (random() - 0.5) * 0.08;
		const sc = 0.96 + random() * 0.08;
		const cx = x + g.w / 2;
		const cos = Math.cos(rot);
		const sin = Math.sin(rot);
		g.s.forEach((st, k) => {
			const pts = (st.c ?? st.l).map(([gx, gy], j) => {
				const lx = (gx - g.w / 2) * sc + noise1(j * 0.5, seed * 100 + i * 13 + k) * 0.012;
				const ly = (gy - 0.5) * sc;
				return [cx + lx * cos - ly * sin, 0.5 + lift + lx * sin + ly * cos];
			});
			strokes.push({ pts, curve: !!st.c });
		});
		x += g.w + STROKE + (g.punct ? 0.14 : TRACK);
		i += 1;
	}
	return { strokes, width: x - STROKE - TRACK };
}

const f = (v) => (Math.round(v * 10) / 10).toString();

// An SVG <g> with the number centred on (cx, cy) at cap height `cap` px. Same options as wordSvg.
export function digitsSvg(text, cx, cy, cap, opts = {}) {
	const { face = "#F3E9D6", ink = "#1B1626", shadow = "#0E1018", shadowOpacity = 0.9, rotate = 0, seed = 1 } = opts;
	const { strokes, width } = layout(text, seed);
	const ox = cx - (width * cap) / 2;
	const oy = cy - cap / 2;
	const d = strokes
		.map(({ pts, curve }) => {
			const P = pts.map(([x, y]) => [ox + x * cap, oy + y * cap]);
			return curve ? smoothPath(P, false) : "M" + P.map(([x, y]) => `${f(x)} ${f(y)}`).join(" L");
		})
		.join(" ");
	const drop = DROP * cap;
	return [
		`<g fill="none" stroke-linecap="round" stroke-linejoin="round" transform="rotate(${rotate} ${f(cx)} ${f(cy)})">`,
		shadowOpacity > 0 ? `<path d="${d}" stroke="${shadow}" stroke-opacity="${shadowOpacity}" stroke-width="${f((STROKE + 2 * OUTLINE) * cap)}" transform="translate(${f(drop * 0.35)} ${f(drop)})"/>` : "",
		`<path d="${d}" stroke="${ink}" stroke-width="${f((STROKE + 2 * OUTLINE) * cap)}"/>`,
		`<path d="${d}" stroke="${face}" stroke-width="${f(STROKE * cap)}"/>`,
		`</g>`,
	].join("");
}

export function digitsWidth(text, cap) {
	return (layout(text, 1).width + STROKE + 2 * OUTLINE) * cap;
}

// 8000 -> "8,000"
export const group = (n) => String(n).replace(/\B(?=(\d{3})+(?!\d))/g, ",");
