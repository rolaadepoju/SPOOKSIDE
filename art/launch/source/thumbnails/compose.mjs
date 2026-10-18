// SPOOKSIDE Roblox experience thumbnails (1920x1080), composited around the real-asset 3D layers
// that render_thumbs.py renders on a transparent film (ground, kit and figures opaque; sky empty).
//
// Behind the layer: a painted plum/teal night sky, the big crooked moon, layered clouds, a few
// sparks. Over it: the warm Lit Fuse / candle bloom at the projected points the render wrote to
// renders/<scene>.json, a vignette, grain, the SPOOKSIDE logo (assets/ui/lettering, unchanged)
// and one short hook in the brand alphabet. Text stays clear of the bottom corners (Roblox
// overlays) and nothing imitates gameplay UI.
//
//   node art/launch/source/thumbnails/compose.mjs [scene ...] [--preview]
//
// Writes art/launch/thumbnails/<scene>.png, review/contact_sheet.png and review/small_*.png.

import { existsSync, readdirSync, readFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { C, curlStroke, glow, spark } from "../lib/kit.mjs";
import { wordSvg, wordWidth } from "../lib/lettering.mjs";
import { blob, curlPoints, jitter, polyPath, smoothPath, subdivide } from "../lib/shapes.mjs";
import { close, open, svgToPng } from "../lib/render.mjs";

const here = dirname(fileURLToPath(import.meta.url));
const REPO = resolve(here, "..", "..", "..", "..");
const RENDERS = join(here, "renders");
const OUT = join(REPO, "art", "launch", "thumbnails");
const REVIEW = join(OUT, "review");
const PREVIEW = process.argv.includes("--preview");
const W = 1920;
const H = 1080;

const png = (path) => `data:image/png;base64,${readFileSync(path).toString("base64")}`;
const LOGO = join(REPO, "assets", "ui", "lettering", "logo_spookside.png");
const LOGO_AR = 195 / 972;
const BADGES = join(REPO, "art", "launch", "ranked", "v2", "badges", "512");
// The v2 ladder (art/launch/ranked/v2, drawn by a parallel lane): Diamond I and the top tier,
// Spookside Legend. Never the superseded Wick/Ember/... set. Missing files are skipped, leaving
// the column's badge slot empty for the lead to fill.
function rankedBadges() {
	if (!existsSync(BADGES)) return [];
	const files = new Set(readdirSync(BADGES));
	return ["rank_diamond_1_512.png", "rank_spookside_legend_512.png"].filter((f) => files.has(f)).map((f) => join(BADGES, f));
}

function layer(name) {
	const p = join(RENDERS, `${name}${PREVIEW ? "_preview" : ""}.png`);
	const j = join(RENDERS, `${name}.json`);
	return { href: png(p), marks: existsSync(j) ? JSON.parse(readFileSync(j, "utf8")) : {} };
}

function defs(sky) {
	const [top, mid, low, foot] = sky;
	return `<defs>
<linearGradient id="sky" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${top}"/><stop offset="0.45" stop-color="${mid}"/><stop offset="0.72" stop-color="${low}"/><stop offset="1" stop-color="${foot}"/></linearGradient>
<radialGradient id="moonhalo"><stop offset="0" stop-color="${C.teal}" stop-opacity="0.42"/><stop offset="0.5" stop-color="${C.teal}" stop-opacity="0.12"/><stop offset="1" stop-color="${C.teal}" stop-opacity="0"/></radialGradient>
<radialGradient id="amber"><stop offset="0" stop-color="${C.amber}" stop-opacity="0.6"/><stop offset="0.45" stop-color="${C.pumpkin}" stop-opacity="0.2"/><stop offset="1" stop-color="${C.pumpkin}" stop-opacity="0"/></radialGradient>
<radialGradient id="heat"><stop offset="0" stop-color="#FF6A2A" stop-opacity="0.55"/><stop offset="0.6" stop-color="#E0401A" stop-opacity="0.15"/><stop offset="1" stop-color="#E0401A" stop-opacity="0"/></radialGradient>
<radialGradient id="candlepool"><stop offset="0" stop-color="${C.candle}" stop-opacity="0.5"/><stop offset="0.5" stop-color="${C.candle}" stop-opacity="0.14"/><stop offset="1" stop-color="${C.candle}" stop-opacity="0"/></radialGradient>
<radialGradient id="silverpool"><stop offset="0" stop-color="${C.silver}" stop-opacity="0.38"/><stop offset="0.5" stop-color="${C.silver}" stop-opacity="0.1"/><stop offset="1" stop-color="${C.silver}" stop-opacity="0"/></radialGradient>
<radialGradient id="vig" cx="0.5" cy="0.48" r="0.75"><stop offset="0.58" stop-color="#000" stop-opacity="0"/><stop offset="1" stop-color="#07060C" stop-opacity="0.85"/></radialGradient>
<linearGradient id="topshade" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#0B0912" stop-opacity="0.75"/><stop offset="1" stop-color="#0B0912" stop-opacity="0"/></linearGradient>
<linearGradient id="footshade" x1="0" y1="1" x2="0" y2="0"><stop offset="0" stop-color="#0B0912" stop-opacity="0.8"/><stop offset="1" stop-color="#0B0912" stop-opacity="0"/></linearGradient>
<linearGradient id="floorfade" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#120E1C" stop-opacity="0"/><stop offset="0.25" stop-color="#120E1C" stop-opacity="0.92"/><stop offset="1" stop-color="#0C0A12"/></linearGradient>
<linearGradient id="mist" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#1E3A4C" stop-opacity="0"/><stop offset="0.3" stop-color="#1A3142" stop-opacity="0.95"/><stop offset="1" stop-color="#0A1119"/></linearGradient>
<filter id="grain" x="0" y="0" width="1" height="1"><feTurbulence type="fractalNoise" baseFrequency="0.8" numOctaves="2" seed="11"/><feColorMatrix values="0 0 0 0 1  0 0 0 0 0.95  0 0 0 0 0.9  0 0 0 0.06 0"/></filter>
<filter id="soft" x="-30%" y="-30%" width="160%" height="160%"><feGaussianBlur stdDeviation="14"/></filter>
</defs>`;
}

// The big painted moon: crooked disc, soft maria, the carved Curl ghosted into its face.
function moon(cx, cy, r, { seed = 70, face = "#D8DCE8", halo = 1.9 } = {}) {
	let s = `<circle cx="${cx}" cy="${cy}" r="${r * halo}" fill="url(#moonhalo)"/>`;
	s += `<path d="${smoothPath(blob(cx, cy, r, r * 0.97, { seed, wob: 0.018, lean: -6 }))}" fill="${face}" stroke="${C.ink}" stroke-width="10"/>`;
	s += `<path d="${smoothPath(blob(cx + r * 0.22, cy + r * 0.16, r * 0.74, r * 0.7, { seed: seed + 1, wob: 0.05 }))}" fill="${C.silver}" opacity="0.55"/>`;
	for (const [dx, dy, k] of [[-0.42, -0.2, 0.12], [0.18, -0.38, 0.08], [-0.2, 0.42, 0.1], [0.4, 0.3, 0.13]])
		s += `<ellipse cx="${cx + dx * r}" cy="${cy + dy * r}" rx="${k * r}" ry="${k * r * 0.85}" fill="#B6BCCE" opacity="0.7"/>`;
	const carve = curlPoints(cx, cy + r * 0.04, r * 0.42, 1.3, { start: 180, dir: 1, inner: 0.2, seed });
	s += `<path d="${smoothPath(carve, false)}" fill="none" stroke="#AEB4C8" stroke-width="${r * 0.07}" stroke-linecap="round" opacity="0.5"/>`;
	return s;
}

// A long painted cloud bank (lumpy top, ink edge).
function cloud(x0, x1, y, amp, fill, seed, op = 1) {
	const top = [];
	const n = 12;
	for (let i = 0; i <= n; i++) {
		const x = x0 + (i / n) * (x1 - x0);
		top.push([x, y + Math.sin(i * 1.3 + seed) * amp - Math.abs(Math.sin(i * 0.8 + seed)) * amp * 1.4]);
	}
	return `<path d="${smoothPath([...top, [x1, y + amp * 2.2], [x0, y + amp * 2.2]], true, 0.9)}" fill="${fill}" stroke="${C.ink}" stroke-width="6" opacity="${op}"/>`;
}

function stars(list, color = C.bone) {
	return list.map(([x, y, r], i) => spark(x, y, r, color, i * 31)).join("");
}

// One curl of smoke drifting up: the restrained Curl accent.
function wisp(x, y, r, dir, color, seed, op = 0.5) {
	const tail = [];
	for (let i = 0; i <= 8; i++) tail.push([x + Math.sin(i * 0.8 + seed) * 10 * dir, y + 140 - i * 16]);
	const c = curlPoints(x + dir * r * 0.9, y - r * 0.2, r, 1.05, { start: dir > 0 ? 180 : 0, dir, inner: 0.3, seed }).reverse();
	return `<g opacity="${op}">${curlStroke([...tail, ...c], 9, color, { ink: false })}</g>`;
}

function logo(cx, cy, w) {
	const h = w * LOGO_AR;
	return `<image href="${png(LOGO)}" x="${cx - w / 2}" y="${cy - h / 2}" width="${w}" height="${h}"/>`;
}

// One hook line fitted into maxW at up to `cap`.
function hook(text, cx, cy, cap, maxW, opts) {
	const fit = Math.min(cap, (cap * maxW) / wordWidth(text, cap, opts));
	return wordSvg(text, cx, cy, fit, opts);
}

// A crooked paper slip (Midnight Paper & Ink) behind a short secondary line.
function slip(cx, cy, w, h, rot, seed, fill = C.paper) {
	const pts = jitter(subdivide([[cx - w / 2, cy - h / 2 + 4], [cx + w / 2, cy - h / 2 - 6], [cx + w / 2 + 12, cy + h / 2], [cx - w / 2 + 8, cy + h / 2 + 6]], 14), 2, seed);
	return (
		`<g transform="rotate(${rot} ${cx} ${cy})"><path d="${polyPath(pts)}" transform="translate(8 10)" fill="${C.shadow}" fill-opacity="0.9" stroke="${C.shadow}" stroke-width="10" stroke-linejoin="round"/>` +
		`<path d="${polyPath(pts)}" fill="${fill}" stroke="${C.ink}" stroke-width="10" stroke-linejoin="round"/></g>`
	);
}

function screen(inner) {
	return `<g style="mix-blend-mode:screen">${inner}</g>`;
}

function frame(title, body) {
	return `<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}" viewBox="0 0 ${W} ${H}"><title>${title}</title>${body}<rect width="${W}" height="${H}" filter="url(#grain)"/></svg>`;
}

const NIGHT = ["#0E0A18", "#271839", "#1F3246", "#151020"];

// ------------------------------------------------------------------------------------------------

const SCENES = {
	main_gameplay() {
		const L = layer("main_gameplay");
		const p = L.marks.pumpkin ?? [700, 300];
		let b = defs(NIGHT);
		b += `<rect width="${W}" height="${H}" fill="url(#sky)"/>`;
		b += stars([[120, 120, 9], [1820, 90, 11], [1500, 60, 7], [380, 60, 7]]);
		b += moon(1390, 300, 250);
		b += cloud(980, 1960, 470, 26, "#2E3D58", 2.1, 0.9);
		b += cloud(-40, 760, 430, 22, "#2A2442", 4.4, 0.85);
		b += `<image href="${L.href}" width="${W}" height="${H}"/>`;
		b += screen(`<ellipse cx="${p[0]}" cy="${p[1]}" rx="340" ry="300" fill="url(#amber)" opacity="0.75"/>`);
		b += `<rect width="${W}" height="${H}" fill="url(#vig)"/>`;
		b += `<rect width="${W}" height="200" fill="url(#topshade)"/>`;
		b += `<rect y="${H - 300}" width="${W}" height="300" fill="url(#footshade)"/>`;
		b += logo(W / 2 + 120, 86, 500);
		b += hook("GRAB THE PUMPKIN!", W / 2 + 40, 968, 116, 1120, { seed: 201, tilt: 1, face: C.candle, rotate: -2 });
		return frame("SPOOKSIDE: Grab the pumpkin", b);
	},

	who_are_you_picking() {
		const L = layer("who_are_you_picking");
		let b = defs(NIGHT);
		b += `<rect width="${W}" height="${H}" fill="url(#sky)"/>`;
		b += stars([[150, 380, 9], [1780, 360, 10], [90, 150, 7], [1840, 170, 8]]);
		b += moon(W / 2, 600, 330);
		b += cloud(-40, 640, 700, 22, "#2E3D58", 1.3, 0.9);
		b += cloud(1280, 1960, 690, 24, "#2E3D58", 3.3, 0.9);
		b += `<rect y="700" width="${W}" height="${H - 700}" fill="url(#floorfade)"/>`;
		b += `<ellipse cx="${W / 2}" cy="900" rx="980" ry="190" fill="url(#candlepool)" opacity="0.7"/>`;
		b += `<image href="${L.href}" width="${W}" height="${H}"/>`;
		b += `<rect width="${W}" height="${H}" fill="url(#vig)"/>`;
		b += `<rect width="${W}" height="300" fill="url(#topshade)"/>`;
		b += logo(W / 2, 74, 420);
		b += hook("WHO ARE YOU PICKING?", W / 2, 205, 124, 1500, { seed: 211, tilt: 1, face: C.candle, rotate: -1.5 });
		return frame("SPOOKSIDE: Who are you picking?", b);
	},

	keep_the_pumpkin() {
		const L = layer("keep_the_pumpkin");
		const p = L.marks.pumpkin ?? [W / 2, 760];
		let b = defs(NIGHT);
		b += `<rect width="${W}" height="${H}" fill="url(#sky)"/>`;
		b += stars([[140, 300, 9], [1790, 280, 10]]);
		b += moon(W / 2 + 40, 470, 300);
		b += cloud(-40, 620, 560, 22, "#2E3D58", 1.9, 0.9);
		b += cloud(1300, 1960, 540, 24, "#2E3D58", 5.1, 0.9);
		b += `<image href="${L.href}" width="${W}" height="${H}"/>`;
		b += screen(`<ellipse cx="${p[0]}" cy="${p[1]}" rx="560" ry="400" fill="url(#amber)"/><ellipse cx="${p[0]}" cy="${p[1] + 20}" rx="260" ry="200" fill="url(#heat)"/>`);
		b += `<rect width="${W}" height="${H}" fill="url(#vig)"/>`;
		b += `<rect width="${W}" height="260" fill="url(#topshade)"/>`;
		b += logo(W / 2, 80, 470);
		b += hook("KEEP THE PUMPKIN", W / 2, 214, 128, 1300, { seed: 221, tilt: 1, face: C.bone, rotate: -1.5 });
		return frame("SPOOKSIDE: Keep the pumpkin", b);
	},

	ranked() {
		const L = layer("ranked");
		const t = L.marks.top ?? [W / 2, 400];
		let b = defs(["#081420", "#13283A", "#1B3346", "#0B1018"]);
		b += `<rect width="${W}" height="${H}" fill="url(#sky)"/>`;
		b += stars([[180, 110, 8], [1750, 140, 10], [1600, 60, 6], [320, 260, 6]], C.silver);
		b += moon(t[0], 330, 300, { face: "#E2E6F0" });
		b += `<rect y="520" width="${W}" height="${H - 520}" fill="url(#mist)"/>`;
		b += `<image href="${L.href}" width="${W}" height="${H}"/>`;
		b += screen(`<ellipse cx="${t[0]}" cy="${t[1]}" rx="360" ry="320" fill="url(#silverpool)"/>`);
		b += `<rect width="${W}" height="${H}" fill="url(#vig)"/>`;
		b += `<rect width="${W}" height="220" fill="url(#topshade)"/>`;
		// the badge slot: new ladder badges if the parallel lane has delivered them
		// the left column (x 40..640, y 420..800) is the badge slot, clear of the figures
		const badges = rankedBadges();
		const slots = badges.length === 2 ? [[190, 620, 250], [450, 600, 300]] : [[330, 610, 300]];
		badges.forEach((f, i) => {
			const [x, y, sz] = slots[i];
			b += glow(x, y, sz * 0.85, i ? C.candle : C.silver, `bglow${i}`, 0.28);
			b += `<image href="${png(f)}" x="${x - sz / 2}" y="${y - sz / 2}" width="${sz}" height="${sz}"/>`;
		});
		b += logo(330, 96, 440);
		b += hook("RANKED", 330, 262, 150, 560, { seed: 231, tilt: 0.9, face: C.silver, rotate: -2 });
		return frame("SPOOKSIDE: Ranked", b);
	},

	monster_unlock() {
		const L = layer("monster_unlock");
		let b = defs(NIGHT);
		b += `<rect width="${W}" height="${H}" fill="url(#sky)"/>`;
		b += stars([[130, 90, 8], [1790, 120, 9], [1500, 50, 6]]);
		b += moon(1500, 250, 210);
		b += cloud(-40, 700, 380, 20, "#2A2442", 2.6, 0.85);
		b += `<image href="${L.href}" width="${W}" height="${H}"/>`;
		for (const [k, v] of Object.entries(L.marks))
			if (k.startsWith("door_")) b += screen(`<ellipse cx="${v[0]}" cy="${v[1]}" rx="${k.endsWith("Werewolf") ? 420 : 240}" ry="${k.endsWith("Werewolf") ? 380 : 220}" fill="url(#candlepool)"/>`);
		b += `<rect width="${W}" height="${H}" fill="url(#vig)"/>`;
		b += `<rect width="${W}" height="250" fill="url(#topshade)"/>`;
		b += logo(W / 2, 80, 450);
		b += hook("UNLOCK YOUR MONSTER", W / 2, 206, 112, 1400, { seed: 241, tilt: 1, face: C.candle, rotate: -1.5 });
		return frame("SPOOKSIDE: Unlock your monster", b);
	},

	friends_chaos() {
		const L = layer("friends_chaos");
		const p = L.marks.pumpkin ?? [W / 2, 400];
		let b = defs(NIGHT);
		b += `<rect width="${W}" height="${H}" fill="url(#sky)"/>`;
		b += stars([[120, 120, 9], [1800, 100, 10]]);
		b += moon(560, 300, 230);
		b += cloud(1100, 1960, 420, 24, "#2E3D58", 2.8, 0.9);
		b += `<image href="${L.href}" width="${W}" height="${H}"/>`;
		b += screen(`<ellipse cx="${p[0]}" cy="${p[1]}" rx="300" ry="260" fill="url(#amber)" opacity="0.7"/>`);
		b += `<rect width="${W}" height="${H}" fill="url(#vig)"/>`;
		b += `<rect width="${W}" height="250" fill="url(#topshade)"/>`;
		b += logo(W / 2, 80, 450);
		b += hook("BRING YOUR FRIENDS", W / 2, 208, 120, 1400, { seed: 251, tilt: 1, face: C.bone, rotate: -1.5 });
		return frame("SPOOKSIDE: Bring your friends", b);
	},
};

// ------------------------------------------------------------------------------------------------

const ORDER = Object.keys(SCENES);
const want = process.argv.slice(2).filter((a) => !a.startsWith("--"));
const todo = want.length ? want : ORDER;

await open();
for (const name of todo) {
	await svgToPng(SCENES[name](), W, H, join(OUT, `${name}${PREVIEW ? "_preview" : ""}.png`));
	console.log("thumb", name);
}
await close();
