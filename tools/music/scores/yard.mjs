// SS_Yard_Theme. F major, 92 BPM, straight 4/4, 32 bars (83.478 s), seamless loop. No drum kit.
// The major Curl (F A G C E F) on music box and marimba.
//
//  bars  0-7   A   music box melody over bouncing marimba dyads, pizz and plucked bass
//  bars  8-15  B   marimba melody, music-box twinkles on top (relative minor colour)
//  bars 16-23  A'  music box melody again with a bouncing marimba line and soft piano
//  bars 24-31  C   call and response: music box asks, marimba answers; leans on C into the loop

import { arp, harmony, pat, pcSet, pick, seq } from "../lib/theory.mjs";
import { rootFifthBass, stab } from "../lib/patterns.mjs";

const HARM = harmony(
	[
		"F F Bb C F Dm Bb C",
		"Dm Bb F C Dm Bb C F",
		"F F Bb C F Dm Gm C",
		"Gm Dm Bb C Gm Am Bb C",
	].join(" "),
);

function build() {
	const ev = [];
	const mb = (bar, s, vel = 0.72, tr = 0) => ev.push(...seq("mbox", bar, s, { vel, tr }));
	const ma = (bar, s, vel = 0.72) => ev.push(...seq("mar", bar, s, { vel }));
	// A
	mb(0, "F5:.5 A5:.5 G5:1 C5:1.5 E5:.5", 0.8);
	mb(1, "F5:1 r:1 C5:.5 D5:.5 E5:1");
	mb(2, "D5:.5 F5:.5 D5:1 C5:1.5 Bb4:.5");
	mb(3, "C5:1 E5:1 G5:1 E5:1");
	mb(4, "A5:.5 C6:.5 Bb5:1 F5:1.5 A5:.5", 0.78);
	mb(5, "A5:1 F5:1 D5:2");
	mb(6, "Bb4:1 D5:1 F5:2");
	mb(7, "E5:1 D5:1 C5:2");
	// B: marimba melody
	ma(8, "D5:1 F5:.5 A5:.5 G5:1 F5:1", 0.8);
	ma(9, "D5:1 F5:1 Bb4:2");
	ma(10, "A4:.5 C5:.5 F5:1 E5:1 C5:1");
	ma(11, "E5:1 G5:1 E5:1 D5:1");
	ma(12, "F5:.5 E5:.5 D5:1 A4:1 D5:1");
	ma(13, "Bb4:1 C5:1 D5:1 F5:1");
	ma(14, "G5:1 E5:1 C5:2");
	ma(15, "A4:1 C5:1 F5:2");
	for (let b = 8; b < 16; b += 2) {
		ev.push(...arp("mbox", b, HARM[b][0].name, [null, null, null, null, 2, 3, 4, 5], { lo: 72, vel: 0.4 }));
		ev.push(...arp("mbox", b + 1, HARM[b + 1][0].name, [null, 4, null, 3, null, null, 5, null], { lo: 72, vel: 0.36 }));
	}
	// A': music box again, last bars retargeted to Gm
	mb(16, "F5:.5 A5:.5 G5:1 C5:1.5 E5:.5", 0.82);
	mb(17, "F5:1 r:1 C5:.5 D5:.5 E5:1");
	mb(18, "D5:.5 F5:.5 D5:1 C5:1.5 Bb4:.5");
	mb(19, "C5:1 E5:1 G5:1 E5:1");
	mb(20, "A5:.5 C6:.5 Bb5:1 F5:1.5 A5:.5", 0.8);
	mb(21, "A5:1 F5:1 D5:2");
	mb(22, "Bb4:1 D5:1 G5:2");
	mb(23, "E5:1 D5:1 C5:2");
	// C: call (music box) and response (marimba)
	mb(24, "D5:.5 Bb4:.5 D5:1 G5:2");
	mb(25, "F5:.5 A5:.5 G5:1 F5:2");
	mb(26, "D5:1 F5:1 Bb5:2");
	mb(27, "C6:1 G5:1 E5:2", 0.8);
	ma(28, "D5:.5 Bb4:.5 D5:1 G5:2", 0.78);
	ma(29, "E5:.5 C5:.5 E5:1 A5:2", 0.78);
	ma(30, "D5:1 F5:1 A5:1 F5:1", 0.78);
	ma(31, "G5:1 E5:1 C5:1 E5:1", 0.8);
	for (let b = 28; b < 32; b++) {
		ev.push(...arp("mbox", b, HARM[b][0].name, [null, null, 2, null, null, 3, null, 4], { lo: 74, vel: 0.36 }));
	}

	for (let b = 0; b < 32; b++) {
		const sec = Math.floor(b / 8);
		for (const c of HARM[b]) {
			// pizz bounce
			const p = pick([[0, null, 2, null, 1, null, 2, null], [0, null, 1, null, 2, null, 3, null], [2, null, 1, null, 0, null, 1, null]], "yp", b);
			ev.push(...arp("pizz", b, c.name, p.slice(c.t * 2, c.t * 2 + c.d * 2), { lo: 55, beat: c.t, vel: 0.5 }));
			// marimba off-beat dyads in A, A', and under the C call
			if (sec === 0 || sec === 2 || (sec === 3 && b < 28)) {
				ev.push(...stab("mar", b, c.name, c.d >= 4 ? [1.5, 3.5] : [c.t + 1.5], { lo: 60, n: 2, d: 0.4, vel: 0.36 }));
			}
			// soft piano warmth
			if (sec === 2 || (sec === 3 && b >= 28)) ev.push(...stab("piano", b, c.name, [0, 2], { lo: 52, n: 3, d: 1.5, vel: 0.34 }));
		}
		ev.push(...rootFifthBass("bass", b, HARM, { lo: 36, vel: 0.85, approach: b % 4 === 3 }));
		// light shaker, grows a little in the C section
		ev.push(...pat("shaker", b, sec === 3 ? "x.o.x.o.x.o.xxo." : "o.x.o.x.", { step: sec === 3 ? 0.25 : 0.5, vel: 0.4, o: { tau: 0.035 } }));
	}
	return ev;
}

export function yard() {
	return {
		stem: "SS_Yard_Theme",
		bpm: 92,
		bpb: 4,
		bars: 32,
		loop: true,
		lufs: -20,
		reverb: { room: 0.72, damp: 0.55, wet: 0.45, preDelayMs: 14 },
		tracks: {
			mbox: { inst: "musicbox", gain: -1, pan: -0.15, send: 0.45, hum: 9 },
			mar: { inst: "marimba", gain: -3, pan: 0.3, send: 0.22, hum: 8 },
			pizz: { inst: "pizz", gain: -7, pan: -0.4, send: 0.2, hum: 6 },
			bass: { inst: "upright", gain: -2, pan: 0, send: 0.05, lp: 1300, hum: 6, o: { T: 0.8 } },
			shaker: { inst: "shaker", gain: -16, pan: 0.3, send: 0.1, hum: 4 },
			piano: { inst: "piano", gain: -9, pan: -0.45, send: 0.3, hum: 8 },
		},
		events: build(),
		dyn: (_track, t) => [0.88, 1.0, 0.95, 1.05][Math.min(3, Math.floor(t / 32))],
		harm: HARM,
		melodyTracks: ["mbox", "mar"],
		scale: pcSet(["F", "G", "A", "Bb", "C", "D", "E"]),
		notes: "major Curl on music box and marimba; plucked bass, shaker, no kit",
	};
}
