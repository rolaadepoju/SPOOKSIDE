// SS_Ranked_Theme. D minor with the Phrygian Eb colour, 116 BPM, 4/4, 31 bars (64.103 s), seamless loop.
// Same language as the rest of the game, sharper and more prestigious: the AUGMENTED Curl (every
// value x2) on bass clarinet and low strings, bell tolls, tight toms, "oo" choir. Not esports EDM.
//
//  bars  0-7   head: augmented Curl on bass clarinet then strings, tolling bell on D (Eb in bar 6), choir
//  bars  8-15  tight toms + pizz ostinato + pulsing bass; Phrygian Curl (D Eb D A C# D) answers
//  bars 16-23  strings + bass clarinet in octaves state the augmented Curl; clarinet line above
//  bars 24-30  development: Curl on clarinet, 16th Curl on the warped bell, swelling to a tolled pickup

import { arp, harmony, pat, pcSet, pick, seq } from "../lib/theory.mjs";
import { pad, rootFifthBass } from "../lib/patterns.mjs";
import { rootIn } from "../lib/theory.mjs";

const HARM = harmony(
	[
		"Dm Dm Bb A Dm Dm Eb A",
		"Dm Eb Dm C Bb Eb A A7",
		"Dm Dm Gm A Bb Eb Dm A",
		"Gm Eb Dm Bb Eb A A7",
	].join(" "),
);
const AUG = "D4:1 F4:1 E4:2 A3:3 C#4:1 D4:2";
const PHRYG = "D4:.5 Eb4:.5 D4:1 A3:1.5 C#4:.5 D4:1";

function build() {
	const ev = [];
	const S = (track, bar, s, vel = 0.75, beat = 0, tr = 0) => ev.push(...seq(track, bar, s, { vel, beat, tr }));
	// head
	S("bclar", 0, AUG, 0.85);
	S("str", 4, AUG, 0.7, 0, -12);
	S("bclar", 4, AUG, 0.75);
	S("bclar", 7, "C#4:2 E4:2", 0.7);
	for (const b of [0, 2, 4]) ev.push({ track: "toll", t: b * 4, d: 4, p: 50, v: 0.8 });
	ev.push({ track: "toll", t: 6 * 4, d: 4, p: 51, v: 0.8 });
	// S2: Phrygian Curl answers
	S("bclar", 8, PHRYG, 0.85);
	S("bclar", 12, PHRYG, 0.85);
	S("str", 10, "A3:2 C4:2", 0.5);
	S("warp", 11, "D5:.25 Eb5:.25 D5:.5 A4:.75 C#5:.25 D5:.5", 0.65, 2);
	S("warp", 15, "D5:.25 Eb5:.25 D5:.5 A4:.75 C#5:.25 D5:.5", 0.7, 2);
	ev.push({ track: "toll", t: 8 * 4, d: 4, p: 50, v: 0.7 });
	ev.push({ track: "toll", t: 12 * 4, d: 4, p: 46, v: 0.7 });
	// S3: augmented Curl in octaves (strings low, bass clarinet), clarinet above
	S("str", 16, AUG, 0.8, 0, -12);
	S("bclar", 16, AUG, 0.8);
	S("clar", 20, "D5:1 Eb5:1 D5:2", 0.75);
	S("clar", 21, "C5:2 Bb4:2", 0.75);
	S("clar", 22, "A4:1 C#5:1 D5:2", 0.8);
	S("clar", 23, "E5:2 C#5:2", 0.8);
	S("str", 20, "Bb3:4 Eb4:4 A3:4", 0.55);
	ev.push({ track: "toll", t: 16 * 4, d: 4, p: 50, v: 0.8 });
	ev.push({ track: "toll", t: 22 * 4, d: 4, p: 50, v: 0.8 });
	// S4: development
	S("clar", 24, "D5:1 Bb4:1 G4:2", 0.75);
	S("clar", 25, "Eb5:1 G4:1 Bb4:2", 0.75);
	S("clar", 26, "D5:.5 F5:.5 E5:1 A4:1.5 C#5:.5 D5:1", 0.9);
	S("clar", 28, "G5:1 Bb4:1 Eb5:2", 0.8);
	S("clar", 29, "C#5:2 E5:2", 0.8);
	S("clar", 30, "A4:3 C#5:1", 0.85);
	S("warp", 24, "D5:.25 F5:.25 E5:.5 A4:.75 C#5:.25 D5:.5", 0.6, 2);
	S("warp", 27, "D5:.25 Eb5:.25 D5:.5 A4:.75 C#5:.25 D5:.5", 0.65, 2);
	S("str", 24, AUG, 0.7, 0, -12);
	ev.push({ track: "toll", t: 24 * 4, d: 4, p: 55, v: 0.75 });
	ev.push({ track: "toll", t: 28 * 4, d: 4, p: 51, v: 0.8 });
	ev.push({ track: "toll", t: 30 * 4 + 3, d: 4, p: 50, v: 0.9 }); // pickup: rings across the loop point

	for (let b = 0; b < 31; b++) {
		const sec = b < 8 ? 0 : b < 16 ? 1 : b < 24 ? 2 : 3;
		const ch = HARM[b][0].name;
		if (sec === 0) {
			ev.push(...rootFifthBass("bass", b, HARM, { lo: 33, vel: 0.8, approach: b % 4 === 3 }));
			ev.push(...pat("kick", b, "x...", { step: 1, vel: 0.6 }));
			ev.push(...pat("tom", b, "...x..x.", { step: 0.5, p: 43, vel: 0.5 }));
			ev.push(...arp("pizz", b, ch, [0, null, null, null, 2, null, null, null], { lo: 57, vel: 0.4 }));
		} else {
			const r = rootIn(ch, 33);
			for (let i = 0; i < 8; i++) {
				ev.push({ track: "bass", t: b * 4 + i * 0.5, d: 0.45, p: i === 3 || i === 7 ? r + 7 : r, v: i === 0 ? 0.9 : i % 2 ? 0.55 : 0.68 });
			}
			ev.push(...pat("kick", b, "x.x.", { step: 1, vel: 0.7 }));
			const tp = pick(["x.xx.x..", "x..xx.x.", "x.x.xx.x"], "rt", b);
			ev.push(...pat("tom", b, tp, { step: 0.5, p: sec === 3 ? 50 : 45, vel: 0.62 }));
			ev.push(...pat("snap", b, ".x.x", { step: 1, vel: 0.5 }));
			if (sec >= 2) ev.push(...pat("clap", b, "...x", { step: 1, vel: 0.5 }));
			const p = pick([[0, 2, 1, 2, 0, 2, 1, 2], [0, 1, 2, 3, 2, 1, 2, 1]], "rp", b);
			ev.push(...arp("pizz", b, ch, p, { lo: 57, vel: 0.55 }));
		}
		if (sec === 0 || sec === 3) ev.push(...pad("choir", b, HARM[b], { lo: 57, n: 3, vel: sec === 3 ? 0.42 : 0.34 }));
		else if (b >= 12 && b < 16) ev.push(...pad("choir", b, HARM[b], { lo: 57, n: 3, vel: 0.3 }));
		if (sec >= 1 && !(b >= 8 && b < 10)) ev.push(...pad("str", b, HARM[b], { lo: 45, n: 2, vel: 0.36 }));
	}
	// fills: tom rolls into S2 and S4, tom roll + riser into the loop
	const fm = { a: { p: 57 }, b: { p: 53 }, c: { p: 50 }, d: { p: 45, v: 1.1 } };
	for (const b of [7, 15, 23]) ev.push(...pat("tom", b, "abcdabcd", { step: 0.125, beat: 3, vel: 0.7, map: fm }));
	ev.push(...pat("tom", 30, "abcdabcdabcdabcd", { step: 0.125, beat: 2, vel: 0.8, map: fm }));
	return ev;
}

export function ranked() {
	return {
		stem: "SS_Ranked_Theme",
		bpm: 116,
		bpb: 4,
		bars: 31,
		loop: true,
		lufs: -18,
		reverb: { room: 0.86, damp: 0.5, wet: 0.5, preDelayMs: 24 },
		tracks: {
			bclar: { inst: "clarinet", gain: -1, pan: -0.1, send: 0.3, hum: 10, o: { bass: true } },
			clar: { inst: "clarinet", gain: -1, pan: 0.1, send: 0.3, hum: 12 },
			str: { inst: "strings", gain: -5, pan: 0, send: 0.4, hum: 8 },
			choir: { inst: "choir", gain: -12, pan: 0, send: 0.6, hum: 0 },
			toll: { inst: "toll", gain: -8, pan: 0, send: 0.5, hum: 0 },
			warp: { inst: "warpbell", gain: -7, pan: 0.3, send: 0.55, hum: 5 },
			pizz: { inst: "pizz", gain: -7, pan: -0.4, send: 0.2, hum: 5 },
			bass: { inst: "upright", gain: -1, pan: 0, send: 0.04, lp: 1200, hum: 4, o: { T: 0.5 } },
			tom: { inst: "tom", gain: -4, pan: -0.15, send: 0.15, hum: 3 },
			kick: { inst: "kick", gain: -4, pan: 0, send: 0.02, hum: 3 },
			snap: { inst: "snap", gain: -11, pan: 0.3, send: 0.25, hum: 4 },
			clap: { inst: "clap", gain: -11, pan: -0.15, send: 0.3, hum: 5 },
		},
		events: build(),
		dyn: (_track, t) => [0.85, 0.95, 1.0, 1.08][Math.min(3, Math.floor(t / 32))],
		harm: HARM,
		melodyTracks: ["bclar", "clar", "warp"],
		scale: pcSet(["D", "E", "F", "G", "A", "Bb", "C", "C#", "Eb", "B"]),
		notes: "augmented Curl on bass clarinet + strings, bell tolls, tight toms, choir pad",
	};
}
