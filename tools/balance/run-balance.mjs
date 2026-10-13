// SPOOKSIDE balance simulator runner.
//
// Bundles the production modules (the same virtual DataModel the specs use) with the simulator in
// tools/balance/sim and runs one scenario with the Luau CLI. A preset (tools/balance/presets/*.luau)
// replaces Economy domain values INSIDE THIS BUNDLE ONLY; production always has one config.
//
// Usage:
//   node tools/balance/run-balance.mjs [--scenario all|config|archetypes|abuse|population|ranked|rewards]
//                                      [--preset production|<name>] [--players N] [--days D] [--seed S]
//   node tools/balance/run-balance.mjs --report     (runs the report set and writes docs/balance/BALANCE_REPORT.md)
//
// Output: tools/balance/output/<preset>/<scenario>.json (gitignored). Deterministic: the same
// code, preset, seed and sizes always give byte-identical output.

import { execFileSync } from "node:child_process";
import { existsSync, mkdirSync, readdirSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { buildBundle, luaString, root } from "../tests/luau-bundle.mjs";

const SCENARIOS = ["config", "rewards", "archetypes", "abuse", "population", "ranked"];

export function parseArgs(argv) {
	const args = { scenario: "all", preset: "production" };
	for (let i = 0; i < argv.length; i++) {
		const key = argv[i];
		if (!key.startsWith("--")) continue;
		const name = key.slice(2);
		const next = argv[i + 1];
		if (next === undefined || next.startsWith("--")) {
			args[name] = true;
		} else {
			args[name] = /^-?\d+(\.\d+)?$/.test(next) ? Number(next) : next;
			i++;
		}
	}
	return args;
}

function presets() {
	const dir = join(root, "tools/balance/presets");
	return readdirSync(dir)
		.filter((f) => f.endsWith(".luau"))
		.map((f) => f.slice(0, -".luau".length));
}

function luaValue(value) {
	if (typeof value === "number") return String(value);
	if (typeof value === "boolean") return value ? "true" : "false";
	return luaString(String(value));
}

export function runScenario(scenario, options = {}) {
	const preset = options.preset ?? "production";
	if (preset !== "production" && !presets().includes(preset)) {
		throw new Error(`unknown preset ${preset}; have: production, ${presets().join(", ")}`);
	}
	const args = Object.entries(options)
		.filter(([key]) => !["scenario", "report", "preset"].includes(key))
		.map(([key, value]) => `${key} = ${luaValue(value)}`)
		.join(", ");
	const epilogue = `
local Balance = byPath["ServerStorage/Balance/sim"]
local presetName = ${luaString(preset)}
if presetName ~= "production" then
	local preset = require(byPath["ServerStorage/Balance/presets/" .. presetName])
	local function merge(base, over)
		if type(over) ~= "table" then
			return over
		end
		if type(base) ~= "table" or #over > 0 then
			return table.clone(over)
		end
		local out = table.clone(base)
		for key, value in over do
			out[key] = merge(base[key], value)
		end
		return out
	end
	local function freeze(t)
		if type(t) == "table" and not table.isfrozen(t) then
			for _, v in t do
				freeze(v)
			end
			table.freeze(t)
		end
		return t
	end
	for domain, overrides in preset do
		local node = byPath["ReplicatedStorage/Shared/Economy/" .. domain]
		if not node then
			error("preset " .. presetName .. " overrides unknown domain " .. domain)
		end
		local original = rawget(node, "__source")
		rawset(node, "__source", function(script)
			return freeze(merge(original(script), overrides))
		end)
	end
end
local Scenarios = require(Balance.Scenarios)
local Json = require(Balance.Json)
local scenario = Scenarios[${luaString(scenario)}]
if not scenario then
	error("unknown scenario ${scenario}")
end
local started = os.clock()
local output = scenario({ ${args} })
print("BALANCE_JSON " .. Json.encode({ scenario = ${luaString(scenario)}, preset = presetName, seconds = os.clock() - started, result = output }))
`;
	const { source } = buildBundle({
		extraMounts: [{ path: ["ServerStorage", "Balance"], dir: "tools/balance" }],
		epilogue,
	});
	const outDir = join(tmpdir(), "spookside-balance");
	mkdirSync(outDir, { recursive: true });
	const bundle = join(outDir, `bundle-${preset}-${scenario}.luau`);
	writeFileSync(bundle, source);
	const luau = process.env.LUAU ?? "luau";
	const stdout = execFileSync(luau, [bundle], {
		cwd: root,
		encoding: "utf8",
		maxBuffer: 1 << 28,
		stdio: ["ignore", "pipe", "inherit"],
	});
	const line = stdout.split("\n").find((l) => l.startsWith("BALANCE_JSON "));
	if (!line) throw new Error(`scenario ${scenario} printed no result:\n${stdout}`);
	const data = JSON.parse(line.slice("BALANCE_JSON ".length));
	const dir = join(root, "tools/balance/output", preset);
	mkdirSync(dir, { recursive: true });
	writeFileSync(join(dir, `${scenario}.json`), JSON.stringify(data, null, "\t") + "\n");
	return data;
}

const isMain = process.argv[1] && import.meta.url.endsWith(process.argv[1].replace(/\\/g, "/").split("/").pop());
if (isMain) {
	const args = parseArgs(process.argv.slice(2));
	if (args.report) {
		const { writeReport } = await import("./report.mjs");
		await writeReport(args);
	} else {
		const list = args.scenario === "all" ? SCENARIOS : [args.scenario];
		for (const scenario of list) {
			const { scenario: _s, ...options } = args;
			const data = runScenario(scenario, options);
			console.log(`${scenario} (${data.preset}): ${data.seconds.toFixed(1)} s → tools/balance/output/${data.preset}/${scenario}.json`);
		}
	}
	if (!existsSync(join(root, "tools/balance/output"))) process.exit(1);
}
