// SS_Hub_Theme. D minor, 100 BPM, 4/4 with swung 8ths, 40 bars = 96.000 s, seamless loop.
//
//  bars  0-7   A   Curl on celesta over pizz + bass + brushes; second phrase climbs in the major lean
//  bars  8-15  B   inverted answer on clarinet in the relative major (F), celesta sparkle, walking bass
//  bars 16-23  A'  Curl on marimba (F-major Curl in bars 20-21), clarinet countermelody, choir "oo"
//  bars 24-27  bridge: augmented Curl on bass clarinet under a swelling pad, brushes crescendo
//  bars 28-31  breakdown: music box alone (Curl, then fragments over a rocking left hand)
//  bars 32-39  return: everything back, celesta + marimba + clarinet countermelody together

import { arp, cat, harmony, pat, pcSet, pick, seq } from "../lib/theory.mjs";
import { pad, rootFifthBass, stab, walkBass } from "../lib/patterns.mjs";

const HARM = harmony(
	[
		"Dm Dm Bb Gm+A Dm F Gm A7",
		"F C Dm Gm Bb F Gm A7",
		"Dm Dm Bb Gm+A Dm F Gm Bb+A7",
		"Gm Dm Bb A7",
		"Dm Bb Gm A7",
		"Dm Dm Bb Gm+A Dm F Gm+A A7",
	].join(" "),
);
const CURL = "D5:.5 F5:.5 E5:1 A4:1.5 C#5:.5 D5:1";

function build() {
	const ev = [];
	const range = (a, b) => Array.from({ length: b - a }, (_, i) => a + i);

	// ---------------------------------------------------------------- melody
	// A (0-7): celesta
	ev.push(...seq("cel", 0, CURL, { vel: 0.8 }));
	ev.push(...seq("cel", 2, "D5:.5 F5:.5 D5:1 Bb4:1.5 D5:.5", { vel: 0.72 }));
	ev.push(...seq("cel", 3, "G5:1 F5:.5 E5:.5 A4:1 C#5:.5 E5:.5", { vel: 0.72 }));
	ev.push(...seq("cel", 4, "D5:.5 F5:.5 E5:1 A5:1.5 G5:.5", { vel: 0.78 }));
	ev.push(...seq("cel", 5, "F5:1.5 E5:.5 D5:1 C5:1", { vel: 0.7 }));
	ev.push(...seq("cel", 6, "Bb4:1 D5:1 G5:1.5 F5:.5", { vel: 0.72 }));
	ev.push(...seq("cel", 7, "A4:.5 C#5:.5 E5:.5 G5:.5 A5:1", { vel: 0.7 }));
	// B (8-15): clarinet states the inverted answer in bar 10
	ev.push(...seq("clar", 8, "A4:1 C5:1 F5:2", { vel: 0.65 }));
	ev.push(...seq("clar", 9, "E5:1.5 D5:.5 C5:1 G4:1", { vel: 0.65 }));
	ev.push(...seq("clar", 10, "D5:.5 B4:.5 C5:1 G5:1.5 E5:.5", { vel: 0.8 }));
	ev.push(...seq("clar", 11, "D5:1 Bb4:1 G4:2", { vel: 0.7 }));
	ev.push(...seq("clar", 12, "D5:1 F5:1.5 D5:.5 Bb4:1", { vel: 0.7 }));
	ev.push(...seq("clar", 13, "C5:1 A4:1 F4:2", { vel: 0.68 }));
	ev.push(...seq("clar", 14, "G4:1 Bb4:1 D5:1 C5:1", { vel: 0.68 }));
	ev.push(...seq("clar", 15, "C#5:1.5 E5:.5 A4:2", { vel: 0.72 }));
	// celesta sparkle answering in B: little off-beat dyads
	for (let b = 8; b < 16; b++) {
		const sp = pick([[null, null, null, 2, null, null, 4, null], [null, null, 3, null, null, 5, null, null]], "hs", b);
		ev.push(...arp("cel", b, HARM[b][0].name, sp, { lo: 76, vel: 0.42 }));
	}
	// A' (16-23): marimba melody, clarinet countermelody
	ev.push(...seq("mar", 16, CURL, { vel: 0.8, tr: -0 }));
	ev.push(...seq("mar", 18, "F5:1 D5:1 Bb4:1.5 D5:.5", { vel: 0.72 }));
	ev.push(...seq("mar", 19, "G5:1 F5:.5 E5:.5 A4:1 C#5:1", { vel: 0.72 }));
	ev.push(...seq("mar", 20, "F5:.5 A5:.5 G5:1 C5:1.5 E5:.5", { vel: 0.8 })); // F-major Curl
	ev.push(...seq("mar", 21, "F5:1 A5:.5 G5:.5 F5:1 C5:1", { vel: 0.72 }));
	ev.push(...seq("mar", 22, "D5:.5 Bb4:.5 C5:1 G5:1.5 F5:.5", { vel: 0.74 }));
	ev.push(...seq("mar", 23, "D5:1 F5:1 E5:1 C#5:1", { vel: 0.7 }));
	const counter = [
		"F4:2 A4:2",
		"G4:1.5 F4:.5 E4:2",
		"D4:2 F4:2",
		"D4:2 E4:1 G4:1",
		"F4:1 A4:1 D5:2",
		"C5:1.5 A4:.5 F4:2",
		"D4:1.5 G4:.5 Bb4:2",
		"D5:2 G4:1 E4:1",
	];
	counter.forEach((s, i) => ev.push(...seq("clar", 16 + i, s, { vel: 0.6 })));
	// bridge (24-27): augmented Curl (every value x2) on bass clarinet
	ev.push(...seq("bclar", 24, "D4:1 F4:1 E4:2 A3:3 C#4:1 D4:2", { vel: 0.8 }));
	ev.push(...seq("bclar", 27, "C#4:2 E4:2", { vel: 0.7 }));
	ev.push(...seq("cel", 27, "E5:.5 A5:.5 C#6:.5 E6:.5", { beat: 2, vel: 0.5 }));
	// breakdown (28-31): music box alone
	ev.push(...seq("mbox", 28, CURL, { vel: 0.7 }));
	ev.push(...seq("mbox", 29, "D5:2 F5:1 D5:1", { vel: 0.62 }));
	ev.push(...seq("mbox", 30, "Bb4:1 D5:1 G5:2", { vel: 0.62 }));
	ev.push(...seq("mbox", 31, "E5:1 C#5:1 A4:2", { vel: 0.62 }));
	for (let b = 28; b < 32; b++) {
		ev.push(...arp("mbox", b, HARM[b][0].name, [0, 1, 2, 1, 3, 2, 1, 2], { lo: 50, vel: 0.34, accent: 0.2 }));
	}
	// return (32-39)
	ev.push(...seq("cel", 32, CURL, { vel: 0.85 }));
	ev.push(...seq("cel", 34, "D5:.5 F5:.5 D5:1 Bb4:1.5 D5:.5", { vel: 0.75 }));
	ev.push(...seq("cel", 35, "G5:1 F5:.5 E5:.5 A4:1 C#5:.5 E5:.5", { vel: 0.75 }));
	ev.push(...seq("cel", 36, "D5:.5 F5:.5 E5:1 A5:1.5 G5:.5", { vel: 0.8 }));
	ev.push(...seq("cel", 37, "F5:1.5 E5:.5 D5:1 C5:1", { vel: 0.72 }));
	ev.push(...seq("cel", 38, "Bb4:1 D5:1 G5:.5 F5:.5 E5:.5 C#5:.5", { vel: 0.74 }));
	ev.push(...seq("cel", 39, "A4:.5 C#5:.5 E5:.5 G5:.5 A5:1 E5:.5 C#5:.5", { vel: 0.72 }));
	ev.push(...seq("mar", 32, CURL, { vel: 0.7, tr: -12 }));
	ev.push(...seq("mar", 34, "D5:.5 F5:.5 D5:1 Bb4:1.5 D5:.5", { vel: 0.65, tr: -12 }));
	ev.push(...seq("mar", 36, "D5:.5 F5:.5 E5:1 A5:1.5 G5:.5", { vel: 0.68, tr: -12 }));
	ev.push(...seq("mar", 38, "Bb4:1 D5:1 G5:1.5 A4:.5", { vel: 0.66, tr: -12 }));
	const counterRet = [
		"F4:2 A4:2",
		"G4:1.5 F4:.5 E4:2",
		"D4:2 F4:2",
		"D4:2 E4:1 G4:1",
		"F4:1 A4:1 D5:2",
		"C5:1.5 A4:.5 F4:2",
		"D4:1.5 G4:.5 A4:1 C#5:1",
		"E4:2 G4:1 A4:1",
	];
	counterRet.forEach((s, i) => ev.push(...seq("clar", 32 + i, s, { vel: 0.6 })));

	// ---------------------------------------------------------------- accompaniment
	for (let b = 0; b < 40; b++) {
		const sec = b < 8 ? "A" : b < 16 ? "B" : b < 24 ? "A2" : b < 28 ? "br" : b < 32 ? "bd" : "ret";
		const ch = HARM[b][0].name;
		if (sec === "bd") continue; // music box alone
		// pizzicato
		for (const c of HARM[b]) {
			const sparse = sec === "A" || sec === "br";
			const options = sparse
				? [[0, null, 2, 1, null, 2, 1, null], [0, null, 1, null, 2, 1, null, 2]]
				: [[0, 2, 1, 2, 0, 2, 1, 2], [0, 1, 2, 3, 2, 1, 2, 1], [2, 1, 0, 1, 2, 3, 2, 1]];
			const patt = pick(options, "hp", b);
			const steps = c.d * 2;
			const q = sec === "br" ? patt.map((x, i) => (i % 2 ? null : x)) : patt;
			ev.push(...arp("pizz", b, c.name, q.slice(c.t * 2, c.t * 2 + steps), { lo: 60, beat: c.t, vel: sec === "B" ? 0.55 : 0.48 }));
		}
		// bass: root-fifth in A/A'/return, walking in B and bridge
		if (sec === "B" || sec === "br") ev.push(...walkBass("bass", b, HARM, { vel: 0.8 }));
		else ev.push(...rootFifthBass("bass", b, HARM, { vel: 0.85, approach: b % 4 === 3 }));
		// brushes (swung 8ths): ghost on 1 and 3, soft swish on 2 and 4
		const brushPat = sec === "br" ? "oXoXoXoX" : "o.X.o.Xo";
		ev.push(...pat("brush", b, brushPat, { step: 0.5, vel: sec === "A" ? 0.45 : 0.55, map: { X: { o: { long: 1.6 }, v: 1.1 } } }));
		// soft kick
		if (sec !== "br" || b >= 26) ev.push(...pat("kick", b, sec === "A" ? "x...x..." : "x...x.x.", { step: 0.5, vel: sec === "A" ? 0.5 : 0.58 }));
		// snaps on 2 and 4 from B onwards
		if (sec === "B" || sec === "A2" || sec === "ret") ev.push(...pat("snap", b, ".x.x", { step: 1, vel: 0.42 }));
		// muted piano comping
		if (sec === "B" || sec === "ret" || (sec === "A2" && b >= 20)) {
			for (const c of HARM[b]) ev.push(...stab("piano", b, c.name, c.d >= 4 ? [1.5, 3.5] : [c.t + 1.5], { lo: 55, n: 3, vel: 0.42, d: 0.5 }));
		}
		if (sec === "br") ev.push(...stab("piano", b, ch, [0], { lo: 53, n: 4, d: 3.8, vel: 0.4 }));
		// choir "oo" pads
		if (sec === "A2" || sec === "br" || sec === "ret") {
			ev.push(...pad("choir", b, HARM[b], { lo: 57, n: 3, vel: sec === "br" ? 0.3 + (b - 24) * 0.07 : 0.3 }));
		}
	}
	// bridge riser: pizz eighth-note climb in bar 27, tom roll fill from the kit
	ev.push(...arp("pizz", 27, "A7", [0, 1, 2, 3, 4, 5, 6, 7], { lo: 57, vel: 0.5 }));
	return ev;
}

export function hub() {
	return {
		stem: "SS_Hub_Theme",
		bpm: 100,
		bpb: 4,
		bars: 40,
		loop: true,
		swing: 0.1,
		lufs: -20,
		reverb: { room: 0.84, damp: 0.5, wet: 0.55, preDelayMs: 20 },
		tracks: {
			cel: { inst: "celesta", gain: -3, pan: 0.25, send: 0.45, hum: 8 },
			mar: { inst: "marimba", gain: -5, pan: 0.35, send: 0.25, hum: 8 },
			clar: { inst: "clarinet", gain: -2, pan: -0.2, send: 0.3, hum: 14 },
			bclar: { inst: "clarinet", gain: -2, pan: -0.1, send: 0.3, hum: 12, o: { bass: true } },
			mbox: { inst: "musicbox", gain: -1, pan: 0.05, send: 0.5, hum: 10 },
			pizz: { inst: "pizz", gain: -7, pan: -0.4, send: 0.2, hum: 6 },
			bass: { inst: "upright", gain: -2, pan: 0, send: 0.05, lp: 1300, hum: 6, o: { T: 0.8 } },
			brush: { inst: "brush", gain: -11, pan: 0.15, send: 0.15, hum: 6 },
			kick: { inst: "kick", gain: -6, pan: 0, send: 0.02, hum: 4 },
			snap: { inst: "snap", gain: -12, pan: 0.35, send: 0.3, hum: 5 },
			piano: { inst: "piano", gain: -8, pan: -0.45, send: 0.3, hum: 8 },
			choir: { inst: "choir", gain: -12, pan: 0, send: 0.6, hum: 0 },
		},
		events: build(),
		dyn: (track, t) => {
			const b = t / 4;
			if (b < 8) return 0.85;
			if (b < 16) return 1.0;
			if (b < 24) return 0.95;
			if (b < 28) return 0.85 + (b - 24) * 0.08;
			if (b < 32) return 0.8;
			return 1.05;
		},
		harm: HARM,
		melodyTracks: ["cel", "mar", "clar", "bclar", "mbox"],
		scale: pcSet(["D", "E", "F", "G", "A", "Bb", "C", "C#", "B"]),
		notes: "A celesta / B clarinet inverted answer / A' marimba + countermelody / bridge augmented Curl / music-box breakdown / return",
	};
}
