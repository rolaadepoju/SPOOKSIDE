// Shared drawing kit for SPOOKSIDE launch art: palette, candle, flame, glow, Curl stroke,
// sparkle, crescent and carved eye. Every set (badges, Ranked support, progression) draws from
// these so the pieces read as one family.

import { blob, DEG, flamePath, fmt, jitter, polyPath, smoothPath, subdivide, transform } from "./shapes.mjs";

// Midnight Paper & Ink tokens (docs/ui/UI_TOKENS_V1.md)
export const C = {
	ink: "#1B1626",
	shadow: "#0E1018",
	night: "#151827",
	nightSurface: "#1E2336",
	nightRaised: "#2A3048",
	nightLine: "#3A4260",
	bone: "#F3E9D6",
	paper: "#EFE3CA",
	paperShade: "#D9C9A8",
	moonText: "#B9C0D8",
	candle: "#F6C55E",
	candleBright: "#FFE29A",
	candleDeep: "#C98E2A",
	teal: "#5BB8B0",
	tealInk: "#1F6E69",
	tealDeep: "#13283A",
	plumHaze: "#3B2552",
	plumDeep: "#24162F",
	locked: "#5C5568",
	silver: "#C9CFE0",
	copper: "#D08A45",
	amber: "#F0A040",
	pumpkin: "#F27A1F",
};

// ---------------------------------------------------------------------------------------------
// Motif pieces

// A crooked candle. (cx, base) is the bottom centre. Returns svg.
export function candle(cx, base, w, h, { lean = -4, wax = C.bone, waxShade = C.paperShade, lit = true, small = false, seed = 7, flameH } = {}) {
	const hw = w / 2;
	const top = base - h;
	const body = [
		[cx - hw, base],
		[cx - hw + 2, top + 10],
		[cx - hw * 0.5, top + 2],
		[cx, top + 8],
		[cx + hw * 0.55, top],
		[cx + hw, top + 6],
		[cx + hw - 1, base],
	];
	const pts = transform(jitter(subdivide(body, 8), small ? 0.6 : 1.1, seed), { rot: lean, ox: cx, oy: base });
	const tip = transform([[cx + 2, top - 4]], { rot: lean, ox: cx, oy: base })[0];
	let s = "";
	s += `<path d="${polyPath(pts)}" fill="${wax}" stroke="${C.ink}" stroke-width="${small ? 14 : 10}" stroke-linejoin="round"/>`;
	if (!small) {
		// a painted shade down the right side, and one drip
		const shade = transform(
			[
				[cx + hw * 0.25, top + 12],
				[cx + hw - 4, top + 10],
				[cx + hw - 5, base - 4],
				[cx + hw * 0.4, base - 4],
			],
			{ rot: lean, ox: cx, oy: base },
		);
		s += `<path d="${polyPath(shade)}" fill="${waxShade}" opacity="0.8"/>`;
		const drip = transform(
			[
				[cx - hw * 0.55, top + 6],
				[cx - hw * 0.55, top + h * 0.34],
				[cx - hw * 0.3, top + h * 0.38],
				[cx - hw * 0.25, top + 6],
			],
			{ rot: lean, ox: cx, oy: base },
		);
		s += `<path d="${smoothPath(drip, true, 0.6)}" fill="${wax}" stroke="${C.ink}" stroke-width="5" stroke-linejoin="round"/>`;
	}
	// wick
	const wickTop = [tip[0] + 3, tip[1] - (small ? 12 : 16)];
	s += `<path d="M${fmt(tip[0])} ${fmt(tip[1] + 6)} Q${fmt(tip[0] - 4)} ${fmt(tip[1] - 6)} ${fmt(wickTop[0])} ${fmt(wickTop[1])}" fill="none" stroke="${C.ink}" stroke-width="${small ? 10 : 7}" stroke-linecap="round"/>`;
	if (lit) s += flame(wickTop[0] + 2, wickTop[1] - (flameH ?? h * 0.42) * 0.36, flameH ?? h * 0.42, { small, seed });
	return s;
}

export function flame(cx, cy, h, { small = false, seed = 5, lean = 6, color = C.candle, core = C.candleBright } = {}) {
	let s = `<path d="${flamePath(cx, cy, h, { lean, seed })}" fill="${color}" stroke="${C.ink}" stroke-width="${small ? 13 : 9}" stroke-linejoin="round"/>`;
	s += `<path d="${flamePath(cx - 1, cy + h * 0.16, h * 0.52, { lean, seed: seed + 1, curl: 0.4 })}" fill="${core}"/>`;
	return s;
}

export function glow(cx, cy, r, color, id, opacity = 0.75) {
	return (
		`<defs><radialGradient id="${id}"><stop offset="0" stop-color="${color}" stop-opacity="${opacity}"/>` +
		`<stop offset="0.45" stop-color="${color}" stop-opacity="${opacity * 0.35}"/><stop offset="1" stop-color="${color}" stop-opacity="0"/></radialGradient></defs>` +
		`<circle cx="${cx}" cy="${cy}" r="${r}" fill="url(#${id})"/>`
	);
}

export function curlStroke(pts, width, color, { ink = true, small = false } = {}) {
	const d = smoothPath(pts, false);
	let s = "";
	if (ink) s += `<path d="${d}" fill="none" stroke="${C.ink}" stroke-width="${width + (small ? 16 : 12)}" stroke-linecap="round" stroke-linejoin="round"/>`;
	s += `<path d="${d}" fill="none" stroke="${color}" stroke-width="${width}" stroke-linecap="round" stroke-linejoin="round"/>`;
	return s;
}

// A sparkle: a soft four-point crooked star.
export function spark(cx, cy, r, color, rot = 12) {
	const pts = [];
	for (let i = 0; i < 8; i++) {
		const a = (i / 8) * Math.PI * 2 + rot * DEG;
		const rr = i % 2 === 0 ? r : r * 0.32;
		pts.push([cx + Math.cos(a) * rr, cy + Math.sin(a) * rr]);
	}
	return `<path d="${smoothPath(pts, true, 0.5)}" fill="${color}" stroke="${C.ink}" stroke-width="6" stroke-linejoin="round"/>`;
}

// A crescent: circle A minus circle B, as exact arcs. `dir` is where the bite comes from (deg).
export function crescentPath(cx, cy, r, { bite = 0.8, dist = 0.5, dir = -20 } = {}) {
	const rb = r * bite;
	const d = r * dist;
	const x = (d * d + r * r - rb * rb) / (2 * d);
	const h = Math.sqrt(Math.max(0, r * r - x * x));
	const [p1, p2] = transform([[x, h], [x, -h]], { rot: dir, dx: cx, dy: cy });
	return `M${fmt(p1[0])} ${fmt(p1[1])} A${fmt(r)} ${fmt(r)} 0 1 1 ${fmt(p2[0])} ${fmt(p2[1])} A${fmt(rb)} ${fmt(rb)} 0 0 0 ${fmt(p1[0])} ${fmt(p1[1])} Z`;
}

// A carved eye: almond opening glowing from inside, a dark pupil.
export function carvedEye(cx, cy, w, h, { glowColor, pupil = C.ink, small = false, tilt = -6 } = {}) {
	const pts = [];
	for (let i = 0; i < 48; i++) {
		const t = (i / 48) * Math.PI * 2;
		const x = Math.cos(t) * w;
		const y = Math.sin(t) * h * (Math.sin(t) < 0 ? 1.08 : 0.82) * Math.abs(Math.cos(t * 0.5)) ** 0 * (1 - 0.35 * Math.abs(Math.cos(t)) ** 3);
		pts.push([x, y]);
	}
	const almond = transform(pts, { dx: cx, dy: cy, rot: tilt });
	let s = `<path d="${smoothPath(almond)}" fill="${glowColor}" stroke="${C.ink}" stroke-width="${small ? 16 : 12}" stroke-linejoin="round"/>`;
	// pupil: a fat crescent-ish dark lozenge, slightly off centre (it's looking at you)
	const pp = blob(cx + w * 0.08, cy + h * 0.06, h * 0.52, h * 0.7, { seed: 9, wob: 0.03, lean: tilt });
	s += `<path d="${smoothPath(pp)}" fill="${pupil}"/>`;
	if (!small) s += `<ellipse cx="${cx - w * 0.04}" cy="${cy - h * 0.28}" rx="${h * 0.16}" ry="${h * 0.12}" fill="${C.bone}" opacity="0.9"/>`;
	return s;
}

