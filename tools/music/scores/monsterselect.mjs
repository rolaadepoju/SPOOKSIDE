// SS_MonsterSelect. D minor, 120 BPM, 4/4, 16 bars = 32.000 s, seamless loop that BUILDS inside the loop:
//  bars  0-3   toms + sparse pizz, a warped bell strike; the Curl teased as a three-note fragment
//  bars  4-7   bass, kick, snaps join; celesta tries the whole Curl, then the inverted fragment
//  bars  8-11  shaker, claps, marimba ostinato; clarinet states the Curl, then the inverted answer
//  bars 12-15  full: Curl in 16ths on celesta over clarinet, tom run, rising fill into the loop point

import { arp, harmony, pat, pcSet, pick, seq } from "../lib/theory.mjs";
import { rootFifthBass } from "../lib/patterns.mjs";

const HARM = harmony("Dm Dm Bb A Dm Gm Bb A7 Dm Bb Gm A Dm Bb A A7");

function build() {
	const ev = [];
	const S = (track, bar, s, vel = 0.75, beat = 0) => ev.push(...seq(track, bar, s, { vel, beat }));
	// melody
	ev.push({ track: "bell", t: 0, d: 2, p: 62, v: 0.9 });
	S("cel", 3, "D5:.5 F5:.5 E5:1", 0.6, 2);
	S("cel", 4, "D5:.5 F5:.5 E5:1 A4:1.5 C#5:.5 D5:1", 0.75);
	S("cel", 6, "D5:.5 B4:.5 C5:1", 0.65);
	S("cel", 7, "G5:1.5 E5:.5 C#5:1 E5:1", 0.65);
	S("clar", 8, "D5:.5 F5:.5 E5:1 A4:1.5 C#5:.5 D5:1", 0.85);
	S("clar", 10, "D5:.5 B4:.5 C5:1 G5:1.5 E5:.5 D5:1", 0.85);
	S("clar", 12, "D5:.5 F5:.5 E5:1 A4:1.5 C#5:.5 D5:1", 0.9);
	S("clar", 14, "G5:1 F5:1 E5:1 C#5:1", 0.85);
	ev.push({ track: "clar", t: 15 * 4 + 3, d: 1, p: 74, v: 0.7 });
	S("cel", 12, "D6:.25 F6:.25 E6:.5 A5:.75 C#6:.25 D6:.5", 0.7, 0);
	S("cel", 13, "D6:.25 F6:.25 E6:.5 A5:.75 C#6:.25 D6:.5", 0.6, 1);
	S("cel", 14, "D6:.5 F6:.5 E6:1 A5:1 C#6:1", 0.7);
	ev.push(...arp("cel", 15, "A7", [0, 1, 2, 3, 4, 5, 6, 7], { lo: 69, step: 0.5, vel: 0.5 }));
	ev.push({ track: "bell", t: 15 * 4 + 3.5, d: 1, p: 69, v: 0.7 });

	const map = { a: { p: 57 }, b: { p: 53 }, c: { p: 50 }, d: { p: 45, v: 1.1 } };
	for (let b = 0; b < 16; b++) {
		const sec = Math.floor(b / 4);
		const ch = HARM[b][0].name;
		// toms: sparse -> busier
		const tp = [["x..x..x.", "x..x...x"], ["x..x.x.x", "x.x..x.x"], ["x.xx.x.x", "x.xx.xxx"], ["x.xxx.xx", "xxx.xxxx"]][sec];
		ev.push(...pat("tom", b, pick(tp, "ms", b), { step: 0.5, p: sec >= 2 ? 50 : 45, vel: 0.55 + sec * 0.06 }));
		if (b % 4 === 3) ev.push(...pat("tom", b, sec === 3 ? "abcdabcd" : "abcd", { step: sec === 3 ? 0.125 : 0.25, beat: sec === 3 ? 3 : 3, vel: 0.7, map }));
		// pizz arps
		for (const c of HARM[b]) {
			const p = sec === 0 ? [0, null, null, 1, null, null, 2, null] : pick([[0, 2, 1, 2, 0, 2, 1, 2], [0, 1, 2, 3, 2, 1, 2, 1]], "mp", b);
			ev.push(...arp("pizz", b, c.name, p.slice(c.t * 2, c.t * 2 + c.d * 2), { lo: 57, beat: c.t, vel: 0.5 + sec * 0.04 }));
		}
		if (sec >= 1) {
			ev.push(...rootFifthBass("bass", b, HARM, { lo: 33, vel: 0.85, approach: b % 4 === 3 }));
			ev.push(...pat("kick", b, "x.x.", { step: 1, vel: 0.75 }));
			ev.push(...pat("snap", b, ".x.x", { step: 1, vel: 0.6 }));
		}
		if (sec >= 2) {
			ev.push(...pat("clap", b, ".x.x", { step: 1, vel: 0.55 }));
			ev.push(...pat("shaker", b, b % 2 ? "X.o.x.o.X.oxx.o." : "X.o.x.o.X.o.xxo.", { step: 0.25, vel: 0.65 }));
			ev.push(...arp("mar", b, ch, [0, 2, 1, 2, 3, 2, 1, 2], { lo: 57, vel: 0.52 }));
		} else if (b >= 6) {
			ev.push(...arp("mar", b, ch, [null, 2, null, 1, null, 2, null, 3], { lo: 57, vel: 0.45 }));
		}
	}
	return ev;
}

export function monsterSelect() {
	return {
		stem: "SS_MonsterSelect",
		bpm: 120,
		bpb: 4,
		bars: 16,
		loop: true,
		lufs: -18,
		reverb: { room: 0.7, damp: 0.55, wet: 0.42, preDelayMs: 10 },
		tracks: {
			tom: { inst: "tom", gain: -4, pan: -0.15, send: 0.15, hum: 4 },
			pizz: { inst: "pizz", gain: -5, pan: -0.4, send: 0.18, hum: 5 },
			bass: { inst: "upright", gain: -1, pan: 0, send: 0.04, lp: 1300, hum: 5, o: { T: 0.7 } },
			kick: { inst: "kick", gain: -4, pan: 0, send: 0.02, hum: 3 },
			snap: { inst: "snap", gain: -10, pan: 0.3, send: 0.25, hum: 4 },
			clap: { inst: "clap", gain: -12, pan: -0.15, send: 0.3, hum: 5 },
			shaker: { inst: "shaker", gain: -14, pan: 0.2, send: 0.1, hum: 3, o: { tau: 0.025 } },
			mar: { inst: "marimba", gain: -5, pan: 0.4, send: 0.2, hum: 6 },
			cel: { inst: "celesta", gain: -4, pan: 0.2, send: 0.4, hum: 5 },
			clar: { inst: "clarinet", gain: -1, pan: -0.1, send: 0.3, hum: 10 },
			bell: { inst: "warpbell", gain: -7, pan: 0, send: 0.6, hum: 0 },
		},
		events: build(),
		dyn: (_track, t) => [0.82, 0.92, 1.0, 1.08][Math.min(3, Math.floor(t / 16))],
		harm: HARM,
		melodyTracks: ["cel", "clar"],
		scale: pcSet(["D", "E", "F", "G", "A", "Bb", "C", "C#", "B"]),
		notes: "builds across the loop: toms/pizz -> bass+kick+snaps -> marimba/shaker/claps + clarinet Curl -> 16th Curl + fill",
	};
}
