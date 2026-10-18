// Ranked support art: modular pieces for the Ranked screens, built from the badge kit.
//   header_ornament   1200x240  crooked ink-and-silver flourish with curling ends, a moon and
//                               candles at the centre (sits over a Ranked title)
//   placement_icon    256 (+64) a dormant token carrying a candle "?" and five placement pips
//   promotion_flourish 1024     Ink Snap shards and curls ringed around an empty centre (the new
//                               badge stamps into the middle)
//   progress_divider  1024x64   rank-progress separator: ink line, curled ends, a flame knot
//   season_backdrop   1920x1080 Ranked Deep night: a huge crooked moon, painted cloud bands and a
//                               crooked rooftop line (opaque; the badge sits in the clear centre)
//
// Usage: node art/launch/source/ranked_support.mjs

import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { C, candle, crescentPath, curlStroke, flame, glow, spark } from "./lib/kit.mjs";
import { wordSvg } from "./lib/lettering.mjs";
import { blob, curlPoints, DEG, fmt, jitter, polyPath, smoothPath, subdivide, transform } from "./lib/shapes.mjs";
import { close, open, svgToPng, writeText } from "./lib/render.mjs";

const here = dirname(fileURLToPath(import.meta.url));
const OUT = resolve(here, "..", "ranked", "support");
const SRC = resolve(here, "..", "ranked", "source");

const doc = (w, h, title, body) =>
	`<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}"><title>${title}</title>${body}</svg>`;

// An ink-edged stroke with a colour core (the flourish line language).
function inkLine(pts, width, color, { inkExtra = 12, closed = false, tension = 1 } = {}) {
	const d = smoothPath(pts, closed, tension);
	return (
		`<path d="${d}" fill="none" stroke="${C.ink}" stroke-width="${width + inkExtra}" stroke-linecap="round" stroke-linejoin="round"/>` +
		`<path d="${d}" fill="none" stroke="${color}" stroke-width="${width}" stroke-linecap="round" stroke-linejoin="round"/>`
	);
}

// A swept arm that ends in a Curl: from (x0,y0) out to the side, curling in.
function curlArm(x0, y0, dir, len, { seed = 1, r = 34, drop = 18 } = {}) {
	const pts = [];
	for (let i = 0; i <= 14; i++) {
		const t = i / 14;
		pts.push([x0 + dir * len * t, y0 + Math.sin(t * Math.PI) * -10 + t * t * drop]);
	}
	const end = pts[pts.length - 1];
	const c = curlPoints(end[0] + dir * r * 0.15, end[1] - r, r, 1.15, { start: 90, dir: dir > 0 ? -1 : 1, inner: 1, seed })
		.reverse()
		.map(([x, y]) => [x, y]);
	// spiral inward from the end of the arm
	const spiral = curlPoints(end[0], end[1] - r * 0.95, r, 1.2, { start: 90, dir: -dir, inner: 0.25, seed }).reverse();
	return [...pts, ...spiral.slice(1)];
}

function headerOrnament() {
	const W = 1200;
	const H = 240;
	const cx = W / 2;
	const cy = 140;
	let b = "";
	b += glow(cx, cy + 40, 110, C.candle, "hg", 0.3);
	for (const dir of [-1, 1]) {
		const arm = curlArm(cx + dir * 92, cy + 8, dir, 380, { seed: dir > 0 ? 3 : 4, r: 30, drop: 14 });
		b += `<g transform="translate(6 9)">${inkLine(arm, 14, C.shadow, { inkExtra: 12 })}</g>`;
		b += inkLine(arm, 14, C.silver);
		// a second, shorter under-sweep with its own small curl
		const under = curlArm(cx + dir * 104, cy + 34, dir, 210, { seed: dir > 0 ? 5 : 6, r: 18, drop: 2 });
		b += inkLine(under, 9, C.moonText, { inkExtra: 10 });
		// stitched ticks along the main arm
		for (const t of [0.34, 0.56, 0.78]) {
			const x = cx + dir * (92 + 380 * t);
			const y = cy + 8 - Math.sin(t * Math.PI) * 10 + t * t * 14;
			b += `<path d="M${fmt(x - 8)} ${fmt(y - 22)} L${fmt(x + 6)} ${fmt(y - 34)}" stroke="${C.ink}" stroke-width="14" stroke-linecap="round"/>`;
			b += `<path d="M${fmt(x - 8)} ${fmt(y - 22)} L${fmt(x + 6)} ${fmt(y - 34)}" stroke="${C.candle}" stroke-width="6" stroke-linecap="round"/>`;
		}
	}
	// centre left open for the title; a small crescent and flame hang beneath it
	b += `<g transform="translate(5 7)"><path d="${crescentPath(cx - 6, cy + 54, 30, { bite: 0.84, dist: 0.56, dir: -40 })}" fill="${C.shadow}" stroke="${C.shadow}" stroke-width="10" stroke-linejoin="round"/></g>`;
	b += `<path d="${crescentPath(cx - 6, cy + 54, 30, { bite: 0.84, dist: 0.56, dir: -40 })}" fill="${C.bone}" stroke="${C.ink}" stroke-width="10" stroke-linejoin="round"/>`;
	b += flame(cx + 22, cy + 46, 34, { lean: 8, seed: 13 });
	return doc(W, H, "Ranked header ornament", b);
}

function placementIcon(small) {
	let b = "";
	const cx = 128;
	const cy = 132;
	const tok = blob(cx, cy, 104, 100, { seed: 31, wob: 0.025, lean: -4 });
	const face = blob(cx, cy, small ? 82 : 88, small ? 78 : 84, { seed: 31, wob: 0.025, lean: -4 });
	b += `<g transform="translate(5 7)"><path d="${smoothPath(tok)}" fill="${C.shadow}" fill-opacity="0.9" stroke="${C.shadow}" stroke-width="16"/></g>`;
	b += `<path d="${smoothPath(tok)}" fill="${C.silver}" stroke="${C.ink}" stroke-width="${small ? 18 : 14}"/>`;
	b += `<defs><radialGradient id="pf" cx="0.36" cy="0.3" r="0.85"><stop offset="0" stop-color="#1D3D52"/><stop offset="1" stop-color="${C.tealDeep}"/></radialGradient></defs>`;
	b += `<path d="${smoothPath(face)}" fill="url(#pf)" stroke="${C.ink}" stroke-width="${small ? 10 : 7}"/>`;
	b += glow(cx, cy - 10, 80, C.candle, "pg", 0.45);
	b += wordSvg("?", cx + 2, cy - 22, small ? 92 : 80, { seed: 9, tilt: 0.6, face: C.candle, drop: 0.06 });
	// five placement pips along the bottom of the face
	for (let i = 0; i < 5; i++) {
		const a = (110 - i * 10) * DEG;
		const x = cx + Math.cos(a) * (small ? 58 : 62) * -1 + 0;
		const px = cx - 52 + i * 26;
		const py = cy + 58 - Math.abs(i - 2) * 3;
		b += `<circle cx="${fmt(px)}" cy="${fmt(py)}" r="${small ? 10 : 8}" fill="${i < 2 ? C.candle : C.nightLine}" stroke="${C.ink}" stroke-width="${small ? 6 : 5}"/>`;
		void x;
	}
	return doc(256, 256, "Placement match", b);
}

function promotionFlourish() {
	const S = 1024;
	const c = S / 2;
	let b = glow(c, c, 470, C.candle, "pfg", 0.4);
	// Ink Snap shards: directional cut-paper slivers radiating out, never a white flash
	const n = 12;
	for (let i = 0; i < n; i++) {
		const a = (i / n) * Math.PI * 2 + 0.11 * Math.sin(i * 3.1);
		const r0 = 250 + 18 * Math.sin(i * 1.7);
		const r1 = r0 + 150 + 70 * ((i * 7) % 3) / 2;
		const w = 18 + 10 * ((i * 5) % 3);
		const p = [
			[c + Math.cos(a - w / r0) * r0, c + Math.sin(a - w / r0) * r0],
			[c + Math.cos(a) * r1, c + Math.sin(a) * r1],
			[c + Math.cos(a + w / r0) * r0, c + Math.sin(a + w / r0) * r0],
		];
		const col = i % 3 === 0 ? C.candle : i % 3 === 1 ? C.bone : C.teal;
		b += `<path d="${polyPath(p)}" fill="${col}" stroke="${C.ink}" stroke-width="10" stroke-linejoin="round"/>`;
	}
	// a crooked ring of curls just outside the badge
	for (let i = 0; i < 6; i++) {
		const a = (i / 6) * Math.PI * 2 + 0.4;
		const x = c + Math.cos(a) * 300;
		const y = c + Math.sin(a) * 300;
		const pts = curlPoints(x, y, 34, 1.1, { start: (a * 180) / Math.PI, dir: i % 2 ? 1 : -1, inner: 0.25, seed: 40 + i });
		b += curlStroke(pts, 12, i % 2 ? C.bone : C.candleBright);
	}
	for (const [a, r, s] of [[-60, 420, 30], [30, 440, 22], [150, 410, 26], [230, 440, 20], [300, 400, 18]]) {
		b += spark(c + Math.cos(a * DEG) * r, c + Math.sin(a * DEG) * r, s, C.candleBright, a);
	}
	return doc(S, S, "Promotion flourish", b);
}

function progressDivider() {
	const W = 1024;
	const H = 64;
	const cy = 34;
	let b = "";
	for (const dir of [-1, 1]) {
		const pts = [];
		for (let i = 0; i <= 20; i++) {
			const t = i / 20;
			pts.push([W / 2 + dir * (40 + 400 * t), cy + Math.sin(t * 5 + (dir > 0 ? 0 : 2)) * 1.6]);
		}
		const end = pts[pts.length - 1];
		const curl = curlPoints(end[0] + dir * 4, end[1] - 12, 12, 1.1, { start: 90, dir: -dir, inner: 0.3, seed: dir > 0 ? 7 : 8 }).reverse();
		b += inkLine([...pts, ...curl.slice(1)], 6, C.silver, { inkExtra: 8 });
	}
	b += flame(W / 2, cy - 6, 40, { lean: 6, seed: 3 });
	return doc(W, H, "Rank progress divider", b);
}

function seasonBackdrop() {
	const W = 1920;
	const H = 1080;
	let b = `<defs>
<linearGradient id="sky" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#0E1A28"/><stop offset="0.55" stop-color="${C.tealDeep}"/><stop offset="1" stop-color="#1A1830"/></linearGradient>
<radialGradient id="moonglow"><stop offset="0" stop-color="${C.teal}" stop-opacity="0.45"/><stop offset="0.5" stop-color="${C.teal}" stop-opacity="0.12"/><stop offset="1" stop-color="${C.teal}" stop-opacity="0"/></radialGradient>
<radialGradient id="vig" cx="0.5" cy="0.48" r="0.75"><stop offset="0.55" stop-color="#000" stop-opacity="0"/><stop offset="1" stop-color="#07080E" stop-opacity="0.85"/></radialGradient>
<filter id="grain" x="0" y="0" width="1" height="1"><feTurbulence type="fractalNoise" baseFrequency="0.8" numOctaves="2" seed="4"/><feColorMatrix values="0 0 0 0 0.9  0 0 0 0 0.9  0 0 0 0 1  0 0 0 0.06 0"/></filter>
</defs>`;
	b += `<rect width="${W}" height="${H}" fill="url(#sky)"/>`;
	// stars: few, crooked, small
	const stars = [[210, 140], [420, 90], [610, 210], [1380, 120], [1560, 240], [1730, 110], [300, 330], [1650, 380], [880, 70], [1180, 60]];
	stars.forEach(([x, y], i) => (b += spark(x, y, 7 + (i % 3) * 3, C.bone, i * 17)));
	// the moon: huge, crooked, slightly off centre, the badge will sit over its lower half
	b += `<circle cx="1010" cy="430" r="520" fill="url(#moonglow)"/>`;
	const moon = blob(1010, 430, 300, 292, { seed: 70, wob: 0.02, lean: -6 });
	b += `<path d="${smoothPath(moon)}" fill="#D9DCE6" stroke="${C.ink}" stroke-width="14"/>`;
	const shade = blob(1080, 470, 230, 220, { seed: 71, wob: 0.05 });
	b += `<path d="${smoothPath(shade)}" fill="${C.silver}" opacity="0.55"/>`;
	for (const [x, y, r] of [[900, 360, 34], [1110, 330, 22], [960, 560, 28], [1150, 520, 40], [1030, 440, 16]]) {
		b += `<ellipse cx="${x}" cy="${y}" rx="${r}" ry="${r * 0.85}" fill="#B8BED0" opacity="0.7"/>`;
	}
	// a carved Curl in the moon, faint
	const carve = curlPoints(1010, 440, 120, 1.3, { start: 180, dir: 1, inner: 0.2, seed: 72 });
	b += `<path d="${smoothPath(carve, false)}" fill="none" stroke="#AEB4C8" stroke-width="22" stroke-linecap="round" opacity="0.6"/>`;
	// painted cloud bands across the moon
	const band = (y, amp, col, seed, op = 1) => {
		const top = [];
		for (let i = 0; i <= 24; i++) {
			const x = -40 + (i / 24) * (W + 80);
			top.push([x, y + Math.sin(i * 0.9 + seed) * amp - Math.abs(Math.sin(i * 0.55 + seed)) * amp * 1.4]);
		}
		const pts = [...top, [W + 40, H + 40], [-40, H + 40]];
		return `<path d="${smoothPath(pts, true, 0.9)}" fill="${col}" stroke="${C.ink}" stroke-width="8" opacity="${op}"/>`;
	};
	b += band(640, 26, "#2A3A55", 1, 0.95);
	b += band(730, 30, "#22304A", 2.4);
	// crooked rooftops of the Crooked Suburb, a silhouette line
	const roofs = [[-20, 1100], [-20, 930]];
	const houses = [
		[-10, 170, 770, 1, -4],
		[190, 130, 820, 0, 3],
		[350, 150, 750, 1, -2],
		[1260, 160, 790, 1, 4],
		[1450, 120, 830, 0, -5],
		[1600, 170, 760, 1, 2],
		[1800, 140, 800, 0, -3],
	];
	for (const [x, w, peak, chim, lean] of houses) {
		const eave = peak + 92;
		roofs.push([x, 930], [x + lean, eave], [x + w * 0.5 + lean * 3, peak]);
		if (chim) roofs.push([x + w * 0.7 + lean, peak + 40], [x + w * 0.7 + lean * 2, peak - 6], [x + w * 0.82 + lean * 2, peak - 2], [x + w * 0.82 + lean, peak + 56]);
		roofs.push([x + w + lean, eave], [x + w, 930]);
	}
	roofs.push([W + 20, 930], [W + 20, 1100]);
	b += `<path d="${polyPath(jitter(subdivide(roofs, 18), 2.5, 9))}" fill="#10131F" stroke="${C.ink}" stroke-width="8" stroke-linejoin="round"/>`;
	// lit windows, a few, warm
	for (const [x, y] of [[60, 880], [250, 905], [410, 870], [1320, 890], [1490, 915], [1680, 880], [1860, 900]]) {
		b += `<rect x="${x}" y="${y}" width="22" height="30" rx="6" fill="${C.candle}" transform="rotate(${(x % 7) - 3} ${x} ${y})"/>`;
		b += glow(x + 11, y + 15, 46, C.candle, `w${x}`, 0.35);
	}
	b += `<rect width="${W}" height="${H}" fill="url(#vig)"/>`;
	b += `<rect width="${W}" height="${H}" filter="url(#grain)"/>`;
	return doc(W, H, "Ranked season backdrop", b);
}

await open();
const jobs = [
	["header_ornament", headerOrnament(), [[1200, 240], [600, 120]]],
	["placement_icon", placementIcon(false), [[256, 256], [128, 128]]],
	["placement_icon_small", placementIcon(true), [[64, 64], [32, 32]]],
	["promotion_flourish", promotionFlourish(), [[1024, 1024], [512, 512]]],
	["progress_divider", progressDivider(), [[1024, 64], [512, 32]]],
	["season_backdrop", seasonBackdrop(), [[1920, 1080]]],
];
for (const [name, svg, sizes] of jobs) {
	writeText(join(SRC, `${name}.svg`), svg + "\n");
	for (const [w, h] of sizes) {
		const suffix = sizes.length > 1 ? `_${w}` : "";
		await svgToPng(svg, w, h, join(OUT, `${name.replace("_small", "")}${suffix}.png`));
	}
}

// Review sheet: the pieces assembled the way a Promotion and a Ranked header would use them.
{
	const W = 1920;
	const H = 1080;
	const embed = (svg, x, y, w, h) => svg.replace(/^<svg[^>]*>/, `<svg xmlns="http://www.w3.org/2000/svg" x="${x}" y="${y}" width="${w}" height="${h}" viewBox="${svg.match(/viewBox="([^"]+)"/)[1]}">`);
	let b = embed(seasonBackdrop(), 0, 0, W, H);
	b += embed(headerOrnament(), 360, 40, 1200, 240);
	b += wordSvg("RANKED", 960, 150, 72, { seed: 3, tilt: 0.8, face: C.bone });
	b += embed(promotionFlourish(), 660, 300, 600, 600);
	const { readFileSync } = await import("node:fs");
	const crowned = readFileSync(join(SRC, "rank_crowned.svg"), "utf8");
	b += embed(crowned, 810, 450, 300, 300);
	b += embed(progressDivider(), 448, 930, 1024, 64);
	b += embed(placementIcon(false), 1640, 60, 200, 200);
	await svgToPng(doc(W, H, "Ranked support assembled", b), W, H, resolve(here, "..", "ranked", "sheets", "support_assembled.png"));
}
await close();
console.log("ranked support: header, placement, promotion, divider, backdrop");
