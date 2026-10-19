// REVIEW TOOL. Rasterises the Last Train layout (boxes, spawns, lanterns, route graph) to a PNG
// and an SVG, from the same Luau export the planning checks use.
//   node tools/mode-design/render-last-train.mjs [--png out.png] [--svg out.svg] [--scale 4]

import { execFileSync } from "node:child_process";
import { writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { deflateSync } from "node:zlib";

const here = dirname(fileURLToPath(import.meta.url));
const args = process.argv.slice(2);
const flag = (name, fallback) => {
	const i = args.indexOf(name);
	return i >= 0 ? args[i + 1] : fallback;
};
const scale = Number(flag("--scale", 4));
const data = JSON.parse(
	execFileSync("node", [join(here, "export-last-train.mjs")], { encoding: "utf8", maxBuffer: 1 << 28, env: { ...process.env, LT_GRID: "1" } })
);

const X0 = -190;
const X1 = 190;
const Z0 = -124;
const Z1 = 124;
const W = Math.round((X1 - X0) * scale);
const H = Math.round((Z1 - Z0) * scale);
const px = (x) => (x - X0) * scale;
const pz = (z) => (z - Z0) * scale;

const COLORS = {
	solid: [96, 84, 132],
	cover: [150, 120, 96],
	walkable: [70, 120, 112],
	ramp: [92, 160, 140],
	decor: [52, 48, 70],
	boundary: [40, 36, 54],
};

const buf = new Uint8Array(W * H * 3);
for (let i = 0; i < W * H; i++) {
	buf[i * 3] = 22;
	buf[i * 3 + 1] = 20;
	buf[i * 3 + 2] = 34;
}
function set(x, y, c) {
	if (x < 0 || y < 0 || x >= W || y >= H) return;
	const i = (y * W + x) * 3;
	buf[i] = c[0];
	buf[i + 1] = c[1];
	buf[i + 2] = c[2];
}
function inside(box, wx, wz) {
	const a = (box.yaw * Math.PI) / 180;
	const dx = wx - box.x;
	const dz = wz - box.z;
	const lx = dx * Math.cos(a) - dz * Math.sin(a);
	const lz = dx * Math.sin(a) + dz * Math.cos(a);
	if (box.shape === "cylinder") {
		const r = Math.max(box.sx, box.sz) / 2;
		return lx * lx + lz * lz <= r * r;
	}
	return Math.abs(lx) <= box.sx / 2 && Math.abs(lz) <= box.sz / 2;
}
if (data.grid && flag("--heat", "")) {
	const g = data.grid;
	const limit = Number(flag("--heat", 7));
	for (let y = 0; y < H; y++) {
		for (let x = 0; x < W; x++) {
			const wx = X0 + (x + 0.5) / scale;
			const wz = Z0 + (y + 0.5) / scale;
			const cx = Math.floor((wx - g.minX) / g.cell);
			const cz = Math.floor((wz - g.minZ) / g.cell);
			const ch = g.rows[cz]?.[cx];
			if (!ch) continue;
			const c = ch.charCodeAt(0) - 48;
			if (c >= 1 && c < limit) set(x, y, [120 - c * 8, 40, 40]);
			else if (c >= limit) set(x, y, [30, 34, 52]);
		}
	}
}
const order = ["boundary", "decor", "walkable", "ramp", "solid", "cover"];
const boxes = [...data.boxes].sort((a, b) => order.indexOf(a.kind) - order.indexOf(b.kind));
for (const box of boxes) {
	if (box.kind === "boundary") continue;
	const reach = Math.hypot(box.sx, box.sz) / 2;
	const color = COLORS[box.kind];
	const shade = box.kind === "solid" || box.kind === "cover" ? Math.min(1.25, 0.8 + box.y / 40) : 1;
	const c = color.map((v) => Math.min(255, Math.round(v * shade)));
	for (let y = Math.floor(pz(box.z - reach)); y <= Math.ceil(pz(box.z + reach)); y++) {
		for (let x = Math.floor(px(box.x - reach)); x <= Math.ceil(px(box.x + reach)); x++) {
			if (inside(box, X0 + (x + 0.5) / scale, Z0 + (y + 0.5) / scale)) set(x, y, c);
		}
	}
}
function dot(x, z, r, c) {
	for (let dy = -r; dy <= r; dy++)
		for (let dx = -r; dx <= r; dx++)
			if (dx * dx + dy * dy <= r * r) set(Math.round(px(x)) + dx, Math.round(pz(z)) + dy, c);
}
function line(a, b, c) {
	const n = Math.ceil(Math.hypot(b.x - a.x, b.z - a.z) * scale);
	for (let i = 0; i <= n; i++) {
		const t = i / n;
		set(Math.round(px(a.x + (b.x - a.x) * t)), Math.round(pz(a.z + (b.z - a.z) * t)), c);
	}
}
const nodes = Object.fromEntries(data.nodes.map((n) => [n.id, n]));
if (!flag("--no-graph", "")) {
	for (const e of data.edges) {
		if (!nodes[e.from]) continue;
		const c = e.raised ? [255, 220, 120] : e.kind === "main" ? [255, 255, 255] : [120, 200, 255];
		line(nodes[e.from], nodes[e.to], c);
	}
	for (const n of data.nodes) dot(n.x, n.z, 2, [255, 120, 160]);
}
if (flag("--routes", "")) {
	for (const route of data.report.routePaths ?? []) {
		const c = route.id === "main" ? [255, 255, 255] : [120, 220, 255];
		for (let i = 1; i < route.points.length; i++) line(route.points[i - 1], route.points[i], c);
	}
}
for (const s of data.spawns) dot(s.x, s.z, 2, s.group === "ffa" ? [255, 200, 80] : s.group === "teamA" ? [90, 220, 255] : [255, 140, 220]);
for (const l of data.lanterns) dot(l.x, l.z, 1, [255, 230, 150]);
for (const h of data.homes) dot(h.position.x, h.position.z, 4, [255, 150, 60]);
dot(0, 0, 4, [255, 150, 60]);

// SVG (the layout diagram in docs/maps/LAST_TRAIN.md)
const svgOut = flag("--svg", "");
if (svgOut) {
	const KIND = { solid: "#6a5c8c", cover: "#a07c60", walkable: "#3f7c72", ramp: "#5aa08c", decor: "#34304a" };
	const out = [];
	out.push(`<svg xmlns="http://www.w3.org/2000/svg" viewBox="${X0} ${Z0} ${X1 - X0} ${Z1 - Z0}" width="1520" height="992" font-family="monospace" font-size="5">`);
	out.push(`<rect x="${X0}" y="${Z0}" width="${X1 - X0}" height="${Z1 - Z0}" fill="#16142a"/>`);
	out.push(`<rect x="-180" y="-114" width="360" height="228" fill="#1d1b36" stroke="#5a4e80" stroke-width="0.6" stroke-dasharray="3 2"/>`);
	for (const b of boxes) {
		if (b.kind === "boundary" || b.kind === "decor") continue;
		const fill = KIND[b.kind];
		const op = b.kind === "walkable" || b.kind === "ramp" ? 0.8 : 1;
		if (b.shape === "cylinder") {
			out.push(`<circle cx="${b.x}" cy="${b.z}" r="${Math.max(b.sx, b.sz) / 2}" fill="${fill}" opacity="${op}"/>`);
		} else {
			out.push(`<rect x="${-b.sx / 2}" y="${-b.sz / 2}" width="${b.sx}" height="${b.sz}" fill="${fill}" opacity="${op}" transform="translate(${b.x} ${b.z}) rotate(${-b.yaw})"/>`);
		}
	}
	const colors = { main: "#ffffff", north_flank: "#7fdcff", south_flank: "#7fdcff" };
	for (const route of data.report.routePaths ?? []) {
		const pts = route.points.map((p) => `${p.x.toFixed(1)},${p.z.toFixed(1)}`).join(" ");
		out.push(`<polyline points="${pts}" fill="none" stroke="${colors[route.id] ?? "#fff"}" stroke-width="0.9" stroke-linejoin="round" opacity="0.85" ${route.id === "main" ? "" : 'stroke-dasharray="3 1.6"'}/>`);
	}
	for (const l of data.lanterns) out.push(`<circle cx="${l.x}" cy="${l.z}" r="1.1" fill="#ffe296"/>`);
	for (const sp of data.spawns) {
		const c = sp.group === "ffa" ? "#ffc850" : sp.group === "teamA" ? "#5adcff" : "#ff8cdc";
		out.push(`<circle cx="${sp.x}" cy="${sp.z}" r="1.6" fill="${c}"/>`);
	}
	out.push(`<circle cx="0" cy="0" r="3" fill="#ff963c"/>`);
	for (const h of data.homes) out.push(`<circle cx="${h.position.x}" cy="${h.position.z}" r="3.4" fill="#ff963c" stroke="#fff" stroke-width="0.5"/>`);
	const label = (x, z, text) => out.push(`<text x="${x}" y="${z}" fill="#e8e2ff" text-anchor="middle" font-size="6">${text}</text>`);
	label(-146, -28, "DEPOT A / HEARTH 1 (Moon)");
	label(146, 33, "DEPOT B / HEARTH 2 (Bone)");
	label(0, 38, "TURNTABLE HUB: Keep pumpkin");
	label(-114, 27, "PLATFORM A");
	label(114, -22, "PLATFORM B");
	label(-150, -104, "ENGINE SHED POD  (teamA 4)");
	label(-150, 106, "TICKET YARD POD  (teamA 4)");
	label(150, 106, "ENGINE SHED POD  (teamB 4)");
	label(150, -104, "TICKET YARD POD  (teamB 4)");
	label(-88, -98, "COAL YARD");
	label(88, 100, "COAL YARD");
	label(88, -98, "WATER TOWER");
	label(-88, 100, "WATER TOWER");
	label(0, -48, "ENGINE");
	label(0, 54, "TENDER");
	label(-50, 12, "GANTRY RAMP");
	label(50, -8, "GANTRY RAMP");
	label(0, -121, "N flank route (cyan, dashed)");
	label(0, 121, "S flank route (cyan, dashed)");
	label(-90, 3, "ticket office");
	label(90, 3, "ticket office");
	out.push("</svg>");
	writeFileSync(svgOut, out.join("\n"));
	console.log(`wrote ${svgOut}`);
}

// PNG
function crc32(b) {
	let c;
	let crc = ~0;
	for (let n = 0; n < b.length; n++) {
		c = (crc ^ b[n]) & 0xff;
		for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
		crc = (crc >>> 8) ^ c;
	}
	return ~crc >>> 0;
}
function chunk(type, body) {
	const len = Buffer.alloc(4);
	len.writeUInt32BE(body.length);
	const t = Buffer.from(type);
	const crc = Buffer.alloc(4);
	crc.writeUInt32BE(crc32(Buffer.concat([t, body])));
	return Buffer.concat([len, t, body, crc]);
}
const raw = Buffer.alloc((W * 3 + 1) * H);
for (let y = 0; y < H; y++) {
	raw[y * (W * 3 + 1)] = 0;
	Buffer.from(buf.buffer, y * W * 3, W * 3).copy(raw, y * (W * 3 + 1) + 1);
}
const ihdr = Buffer.alloc(13);
ihdr.writeUInt32BE(W, 0);
ihdr.writeUInt32BE(H, 4);
ihdr[8] = 8;
ihdr[9] = 2;
const png = Buffer.concat([
	Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]),
	chunk("IHDR", ihdr),
	chunk("IDAT", deflateSync(raw)),
	chunk("IEND", Buffer.alloc(0)),
]);
const pngOut = flag("--png", join(here, "..", "..", "tmp-last-train.png"));
writeFileSync(pngOut, png);
console.log(`wrote ${pngOut} (${W}x${H})`);
if (data.report.error) console.log("REPORT ERROR:", data.report.error);
