// SPOOKSIDE Ranked badge ladder v2 (canonical): Bronze III .. Diamond I, Master, Nightmare,
// Spookside Legend. The ladder is the one in src/shared/Ranked/RankedMath.luau and
// docs/architecture/RANKED_SYSTEM.md. Supersedes art/launch/ranked/ (Wick..Crowned).
//
// One family (Midnight Paper & Ink, Crooked & Candlelit): every badge is an ink-edged painted
// seal with an ink plate dropped under it, a painted rim band in the tier's material, a carved
// inner ink line, a dark painted face and the crescent.
//
// Silhouette by tier, so the ladder reads without colour:
//   Bronze   plain crooked round seal
//   Silver   round seal with soft wax-seal scallops
//   Gold     round seal with sixteen short crooked points (a candlelit sun seal)
//   Platinum eight-point cut star seal, blunt points, teal rivets
//   Diamond  eight-point cut star seal, long sharp points, faceted moonlit glass
//   Master   the crescent moon itself, a candelabra of three candles in its cradle
//   Nightmare an ink mask with carved candle eyes, curled candle horns and a stitched grin
//   Spookside Legend a full moon carved with the Curl, five-candle crown, ribbon and a ring of sparks
//
// Divisions advance by STRUCTURE (III is the entry, I is the top of a tier):
//   III  the bare seal and its crescent
//   II   + a candle crest on a sconce cup, + a second rim ring
//   I    + a crown of three candles, + a second rim ring, + a ribbon across the foot
//
// Two drawings per badge: `full` (128 px and up) and `small` (32 and 64 px): small drops the
// grain, craters, sparks and thin lines and fattens ink and flames.
//
// Usage: node art/launch/source/ranked_v2/ladder.mjs
// Writes art/launch/ranked/v2/{badges,source,sheets}.

import { readFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { blob, curlPoints, DEG, fmt, jitter, polyPath, smoothPath, subdivide, transform } from "../lib/shapes.mjs";
import { wordSvg, wordWidth } from "../lib/lettering.mjs";
import { C, candle, carvedEye, crescentPath, curlStroke, flame, glow as kitGlow, spark } from "../lib/kit.mjs";

// A glow whose circle always stays inside the 512 canvas, so no square edge shows when cropped.
function glow(cx, cy, r, color, id, opacity) {
	const room = Math.min(cx, cy, 512 - cx, 512 - cy) - 2;
	return kitGlow(cx, cy, Math.max(20, Math.min(r, room)), color, id, opacity);
}
import { close, htmlToPng, open, svgToPng, writeText } from "./render.mjs";

const here = dirname(fileURLToPath(import.meta.url));
const OUT = resolve(here, "..", "..", "ranked", "v2");

const CX = 256;
const BY = 304; // body centre: the head room above holds the division crests
const R = 152; // body radius for the division seals

// ---------------------------------------------------------------------------------------------
// Tier bodies. Each returns a function k -> points (1 = outer edge, <1 = inset), plus where the
// crest candles stand and whether the path is drawn smooth or cut.

function roundBody(seed, profile) {
	const soft = profile ? (t) => 1 + 0.3 * (profile(t) - 1) : undefined;
	return {
		kind: "round",
		smooth: !profile || profile.smooth,
		pts: (k) => blob(CX, BY, R * k, R * 0.97 * k, { seed, wob: 0.022, n: 160, lean: -4, profile: k > 0.97 ? profile : soft }),
		// crest stands on the rim at these angles from vertical (deg) and radius
		mount: (a) => {
			const r = R * 0.95;
			return [CX + Math.sin(a * DEG) * r, BY - Math.cos(a * DEG) * r * 0.97];
		},
		crownAngles: [-40, 0, 40],
		legendAngles: [-56, -28, 0, 28, 56],
	};
}

const scallop = Object.assign((t) => 1 + 0.05 * Math.cos(14 * t), { smooth: true });
// twelve soft crooked points: a candlelit sun seal (smooth path rounds the tips, never a gear)
const sunPoints = Object.assign((t) => 1 + 0.075 * (1 - 2 * Math.abs(Math.sin(6 * t + 0.2))) ** 1, { smooth: true });

function starBody(seed, { outer, inner, rot = 0 }) {
	const verts = (k) => {
		const pts = [];
		for (let i = 0; i < 16; i++) {
			const a = (i / 16) * Math.PI * 2 - Math.PI / 2 + rot * DEG;
			const r = (i % 2 === 0 ? outer : inner) * R * k * (1 + 0.025 * Math.sin(i * 2.3 + seed));
			pts.push([CX + Math.cos(a) * r, BY + Math.sin(a) * r]);
		}
		return pts;
	};
	return {
		kind: "star",
		smooth: false,
		verts,
		pts: (k) => jitter(subdivide(verts(k), 9), 1.2, seed),
		mount: (a) => {
			const r = outer * R * 0.93;
			return [CX + Math.sin(a * DEG) * r, BY - Math.cos(a * DEG) * r];
		},
		crownAngles: [-45, 0, 45],
	};
}

// ---------------------------------------------------------------------------------------------
// Tier materials: painted, never chrome. rim = band base, light = its lit side, deep = shade.

const TIERS = [
	{
		id: "bronze",
		name: "BRONZE",
		body: roundBody(21),
		rim: C.copper,
		light: "#EDB27A",
		deep: "#8E5226",
		face: ["#5C3727", "#2C1A1C"],
		moon: "#F2C690",
		moonShade: "#C98A55",
		glow: C.amber,
	},
	{
		id: "silver",
		name: "SILVER",
		body: roundBody(22, scallop),
		rim: C.silver,
		light: "#F1F3FA",
		deep: "#8A92AE",
		face: ["#343D5E", "#1A1E30"],
		moon: "#EEF1F8",
		moonShade: C.moonText,
		glow: C.moonText,
	},
	{
		id: "gold",
		name: "GOLD",
		body: roundBody(23, sunPoints),
		rim: C.candle,
		light: C.candleBright,
		deep: C.candleDeep,
		face: ["#4E2D62", "#24162F"],
		moon: C.candleBright,
		moonShade: C.candle,
		glow: C.candle,
	},
	{
		id: "platinum",
		name: "PLATINUM",
		body: starBody(24, { outer: 1.1, inner: 0.9 }),
		rim: "#CFE4E1",
		light: "#F1FAF8",
		deep: "#7FA9A6",
		face: ["#22605F", C.tealDeep],
		moon: "#E4F5F2",
		moonShade: "#9FD3CD",
		glow: C.teal,
		accent: C.teal,
	},
	{
		id: "diamond",
		name: "DIAMOND",
		body: starBody(25, { outer: 1.2, inner: 0.84 }),
		rim: "#D6DDF4",
		light: "#F4F2FF",
		deep: "#8C8AC8",
		face: ["#8E96D6", "#4A4C8E"],
		facets: ["#9AA4E0", "#7C84C8", "#79C2C8", "#B4BBEA", "#6A72B8", "#A9D6DA"],
		moon: "#F7F3FF",
		moonShade: "#C9C3EC",
		glow: "#B8C4EC",
	},
];

// ---------------------------------------------------------------------------------------------
// Pieces

const pathD = (pts, smooth) => (smooth ? smoothPath(pts) : polyPath(pts));

function defsFor(id, t) {
	return (
		`<radialGradient id="face-${id}" cx="0.38" cy="0.3" r="0.85"><stop offset="0" stop-color="${t.face[0]}"/><stop offset="1" stop-color="${t.face[1]}"/></radialGradient>` +
		`<linearGradient id="rim-${id}" x1="0.1" y1="0" x2="0.75" y2="1"><stop offset="0" stop-color="${t.light}"/><stop offset="0.42" stop-color="${t.rim}"/><stop offset="1" stop-color="${t.deep}"/></linearGradient>` +
		`<linearGradient id="band-${id}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${t.light}"/><stop offset="1" stop-color="${t.rim}"/></linearGradient>` +
		`<filter id="grain-${id}" x="0" y="0" width="1" height="1"><feTurbulence type="fractalNoise" baseFrequency="0.9" numOctaves="2" seed="${id.length * 7}"/><feColorMatrix values="0 0 0 0 0.1  0 0 0 0 0.08  0 0 0 0 0.14  0 0 0 0.5 0"/></filter>`
	);
}

// Dropped ink plate + filled shape with its ink edge.
function plate(d, fill, inkW) {
	return (
		`<g transform="translate(9 13)"><path d="${d}" fill="${C.shadow}" fill-opacity="0.9" stroke="${C.shadow}" stroke-opacity="0.9" stroke-width="${inkW}" stroke-linejoin="round"/></g>` +
		`<path d="${d}" fill="${fill}" stroke="${C.ink}" stroke-width="${inkW}" stroke-linejoin="round"/>`
	);
}

// A sconce cup the crest candle stands in, in the tier's material. (x, y) = where it meets the rim.
function cup(x, y, lean, id, { small, w = 1 }) {
	const s = w * (small ? 1.15 : 1);
	const pts = transform(
		[
			[-30 * s, -34 * s],
			[-36 * s, -40 * s],
			[36 * s, -42 * s],
			[30 * s, -34 * s],
			[20 * s, 6],
			[-20 * s, 8],
		].map(([px, py]) => [x + px, y + py]),
		{ rot: lean, ox: x, oy: y },
	);
	const top = transform([[x, y - 38 * s]], { rot: lean, ox: x, oy: y })[0];
	return { svg: plate(polyPath(pts), `url(#band-${id})`, small ? 20 : 14), top };
}

function crestCandle(x, y, lean, id, h, { small, seed, w = 1 }) {
	const c = cup(x, y, lean, id, { small, w });
	const cw = (small ? 46 : 38) * w;
	const ch = h * (small ? 0.9 : 1);
	const fh = small ? ch * 1.05 : ch * 0.82;
	return c.svg + candle(c.top[0], c.top[1] + 4, cw, ch, { small, lean, seed, flameH: fh });
}

// The banner ribbon across the foot of a seal (division I, Legend).
function ribbon(id, { small, y = BY + R * 0.6, half = 150, fill }) {
	const f = fill ?? `url(#rim-${id})`;
	const inkW = small ? 22 : 16;
	const sag = 16;
	const band = [
		[CX - half, y - 4],
		[CX - half * 0.5, y + sag * 0.6],
		[CX, y + sag],
		[CX + half * 0.5, y + sag * 0.5],
		[CX + half, y - 6],
		[CX + half + 4, y + 40],
		[CX + half * 0.5, y + 40 + sag * 0.5],
		[CX, y + 42 + sag],
		[CX - half * 0.5, y + 40 + sag * 0.6],
		[CX - half - 2, y + 42],
	];
	const tail = (dir) => {
		const x0 = CX + dir * (half - 22);
		const pts = [
			[x0, y + 2],
			[x0 + dir * 70, y + 18],
			[x0 + dir * 52, y + 44],
			[x0 + dir * 78, y + 72],
			[x0 + dir * 4, y + 60],
		];
		return polyPath(pts);
	};
	let s = "";
	s += plate(tail(-1), `url(#rim-${id})`, inkW);
	s += plate(tail(1), `url(#rim-${id})`, inkW);
	// the fold shade where each tail tucks under the band
	if (!small) {
		for (const dir of [-1, 1]) {
			const x0 = CX + dir * half;
			s += `<path d="${polyPath([[x0, y - 2], [x0 + dir * 18, y + 12], [x0 + dir * 6, y + 40]])}" fill="${C.ink}" opacity="0.55"/>`;
		}
	}
	s += plate(smoothPath(band, true, 0.5), f, inkW);
	if (!small) s += `<path d="${smoothPath([[CX - half + 14, y + 22], [CX, y + 22 + sag], [CX + half - 14, y + 20]], false)}" fill="none" stroke="${C.ink}" stroke-width="5" stroke-linecap="round" opacity="0.6"/>`;
	return s;
}

// ---------------------------------------------------------------------------------------------
// Division seals

function sealSvg(t, div, small) {
	const id = `${t.id}${div}-${small ? "s" : "f"}`;
	const b = t.body;
	const inkW = small ? 30 : 22;
	// III: one wide painted rim. II and I: two rims (outer band + lit inner ring).
	const faceK = div === 3 ? (small ? 0.78 : 0.8) : small ? 0.72 : 0.76;
	const ringK = small ? 0.86 : 0.88;
	const outerD = pathD(b.pts(1), b.smooth);
	const faceD = pathD(b.pts(faceK), b.smooth || b.kind === "round");
	const parts = [];
	parts.push(`<defs>${defsFor(id, t)}<clipPath id="clip-${id}"><path d="${faceD}"/></clipPath></defs>`);

	// division I wears its ribbon tails behind the seal; the band itself comes after the face
	parts.push(plate(outerD, `url(#rim-${id})`, inkW));

	if (b.kind === "star" && !small) {
		// cut-glass facet lines across the rim band, inner valley to outer point
		const o = b.verts(1);
		const ii = b.verts(faceK);
		let lines = "";
		for (let i = 0; i < 16; i++) lines += `M${fmt(ii[i][0])} ${fmt(ii[i][1])} L${fmt(o[i][0])} ${fmt(o[i][1])} `;
		parts.push(`<path d="${lines}" stroke="${t.deep}" stroke-width="4" stroke-linecap="round" opacity="0.8"/>`);
		// lit/shaded halves on each point
		let shade = "";
		for (let i = 0; i < 16; i += 2) {
			const a = o[i];
			const c1 = ii[i];
			const n = o[(i + 1) % 16];
			shade += `<path d="${polyPath([a, c1, n])}" fill="${t.deep}" opacity="0.32"/>`;
		}
		parts.push(shade);
	}

	if (div < 3) {
		// the second rim ring: a lit inner band with its own ink line
		const ringD = pathD(b.pts(ringK), b.smooth || b.kind === "round");
		parts.push(`<path d="${ringD}" fill="url(#band-${id})" stroke="${C.ink}" stroke-width="${small ? 14 : 9}" stroke-linejoin="round"/>`);
	}

	parts.push(`<path d="${faceD}" fill="url(#face-${id})" stroke="${C.ink}" stroke-width="${small ? 14 : 10}" stroke-linejoin="round"/>`);

	// face content, clipped to the face
	let inside = "";
	if (t.facets) {
		const v = b.verts(faceK);
		t.facets.length;
		for (let i = 0; i < 16; i++) {
			const a = v[i];
			const c = v[(i + 1) % 16];
			const ctr = [CX + 6, BY - 4];
			inside += `<path d="${polyPath([ctr, a, c])}" fill="${t.facets[i % t.facets.length]}" stroke="${small ? "none" : "#5A5C9E"}" stroke-width="3" stroke-linejoin="round" opacity="0.95"/>`;
		}
	}
	inside += glow(CX - 6, BY - 6, R * 0.95, t.glow, `g-${id}`, t.facets ? 0.55 : 0.5);
	if (!small) inside += `<rect width="512" height="512" filter="url(#grain-${id})" opacity="0.35"/>`;
	parts.push(`<g clip-path="url(#clip-${id})">${inside}</g>`);

	// the crescent
	const mr = small ? R * 0.6 : R * 0.54;
	const my = div === 1 ? BY - 12 : BY - 2;
	parts.push(`<path d="${crescentPath(CX - 8, my, mr, { bite: 0.82, dist: 0.52, dir: -32 })}" fill="${t.moon}" stroke="${C.ink}" stroke-width="${small ? 18 : 12}" stroke-linejoin="round"/>`);
	if (!small) {
		parts.push(`<circle cx="${CX - 8 - mr * 0.64}" cy="${my + mr * 0.12}" r="${mr * 0.1}" fill="${t.moonShade}"/>`);
		parts.push(`<circle cx="${CX - 8 - mr * 0.36}" cy="${my + mr * 0.6}" r="${mr * 0.07}" fill="${t.moonShade}"/>`);
		parts.push(`<circle cx="${CX - 8 - mr * 0.72}" cy="${my - mr * 0.34}" r="${mr * 0.055}" fill="${t.moonShade}"/>`);
		parts.push(spark(CX + mr * 0.62, my - mr * 0.28, 14, t.moon, 10));
	}

	if (t.accent && !small) {
		// teal rivets on every point (Platinum)
		const o = b.verts(0.94);
		for (let i = 0; i < 16; i += 2) parts.push(`<circle cx="${fmt(o[i][0] * 0.96 + CX * 0.04)}" cy="${fmt(o[i][1] * 0.96 + BY * 0.04)}" r="9" fill="${t.accent}" stroke="${C.ink}" stroke-width="5"/>`);
	}
	if (t.accent && small) {
		const o = b.verts(0.94);
		for (const i of [2, 6, 10, 14]) parts.push(`<circle cx="${fmt(o[i][0] * 0.95 + CX * 0.05)}" cy="${fmt(o[i][1] * 0.95 + BY * 0.05)}" r="13" fill="${t.accent}" stroke="${C.ink}" stroke-width="7"/>`);
	}

	if (div === 1) parts.push(ribbon(id, { small }));

	// crests
	if (div === 2) {
		const [x, y] = b.mount(0);
		if (!small) parts.push(glow(x, y - 70, 70, C.candle, `cg-${id}`, 0.5));
		parts.push(crestCandle(x, y, -3, id, 62, { small, seed: 7 }));
	}
	if (div === 1) {
		const hs = [48, 64, 48];
		if (!small) parts.push(glow(CX, b.mount(0)[1] - 70, 120, C.candle, `cg-${id}`, 0.5));
		// sides first so the centre candle sits on top
		for (const i of [0, 2, 1]) {
			const a = b.crownAngles[i];
			const [x, y] = b.mount(a);
			parts.push(crestCandle(x, y, a * 0.55, id, hs[i], { small, seed: 71 + i, w: i === 1 ? 1 : 0.9 }));
		}
		if (!small) {
			// two little curls between the candles
			for (const dir of [-1, 1]) {
				const [x, y] = b.mount(dir * 21);
				const pts = curlPoints(x + dir * 2, y - 26, 14, 1.1, { start: dir > 0 ? 200 : -20, dir, inner: 0.25, seed: 5 + dir });
				parts.push(curlStroke(pts, 7, t.light, { small }));
			}
		}
	}
	return parts.join("\n");
}

// ---------------------------------------------------------------------------------------------
// Top ranks

// Two-circle crescent: circle O minus circle B.
function crescentD(cx, cy, r, bx, by, rb) {
	const d = Math.hypot(bx - cx, by - cy);
	const ux = (bx - cx) / d;
	const uy = (by - cy) / d;
	const x = (d * d + r * r - rb * rb) / (2 * d);
	const h = Math.sqrt(Math.max(0, r * r - x * x));
	const p1 = [cx + ux * x - uy * h, cy + uy * x + ux * h];
	const p2 = [cx + ux * x + uy * h, cy + uy * x - ux * h];
	return `M${fmt(p1[0])} ${fmt(p1[1])} A${fmt(r)} ${fmt(r)} 0 1 1 ${fmt(p2[0])} ${fmt(p2[1])} A${fmt(rb)} ${fmt(rb)} 0 0 0 ${fmt(p1[0])} ${fmt(p1[1])} Z`;
}

const MASTER = {
	id: "master",
	rim: C.moonText,
	light: "#EEF0FA",
	deep: "#767DA6",
	face: ["#FBF3E2", "#D9C9A8"],
	glow: "#9C8CD0",
};

function masterSvg(small) {
	const t = MASTER;
	const id = `master-${small ? "s" : "f"}`;
	const inkW = small ? 30 : 22;
	const ox = 250;
	const oy = 290;
	const r = 214;
	const dir = -38 * DEG;
	const dist = r * 0.5;
	const bx = ox + Math.cos(dir) * dist;
	const by = oy + Math.sin(dir) * dist;
	const rb = r * 0.8;
	const outerD = crescentD(ox, oy, r, bx, by, rb);
	const th = small ? 26 : 24;
	const faceD = crescentD(ox, oy, r - th, bx, by, rb + th);
	const parts = [`<defs>${defsFor(id, t)}<clipPath id="clip-${id}"><path d="${faceD}"/></clipPath></defs>`];
	parts.push(plate(outerD, `url(#rim-${id})`, inkW));
	parts.push(`<path d="${faceD}" fill="url(#face-${id})" stroke="${C.ink}" stroke-width="${small ? 14 : 10}" stroke-linejoin="round"/>`);
	if (!small) {
		let craters = "";
		for (const [a, rr, cr] of [[150, 0.7, 20], [178, 0.62, 13], [126, 0.8, 11], [200, 0.78, 15], [104, 0.86, 9]]) {
			const x = ox + Math.cos(a * DEG) * r * rr;
			const y = oy + Math.sin(a * DEG) * r * rr;
			craters += `<circle cx="${fmt(x)}" cy="${fmt(y)}" r="${cr}" fill="${C.paperShade}"/>`;
		}
		parts.push(`<g clip-path="url(#clip-${id})">${craters}<rect width="512" height="512" filter="url(#grain-${id})" opacity="0.3"/></g>`);
	}
	// a candelabra of three candles standing in the crescent's cradle
	// they stand on the cradle floor (the bottom of the bite), nearly upright
	const stand = [
		[70, 48],
		[94, 64],
		[118, 50],
	];
	const order = [0, 2, 1];
	// candlelight is painted as an opaque warm patch on the moon face, inside the outline (no soft halo)
	parts.push(`<g clip-path="url(#clip-${id})"><circle cx="${fmt(bx - 6)}" cy="${fmt(by + rb + 26)}" r="${small ? 70 : 64}" fill="#FCE9BC"/></g>`);
	for (const i of order) {
		const [a, h] = stand[i];
		const x = bx + Math.cos(a * DEG) * (rb + 4);
		const y = by + Math.sin(a * DEG) * (rb + 4);
		const lean = (a - 94) * 0.3;
		parts.push(candle(x, y + 10, small ? 44 : 36, small ? h * 0.95 : h, { small, lean, seed: 90 + i, flameH: small ? h * 1.05 : h * 0.85 }));
	}
	if (!small) {
		parts.push(spark(ox + 150, oy - 168, 20, C.bone, 12));
		parts.push(spark(ox + 196, oy - 92, 12, C.candleBright, 0));
	}
	return parts.join("\n");
}

const NIGHTMARE = {
	id: "nightmare",
	rim: "#8A5CB0",
	light: "#B48CD6",
	deep: "#55346F",
	face: [C.plumHaze, C.ink],
	glow: C.candle,
};

function nightmareSvg(small) {
	const t = NIGHTMARE;
	const id = `nightmare-${small ? "s" : "f"}`;
	const inkW = small ? 30 : 22;
	const mx = 256;
	const my = 290;
	const mask = [
		[0, -138],
		[64, -134],
		[122, -104],
		[168, -46],
		[200, 2],
		[160, 50],
		[110, 118],
		[44, 178],
		[10, 196],
		[-26, 172],
		[-104, 118],
		[-156, 54],
		[-200, 6],
		[-170, -46],
		[-122, -106],
		[-62, -134],
	];
	const at = (k) => transform(mask.map(([x, y]) => [mx + x * k, my + y * k]), { rot: -3, ox: mx, oy: my });
	const outerD = smoothPath(at(1), true, 0.9);
	const faceD = smoothPath(at(0.84), true, 0.9);
	const parts = [`<defs>${defsFor(id, t)}<clipPath id="clip-${id}"><path d="${faceD}"/></clipPath></defs>`];
	// curled candle horns, behind the mask
	for (const dir of [-1, 1]) {
		const base = [mx + dir * 92, my - 104];
		const pts = [
			base,
			[mx + dir * 124, my - 146],
			[mx + dir * 150, my - 186],
			[mx + dir * 140, my - 222],
		];
		parts.push(curlStroke(pts, small ? 40 : 34, t.rim, { small }));
		if (!small) parts.push(`<path d="${smoothPath(pts, false)}" fill="none" stroke="${t.light}" stroke-width="10" stroke-linecap="round" transform="translate(${-dir * 6} -2)" opacity="0.8"/>`);
		parts.push(flame(mx + dir * 140, my - 254, small ? 66 : 54, { small, lean: dir * 10, seed: dir > 0 ? 3 : 8 }));
	}
	parts.push(plate(outerD, `url(#rim-${id})`, inkW));
	parts.push(`<path d="${faceD}" fill="url(#face-${id})" stroke="${C.ink}" stroke-width="${small ? 14 : 10}" stroke-linejoin="round"/>`);
	let inside = glow(mx, my - 6, 150, C.candle, `g-${id}`, 0.35);
	if (!small) inside += `<rect width="512" height="512" filter="url(#grain-${id})" opacity="0.35"/>`;
	parts.push(`<g clip-path="url(#clip-${id})">${inside}</g>`);
	// carved candle eyes
	const ew = small ? 52 : 46;
	const eh = small ? 36 : 30;
	parts.push(carvedEye(mx - 66, my - 8, ew, eh, { glowColor: C.candle, small, tilt: 14 }));
	parts.push(carvedEye(mx + 62, my - 12, ew, eh, { glowColor: C.candle, small, tilt: -14 }));
	// a crooked stitched grin, glowing from inside
	const grin = [
		[mx - 76, my + 64],
		[mx - 46, my + 86],
		[mx - 20, my + 70],
		[mx + 6, my + 94],
		[mx + 32, my + 72],
		[mx + 56, my + 88],
		[mx + 78, my + 60],
	];
	const gd = polyPath(grin, false);
	parts.push(`<path d="${gd}" fill="none" stroke="${C.ink}" stroke-width="${small ? 40 : 30}" stroke-linecap="round" stroke-linejoin="round"/>`);
	parts.push(`<path d="${gd}" fill="none" stroke="${C.amber}" stroke-width="${small ? 20 : 14}" stroke-linecap="round" stroke-linejoin="round"/>`);
	if (!small) {
		parts.push(`<path d="${gd}" fill="none" stroke="${C.candleBright}" stroke-width="5" stroke-linecap="round" stroke-linejoin="round"/>`);
		// forehead stitches
		let st = `M${mx - 20} ${my - 110} Q${mx + 4} ${my - 96} ${mx + 26} ${my - 112}`;
		for (const x of [-12, 4, 20]) st += ` M${mx + x - 6} ${my - 116} L${mx + x + 4} ${my - 96}`;
		parts.push(`<path d="${st}" fill="none" stroke="${t.light}" stroke-width="6" stroke-linecap="round"/>`);
	}
	return parts.join("\n");
}

const LEGEND = {
	id: "legend",
	rim: C.candle,
	light: C.candleBright,
	deep: C.candleDeep,
	face: ["#FFF6E2", "#E6D3AE"],
	glow: C.candleBright,
};

function legendSvg(small) {
	const t = LEGEND;
	const id = `legend-${small ? "s" : "f"}`;
	const inkW = small ? 30 : 22;
	const r = 168;
	const ly = 300;
	const body = (k) => blob(CX, ly, r * k, r * 0.98 * k, { seed: 61, wob: 0.02, n: 120, lean: -5 });
	const outerD = smoothPath(body(1));
	const ringD = smoothPath(body(0.88));
	const faceD = smoothPath(body(0.8));
	const parts = [`<defs>${defsFor(id, t)}<clipPath id="clip-${id}"><path d="${faceD}"/></clipPath>` + `<linearGradient id="rib-${id}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#7B4FA6"/><stop offset="1" stop-color="#4A2D66"/></linearGradient></defs>`];
	if (!small) {
		for (let i = 0; i < 7; i++) {
			const a = (-90 + (i - 3) * 30 + (i % 2 ? 6 : -4)) * DEG;
			const rr = i % 2 ? 236 : 226;
			if (Math.abs(i - 3) < 2) continue;
			parts.push(spark(CX + Math.cos(a) * rr, ly + 10 + Math.sin(a) * rr * 0.9, i % 2 ? 12 : 17, C.candleBright, i * 9));
		}
	}
	parts.push(plate(outerD, `url(#rim-${id})`, inkW));
	parts.push(`<path d="${ringD}" fill="url(#band-${id})" stroke="${C.ink}" stroke-width="${small ? 14 : 9}" stroke-linejoin="round"/>`);
	parts.push(`<path d="${faceD}" fill="url(#face-${id})" stroke="${C.ink}" stroke-width="${small ? 14 : 10}" stroke-linejoin="round"/>`);
	if (!small) {
		const shade = blob(CX + 34, ly + 30, 74, 66, { seed: 63, wob: 0.05 });
		parts.push(`<g clip-path="url(#clip-${id})"><path d="${smoothPath(shade)}" fill="${C.paperShade}" opacity="0.5"/><circle cx="${CX - 70}" cy="${ly - 50}" r="12" fill="${C.paperShade}" opacity="0.7"/><circle cx="${CX + 76}" cy="${ly - 62}" r="8" fill="${C.paperShade}" opacity="0.7"/><rect width="512" height="512" filter="url(#grain-${id})" opacity="0.3"/></g>`);
	}
	// the Curl, carved into the moon
	const carved = curlPoints(CX - 2, ly - 4, small ? 82 : 76, 1.45, { start: 160, dir: 1, seed: 64, inner: 0.16 });
	const cd = smoothPath(carved, false);
	parts.push(`<path d="${cd}" fill="none" stroke="${C.ink}" stroke-width="${small ? 40 : 30}" stroke-linecap="round"/>`);
	parts.push(`<path d="${cd}" fill="none" stroke="${C.candleDeep}" stroke-width="${small ? 24 : 18}" stroke-linecap="round"/>`);
	parts.push(`<path d="${cd}" fill="none" stroke="${C.candle}" stroke-width="${small ? 10 : 8}" stroke-linecap="round" transform="translate(-2 -3)"/>`);
	// ribbon in candlelit plum
	parts.push(ribbon(id, { small, y: ly + r * 0.62, half: 168, fill: `url(#rib-${id})` }).replaceAll(`url(#rim-${id})`, `url(#rib-${id})`));
	if (!small) parts.push(`<g opacity="0.95">${spark(CX, ly + r * 0.62 + 30, 13, C.candleBright, 0)}</g>`);
	// a five-candle crown
	const angles = small ? [-48, 0, 48, -24, 24] : [-56, 56, -28, 28, 0];
	const heights = { "-56": 40, 56: 40, "-28": 52, 28: 52, 0: 64, "-48": 40, 48: 40, "-24": 50, 24: 50 };
	for (const a of angles) {
		const x = CX + Math.sin(a * DEG) * r * 0.95;
		const y = ly - Math.cos(a * DEG) * r * 0.95 * 0.98;
		parts.push(crestCandle(x, y, a * 0.5, id, heights[a], { small, seed: 120 + a, w: a === 0 ? 1 : 0.86 }));
	}
	return parts.join("\n");
}

// ---------------------------------------------------------------------------------------------
// The ladder, ascending

const ROMAN = { 3: "III", 2: "II", 1: "I" };
const LADDER = [];
for (const t of TIERS)
	for (const div of [3, 2, 1])
		LADDER.push({ id: `${t.id}_${div}`, name: `${t.name} ${ROMAN[div]}`, tier: t.id, draw: (small) => sealSvg(t, div, small) });
LADDER.push({ id: "master", name: "MASTER", tier: "master", draw: masterSvg });
LADDER.push({ id: "nightmare", name: "NIGHTMARE", tier: "nightmare", draw: nightmareSvg });
LADDER.push({ id: "spookside_legend", name: "SPOOKSIDE LEGEND", tier: "legend", draw: legendSvg });

const docSvg = (body, title) =>
	`<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">\n<title>SPOOKSIDE rank: ${title}</title>\n${body}\n</svg>`;

// ---------------------------------------------------------------------------------------------

await open();
const SIZES = [32, 64, 128, 512];
const png = new Map(); // `${id}_${px}` -> path
for (const rk of LADDER) {
	const f = docSvg(rk.draw(false), rk.name);
	const s = docSvg(rk.draw(true), rk.name);
	writeText(join(OUT, "source", `rank_${rk.id}.svg`), f + "\n");
	writeText(join(OUT, "source", `rank_${rk.id}_small.svg`), s + "\n");
	for (const px of SIZES) {
		const p = join(OUT, "badges", `${px}`, `rank_${rk.id}_${px}.png`);
		await svgToPng(px <= 64 ? s : f, px, px, p);
		png.set(`${rk.id}_${px}`, p);
	}
}

const uri = (id, px) => `data:image/png;base64,${readFileSync(png.get(`${id}_${px}`)).toString("base64")}`;
const img = (id, px, x, y, size = px, extra = "") =>
	`<image href="${uri(id, px)}" x="${x}" y="${y}" width="${size}" height="${size}" style="image-rendering:pixelated" ${extra}/>`;
const sheet = (w, h, body, title) =>
	`<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}"><title>${title}</title>${body}</svg>`;
const SANS = `font-family="Inter, 'Helvetica Neue', Arial, sans-serif" font-weight="700"`;
const label = (x, y, text, size, fill, anchor = "middle", spacing = 2) =>
	`<text x="${x}" y="${y}" text-anchor="${anchor}" ${SANS} font-size="${size}" letter-spacing="${spacing}" fill="${fill}">${text}</text>`;
const flatDefs = `<defs><filter id="flat"><feColorMatrix values="0 0 0 0 0.04  0 0 0 0 0.03  0 0 0 0 0.06  0 0 0 1 0"/></filter></defs>`;

async function blowUp(src, w, h, out, k = 4) {
	const b64 = readFileSync(src).toString("base64");
	await htmlToPng(
		`<!doctype html><html><head><style>html,body{margin:0;background:transparent}img{display:block;image-rendering:pixelated;width:${w * k}px;height:${h * k}px}</style></head><body><img src="data:image/png;base64,${b64}"></body></html>`,
		w * k,
		h * k,
		out,
	);
}

// Ladder sheet: 3 rows of 6, ascending, names in brand lettering, numerals with the I glyph.
{
	const cols = 6;
	const cw = 320;
	const bs = 250;
	const rowH = 430;
	const W = cols * cw + 80;
	const H = 170 + 3 * rowH + 60;
	let b = `<rect width="${W}" height="${H}" fill="${C.tealDeep}"/>`;
	b += `<defs><radialGradient id="vig" cx="0.5" cy="0.45" r="0.75"><stop offset="0.5" stop-color="#000" stop-opacity="0"/><stop offset="1" stop-color="#0E1018" stop-opacity="0.75"/></radialGradient></defs><rect width="${W}" height="${H}" fill="url(#vig)"/>`;
	b += wordSvg("RANKED", W / 2, 92, 72, { seed: 3, tilt: 0.8, face: C.bone });
	LADDER.forEach((rk, i) => {
		const col = i % cols;
		const row = Math.floor(i / cols);
		const x = 40 + col * cw;
		const y = 170 + row * rowH;
		b += img(rk.id, 512, x + (cw - bs) / 2, y, bs);
		const top = i >= 15;
		const opts = { seed: 40 + i, tilt: 0.7, face: top ? C.candle : C.bone };
		const cap = Math.min(40, (40 * (cw - 30)) / wordWidth(rk.name, 40, opts));
		b += wordSvg(rk.name, x + cw / 2, y + bs + 50, cap, opts);
		b += label(x + cw / 2, y + bs + 112, `${i + 1} / 18`, 20, C.moonText, "middle", 3);
	});
	b += label(40, H - 30, "SPOOKSIDE RANKED LADDER V2 · ASCENDING · III ENTERS A TIER, I TOPS IT · CROOKED &amp; CANDLELIT", 20, C.moonText, "start");
	const p = join(OUT, "sheets", "ladder_sheet.png");
	await svgToPng(sheet(W, H, b, "Ranked ladder v2"), W, H, p);
}

// True-size sheets at 32 and 64 px: three surfaces, real PNGs at 1x, plus a 4x blow-up.
for (const px of [32, 64]) {
	const gap = px === 32 ? 10 : 14;
	const groupGap = px === 32 ? 10 : 18;
	const surfaces = [C.night, C.tealDeep, C.paper];
	const rowH = px + 2 * gap;
	// group by tier with a small gap between tiers
	const xs = [];
	let x = 12;
	let prev = LADDER[0].tier;
	for (const rk of LADDER) {
		if (rk.tier !== prev) x += groupGap;
		prev = rk.tier;
		xs.push(x);
		x += px + gap;
	}
	const W = x + 12 - gap;
	const H = surfaces.length * rowH + rowH;
	let b = flatDefs;
	surfaces.forEach((col, r) => {
		b += `<rect x="0" y="${r * rowH}" width="${W}" height="${rowH}" fill="${col}"/>`;
		LADDER.forEach((rk, i) => (b += img(rk.id, px, xs[i], r * rowH + gap)));
	});
	b += `<rect x="0" y="${surfaces.length * rowH}" width="${W}" height="${rowH}" fill="${C.paper}"/>`;
	LADDER.forEach((rk, i) => (b += `<g filter="url(#flat)">${img(rk.id, px, xs[i], surfaces.length * rowH + gap)}</g>`));
	const p = join(OUT, "sheets", `sheet_${px}px.png`);
	await svgToPng(sheet(W, H, b, `${px}px sheet`), W, H, p);
	await blowUp(p, W, H, join(OUT, "sheets", `sheet_${px}px_x4.png`));
}

// UI tests: a Ranked header, a profile chip and a results list, on dark and on paper.
function uiPanel(x, y, w, h, { bg, line, text, sub, bar, barBg, title, picks }) {
	let b = `<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="18" fill="${bg}" stroke="${line}" stroke-width="3"/>`;
	b += label(x + 28, y + 44, title, 18, sub, "start", 3);
	// header: 128 badge, rank name in lettering, RP bar
	const [hid, hname, rp] = picks.header;
	b += img(hid, 128, x + 24, y + 64);
	b += wordSvg(hname, x + 170 + wordWidth(hname, 40) / 2, y + 108, 40, { seed: 9, tilt: 0.6, face: text === C.ink ? C.ink : C.bone, ink: text === C.ink ? C.paper : C.ink, shadowOpacity: text === C.ink ? 0 : 0.9 });
	b += `<rect x="${x + 172}" y="${y + 144}" width="${w - 220}" height="18" rx="9" fill="${barBg}" stroke="${C.ink}" stroke-width="3"/>`;
	b += `<rect x="${x + 172}" y="${y + 144}" width="${(w - 220) * rp}" height="18" rx="9" fill="${bar}" stroke="${C.ink}" stroke-width="3"/>`;
	b += label(x + 172, y + 186, `${Math.round(rp * 100)} / 100 RP`, 16, sub, "start", 1);
	// profile chips: 64 badge cards
	let cx = x + 24;
	for (const [id, name, who] of picks.chips) {
		b += `<rect x="${cx}" y="${y + 214}" width="${(w - 72) / 3}" height="84" rx="42" fill="${line}" opacity="0.55"/>`;
		b += img(id, 64, cx + 10, y + 224);
		b += label(cx + 84, y + 250, who, 17, text, "start", 0.5);
		b += label(cx + 84, y + 274, name, 14, sub, "start", 1.5);
		cx += (w - 72) / 3 + 12;
	}
	// results rows: 32 badges
	picks.rows.forEach(([id, name, who, delta], i) => {
		const ry = y + 318 + i * 46;
		b += `<rect x="${x + 24}" y="${ry}" width="${w - 48}" height="40" rx="8" fill="${line}" opacity="${i % 2 ? 0.25 : 0.45}"/>`;
		b += label(x + 46, ry + 26, `${i + 1}`, 16, sub, "middle", 0);
		b += img(id, 32, x + 66, ry + 4);
		b += label(x + 110, ry + 26, who, 16, text, "start", 0.5);
		b += label(x + w * 0.56, ry + 26, name, 14, sub, "start", 1.5);
		b += label(x + w - 44, ry + 26, delta, 16, delta.startsWith("+") ? (text === C.ink ? C.candleDeep : C.candle) : sub, "end", 0.5);
	});
	return b;
}

const PICKS_A = {
	header: ["gold_2", "GOLD II", 0.62],
	chips: [
		["bronze_3", "BRONZE III", "Wisp"],
		["platinum_1", "PLATINUM I", "Hollow"],
		["nightmare", "NIGHTMARE", "Gloam"],
	],
	rows: [
		["spookside_legend", "SPOOKSIDE LEGEND", "Moth Queen", "+24 RP"],
		["master", "MASTER", "Crookback", "+21 RP"],
		["diamond_1", "DIAMOND I", "Lanternjaw", "+18 RP"],
		["silver_2", "SILVER II", "Pip", "−12 RP"],
		["bronze_1", "BRONZE I", "Mallow", "−9 RP"],
	],
};
const PICKS_B = {
	header: ["diamond_3", "DIAMOND III", 0.18],
	chips: [
		["silver_3", "SILVER III", "Bramble"],
		["gold_1", "GOLD I", "Ashcap"],
		["master", "MASTER", "Crookback"],
	],
	rows: [
		["nightmare", "NIGHTMARE", "Gloam", "+22 RP"],
		["platinum_2", "PLATINUM II", "Hollow", "+17 RP"],
		["gold_3", "GOLD III", "Fennel", "+15 RP"],
		["bronze_2", "BRONZE II", "Tallow", "−10 RP"],
		["diamond_2", "DIAMOND II", "Sorrel", "−14 RP"],
	],
};

{
	const W = 1520;
	const H = 620;
	let b = `<rect width="${W}" height="${H}" fill="#0B0D14"/>`;
	b += uiPanel(30, 30, 715, 560, { bg: C.night, line: C.nightLine, text: C.bone, sub: C.moonText, bar: C.candle, barBg: C.nightRaised, title: "NIGHT #151827 · RANKED HEADER / CHIPS / RESULTS", picks: PICKS_A });
	b += uiPanel(775, 30, 715, 560, { bg: C.tealDeep, line: "#2B4A60", text: C.bone, sub: C.silver, bar: C.silver, barBg: "#1D3D52", title: "RANKED DEEP #13283A", picks: PICKS_B });
	await svgToPng(sheet(W, H, b, "UI test dark"), W, H, join(OUT, "sheets", "ui_test_dark.png"));
}
{
	const W = 1520;
	const H = 780;
	let b = `<rect width="${W}" height="${H}" fill="${C.paperShade}"/>`;
	b += uiPanel(30, 30, 715, 560, { bg: C.paper, line: C.paperShade, text: C.ink, sub: "#5C5568", bar: C.candle, barBg: C.bone, title: "PAPER #EFE3CA · INK TEXT", picks: PICKS_A });
	b += uiPanel(775, 30, 715, 560, { bg: C.bone, line: C.paperShade, text: C.ink, sub: "#5C5568", bar: C.candleDeep, barBg: C.paper, title: "BONE #F3E9D6", picks: PICKS_B });
	// flat-black silhouette row (64 px), ascending
	b += flatDefs;
	b += `<rect x="30" y="610" width="${W - 60}" height="140" rx="18" fill="${C.paper}" stroke="${C.paperShade}" stroke-width="3"/>`;
	b += label(54, 640, "SILHOUETTE CHECK · FLAT INK · 64 PX", 16, "#5C5568", "start", 3);
	LADDER.forEach((rk, i) => (b += `<g filter="url(#flat)">${img(rk.id, 64, 54 + i * 79, 664)}</g>`));
	await svgToPng(sheet(W, H, b, "UI test paper"), W, H, join(OUT, "sheets", "ui_test_paper.png"));
}

await close();
console.log(`ranked v2: ${LADDER.length} badges x ${SIZES.length} sizes, sheets written to ${OUT}`);
