// SPOOKSIDE launch achievement BADGES (docs/architecture/BADGES.md): the eight Roblox badge images,
// one 512 x 512 PNG each, plus a review sheet (all eight at 512 and at 150 inside circles; Roblox
// crops a badge to a circle).
//
//   welcome        a lantern hung in the town gate
//   first_keep     the Hero Pumpkin with its "1" wax seal        (progression motif)
//   first_win      the Top Keepers plinth, first step lit        (progression motif)
//   first_capture  a pumpkin carried home to the hearth door
//   yard_graduate  the Yard bell, rung
//   level_ten      the hex Level badge, the Curl rising         (progression motif)
//   first_mastery  a Mastery candle, lit                        (progression motif)
//   all_ten        ten monster silhouettes crowded on one bench
//
// Midnight Paper & Ink: every badge is a full-bleed night token (corners ink, because Roblox crops
// to a circle) with a coloured rim band, a carved inner ink line, and ONE big motif. No text in the
// art. Motifs are drawn in a 256 unit space; the three progression motifs are reused from
// art/launch/progression/source/*.svg, the other five are drawn here with the shared kit.
//
// Usage: node art/launch/source/achievements.mjs
// Writes art/launch/badges/<key>_512.png and art/launch/badges/review_sheet.png.

import { readFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { C, flame, glow, spark } from "./lib/kit.mjs";
import { blob, fmt, jitter, polyPath, smoothPath, subdivide, transform } from "./lib/shapes.mjs";
import { close, open, svgToPng } from "./lib/render.mjs";

const here = dirname(fileURLToPath(import.meta.url));
const OUT = resolve(here, "..", "badges");
const PROGRESSION = resolve(here, "..", "progression", "source");

const SIZE = 512;
const SCALE = 1.6; // motif space (256) -> badge space (512), centred

// ---------------------------------------------------------------------------------------------
// Helpers

const rough = (pts, seed, amp = 1.3, step = 8) => jitter(subdivide(pts, step), amp, seed);

// An ink-edged shape with a dropped plate (the house "plated" look).
function plated(d, fill, { ink = 11, drop = [5, 7] } = {}) {
	return (
		`<g transform="translate(${drop[0]} ${drop[1]})"><path d="${d}" fill="${C.shadow}" fill-opacity="0.9" stroke="${C.shadow}" stroke-opacity="0.9" stroke-width="${ink}" stroke-linejoin="round"/></g>` +
		`<path d="${d}" fill="${fill}" stroke="${C.ink}" stroke-width="${ink}" stroke-linejoin="round"/>`
	);
}

const inked = (d, fill, ink = 9) => `<path d="${d}" fill="${fill}" stroke="${C.ink}" stroke-width="${ink}" stroke-linejoin="round" stroke-linecap="round"/>`;

// An existing progression motif's drawing, without its svg wrapper (256 unit space).
function reuse(name) {
	const svg = readFileSync(join(PROGRESSION, `${name}.svg`), "utf8");
	return svg.replace(/^<svg[^>]*>/, "").replace(/<\/svg>\s*$/, "").replace(/<title>.*?<\/title>/, "");
}

function linearGrad(id, a, b) {
	return `<defs><linearGradient id="${id}" x1="0" y1="0" x2="0.4" y2="1"><stop offset="0" stop-color="${a}"/><stop offset="1" stop-color="${b}"/></linearGradient></defs>`;
}

// ---------------------------------------------------------------------------------------------
// New motifs (256 unit space, drawn inside about 28..228)

// A lantern hung from the crooked iron arch of the town gate.
function welcome() {
	let b = glow(128, 118, 116, C.candle, "wg", 0.5);
	// a warm pool on the cobbles
	b += `<ellipse cx="128" cy="222" rx="74" ry="14" fill="${C.candle}" opacity="0.28"/>`;
	// gate posts with pointed caps
	const post = (x0, x1, lean) => {
		const pts = rough([[x0, 220], [x0 + lean, 96], [x1 + lean, 92], [x1, 222]], x0, 1.2);
		return plated(polyPath(pts), C.nightRaised, { ink: 11 }) +
			inked(polyPath([[x0 + lean - 3, 96], [(x0 + x1) / 2 + lean, 62], [x1 + lean + 3, 92]]), C.nightLine, 9) +
			`<path d="M${fmt(x0 + 8 + lean * 0.6)} 120 L${fmt(x0 + 9)} 206" stroke="${C.nightLine}" stroke-width="5" stroke-linecap="round" opacity="0.8"/>`;
	};
	b += post(36, 66, -2) + post(190, 220, 3);
	// the arch: iron, a little crooked, ink-edged
	const arch = "M56 100 C58 44 112 30 130 34 C160 36 198 52 204 100";
	b += `<path d="${arch}" fill="none" stroke="${C.ink}" stroke-width="26" stroke-linecap="round"/>`;
	b += `<path d="${arch}" fill="none" stroke="${C.nightLine}" stroke-width="14" stroke-linecap="round"/>`;
	b += `<path d="M64 94 C70 56 112 42 130 44" fill="none" stroke="${C.moonText}" stroke-width="4" stroke-linecap="round" opacity="0.55"/>`;
	// chain and lantern
	b += `<path d="M130 40 L130 88" stroke="${C.ink}" stroke-width="12" stroke-linecap="round"/><path d="M130 40 L130 88" stroke="${C.nightLine}" stroke-width="5" stroke-linecap="round"/>`;
	b += inked(polyPath([[106, 100], [118, 86], [142, 86], [154, 100]]), C.candleDeep, 9); // cap
	b += inked(polyPath(rough([[110, 102], [150, 102], [146, 168], [114, 170]], 4, 1)), C.candle, 10); // glass
	b += `<path d="M130 104 L130 168" stroke="${C.ink}" stroke-width="5"/><path d="M112 134 L148 134" stroke="${C.ink}" stroke-width="5"/>`;
	b += flame(130, 140, 44, { lean: 4, seed: 3 });
	b += inked(polyPath([[106, 168], [154, 166], [148, 182], [112, 184]]), C.candleDeep, 9); // base
	b += spark(176, 78, 12, C.candleBright, 14) + spark(86, 128, 9, C.bone, 28);
	return b;
}

// A pumpkin on the doorstep of a hearth-lit cottage: carried all the way home.
function firstCapture() {
	let b = glow(128, 176, 120, C.candle, "cg", 0.5);
	// a crescent over the roof
	b += `<path d="M196 40 A26 26 0 1 0 214 86 A20 20 0 1 1 196 40 Z" fill="${C.teal}" stroke="${C.ink}" stroke-width="7" stroke-linejoin="round"/>`;
	// walls and a crooked roof
	const walls = rough([[44, 232], [48, 118], [212, 112], [214, 232]], 8, 1.4);
	b += plated(polyPath(walls), C.plumHaze, { ink: 11 });
	const roof = rough([[28, 124], [120, 46], [236, 118], [214, 130], [122, 74], [52, 134]], 9, 1.4);
	b += plated(polyPath(roof), C.ink, { ink: 9 });
	b += inked(polyPath(rough([[30, 126], [122, 50], [234, 118]], 10, 1)), "none", 6).replace('fill="none"', 'fill="none" opacity="0"');
	b += inked(polyPath([[170, 70], [170, 40], [194, 40], [194, 88]]), C.nightRaised, 8); // chimney
	b += `<path d="M182 34 C176 22 190 14 184 4" fill="none" stroke="${C.moonText}" stroke-width="6" stroke-linecap="round" opacity="0.5"/>`;
	// the hearth door: an arched opening full of firelight
	const door = "M92 232 L92 168 C92 134 164 134 164 168 L164 232 Z";
	b += `<path d="${door}" fill="${C.candle}" stroke="${C.ink}" stroke-width="11" stroke-linejoin="round"/>`;
	b += `<path d="M104 232 L104 172 C104 148 152 148 152 172 L152 232 Z" fill="${C.candleBright}" opacity="0.85"/>`;
	b += flame(128, 192, 48, { lean: -4, seed: 6 });
	// light spilling down the step
	b += `<path d="M92 232 L58 252 L198 252 L164 232 Z" fill="${C.candle}" opacity="0.32"/>`;
	// the pumpkin, set down on the step
	const lobe = (cx, rx, ry, rot) => `<ellipse cx="${cx}" cy="224" rx="${rx}" ry="${ry}" transform="rotate(${rot} ${cx} 224)" fill="${C.pumpkin}" stroke="${C.ink}" stroke-width="9"/>`;
	b += lobe(98, 26, 34, -10) + lobe(158, 26, 34, 10) + lobe(112, 28, 38, -4) + lobe(144, 28, 38, 4) + lobe(128, 28, 40, 0);
	b += `<path d="M128 188 C124 176 132 168 142 166" fill="none" stroke="${C.ink}" stroke-width="12" stroke-linecap="round"/><path d="M128 188 C124 176 132 168 142 166" fill="none" stroke="${C.tealInk}" stroke-width="6" stroke-linecap="round"/>`;
	b += `<path d="M112 216 L122 206 L128 218 L134 206 L144 216" fill="none" stroke="${C.candleBright}" stroke-width="6" stroke-linecap="round" stroke-linejoin="round"/>`;
	b += spark(52, 80, 11, C.candleBright, 20);
	return b;
}

// The Yard bell, rung: a big copper bell under a crooked beam.
function yardGraduate() {
	let b = glow(128, 138, 118, C.candle, "yg", 0.45);
	b += linearGrad("yb", C.candleBright, C.copper);
	// the frame: two posts and a beam
	b += plated(polyPath(rough([[40, 214], [44, 44], [62, 44], [60, 214]], 2, 1)), C.nightRaised, { ink: 10 });
	b += plated(polyPath(rough([[196, 214], [194, 46], [214, 44], [216, 214]], 3, 1)), C.nightRaised, { ink: 10 });
	b += plated(polyPath(rough([[30, 38], [226, 30], [228, 56], [32, 62]], 5, 1.2)), C.nightLine, { ink: 10 });
	// bell yoke
	b += inked(polyPath([[116, 56], [140, 54], [142, 78], [114, 80]]), C.ink, 7);
	// the bell: a dome flaring to a lip
	const bell = "M84 188 C86 150 96 92 128 80 C160 92 172 150 174 188 C186 192 190 202 184 210 L72 210 C66 202 70 192 84 188 Z";
	b += `<g transform="translate(5 7)"><path d="${bell}" fill="${C.shadow}" fill-opacity="0.9" stroke="${C.shadow}" stroke-opacity="0.9" stroke-width="11" stroke-linejoin="round"/></g>`;
	b += `<path d="${bell}" fill="url(#yb)" stroke="${C.ink}" stroke-width="11" stroke-linejoin="round"/>`;
	b += `<path d="M100 180 C102 146 108 114 124 98" fill="none" stroke="${C.bone}" stroke-width="9" stroke-linecap="round" opacity="0.8"/>`;
	b += `<path d="M76 200 L180 200" stroke="${C.candleDeep}" stroke-width="7" stroke-linecap="round"/>`;
	// clapper
	b += `<circle cx="128" cy="216" r="13" fill="${C.copper}" stroke="${C.ink}" stroke-width="9"/>`;
	// ring marks either side
	for (const sgn of [-1, 1]) {
		b += `<path d="M${128 + sgn * 62} 120 C${128 + sgn * 78} 134 ${128 + sgn * 78} 160 ${128 + sgn * 62} 174" fill="none" stroke="${C.candleBright}" stroke-width="7" stroke-linecap="round"/>`;
		b += `<path d="M${128 + sgn * 78} 106 C${128 + sgn * 100} 128 ${128 + sgn * 100} 166 ${128 + sgn * 78} 188" fill="none" stroke="${C.candle}" stroke-width="6" stroke-linecap="round" opacity="0.8"/>`;
	}
	b += spark(214, 96, 11, C.candleBright, 10) + spark(46, 108, 9, C.bone, 30);
	return b;
}

// Ten monster silhouettes on one bench, eyes lit. `kind` picks the head's top; the body is a
// shared set of shoulders. (cx, base) is the bottom centre; `s` scales the figure.
function figure(kind, cx, base, s, seed) {
	const P = (pts) => pts.map(([x, y]) => [cx + x * s, base + y * s]);
	let b = "";
	const dark = C.ink;
	const edge = C.plumHaze;
	const shape = (pts, fill = dark, smooth = false) =>
		`<path d="${smooth ? smoothPath(P(pts), true, 0.5) : polyPath(P(pts))}" fill="${fill}" stroke="${edge}" stroke-width="${3 * s}" stroke-linejoin="round"/>`;
	// shoulders
	b += shape([[-20, 0], [-18, -16], [-8, -24], [8, -24], [18, -16], [20, 0]]);
	const eye = (x, y, r = 2.6) => `<ellipse cx="${fmt(cx + x * s)}" cy="${fmt(base + y * s)}" rx="${fmt(r * s)}" ry="${fmt(r * 1.25 * s)}" fill="${C.candleBright}"/>`;
	const head = (pts) => shape(pts, dark, true);
	switch (kind) {
		case "werewolf":
			b += head([[-15, -26], [-17, -44], [-9, -52], [-4, -46], [4, -46], [9, -52], [17, -44], [15, -26]]);
			b += shape([[-6, -30], [0, -26], [6, -30], [0, -37]], dark);
			b += eye(-7, -40) + eye(7, -40);
			break;
		case "witch":
			b += head([[-13, -26], [-13, -42], [13, -42], [13, -26]]);
			b += shape([[-22, -41], [-4, -47], [-2, -72], [6, -48], [22, -41], [0, -36]]);
			b += eye(-6, -34) + eye(6, -34);
			break;
		case "ghost":
			b += head([[-17, -22], [-19, -44], [-8, -58], [8, -58], [19, -44], [17, -22]]);
			b += `<ellipse cx="${fmt(cx - 7 * s)}" cy="${fmt(base - 42 * s)}" rx="${fmt(3.6 * s)}" ry="${fmt(5.5 * s)}" fill="${C.candleBright}"/><ellipse cx="${fmt(cx + 7 * s)}" cy="${fmt(base - 42 * s)}" rx="${fmt(3.6 * s)}" ry="${fmt(5.5 * s)}" fill="${C.candleBright}"/>`;
			break;
		case "skeleton":
			b += head([[-14, -28], [-17, -44], [-9, -55], [9, -55], [17, -44], [14, -28], [8, -28], [4, -32], [-4, -32], [-8, -28]]);
			b += eye(-7, -43, 3.2) + eye(7, -43, 3.2);
			break;
		case "vampire":
			b += shape([[-22, -10], [-12, -34], [-6, -22], [6, -22], [12, -34], [22, -10]]);
			b += head([[-12, -26], [-13, -44], [-4, -54], [2, -50], [12, -44], [12, -26]]);
			b += eye(-5, -38) + eye(5, -38);
			break;
		case "mummy":
			b += head([[-14, -26], [-15, -45], [-8, -54], [8, -54], [15, -45], [14, -26]]);
			for (const y of [-34, -41, -48]) b += `<path d="M${fmt(cx - 14 * s)} ${fmt(base + y * s)} L${fmt(cx + 14 * s)} ${fmt(base + (y - 4) * s)}" stroke="${C.paperShade}" stroke-width="${fmt(2.4 * s)}" opacity="0.8"/>`;
			b += eye(-5, -40, 2.2) + eye(6, -41, 2.2);
			break;
		case "patchwork":
			b += head([[-15, -26], [-15, -52], [15, -52], [15, -26]]);
			b += `<path d="M${fmt(cx - 15 * s)} ${fmt(base - 44 * s)} L${fmt(cx + 15 * s)} ${fmt(base - 40 * s)}" stroke="${C.paperShade}" stroke-width="${fmt(2 * s)}" stroke-dasharray="${fmt(3 * s)} ${fmt(2.4 * s)}"/>`;
			b += `<rect x="${fmt(cx - 19 * s)}" y="${fmt(base - 38 * s)}" width="${fmt(5 * s)}" height="${fmt(5 * s)}" fill="${C.locked}"/><rect x="${fmt(cx + 14 * s)}" y="${fmt(base - 38 * s)}" width="${fmt(5 * s)}" height="${fmt(5 * s)}" fill="${C.locked}"/>`;
			b += eye(-6, -36) + eye(7, -34, 2);
			break;
		case "scarecrow":
			b += head([[-12, -26], [-13, -44], [13, -44], [12, -26]]);
			b += shape([[-26, -43], [-12, -48], [-8, -62], [8, -62], [12, -48], [26, -43], [0, -39]]);
			b += eye(-5, -34, 2.2) + eye(5, -34, 2.2);
			break;
		case "gargoyle":
			b += head([[-15, -26], [-16, -46], [-9, -52], [9, -52], [16, -46], [15, -26]]);
			b += shape([[-14, -48], [-22, -66], [-8, -54]]) + shape([[14, -48], [22, -66], [8, -54]]);
			b += eye(-6, -40) + eye(6, -40);
			break;
		default: // slime
			b += head([[-19, -20], [-20, -38], [-10, -54], [8, -56], [19, -40], [20, -20]]);
			b += eye(-6, -38, 3) + eye(6, -38, 3);
			b += `<path d="M${fmt(cx - 12 * s)} ${fmt(base - 20 * s)} q ${fmt(-2 * s)} ${fmt(8 * s)} 0 ${fmt(12 * s)}" stroke="${edge}" stroke-width="${fmt(3 * s)}" stroke-linecap="round" fill="none"/>`;
	}
	return b;
}

function allTen() {
	let b = glow(128, 118, 118, C.candle, "ag", 0.4);
	// a warm moon-disc to set the dark silhouettes against
	b += `<circle cx="128" cy="112" r="94" fill="${C.paper}" stroke="${C.ink}" stroke-width="9"/>`;
	b += `<circle cx="128" cy="112" r="94" fill="${C.candle}" opacity="0.28"/>`;
	const back = ["werewolf", "witch", "ghost", "skeleton", "vampire"];
	const front = ["mummy", "patchwork", "scarecrow", "gargoyle", "slime"];
	back.forEach((k, i) => (b += figure(k, 44 + i * 42, 150, 0.95, i)));
	front.forEach((k, i) => (b += figure(k, 44 + i * 42, 196, 1.12, i + 5)));
	// the bench: a plank on two legs, in front of the lower row
	b += plated(polyPath(rough([[18, 196], [238, 190], [240, 214], [20, 220]], 7, 1.2)), "#7A5A44", { ink: 10 });
	b += `<path d="M30 204 L226 200" stroke="#A47C5E" stroke-width="4" stroke-linecap="round" opacity="0.7"/>`;
	b += inked(polyPath([[38, 218], [38, 244], [56, 244], [56, 218]]), "#7A5A44", 8);
	b += inked(polyPath([[200, 214], [200, 244], [218, 244], [218, 214]]), "#7A5A44", 8);
	b += spark(224, 46, 10, C.candleBright, 16) + spark(32, 52, 8, C.bone, 28);
	return b;
}

// ---------------------------------------------------------------------------------------------
// The eight badges

const BADGES = [
	{ key: "welcome", accent: C.candle, motif: welcome },
	{ key: "first_keep", accent: C.pumpkin, motif: () => reuse("first_keep") },
	{ key: "first_win", accent: C.candleBright, motif: () => reuse("first_win") },
	{ key: "first_capture", accent: C.amber, motif: firstCapture },
	{ key: "yard_graduate", accent: C.teal, motif: yardGraduate },
	{ key: "level_ten", accent: "#8FB4F0", motif: () => reuse("level_up") },
	{ key: "first_mastery", accent: C.candleBright, motif: () => reuse("mastery_candle") },
	{ key: "all_ten", accent: C.copper, motif: allTen },
];

// The token: full-bleed night (the corners are ink, Roblox crops to a circle), a coloured rim band,
// a carved inner ink line, then the motif centred.
function badgeSvg({ key, accent, motif }) {
	const half = SIZE / 2;
	const offset = half - 128 * SCALE;
	let b = `<defs><radialGradient id="bg-${key}" cx="0.5" cy="0.42" r="0.7"><stop offset="0" stop-color="${C.plumHaze}"/><stop offset="0.55" stop-color="${C.nightSurface}"/><stop offset="1" stop-color="${C.night}"/></radialGradient></defs>`;
	b += `<rect width="${SIZE}" height="${SIZE}" fill="${C.ink}"/>`;
	b += `<circle cx="${half}" cy="${half}" r="254" fill="url(#bg-${key})"/>`;
	b += `<circle cx="${half}" cy="${half}" r="244" fill="none" stroke="${accent}" stroke-width="14"/>`;
	b += `<circle cx="${half}" cy="${half}" r="251" fill="none" stroke="${C.ink}" stroke-width="6"/>`;
	b += `<circle cx="${half}" cy="${half}" r="233" fill="none" stroke="${C.ink}" stroke-width="4"/>`;
	b += `<circle cx="${half}" cy="${half}" r="226" fill="none" stroke="${accent}" stroke-width="2" opacity="0.35"/>`;
	b += `<g transform="translate(${fmt(offset)} ${fmt(offset)}) scale(${SCALE})">${motif()}</g>`;
	return `<svg xmlns="http://www.w3.org/2000/svg" width="${SIZE}" height="${SIZE}" viewBox="0 0 ${SIZE} ${SIZE}"><title>${key}</title>${b}</svg>`;
}

// ---------------------------------------------------------------------------------------------
// Review sheet: all eight at 512, then at 150 inside circles on night and on paper.

function sheetSvg(svgs) {
	const pad = 32;
	const cols = 4;
	const width = cols * SIZE + (cols + 1) * pad;
	const rows512 = 2;
	const y150 = pad + rows512 * (SIZE + pad);
	const small = 150;
	const stripH = small + 2 * pad;
	const height = y150 + 2 * stripH;
	let s = `<rect width="${width}" height="${height}" fill="${C.shadow}"/>`;
	const nest = (svg, x, y, w, clipId) => {
		const inner = svg.replace(/<svg[^>]*>/, `<svg x="${x}" y="${y}" width="${w}" height="${w}" viewBox="0 0 ${SIZE} ${SIZE}">`);
		if (!clipId) return inner;
		return `<clipPath id="${clipId}"><circle cx="${x + w / 2}" cy="${y + w / 2}" r="${w / 2}"/></clipPath><g clip-path="url(#${clipId})">${inner}</g>`;
	};
	svgs.forEach((svg, i) => {
		const x = pad + (i % cols) * (SIZE + pad);
		const y = pad + Math.floor(i / cols) * (SIZE + pad);
		s += nest(svg, x, y, SIZE, `c512-${i}`);
	});
	// two strips of 150 px circles: on night, then on paper
	s += `<rect x="0" y="${y150 - pad / 2}" width="${width}" height="${stripH}" fill="${C.night}"/>`;
	s += `<rect x="0" y="${y150 - pad / 2 + stripH}" width="${width}" height="${stripH}" fill="${C.paper}"/>`;
	const gap = (width - 8 * small) / 9;
	svgs.forEach((svg, i) => {
		const x = gap + i * (small + gap);
		s += nest(svg, x, y150, small, `c150a-${i}`);
		s += nest(svg, x, y150 + stripH, small, `c150b-${i}`);
	});
	return { svg: `<svg xmlns="http://www.w3.org/2000/svg" width="${width}" height="${height}" viewBox="0 0 ${width} ${height}">${s}</svg>`, width, height };
}

async function main() {
	await open();
	try {
		const svgs = [];
		for (const badge of BADGES) {
			const svg = badgeSvg(badge);
			svgs.push(svg);
			await svgToPng(svg, SIZE, SIZE, join(OUT, `${badge.key}_512.png`));
			console.log(`wrote ${badge.key}_512.png`);
		}
		const sheet = sheetSvg(svgs);
		await svgToPng(sheet.svg, sheet.width, sheet.height, join(OUT, "review_sheet.png"));
		console.log(`wrote review_sheet.png (${sheet.width}x${sheet.height})`);
	} finally {
		await close();
	}
}

await main();
