// Usage: node tools/music/analyze.mjs [--no-write]
// Measures every rendered master (duration, peaks, BS.1770 LUFS, loop seam, clipping) and writes
// assets/audio/music/music_manifest.json plus a markdown table on stdout.

import { existsSync, readFileSync, statSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { SR, decodeWav, linToDb } from "./lib/dsp.mjs";
import { integratedLufs, peaks } from "./lib/loudness.mjs";
import { CUES } from "./scores/index.mjs";

const root = join(dirname(fileURLToPath(import.meta.url)), "..", "..");
const dir = join(root, "assets", "audio", "music");
const rms = (a, s, e) => {
	let acc = 0;
	for (let i = s; i < e; i++) acc += a[i] * a[i];
	return Math.sqrt(acc / Math.max(1, e - s));
};

export function analyzeFile(path, loop) {
	const wav = decodeWav(readFileSync(path));
	if (wav.sampleRate !== SR || wav.channels.length !== 2) throw new Error("expected 44.1k stereo");
	const [L, R] = wav.channels;
	const n = L.length;
	const pk = peaks([L, R]);
	let clip = 0;
	for (const c of [L, R]) for (let i = 0; i < n; i++) if (Math.abs(c[i]) >= 0.99997) clip++;
	const lufs = integratedLufs(L, R);
	const w = Math.round(0.005 * SR);
	let seamJump = 0;
	let typical = 0;
	let rmsDipDb = 0;
	if (loop) {
		for (const c of [L, R]) {
			seamJump = Math.max(seamJump, Math.abs(c[n - 1] - c[0]));
			// typical neighbouring-sample step near the seam (both sides), to judge the jump
			let acc = 0;
			for (let i = 1; i < 200; i++) acc += Math.abs(c[i] - c[i - 1]) + Math.abs(c[n - i] - c[n - i - 1]);
			typical = Math.max(typical, acc / 398);
		}
		const tail = (rms(L, n - w, n) + rms(R, n - w, n)) / 2;
		const head = (rms(L, 0, w) + rms(R, 0, w)) / 2;
		rmsDipDb = linToDb(head) - linToDb(tail);
	}
	return {
		durationSec: n / SR,
		samples: n,
		samplePeakDb: linToDb(pk.sample),
		truePeakDb: linToDb(pk.truePeak),
		lufs,
		clipCount: clip,
		seamJump,
		seamTypicalStep: typical,
		seamRmsDeltaDb: rmsDipDb,
		bytes: statSync(path).size,
	};
}

const rows = [];
for (const stem of Object.keys(CUES)) {
	const file = join(dir, "masters", `${stem}.wav`);
	if (!existsSync(file)) continue;
	const cue = CUES[stem]();
	cue.bpb = cue.bpb ?? 4;
	const a = analyzeFile(file, cue.loop);
	rows.push({
		stem,
		file: `masters/${stem}.wav`,
		durationSec: Number(a.durationSec.toFixed(3)),
		loop: !!cue.loop,
		bpm: cue.bpm,
		bars: cue.loop ? cue.bars : null,
		lufs: Number(a.lufs.toFixed(2)),
		truePeakDb: Number(a.truePeakDb.toFixed(2)),
		samplePeakDb: Number(a.samplePeakDb.toFixed(2)),
		seamJump: Number(a.seamJump.toFixed(5)),
		seamTypicalStep: Number(a.seamTypicalStep.toFixed(5)),
		seamRmsDeltaDb: Number(a.seamRmsDeltaDb.toFixed(2)),
		clipCount: a.clipCount,
		sizeMB: Number((a.bytes / 1048576).toFixed(2)),
		robloxId: 0,
		status: "rendered",
	});
}

const nrm = rows.find((r) => r.stem === "SS_Keep_Normal");
const hot = rows.find((r) => r.stem === "SS_Keep_Hot");
if (nrm && hot && nrm.durationSec !== hot.durationSec) console.error("WARNING: Keep Normal/Hot length mismatch");

if (!process.argv.includes("--no-write")) {
	writeFileSync(join(dir, "music_manifest.json"), JSON.stringify({ generated: "tools/music/analyze.mjs", sampleRate: SR, cues: rows }, null, 2) + "\n");
}
console.log("| Stem | Dur s | Loop | BPM | Bars | LUFS | TP dBTP | Peak dBFS | Seam jump | Typ. step | Seam RMS d dB | Clips | MB |");
console.log("|---|---|---|---|---|---|---|---|---|---|---|---|---|");
for (const r of rows) {
	console.log(
		`| ${r.stem} | ${r.durationSec} | ${r.loop ? "yes" : "no"} | ${r.bpm} | ${r.bars ?? "-"} | ${r.lufs} | ${r.truePeakDb} | ${r.samplePeakDb} | ${r.loop ? r.seamJump : "-"} | ${r.loop ? r.seamTypicalStep : "-"} | ${r.loop ? r.seamRmsDeltaDb : "-"} | ${r.clipCount} | ${r.sizeMB} |`,
	);
}
console.log(`total ${rows.reduce((s, r) => s + r.sizeMB, 0).toFixed(1)} MB`);

// Section energy: per-4-bar RMS (dBFS) for every loop, so a flat or static loop is obvious.
console.log("\nPer-4-bar RMS (dBFS) and quietest 1 s window:");
for (const r of rows.filter((x) => x.loop)) {
	const cue = CUES[r.stem]();
	const bpb = cue.bpb ?? 4;
	const { channels } = decodeWav(readFileSync(join(dir, r.file)));
	const [L, R] = channels;
	const per = Math.round(((4 * bpb * 60) / cue.bpm) * SR);
	const vals = [];
	for (let s = 0; s < L.length; s += per) {
		const e = Math.min(L.length, s + per);
		vals.push(linToDb((rms(L, s, e) + rms(R, s, e)) / 2).toFixed(1));
	}
	let quiet = 0;
	let qdb = 99;
	for (let s = 0; s + SR <= L.length; s += SR) {
		const d = linToDb((rms(L, s, s + SR) + rms(R, s, s + SR)) / 2);
		if (d < qdb) {
			qdb = d;
			quiet = s / SR;
		}
	}
	console.log(`${r.stem}: ${vals.join(" ")} | quietest 1 s at ${quiet}s = ${qdb.toFixed(1)}`);
}
