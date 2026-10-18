// SPOOKSIDE game icon / PFP compositor (1:1), built around the 3D layers that
// art/launch/source/icon/render_icon.py renders from the game's real assets.
//
//   concepts   art/launch/icon/concepts/concept_{1..4}.png + concepts_sheet.png
//   final      art/launch/icon/spookside_icon_{1024,512}.png  (Roblox experience icon)
//              art/launch/icon/spookside_pfp_{1024,400}.png   (TikTok / Discord / group avatar)
//              art/launch/icon/pfp_circle_preview.png
//   review     art/launch/icon/review/*  + readability_sheet.png
//
// Painted here (render-only, never game assets): the plum/teal sky, the moon, the rooftop
// silhouettes, amber glow pools, vignette and grain. The logo is the existing lettering PNG
// (assets/ui/lettering/logo_spookside.png), used unchanged.
//
// Usage: node art/launch/source/icon/compose_icon.mjs [concepts|final|review|all] [--preview]
//   --preview composites the *_preview.png layers (concept quality).

import { execFileSync } from "node:child_process";
import { existsSync, readFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { C, curlStroke, glow, spark } from "../lib/kit.mjs";
import { blob, curlPoints, jitter, polyPath, smoothPath, subdivide } from "../lib/shapes.mjs";
import { close, open, svgToPng } from "../lib/render.mjs";

const here = dirname(fileURLToPath(import.meta.url));
const REPO = resolve(here, "..", "..", "..", "..");
const OUT = join(REPO, "art", "launch", "icon");
const RENDERS = join(OUT, "source", "renders");
const S = 1024;
const PREVIEW = process.argv.includes("--preview");

const uri = (path) => `data:image/png;base64,${readFileSync(path).toString("base64")}`;
const LOGO = join(REPO, "assets", "ui", "lettering", "logo_spookside.png");
const LOGO_AR = 195 / 972;
function layer(name) {
	const want = join(RENDERS, `${name}${PREVIEW ? "_preview" : ""}.png`);
	if (existsSync(want)) return uri(want);
	return uri(join(RENDERS, `${name}_preview.png`)); // concept layers exist only at preview quality
}

function defs() {
	return `<defs>
<linearGradient id="sky" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#110C1D"/><stop offset="0.45" stop-color="#2C1B41"/><stop offset="0.72" stop-color="#22364A"/><stop offset="1" stop-color="#120F1C"/></linearGradient>
<radialGradient id="moonhalo"><stop offset="0" stop-color="${C.teal}" stop-opacity="0.55"/><stop offset="0.5" stop-color="${C.teal}" stop-opacity="0.16"/><stop offset="1" stop-color="${C.teal}" stop-opacity="0"/></radialGradient>
<radialGradient id="amber"><stop offset="0" stop-color="${C.amber}" stop-opacity="0.6"/><stop offset="0.45" stop-color="${C.pumpkin}" stop-opacity="0.2"/><stop offset="1" stop-color="${C.pumpkin}" stop-opacity="0"/></radialGradient>
<radialGradient id="vig" cx="0.5" cy="0.5" r="0.72"><stop offset="0.58" stop-color="#000" stop-opacity="0"/><stop offset="1" stop-color="#07060C" stop-opacity="0.85"/></radialGradient>
<linearGradient id="floor" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#1A1426"/><stop offset="1" stop-color="#0C0A12"/></linearGradient>
<linearGradient id="foot" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#0C0A12" stop-opacity="0"/><stop offset="1" stop-color="#0C0A12" stop-opacity="0.92"/></linearGradient>
<radialGradient id="fm" cx="0.5" cy="0.5" r="0.5"><stop offset="0.72" stop-color="#fff"/><stop offset="1" stop-color="#000"/></radialGradient>
<filter id="grain" x="0" y="0" width="1" height="1"><feTurbulence type="fractalNoise" baseFrequency="0.9" numOctaves="2" seed="11"/><feColorMatrix values="0 0 0 0 1  0 0 0 0 0.95  0 0 0 0 0.9  0 0 0 0.06 0"/></filter>
</defs>`;
}

// A row of crooked storybook houses (gables, leaning chimneys) as one silhouette.
function rooftops(base, houses, fill, seed, windows = []) {
	const pts = [[-30, S + 30], [-30, base]];
	for (const [x, w, peak, chim, lean] of houses) {
		const eave = peak + w * 0.55;
		pts.push([x, base], [x + lean, eave], [x + w * 0.5 + lean * 3, peak]);
		if (chim) pts.push([x + w * 0.72 + lean, peak + w * 0.24], [x + w * 0.72 + lean * 2, peak - w * 0.06], [x + w * 0.86 + lean * 2, peak - w * 0.04], [x + w * 0.86 + lean, peak + w * 0.34]);
		pts.push([x + w + lean, eave], [x + w, base]);
	}
	pts.push([S + 30, base], [S + 30, S + 30]);
	let s = `<path d="${polyPath(jitter(subdivide(pts, 14), 2, seed))}" fill="${fill}" stroke="${C.ink}" stroke-width="5" stroke-linejoin="round"/>`;
	for (const [x, y, w = 16, h = 22] of windows) {
		s += glow(x + w / 2, y + h / 2, 40, C.candle, `wg${seed}${x}`, 0.4);
		s += `<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="${w * 0.45}" fill="${C.candle}" stroke="${C.ink}" stroke-width="3.5" transform="rotate(${(x % 9) - 4} ${x} ${y})"/>`;
	}
	return s;
}

// A crooked bell tower silhouette (painted echo of CS_BellTower2), leaning a few degrees.
function tower(x, base, w, h, fill, seed, lean = 4) {
	const top = base - h;
	const pts = [[x, base], [x + 2, top + w * 0.9], [x - w * 0.12, top + w * 0.78], [x + w * 0.5, top - w * 0.9], [x + w * 1.12, top + w * 0.78], [x + w - 2, top + w * 0.9], [x + w, base]];
	const rot = `rotate(${lean} ${x + w / 2} ${base})`;
	let s = `<path d="${polyPath(jitter(subdivide(pts, 12), 1.6, seed))}" fill="${fill}" stroke="${C.ink}" stroke-width="5" stroke-linejoin="round" transform="${rot}"/>`;
	s += `<g transform="${rot}">${glow(x + w / 2, top + w * 1.5, 34, C.candle, `tw${seed}`, 0.45)}<path d="M${x + w * 0.3} ${top + w * 1.75} L${x + w * 0.3} ${top + w * 1.35} Q${x + w * 0.5} ${top + w * 1.05} ${x + w * 0.7} ${top + w * 1.35} L${x + w * 0.7} ${top + w * 1.75} Z" fill="${C.candle}" stroke="${C.ink}" stroke-width="3.5"/></g>`;
	return s;
}

// The bright moon of the concepts, and the mid-value moon of the final (lead review: a near-white
// moon out-shone the pumpkin at 64 px; this one is clearly darker than the pumpkin's lit side).
const MOON_BRIGHT = { face: "#D3D8E8", shade: C.silver, crater: "#B2B8CC", carve: "#AAB0C6", haloOp: 1 };
const MOON_MID = { face: "#858BB3", shade: "#767DA6", crater: "#6C7298", carve: "#666C92", haloOp: 0.6 };

function moon(cx, cy, r, seed = 70, halo = 1.9, tone = MOON_BRIGHT) {
	let s = `<circle cx="${cx}" cy="${cy}" r="${r * halo}" fill="url(#moonhalo)" opacity="${tone.haloOp}"/>`;
	const m = blob(cx, cy, r, r * 0.97, { seed, wob: 0.018, lean: -6 });
	s += `<path d="${smoothPath(m)}" fill="${tone.face}" stroke="${C.ink}" stroke-width="${Math.max(6, r * 0.035)}"/>`;
	s += `<path d="${smoothPath(blob(cx + r * 0.22, cy + r * 0.16, r * 0.74, r * 0.7, { seed: seed + 1, wob: 0.05 }))}" fill="${tone.shade}" opacity="0.55"/>`;
	for (const [dx, dy, k] of [[-0.42, -0.2, 0.12], [0.18, -0.38, 0.08], [-0.2, 0.42, 0.1], [0.4, 0.3, 0.13]])
		s += `<ellipse cx="${cx + dx * r}" cy="${cy + dy * r}" rx="${k * r}" ry="${k * r * 0.85}" fill="${tone.crater}" opacity="0.7"/>`;
	const carve = curlPoints(cx, cy + r * 0.04, r * 0.42, 1.3, { start: 180, dir: 1, inner: 0.2, seed });
	s += `<path d="${smoothPath(carve, false)}" fill="none" stroke="${tone.carve}" stroke-width="${r * 0.07}" stroke-linecap="round" opacity="0.5"/>`;
	return s;
}

// One curl of smoke drifting up: the restrained Curl accent.
function wisp(x, y, r, dir, color, seed, op = 0.6) {
	const tail = [];
	for (let i = 0; i <= 8; i++) tail.push([x + Math.sin(i * 0.8 + seed) * 8 * dir, y + 110 - i * 13]);
	const c = curlPoints(x + dir * r * 0.9, y - r * 0.2, r, 1.05, { start: dir > 0 ? 180 : 0, dir, inner: 0.3, seed }).reverse();
	return `<g opacity="${op}">${curlStroke([...tail, ...c], 7, color, { ink: false })}</g>`;
}

// A transparent render layer placed at scale k with its top-left at (x, y); `feather` masks the
// shadow catcher's slight darkening of the whole frame down to the area around the figures.
let maskN = 0;
function figures(name, { k = 1, x = 0, y = 0, feather = null } = {}) {
	const w = S * k;
	if (!feather) return `<image href="${layer(name)}" x="${x}" y="${y}" width="${w}" height="${w}"/>`;
	const id = `fmask${maskN++}`;
	const [fx, fy, fr] = feather;
	return `<defs><mask id="${id}"><ellipse cx="${fx}" cy="${fy}" rx="${fr}" ry="${fr * 0.9}" fill="url(#fm)"/></mask></defs><image href="${layer(name)}" x="${x}" y="${y}" width="${w}" height="${w}" mask="url(#${id})"/>`;
}

function logo(cx, cy, w) {
	const h = w * LOGO_AR;
	// a soft dark bed under the lettering so it holds over any part of the art
	return `<ellipse cx="${cx}" cy="${cy + h * 0.06}" rx="${w * 0.6}" ry="${h * 0.9}" fill="#0C0A12" opacity="0.55" filter="url(#bed)"/><image href="${uri(LOGO)}" x="${cx - w / 2}" y="${cy - h / 2}" width="${w}" height="${h}"/>`;
}

const bed = `<defs><filter id="bed" x="-30%" y="-60%" width="160%" height="220%"><feGaussianBlur stdDeviation="22"/></filter></defs>`;
const sparks = (list) => list.map(([x, y, r], i) => spark(x, y, r, C.bone, i * 23)).join("");
const finish = () => `<rect width="${S}" height="${S}" fill="url(#vig)"/>`;
const grain = () => `<rect width="${S}" height="${S}" filter="url(#grain)"/>`;
const svg = (title, body) => `<svg xmlns="http://www.w3.org/2000/svg" width="${S}" height="${S}" viewBox="0 0 ${S} ${S}"><title>${title}</title>${defs()}${bed}${body}</svg>`;
const amberPool = (cx, cy, rx, ry, op = 1) => `<ellipse cx="${cx}" cy="${cy}" rx="${rx}" ry="${ry}" fill="url(#amber)" opacity="${op}"/>`;
const bloom = (cx, cy, rx, ry, op) => `<g style="mix-blend-mode:screen"><ellipse cx="${cx}" cy="${cy}" rx="${rx}" ry="${ry}" fill="url(#amber)" opacity="${op}"/></g>`;

// ------------------------------------------------------------------------------------------------
// The four concept directions

function concept1() {
	let b = `<rect width="${S}" height="${S}" fill="url(#sky)"/>`;
	b += sparks([[120, 120, 9], [900, 110, 7], [960, 420, 6], [70, 470, 6], [760, 70, 5]]);
	b += moon(380, 300, 215);
	b += wisp(890, 300, 24, -1, C.moonText, 5, 0.45);
	b += rooftops(720, [[-20, 170, 560, 1, -3], [700, 150, 590, 0, 3], [850, 190, 540, 1, -4]], "#1B2638", 21, [[50, 640], [770, 650], [900, 610]]);
	b += `<rect y="${700}" width="${S}" height="${S - 700}" fill="url(#floor)"/>`;
	b += amberPool(520, 790, 470, 210);
	b += figures("c1_figures", { k: 1.1, x: -40, y: -170, feather: [512, 500, 620] });
	b += bloom(500, 640, 270, 220, 0.5);
	b += finish();
	b += logo(512, 858, 640);
	b += grain();
	return svg("SPOOKSIDE icon concept 1: the huddle", b);
}

function concept2() {
	let b = `<rect width="${S}" height="${S}" fill="url(#sky)"/>`;
	b += sparks([[110, 140, 8], [930, 120, 7], [80, 460, 6], [960, 470, 6]]);
	b += moon(512, 400, 300, 72, 1.6);
	b += figures("c2_town", { k: 1, x: 0, y: -40 });
	b += `<rect y="${740}" width="${S}" height="${S - 740}" fill="url(#foot)"/>`;
	b += amberPool(512, 460, 360, 330, 0.8);
	b += figures("c2_figures", { k: 1, x: 0, y: -40, feather: [512, 480, 640] });
	b += bloom(512, 400, 220, 200, 0.5);
	b += finish();
	b += logo(512, 870, 640);
	b += grain();
	return svg("SPOOKSIDE icon concept 2: the pumpkin on the shrine under the moon", b);
}

function concept3() {
	let b = `<rect width="${S}" height="${S}" fill="url(#sky)"/>`;
	b += sparks([[120, 110, 8], [910, 140, 8], [70, 520, 6], [960, 560, 6]]);
	b += moon(520, 330, 250, 74, 1.7);
	b += tower(820, 760, 70, 360, "#1B2638", 41, 5);
	b += rooftops(760, [[-30, 190, 520, 1, -4], [190, 140, 600, 0, 3], [650, 150, 580, 1, 4]], "#1B2638", 23, [[60, 640], [240, 660], [700, 650]]);
	b += `<rect y="740" width="${S}" height="${S - 740}" fill="url(#floor)"/>`;
	b += amberPool(512, 420, 360, 320, 0.8);
	b += figures("c3_figures", { k: 1.04, x: -26, y: -110, feather: [512, 520, 640] });
	b += bloom(512, 330, 210, 190, 0.5);
	b += finish();
	b += logo(512, 872, 640);
	b += grain();
	return svg("SPOOKSIDE icon concept 3: the Werewolf carries the pumpkin, the others reach", b);
}

function concept4() {
	let b = `<rect width="${S}" height="${S}" fill="url(#sky)"/>`;
	b += sparks([[100, 120, 8], [930, 100, 9], [150, 380, 6], [880, 330, 6], [60, 600, 5]]);
	// the pumpkin is the moon: a teal moon-halo and a thin pale rim ring behind it
	b += `<circle cx="512" cy="420" r="520" fill="url(#moonhalo)"/>`;
	b += `<circle cx="512" cy="440" r="300" fill="none" stroke="#D3D8E8" stroke-width="12" opacity="0.35"/>`;
	b += amberPool(512, 430, 420, 400, 0.9);
	b += figures("c4_town", { k: 1, x: 0, y: -40 });
	b += `<rect y="${760}" width="${S}" height="${S - 760}" fill="url(#foot)"/>`;
	b += figures("c4_figures", { k: 1, x: 0, y: -40, feather: [512, 520, 640] });
	b += bloom(512, 420, 300, 280, 0.45);
	b += finish();
	b += logo(512, 880, 640);
	b += grain();
	return svg("SPOOKSIDE icon concept 4: the pumpkin is the moon over the town", b);
}

const CONCEPTS = [concept1, concept2, concept3, concept4];

async function concepts() {
	const files = [];
	for (const [i, fn] of CONCEPTS.entries()) {
		const out = join(OUT, "concepts", `concept_${i + 1}.png`);
		await svgToPng(fn(), S, S, out);
		files.push(out);
	}
	// contact sheet: the four at 480 with labels, plus each at 64 px so the small read is compared
	const labels = ["1  THE HUDDLE", "2  THE SHRINE UNDER THE MOON", "3  THE CARRY", "4  THE PUMPKIN MOON"];
	const cell = 480;
	const W = cell * 2 + 60;
	const H = (cell + 150) * 2 + 40;
	let b = `<rect width="${W}" height="${H}" fill="${C.night}"/>`;
	files.forEach((f, i) => {
		const x = 20 + (i % 2) * (cell + 20);
		const y = 20 + Math.floor(i / 2) * (cell + 150);
		b += `<image href="${uri(f)}" x="${x}" y="${y}" width="${cell}" height="${cell}"/>`;
		b += `<text x="${x}" y="${y + cell + 34}" font-family="sans-serif" font-weight="700" font-size="22" fill="${C.bone}">${labels[i]}</text>`;
		b += `<image href="${uri(f)}" x="${x}" y="${y + cell + 52}" width="64" height="64" style="image-rendering:auto"/>`;
		b += `<image href="${uri(f)}" x="${x + 84}" y="${y + cell + 68}" width="32" height="32"/>`;
		b += `<text x="${x + 132}" y="${y + cell + 92}" font-family="sans-serif" font-size="16" fill="${C.moonText}">64 px / 32 px</text>`;
	});
	const sheet = `<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}" viewBox="0 0 ${W} ${H}">${b}</svg>`;
	await svgToPng(sheet, W, H, join(OUT, "concepts", "concepts_sheet.png"));
	console.log("icon: concepts");
}

// ------------------------------------------------------------------------------------------------
// Final: concept 3 (the carry), corrected

// Where the 3D layer's features sit, in 512-px preview-layer coordinates (the full layer is the same
// framing, larger). A layer placed at scale k maps a preview pixel p to p * 2k + offset.
const PUMPKIN = [258, 232];

function master({ k, x, y, withLogo, moonR, title }) {
	const at = ([px, py]) => [px * 2 * k + x, py * 2 * k + y];
	const [pcx, pcy] = at(PUMPKIN);
	const horizon = 392 * 2 * k + y;
	let b = `<rect width="${S}" height="${S}" fill="url(#sky)"/>`;
	b += sparks([[150, 150, 9], [880, 140, 7], [205, 330, 5], [820, 420, 5], [300, 95, 5]]);
	// the moon sits right behind the held pumpkin: an orange shape in a pale disc is the 64-px read
	b += moon(pcx, pcy - moonR * 0.1, moonR, 74, 1.75, MOON_MID);
	b += figures("final_town", { k, x, y });
	b += `<rect y="${horizon - 6}" width="${S}" height="${S - horizon + 6}" fill="url(#floor)" opacity="0.94"/>`;
	// the pumpkin's warm halo laid over the moon, then its pool on the ground below the group
	// lead review: the pumpkin must be the brightest, warmest shape, so its halo is pushed well up
	b += glow(pcx, pcy, moonR * 1.25, C.amber, "halo", 0.95);
	b += glow(pcx, pcy, moonR * 0.75, C.candle, "halocore", 0.55);
	b += amberPool(S / 2, horizon + 150, 470, 170, 0.75);
	b += figures("final_figures", { k, x, y, feather: [S / 2, S * 0.56, 700] });
	b += bloom(pcx, pcy + 6, moonR * 0.95, moonR * 0.85, 0.9);
	b += finish();
	if (withLogo) {
		b += `<rect y="${S * 0.72}" width="${S}" height="${S * 0.28}" fill="url(#foot)" opacity="0.7"/>`;
		b += logo(S / 2, 858, 600);
	}
	b += grain();
	return svg(title, b);
}

// Roblox icon: logo on, everything important inside the inner 80% (Roblox rounds the corners)
const ICON = { k: 1.12, x: -61, y: -122, withLogo: true, moonR: 205, title: "SPOOKSIDE game icon" };
// Avatar: no text, closer in, every face inside the inscribed circle
const PFP = { k: 1.25, x: -128, y: -160, withLogo: false, moonR: 230, title: "SPOOKSIDE profile picture" };

const im = (...args) => execFileSync("convert", args.flat());

async function finals() {
	const icon = join(OUT, "spookside_icon_1024.png");
	const pfp = join(OUT, "spookside_pfp_1024.png");
	await svgToPng(master(ICON), S, S, icon);
	await svgToPng(master(PFP), S, S, pfp);
	// opaque deliverables (Roblox rejects nothing transparent here, but avatars should be flat)
	for (const f of [icon, pfp]) im(f, "-background", C.ink, "-alpha", "remove", "-alpha", "off", f);
	im(icon, "-filter", "Lanczos", "-resize", "512x512", join(OUT, "spookside_icon_512.png"));
	im(pfp, "-filter", "Lanczos", "-resize", "400x400", join(OUT, "spookside_pfp_400.png"));
	circle(pfp, join(OUT, "pfp_circle_preview.png"), 1024);
	console.log("icon: finals");
}

// A circle crop the way TikTok and Discord show an avatar (transparent outside).
function circle(src, out, px) {
	const r = px / 2;
	im(src, "-filter", "Lanczos", "-resize", `${px}x${px}`, "(", "-size", `${px}x${px}`, "xc:none", "-fill", "white", "-draw", `circle ${r - 0.5},${r - 0.5} ${r - 0.5},0`, ")", "-compose", "CopyOpacity", "-composite", out);
}

// Roblox's own rounded-corner tile, for the review only.
function rounded(src, out, px) {
	const rr = Math.round(px * 0.16);
	im(src, "-filter", "Lanczos", "-resize", `${px}x${px}`, "(", "-size", `${px}x${px}`, "xc:none", "-fill", "white", "-draw", `roundrectangle 0,0 ${px - 1},${px - 1} ${rr},${rr}`, ")", "-compose", "CopyOpacity", "-composite", out);
}

async function review() {
	const R = join(OUT, "review");
	const icon = join(OUT, "spookside_icon_1024.png");
	const pfp = join(OUT, "spookside_pfp_1024.png");
	const files = {};
	for (const px of [150, 64, 50, 32]) {
		const f = join(R, `icon_${px}.png`);
		im(icon, "-filter", "Lanczos", "-resize", `${px}x${px}`, f);
		const x4 = join(R, `icon_${px}_x4.png`);
		im(f, "-filter", "point", "-resize", "400%", x4);
		files[`icon_${px}`] = f;
		files[`icon_${px}_x4`] = x4;
	}
	rounded(icon, join(R, "icon_150_rounded.png"), 150);
	for (const px of [64, 40]) {
		const f = join(R, `pfp_circle_${px}.png`);
		circle(pfp, f, px);
		const x4 = join(R, `pfp_circle_${px}_x4.png`);
		im(f, "-filter", "point", "-resize", "400%", x4);
	}
	// safe-area overlays: the icon with the 10% corner margin, the avatar with its inscribed circle
	im(icon, "-fill", "none", "-stroke", "#5BB8B0", "-strokewidth", "4", "-draw", "rectangle 102,102 922,922", "-stroke", "#F27A1F", "-draw", "roundrectangle 0,0 1023,1023 164,164", "-resize", "400x400", join(R, "icon_safe_area.png"));
	im(pfp, "-fill", "none", "-stroke", "#5BB8B0", "-strokewidth", "4", "-draw", "circle 512,512 512,2", "-resize", "400x400", join(R, "pfp_safe_area.png"));

	const img = (f, x, y, w, h = w) => `<image href="${uri(join(R, f))}" x="${x}" y="${y}" width="${w}" height="${h}"/>`;
	const txt = (t, x, y, fill, size = 18) => `<text x="${x}" y="${y}" font-family="sans-serif" font-weight="700" font-size="${size}" fill="${fill}">${t}</text>`;
	const W = 1500;
	const H = 1180;
	let b = `<rect width="${W}" height="${H}" fill="#101018"/>`;
	b += `<rect x="0" y="${H / 2 + 10}" width="${W}" height="${H / 2 - 10}" fill="#F1EEE8"/>`;
	for (const [band, y0, fg] of [["DARK", 0, C.bone], ["LIGHT", H / 2 + 10, C.ink]]) {
		let y = y0 + 40;
		b += txt(`SPOOKSIDE icon readability: ${band} background`, 30, y, fg, 22);
		y += 30;
		// row 1: icon at 150 (square, rounded like Roblox), 64, 50, 32 at 1x
		b += img("icon_150.png", 30, y, 150) + img("icon_150_rounded.png", 200, y, 150);
		b += img("icon_64.png", 380, y + 86, 64) + img("icon_50.png", 470, y + 100, 50) + img("icon_32.png", 545, y + 118, 32);
		b += img("pfp_circle_64.png", 620, y + 86, 64) + img("pfp_circle_40.png", 710, y + 110, 40);
		b += img("icon_safe_area.png", 790, y, 150) + img("pfp_safe_area.png", 960, y, 150);
		b += txt("150", 30, y + 172, fg, 14) + txt("150 rounded", 200, y + 172, fg, 14) + txt("64 / 50 / 32", 380, y + 172, fg, 14) + txt("PFP 64 / 40", 620, y + 172, fg, 14) + txt("safe areas", 790, y + 172, fg, 14);
		y += 200;
		// row 2: nearest-neighbour 4x blow-ups (what each pixel actually carries)
		b += img("icon_64_x4.png", 30, y, 256) + img("icon_50_x4.png", 306, y, 200) + img("icon_32_x4.png", 526, y, 128);
		b += img("pfp_circle_64_x4.png", 674, y, 256) + img("pfp_circle_40_x4.png", 950, y, 160);
		b += txt("icon 64 / 50 / 32 at 4x (nearest)", 30, y + 280, fg, 14) + txt("PFP circle 64 / 40 at 4x (nearest)", 674, y + 280, fg, 14);
	}
	const sheet = `<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}" viewBox="0 0 ${W} ${H}">${b}</svg>`;
	await svgToPng(sheet, W, H, join(R, "readability_sheet.png"));
	console.log("icon: review");
}

const MODES = process.argv.slice(2).filter((a) => !a.startsWith("--"));
const want = (m) => MODES.length === 0 || MODES.includes(m) || MODES.includes("all");

await open();
if (want("concepts")) await concepts();
if (want("final")) await finals();
if (want("review")) await review();
await close();
