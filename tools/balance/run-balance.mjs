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

import { parseArgs, runScenario, SCENARIOS } from "./runner.mjs";
import { writeReport } from "./report.mjs";

const args = parseArgs(process.argv.slice(2));
if (args.report) {
	await writeReport();
} else {
	const list = args.scenario === "all" ? SCENARIOS : [args.scenario];
	for (const scenario of list) {
		const { scenario: _s, ...options } = args;
		const data = runScenario(scenario, options);
		console.log(`${scenario} (${data.preset}): ${data.seconds.toFixed(1)} s → tools/balance/output/${data.preset}/${scenario}.json`);
		if (scenario === "config" && data.result.problems.length > 0) {
			console.error(`economy config problems:\n  ${data.result.problems.join("\n  ")}`);
			process.exitCode = 1;
		}
	}
}
