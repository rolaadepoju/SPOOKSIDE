// Account level and retention icons, the launch-critical set. Free-standing, full-colour objects
// with an ink edge and a dropped ink plate (economy-art rules: not tintable), so they sit apart
// from the tintable line icons and from the rank tokens.
//   account_xp       the paper tally tag with the Moon Blue emblem (matches reward_xp_icon)
//   level_up         the hex ink Level badge with a candle edge, a Curl rising out of it
//   daily_challenge  one torn slip pinned up, tonight's crescent
//   weekly_challenge a stack of slips, the full moon with the Curl
//   first_keep       the Hero Pumpkin with a "1" wax seal
//   first_win        the Top Keepers plinth, first step lit
//   mastery_candle   a Mastery candle, lit
//   ranked_progress  a silver progress dial around the moon, a flame at its leading end
//
// Two drawings each: full (128, 256) and small (32, 64).
// Usage: node art/launch/source/progression.mjs

import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { C, candle, carvedEye, crescentPath, curlStroke, flame, glow, spark } from "./lib/kit.mjs";
import { blob, curlPoints, DEG, flamePath, fmt, jitter, polyPath, smoothPath, subdivide, transform } from "./lib/shapes.mjs";
import { close, open, svgToPng, writeText } from "./lib/render.mjs";

const here = dirname(fileURLToPath(import.meta.url));
const OUT = resolve(here, "..", "progression");

const BLUE = "#8FB4F0";
const BLUE_INK = "#2F5FA8";
const S = 256;

const doc = (title, body) => `<svg xmlns="http://www.w3.org/2000/svg" width="${S}" height="${S}" viewBox="0 0 ${S} ${S}"><title>${title}</title>${body}</svg>`;

// A shape with its ink edge and a dropped plate.
function plated(d, fill, { ink = 12, drop = [5, 7] } = {}) {
	return (
		`<g transform="translate(${drop[0]} ${drop[1]})"><path d="${d}" fill="${C.shadow}" fill-opacity="0.9" stroke="${C.shadow}" stroke-opacity="0.9" stroke-width="${ink}" stroke-linejoin="round"/></g>` +
		`<path d="${d}" fill="${fill}" stroke="${C.ink}" stroke-width="${ink}" stroke-linejoin="round"/>`
	);
}

const rough = (pts, seed, amp = 1.2, step = 8) => jitter(subdivide(pts, step), amp, seed);

function paperGrad(id) {
	return `<defs><linearGradient id="${id}" x1="0" y1="0" x2="0.5" y2="1"><stop offset="0" stop-color="${C.paper}"/><stop offset="1" stop-color="${C.paperShade}"/></linearGradient></defs>`;
}

// A digit 1 in the lettering hand (the brand alphabet has no digits yet).
function one(cx, cy, h, color, w = 16) {
	const d = `M${fmt(cx - h * 0.22)} ${fmt(cy - h * 0.28)} L${fmt(cx + h * 0.04)} ${fmt(cy - h * 0.5)} L${fmt(cx + h * 0.02)} ${fmt(cy + h * 0.5)}`;
	return `<path d="${d}" fill="none" stroke="${C.ink}" stroke-width="${w + 10}" stroke-linecap="round" stroke-linejoin="round"/><path d="${d}" fill="none" stroke="${color}" stroke-width="${w}" stroke-linecap="round" stroke-linejoin="round"/>`;
}

const ICONS = {
	account_xp: (small) => {
		let b = paperGrad("xpp");
		const tag = rough([[70, 70], [150, 52], [196, 86], [204, 212], [64, 222], [52, 104]], 3, small ? 0.6 : 1.4);
		b += plated(smoothPath(tag, true, 0.35), "url(#xpp)", { ink: small ? 16 : 12 });
		// string loop
		b += `<circle cx="112" cy="84" r="${small ? 12 : 10}" fill="${C.candleDeep}" stroke="${C.ink}" stroke-width="7"/>`;
		if (!small) b += `<path d="M112 74 Q100 34 130 22 Q160 18 150 50" fill="none" stroke="${C.ink}" stroke-width="7" stroke-linecap="round"/>`;
		// the Moon Blue XP lantern (the XP art is a lantern)
		const L = (pts) => transform(pts, { rot: 6, ox: 128, oy: 146, sx: small ? 1.2 : 1, sy: small ? 1.2 : 1 });
		b += `<path d="${polyPath(L([[104, 118], [116, 104], [140, 104], [152, 118]]))}" fill="${BLUE_INK}" stroke="${BLUE_INK}" stroke-width="10" stroke-linejoin="round"/>`;
		b += `<path d="${polyPath(L([[106, 120], [150, 120], [146, 172], [110, 174]]))}" fill="${BLUE}" stroke="${BLUE_INK}" stroke-width="${small ? 12 : 9}" stroke-linejoin="round"/>`;
		b += `<path d="${flamePath(...L([[128, 150]])[0], small ? 34 : 30, { lean: 4, seed: 2 })}" fill="${C.paper}"/>`;
		b += `<path d="${polyPath(L([[102, 174], [154, 172], [148, 184], [108, 186]]))}" fill="${BLUE_INK}" stroke="${BLUE_INK}" stroke-width="8" stroke-linejoin="round"/>`;
		b += `<path d="${smoothPath(L(curlPoints(128, 92, 10, 0.9, { start: 90, dir: 1, inner: 1, seed: 4 })), false)}" fill="none" stroke="${BLUE_INK}" stroke-width="${small ? 9 : 7}" stroke-linecap="round"/>`;
		if (!small) for (let i = 0; i < 5; i++) b += `<path d="M${100 + i * 13} 198 L${96 + i * 13} 214" stroke="${BLUE_INK}" stroke-width="7" stroke-linecap="round"/>`;
		if (!small) b += `<path d="M92 210 L162 200" stroke="${BLUE_INK}" stroke-width="6" stroke-linecap="round"/>`;
		return b;
	},
	level_up: (small) => {
		let b = glow(128, 120, 120, C.candle, "lg", 0.35);
		const hex = [];
		for (let i = 0; i < 6; i++) {
			const a = (i / 6) * Math.PI * 2 - Math.PI / 2 + 0.07;
			hex.push([128 + Math.cos(a) * 98, 140 + Math.sin(a) * 92]);
		}
		const hd = polyPath(rough(hex, 5, small ? 0.6 : 1.3, 10));
		b += plated(hd, C.ink, { ink: small ? 18 : 14 });
		const inner = transform(rough(hex, 5, 1, 10), { sx: 0.8, sy: 0.8, ox: 128, oy: 140 });
		b += `<path d="${polyPath(inner)}" fill="${C.plumDeep}" stroke="${C.candle}" stroke-width="${small ? 12 : 8}" stroke-linejoin="round"/>`;
		// an up-arrow made of the Curl: a fat rising stroke that hooks at the top, a flame tip
		const rise = [[110, 196], [118, 160], [126, 128], [134, 100]];
		b += curlStroke(rise, small ? 26 : 22, C.bone, { small });
		b += `<path d="${polyPath([[96, 112], [134, 66], [168, 116]], false)}" fill="none" stroke="${C.ink}" stroke-width="${small ? 46 : 38}" stroke-linecap="round" stroke-linejoin="round"/>`;
		b += `<path d="${polyPath([[96, 112], [134, 66], [168, 116]], false)}" fill="none" stroke="${C.candle}" stroke-width="${small ? 26 : 22}" stroke-linecap="round" stroke-linejoin="round"/>`;
		if (!small) b += spark(186, 70, 14, C.candleBright, 12) + spark(70, 82, 10, C.bone, 30);
		return b;
	},
	daily_challenge: (small) => {
		let b = paperGrad("dp");
		const slip = rough([[58, 52], [196, 46], [204, 182], [186, 196], [168, 186], [148, 200], [124, 188], [100, 202], [80, 190], [62, 200]], 7, small ? 0.6 : 1.4);
		b += plated(polyPath(slip), "url(#dp)", { ink: small ? 16 : 12 });
		// pinned with a nail
		b += `<circle cx="128" cy="62" r="${small ? 11 : 9}" fill="${C.nightLine}" stroke="${C.ink}" stroke-width="6"/>`;
		// tonight's crescent, teal, and one small candle tick
		b += `<path d="${crescentPath(122, 132, small ? 52 : 46, { bite: 0.84, dist: 0.56, dir: -35 })}" fill="${C.teal}" stroke="${C.ink}" stroke-width="${small ? 14 : 10}" stroke-linejoin="round"/>`;
		if (!small) b += spark(166, 104, 13, C.candleDeep, 10) + `<path d="M74 176 L182 172" stroke="${C.paperShade}" stroke-width="6" stroke-linecap="round"/>`;
		return b;
	},
	weekly_challenge: (small) => {
		let b = paperGrad("wp");
		const back = transform(rough([[54, 60], [188, 50], [198, 196], [64, 204]], 8, 1.2), { rot: -9, ox: 128, oy: 128, dx: -6, dy: 4 });
		b += plated(polyPath(back), C.paperShade, { ink: small ? 16 : 12 });
		const front = transform(rough([[60, 56], [196, 50], [204, 194], [68, 204]], 9, small ? 0.6 : 1.4), { rot: 5, ox: 128, oy: 128, dx: 6 });
		b += plated(polyPath(front), "url(#wp)", { ink: small ? 16 : 12 });
		b += `<circle cx="134" cy="66" r="${small ? 11 : 9}" fill="${C.nightLine}" stroke="${C.ink}" stroke-width="6"/>`;
		// the full moon, the Curl carved into it
		const mr = small ? 50 : 44;
		const moon = blob(134, 134, mr, mr * 0.97, { seed: 12, wob: 0.03 });
		b += `<path d="${smoothPath(moon)}" fill="${C.tealDeep}" stroke="${C.ink}" stroke-width="${small ? 14 : 10}"/>`;
		b += `<path d="${smoothPath(curlPoints(134, 136, mr * 0.66, 1.3, { start: 160, inner: 0.2, seed: 13 }), false)}" fill="none" stroke="${C.teal}" stroke-width="${small ? 14 : 10}" stroke-linecap="round"/>`;
		if (!small) for (let i = 0; i < 7; i++) b += `<circle cx="${92 + i * 14}" cy="${192 - i * 0.8}" r="4" fill="${i < 3 ? C.candleDeep : C.paperShade}"/>`;
		return b;
	},
	first_keep: (small) => {
		let b = glow(118, 130, 110, C.candle, "fk", 0.3);
		// the Hero Pumpkin, painted: overlapping lobes, a curly stem, carved glowing eyes
		const lobes = [
			[72, 146, 54, 60, -8],
			[184, 146, 54, 60, 8],
			[100, 144, 50, 66, -4],
			[156, 144, 50, 66, 4],
			[128, 142, 52, 70, 0],
		];
		const body = blob(128, 146, 108, 72, { seed: 21, wob: 0.03 });
		b += `<g transform="translate(5 7)"><path d="${smoothPath(body)}" fill="${C.shadow}" fill-opacity="0.9" stroke="${C.shadow}" stroke-width="14"/></g>`;
		for (const [x, y, rx, ry, rot] of lobes)
			b += `<ellipse cx="${x}" cy="${y}" rx="${rx}" ry="${ry}" transform="rotate(${rot} ${x} ${y})" fill="${x === 128 ? "#F58A33" : C.pumpkin}" stroke="${C.ink}" stroke-width="${small ? 12 : 9}"/>`;
		if (!small) b += `<ellipse cx="104" cy="112" rx="18" ry="10" fill="#FFB36B" opacity="0.7" transform="rotate(-20 104 112)"/>`;
		// stem with a curl
		b += curlStroke([[124, 82], [126, 64], [138, 48], ...curlPoints(150, 50, 12, 0.9, { start: 180, dir: 1, inner: 1, seed: 2 })], small ? 16 : 13, "#5C3A22", { small });
		// carved eyes: lit triangle cut-outs, the left one a touch bigger (crooked)
		for (const [x, k, rot] of [[102, 1.08, -8], [154, 0.96, 10]]) {
			const e = transform([[x - 16 * k, 152], [x + 2, 120 - 4 * k], [x + 16 * k, 150]], { rot, ox: x, oy: 140 });
			b += `<path d="${smoothPath(e, true, 0.35)}" fill="${C.candleBright}" stroke="${C.ink}" stroke-width="${small ? 9 : 7}" stroke-linejoin="round"/>`;
		}
		if (!small) b += `<path d="M98 176 Q128 194 160 174" fill="none" stroke="${C.ink}" stroke-width="12" stroke-linecap="round"/><path d="M98 176 Q128 194 160 174" fill="none" stroke="${C.candleBright}" stroke-width="5" stroke-linecap="round"/>`;
		// the "1" wax seal
		const seal = blob(196, 196, small ? 42 : 36, small ? 40 : 34, { seed: 23, wob: 0.09, n: 40 });
		b += plated(smoothPath(seal), C.plumHaze, { ink: small ? 12 : 9, drop: [3, 5] });
		b += one(197, 196, small ? 46 : 40, C.candle, small ? 12 : 10);
		return b;
	},
	first_win: (small) => {
		let b = glow(128, 96, 110, C.candle, "fw", 0.4);
		// the Top Keepers plinth: three crooked steps, the first one tallest and lit
		const steps = [
			{ pts: [[34, 140], [92, 136], [94, 214], [30, 216]], fill: C.nightRaised, seed: 31 },
			{ pts: [[162, 152], [222, 156], [226, 216], [164, 214]], fill: C.nightRaised, seed: 32 },
			{ pts: [[84, 104], [170, 98], [174, 216], [86, 218]], fill: C.candle, seed: 33 },
		];
		for (const s of steps) b += plated(polyPath(rough(s.pts, s.seed, small ? 0.5 : 1.2)), s.fill, { ink: small ? 16 : 12 });
		if (!small) b += `<path d="${polyPath(rough([[96, 112], [160, 108], [162, 124], [96, 128]], 34, 0.8))}" fill="${C.candleBright}" opacity="0.8"/>`;
		b += one(128, 162, small ? 62 : 54, C.plumDeep, small ? 16 : 13);
		// a spark above the first step
		b += spark(132, 62, small ? 34 : 28, C.candleBright, 8);
		return b;
	},
	mastery_candle: (small) => {
		let b = glow(130, 70, 110, C.candleBright, "mc", 0.5);
		// a little ink dish
		const dish = rough([[64, 206], [192, 202], [176, 228], [80, 230]], 41, 1);
		b += plated(smoothPath(dish, true, 0.4), C.ink, { ink: 10 });
		b += candle(128, 210, small ? 72 : 64, 120, { small, lean: -5, seed: 42, wax: "#F3DDB0", waxShade: C.paperShade, flameH: small ? 96 : 86 });
		if (!small) b += spark(188, 64, 12, C.candleBright, 0);
		return b;
	},
	ranked_progress: (small) => {
		const cx = 128;
		const cy = 132;
		const r = 86;
		let b = "";
		const ring = blob(cx, cy, r + 22, r + 20, { seed: 51, wob: 0.02 });
		b += plated(smoothPath(ring), C.tealDeep, { ink: small ? 16 : 12 });
		// track and a 70% silver arc
		b += `<circle cx="${cx}" cy="${cy}" r="${r}" fill="none" stroke="${C.ink}" stroke-width="${small ? 30 : 26}"/>`;
		b += `<circle cx="${cx}" cy="${cy}" r="${r}" fill="none" stroke="${C.nightLine}" stroke-width="${small ? 18 : 14}"/>`;
		const a0 = -90;
		const a1 = a0 + 252;
		const arcPts = [];
		for (let i = 0; i <= 40; i++) {
			const a = (a0 + ((a1 - a0) * i) / 40) * DEG;
			arcPts.push([cx + Math.cos(a) * r, cy + Math.sin(a) * r]);
		}
		b += `<path d="${polyPath(arcPts, false)}" fill="none" stroke="${C.silver}" stroke-width="${small ? 18 : 14}" stroke-linecap="round"/>`;
		const tip = arcPts[arcPts.length - 1];
		b += flame(tip[0] - 4, tip[1] - 10, small ? 50 : 42, { small, lean: -30, seed: 52 });
		// the moon at the centre
		b += `<path d="${crescentPath(cx - 4, cy + 2, small ? 44 : 40, { bite: 0.84, dist: 0.56, dir: -35 })}" fill="${C.bone}" stroke="${C.ink}" stroke-width="${small ? 12 : 9}" stroke-linejoin="round"/>`;
		return b;
	},
};

await open();
const names = Object.keys(ICONS);
const full = {};
const small = {};
for (const n of names) {
	full[n] = doc(n, ICONS[n](false));
	small[n] = doc(n, ICONS[n](true));
	writeText(join(OUT, "source", `${n}.svg`), full[n] + "\n");
	writeText(join(OUT, "source", `${n}_small.svg`), small[n] + "\n");
	for (const px of [32, 64, 128, 256]) await svgToPng(px <= 64 ? small[n] : full[n], px, px, join(OUT, `${px}`, `${n}_${px}.png`));
}
// Review sheet: 256 row on night, 64 row on night and paper, 32 row.
{
	const W = 40 + names.length * 280;
	const H = 760;
	const embed = (svg, x, y, s) => svg.replace(/^<svg[^>]*>/, `<svg xmlns="http://www.w3.org/2000/svg" x="${x}" y="${y}" width="${s}" height="${s}" viewBox="0 0 256 256">`);
	let b = `<rect width="${W}" height="${H}" fill="${C.night}"/><rect y="440" width="${W}" height="120" fill="${C.paper}"/>`;
	names.forEach((n, i) => {
		const x = 40 + i * 280;
		b += embed(full[n], x, 30, 240);
		b += `<text x="${x + 120}" y="300" text-anchor="middle" font-family="Inter, sans-serif" font-weight="700" font-size="18" letter-spacing="2" fill="${C.moonText}">${n.replace(/_/g, " ").toUpperCase()}</text>`;
		b += embed(small[n], x + 88, 340, 64);
		b += embed(small[n], x + 88, 468, 64);
		b += embed(small[n], x + 104, 610, 32);
	});
	await svgToPng(`<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}" viewBox="0 0 ${W} ${H}">${b}</svg>`, W, H, join(OUT, "sheets", "progression_sheet.png"));
}
await close();
console.log(`progression: ${names.length} icons`);
