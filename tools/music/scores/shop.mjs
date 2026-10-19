// SS_Shop_Theme. D minor waltz, 84 BPM, 3/4, 30 bars (64.286 s), seamless loop.
// The Curl crosses the bar line (the A4 lands on beat 3 and rings into bar 2: a little hemiola).
//
//  bars  0-7   A   music box states the Curl; piano oom-pah-pah, creaky plucked bass, ticking woodblock
//  bars  8-15  B   piano melody in the relative major with a sustained clarinet third and light pizz
//  bars 16-23  A'  muted piano states the Curl; music box twinkles above
//  bars 24-29  tag winding down through Em7b5 and the dominant, into the loop

import { arp, harmony, pat, pcSet, seq, voice } from "../lib/theory.mjs";
import { stab, waltzBass } from "../lib/patterns.mjs";

const BPB = 3;
const HARM = harmony(
	[
		"Dm Dm A7 Dm Gm Dm A7 Dm",
		"F C Dm Bb Gm C F A7",
		"Dm Dm A7 Dm Gm Dm Bb A7",
		"Gm Bb Em7b5 A7 Dm A7",
	].join(" "),
	BPB,
);

function build() {
	const ev = [];
	const put = (track, bar, s, vel) => ev.push(...seq(track, bar, s, { bpb: BPB, vel }));
	// A: music box
	put("mbox", 0, "D5:.5 F5:.5 E5:1 A4:1.5 C#5:.5 D5:1 r:1", 0.78);
	put("mbox", 2, "E5:1 C#5:1 A4:1", 0.66);
	put("mbox", 3, "D5:1 F5:1 A5:1", 0.66);
	put("mbox", 4, "Bb4:1 D5:1 G5:1", 0.66);
	put("mbox", 5, "F5:1.5 E5:.5 D5:1", 0.66);
	put("mbox", 6, "E5:1 C#5:1 A4:1", 0.64);
	put("mbox", 7, "D5:3", 0.6);
	// B: piano melody
	put("piano", 8, "A4:1 C5:1 F5:1", 0.62);
	put("piano", 9, "E5:1.5 D5:.5 C5:1", 0.6);
	put("piano", 10, "D5:1 F5:1 A5:1", 0.62);
	put("piano", 11, "Bb5:1.5 A5:.5 F5:1", 0.62);
	put("piano", 12, "G5:1 Bb4:1 D5:1", 0.6);
	put("piano", 13, "E5:1 G5:1 C6:1", 0.62);
	put("piano", 14, "A5:2 F5:1", 0.62);
	put("piano", 15, "E5:1 C#5:1 A4:1", 0.6);
	// A': piano states the Curl, music box twinkles
	put("piano", 16, "D5:.5 F5:.5 E5:1 A4:1.5 C#5:.5 D5:1 r:1", 0.7);
	put("piano", 18, "E5:1 A5:1 G5:1", 0.62);
	put("piano", 19, "F5:2 D5:1", 0.6);
	put("piano", 20, "G5:1 Bb4:1 D5:1", 0.6);
	put("piano", 21, "F5:1.5 E5:.5 D5:1", 0.6);
	put("piano", 22, "D5:1 F5:1 Bb4:1", 0.6);
	put("piano", 23, "C#5:1 E5:1 A4:1", 0.6);
	// tag
	put("mbox", 24, "Bb4:1 D5:1 G5:1", 0.62);
	put("mbox", 25, "F5:1.5 D5:.5 Bb4:1", 0.62);
	put("mbox", 26, "G5:1 E5:1 Bb4:1", 0.62);
	put("mbox", 27, "A4:1 C#5:1 E5:1", 0.62);
	put("mbox", 28, "D5:.5 F5:.5 E5:1 A4:1", 0.7);
	put("mbox", 29, "C#5:1 E5:1 G5:1", 0.62);

	for (let b = 0; b < 30; b++) {
		const sec = b < 8 ? 0 : b < 16 ? 1 : b < 24 ? 2 : 3;
		// creaky plucked bass
		ev.push(...waltzBass("bass", b, HARM, { lo: 33, vel: 0.8 }));
		// piano oom-pah-pah (not while piano carries the melody)
		if (sec !== 1 && !(sec === 2)) for (const c of HARM[b]) ev.push(...stab("piano", b, c.name, [c.t + 1, c.t + 2].filter((x) => x < c.t + c.d), { lo: 53, n: 3, bpb: BPB, d: 0.6, vel: 0.36 }));
		if (sec === 1 || sec === 2) for (const c of HARM[b]) ev.push(...stab("pianoL", b, c.name, [c.t + 1, c.t + 2].filter((x) => x < c.t + c.d), { lo: 48, n: 3, bpb: BPB, d: 0.6, vel: 0.3 }));
		// ticking clock: tock on 1, tick on 2 and 3
		ev.push(...pat("wood", b, "x..", { step: 1, bpb: BPB, p: 88, vel: 0.5 }));
		ev.push(...pat("wood", b, ".xx", { step: 1, bpb: BPB, p: 93, vel: 0.34 }));
		// pizz in B and the tag; clarinet sustained third in B
		if (sec === 1 || sec === 3) for (const c of HARM[b]) ev.push(...arp("pizz", b, c.name, [null, 1, 2].slice(Math.round(c.t), Math.round(c.t + c.d)), { lo: 60, step: 1, bpb: BPB, beat: c.t, vel: 0.46 }));
		if (sec === 1) ev.push({ track: "clar", t: b * BPB, d: 2.9, p: voice(HARM[b][0].name, 62)[1], v: 0.42 });
		if (sec === 2) ev.push(...arp("mbox", b, HARM[b][0].name, [null, null, 3], { lo: 72, step: 1, bpb: BPB, vel: 0.34 }));
	}
	for (const b of [0, 8, 16, 24]) ev.push({ track: "creak", t: b * BPB, d: 1.6, p: 63, v: 0.5 });
	return ev;
}

export function shop() {
	return {
		stem: "SS_Shop_Theme",
		bpm: 84,
		bpb: BPB,
		bars: 30,
		loop: true,
		lufs: -20,
		reverb: { room: 0.62, damp: 0.6, wet: 0.35, preDelayMs: 8 },
		tracks: {
			mbox: { inst: "musicbox", gain: -1, pan: -0.15, send: 0.4, hum: 10 },
			piano: { inst: "piano", gain: -3, pan: -0.3, send: 0.25, hum: 8 },
			pianoL: { inst: "piano", gain: -9, pan: 0.2, send: 0.25, hum: 8 },
			bass: { inst: "upright", gain: -2, pan: 0, send: 0.04, lp: 900, hum: 7, o: { T: 1.1 } },
			wood: { inst: "woodblock", gain: -15, pan: 0.45, send: 0.1, hum: 3 },
			pizz: { inst: "pizz", gain: -8, pan: 0.35, send: 0.2, hum: 6 },
			clar: { inst: "clarinet", gain: -9, pan: -0.45, send: 0.3, hum: 10 },
			creak: { inst: "creak", gain: -20, pan: 0.5, send: 0.3, hum: 0 },
		},
		events: build(),
		dyn: (_track, t) => [0.9, 1.0, 0.95, 0.88][Math.min(3, Math.floor(t / BPB / 8))],
		harm: HARM,
		melodyTracks: ["mbox", "piano"],
		scale: pcSet(["D", "E", "F", "G", "A", "Bb", "C", "C#"]),
		notes: "waltz: music box Curl, piano, creaky bass, woodblock ticks",
	};
}
