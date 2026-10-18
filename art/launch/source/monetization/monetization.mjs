// SPOOKSIDE launch monetization presentation art (Lane D). Composites the real 3D layers from
// render_monetization.py (+ post_layers.py) with hand-authored SVG in Crooked & Candlelit /
// Midnight Paper & Ink.
//
//   cards    coin_packs/<pack>_card.png (768x1024): a crooked paper card, the real pack on the shop
//            counter in a candle pool, its name in brand lettering, the coin amount hand-drawn
//   lineup   coin_packs/coin_packs_lineup.png (2400x1100): the five on one counter
//   icons    coin_packs/icons/<pack>_128.png
//   founder  founder/founder_concept_{1,2}.png, founder_bundle_final.png, founder_banner.png,
//            founder_seal_512.png
//   frame    premium_frame/premium_frame.png, premium_frame_back.png, label_<type>.png,
//            premium_frame_demo.png
//
// NO PRICES are drawn anywhere (Robux prices are tunable, src/shared/Economy/CoinPacks.luau).
// Usage: node art/launch/source/monetization/monetization.mjs [cards|lineup|icons|founder|frame ...]

import { existsSync, readFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { C, candle, crescentPath, curlStroke, flame, glow } from "../lib/kit.mjs";
import { wordSvg, wordWidth } from "../lib/lettering.mjs";
import { blob, curlPoints, fmt, jitter, polyPath, smoothPath, subdivide, transform } from "../lib/shapes.mjs";
import { close, open, svgToPng, writeText } from "../lib/render.mjs";
import { digitsSvg, digitsWidth, group } from "./digits.mjs";

const here = dirname(fileURLToPath(import.meta.url));
const REPO = resolve(here, "..", "..", "..", "..");
const OUT = join(REPO, "art", "launch", "monetization");
const LAYERS = join(OUT, "_layers");
const META = existsSync(join(LAYERS, "layers.json")) ? JSON.parse(readFileSync(join(LAYERS, "layers.json"), "utf8")) : {};
const PUMPKIN = join(REPO, "art", "launch", "marketing", "source", "renders", "endcard_pumpkin.png");
const LOGO = join(REPO, "assets", "ui", "lettering", "logo_spookside.png");

// Curtain Call's own trim colour (docs/art/vampire/skins/README.md): the premium accent is a flat
// painted champagne gilt, never a metal gradient.
const GILT = "#D2B87E";
const GILT_SHADE = "#9C8A60";
const WAX = "#4E2A57";
const WAX_LIGHT = "#71457C";
const WAX_DEEP = "#2E1838";
const WOOD = "#3A2430";
const WOOD_DEEP = "#24161F";
const FELT = "#2B1A33";

const PACKS = [
	{ id: "POCKET", coins: 300, tier: 1, fill: 0.44, pool: 0.3 },
	{ id: "POUCH", coins: 650, tier: 2, fill: 0.58, pool: 0.38 },
	{ id: "STASH", coins: 1750, tier: 3, fill: 0.7, pool: 0.46 },
	{ id: "HAUL", coins: 3750, tier: 4, fill: 0.84, pool: 0.56 },
	{ id: "VAULT", coins: 8000, tier: 5, fill: 1.0, pool: 0.72 },
];

const uri = (p) => `data:image/png;base64,${readFileSync(p).toString("base64")}`;
const svgDoc = (w, h, title, body) => `<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}"><title>${title}</title>${body}</svg>`;
const rough = (pts, seed, amp = 1.4, step = 10) => jitter(subdivide(pts, step), amp, seed);
const fit = (text, cap, maxW, opts) => Math.min(cap, (cap * maxW) / wordWidth(text, cap, opts));

// A cut shape on a hard, unblurred ink plate offset down-right (Midnight Paper & Ink rule 2).
function plated(d, fill, { ink = 10, drop = [8, 11], rule = "nonzero" } = {}) {
	return (
		`<g transform="translate(${drop[0]} ${drop[1]})"><path d="${d}" fill-rule="${rule}" fill="${C.shadow}" fill-opacity="0.92" stroke="${C.shadow}" stroke-opacity="0.92" stroke-width="${ink}" stroke-linejoin="round"/></g>` +
		`<path d="${d}" fill-rule="${rule}" fill="${fill}" stroke="${C.ink}" stroke-width="${ink}" stroke-linejoin="round"/>`
	);
}

const grain = (id, op = 0.06) =>
	`<filter id="${id}" x="0" y="0" width="1" height="1"><feTurbulence type="fractalNoise" baseFrequency="0.9" numOctaves="2" seed="11"/><feColorMatrix values="0 0 0 0 0.35  0 0 0 0 0.28  0 0 0 0 0.2  0 0 0 ${op} 0"/><feComposite in2="SourceGraphic" operator="in"/></filter>`;

function paperDefs(id) {
	return `<linearGradient id="${id}" x1="0" y1="0" x2="0.35" y2="1"><stop offset="0" stop-color="${C.bone}"/><stop offset="0.6" stop-color="${C.paper}"/><stop offset="1" stop-color="${C.paperShade}"/></linearGradient>`;
}

function nightDefs(id) {
	return `<linearGradient id="${id}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#121524"/><stop offset="0.55" stop-color="${C.nightSurface}"/><stop offset="1" stop-color="#1A1528"/></linearGradient>`;
}

// A pack layer placed by its object box: bottom of the object on `floorY`, centred on `cx`, the
// object `w` px wide (capped to `maxH` tall).
function placeLayer(key, cx, floorY, w, maxH, extra = "") {
	const m = META[key];
	const box = m.square_box ?? m.box;
	const size = m.square_box ? [1024, 1024] : m.size;
	const path = m.square_box ? join(OUT, "coin_packs", `${key.slice(5)}_render.png`) : join(LAYERS, `${key}.png`);
	const ow = box[2] - box[0];
	const oh = box[3] - box[1];
	let k = w / ow;
	if (oh * k > maxH) k = maxH / oh;
	const x = cx - ((box[0] + box[2]) / 2) * k;
	const y = floorY - box[3] * k;
	return { svg: `<image href="${uri(path)}" x="${fmt(x)}" y="${fmt(y)}" width="${fmt(size[0] * k)}" height="${fmt(size[1] * k)}" ${extra}/>`, k, top: y + box[1] * k };
}

// One coin seen from the front-left: copper rim, patina face, the crescent stamp (UI V1 §6).
function coinDisc(cx, cy, rx, ry, lit = true) {
	if (!lit)
		return `<ellipse cx="${cx}" cy="${cy + ry * 0.4}" rx="${rx}" ry="${ry}" fill="${C.paperShade}" stroke="#B9A887" stroke-width="4"/>`;
	return (
		`<ellipse cx="${cx}" cy="${cy + ry * 0.55}" rx="${rx}" ry="${ry}" fill="#A8622F" stroke="${C.ink}" stroke-width="3.5"/>` +
		`<ellipse cx="${cx}" cy="${cy}" rx="${rx}" ry="${ry}" fill="${C.copper}" stroke="${C.ink}" stroke-width="3.5"/>` +
		`<ellipse cx="${cx - 1}" cy="${cy}" rx="${rx * 0.64}" ry="${ry * 0.6}" fill="#7FC0B2"/>` +
		`<path d="M${cx - rx * 0.25} ${cy - ry * 0.15} Q${cx} ${cy - ry * 0.45} ${cx + rx * 0.25} ${cy - ry * 0.1}" fill="none" stroke="#3E7A70" stroke-width="3" stroke-linecap="round"/>`
	);
}

function coinStack(cx, base, n, lit) {
	let s = "";
	for (let i = 0; i < n; i++) s += coinDisc(cx + ((i * 7) % 3) - 1, base - i * 12, 24, 9, lit);
	return s;
}

// ---------------------------------------------------------------------------------------------
// A. Coin packs

const CW = 768;
const CH = 1024;
const WIN = [[88, 92], [684, 80], [694, 640], [80, 652]];
const FLOOR = 568;

function card(p) {
	const id = p.id.toLowerCase();
	let d = `<defs>${paperDefs("pp")}${nightDefs("nw")}${grain("gr", 0.08)}
<radialGradient id="pool" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="${C.candle}" stop-opacity="${p.pool}"/><stop offset="0.5" stop-color="${C.amber}" stop-opacity="${p.pool * 0.32}"/><stop offset="1" stop-color="${C.amber}" stop-opacity="0"/></radialGradient>
<linearGradient id="felt" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#3A2444"/><stop offset="1" stop-color="${FELT}"/></linearGradient>
<clipPath id="win"><path d="${polyPath(rough(WIN, 31, 1.2, 14))}"/></clipPath></defs>`;
	const body = transform(rough([[44, 34], [726, 26], [740, 984], [34, 996]], 11 + p.tier, 1.6, 12), { rot: -1, ox: 384, oy: 512 });
	let b = d + plated(polyPath(body), "url(#pp)", { ink: 12, drop: [12, 16] });
	b += `<path d="${polyPath(body)}" filter="url(#gr)"/>`;
	// the art window: the night, a cool crescent, the shop counter in a candle pool
	const win = rough(WIN, 31, 1.2, 14);
	b += `<g clip-path="url(#win)"><rect x="60" y="60" width="660" height="620" fill="url(#nw)"/>`;
	b += glow(560, 150, 210, C.teal, "mh", 0.22);
	b += `<path d="${crescentPath(590, 150, 34, { bite: 0.84, dist: 0.5, dir: -30 })}" fill="${C.moonText}" stroke="${C.ink}" stroke-width="6" stroke-linejoin="round"/>`;
	// counter top (felt) and front (wood): the shop counter is the hero (SHOP_PRESENTATION_V2)
	b += `<path d="${polyPath(rough([[40, FLOOR - 52], [740, FLOOR - 64], [740, FLOOR + 40], [40, FLOOR + 50]], 33, 1.2, 16))}" fill="url(#felt)" stroke="${C.ink}" stroke-width="6"/>`;
	b += `<path d="${polyPath(rough([[40, FLOOR + 48], [740, FLOOR + 38], [740, 700], [40, 700]], 34, 1.2, 16))}" fill="${WOOD}" stroke="${C.ink}" stroke-width="6"/>`;
	b += `<path d="M60 ${FLOOR + 76} L720 ${FLOOR + 68}" stroke="${WOOD_DEEP}" stroke-width="5" stroke-linecap="round"/>`;
	b += `<ellipse cx="386" cy="${FLOOR - 6}" rx="${250 + p.tier * 22}" ry="${110 + p.tier * 12}" fill="url(#pool)"/>`;
	const winW = 600;
	b += placeLayer(`pack_${id}`, 386, FLOOR + 18, winW * p.fill, 470 * p.fill).svg;
	b += `</g>`;
	b += `<path d="${polyPath(win)}" fill="none" stroke="${C.ink}" stroke-width="10" stroke-linejoin="round"/>`;
	// the name on a night plaque (cut shape, ink plate)
	const plaque = rough([[96, 680], [676, 672], [690, 776], [84, 786]], 41 + p.tier, 1.3, 12);
	b += plated(polyPath(plaque), C.nightRaised, { ink: 10, drop: [7, 10] });
	const nameOpts = { seed: 200 + p.tier, tilt: 0.8, face: C.bone };
	b += wordSvg(p.id, 387, 728, fit(p.id, 76, 520, nameOpts), nameOpts);
	// the amount: the coin, the hand-drawn number, COINS
	const num = group(p.coins);
	const nc = 80;
	const nw = digitsWidth(num, nc);
	const lw = wordWidth("COINS", 40, { seed: 9 });
	const coinW = 78;
	const total = coinW + 14 + nw + 16 + lw;
	let x = 384 - total / 2;
	b += `<image href="${uri(join(LAYERS, "coin.png"))}" x="${fmt(x - 22)}" y="${fmt(852 - 60)}" width="120" height="120"/>`;
	x += coinW + 14;
	b += digitsSvg(num, x + nw / 2, 852, nc, { face: C.copper, seed: 300 + p.tier, rotate: -2 });
	x += nw + 16;
	b += wordSvg("COINS", x + lw / 2, 866, 40, { seed: 9, face: C.bone, tilt: 0.6 });
	// the ladder: five little coin stacks, this pack's step and the ones below it filled
	for (let i = 0; i < 5; i++) b += coinStack(232 + i * 76, 962, i + 1, i < p.tier);
	// the marketplace corner mark: one small Curl
	b += curlStroke(curlPoints(690, 950, 18, 1.1, { start: 180, dir: 1, inner: 0.3, seed: 5 }), 6, C.candleDeep, { small: false });
	return svgDoc(CW, CH, `${p.id} coin pack card`, b);
}

function lineup() {
	const W = 2400;
	const H = 1100;
	const raw = JSON.parse(readFileSync(join(LAYERS, "lineup_boxes.json"), "utf8"));
	// centre the row: shift the render (and everything placed by its boxes) by dx
	const dx = (W - (raw.POCKET[0] + raw.VAULT[2])) / 2;
	const boxes = Object.fromEntries(Object.entries(raw).map(([k, v]) => [k, [v[0] + dx, v[1], v[2] + dx, v[3]]]));
	let b = `<defs>${nightDefs("sky")}${paperDefs("tag")}${grain("gr", 0.05)}
<radialGradient id="pool" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="${C.candle}" stop-opacity="0.5"/><stop offset="0.5" stop-color="${C.amber}" stop-opacity="0.14"/><stop offset="1" stop-color="${C.amber}" stop-opacity="0"/></radialGradient>
<linearGradient id="felt" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#3A2444"/><stop offset="1" stop-color="${FELT}"/></linearGradient>
<radialGradient id="vig" cx="0.5" cy="0.45" r="0.75"><stop offset="0.6" stop-color="#000" stop-opacity="0"/><stop offset="1" stop-color="#07060C" stop-opacity="0.75"/></radialGradient></defs>`;
	b += `<rect width="${W}" height="${H}" fill="url(#sky)"/>`;
	b += glow(1250, 200, 380, C.teal, "mh", 0.22);
	b += `<path d="${crescentPath(1250, 190, 80, { bite: 0.84, dist: 0.5, dir: -30 })}" fill="${C.moonText}" stroke="${C.ink}" stroke-width="9" stroke-linejoin="round"/>`;
	// counter: felt top, wood front (the counter top line meets the render's floor)
	const top = 640;
	b += `<path d="${polyPath(rough([[-20, top - 120], [W + 20, top - 140], [W + 20, top + 110], [-20, top + 120]], 51, 2, 20))}" fill="url(#felt)" stroke="${C.ink}" stroke-width="8"/>`;
	b += `<path d="${polyPath(rough([[-20, top + 118], [W + 20, top + 108], [W + 20, H + 20], [-20, H + 20]], 52, 2, 20))}" fill="${WOOD}" stroke="${C.ink}" stroke-width="8"/>`;
	b += `<path d="M0 ${top + 150} L${W} ${top + 140}" stroke="${WOOD_DEEP}" stroke-width="7"/>`;
	for (const p of PACKS) {
		const bx = boxes[p.id];
		b += `<ellipse cx="${(bx[0] + bx[2]) / 2}" cy="${bx[3] - 10}" rx="${(bx[2] - bx[0]) * 0.9 + 60}" ry="${70 + p.tier * 14}" fill="url(#pool)"/>`;
	}
	b += `<image href="${uri(join(LAYERS, "lineup.png"))}" x="${fmt(dx)}" y="${top + 110 - 690}" width="2400" height="1000"/>`;
	// a paper tag hanging off the counter edge under each pack: name + amount
	for (const p of PACKS) {
		const bx = boxes[p.id];
		const cx = (bx[0] + bx[2]) / 2;
		const ty = top + 170;
		const tw = 252;
		const tag = transform(rough([[cx - tw / 2, ty], [cx + tw / 2, ty - 4], [cx + tw / 2 + 6, ty + 196], [cx - tw / 2 - 4, ty + 202]], 60 + p.tier, 1.5, 12), { rot: (p.tier % 2 ? -1 : 1) * 2.2, ox: cx, oy: ty });
		b += `<path d="M${cx} ${top + 112} L${cx} ${ty + 22}" stroke="${C.ink}" stroke-width="6"/>`;
		b += plated(polyPath(tag), "url(#tag)", { ink: 9, drop: [7, 10] });
		b += `<circle cx="${cx}" cy="${ty + 22}" r="9" fill="${C.nightLine}" stroke="${C.ink}" stroke-width="5"/>`;
		const o = { seed: 400 + p.tier, tilt: 0.7, face: C.bone };
		b += wordSvg(p.id, cx, ty + 78, fit(p.id, 50, tw - 50, o), o);
		const num = group(p.coins);
		b += digitsSvg(num, cx, ty + 150, Math.min(54, (54 * (tw - 60)) / digitsWidth(num, 54)), { face: C.copper, seed: 500 + p.tier });
	}
	const t = { seed: 77, tilt: 0.9, face: C.bone };
	b += wordSvg("COIN PACKS", 560, 150, 104, t);
	b += `<path d="M260 236 Q560 262 860 230" fill="none" stroke="${C.ink}" stroke-width="16" stroke-linecap="round"/><path d="M260 236 Q560 262 860 230" fill="none" stroke="${C.candleDeep}" stroke-width="7" stroke-linecap="round"/>`;
	b += `<rect width="${W}" height="${H}" fill="url(#vig)"/><rect width="${W}" height="${H}" filter="url(#gr)"/>`;
	return svgDoc(W, H, "SPOOKSIDE coin packs lineup", b);
}

function icon(p) {
	const id = p.id.toLowerCase();
	const S = 512;
	const tile = rough([[40, 52], [462, 34], [478, 452], [30, 470]], 70 + p.tier, 2, 14);
	let b = `<defs><linearGradient id="nw" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${C.nightRaised}"/><stop offset="1" stop-color="#3A2C4A"/></linearGradient><clipPath id="t"><path d="${smoothPath(tile, true, 0.3)}"/></clipPath>
<radialGradient id="pool" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="${C.candleBright}" stop-opacity="0.7"/><stop offset="0.5" stop-color="${C.candle}" stop-opacity="0.25"/><stop offset="1" stop-color="${C.amber}" stop-opacity="0"/></radialGradient></defs>`;
	b += plated(smoothPath(tile, true, 0.3), "url(#nw)", { ink: 22, drop: [12, 16] });
	b += `<g clip-path="url(#t)"><ellipse cx="256" cy="300" rx="300" ry="230" fill="url(#pool)"/>`;
	b += placeLayer(`pack_${id}`, 256, 462, 410, 380).svg + `</g>`;
	b += `<path d="${smoothPath(tile, true, 0.3)}" fill="none" stroke="${C.ink}" stroke-width="22" stroke-linejoin="round"/>`;
	return svgDoc(S, S, `${p.id} icon`, b);
}

// ---------------------------------------------------------------------------------------------
// B. Founder (First Night)

// The First Night lantern (COSMETIC_SYSTEM_PLAN §5 source stamp): a crooked hanging lantern, lit.
function lantern(cx, cy, s, { glass = C.candle, frame = C.ink, seed = 3, lit = true } = {}) {
	const T = (pts) => transform(pts.map(([x, y]) => [cx + x * s, cy + y * s]), { rot: 5, ox: cx, oy: cy });
	let o = "";
	const w = (v) => fmt(v * s);
	o += `<path d="${smoothPath(T([[-0.18, -0.9], [-0.2, -1.12], [0, -1.24], [0.2, -1.1], [0.16, -0.9]]), false)}" fill="none" stroke="${frame}" stroke-width="${w(0.09)}" stroke-linecap="round"/>`;
	o += `<path d="${polyPath(rough(T([[-0.42, -0.62], [-0.16, -0.92], [0.18, -0.93], [0.44, -0.6]]), seed, 0.4, 8))}" fill="${frame}" stroke="${frame}" stroke-width="${w(0.06)}" stroke-linejoin="round"/>`;
	o += `<path d="${polyPath(rough(T([[-0.38, -0.6], [0.4, -0.6], [0.34, 0.5], [-0.33, 0.54]]), seed + 1, 0.5, 8))}" fill="${glass}" stroke="${frame}" stroke-width="${w(0.09)}" stroke-linejoin="round"/>`;
	o += `<path d="${polyPath(T([[-0.2, -0.5], [0.2, -0.5], [0.17, 0.42], [-0.17, 0.44]]))}" fill="${C.candleBright}" opacity="0.55"/>`;
	o += `<path d="${polyPath(T([[0.02, -0.6], [0.02, 0.52]]), false)}" stroke="${frame}" stroke-width="${w(0.06)}"/>`;
	if (lit) {
		const [fx, fy] = T([[0.0, -0.02]])[0];
		o += `<path d="${smoothPath(blob(fx, fy, 0.13 * s, 0.24 * s, { seed, wob: 0.05, lean: 8 }))}" fill="${C.pumpkin}" stroke="${frame}" stroke-width="${w(0.045)}"/>`;
	}
	o += `<path d="${polyPath(rough(T([[-0.46, 0.5], [0.46, 0.46], [0.4, 0.68], [-0.4, 0.7]]), seed + 2, 0.4, 8))}" fill="${frame}" stroke="${frame}" stroke-width="${w(0.06)}" stroke-linejoin="round"/>`;
	return o;
}

// The founder seal: a plum wax blob with a pressed ring, the crescent moon and the lantern.
function seal(cx, cy, r, { seed = 7, ribbons = false } = {}) {
	let s = "";
	if (ribbons) {
		for (const [dx, rot, col] of [[-0.34, 14, WAX_DEEP], [0.3, -10, "#3A2147"]]) {
			const tail = transform(rough([[cx + dx * r - 0.16 * r, cy + 0.2 * r], [cx + dx * r + 0.16 * r, cy + 0.2 * r], [cx + dx * r + 0.2 * r, cy + 1.55 * r], [cx + dx * r, cy + 1.35 * r], [cx + dx * r - 0.2 * r, cy + 1.58 * r]], seed + 3, 1.2, 10), { rot, ox: cx, oy: cy });
			s += plated(polyPath(tail), col, { ink: Math.max(5, r * 0.05), drop: [r * 0.04, r * 0.06] });
		}
	}
	const outer = blob(cx, cy, r, r * 0.97, { seed, wob: 0.07, n: 64 });
	s += `<g transform="translate(${fmt(r * 0.05)} ${fmt(r * 0.07)})"><path d="${smoothPath(outer)}" fill="${C.shadow}" opacity="0.9"/></g>`;
	s += `<path d="${smoothPath(outer)}" fill="${WAX}" stroke="${C.ink}" stroke-width="${fmt(r * 0.06)}" stroke-linejoin="round"/>`;
	// a drip and the pooled wax edge
	s += `<path d="${smoothPath(blob(cx + r * 0.66, cy + r * 0.74, r * 0.1, r * 0.14, { seed: seed + 4, wob: 0.1 }))}" fill="${WAX}" stroke="${C.ink}" stroke-width="${fmt(r * 0.045)}"/>`;
	s += `<path d="${smoothPath(blob(cx - r * 0.12, cy - r * 0.1, r * 0.8, r * 0.76, { seed: seed + 1, wob: 0.04 }))}" fill="${WAX_LIGHT}" opacity="0.35"/>`;
	// pressed ring
	s += `<path d="${smoothPath(blob(cx, cy, r * 0.74, r * 0.72, { seed: seed + 2, wob: 0.025 }))}" fill="${WAX_DEEP}" stroke="${WAX_LIGHT}" stroke-width="${fmt(r * 0.035)}"/>`;
	// tick marks round the ring (a hand-pressed die, irregular)
	for (let i = 0; i < 14; i++) {
		const a = (i / 14) * Math.PI * 2 + 0.2;
		const r1 = r * 0.8;
		const r2 = r * 0.88;
		s += `<path d="M${fmt(cx + Math.cos(a) * r1)} ${fmt(cy + Math.sin(a) * r1)} L${fmt(cx + Math.cos(a) * r2)} ${fmt(cy + Math.sin(a) * r2)}" stroke="${WAX_LIGHT}" stroke-width="${fmt(r * 0.035)}" stroke-linecap="round"/>`;
	}
	s += `<path d="${crescentPath(cx - r * 0.22, cy - r * 0.12, r * 0.44, { bite: 0.86, dist: 0.5, dir: -40 })}" fill="${WAX_LIGHT}" stroke="${WAX_DEEP}" stroke-width="${fmt(r * 0.03)}"/>`;
	s += glow(cx + r * 0.16, cy + r * 0.06, r * 0.5, C.candle, `sg${seed}`, 0.35);
	s += lantern(cx + r * 0.16, cy + r * 0.12, r * 0.54, { glass: C.candle, frame: C.ink, seed: seed + 5 });
	return s;
}

// A doorway crest (the crooked arch, apex left of centre) with a candle inside.
function candleCrest(cx, cy, s, { seed = 9 } = {}) {
	const P = (pts) => pts.map(([x, y]) => [cx + x * s, cy + y * s]);
	const arch = smoothPath(rough(P([[-0.5, 0.55], [-0.52, -0.1], [-0.4, -0.45], [-0.12, -0.62], [0.2, -0.5], [0.46, -0.16], [0.5, 0.55]]), seed, 0.6, 10), true, 0.7);
	let o = plated(arch, C.nightRaised, { ink: s * 0.06, drop: [s * 0.03, s * 0.045] });
	o += `<path d="${smoothPath(rough(P([[-0.4, 0.46], [-0.42, -0.06], [-0.32, -0.36], [-0.1, -0.5], [0.16, -0.4], [0.36, -0.12], [0.4, 0.46]]), seed + 1, 0.5, 10), true, 0.7)}" fill="none" stroke="${GILT}" stroke-width="${fmt(s * 0.03)}"/>`;
	o += glow(cx, cy - s * 0.05, s * 0.5, C.candle, `cg${seed}`, 0.45);
	o += candle(cx, cy + s * 0.42, s * 0.2, s * 0.5, { lean: -5, seed, flameH: s * 0.3 });
	return o;
}

function nightBg(W, H, id) {
	return (
		`<defs><linearGradient id="${id}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#0F0B1A"/><stop offset="0.5" stop-color="#22183A"/><stop offset="1" stop-color="#14202E"/></linearGradient>` +
		`<radialGradient id="${id}v" cx="0.5" cy="0.5" r="0.72"><stop offset="0.6" stop-color="#000" stop-opacity="0"/><stop offset="1" stop-color="#07060C" stop-opacity="0.8"/></radialGradient></defs>` +
		`<rect width="${W}" height="${H}" fill="url(#${id})"/>`
	);
}

function moonDisc(cx, cy, r, seed = 70) {
	let s = glow(cx, cy, r * 1.9, C.teal, `mh${seed}`, 0.35);
	s += `<path d="${smoothPath(blob(cx, cy, r, r * 0.97, { seed, wob: 0.018, lean: -6 }))}" fill="#D8DCE8" stroke="${C.ink}" stroke-width="${fmt(r * 0.035)}"/>`;
	s += `<path d="${smoothPath(blob(cx + r * 0.22, cy + r * 0.16, r * 0.74, r * 0.7, { seed: seed + 1, wob: 0.05 }))}" fill="${C.silver}" opacity="0.55"/>`;
	for (const [dx, dy, k] of [[-0.42, -0.2, 0.12], [0.18, -0.38, 0.08], [-0.2, 0.42, 0.1], [0.4, 0.3, 0.13]])
		s += `<ellipse cx="${cx + dx * r}" cy="${cy + dy * r}" rx="${k * r}" ry="${k * r * 0.85}" fill="#B6BCCE" opacity="0.7"/>`;
	return s;
}

// The real Hero Pumpkin v2 render (Hot Lit Fuse), feathered so its shadow-catcher veil vanishes.
function pumpkinImg(x, y, size, id) {
	return (
		`<defs><radialGradient id="${id}g" cx="0.5" cy="0.55" r="0.5"><stop offset="0.62" stop-color="#fff"/><stop offset="1" stop-color="#000"/></radialGradient><mask id="${id}"><rect x="${x}" y="${y}" width="${size}" height="${size}" fill="url(#${id}g)"/></mask></defs>` +
		`<ellipse cx="${x + size / 2}" cy="${y + size * 0.62}" rx="${size * 0.55}" ry="${size * 0.4}" fill="url(#amb)"/>` +
		`<image href="${uri(PUMPKIN)}" x="${x}" y="${y}" width="${size}" height="${size}" mask="url(#${id})"/>`
	);
}
const AMB = `<defs><radialGradient id="amb"><stop offset="0" stop-color="${C.amber}" stop-opacity="0.5"/><stop offset="0.45" stop-color="${C.pumpkin}" stop-opacity="0.16"/><stop offset="1" stop-color="${C.pumpkin}" stop-opacity="0"/></radialGradient></defs>`;

// A paper certificate: deckled edges, a hand-ruled double border, two corner Curls.
function certificate(x, y, w, h, rot, seed, { title = true } = {}) {
	const cx = x + w / 2;
	const cy = y + h / 2;
	const T = (pts) => transform(pts, { rot, ox: cx, oy: cy });
	const edge = T(rough([[x, y + 8], [x + w * 0.5, y - 4], [x + w, y + 6], [x + w + 4, y + h * 0.5], [x + w - 6, y + h], [x + w * 0.5, y + h + 6], [x + 4, y + h - 2], [x - 6, y + h * 0.5]], seed, 3.2, 9));
	let s = `<defs>${paperDefs(`cp${seed}`)}${grain(`cg${seed}`, 0.09)}</defs>`;
	s += plated(polyPath(edge), `url(#cp${seed})`, { ink: 10, drop: [12, 16] });
	s += `<path d="${polyPath(edge)}" filter="url(#cg${seed})"/>`;
	const inset = (k) => T(rough([[x + k, y + k], [x + w - k, y + k + 2], [x + w - k - 2, y + h - k], [x + k + 2, y + h - k]], seed + k, 1.1, 14));
	s += `<path d="${polyPath(inset(30))}" fill="none" stroke="${C.plumHaze}" stroke-width="6" stroke-linejoin="round"/>`;
	s += `<path d="${polyPath(inset(44))}" fill="none" stroke="${C.plumHaze}" stroke-width="2.5" stroke-linejoin="round" opacity="0.8"/>`;
	for (const [px, py, st, dir] of [[x + 62, y + 62, 0, 1], [x + w - 62, y + h - 62, 180, 1]]) {
		const [q] = T([[px, py]]);
		s += curlStroke(curlPoints(q[0], q[1], 16, 1.1, { start: st, dir, inner: 0.3, seed: seed + px }), 5, C.candleDeep, { ink: false });
	}
	// ruled lines where the player's name and the title would be printed (no fake text)
	if (title) {
		for (const [k, yy, ww] of [[0, 0.7, 0.56], [1, 0.79, 0.4]]) {
			const ln = T([[cx - (w * ww) / 2, y + h * yy], [cx + (w * ww) / 2, y + h * yy - 3]]);
			s += `<path d="${polyPath(jitter(subdivide(ln, 20, false), 1, seed + k), false)}" fill="none" stroke="${C.plumHaze}" stroke-width="${k ? 3 : 4}" stroke-linecap="round" opacity="0.7"/>`;
		}
	}
	return s;
}

function founderConcept1() {
	// THE CERTIFICATE: a paper certificate on the night, the candle crest at its head, the seal
	// with ribbons in its corner, the moon behind and the Hero Pumpkin at its foot.
	const S = 1024;
	let b = AMB + nightBg(S, S, "bg");
	b += moonDisc(820, 210, 150);
	b += certificate(150, 120, 700, 790, -3, 21);
	b += candleCrest(486, 250, 220, { seed: 9 });
	const t = { seed: 610, tilt: 0.8, face: C.candle };
	b += wordSvg("FIRST NIGHT", 498, 470, fit("FIRST NIGHT", 96, 560, t), { ...t, rotate: -3 });
	const f = { seed: 611, tilt: 0.6, face: C.bone };
	b += wordSvg("FOUNDER", 500, 580, 64, { ...f, rotate: -3 });
	b += pumpkinImg(-40, 610, 440, "pk1");
	b += seal(760, 790, 118, { seed: 7, ribbons: true });
	b += `<rect width="${S}" height="${S}" fill="url(#bgv)"/>`;
	return svgDoc(S, S, "Founder concept 1: the certificate", b);
}

function founderConcept2() {
	// THE LANTERN CREST: one emblem. A doorway arch holds the moon; the First Night lantern hangs
	// from a Curl bracket in front of it, the pumpkin sits lit on the sill; the seal is pinned on.
	const S = 1024;
	let b = AMB + nightBg(S, S, "bg");
	const P = (pts) => pts;
	const arch = smoothPath(rough(P([[190, 900], [180, 420], [250, 210], [440, 96], [640, 170], [820, 380], [840, 900]]), 15, 2, 14), true, 0.7);
	b += `<defs><clipPath id="ac"><path d="${arch}"/></clipPath>${nightDefs("an")}</defs>`;
	b += plated(arch, "url(#an)", { ink: 16, drop: [14, 18] });
	b += `<g clip-path="url(#ac)">${moonDisc(500, 400, 230, 80)}</g>`;
	b += `<path d="${smoothPath(rough(P([[222, 880], [214, 430], [276, 240], [444, 136], [626, 204], [790, 396], [808, 880]]), 16, 1.6, 14), true, 0.7)}" fill="none" stroke="${GILT}" stroke-width="10"/>`;
	// bracket with the Curl, the lantern hanging
	b += curlStroke([[208, 300], [300, 296], [380, 300], ...curlPoints(420, 270, 30, 1.1, { start: 90, dir: -1, inner: 1, seed: 4 })], 14, C.ink, { ink: false });
	b += `<path d="M330 300 L330 360" stroke="${C.ink}" stroke-width="8"/>`;
	b += glow(334, 500, 220, C.candle, "lg", 0.5);
	b += lantern(334, 500, 120, { seed: 6 });
	b += pumpkinImg(390, 470, 470, "pk2");
	// sill + ribbon
	b += plated(polyPath(rough([[150, 860], [880, 846], [892, 928], [140, 940]], 18, 1.6, 14)), C.nightRaised, { ink: 12 });
	const t = { seed: 620, tilt: 0.8, face: C.candle };
	b += wordSvg("FIRST NIGHT", 516, 893, fit("FIRST NIGHT", 70, 600, t), t);
	b += seal(800, 200, 96, { seed: 12, ribbons: true });
	b += `<rect width="${S}" height="${S}" fill="url(#bgv)"/>`;
	return svgDoc(S, S, "Founder concept 2: the lantern crest", b);
}

// The final founder scene, in a 1024 square space, shared by the square piece and the banner.
// From concept 2 it keeps the doorway crest (moon, the First Night lantern on a Curl bracket, the
// pumpkin lit on the sill, candles either side); from concept 1 the paper certificate with the
// wax seal, tucked in front. Depicts only what the founder reward really is: a stamp + a title.
function founderScene() {
	let b = "";
	const arch = smoothPath(rough([[300, 880], [292, 430], [350, 230], [500, 104], [690, 170], [866, 380], [884, 880]], 15, 2, 14), true, 0.7);
	b += `<defs><clipPath id="ac"><path d="${arch}"/></clipPath>${nightDefs("an")}</defs>`;
	b += plated(arch, "url(#an)", { ink: 16, drop: [14, 18] });
	b += `<g clip-path="url(#ac)">${moonDisc(600, 380, 210, 80)}</g>`;
	b += `<path d="${smoothPath(rough([[330, 870], [322, 434], [376, 254], [504, 140], [674, 198], [834, 394], [852, 870]], 16, 1.6, 14), true, 0.7)}" fill="none" stroke="${GILT}" stroke-width="10"/>`;
	// bracket + the First Night lantern
	b += curlStroke([[300, 300], [380, 296], [452, 300], ...curlPoints(492, 270, 30, 1.1, { start: 90, dir: -1, inner: 1, seed: 4 })], 14, C.ink, { ink: false });
	b += `<path d="M410 300 L410 356" stroke="${C.ink}" stroke-width="8"/>`;
	b += glow(414, 490, 220, C.candle, "lg", 0.5);
	b += lantern(414, 494, 116, { seed: 6 });
	b += pumpkinImg(480, 440, 470, "pk2");
	// the crest's candles, either side of the sill
	for (const [x, lean, seed] of [[262, -6, 31], [920, 6, 32]]) {
		b += glow(x, 740, 120, C.candle, `fc${seed}`, 0.4);
		b += candle(x, 862, 48, 136, { lean, seed, flameH: 66 });
	}
	b += plated(polyPath(rough([[200, 856], [960, 842], [972, 930], [190, 944]], 18, 1.6, 14)), C.nightRaised, { ink: 12 });
	b += `<path d="M232 872 L940 860" stroke="${GILT}" stroke-width="5" stroke-linecap="round"/>`;
	const t = { seed: 620, tilt: 0.8, face: C.candle };
	b += wordSvg("FIRST NIGHT", 690, 898, fit("FIRST NIGHT", 66, 440, t), t);
	// the certificate in front, lower left: FOUNDER, ruled lines, the seal on its corner
	b += certificate(60, 500, 360, 400, -7, 23, { title: false });
	b += wordSvg("FOUNDER", 244, 620, 46, { seed: 631, tilt: 0.6, face: C.plumHaze, shadowOpacity: 0, rotate: -7 });
	for (const [k, yy, ww] of [[0, 700, 220], [1, 748, 150]]) {
		const ln = transform([[250 - ww / 2, yy], [250 + ww / 2, yy - 2]], { rot: -7, ox: 250, oy: 725 });
		b += `<path d="${polyPath(jitter(subdivide(ln, 20, false), 1, 9 + k), false)}" fill="none" stroke="${C.plumHaze}" stroke-width="${k ? 3 : 4}" stroke-linecap="round" opacity="0.7"/>`;
	}
	b += seal(150, 836, 92, { seed: 7, ribbons: true });
	return b;
}

function founderFinal() {
	const S = 1024;
	let b = AMB + nightBg(S, S, "bg");
	b += founderScene();
	b += `<rect width="${S}" height="${S}" fill="url(#bgv)"/>`;
	return svgDoc(S, S, "First Night founder bundle", b);
}

// 16:9 store banner: the logo and the name on the left, the founder scene on the right.
function founderBanner() {
	const W = 1920;
	const H = 1080;
	let b = AMB + nightBg(W, H, "bg");
	b += rooftops(W, H, 930);
	b += `<g transform="translate(860 40) scale(1.0)">${founderScene()}</g>`;
	b += `<image href="${uri(LOGO)}" x="120" y="190" width="620" height="${(620 * 195) / 972}"/>`;
	const t = { seed: 650, tilt: 0.9, face: C.candle };
	b += wordSvg("FIRST NIGHT", 440, 520, fit("FIRST NIGHT", 130, 680, t), { ...t, rotate: -3 });
	b += wordSvg("FOUNDER", 430, 668, 90, { seed: 651, tilt: 0.7, face: C.bone, rotate: -3 });
	b += `<path d="M190 760 Q430 784 690 752" fill="none" stroke="${C.ink}" stroke-width="16" stroke-linecap="round"/><path d="M190 760 Q430 784 690 752" fill="none" stroke="${GILT}" stroke-width="7" stroke-linecap="round"/>`;
	b += `<rect width="${W}" height="${H}" fill="url(#bgv)"/>`;
	return svgDoc(W, H, "First Night founder banner", b);
}

function rooftops(W, H, base) {
	const pts = [[-30, H + 30], [-30, base]];
	for (const [x, w, peak, chim, lean] of [[-20, 300, base - 160, 1, -4], [300, 240, base - 120, 0, 3], [1500, 260, base - 150, 1, 4], [1720, 240, base - 110, 0, -3]]) {
		const eave = peak + w * 0.45;
		pts.push([x, base], [x + lean, eave], [x + w * 0.5 + lean * 3, peak]);
		if (chim) pts.push([x + w * 0.72 + lean, peak + w * 0.2], [x + w * 0.72 + lean * 2, peak - w * 0.05], [x + w * 0.84 + lean * 2, peak - w * 0.04], [x + w * 0.84 + lean, peak + w * 0.28]);
		pts.push([x + w + lean, eave], [x + w, base]);
	}
	pts.push([W + 30, base], [W + 30, H + 30]);
	let s = `<path d="${polyPath(jitter(subdivide(pts, 16), 2.2, 41))}" fill="#151225" stroke="${C.ink}" stroke-width="6" stroke-linejoin="round"/>`;
	for (const [x, y] of [[90, base - 60], [1600, base - 70], [1790, base - 40]]) {
		s += glow(x + 11, y + 15, 50, C.candle, `wg${x}`, 0.4);
		s += `<rect x="${x}" y="${y}" width="22" height="30" rx="10" fill="${C.candle}" stroke="${C.ink}" stroke-width="4"/>`;
	}
	return s;
}

function sealMark() {
	const S = 512;
	return svgDoc(S, S, "First Night founder seal", seal(250, 246, 200, { seed: 7 }));
}

// ---------------------------------------------------------------------------------------------
// C. Premium cosmetic frame (1024x1280). Everything is measured from these numbers (README spec).

const FW = 1024;
const FH = 1280;
export const SPEC = {
	window: { x: 168, y: 150, w: 688, h: 942 }, // bounding box of the arch opening
	apexX: 430, // the doorway apex sits left of centre (UI V1 signature)
	springY: 470, // where the arch meets the straight sides
	feet: { x: 512, y: 1046 }, // the render's feet (ground contact) go here
	safe: { x: 206, y: 250, w: 612, h: 796 }, // keep the figure inside (the head may rise to y 250 only near x 430)
	label: { cx: 512, cy: 1176, w: 900, h: 200 }, // the label ribbon is placed over the frame foot
};

function archPts(l, r, top, spring, bottom, apexX, seed, amp = 1.3) {
	// crooked doorway: the apex sits left of centre and peaks a little, the right shoulder is
	// lower and longer than the left (UI V1's doorway card), the right jamb leans in a hair
	const sl = spring;
	const sr = spring + 70;
	const pts = [
		[l, bottom],
		[l, sl],
		[l + (apexX - l) * 0.16, sl - (sl - top) * 0.56],
		[l + (apexX - l) * 0.58, top + (sl - top) * 0.13],
		[apexX, top],
		[apexX + (r - apexX) * 0.42, top + (sr - top) * 0.2],
		[r - (r - apexX) * 0.12, sr - (sr - top) * 0.42],
		[r - 6, sr],
		[r, bottom],
	];
	// straight sides densely sampled so the spline keeps them straight
	const dense = [];
	for (let i = 0; i < pts.length; i++) {
		const a = pts[i];
		const b = pts[(i + 1) % pts.length];
		dense.push(a);
		if (i === 0 || i === 7 || i === 8) {
			const n = Math.round(Math.hypot(b[0] - a[0], b[1] - a[1]) / 60);
			for (let k = 1; k < n; k++) dense.push([a[0] + ((b[0] - a[0]) * k) / n, a[1] + ((b[1] - a[1]) * k) / n]);
		}
	}
	return jitter(dense, amp, seed);
}

const WIN_D = smoothPath(archPts(168, 856, 150, 470, 1092, 430, 3), true, 0.85);
const OUTER_D = smoothPath(archPts(70, 954, 40, 430, 1212, 424, 4, 2), true, 0.85);
const BEAD_D = smoothPath(archPts(140, 884, 112, 458, 1120, 428, 5), true, 0.85);
const BACK_D = smoothPath(archPts(150, 874, 124, 462, 1110, 430, 6), true, 0.85);

function frameSvg() {
	let b = `<defs><linearGradient id="fr" x1="0" y1="0" x2="1" y2="0.3"><stop offset="0" stop-color="${C.nightRaised}"/><stop offset="0.7" stop-color="${C.nightSurface}"/><stop offset="1" stop-color="#171A2A"/></linearGradient>${grain("fg", 0.06)}</defs>`;
	const ring = `${OUTER_D} ${WIN_D}`;
	b += plated(ring, "url(#fr)", { ink: 14, drop: [14, 18], rule: "evenodd" });
	b += `<path d="${ring}" fill-rule="evenodd" filter="url(#fg)"/>`;
	// a painted shade on the right jamb, and the gilt bead line (flat paint, two values)
	b += `<path d="${BEAD_D}" fill="none" stroke="${C.ink}" stroke-width="16"/><path d="${BEAD_D}" fill="none" stroke="${GILT}" stroke-width="8"/>`;
	b += `<path d="${smoothPath(archPts(100, 924, 66, 440, 1186, 426, 7), true, 0.85)}" fill="none" stroke="${GILT_SHADE}" stroke-width="4" opacity="0.8"/>`;
	b += `<path d="${WIN_D}" fill="none" stroke="${C.ink}" stroke-width="14"/>`;
	// foot of the frame: a heavier sill the label ribbon sits over
	const sill = rough([[54, 1108], [970, 1096], [984, 1230], [44, 1244]], 9, 1.8, 16);
	b += plated(polyPath(sill), C.nightRaised, { ink: 14, drop: [12, 16] });
	b += `<path d="M84 1132 L944 1122" stroke="${GILT}" stroke-width="6" stroke-linecap="round"/>`;
	// apex: a keystone plate with the crescent, one Curl finial above it (the only Curl on the frame)
	b += curlStroke([[424, 40], [420, 14], ...curlPoints(444, 6, 16, 1.0, { start: 180, dir: 1, inner: 1, seed: 3 })], 9, GILT);
	const key = rough([[376, 36], [470, 26], [480, 118], [430, 150], [372, 124]], 13, 1.2, 10);
	b += plated(polyPath(key), C.nightRaised, { ink: 10, drop: [6, 8] });
	b += `<path d="${polyPath(transform(key, { sx: 0.78, sy: 0.78, ox: 426, oy: 84 }))}" fill="none" stroke="${GILT}" stroke-width="5" stroke-linejoin="round"/>`;
	b += `<path d="${crescentPath(424, 82, 28, { bite: 0.84, dist: 0.5, dir: -30 })}" fill="${C.bone}" stroke="${C.ink}" stroke-width="7" stroke-linejoin="round"/>`;
	// gilt studs where the arch springs (painted, flat: no shine)
	for (const [x, y] of [[104, 432], [920, 500]]) b += `<circle cx="${x}" cy="${y}" r="15" fill="${GILT}" stroke="${C.ink}" stroke-width="7"/><circle cx="${x + 3}" cy="${y + 3}" r="6" fill="${GILT_SHADE}"/>`;
	// two candles on gilt brackets, outside the window
	for (const [x, lean, seed] of [[100, -5, 11], [926, 6, 12]]) {
		b += plated(polyPath(rough([[x - 52, 1000], [x + 52, 992], [x + 40, 1028], [x - 40, 1034]], seed, 0.8, 8)), GILT, { ink: 9, drop: [5, 7] });
		b += `<path d="M${x - 30} 1030 Q${x} 1074 ${x + 4} 1092" fill="none" stroke="${C.ink}" stroke-width="9" stroke-linecap="round"/>`;
		b += glow(x + (x < 512 ? 14 : -14), 930, 72, C.candle, `cgl${seed}`, 0.3); // small: it must not reach the canvas edge
		b += candle(x, 998, 50, 130, { lean, seed, flameH: 64 });
	}
	return svgDoc(FW, FH, "Premium frame", b);
}

function backSvg() {
	let b = `<defs><clipPath id="bw"><path d="${BACK_D}"/></clipPath>
<linearGradient id="bk" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#101626"/><stop offset="0.55" stop-color="#1D2440"/><stop offset="1" stop-color="#2A1C38"/></linearGradient>
<radialGradient id="stage" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="${C.candle}" stop-opacity="0.55"/><stop offset="0.5" stop-color="${C.amber}" stop-opacity="0.16"/><stop offset="1" stop-color="${C.amber}" stop-opacity="0"/></radialGradient>
<linearGradient id="drape" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#16303C"/><stop offset="0.5" stop-color="#1F4250"/><stop offset="1" stop-color="#132634"/></linearGradient></defs>`;
	b += `<g clip-path="url(#bw)"><rect width="${FW}" height="${FH}" fill="url(#bk)"/>`;
	b += `<g opacity="0.62">${moonDisc(430, 330, 150, 90)}</g>`;
	// stage floor
	b += `<path d="${polyPath(rough([[100, 990], [940, 978], [940, 1200], [100, 1200]], 21, 1.5, 20))}" fill="#241A30" stroke="${C.ink}" stroke-width="6"/>`;
	for (let i = 0; i < 4; i++) b += `<path d="M100 ${1018 + i * 26} L940 ${1008 + i * 26}" stroke="#1A1324" stroke-width="4"/>`;
	b += `<ellipse cx="512" cy="1046" rx="300" ry="80" fill="url(#stage)"/>`;
	// the drapes: gathered theatre curtains each side (a generic premium stage, not one skin's)
	for (const side of [-1, 1]) {
		const x0 = side < 0 ? 120 : 904;
		const x1 = side < 0 ? 300 : 724;
		const pts = [[x0, 100], [x1, 100], [x1 - side * 30, 360], [x1 + side * 10, 620], [x1 - side * 20, 860], [x1 + side * 26, 1100], [x0, 1100]];
		b += `<path d="${smoothPath(rough(pts, 30 + side, 2, 30), true, 0.6)}" fill="url(#drape)" stroke="${C.ink}" stroke-width="8"/>`;
		for (let k = 1; k < 4; k++) {
			const fx = x0 + ((x1 - x0) * k) / 4;
			b += `<path d="M${fx} 120 Q${fx + side * 18} 600 ${fx - side * 6} 1090" fill="none" stroke="#0E1E28" stroke-width="5" opacity="0.8"/>`;
		}
		// tie-back rope with a candle-deep tassel
		b += `<path d="M${x0} 700 Q${(x0 + x1) / 2} 730 ${x1 - side * 4} 690" fill="none" stroke="${C.ink}" stroke-width="14" stroke-linecap="round"/><path d="M${x0} 700 Q${(x0 + x1) / 2} 730 ${x1 - side * 4} 690" fill="none" stroke="${GILT_SHADE}" stroke-width="7" stroke-linecap="round"/>`;
	}
	// valance across the top
	b += `<path d="${smoothPath(rough([[100, 100], [940, 100], [940, 200], [800, 236], [660, 206], [512, 240], [360, 206], [220, 236], [100, 200]], 40, 2, 24), true, 0.7)}" fill="#1A3644" stroke="${C.ink}" stroke-width="8"/>`;
	b += `</g>`;
	return svgDoc(FW, FH, "Premium frame backing plate", b);
}

const LABELS = {
	premium_skin: "PREMIUM SKIN",
	premium_emote: "PREMIUM EMOTE",
	ready_animation: "READY ANIMATION",
	result_pose: "RESULT POSE",
	theme_bundle: "THEME BUNDLE",
};

// A label ribbon (900x200): a crooked night band with folded tails and a gilt edge, bone lettering.
export function ribbonSvg(text, seed = 1) {
	const W = 900;
	const H = 200;
	let b = "";
	for (const side of [-1, 1]) {
		const x0 = side < 0 ? 20 : 880;
		const x1 = side < 0 ? 150 : 750;
		const tail = rough([[x1, 70], [x0, 78], [x0 + side * -40, 118], [x0, 160], [x1, 152]], seed + side, 1.2, 10);
		b += plated(polyPath(tail), "#151A2C", { ink: 10, drop: [6, 8] });
	}
	const band = rough([[100, 40], [450, 26], [800, 40], [810, 150], [450, 136], [92, 152]], seed + 3, 1.4, 12);
	b += plated(smoothPath(band, true, 0.25), C.nightRaised, { ink: 12, drop: [8, 10] });
	b += `<path d="${smoothPath(rough([[112, 56], [450, 43], [790, 56]], seed + 4, 0.8, 20), false)}" fill="none" stroke="${GILT}" stroke-width="5" stroke-linecap="round"/>`;
	b += `<path d="${smoothPath(rough([[112, 136], [450, 122], [792, 136]], seed + 5, 0.8, 20), false)}" fill="none" stroke="${GILT}" stroke-width="5" stroke-linecap="round"/>`;
	const o = { seed: 700 + seed, tilt: 0.6, face: C.bone };
	b += wordSvg(text, 452, 90, fit(text, 62, 600, o), o);
	return svgDoc(W, H, `Label: ${text}`, b);
}

function demoSvg() {
	const key = "vampire_topkeepers_18";
	const m = META[key];
	const [x0, y0, x1, y1] = m.box;
	const ow = x1 - x0;
	const oh = y1 - y0;
	const k = Math.min(SPEC.safe.w / ow, SPEC.safe.h / oh);
	const x = SPEC.feet.x - ((x0 + x1) / 2) * k;
	const y = SPEC.feet.y - y1 * k;
	const embed = (svg, X, Y, w, h) => svg.replace(/^<svg[^>]*>/, `<svg xmlns="http://www.w3.org/2000/svg" x="${X}" y="${Y}" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}">`);
	let b = embed(backSvg(), 0, 0, FW, FH);
	b += `<defs><clipPath id="dw"><path d="${BACK_D}"/></clipPath></defs>`;
	b += `<g clip-path="url(#dw)"><image href="${uri(join(LAYERS, key + ".png"))}" x="${fmt(x)}" y="${fmt(y)}" width="${fmt(m.size[0] * k)}" height="${fmt(m.size[1] * k)}"/></g>`;
	b += embed(frameSvg(), 0, 0, FW, FH);
	const L = SPEC.label;
	b += embed(ribbonSvg(LABELS.premium_skin, 1), L.cx - L.w / 2, L.cy - L.h / 2, L.w, L.h);
	// the item's name on a paper tag pinned to the frame's right shoulder
	const tag = rough([[640, 186], [900, 172], [912, 262], [652, 276]], 81, 1.4, 12);
	b += `<defs>${paperDefs("tg")}</defs><path d="M760 120 L776 182" stroke="${C.ink}" stroke-width="6"/>`;
	b += plated(polyPath(transform(tag, { rot: 4, ox: 776, oy: 224 })), "url(#tg)", { ink: 9, drop: [6, 9] });
	b += `<circle cx="776" cy="190" r="8" fill="${C.nightLine}" stroke="${C.ink}" stroke-width="4"/>`;
	const o = { seed: 801, tilt: 0.6, face: C.bone };
	b += wordSvg("CURTAIN CALL", 778, 230, fit("CURTAIN CALL", 46, 220, o), { ...o, rotate: 4 });
	return svgDoc(FW, FH, "Premium frame demo: Curtain Call", b);
}

// ---------------------------------------------------------------------------------------------

const want = new Set(process.argv.slice(2).filter((a) => !a.startsWith("--")));
const all = want.size === 0;
await open();
if (all || want.has("cards"))
	for (const p of PACKS) {
		const svg = card(p);
		await svgToPng(svg, CW, CH, join(OUT, "coin_packs", `${p.id.toLowerCase()}_card.png`));
	}
if (all || want.has("lineup")) await svgToPng(lineup(), 2400, 1100, join(OUT, "coin_packs", "coin_packs_lineup.png"));
if (all || want.has("icons"))
	for (const p of PACKS) await svgToPng(icon(p), 128, 128, join(OUT, "coin_packs", "icons", `${p.id.toLowerCase()}_128.png`));
if (all || want.has("founder")) {
	await svgToPng(founderConcept1(), 1024, 1024, join(OUT, "founder", "founder_concept_1.png"));
	await svgToPng(founderConcept2(), 1024, 1024, join(OUT, "founder", "founder_concept_2.png"));
	await svgToPng(founderFinal(), 1024, 1024, join(OUT, "founder", "founder_bundle_final.png"));
	await svgToPng(founderBanner(), 1920, 1080, join(OUT, "founder", "founder_banner.png"));
	await svgToPng(sealMark(), 512, 512, join(OUT, "founder", "founder_seal_512.png"));
	writeText(join(OUT, "founder", "source", "founder_seal.svg"), sealMark() + "\n");
}
if (all || want.has("frame")) {
	const P = join(OUT, "premium_frame");
	const f = frameSvg();
	await svgToPng(f, FW, FH, join(P, "premium_frame.png"));
	await svgToPng(backSvg(), FW, FH, join(P, "premium_frame_back.png"));
	writeText(join(P, "source", "premium_frame.svg"), f + "\n");
	writeText(join(P, "source", "premium_frame_back.svg"), backSvg() + "\n");
	for (const [k, t] of Object.entries(LABELS)) {
		const r = ribbonSvg(t, Object.keys(LABELS).indexOf(k) + 1);
		await svgToPng(r, 900, 200, join(P, `label_${k}.png`));
		writeText(join(P, "source", `label_${k}.svg`), r + "\n");
	}
	if (existsSync(join(LAYERS, "vampire_topkeepers_18.png"))) await svgToPng(demoSvg(), FW, FH, join(P, "premium_frame_demo.png"));
}
await close();
console.log("monetization art done", [...(all ? ["all"] : want)].join(" "));
