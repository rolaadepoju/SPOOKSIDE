// TikTok Ad #1 cover and end card (1080x1920), composited around the 3D figure layers that
// art/launch/source/blender/render_marketing.py renders from the game's real assets.
//
//   tiktok_cover    WHO ARE YOU PICKING?  The Hero Pumpkin lit amber up front, the Werewolf,
//                   Witch, Ghost and Vampire crowding in behind it, the moon and the Crooked
//                   Suburb rooftops layered behind them.
//   tiktok_endcard  SPOOKSIDE / KEEP THE PUMPKIN. / DROPS THIS WEEK  The logo over the lit pumpkin.
//
// Layout keeps the hook and the figures inside TikTok's profile-grid crop (about the middle 3:4)
// and clear of the caption and side-button overlays (bottom ~20%, right ~12%).
// The logo is the existing lettering PNG, used as is (assets/ui/lettering/logo_spookside.png).
//
// Usage: node art/launch/source/marketing.mjs   (after the Blender layers exist)

import { readFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { C, crescentPath, curlStroke, glow, spark } from "./lib/kit.mjs";
import { wordSvg, wordWidth } from "./lib/lettering.mjs";
import { blob, curlPoints, jitter, polyPath, smoothPath, subdivide } from "./lib/shapes.mjs";
import { close, open, svgToPng, writeText } from "./lib/render.mjs";

const here = dirname(fileURLToPath(import.meta.url));
const REPO = resolve(here, "..", "..", "..");
const OUT = resolve(here, "..", "marketing");
const RENDERS = join(OUT, "source", "renders");
const W = 1080;
const H = 1920;

const dataUri = (path) => `data:image/png;base64,${readFileSync(path).toString("base64")}`;
const LOGO = join(REPO, "assets", "ui", "lettering", "logo_spookside.png");

function defs() {
	return `<defs>
<linearGradient id="sky" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#0F0B1A"/><stop offset="0.38" stop-color="#2A1A3E"/><stop offset="0.62" stop-color="#213448"/><stop offset="1" stop-color="#141020"/></linearGradient>
<radialGradient id="moonhalo"><stop offset="0" stop-color="${C.teal}" stop-opacity="0.5"/><stop offset="0.5" stop-color="${C.teal}" stop-opacity="0.14"/><stop offset="1" stop-color="${C.teal}" stop-opacity="0"/></radialGradient>
<radialGradient id="amber"><stop offset="0" stop-color="${C.amber}" stop-opacity="0.55"/><stop offset="0.45" stop-color="${C.pumpkin}" stop-opacity="0.18"/><stop offset="1" stop-color="${C.pumpkin}" stop-opacity="0"/></radialGradient>
<radialGradient id="vig" cx="0.5" cy="0.5" r="0.72"><stop offset="0.55" stop-color="#000" stop-opacity="0"/><stop offset="1" stop-color="#07060C" stop-opacity="0.9"/></radialGradient>
<linearGradient id="floor" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#1A1426"/><stop offset="1" stop-color="#0C0A12"/></linearGradient>
<filter id="grain" x="0" y="0" width="1" height="1"><feTurbulence type="fractalNoise" baseFrequency="0.85" numOctaves="2" seed="7"/><feColorMatrix values="0 0 0 0 1  0 0 0 0 0.95  0 0 0 0 0.9  0 0 0 0.07 0"/></filter>
<filter id="soft" x="-20%" y="-20%" width="140%" height="140%"><feGaussianBlur stdDeviation="6"/></filter>
</defs>`;
}

// A row of crooked storybook houses (gables, leaning chimneys) as one silhouette.
function rooftops(base, houses, fill, seed, windows = []) {
	const pts = [[-30, H + 30], [-30, base]];
	for (const [x, w, peak, chim, lean] of houses) {
		const eave = peak + w * 0.55;
		pts.push([x, base], [x + lean, eave], [x + w * 0.5 + lean * 3, peak]);
		if (chim) pts.push([x + w * 0.72 + lean, peak + w * 0.24], [x + w * 0.72 + lean * 2, peak - w * 0.06], [x + w * 0.86 + lean * 2, peak - w * 0.04], [x + w * 0.86 + lean, peak + w * 0.34]);
		pts.push([x + w + lean, eave], [x + w, base]);
	}
	pts.push([W + 30, base], [W + 30, H + 30]);
	let s = `<path d="${polyPath(jitter(subdivide(pts, 16), 2.2, seed))}" fill="${fill}" stroke="${C.ink}" stroke-width="6" stroke-linejoin="round"/>`;
	for (const [x, y, w = 20, h = 28] of windows) {
		s += glow(x + w / 2, y + h / 2, 48, C.candle, `wg${seed}${x}`, 0.4);
		s += `<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="${w * 0.45}" fill="${C.candle}" stroke="${C.ink}" stroke-width="4" transform="rotate(${(x % 9) - 4} ${x} ${y})"/>`;
	}
	return s;
}

function moon(cx, cy, r, seed = 70) {
	let s = `<circle cx="${cx}" cy="${cy}" r="${r * 1.9}" fill="url(#moonhalo)"/>`;
	const m = blob(cx, cy, r, r * 0.97, { seed, wob: 0.018, lean: -6 });
	s += `<path d="${smoothPath(m)}" fill="#D8DCE8" stroke="${C.ink}" stroke-width="10"/>`;
	s += `<path d="${smoothPath(blob(cx + r * 0.22, cy + r * 0.16, r * 0.74, r * 0.7, { seed: seed + 1, wob: 0.05 }))}" fill="${C.silver}" opacity="0.55"/>`;
	for (const [dx, dy, k] of [[-0.42, -0.2, 0.12], [0.18, -0.38, 0.08], [-0.2, 0.42, 0.1], [0.4, 0.3, 0.13]])
		s += `<ellipse cx="${cx + dx * r}" cy="${cy + dy * r}" rx="${k * r}" ry="${k * r * 0.85}" fill="#B6BCCE" opacity="0.7"/>`;
	const carve = curlPoints(cx, cy + r * 0.04, r * 0.42, 1.3, { start: 180, dir: 1, inner: 0.2, seed });
	s += `<path d="${smoothPath(carve, false)}" fill="none" stroke="#AEB4C8" stroke-width="${r * 0.07}" stroke-linecap="round" opacity="0.55"/>`;
	return s;
}

function cloud(y, amp, fill, seed, op = 1) {
	const top = [];
	for (let i = 0; i <= 14; i++) {
		const x = -40 + (i / 14) * (W + 80);
		top.push([x, y + Math.sin(i * 1.1 + seed) * amp - Math.abs(Math.sin(i * 0.7 + seed)) * amp * 1.5]);
	}
	return `<path d="${smoothPath([...top, [W + 40, y + 160], [-40, y + 160]], true, 0.9)}" fill="${fill}" stroke="${C.ink}" stroke-width="6" opacity="${op}"/>`;
}

// One curl of smoke drifting up: the restrained Curl accent.
function wisp(x, y, r, dir, color, seed, op = 0.7) {
	const tail = [];
	for (let i = 0; i <= 8; i++) tail.push([x + Math.sin(i * 0.8 + seed) * 10 * dir, y + 140 - i * 16]);
	const c = curlPoints(x + dir * r * 0.9, y - r * 0.2, r, 1.05, { start: dir > 0 ? 180 : 0, dir: dir, inner: 0.3, seed }).reverse();
	return `<g opacity="${op}">${curlStroke([...tail, ...c], 9, color, { ink: false })}</g>`;
}

function cover() {
	const figures = dataUri(join(RENDERS, "cover_figures.png"));
	let b = defs();
	b += `<rect width="${W}" height="${H}" fill="url(#sky)"/>`;
	[[90, 210], [960, 150], [150, 640], [990, 560], [60, 980], [1010, 900], [800, 300], [300, 120]].forEach(([x, y], i) => (b += spark(x, y, 7 + (i % 3) * 4, C.bone, i * 23)));
	b += moon(560, 880, 330);
	b += cloud(1040, 22, "#2E3D58", 1.3, 0.92);
	b += wisp(170, 760, 34, 1, C.moonText, 3, 0.45) + wisp(920, 700, 28, -1, C.moonText, 5, 0.4);
	b += rooftops(1310, [[-20, 210, 1000, 1, -4], [170, 150, 1080, 0, 3], [760, 170, 1040, 1, 4], [930, 180, 990, 0, -3]], "#1B2638", 21, [[60, 1170], [230, 1200], [830, 1180], [1000, 1150]]);
	b += rooftops(1440, [[-40, 260, 1150, 0, 3], [820, 300, 1120, 1, -4]], "#120F1D", 22, [[90, 1300, 24, 34], [980, 1290, 24, 34]]);
	b += `<rect y="1420" width="${W}" height="${H - 1420}" fill="url(#floor)"/>`;
	// the amber pool the lit pumpkin throws on the ground
	b += `<ellipse cx="560" cy="1560" rx="520" ry="210" fill="url(#amber)"/>`;
	b += `<image href="${figures}" x="0" y="0" width="${W}" height="${H}"/>`;
	// a warm bloom over the pumpkin itself (screen), never a white flash
	b += `<g style="mix-blend-mode:screen"><ellipse cx="545" cy="1430" rx="330" ry="260" fill="url(#amber)" opacity="0.55"/></g>`;
	b += `<rect width="${W}" height="${H}" fill="url(#vig)"/>`;
	// the hook
	b += `<image href="${dataUri(LOGO)}" x="${(W - 400) / 2}" y="78" width="400" height="${(400 * 195) / 972}"/>`;
	const l1 = { seed: 101, tilt: 0.9, face: C.bone };
	const l2 = { seed: 102, tilt: 1, face: C.candle, rotate: -3 };
	b += wordSvg("WHO ARE YOU", W / 2, 300, Math.min(108, (108 * 920) / wordWidth("WHO ARE YOU", 108, l1)), l1);
	b += wordSvg("PICKING?", W / 2 + 6, 452, Math.min(170, (170 * 900) / wordWidth("PICKING?", 170, l2)), l2);
	b += `<rect width="${W}" height="${H}" filter="url(#grain)"/>`;
	return `<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}" viewBox="0 0 ${W} ${H}"><title>SPOOKSIDE TikTok cover: Who are you picking?</title>${b}</svg>`;
}

function endcard() {
	const pumpkin = dataUri(join(RENDERS, "endcard_pumpkin.png"));
	let b = defs();
	b += `<rect width="${W}" height="${H}" fill="#120D1C"/>`;
	b += `<rect width="${W}" height="${H}" fill="url(#sky)" opacity="0.65"/>`;
	b += rooftops(1500, [[-30, 230, 1180, 1, -5], [190, 160, 1290, 0, 3], [780, 180, 1250, 1, 4], [950, 170, 1170, 0, -4]], "#1E1830", 31, [[70, 1420], [870, 1400]]);
	b += `<rect y="1490" width="${W}" height="${H - 1490}" fill="#0C0A12"/>`;
	// the pumpkin, lit, in its own warm pool
	b += `<ellipse cx="540" cy="980" rx="520" ry="420" fill="url(#amber)"/>`;
	// the render's shadow catcher darkens its whole square a little: feather it to the contact shadow
	b += `<defs><radialGradient id="pm" cx="0.5" cy="0.55" r="0.5"><stop offset="0.6" stop-color="#fff"/><stop offset="1" stop-color="#000"/></radialGradient><mask id="pmask"><rect x="${(W - 820) / 2}" y="560" width="820" height="820" fill="url(#pm)"/></mask></defs>`;
	b += `<image href="${pumpkin}" x="${(W - 820) / 2}" y="560" width="820" height="820" mask="url(#pmask)"/>`;
	b += `<rect width="${W}" height="${H}" fill="url(#vig)"/>`;
	// logo focus with the Ranked-family curl ornament kept to two small curls
	b += glow(540, 470, 420, C.candle, "lg", 0.16);
	b += `<image href="${dataUri(LOGO)}" x="${(W - 900) / 2}" y="${470 - (900 * 195) / 972 / 2}" width="900" height="${(900 * 195) / 972}"/>`;
	b += curlStroke(curlPoints(150, 610, 24, 1.1, { start: 0, dir: -1, inner: 0.3, seed: 1 }), 8, C.silver) + curlStroke(curlPoints(930, 610, 24, 1.1, { start: 180, dir: 1, inner: 0.3, seed: 2 }), 8, C.silver);
	b += `<path d="M178 612 Q540 646 902 612" fill="none" stroke="${C.ink}" stroke-width="18" stroke-linecap="round"/><path d="M178 612 Q540 646 902 612" fill="none" stroke="${C.silver}" stroke-width="8" stroke-linecap="round"/>`;
	const tag = { seed: 121, tilt: 0.8, face: C.bone };
	b += wordSvg("KEEP THE PUMPKIN.", W / 2, 1338, Math.min(88, (88 * 940) / wordWidth("KEEP THE PUMPKIN.", 88, tag)), tag);
	// DROPS THIS WEEK on a crooked paper slip (Midnight Paper & Ink)
	const slip = jitter(subdivide([[200, 1418], [884, 1406], [902, 1530], [214, 1544]], 14), 2, 5);
	b += `<g transform="translate(8 12)"><path d="${polyPath(slip)}" fill="${C.shadow}" fill-opacity="0.9" stroke="${C.shadow}" stroke-width="10" stroke-linejoin="round"/></g>`;
	b += `<path d="${polyPath(slip)}" fill="${C.paper}" stroke="${C.ink}" stroke-width="10" stroke-linejoin="round" transform="rotate(-2 540 1476)"/>`;
	const drop = { seed: 122, tilt: 0.7, face: C.candle, rotate: -2 };
	b += wordSvg("DROPS THIS WEEK", W / 2, 1476, Math.min(70, (70 * 640) / wordWidth("DROPS THIS WEEK", 70, drop)), drop);
	b += `<rect width="${W}" height="${H}" filter="url(#grain)"/>`;
	return `<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}" viewBox="0 0 ${W} ${H}"><title>SPOOKSIDE TikTok end card</title>${b}</svg>`;
}

await open();
for (const [name, svg] of [["tiktok_cover", cover()], ["tiktok_endcard", endcard()]]) {
	// the source SVG references the render layers by path instead of embedding them
	writeText(join(OUT, "source", `${name}.svg`), svg.replace(/data:image\/png;base64,[A-Za-z0-9+/=]+/g, (m) => (m.length > 200000 ? "renders/layer.png" : "../../../../assets/ui/lettering/logo_spookside.png")) + "\n");
	await svgToPng(svg, W, H, join(OUT, `${name}.png`));
}
await close();
console.log("marketing: cover and end card");
