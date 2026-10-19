// Usage: node tools/music/render.mjs [stem ...] [--lint-only]
// Renders cue scores to assets/audio/music/masters/<Stem>.wav (44.1 kHz, 16-bit, stereo).

import { mkdirSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { SR, encodeWav } from "./lib/dsp.mjs";
import { renderCue, master } from "./lib/mixer.mjs";
import { chordAt, chordInfo } from "./lib/theory.mjs";
import { CUES } from "./scores/index.mjs";

const root = join(dirname(fileURLToPath(import.meta.url)), "..", "..");
export const OUT_DIR = join(root, "assets", "audio", "music", "masters");

/** Check melody tracks stay in the cue's scale and report strong-beat non-chord tones. */
function lint(cue) {
	if (!cue.melodyTracks || !cue.scale) return;
	let outScale = 0;
	let strongNonChord = 0;
	let total = 0;
	const warn = [];
	for (const e of cue.events) {
		if (!cue.melodyTracks.includes(e.track)) continue;
		total++;
		const pc = ((e.p % 12) + 12) % 12;
		if (!cue.scale.has(pc)) {
			outScale++;
			warn.push(`out-of-scale pc ${pc} (midi ${e.p}) at beat ${e.t}`);
		}
		if (cue.harm && Math.abs(e.t - Math.round(e.t)) < 1e-6 && e.d >= 1) {
			const c = chordAt(cue.harm, e.t, cue.bpb);
			if (!chordInfo(c).pcs.includes(pc)) strongNonChord++;
		}
	}
	console.log(`  lint: ${total} melody notes, ${outScale} out of scale, ${strongNonChord} long strong-beat non-chord tones`);
	for (const w of warn.slice(0, 8)) console.log("   !", w);
}

function sectionRms(L, R, cue, bars = 8) {
	const per = Math.round(((bars * cue.bpb * 60) / cue.bpm) * SR);
	const out = [];
	for (let s = 0; s < L.length; s += per) {
		const e = Math.min(L.length, s + per);
		let acc = 0;
		for (let i = s; i < e; i++) acc += L[i] * L[i] + R[i] * R[i];
		out.push((10 * Math.log10(acc / (2 * (e - s)) + 1e-12)).toFixed(1));
	}
	return out;
}

export function renderStem(stem) {
	const cue = CUES[stem]();
	cue.bpb = cue.bpb ?? 4;
	console.log(`render ${stem}`);
	lint(cue);
	const t0 = Date.now();
	const { L, R } = renderCue(cue);
	const res = master(L, R, cue, { log: (s) => console.log(s) });
	if (cue.loop) console.log(`  per-8-bar RMS dBFS: ${sectionRms(L, R, cue).join(" ")}`);
	mkdirSync(OUT_DIR, { recursive: true });
	const wav = encodeWav(L, R);
	writeFileSync(join(OUT_DIR, `${stem}.wav`), wav);
	console.log(`  -> ${(wav.length / 1048576).toFixed(2)} MB, ${(L.length / SR).toFixed(3)} s, ${res.lufs.toFixed(2)} LUFS, ${res.tpDb.toFixed(2)} dBTP, ${((Date.now() - t0) / 1000).toFixed(1)} s`);
}

if (import.meta.url === `file://${process.argv[1].replace(/\\/g, "/")}` || process.argv[1]?.endsWith("render.mjs")) {
	const args = process.argv.slice(2).filter((a) => !a.startsWith("--"));
	const stems = args.length ? args : Object.keys(CUES);
	for (const s of stems) {
		if (!CUES[s]) {
			console.error("unknown stem " + s);
			process.exit(1);
		}
		renderStem(s);
	}
}
