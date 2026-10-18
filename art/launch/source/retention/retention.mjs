// Retention / reward presentation cards (1200x900, plus a 600x450 downscale): one mini-scene per
// moment, one family. Midnight Paper & Ink: an ink-plum cut card on a hard ink plate, a night
// window with the scene, the stamped title in the brand alphabet, a paper kicker tab at the top
// and an empty paper slip at the bottom that the runtime fills with the granted reward line.
//
//   level_up          the hex ink Level badge with a candle edge (empty number recess), two
//                     candles, the Moon Blue XP tally tag (assets/ui/rewards/reward_xp_hero.png)
//   daily_complete    one torn slip pinned to a notice board, tonight's crescent, a flame seal
//   weekly_complete   three slips fanned on the board, the full moon with the Curl, seven lit
//                     tally candles, a flame seal
//   first_keep        the real Hero Pumpkin render (art/launch/marketing/source/renders/
//                     endcard_pumpkin.png) on a doorstep in the Crooked Suburb, the "1" wax seal
//   first_top_finish  the Top Keepers stage (crimson valance, string lanterns, three plinths in
//                     the Top3Stage colours), all three plinths lit
//   mastery_candle    the Mastery shrine: moon window, curved shelf, the new candle lit brightest,
//                     older ones lit, the next ones unlit; a blank shelf plaque for the level
//   rank_promotion    old -> new rank badge, Ranked teal; the two badges come from
//                     art/launch/ranked/v2/badges/512/ when present, otherwise empty slots
//
// Edge language: PAPER (bone inner rule) for earned items, CANDLE (candle inner rule + warm glow)
// for an important change (level up, new Mastery candle, rank promotion).
// Transparent outside the card shape (the ink plate is part of the card).
//
// Usage: node art/launch/source/retention/retention.mjs [--rank-old <png>] [--rank-new <png>]

import { existsSync, readFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { C, candle, crescentPath, curlStroke, flame, glow, spark } from "../lib/kit.mjs";
import { wordSvg, wordWidth } from "../lib/lettering.mjs";
import { blob, curlPoints, DEG, fmt, jitter, polyPath, smoothPath, subdivide, transform } from "../lib/shapes.mjs";
import { close, open, svgToPng, writeText } from "../lib/render.mjs";

const here = dirname(fileURLToPath(import.meta.url));
const REPO = resolve(here, "..", "..", "..", "..");
const OUT = join(REPO, "art", "launch", "retention");
const W = 1200;
const H = 900;

const args = process.argv.slice(2);
const argVal = (k) => {
	const i = args.indexOf(k);
	return i >= 0 ? args[i + 1] : undefined;
};

const dataUri = (path) => `data:image/png;base64,${readFileSync(path).toString("base64")}`;
const ASSET = {
	xpTag: join(REPO, "assets", "ui", "rewards", "reward_xp_hero.png"),
	wax: join(REPO, "assets", "ui", "seal_wax.png"),
	pumpkin: join(REPO, "art", "launch", "marketing", "source", "renders", "endcard_pumpkin.png"),
	flourish: join(REPO, "art", "launch", "ranked", "support", "promotion_flourish_1024.png"),
};

const rough = (pts, seed, amp = 1.6, step = 12) => jitter(subdivide(pts, step), amp, seed);

function plated(d, fill, { ink = 10, drop = [8, 11], extra = "" } = {}) {
	return (
		`<g transform="translate(${drop[0]} ${drop[1]})"><path d="${d}" fill="${C.shadow}" fill-opacity="0.92" stroke="${C.shadow}" stroke-opacity="0.92" stroke-width="${ink}" stroke-linejoin="round"/></g>` +
		`<path d="${d}" fill="${fill}" stroke="${C.ink}" stroke-width="${ink}" stroke-linejoin="round" ${extra}/>`
	);
}

// A digit 1 in the lettering hand (the brand alphabet has no digits).
function one(cx, cy, h, color, w = 16) {
	const d = `M${fmt(cx - h * 0.22)} ${fmt(cy - h * 0.28)} L${fmt(cx + h * 0.04)} ${fmt(cy - h * 0.5)} L${fmt(cx + h * 0.02)} ${fmt(cy + h * 0.5)}`;
	return `<path d="${d}" fill="none" stroke="${C.ink}" stroke-width="${w + 12}" stroke-linecap="round" stroke-linejoin="round"/><path d="${d}" fill="none" stroke="${color}" stroke-width="${w}" stroke-linecap="round" stroke-linejoin="round"/>`;
}

// ---------------------------------------------------------------------------------------------
// Shared defs

function defs() {
	return `<defs>
<linearGradient id="paperG" x1="0" y1="0" x2="0.4" y2="1"><stop offset="0" stop-color="#F8F0DE"/><stop offset="1" stop-color="${C.paperShade}"/></linearGradient>
<linearGradient id="skyNight" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#120D1E"/><stop offset="0.55" stop-color="${C.plumDeep}"/><stop offset="1" stop-color="#1A1C30"/></linearGradient>
<linearGradient id="skyRanked" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#0B1622"/><stop offset="0.6" stop-color="${C.tealDeep}"/><stop offset="1" stop-color="#0F1C2A"/></linearGradient>
<linearGradient id="stageWall" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#1A1028"/><stop offset="1" stop-color="#2C1B3E"/></linearGradient>
<linearGradient id="wood" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#4A3342"/><stop offset="1" stop-color="#2E1F2C"/></linearGradient>
<linearGradient id="spot" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${C.candleBright}" stop-opacity="0.42"/><stop offset="1" stop-color="${C.candle}" stop-opacity="0"/></linearGradient>
<radialGradient id="vig" cx="0.5" cy="0.45" r="0.7"><stop offset="0.55" stop-color="#000" stop-opacity="0"/><stop offset="1" stop-color="#07060C" stop-opacity="0.75"/></radialGradient>
<filter id="grain" x="0" y="0" width="1" height="1"><feTurbulence type="fractalNoise" baseFrequency="0.9" numOctaves="2" seed="11"/><feColorMatrix values="0 0 0 0 1  0 0 0 0 0.95  0 0 0 0 0.88  0 0 0 0.06 0"/><feComposite in2="SourceGraphic" operator="in"/></filter>
<filter id="inkline" x="-10%" y="-10%" width="120%" height="120%">
  <feComponentTransfer in="SourceAlpha" result="solid"><feFuncA type="discrete" tableValues="0 0 0 0 0 0 0 0 1 1"/></feComponentTransfer>
  <feMorphology in="solid" operator="dilate" radius="7" result="fat"/>
  <feFlood flood-color="${C.ink}"/><feComposite in2="fat" operator="in" result="edge"/>
  <feOffset in="fat" dx="9" dy="12" result="dropA"/><feFlood flood-color="${C.shadow}" flood-opacity="0.85"/><feComposite in2="dropA" operator="in" result="drop"/>
  <feMerge><feMergeNode in="drop"/><feMergeNode in="edge"/><feMergeNode in="SourceGraphic"/></feMerge>
</filter>
</defs>`;
}

// Tint a white, shaded asset (seal_wax.png): multiply by a colour, keep its own shading.
function tintFilter(id, hex) {
	const r = parseInt(hex.slice(1, 3), 16) / 255;
	const g = parseInt(hex.slice(3, 5), 16) / 255;
	const b = parseInt(hex.slice(5, 7), 16) / 255;
	return `<defs><filter id="${id}" x="-15%" y="-15%" width="130%" height="140%"><feColorMatrix values="${r} 0 0 0 0  0 ${g} 0 0 0  0 0 ${b} 0 0  0 0 0 1 0" result="t"/>
<feComponentTransfer in="SourceAlpha" result="solid"><feFuncA type="discrete" tableValues="0 0 0 0 0 1 1 1 1 1"/></feComponentTransfer>
<feMorphology in="solid" operator="dilate" radius="5" result="fat"/><feFlood flood-color="${C.ink}"/><feComposite in2="fat" operator="in" result="edge"/>
<feOffset in="fat" dx="5" dy="7" result="dA"/><feFlood flood-color="${C.shadow}" flood-opacity="0.85"/><feComposite in2="dA" operator="in" result="drop"/>
<feMerge><feMergeNode in="drop"/><feMergeNode in="edge"/><feMergeNode in="t"/></feMerge></filter></defs>`;
}

// ---------------------------------------------------------------------------------------------
// The card family

const OUTER = rough([[50, 120], [122, 52], [1140, 42], [1152, 836], [600, 852], [58, 848]], 3, 2.2, 14);
const WINDOW = rough([[100, 112], [1102, 100], [1108, 566], [94, 574]], 4, 1.8, 14);
const CX = 600;

function moonDisc(cx, cy, r, seed = 70) {
	let s = glow(cx, cy, r * 2, C.teal, `mh${seed}`, 0.35);
	s += `<path d="${smoothPath(blob(cx, cy, r, r * 0.97, { seed, wob: 0.018, lean: -6 }))}" fill="#D8DCE8" stroke="${C.ink}" stroke-width="8"/>`;
	s += `<path d="${smoothPath(blob(cx + r * 0.22, cy + r * 0.16, r * 0.74, r * 0.7, { seed: seed + 1, wob: 0.05 }))}" fill="${C.silver}" opacity="0.55"/>`;
	for (const [dx, dy, k] of [[-0.42, -0.2, 0.12], [0.18, -0.38, 0.08], [-0.2, 0.42, 0.1], [0.4, 0.3, 0.13]])
		s += `<ellipse cx="${cx + dx * r}" cy="${cy + dy * r}" rx="${k * r}" ry="${k * r * 0.85}" fill="#B6BCCE" opacity="0.7"/>`;
	return s;
}

function crescentMoon(cx, cy, r, color = "#D8DCE8", dir = -35, id = "cm") {
	return glow(cx, cy, r * 2.1, C.teal, id, 0.3) + `<path d="${crescentPath(cx, cy, r, { bite: 0.84, dist: 0.56, dir })}" fill="${color}" stroke="${C.ink}" stroke-width="8" stroke-linejoin="round"/>`;
}

function stars(list, color = C.bone) {
	return list.map(([x, y, r], i) => (r > 6 ? spark(x, y, r, color, i * 23) : `<circle cx="${x}" cy="${y}" r="${r}" fill="${color}" opacity="0.6"/>`)).join("");
}

// A row of crooked storybook houses as one silhouette, base at y.
function rooftops(base, houses, fill, seed, windows = [], bottom = 600) {
	const pts = [[60, bottom], [60, base]];
	for (const [x, w, peak, chim, lean] of houses) {
		const eave = peak + w * 0.55;
		pts.push([x, base], [x + lean, eave], [x + w * 0.5 + lean * 3, peak]);
		if (chim) pts.push([x + w * 0.72 + lean, peak + w * 0.24], [x + w * 0.72 + lean * 2, peak - w * 0.06], [x + w * 0.86 + lean * 2, peak - w * 0.04], [x + w * 0.86 + lean, peak + w * 0.34]);
		pts.push([x + w + lean, eave], [x + w, base]);
	}
	pts.push([1140, base], [1140, bottom]);
	let s = `<path d="${polyPath(jitter(subdivide(pts, 14), 1.8, seed))}" fill="${fill}" stroke="${C.ink}" stroke-width="6" stroke-linejoin="round"/>`;
	for (const [x, y, w = 16, h = 22] of windows) {
		s += glow(x + w / 2, y + h / 2, 40, C.candle, `wg${seed}${x}`, 0.38);
		s += `<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="${w * 0.45}" fill="${C.candle}" stroke="${C.ink}" stroke-width="4" transform="rotate(${(x % 9) - 4} ${x} ${y})"/>`;
	}
	return s;
}

// Paper kicker tab hanging over the top edge.
function kickerTab(text, seed) {
	const cap = 34;
	const opts = { seed, tilt: 0.6, face: C.ink, ink: C.ink, outline: 0.01, shadowOpacity: 0 };
	const w = wordWidth(text, cap, opts) + 64;
	const x0 = CX - w / 2;
	const x1 = CX + w / 2;
	const tab = rough([[x0, 20], [x1, 16], [x1 + 6, 86], [x0 - 4, 90]], seed, 1.3, 10);
	let s = `<g transform="rotate(-1.4 ${CX} 54)">`;
	s += plated(polyPath(tab), "url(#paperG)", { ink: 9, drop: [6, 8] });
	s += `<circle cx="${x0 + 18}" cy="36" r="6" fill="${C.nightLine}" stroke="${C.ink}" stroke-width="4"/><circle cx="${x1 - 16}" cy="34" r="6" fill="${C.nightLine}" stroke="${C.ink}" stroke-width="4"/>`;
	s += wordSvg(text, CX, 55, cap, opts);
	return s + `</g>`;
}

// The stamped title in the brand alphabet, bone (paper edge) or candle (candle edge).
function title(text, seed, face) {
	const opts = { seed, tilt: 0.85, face, rotate: -2 };
	const cap = Math.min(106, (106 * 860) / wordWidth(text, 106, opts));
	return wordSvg(text, CX, 606, cap, opts);
}

// Empty paper slip: the runtime reward line goes here (Builder Sans, ink on paper).
export const SLIP = { x: 330, y: 704, w: 540, h: 72 };
function slip(seed) {
	const top = [[282, 690], [918, 684]];
	const bottom = [];
	for (let i = 0; i <= 14; i++) {
		const x = 922 - (i / 14) * 642;
		bottom.push([x, 792 + (i % 2 ? 9 : -2) + Math.sin(i * 1.7 + seed) * 3]);
	}
	const pts = jitter(subdivide([...top, [922, 790], ...bottom.slice(1, -1), [280, 794]], 12), 1.2, seed);
	let s = `<g transform="rotate(0.8 600 740)">`;
	s += plated(polyPath(pts), "url(#paperG)", { ink: 9, drop: [7, 10] });
	s += `<path d="M310 778 L890 774" stroke="${C.paperShade}" stroke-width="3" stroke-linecap="round" opacity="0.9"/>`;
	return s + `</g>`;
}

function card({ name, kicker, titleText, edge, sky = "skyNight", scene, seed }) {
	const candleEdge = edge === "candle";
	let b = defs();
	// ink plate and the card
	b += plated(polyPath(OUTER), C.ink, { ink: 12, drop: [14, 18] });
	b += `<defs><clipPath id="cardclip"><path d="${polyPath(OUTER)}"/></clipPath></defs>`;
	if (candleEdge) b += `<g clip-path="url(#cardclip)">${glow(CX, 330, 620, C.candle, "cardglow", 0.14)}</g>`;
	const inner = transform(OUTER, { sx: 0.962, sy: 0.948, ox: 600, oy: 448 });
	b += `<path d="${polyPath(inner)}" fill="none" stroke="${candleEdge ? C.candle : C.paperShade}" stroke-width="${candleEdge ? 6 : 4}" stroke-linejoin="round" opacity="${candleEdge ? 1 : 0.7}"/>`;
	// the night window with the scene
	b += `<defs><clipPath id="win"><path d="${polyPath(WINDOW)}"/></clipPath></defs>`;
	b += `<g clip-path="url(#win)"><rect width="${W}" height="${H}" fill="url(#${sky})"/>${scene()}<rect x="90" y="96" width="1024" height="484" fill="url(#vig)"/></g>`;
	b += `<path d="${polyPath(WINDOW)}" fill="none" stroke="${C.ink}" stroke-width="10" stroke-linejoin="round"/>`;
	b += `<path d="${polyPath(transform(WINDOW, { dx: 0, dy: 0 }))}" fill="none" stroke="${C.nightLine}" stroke-width="3" opacity="0.6" transform="translate(4 6)"/>`;
	b += kickerTab(kicker, seed + 1);
	b += title(titleText, seed + 2, candleEdge ? C.candle : C.bone);
	b += slip(seed + 3);
	// the Curl, once, as the corner mark
	b += curlStroke(curlPoints(1086, 806, 18, 1.15, { start: 180, dir: 1, inner: 0.25, seed }), 5, candleEdge ? C.candleDeep : C.paperShade, { ink: false });
	b += `<path d="${polyPath(OUTER)}" fill="#000" filter="url(#grain)"/>`;
	return `<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}" viewBox="0 0 ${W} ${H}"><title>SPOOKSIDE ${name.replace(/_/g, " ")} card</title>${b}</svg>`;
}

// ---------------------------------------------------------------------------------------------
// Scene pieces

function ledge(y, seed, fill = "url(#wood)") {
	const pts = rough([[60, y], [1140, y - 8], [1140, 600], [60, 600]], seed, 1.6, 16);
	return `<path d="${polyPath(pts)}" fill="${fill}" stroke="${C.ink}" stroke-width="8" stroke-linejoin="round"/><path d="M80 ${y + 14} L1120 ${y + 6}" stroke="#5E4456" stroke-width="4" opacity="0.7"/>`;
}

function noticeBoard(seed) {
	let s = "";
	// two posts and a crooked plank board
	for (const [x, lean] of [[300, -2], [900, 3]]) s += `<path d="${polyPath(rough([[x - 18, 150], [x + 18, 146], [x + 22 + lean, 600], [x - 20 + lean, 600]], seed + x, 1.4))}" fill="#2E1F2C" stroke="${C.ink}" stroke-width="8"/>`;
	const board = rough([[250, 150], [952, 136], [960, 520], [244, 532]], seed, 2, 14);
	s += plated(polyPath(board), "url(#wood)", { ink: 9, drop: [8, 10] });
	for (const y of [226, 318, 410]) s += `<path d="M258 ${y + 4} Q600 ${y - 6} 950 ${y - 10}" fill="none" stroke="${C.ink}" stroke-width="5" opacity="0.65"/>`;
	for (const [x, y] of [[272, 170], [930, 158], [270, 508], [936, 498]]) s += `<circle cx="${x}" cy="${y}" r="5" fill="${C.nightLine}" stroke="${C.ink}" stroke-width="3"/>`;
	return s;
}

function paperSlip(pts, seed, rot, ox, oy, fill = "url(#paperG)") {
	const p = transform(rough(pts, seed, 1.5, 10), { rot, ox, oy });
	return plated(polyPath(p), fill, { ink: 9, drop: [8, 10] });
}

// The challenge-complete flame seal: the shared wax seal print tinted, a flame pressed in.
function flameSeal(cx, cy, r, id, color = "#7E1E2A") {
	let s = tintFilter(id, color);
	s += `<image href="${dataUri(ASSET.wax)}" x="${cx - r}" y="${cy - r}" width="${r * 2}" height="${r * 2}" filter="url(#${id})" transform="rotate(-12 ${cx} ${cy})"/>`;
	s += flame(cx + 2, cy + 4, r * 0.95, { lean: 4, seed: 3, color: C.candle, core: C.candleBright });
	return s;
}

function hexPts(cx, cy, rx, ry, rot = 0.07) {
	const p = [];
	for (let i = 0; i < 6; i++) {
		const a = (i / 6) * Math.PI * 2 - Math.PI / 2 + rot;
		p.push([cx + Math.cos(a) * rx, cy + Math.sin(a) * ry]);
	}
	return p;
}

// ---------------------------------------------------------------------------------------------
// The seven scenes

const SCENES = {
	level_up: {
		kicker: "ACCOUNT",
		titleText: "LEVEL UP!",
		edge: "candle",
		seed: 10,
		scene: () => {
			let s = crescentMoon(220, 200, 54, "#D8DCE8", -35, "lm");
			s += stars([[330, 150, 3], [1000, 170, 3], [940, 260, 9], [170, 330, 3], [1040, 380, 3]]);
			s += rooftops(520, [[60, 170, 420, 1, -4], [880, 200, 400, 0, 4]], "#1B1A2E", 12, [[130, 470], [960, 455]]);
			s += ledge(540, 13);
			s += glow(600, 320, 360, C.candle, "lug", 0.42);
			// flanking candles
			s += candle(330, 548, 62, 170, { lean: -6, seed: 14, flameH: 80 });
			s += candle(990, 548, 50, 120, { lean: 5, seed: 15, flameH: 62 });
			// the hex Level badge, candle edge, an empty recess for the number
			const hex = rough(hexPts(600, 318, 188, 176), 16, 1.6, 12);
			s += plated(polyPath(hex), C.ink, { ink: 16, drop: [10, 14] });
			s += `<path d="${polyPath(transform(hex, { sx: 0.82, sy: 0.82, ox: 600, oy: 318 }))}" fill="${C.plumDeep}" stroke="${C.candle}" stroke-width="12" stroke-linejoin="round"/>`;
			const recess = transform(hex, { sx: 0.5, sy: 0.5, ox: 600, oy: 330 });
			s += `<path d="${polyPath(recess)}" fill="${C.shadow}" stroke="${C.ink}" stroke-width="8" stroke-linejoin="round"/>`;
			s += `<path d="${polyPath(transform(recess, { sx: 0.84, sy: 0.84, ox: 600, oy: 330 }))}" fill="none" stroke="${C.candleDeep}" stroke-width="3" stroke-dasharray="2 9" stroke-linecap="round" opacity="0.9"/>`;
			// the rising candle chevron breaking out of the top of the badge
			const chev = [[536, 214], [600, 144], [664, 214]];
			s += `<path d="${polyPath(chev, false)}" fill="none" stroke="${C.ink}" stroke-width="50" stroke-linecap="round" stroke-linejoin="round"/>`;
			s += `<path d="${polyPath(chev, false)}" fill="none" stroke="${C.candle}" stroke-width="28" stroke-linecap="round" stroke-linejoin="round"/>`;
			// the XP tally tag that filled it, leaning on the badge
			s += `<image href="${dataUri(ASSET.xpTag)}" x="716" y="300" width="230" height="230" transform="rotate(14 831 415)" filter="url(#inkline)"/>`;
			s += spark(778, 168, 16, C.candleBright, 12) + spark(430, 190, 11, C.bone, 30);
			return s;
		},
	},
	daily_complete: {
		kicker: "DAILY CHALLENGE",
		titleText: "COMPLETE!",
		edge: "paper",
		seed: 20,
		scene: () => {
			let s = crescentMoon(1010, 190, 50, C.teal, -35, "dm");
			s += stars([[180, 160, 3], [140, 300, 8], [1060, 330, 3], [990, 470, 3]]);
			s += noticeBoard(21);
			s += paperSlip([[430, 170], [770, 164], [780, 470], [742, 486], [700, 472], [652, 490], [606, 474], [560, 492], [512, 476], [466, 490], [436, 474]], 22, -3, 600, 320);
			s += `<circle cx="598" cy="190" r="10" fill="${C.nightLine}" stroke="${C.ink}" stroke-width="5"/>`;
			s += `<path d="${crescentPath(590, 324, 100, { bite: 0.84, dist: 0.56, dir: -35 })}" fill="${C.teal}" stroke="${C.ink}" stroke-width="11" stroke-linejoin="round"/>`;
			s += `<path d="M482 446 L700 440" stroke="${C.paperShade}" stroke-width="7" stroke-linecap="round"/>`;
			s += flameSeal(752, 440, 74, "ds");
			return s;
		},
	},
	weekly_complete: {
		kicker: "WEEKLY CHALLENGE",
		titleText: "COMPLETE!",
		edge: "paper",
		seed: 30,
		scene: () => {
			let s = moonDisc(190, 200, 62, 31);
			s += stars([[330, 140, 3], [1040, 170, 9], [1000, 300, 3], [1070, 450, 3]]);
			s += noticeBoard(32);
			s += paperSlip([[420, 180], [760, 170], [772, 482], [430, 492]], 33, -11, 600, 330, C.paperShade);
			s += paperSlip([[430, 176], [770, 168], [780, 484], [438, 494]], 34, 8, 600, 330, "url(#paperG)");
			s += paperSlip([[436, 166], [766, 162], [774, 478], [442, 488]], 35, -2, 600, 330, "url(#paperG)");
			s += `<circle cx="602" cy="184" r="10" fill="${C.nightLine}" stroke="${C.ink}" stroke-width="5"/>`;
			const mr = 88;
			s += `<path d="${smoothPath(blob(600, 306, mr, mr * 0.97, { seed: 36, wob: 0.03 }))}" fill="${C.tealDeep}" stroke="${C.ink}" stroke-width="11"/>`;
			s += `<path d="${smoothPath(curlPoints(600, 308, mr * 0.66, 1.3, { start: 160, inner: 0.2, seed: 37 }), false)}" fill="none" stroke="${C.teal}" stroke-width="13" stroke-linecap="round"/>`;
			// seven tally candles, all lit: the whole week kept
			for (let i = 0; i < 7; i++) {
				const x = 486 + i * 38;
				const y = 444 - i * 1.2;
				s += `<rect x="${x - 7}" y="${y - 14}" width="14" height="30" rx="4" fill="${C.bone}" stroke="${C.ink}" stroke-width="4"/>`;
				s += flame(x + 1, y - 26, 22, { small: true, seed: 40 + i, lean: 6 });
			}
			s += flameSeal(776, 196, 66, "ws");
			return s;
		},
	},
	first_keep: {
		kicker: "TODAY'S",
		titleText: "FIRST KEEP!",
		edge: "paper",
		seed: 40,
		scene: () => {
			let s = crescentMoon(230, 190, 52, "#D8DCE8", -35, "km");
			s += stars([[1010, 150, 9], [360, 140, 3], [940, 240, 3], [140, 320, 3]]);
			s += rooftops(500, [[40, 210, 300, 1, -4], [260, 150, 360, 0, 3], [790, 170, 330, 1, 4], [960, 190, 290, 0, -3]], "#1B2638", 41, [[110, 420], [300, 440], [860, 410], [1030, 400]]);
			s += rooftops(560, [[30, 260, 420, 0, 3], [900, 260, 400, 1, -4]], "#120F1D", 42, [[90, 480, 20, 28], [1010, 470, 20, 28]]);
			// the warm pool the Hero Pumpkin throws
			s += `<defs><radialGradient id="amberP"><stop offset="0" stop-color="${C.amber}" stop-opacity="0.6"/><stop offset="0.45" stop-color="${C.pumpkin}" stop-opacity="0.2"/><stop offset="1" stop-color="${C.pumpkin}" stop-opacity="0"/></radialGradient></defs>`;
			s += `<ellipse cx="600" cy="400" rx="430" ry="300" fill="url(#amberP)"/>`;
			// the doorstep
			const step = rough([[350, 500], [850, 492], [880, 600], [320, 600]], 43, 2, 14);
			s += `<path d="${polyPath(step)}" fill="#2A2438" stroke="${C.ink}" stroke-width="8" stroke-linejoin="round"/><path d="M362 512 L842 504" stroke="#4A4258" stroke-width="5" opacity="0.8"/>`;
			// the real Hero Pumpkin render with the one ink outline
			s += `<svg x="360" y="98" width="480" height="465" viewBox="230 290 620 600" overflow="visible"><image href="${dataUri(ASSET.pumpkin)}" x="0" y="0" width="1080" height="1080" filter="url(#inkline)"/></svg>`;
			// the "1" wax seal
			const seal = blob(842, 448, 64, 60, { seed: 44, wob: 0.09, n: 40 });
			s += plated(smoothPath(seal), C.plumHaze, { ink: 10, drop: [6, 8] });
			s += `<path d="${smoothPath(blob(842, 448, 46, 43, { seed: 45, wob: 0.05, n: 40 }))}" fill="none" stroke="${C.plumDeep}" stroke-width="5"/>`;
			s += one(844, 448, 62, C.candle, 13);
			return s;
		},
	},
	first_top_finish: {
		kicker: "YOUR FIRST",
		titleText: "TOP FINISH!",
		edge: "paper",
		seed: 50,
		scene: () => {
			let s = `<rect width="${W}" height="${H}" fill="url(#stageWall)"/>`;
			// back hills / houses of the stage backdrop
			s += rooftops(470, [[120, 200, 300, 1, -3], [430, 160, 340, 0, 4], [700, 180, 320, 1, -4], [920, 200, 300, 0, 3]], "#24183A", 51, [], 520);
			s += `<path d="${crescentPath(604, 196, 46, { bite: 0.82, dist: 0.5, dir: -40 })}" fill="#C8B8CE" stroke="${C.ink}" stroke-width="7"/>`;
			// floor planks
			s += `<path d="M60 488 L1140 480 L1140 600 L60 600 Z" fill="#2A1C26" stroke="${C.ink}" stroke-width="7"/>`;
			for (const x of [180, 330, 470, 610, 750, 890, 1030]) s += `<path d="M${x} 490 L${x + (x - 600) * 0.25} 600" stroke="${C.ink}" stroke-width="4" opacity="0.6"/>`;
			// spotlights: centre strongest
			for (const [x, k] of [[600, 1], [330, 0.55], [870, 0.55]]) s += `<path d="M${x - 40} 96 L${x + 40} 96 L${x + 150} 500 L${x - 150} 500 Z" fill="url(#spot)" opacity="${k}"/>`;
			// plinths in the Top3Stage colours
			const plinth = (cx, top, w, body, cap, medal, sd) => {
				let p = "";
				const base = rough([[cx - w * 0.62, top + 30], [cx + w * 0.62, top + 26], [cx + w * 0.66, 520], [cx - w * 0.66, 524]], sd, 1.4);
				p += plated(polyPath(base), body, { ink: 9, drop: [7, 9] });
				p += `<path d="${polyPath(rough([[cx - w * 0.72, 470], [cx + w * 0.72, 466], [cx + w * 0.76, 526], [cx - w * 0.76, 530]], sd + 1, 1.2))}" fill="#1A1420" stroke="${C.ink}" stroke-width="8"/>`;
				p += plated(polyPath(rough([[cx - w * 0.78, top], [cx + w * 0.8, top - 6], [cx + w * 0.86, top + 28], [cx - w * 0.82, top + 34]], sd + 2, 1.2)), cap, { ink: 9, drop: [5, 7] });
				// curl brackets
				if (w > 160) for (const dir of [-1, 1]) p += curlStroke([[cx + dir * w * 0.46, top + 120], [cx + dir * w * 0.47, top + 80], ...curlPoints(cx + dir * w * 0.34, top + 74, 14, 0.85, { start: dir > 0 ? 0 : 180, dir: -dir, inner: 0.9, seed: sd })], 7, "#B07A2E", { small: false });
				p += `<circle cx="${cx}" cy="${top + 150 > 440 ? 440 : top + 150}" r="${w * 0.26}" fill="${medal}" stroke="${C.ink}" stroke-width="9"/>`;
				p += candle(cx - w * 0.6, top + 2, 20, 54, { small: true, lean: -3, seed: sd + 3, flameH: 30 });
				p += candle(cx + w * 0.62, top - 2, 20, 46, { small: true, lean: 4, seed: sd + 4, flameH: 28 });
				return p;
			};
			s += plinth(330, 330, 150, "#4A3366", "#7A6A92", "#9A90AE", 52);
			s += plinth(870, 352, 150, "#22424E", "#5A4430", "#8A5A2E", 56);
			s += glow(600, 300, 230, C.candle, "tfg", 0.35);
			s += plinth(600, 262, 170, "#7A2433", "#B07A2E", "#C9973A", 60);
			// lanterns on a sagging string
			s += `<path d="M60 150 Q330 200 600 140 Q870 200 1140 150" fill="none" stroke="${C.ink}" stroke-width="5"/>`;
			for (const [x, y, round] of [[180, 166, 1], [330, 178, 0], [460, 162, 1], [740, 162, 0], [870, 178, 1], [1020, 166, 0]]) {
				s += glow(x, y + 24, 46, C.candleBright, `ln${x}`, 0.3);
				s += round ? `<ellipse cx="${x}" cy="${y + 24}" rx="22" ry="19" fill="${C.bone}" stroke="${C.ink}" stroke-width="5"/>` : `<rect x="${x - 15}" y="${y}" width="30" height="46" rx="5" fill="${C.bone}" stroke="${C.ink}" stroke-width="5"/>`;
			}
			// crimson scalloped valance and side drapes
			let val = "M60 90 L1140 90 L1140 130";
			for (let i = 0; i < 9; i++) {
				const x1 = 1140 - (i + 1) * 120;
				val += ` Q${x1 + 60} ${180 + (i % 2) * 8} ${x1} 130`;
			}
			s += `<path d="${val} Z" fill="#5A1E33" stroke="${C.ink}" stroke-width="8" stroke-linejoin="round"/>`;
			for (const [x0, x1, x2] of [[60, 150, 110], [1140, 1050, 1090]]) s += `<path d="M${x0} 90 L${x1} 90 Q${x2} 330 ${x1 + (x0 < 600 ? 10 : -10)} 600 L${x0} 600 Z" fill="#4A1829" stroke="${C.ink}" stroke-width="8"/>`;
			return s;
		},
	},
	mastery_candle: {
		kicker: "NEW MASTERY",
		titleText: "CANDLE LIT!",
		edge: "candle",
		seed: 60,
		scene: () => {
			let s = stars([[170, 160, 3], [1030, 150, 8], [1060, 300, 3], [140, 280, 3]]);
			// the shrine: roof beam, two posts and the round moon window
			s += `<path d="${polyPath(rough([[300, 120], [910, 112], [912, 600], [296, 600]], 61, 2))}" fill="#151424" stroke="${C.ink}" stroke-width="8"/>`;
			s += `<circle cx="604" cy="262" r="186" fill="#3A2A3A" stroke="${C.ink}" stroke-width="9"/>`;
			s += `<path d="${smoothPath(blob(604, 262, 160, 158, { seed: 62, wob: 0.015 }))}" fill="#D3D6E2" stroke="${C.ink}" stroke-width="7"/>`;
			for (const [dx, dy, r] of [[-60, -80, 18], [80, -20, 13], [-10, 70, 9]]) s += `<circle cx="${604 + dx}" cy="${262 + dy}" r="${r}" fill="#8D8494" opacity="0.8"/>`;
			s += `<path d="M470 360 Q560 300 640 320 Q700 290 760 250" fill="none" stroke="#2E1F2C" stroke-width="10" stroke-linecap="round"/>`;
			s += curlStroke(curlPoints(718, 246, 16, 1.1, { start: 180, dir: 1, inner: 0.2, seed: 63 }), 5, "#2E1F2C", { ink: false });
			for (const x of [300, 908]) s += `<path d="${polyPath(rough([[x - 30, 110], [x + 30, 108], [x + 34, 600], [x - 32, 600]], 64 + x, 1.4))}" fill="url(#wood)" stroke="${C.ink}" stroke-width="8"/>`;
			s += plated(polyPath(rough([[250, 96], [960, 84], [972, 140], [238, 150]], 65, 1.6)), "#2C2340", { ink: 9, drop: [6, 8] });
			// the curved shelf
			const curve = (x) => 400 + 70 * (1 - ((x - 604) / 440) ** 2);
			const top = [];
			for (let i = 0; i <= 20; i++) {
				const x = 150 + (i / 20) * 908;
				top.push([x, curve(x) - 30 * (i === 0 || i === 20 ? 1 : 0)]);
			}
			const under = top.map(([x, y]) => [x, y + 46]).reverse();
			s += plated(smoothPath(jitter([...top, ...under], 1.2, 66), true, 0.6), "url(#wood)", { ink: 9, drop: [6, 9] });
			s += `<path d="${smoothPath(top.map(([x, y]) => [x, y + 8]), false)}" fill="none" stroke="#6A4C5E" stroke-width="4" opacity="0.8"/>`;
			// the blank shelf plaque: the Mastery level goes here
			s += plated(polyPath(rough([[540, 482], [672, 478], [676, 532], [536, 536]], 67, 1.1, 8)), "url(#paperG)", { ink: 7, drop: [4, 6] });
			// candles: older lit, the new one brightest, the next ones unlit
			const lit = [[226, 104], [336, 116], [450, 124]];
			const unlit = [[760, 124], [872, 116], [982, 104]];
			for (const [x, h] of lit) s += candle(x, curve(x) + 6, 46, h, { lean: (x % 7) - 3, seed: x, flameH: 52, wax: "#EDE0C4" });
			for (const [x, h] of unlit) s += candle(x, curve(x) + 6, 46, h, { lean: (x % 5) - 2, seed: x, lit: false, wax: "#8C88B0", waxShade: "#6E6A92" });
			s += glow(604, 230, 300, C.candleBright, "mcg", 0.55);
			s += candle(604, curve(604) + 4, 76, 214, { lean: -3, seed: 68, flameH: 120, wax: "#F3DDB0" });
			s += spark(700, 150, 15, C.candleBright, 8) + spark(510, 196, 10, C.bone, 30);
			return s;
		},
	},
	rank_promotion: {
		kicker: "RANK UP",
		titleText: "PROMOTED!",
		edge: "candle",
		seed: 70,
		sky: "skyRanked",
		scene: () => {
			let s = stars([[170, 150, 3], [1040, 140, 9], [1070, 330, 3], [150, 420, 3], [480, 140, 3]], C.silver);
			s += rooftops(520, [[60, 200, 430, 1, -4], [900, 220, 420, 0, 4]], "#0D1A26", 71, [[140, 470], [990, 460]]);
			s += ledge(536, 72, "#16222E");
			// pedestals
			const ped = (cx, w, y, sd) => plated(polyPath(rough([[cx - w, y], [cx + w, y - 4], [cx + w * 1.12, 556], [cx - w * 1.1, 560]], sd, 1.3)), "#1F3140", { ink: 9, drop: [6, 8] });
			s += ped(330, 92, 492, 73) + ped(830, 130, 488, 74);
			// the old badge, dimmer
			s += slotOrBadge("old", 330, 330, 116, 0.6);
			// the rise: a silver Curl stroke swinging up to the new one, candle tip
			const rise = [[452, 400], [520, 420], [580, 390], [622, 330]];
			s += curlStroke(rise, 16, C.silver);
			// chevron head aimed along the stroke's last segment
			const [tx, ty] = [636, 308];
			const ang = Math.atan2(330 - 390, 622 - 580);
			const arm = (da) => [tx - Math.cos(ang + da) * 46, ty - Math.sin(ang + da) * 46];
			const head = [arm(0.7), [tx, ty], arm(-0.7)];
			s += `<path d="${polyPath(head, false)}" fill="none" stroke="${C.ink}" stroke-width="40" stroke-linecap="round" stroke-linejoin="round"/>`;
			s += `<path d="${polyPath(head, false)}" fill="none" stroke="${C.candle}" stroke-width="20" stroke-linecap="round" stroke-linejoin="round"/>`;
			// the new badge, lit, the Ranked promotion flourish behind it
			s += glow(830, 312, 300, C.candle, "rpg", 0.4);
			s += `<image href="${dataUri(ASSET.flourish)}" x="${830 - 330}" y="${312 - 330}" width="660" height="660" opacity="0.75"/>`;
			s += slotOrBadge("new", 830, 312, 168, 1);
			return s;
		},
	},
};

// Rank badge: the v2 ladder art when present, otherwise a clearly empty slot.
export const RANK_SLOTS = { old: { cx: 330, cy: 330, r: 116 }, new: { cx: 830, cy: 312, r: 168 } };
const V2 = join(REPO, "art", "launch", "ranked", "v2", "badges", "512");
// Default pair: a division promotion, Gold II -> Gold I (the top division adds the side candles
// and the ribbon, so it reads as a step up). A tier change such as Gold I -> Platinum III reads as
// a step DOWN with this ladder's art (entry divisions are plainer), so it is not the default.
const rankArt = {
	old: argVal("--rank-old") ?? join(V2, "rank_gold_2_512.png"),
	new: argVal("--rank-new") ?? join(V2, "rank_gold_1_512.png"),
};
function slotOrBadge(which, cx, cy, r, op) {
	const file = rankArt[which];
	if (file && existsSync(file)) {
		const size = r * 2.3;
		return `<image href="${dataUri(file)}" x="${cx - size / 2}" y="${cy - size / 2}" width="${size}" height="${size}" opacity="${op}"/>`;
	}
	// empty slot: a dark recess with a dashed silver ring, no art, no rank name
	const ring = blob(cx, cy, r, r * 0.98, { seed: which === "old" ? 81 : 82, wob: 0.02 });
	let s = `<path d="${smoothPath(ring)}" fill="${C.shadow}" fill-opacity="0.8" stroke="${C.ink}" stroke-width="10"/>`;
	s += `<path d="${smoothPath(transform(ring, { sx: 0.86, sy: 0.86, ox: cx, oy: cy }))}" fill="none" stroke="${C.silver}" stroke-width="5" stroke-dasharray="18 14" stroke-linecap="round" opacity="${0.5 + op * 0.4}"/>`;
	return s;
}

// ---------------------------------------------------------------------------------------------
// Slots the runtime (or the lead) fills, in 1200x900 card pixels. Halve for the 600 file.

const SLOT_DOC = {
	common: [{ id: "reward_line", ...SLIP, note: "runtime reward line on the paper slip (Builder Sans, ink/primary on paper, centred, <= 1 line)" }],
	level_up: [{ id: "level_number", x: 520, y: 260, w: 160, h: 140, note: "level number in the empty hex recess, centre (600, 330): Builder Sans ExtraBold, candle/400 with ink stroke, or a hand-lettered digit print" }],
	mastery_candle: [{ id: "mastery_level", x: 544, y: 484, w: 126, h: 46, note: "shelf plaque: 'M5' style level mark, ink on paper" }],
	rank_promotion: [
		{ id: "rank_old_badge", x: 330 - 133, y: 330 - 133, w: 266, h: 266, note: "old rank badge (512 art scaled to 266), centre (330, 330), opacity 0.6" },
		{ id: "rank_new_badge", x: 830 - 193, y: 312 - 193, w: 386, h: 386, note: "new rank badge (512 art scaled to 386), centre (830, 312), full opacity" },
	],
};

await open();
const names = Object.keys(SCENES);
const svgs = {};
for (const n of names) {
	const svg = card({ name: n, ...SCENES[n] });
	svgs[n] = svg;
	// the source SVG references the embedded prints by repo path instead of base64
	const src = svg.replace(/data:image\/png;base64,[A-Za-z0-9+/=]+/g, (m) => {
		for (const [k, p] of Object.entries(ASSET)) if (m === dataUri(p)) return "../../../../../" + p.slice(REPO.length + 1);
		return m === dataUri(rankArt.old) ? "../../../ranked/v2/badges/512/" + rankArt.old.split("/").pop() : "../../../ranked/v2/badges/512/" + rankArt.new.split("/").pop();
	});
	writeText(join(REPO, "art", "launch", "source", "retention", "svg", `${n}.svg`), src + "\n");
	await svgToPng(svg, W, H, join(OUT, "cards", `${n}.png`));
	await svgToPng(svg, 600, 450, join(OUT, "cards", `${n}_600.png`));
}
// The rank card again with empty badge slots, for a runtime that layers the badges itself.
{
	const keep = { ...rankArt };
	rankArt.old = rankArt.new = undefined;
	const svg = card({ name: "rank_promotion", ...SCENES.rank_promotion });
	svgs.rank_promotion_empty = svg;
	await svgToPng(svg, W, H, join(OUT, "cards", "rank_promotion_empty.png"));
	await svgToPng(svg, 600, 450, join(OUT, "cards", "rank_promotion_empty_600.png"));
	Object.assign(rankArt, keep);
}
writeText(join(OUT, "cards", "slots.json"), JSON.stringify({ space: "1200x900 card pixels (halve for _600)", slots: SLOT_DOC }, null, "\t") + "\n");

// Slot overlays: the card with every runtime slot drawn as a dashed box.
for (const n of names) {
	const list = [...SLOT_DOC.common, ...(SLOT_DOC[n] ?? [])];
	let o = "";
	for (const s of list) {
		o += `<rect x="${s.x}" y="${s.y}" width="${s.w}" height="${s.h}" fill="#FF3EA5" fill-opacity="0.12" stroke="#FF3EA5" stroke-width="3" stroke-dasharray="10 6"/>`;
		o += `<text x="${s.x + 6}" y="${s.y + 18}" font-family="Inter, sans-serif" font-size="15" font-weight="700" fill="#FF3EA5">${s.id} ${s.x},${s.y} ${s.w}x${s.h}</text>`;
	}
	const svg = svgs[n === "rank_promotion" ? "rank_promotion_empty" : n].replace(/<\/svg>$/, `${o}</svg>`);
	await svgToPng(svg, W, H, join(OUT, "cards", "slots", `${n}_slots.png`));
}

// Contact sheet on the night backdrop.
{
	const cols = 4;
	const cw = 600;
	const ch = 450;
	const gap = 40;
	const SW = gap + cols * (cw + gap);
	const rows = Math.ceil(names.length / cols);
	const SH = 120 + rows * (ch + 70) + 20;
	let b = `<rect width="${SW}" height="${SH}" fill="${C.night}"/>`;
	b += wordSvg("RETENTION CARDS", SW / 2, 60, 56, { seed: 5, face: C.bone });
	names.forEach((n, i) => {
		const x = gap + (i % cols) * (cw + gap);
		const y = 120 + Math.floor(i / cols) * (ch + 70);
		b += svgs[n].replace(/^<svg[^>]*>/, `<svg xmlns="http://www.w3.org/2000/svg" x="${x}" y="${y}" width="${cw}" height="${ch}" viewBox="0 0 ${W} ${H}">`);
		b += `<text x="${x + cw / 2}" y="${y + ch + 34}" text-anchor="middle" font-family="Inter, sans-serif" font-weight="700" font-size="18" letter-spacing="2" fill="${C.moonText}">${n.replace(/_/g, " ").toUpperCase()}</text>`;
	});
	await svgToPng(`<svg xmlns="http://www.w3.org/2000/svg" width="${SW}" height="${SH}" viewBox="0 0 ${SW} ${SH}">${b}</svg>`, SW, SH, join(OUT, "retention_sheet.png"));
}
await close();
console.log(`retention: ${names.length} cards`);
