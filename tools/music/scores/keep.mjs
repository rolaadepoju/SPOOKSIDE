// SS_Keep_Normal / SS_Keep_Hot. D minor, 128 BPM, 4/4, 32 bars = exactly 60.000 s.
// Hot = Normal + extra layers: both share harmony, bass, pizzicato ostinato, kick and snaps,
// and every shared event is humanised from the same hash, so the two stems line up exactly.

import { arp, cat, harmony, pat, pcSet, pick, seq, voice, rootIn, chordAt, mod } from "../lib/theory.mjs";

const HARM = harmony(
	[
		"Dm Dm Bb C Dm Dm Gm A", // S1: statement, then the usual climb
		"Dm Bb C Dm F Gm A A", // S2: lifts to F, long dominant
		"Dm Dm Gm Gm Bb C Dm A", // S3: breather (kick drops out for 4 bars)
		"Dm Dm Bb Gm A Dm Bb A7", // S4: climactic section, tritone lean in bar 27
	].join(" "),
);
const BARS = HARM.length; // 32

const PIZZ = [
	[0, 2, 1, 2, 0, 2, 1, 2],
	[0, 1, 2, 3, 2, 1, 2, 1],
	[2, 1, 0, 1, 2, 3, 2, 1],
	[0, 2, 3, 2, 1, 2, 0, 1],
];
const PIZZ_SYNC = [
	[0, null, 1, 2, null, 1, 2, null],
	[0, 2, null, 3, 2, null, 1, 2],
];

function bassBar(b) {
	const out = [];
	const ch = HARM[b][0].name;
	const next = HARM[(b + 1) % BARS][0].name;
	const r = rootIn(ch, 33);
	const nr = rootIn(next, 33);
	out.push({ track: "bass", t: b * 4, d: 1.5, p: r, v: 0.9 });
	const fifth = b % 4 === 3 ? r + 7 : b % 2 ? r + 12 : r + 7;
	out.push({ track: "bass", t: b * 4 + 2, d: 1, p: fifth, v: 0.78 });
	if (b % 4 === 3) out.push({ track: "bass", t: b * 4 + 3.5, d: 0.5, p: nr - 1 + (nr - 1 < r - 5 ? 12 : 0), v: 0.6 });
	return out;
}

function base() {
	const ev = [];
	for (let b = 0; b < BARS; b++) {
		const sec = Math.floor(b / 8);
		const ch = HARM[b];
		// pizzicato ostinato (follows the chord, switching to a half-bar chord when split)
		for (const c of ch) {
			const sync = sec === 1 || (sec === 3 && b % 2 === 1);
			const patt = sync ? PIZZ_SYNC[b % 2] : pick(PIZZ, "pz", b);
			const steps = c.d * 2;
			ev.push(...arp("pizz", b, c.name, patt.slice(c.t * 2, c.t * 2 + steps), { lo: 57, beat: c.t, vel: 0.62 + 0.04 * sec }));
		}
		ev.push(...bassBar(b));
		// soft kick on 1 and 3 (drops out for the S3 breather, bars 16-19)
		if (!(b >= 16 && b < 20)) ev.push(...pat("kick", b, "x.x.", { step: 1, vel: 0.75 }));
		// snaps on 2 and 4
		ev.push(...pat("snap", b, ".x.x", { step: 1, vel: b >= 16 && b < 20 ? 0.8 : 0.65 }));
	}
	// clarinet motif every 8 bars, each statement developed differently
	ev.push(...seq("clar", 0, "D5:.5 F5:.5 E5:1 A4:1.5 C#5:.5 D5:1", { vel: 0.8 }));
	ev.push(...seq("clar", 2, "D5:1 F5:1 Bb4:1 C5:1 E5:2", { vel: 0.7 }));
	ev.push(...seq("clar", 8, "D5:.5 F5:.5 E5:1 A4:1.5 C#5:.5 D5:1", { vel: 0.85 }));
	ev.push(...seq("clar", 9, "F5:.5 D5:.5 Bb4:1", { beat: 1, vel: 0.65 }));
	ev.push(...seq("clar", 12, "A4:1 C5:1 F5:2 E5:2 D5:2", { vel: 0.7 }));
	ev.push(...seq("clar", 16, "D5:.5 B4:.5 C5:1 G5:1.5 E5:.5 D5:3", { vel: 0.85 })); // inverted answer
	ev.push(...seq("clar", 20, "Bb4:1 D5:1 F5:1 E5:1 D5:2 A4:2", { vel: 0.7 }));
	ev.push(...seq("clar", 24, "D5:.5 F5:.5 E5:1 A4:1.5 C#5:.5 D5:1", { vel: 0.9 }));
	// tritone lean (creepy 30%): G#4 replaces A4, third bar of the phrase only
	ev.push(...seq("clar", 26, "D5:.5 F5:.5 E5:1 G#4:1.5 C#5:.5 D5:1", { vel: 0.85 }));
	ev.push(...seq("clar", 28, "G5:1 F5:1 E5:1 D5:1 C#5:2 A4:2", { vel: 0.8 }));
	// bass-clarinet low pedal under the S4 statement
	ev.push(...seq("bclar", 24, "D3:8", { vel: 0.55 }));
	// section colours
	for (const sec of [1, 3]) {
		for (let b = sec * 8; b < sec * 8 + 8; b++) {
			const ch = HARM[b][0].name;
			const patt = pick([[null, 2, null, null, null, 1, null, 3], [null, null, null, 2, null, null, 1, null], [null, 1, null, null, null, 3, null, 2]], "mar", b);
			ev.push(...arp("mar", b, ch, patt, { lo: 69, vel: 0.55 }));
		}
	}
	for (let b = 16; b < 24; b++) {
		const ch = HARM[b][0].name;
		const t = voice(ch, 55).slice(0, 3);
		for (const beat of [0.5, 2.5]) for (const p of t) ev.push({ track: "piano", t: b * 4 + beat, d: 0.5, p, v: 0.5 });
	}
	for (const b of [7, 15, 23, 31]) ev.push(...arp("cel", b, HARM[b][0].name, [0, 1, 2, 3], { lo: 76, step: 0.25, beat: 3, vel: 0.5 }));
	return ev;
}

function hotExtra() {
	const ev = [];
	for (let b = 0; b < BARS; b++) {
		const sec = Math.floor(b / 8);
		const sh = b % 2 ? "X.o.x.o.X.o.xxo." : "X.o.x.o.X.oxx.o.";
		ev.push(...pat("shaker", b, sh, { step: 0.25, vel: 0.7 }));
		ev.push(...pat("clap", b, ".x.x", { step: 1, vel: 0.6 }));
		if (sec >= 1 && !(b % 4 === 3)) {
			ev.push(...pat("tom", b, "....x..x", { step: 0.5, p: sec === 3 ? 50 : 45, vel: 0.6 }));
		}
		if (b % 4 === 3) {
			// fill into the next phrase: descending 16th toms on the last beat
			const map = { a: { p: 57 }, b: { p: 52 }, c: { p: 48 }, d: { p: 43, v: 1.15 } };
			ev.push(...pat("tom", b, "abcd", { step: 0.25, beat: 3, vel: 0.7, map }));
			ev.push(...pat("tom", b, "x.x.", { step: 0.5, beat: 2, p: 45, vel: 0.55 }));
		}
		if (sec === 2 && b < 20) ev.push(...pat("tom", b, "x...x...", { step: 0.5, p: 43, vel: 0.5 }));
	}
	for (const b of [0, 8, 16, 24]) ev.push(...seq("cel", b, "D6:.5 F6:.5 E6:1 A5:1.5 C#6:.5 D6:1", { vel: 0.7 }));
	// the Curl diminished into 16ths
	for (const b of [4, 12, 20, 28]) ev.push(...seq("cel", b, "D6:.25 F6:.25 E6:.5 A5:.75 C#6:.25 D6:.5", { vel: 0.75 }));
	for (const b of [5, 13, 21, 29]) ev.push(...seq("cel", b, "D6:.25 F6:.25 E6:.5 A5:.75 C#6:.25 D6:.5", { vel: 0.55, beat: 1 }));
	for (const b of [7, 15, 23, 31]) {
		ev.push({ track: "ther", t: b * 4 + 1.5, d: 2.2, p: 81, v: 0.75, o: { from: 74, glide: 0.35, bend: 2 } });
	}
	ev.push({ track: "ther", t: 3 * 4 + 2, d: 2, p: 74, v: 0.55, o: { from: 62, glide: 0.5 } });
	ev.push({ track: "ther", t: 19 * 4 + 2, d: 2, p: 77, v: 0.55, o: { from: 65, glide: 0.5 } });
	ev.push({ track: "ther", t: 27 * 4 + 2, d: 2, p: 80, v: 0.6, o: { from: 68, glide: 0.4, bend: 3 } });
	return ev;
}

function tracks(hot) {
	const t = {
		bass: { inst: "upright", gain: -1, pan: 0, send: 0.05, lp: 1400, hum: 5, o: { T: 0.7 } },
		pizz: { inst: "pizz", gain: -5, pan: -0.35, send: 0.18, hum: 5 },
		kick: { inst: "kick", gain: -3, pan: 0, send: 0.02, hum: 3 },
		snap: { inst: "snap", gain: -10, pan: 0.3, send: 0.25, hum: 4 },
		clar: { inst: "clarinet", gain: 0, pan: -0.1, send: 0.3, hum: 12 },
		bclar: { inst: "clarinet", gain: -4, pan: 0, send: 0.25, hum: 10, o: { bass: true } },
		mar: { inst: "marimba", gain: -5, pan: 0.4, send: 0.22, hum: 7 },
		piano: { inst: "piano", gain: -9, pan: -0.45, send: 0.25, hum: 7 },
		cel: { inst: "celesta", gain: -6, pan: 0.25, send: 0.4, hum: 6 },
	};
	if (hot) {
		Object.assign(t, {
			shaker: { inst: "shaker", gain: -14, pan: 0.2, send: 0.1, hum: 3, o: { tau: 0.025 } },
			clap: { inst: "clap", gain: -12, pan: -0.15, send: 0.3, hum: 5 },
			tom: { inst: "tom", gain: -6, pan: -0.2, send: 0.15, hum: 4 },
			ther: { inst: "theremin", gain: -9, pan: 0.15, send: 0.45, hum: 10 },
		});
	}
	return t;
}

function keep(hot) {
	return {
		stem: hot ? "SS_Keep_Hot" : "SS_Keep_Normal",
		bpm: 128,
		bpb: 4,
		bars: BARS,
		loop: true,
		lufs: -18,
		reverb: { room: 0.72, damp: 0.55, wet: 0.45, preDelayMs: 12 },
		tracks: tracks(hot),
		events: cat(base(), hot ? hotExtra() : []),
		dyn: (track, t) => {
			const b = Math.floor(t / 4);
			const sec = Math.floor(b / 8);
			return [0.9, 1.0, 0.88, 1.06][Math.min(3, sec)];
		},
		harm: HARM,
		melodyTracks: ["clar", "cel", "mar"],
		scale: pcSet(["D", "E", "F", "G", "A", "Bb", "C", "C#", "B", "G#"]),
		notes: hot
			? "Normal + 16th shaker, toms and fills, claps on 2 and 4, Curl on celesta an octave up and in 16ths, theremin swoops"
			: "Pizz 8th ostinato, bass on 1 and 3, soft kick + snaps, Curl on clarinet every 8 bars",
	};
}

export const keepNormal = () => keep(false);
export const keepHot = () => keep(true);
