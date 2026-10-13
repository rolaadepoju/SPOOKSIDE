// PLANNING ONLY. Self-check for the mode-design models: determinism, rule bounds, pumpkin
// conservation and the map-concept targets. Exits non-zero on any failure.
//   node tools/mode-design/check.mjs

import { CAPTURE_BASELINE, OFFENCE_PROFILES, simulateCaptureMatch, summarizeCapture } from "./capture-pacing.mjs";
import { HOARD_BASELINE, simulateHoardMatch, summarizeHoard } from "./hoard-economy.mjs";
import { analyzeCaptureMap, analyzeHoardMap } from "./map-checks.mjs";
import { CAPTURE_MAPS, HOARD_MAPS } from "./maps.mjs";

const failures = [];
const expect = (ok, message) => {
	if (!ok) failures.push(message);
};

// Determinism: identical seeds give identical summaries.
const a = JSON.stringify(summarizeCapture(CAPTURE_BASELINE, OFFENCE_PROFILES.even, 200, 7));
const b = JSON.stringify(summarizeCapture(CAPTURE_BASELINE, OFFENCE_PROFILES.even, 200, 7));
expect(a === b, "capture model is not deterministic");
const c = JSON.stringify(summarizeHoard(HOARD_BASELINE, 100, 7));
const d = JSON.stringify(summarizeHoard(HOARD_BASELINE, 100, 7));
expect(c === d, "hoard model is not deterministic");

// Capture bounds over every profile and the rule variants that change them.
const captureRules = [
	CAPTURE_BASELINE,
	{ ...CAPTURE_BASELINE, candle: 45 },
	{ ...CAPTURE_BASELINE, homeRule: false },
	{ ...CAPTURE_BASELINE, lastStand: false },
	{ ...CAPTURE_BASELINE, overtimeRelaxesHome: false },
];
for (const rules of captureRules) {
	const bound = rules.duration + (rules.lastStand ? rules.lastStandMax : 0) + rules.overtimeMax;
	for (const [name, profile] of Object.entries(OFFENCE_PROFILES)) {
		for (let i = 0; i < 400; i++) {
			const m = simulateCaptureMatch(rules, profile, 31 + i);
			expect(m.length <= bound + 0.25, `capture ${name}: match ran ${m.length}s past the ${bound}s bound`);
			for (const span of m.log.doubleSteals) {
				expect(span <= rules.candle + 0.5, `capture ${name}: double steal lasted ${span}s past the Candle`);
			}
			if (rules.homeRule) {
				const regulation = m.log.captures.filter((x) => x.phase !== "overtime");
				const steps = new Set(regulation.map((x) => x.at));
				expect(steps.size === regulation.length, `capture ${name}: two captures in one step under the home rule`);
			}
			expect(m.score[1] >= 0 && m.score[2] >= 0, "capture: negative score");
		}
	}
}

// Hoard conservation (audit throws inside the model) and non-negative stock.
for (const variant of [
	HOARD_BASELINE,
	{ ...HOARD_BASELINE, safeFloor: 0 },
	{ ...HOARD_BASELINE, witchingFloor: 0 },
	{ ...HOARD_BASELINE, spawning: "trickle" },
	{ ...HOARD_BASELINE, raidPolicy: "nearest" },
]) {
	for (let i = 0; i < 200; i++) {
		try {
			const m = simulateHoardMatch({ ...variant, audit: true }, 97 + i);
			expect(m.final.every((v) => v >= 0), "hoard: negative stock");
		} catch (error) {
			failures.push(String(error.message));
			break;
		}
	}
}

// Map concepts meet the documented targets.
for (const map of CAPTURE_MAPS) {
	const result = analyzeCaptureMap(map);
	expect(result.failures.length === 0, `${map.id}: ${result.failures.join(", ")}`);
}
for (const map of HOARD_MAPS) {
	const result = analyzeHoardMap(map);
	expect(result.failures.length === 0, `${map.id}: ${result.failures.join(", ")}`);
}

if (failures.length > 0) {
	console.error(`mode-design check FAILED (${failures.length}):`);
	for (const failure of [...new Set(failures)].slice(0, 20)) console.error(`  - ${failure}`);
	process.exit(1);
}
console.log("mode-design check passed: determinism, Capture bounds, Hoard conservation, map targets");
