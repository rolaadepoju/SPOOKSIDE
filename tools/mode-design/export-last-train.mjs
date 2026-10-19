// PLANNING TOOL. Runs the real Last Train layout (src/shared/Maps/LastTrain) through the Luau CLI
// and prints, as JSON: the layout boxes, the Capture route graph with edge lengths and widths
// measured on the collision grid, the Capture report (route times, independent routes, spawn
// timings, sightlines) and the node list. tools/mode-design/maps.mjs reads the committed output
// (lib/last-train-graph.json); docs/maps/LAST_TRAIN.md quotes it.
//
//   node tools/mode-design/export-last-train.mjs            # print
//   node tools/mode-design/export-last-train.mjs --write    # refresh lib/last-train-graph.json
//   node tools/mode-design/export-last-train.mjs --check    # exit 1 when the committed file is stale

import { execFileSync } from "node:child_process";
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { buildBundle } from "../tests/luau-bundle.mjs";

const here = dirname(fileURLToPath(import.meta.url));
const target = join(here, "lib", "last-train-graph.json");

const epilogue = String.raw`
local function req(path) return require(byPath[path]) end
local Layout = req("ReplicatedStorage/Shared/Maps/LastTrain/Layout")
local Analysis = req("ReplicatedStorage/Shared/Maps/LastTrain/Analysis")
local Config = req("ReplicatedStorage/Shared/Gameplay/Config")

local function enc(v)
	local t = type(v)
	if t == "number" then
		if v ~= v or v == math.huge or v == -math.huge then return "null" end
		return string.format("%.4g", v)
	elseif t == "boolean" then return tostring(v)
	elseif t == "string" then return '"' .. v .. '"'
	elseif t == "table" then
		if #v > 0 or next(v) == nil then
			local out = {}
			for _, x in v do table.insert(out, enc(x)) end
			return "[" .. table.concat(out, ",") .. "]"
		end
		local keys = {}
		for k in v do table.insert(keys, k) end
		table.sort(keys)
		local out = {}
		for _, k in keys do table.insert(out, '"' .. k .. '":' .. enc(v[k])) end
		return "{" .. table.concat(out, ",") .. "}"
	end
	return "null"
end

local grid = Analysis.grid(Layout)
local okReport, report = pcall(Analysis.capture, Layout, Config.WALK_SPEED, grid)
if not okReport then report = { error = tostring(report) } end
local boxes = {}
for _, b in Layout.boxes do
	table.insert(boxes, { id = b.id, kind = b.kind, x = b.center.x, y = b.center.y, z = b.center.z, sx = b.size.x, sy = b.size.y, sz = b.size.z, yaw = b.yaw or 0, shape = b.shape or "box", asset = b.asset, partOf = b.partOf, scale = b.scale })
end
local spawns = {}
for _, s in Layout.spawns do table.insert(spawns, { id = s.id, x = s.position.x, z = s.position.z, group = s.group }) end
for _, s in Layout.capture.spawns do table.insert(spawns, { id = s.id, x = s.position.x, z = s.position.z, group = s.group }) end
local lanterns = {}
for _, l in Layout.lanterns do table.insert(lanterns, { id = l.id, x = l.position.x, z = l.position.z }) end
local Dressing = req("ReplicatedStorage/Shared/Maps/LastTrain/Dressing")
local dressing = {}
for _, d in Dressing.items do table.insert(dressing, { asset = d.asset, x = d.x, z = d.z, y = d.y or 0, yaw = d.yaw or 0, scale = d.scale, tier = d.tier, district = d.district }) end
local nodes = {}
for _, n in Layout.capture.graph.nodes do table.insert(nodes, { id = n.id, x = n.x, z = n.z, y = n.y or 0 }) end
local rows = {}
for z = 0, grid.h - 1 do
	local row = {}
	for x = 0, grid.w - 1 do
		local c = grid.clear[z * grid.w + x + 1]
		table.insert(row, string.char(48 + math.min(40, math.floor(c))))
	end
	table.insert(rows, table.concat(row))
end
print("@@GRID " .. grid.w .. " " .. grid.h .. " " .. grid.minX .. " " .. grid.minZ .. " " .. grid.cell)
for _, row in rows do print("@@ROW " .. row) end
print("@@JSON " .. enc({
	walkSpeed = Config.WALK_SPEED,
	report = report,
	nodes = nodes,
	edges = (function() local ok, e = pcall(Analysis.measureGraph, Layout, grid) if ok then return e end return { { error = tostring(e) } } end)(),
	teams = Layout.capture.graph.teams,
	boxes = boxes,
	dressing = dressing,
	spawns = spawns,
	lanterns = lanterns,
	homes = Layout.capture.homes,
	bounds = Layout.bounds,
}))
`;

const { source } = buildBundle({ epilogue });
const dir = join(tmpdir(), `spookside-last-train-${process.pid}`);
mkdirSync(dir, { recursive: true });
const bundle = join(dir, "bundle.luau");
writeFileSync(bundle, source);
let stdout;
try {
	stdout = execFileSync(process.env.LUAU ?? "luau", [bundle], {
		encoding: "utf8",
		maxBuffer: 1 << 26,
	});
} catch (error) {
	process.stdout.write(error.stdout ?? "");
	process.stderr.write(error.stderr ?? String(error));
	process.exit(1);
}
const line = stdout.split("\n").find((l) => l.startsWith("@@JSON "));
if (!line) {
	console.error(stdout);
	throw new Error("the Luau export printed no JSON");
}
const data = JSON.parse(line.slice(7));
if (process.env.LT_GRID) {
	const lines = stdout.split("\n");
	const head = lines
		.find((l) => l.startsWith("@@GRID "))
		.split(" ")
		.slice(1)
		.map(Number);
	data.grid = {
		w: head[0],
		h: head[1],
		minX: head[2],
		minZ: head[3],
		cell: head[4],
		rows: lines.filter((l) => l.startsWith("@@ROW ")).map((l) => l.slice(6).trimEnd()),
	};
}
const text = JSON.stringify(data, null, 1) + "\n";
const args = process.argv.slice(2);
if (args.includes("--write")) {
	writeFileSync(target, text);
	console.log(`wrote ${target}`);
} else if (args.includes("--check")) {
	let current = "";
	try {
		current = readFileSync(target, "utf8");
	} catch {
		// missing file counts as stale
	}
	if (current !== text) {
		console.error(
			"lib/last-train-graph.json is stale: run node tools/mode-design/export-last-train.mjs --write"
		);
		process.exit(1);
	}
	console.log("last-train-graph.json is current");
} else {
	process.stdout.write(text);
}
