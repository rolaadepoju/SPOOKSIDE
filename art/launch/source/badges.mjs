// SUPERSEDED (2026-10-18): this Wick -> Crowned ladder is not canonical; see
// art/launch/ranked/SUPERSEDED.md and art/launch/ranked/v2/. Kept for history and technique.
//
// SPOOKSIDE Ranked badge ladder: UNRANKED, WICK, EMBER, LANTERN, MOONLIT, HEXED, HAUNTED, CROWNED.
//
// One family: every badge is an ink-edged painted token with an ink plate dropped under it
// (Midnight Paper & Ink), a coloured rim band, a carved inner ink line and one big motif. The
// outer silhouette changes by tier family so the ladder reads without colour:
//   round token (Unranked, Wick, Ember) -> cut-card (Lantern, Moonlit) -> star seal (Hexed)
//   -> manor crest (Haunted) -> crest wearing a candle crown (Crowned).
// No shields, wings, laurels or metal shine.
//
// Each badge has two drawings: `full` (128 px and up) and `small` (32 and 64 px), which drops
// the fine detail (grain, drips, sparks, thin inner lines) and fattens what is left.
//
// Usage: node art/launch/source/badges.mjs
// Writes art/launch/ranked/badges/ (PNG per size), art/launch/ranked/source/*.svg and the review
// sheets in art/launch/ranked/sheets/.

import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { blob, curlPoints, DEG, flamePath, fmt, jitter, polyPath, smoothPath, subdivide, transform } from "./lib/shapes.mjs";
import { wordSvg, wordWidth } from "./lib/lettering.mjs";
import { C, candle, carvedEye, crescentPath, curlStroke, flame, glow, spark } from "./lib/kit.mjs";
import { close, open, svgToPng, writeText } from "./lib/render.mjs";

const here = dirname(fileURLToPath(import.meta.url));
const ROOT = resolve(here, "..", "ranked");

const CX = 256;
const CY = 262;

// ---------------------------------------------------------------------------------------------
// Silhouettes. Each returns points for a given scale (1 = outer edge, <1 = inset face).

function roundToken(seed, squash = 0.96) {
	return (k) => blob(CX, CY, 192 * k, 192 * squash * k, { seed, wob: 0.025, lean: -4 });
}

function emberToken(seed) {
	// burnt, scalloped edge: irregular bites, never a gear
	const prof = (t) => 1 + 0.045 * Math.cos(11 * t + 0.6 * Math.sin(3 * t)) - 0.03 * Math.max(0, Math.sin(5 * t + 1)) ** 6;
	return (k) =>
		blob(CX, CY, 194 * k, 188 * k, { seed, wob: 0.02, n: 120, lean: 3, profile: k > 0.95 ? prof : (t) => 1 + 0.25 * (prof(t) - 1) });
}

function cutCard(seed, { w = 352, h = 372, cut = 74, rot = -3 } = {}) {
	return (k) => {
		const hw = (w / 2) * k;
		const hh = (h / 2) * k;
		const c = cut * k;
		const base = [
			[-hw + c, -hh],
			[hw - c * 0.8, -hh - 4 * k],
			[hw, -hh + c * 0.9],
			[hw + 4 * k, hh - c],
			[hw - c * 1.05, hh],
			[-hw + c * 0.9, hh + 3 * k],
			[-hw, hh - c * 0.85],
			[-hw - 3 * k, -hh + c],
		].map(([x, y]) => [CX + x, CY + y]);
		return jitter(subdivide(base, 10), 1.6, seed).map((p) => p);
	};
}

function starSeal(seed, points = 8) {
	return (k) => {
		const pts = [];
		for (let i = 0; i < points * 2; i++) {
			const a = (i / (points * 2)) * Math.PI * 2 - Math.PI / 2 + 0.06;
			const r = (i % 2 === 0 ? 206 : 166) * k * (1 + 0.03 * Math.sin(i * 2.3 + seed));
			pts.push([CX + Math.cos(a) * r, CY + 4 + Math.sin(a) * r]);
		}
		return transform(jitter(subdivide(pts, 9), 1.4, seed), { rot: 4, ox: CX, oy: CY });
	};
}

// A crest: rounded bottom, straight-ish sides, a crooked manor gable with a chimney on top.
function manorCrest(seed, { top = 60, chimney = true, lift = 0 } = {}) {
	return (k) => {
		const cy = CY + 16 + lift + (top > 60 ? 18 : 0);
		const hw = 178 * k;
		const pts = [];
		// bottom arc, right to left
		for (let i = 0; i <= 18; i++) {
			const a = (i / 18) * Math.PI;
			pts.push([CX + Math.cos(a) * hw, cy + 40 * k + Math.sin(a) * 150 * k]);
		}
		// left side up to the eave
		pts.push([CX - hw - 6 * k, cy - 70 * k]);
		pts.push([CX - hw + 26 * k, cy - 96 * k]);
		// gable, peak off-centre (crooked)
		pts.push([CX + 18 * k, cy - (top + 150) * k]);
		if (chimney) {
			pts.push([CX + 70 * k, cy - (top + 104) * k]);
			pts.push([CX + 72 * k, cy - (top + 150) * k]);
			pts.push([CX + 122 * k, cy - (top + 146) * k]);
			pts.push([CX + 120 * k, cy - (top + 62) * k]);
		}
		pts.push([CX + hw - 18 * k, cy - 92 * k]);
		pts.push([CX + hw + 6 * k, cy - 66 * k]);
		return transform(jitter(subdivide(pts, 9), 1.5, seed), { rot: -2, ox: CX, oy: cy });
	};
}

// ---------------------------------------------------------------------------------------------
// The ladder

const RANKS = [
	{
		id: "unranked",
		name: "UNRANKED",
		shape: roundToken(11),
		rim: C.locked,
		rimLight: "#776F84",
		face: [C.nightRaised, C.nightSurface],
		inner: C.ink,
		motif: ({ small }) => {
			// a dormant candle stub, unlit, with one cold curl of smoke
			let s = candle(CX - 6, CY + 92, small ? 104 : 92, small ? 118 : 110, {
				lit: false,
				wax: "#8A8296",
				waxShade: "#6E6680",
				small,
				lean: -5,
			});
			const smoke = curlPoints(CX + 40, CY - 88, small ? 40 : 36, 0.95, { start: 190, dir: 1, seed: 4, inner: 0.4 });
			s += curlStroke([[CX - 4, CY - 16], [CX - 8, CY - 46], [CX + 4, CY - 80], ...smoke.reverse()], small ? 18 : 13, "#8A8296", { small });
			return s;
		},
	},
	{
		id: "wick",
		name: "WICK",
		shape: roundToken(12),
		rim: C.paperShade,
		rimLight: C.bone,
		face: [C.nightSurface, C.night],
		inner: C.ink,
		glow: C.candle,
		motif: ({ small }) => glow(CX + 4, CY - 38, 150, C.candle, "g-wick", 0.45) + candle(CX - 4, CY + 108, small ? 108 : 96, small ? 112 : 104, { small, lean: -4, flameH: small ? 132 : 120 }),
	},
	{
		id: "ember",
		name: "EMBER",
		shape: emberToken(13),
		rim: C.copper,
		rimLight: "#E8A66A",
		face: ["#3E2030", "#24162F"],
		inner: C.ink,
		motif: ({ small }) => {
			let s = glow(CX, CY + 10, 160, C.amber, "g-ember", 0.6);
			// the coal: a dark crooked lump split by a zigzag crack of light
			const coal = blob(CX, CY + 34, 122, 84, { seed: 21, wob: 0.1, lean: -8 });
			s += `<path d="${smoothPath(coal)}" fill="#4A2228" stroke="${C.ink}" stroke-width="${small ? 16 : 12}" stroke-linejoin="round"/>`;
			const crack = small
				? [[CX - 92, CY + 30], [CX - 44, CY + 8], [CX - 6, CY + 52], [CX + 40, CY + 14], [CX + 90, CY + 40]]
				: [[CX - 98, CY + 34], [CX - 50, CY + 6], [CX - 8, CY + 54], [CX + 36, CY + 12], [CX + 96, CY + 40]];
			const cd = polyPath(crack, false);
			s += `<path d="${cd}" fill="none" stroke="${C.ink}" stroke-width="${small ? 46 : 38}" stroke-linecap="round" stroke-linejoin="round"/>`;
			s += `<path d="${cd}" fill="none" stroke="${C.amber}" stroke-width="${small ? 30 : 24}" stroke-linecap="round" stroke-linejoin="round"/>`;
			s += `<path d="${cd}" fill="none" stroke="${C.candleBright}" stroke-width="${small ? 12 : 9}" stroke-linecap="round" stroke-linejoin="round"/>`;
			if (!small) {
				const twig = polyPath([[CX - 8, CY + 54], [CX + 4, CY + 90]], false);
				s += `<path d="${twig}" stroke="${C.amber}" stroke-width="12" stroke-linecap="round"/>`;
				s += `<ellipse cx="${CX - 70}" cy="${CY + 64}" rx="22" ry="10" fill="#6A3434" transform="rotate(-12 ${CX - 70} ${CY + 64})"/>`;
			}
			// rising flame lick with a curl, and sparks
			s += flame(CX + 14, CY - 62, small ? 132 : 116, { small, lean: 10, seed: 31, color: C.amber, core: C.candleBright });
			if (!small) {
				s += spark(CX - 78, CY - 92, 22, C.candleBright, 20);
				s += spark(CX + 92, CY - 128, 15, C.candle, 0);
			}
			return s;
		},
	},
	{
		id: "lantern",
		name: "LANTERN",
		shape: cutCard(14),
		rim: C.candle,
		rimLight: C.candleBright,
		face: [C.plumHaze, C.plumDeep],
		inner: C.ink,
		motif: ({ small }) => {
			let s = glow(CX, CY + 20, 170, C.candle, "g-lantern", 0.55);
			const lw = small ? 1.08 : 1;
			const L = (pts) => transform(pts, { rot: 5, ox: CX, oy: CY + 30, sx: lw, sy: lw });
			// handle ring with a curl
			const ring = L(curlPoints(CX + 2, CY - 120, 34, 0.85, { start: 150, dir: 1, inner: 1, seed: 2 }));
			s += curlStroke(ring, small ? 16 : 12, C.ink, { ink: false });
			// cap
			const cap = L([[CX - 70, CY - 70], [CX - 34, CY - 104], [CX + 38, CY - 106], [CX + 72, CY - 68]]);
			s += `<path d="${polyPath(cap)}" fill="${C.ink}" stroke="${C.ink}" stroke-width="10" stroke-linejoin="round"/>`;
			// glass: a crooked tapered window, lit
			const glass = L(jitter(subdivide([[CX - 64, CY - 66], [CX + 66, CY - 66], [CX + 56, CY + 92], [CX - 58, CY + 94]], 10), 1.2, 3));
			s += `<path d="${polyPath(glass)}" fill="${C.candle}" stroke="${C.ink}" stroke-width="${small ? 22 : 16}" stroke-linejoin="round"/>`;
			const inner = L([[CX - 36, CY - 40], [CX + 38, CY - 40], [CX + 32, CY + 70], [CX - 32, CY + 70]]);
			s += `<path d="${polyPath(inner)}" fill="${C.candleBright}" opacity="0.85"/>`;
			// the little flame inside
			const fl = L([[CX + 2, CY + 18]])[0];
			s += `<path d="${flamePath(fl[0], fl[1], small ? 80 : 72, { lean: 4, seed: 41 })}" fill="${C.pumpkin}" stroke="${C.ink}" stroke-width="${small ? 0 : 6}"/>`;
			// ink frame bars
			if (!small) {
				const bar = L([[CX + 2, CY - 66], [CX + 1, CY + 94]]);
				s += `<path d="${polyPath(bar, false)}" stroke="${C.ink}" stroke-width="10" stroke-linecap="round" opacity="0.9"/>`;
			}
			// base
			const base = L([[CX - 74, CY + 92], [CX + 74, CY + 90], [CX + 60, CY + 122], [CX - 58, CY + 124]]);
			s += `<path d="${polyPath(base)}" fill="${C.ink}" stroke="${C.ink}" stroke-width="10" stroke-linejoin="round"/>`;
			return s;
		},
	},
	{
		id: "moonlit",
		name: "MOONLIT",
		shape: cutCard(15, { w: 362, h: 362, cut: 92, rot: 3 }),
		rim: C.silver,
		rimLight: "#EEF1F8",
		face: ["#1D3D52", C.tealDeep],
		inner: C.ink,
		motif: ({ small }) => {
			let s = glow(CX - 30, CY - 10, 175, C.teal, "g-moon", 0.6);
			// a fat crooked crescent, bite to the upper right, cradling a candle
			s += `<path d="${crescentPath(CX - 26, CY - 2, small ? 140 : 132, { bite: 0.84, dist: 0.56, dir: -32 })}" fill="${C.bone}" stroke="${C.ink}" stroke-width="${small ? 18 : 13}" stroke-linejoin="round"/>`;
			if (!small) s += `<circle cx="${CX - 112}" cy="${CY + 22}" r="13" fill="${C.paperShade}"/><circle cx="${CX - 80}" cy="${CY + 86}" r="9" fill="${C.paperShade}"/><circle cx="${CX - 124}" cy="${CY - 40}" r="7" fill="${C.paperShade}"/>`;
			s += candle(CX + 50, CY + 92, small ? 66 : 56, small ? 92 : 84, { small, lean: 6, wax: C.bone, flameH: small ? 100 : 90, seed: 52 });
			if (!small) s += spark(CX + 110, CY - 110, 16, C.bone, 8);
			return s;
		},
	},
	{
		id: "hexed",
		name: "HEXED",
		shape: starSeal(16),
		rim: C.teal,
		rimLight: "#8FD9D1",
		face: ["#4E3070", C.plumHaze],
		inner: C.ink,
		innerScale: 0.8,
		motif: ({ small }) => {
			let s = glow(CX, CY + 2, 160, C.candleBright, "g-hex", 0.5);
			// the hex sigil: the Curl, fat and bright, ending in a crooked star
			const spiral = curlPoints(CX - 6, CY + 10, small ? 96 : 92, 1.55, { start: 30, dir: -1, seed: 6, inner: 0.16 });
			s += curlStroke(spiral, small ? 34 : 28, C.candleBright, { small });
			const end = spiral[spiral.length - 1];
			s += spark(end[0] + 6, end[1] - 10, small ? 44 : 38, C.candle, 6);
			if (!small) {
				// three hex marks around the sigil, like a charm's stitched ticks
				for (const [a, r] of [[200, 140], [292, 146], [20, 138]]) {
					const x = CX + Math.cos(a * DEG) * r;
					const y = CY + 6 + Math.sin(a * DEG) * r;
					s += `<path d="M${fmt(x - 10)} ${fmt(y - 8)} L${fmt(x + 10)} ${fmt(y + 8)} M${fmt(x + 10)} ${fmt(y - 8)} L${fmt(x - 10)} ${fmt(y + 8)}" stroke="${C.teal}" stroke-width="8" stroke-linecap="round"/>`;
				}
			}
			return s;
		},
	},
	{
		id: "haunted",
		name: "HAUNTED",
		shape: manorCrest(17, { top: 92 }),
		rim: "#CFE3DF",
		rimLight: "#F2FBF9",
		face: ["#1F3A48", "#151E2E"],
		inner: C.ink,
		motif: ({ small }) => {
			let s = glow(CX, CY + 20, 170, C.teal, "g-haunt", 0.65);
			// a phantom: a milk-glass sheet with a curl tail, one great carved eye
			const sheet = [
				[CX - 96, CY + 120],
				[CX - 108, CY + 10],
				[CX - 84, CY - 64],
				[CX - 20, CY - 100],
				[CX + 56, CY - 86],
				[CX + 102, CY - 26],
				[CX + 104, CY + 60],
				[CX + 116, CY + 104],
				[CX + 70, CY + 96],
				[CX + 36, CY + 128],
				[CX - 8, CY + 104],
				[CX - 46, CY + 132],
			];
			s += `<path d="${smoothPath(sheet, true, 0.9)}" fill="#E4F1EE" stroke="${C.ink}" stroke-width="${small ? 18 : 13}" stroke-linejoin="round"/>`;
			if (!small) {
				const shade = [[CX + 40, CY - 70], [CX + 92, CY - 22], [CX + 96, CY + 60], [CX + 60, CY + 84], [CX + 70, CY + 10]];
				s += `<path d="${smoothPath(shade, true, 0.8)}" fill="#BCD6D2" opacity="0.9"/>`;
			}
			s += carvedEye(CX + 2, CY + 4, small ? 62 : 56, small ? 40 : 36, { glowColor: C.teal, small, tilt: -8 });
			return s;
		},
	},
	{
		id: "crowned",
		name: "CROWNED",
		shape: manorCrest(18, { top: -40, chimney: false, lift: 6 }),
		rim: C.candle,
		rimLight: C.candleBright,
		face: ["#3B2552", "#1E1028"],
		inner: C.ink,
		double: C.bone,
		crown: true,
		motif: ({ small }) => {
			const my = CY + 40;
			let s = glow(CX, my, 175, C.candleBright, "g-crown", 0.55);
			// a full moon with the Curl carved into it
			const moon = blob(CX, my, small ? 108 : 104, small ? 104 : 100, { seed: 61, wob: 0.03, lean: -6 });
			s += `<path d="${smoothPath(moon)}" fill="${C.bone}" stroke="${C.ink}" stroke-width="${small ? 18 : 13}" stroke-linejoin="round"/>`;
			if (!small) {
				const shade = blob(CX + 30, my + 26, 64, 58, { seed: 63, wob: 0.05 });
				s += `<path d="${smoothPath(shade)}" fill="${C.paperShade}" opacity="0.55"/>`;
			}
			const carved = curlPoints(CX - 2, my + 4, small ? 62 : 58, 1.35, { start: 160, dir: 1, seed: 64, inner: 0.18 });
			s += `<path d="${smoothPath(carved, false)}" fill="none" stroke="${C.candleDeep}" stroke-width="${small ? 26 : 20}" stroke-linecap="round"/>`;
			s += `<path d="${smoothPath(carved, false)}" fill="none" stroke="${C.candle}" stroke-width="${small ? 12 : 9}" stroke-linecap="round" transform="translate(-2 -3)"/>`;
			return s;
		},
	},
];

// The Crowned crest wears a crown of three crooked candles over its gable: drawn after the
// body so the candles sit on the rim.
function crownSvg({ small }) {
	const tips = [
		[CX - 128, 132],
		[CX + 6, 100],
		[CX + 130, 128],
	];
	const band = jitter(
		subdivide(
			[
				[CX - 118, 232],
				tips[0],
				[CX - 62, 178],
				tips[1],
				[CX + 70, 174],
				tips[2],
				[CX + 120, 232],
			],
			10,
		),
		1.3,
		81,
	).map(([x, y]) => [x, y + 8]);
	const tilt = (pts) => transform(pts, { rot: -4, ox: CX, oy: 200 });
	band.splice(0, band.length, ...tilt(band));
	let s = `<defs><linearGradient id="crown-${small ? "s" : "f"}" x1="0" y1="0" x2="0.4" y2="1"><stop offset="0" stop-color="${C.candleBright}"/><stop offset="0.55" stop-color="${C.candle}"/><stop offset="1" stop-color="${C.candleDeep}"/></linearGradient></defs>`;
	s += `<g transform="translate(9 13)"><path d="${polyPath(band)}" fill="${C.shadow}" fill-opacity="0.9" stroke="${C.shadow}" stroke-width="${small ? 30 : 24}" stroke-linejoin="round"/></g>`;
	s += `<path d="${polyPath(band)}" fill="url(#crown-${small ? "s" : "f"})" stroke="${C.ink}" stroke-width="${small ? 26 : 20}" stroke-linejoin="round"/>`;
	if (!small) {
		// a carved ink band across the crown's foot
		s += `<path d="M${CX - 112} 212 Q${CX} 200 ${CX + 114} 210" fill="none" stroke="${C.ink}" stroke-width="8" stroke-linecap="round"/>`;
	}
	// a candle on every point
	const hs = [48, 60, 46];
	const leans = [-14, 2, 14];
	tilt(tips).forEach(([x, y], i) => {
		s += candle(x, y + 34, small ? 40 : 34, hs[i], { small, lean: leans[i], seed: 71 + i, flameH: small ? 70 : 62, wax: C.bone });
	});
	return s;
}

// ---------------------------------------------------------------------------------------------

function badgeSvg(rank, small) {
	const outer = rank.shape(1);
	const insetK = (rank.innerScale ?? 0.86) - (small ? 0.04 : 0);
	const face = rank.shape(insetK);
	const outerD = rank.id === "ember" || rank.id.startsWith("un") || rank.id === "wick" ? smoothPath(outer) : polyPath(outer);
	const faceD = rank.id === "ember" || rank.id.startsWith("un") || rank.id === "wick" ? smoothPath(face) : polyPath(face);
	const id = `${rank.id}-${small ? "s" : "f"}`;
	const inkW = small ? 30 : 24;
	const parts = [];
	parts.push(`<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">`);
	parts.push(`<title>SPOOKSIDE rank: ${rank.name}</title>`);
	parts.push(
		`<defs>` +
			`<radialGradient id="face-${id}" cx="0.36" cy="0.3" r="0.85"><stop offset="0" stop-color="${rank.face[0]}"/><stop offset="1" stop-color="${rank.face[1]}"/></radialGradient>` +
			`<linearGradient id="rim-${id}" x1="0" y1="0" x2="0.7" y2="1"><stop offset="0" stop-color="${rank.rimLight}"/><stop offset="0.45" stop-color="${rank.rim}"/><stop offset="1" stop-color="${rank.rim}"/></linearGradient>` +
			`<clipPath id="clip-${id}"><path d="${faceD}"/></clipPath>` +
			`<filter id="grain-${id}" x="0" y="0" width="1" height="1"><feTurbulence type="fractalNoise" baseFrequency="0.9" numOctaves="2" seed="${rank.id.length}"/><feColorMatrix values="0 0 0 0 0.1  0 0 0 0 0.08  0 0 0 0 0.14  0 0 0 0.5 0"/></filter>` +
			`</defs>`,
	);
	// ink plate, dropped
	parts.push(`<g transform="translate(9 13)"><path d="${outerD}" fill="${C.shadow}" fill-opacity="0.9" stroke="${C.shadow}" stroke-opacity="0.9" stroke-width="${inkW}" stroke-linejoin="round"/></g>`);
	// rim band with its ink edge
	parts.push(`<path d="${outerD}" fill="url(#rim-${id})" stroke="${C.ink}" stroke-width="${inkW}" stroke-linejoin="round"/>`);
	if (rank.double) {
		const mid = rank.shape((1 + insetK) / 2 + 0.01);
		parts.push(`<path d="${polyPath(mid)}" fill="none" stroke="${C.ink}" stroke-width="${small ? 10 : 6}" stroke-linejoin="round"/>`);
	}
	// face, carved in with an inner ink line
	parts.push(`<path d="${faceD}" fill="url(#face-${id})" stroke="${C.ink}" stroke-width="${small ? 14 : 10}" stroke-linejoin="round"/>`);
	// motif, clipped loosely: glows stay inside the face
	parts.push(`<g clip-path="url(#clip-${id})">${rank.motif({ small }).match(/<defs>.*?<\/defs><circle[^>]*\/>/s)?.[0] ?? ""}</g>`);
	parts.push(rank.motif({ small }).replace(/<defs>.*?<\/defs><circle[^>]*\/>/s, ""));
	if (rank.crown) parts.push(crownSvg({ small }));
	if (!small) parts.push(`<g clip-path="url(#clip-${id})" opacity="0.35"><rect width="512" height="512" filter="url(#grain-${id})"/></g>`);
	parts.push(`</svg>`);
	return parts.join("\n");
}

function sheetSvg(w, h, body, title) {
	return `<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}"><title>${title}</title>${body}</svg>`;
}

const embed = (svg, x, y, size) =>
	svg.replace(/^<svg[^>]*>/, `<svg xmlns="http://www.w3.org/2000/svg" x="${x}" y="${y}" width="${size}" height="${size}" viewBox="0 0 512 512">`);

await open();
const sizes = [32, 64, 128, 512];
const full = new Map();
const small = new Map();
for (const r of RANKS) {
	const f = badgeSvg(r, false);
	const s = badgeSvg(r, true);
	full.set(r.id, f);
	small.set(r.id, s);
	writeText(join(ROOT, "source", `rank_${r.id}.svg`), f + "\n");
	writeText(join(ROOT, "source", `rank_${r.id}_small.svg`), s + "\n");
	for (const px of sizes) await svgToPng(px <= 64 ? s : f, px, px, join(ROOT, "badges", `${px}`, `rank_${r.id}_${px}.png`));
}

// Ladder comparison sheet: 8 badges at 256 with their names, on the Ranked night surface.
{
	const W = 2400;
	const H = 760;
	let b = `<rect width="${W}" height="${H}" fill="${C.tealDeep}"/>`;
	b += `<rect width="${W}" height="${H}" fill="url(#vig)"/><defs><radialGradient id="vig" cx="0.5" cy="0.45" r="0.75"><stop offset="0.5" stop-color="#000" stop-opacity="0"/><stop offset="1" stop-color="#0E1018" stop-opacity="0.75"/></radialGradient></defs>`;
	b += wordSvg("RANKED", W / 2, 92, 70, { seed: 3, tilt: 0.8, face: C.bone });
	RANKS.forEach((r, i) => {
		const x = 40 + i * 290;
		b += embed(full.get(r.id), x, 170, 270);
		const opts = { seed: 40 + i, tilt: 0.7, face: i === 7 ? C.candle : C.bone };
		const cap = Math.min(44, (44 * 262) / wordWidth(r.name, 44, opts));
		b += wordSvg(r.name, x + 135, 520, cap, opts);
		b += `<text x="${x + 135}" y="600" text-anchor="middle" font-family="Inter, sans-serif" font-weight="700" font-size="22" letter-spacing="3" fill="${C.moonText}">${i === 0 ? "START" : `TIER ${i}`}</text>`;
	});
	b += `<text x="40" y="${H - 34}" font-family="Inter, sans-serif" font-weight="700" font-size="20" letter-spacing="2" fill="${C.moonText}" opacity="0.8">SPOOKSIDE RANKED LADDER · CROOKED &amp; CANDLELIT · CANDIDATE, NOT APPROVED</text>`;
	await svgToPng(sheetSvg(W, H, b, "Ranked ladder"), W, H, join(ROOT, "sheets", "ladder_sheet.png"));
}

// 64 px readability sheet: every badge at its real 64 px (small drawing) on the three surfaces
// the UI uses, plus 32 px, and the same row in flat black (silhouette check). Delivered at 1x and
// as a 4x nearest-neighbour blow-up for review.
{
	const surfaces = [
		["night", C.night],
		["ranked", C.tealDeep],
		["paper", C.paper],
	];
	const cell = 84;
	const W = 40 + RANKS.length * cell + 40;
	const H = 30 + (surfaces.length + 2) * 100 + 20;
	let b = `<rect width="${W}" height="${H}" fill="#0B0D14"/>`;
	surfaces.forEach(([name, col], row) => {
		const y = 30 + row * 100;
		b += `<rect x="20" y="${y - 10}" width="${W - 40}" height="88" fill="${col}"/>`;
		RANKS.forEach((r, i) => (b += embed(small.get(r.id), 40 + i * cell, y, 64)));
	});
	{
		const y = 30 + surfaces.length * 100;
		b += `<rect x="20" y="${y - 10}" width="${W - 40}" height="88" fill="${C.night}"/>`;
		RANKS.forEach((r, i) => (b += embed(small.get(r.id), 40 + i * cell + 16, y + 16, 32)));
	}
	{
		const y = 30 + (surfaces.length + 1) * 100;
		b += `<rect x="20" y="${y - 10}" width="${W - 40}" height="88" fill="${C.paper}"/>`;
		b += `<defs><filter id="flat"><feColorMatrix values="0 0 0 0 0.06  0 0 0 0 0.05  0 0 0 0 0.09  0 0 0 1 0"/></filter></defs>`;
		RANKS.forEach((r, i) => (b += `<g filter="url(#flat)">${embed(small.get(r.id), 40 + i * cell, y, 64)}</g>`));
	}
	await svgToPng(sheetSvg(W, H, b, "64px readability"), W, H, join(ROOT, "sheets", "readability_64px.png"));
}

await close();
console.log(`badges: ${RANKS.length} ranks x ${sizes.length} sizes, ladder and readability sheets`);
