// Quick sanity test: every instrument must render finite, non-silent audio, and every cue's
// events must be well-formed. Usage: node tools/music/selftest.mjs [stem]
import { INSTRUMENTS } from "./lib/instruments.mjs";
import { makeRng, midiToHz } from "./lib/dsp.mjs";
import { CUES } from "./scores/index.mjs";

let bad = 0;
for (const [k, v] of Object.entries(INSTRUMENTS)) {
	for (const f of [55, 220, 880]) {
		const b = v(f, 0.5, 0.8, {}, makeRng(1));
		let nan = 0;
		let pk = 0;
		for (const x of b) {
			if (!Number.isFinite(x)) nan++;
			pk = Math.max(pk, Math.abs(x));
		}
		if (nan || pk < 1e-4) {
			bad++;
			console.log("BAD", k, f, nan, pk);
		}
	}
}
const stems = process.argv[2] ? [process.argv[2]] : [];
for (const stem of stems) {
	const cue = CUES[stem]();
	for (const e of cue.events) {
		if (![e.t, e.d, e.p, e.v].every(Number.isFinite) || !cue.tracks[e.track]) {
			bad++;
			if (bad < 10) console.log("bad event", JSON.stringify(e));
		}
	}
}
console.log(bad ? `${bad} problems` : "ok");
process.exit(bad ? 1 : 0);
