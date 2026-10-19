// One-shot stings and result jingles (not loops). All built on the Curl.
// Event times are in beats; seq(track, bar, str, {beat}) puts a note string at bar*4+beat.

import { arp, pat, pcSet, seq } from "../lib/theory.mjs";

const TR = {
	cel: { inst: "celesta", gain: -2, pan: 0.2, send: 0.45, hum: 2 },
	mbox: { inst: "musicbox", gain: -2, pan: -0.15, send: 0.45, hum: 3 },
	mar: { inst: "marimba", gain: -4, pan: 0.35, send: 0.25, hum: 2 },
	clar: { inst: "clarinet", gain: -2, pan: -0.15, send: 0.3, hum: 3 },
	pizz: { inst: "pizz", gain: -3, pan: -0.35, send: 0.25, hum: 2 },
	bass: { inst: "upright", gain: -2, pan: 0, send: 0.05, lp: 1300, hum: 2, o: { T: 0.9 } },
	piano: { inst: "piano", gain: -6, pan: -0.4, send: 0.3, hum: 3 },
	snap: { inst: "snap", gain: -8, pan: 0.3, send: 0.25, hum: 0 },
	tom: { inst: "tom", gain: -4, pan: -0.15, send: 0.2, hum: 2 },
	choir: { inst: "choir", gain: -11, pan: 0, send: 0.6, hum: 0 },
	str: { inst: "strings", gain: -7, pan: 0, send: 0.4, hum: 2 },
	toll: { inst: "toll", gain: -8, pan: 0, send: 0.5, hum: 0 },
	warp: { inst: "warpbell", gain: -6, pan: 0.2, send: 0.55, hum: 2 },
	wood: { inst: "woodblock", gain: -14, pan: 0.4, send: 0.1, hum: 0 },
};

function sting(stem, { bpm, bars, lengthSec, fadeSec = 0.6, tracks, events, reverb, key }) {
	return {
		stem,
		bpm,
		bpb: 4,
		bars,
		loop: false,
		lufs: -17,
		lengthSec,
		fadeSec,
		tailSec: 4,
		reverb: reverb ?? { room: 0.78, damp: 0.5, wet: 0.55, preDelayMs: 14 },
		tracks: Object.fromEntries(tracks.map((t) => [t, TR[t]])),
		events,
		comp: { thresh: -20, ratio: 2.2 },
		scale: pcSet(["D", "E", "F", "F#", "G", "A", "Bb", "C", "C#", "B", "Eb"]),
		melodyTracks: [],
		notes: key ?? "",
	};
}

const N = (name) => seq("x", 0, name + ":1")[0].p;
/** Chord/hit helper: notes sounded together at beat t. */
const ch = (track, t, notes, d, v = 0.7) => notes.map((n) => ({ track, t, d, p: N(n), v }));
const ROLL = { a: { p: 50 }, b: { p: 52 }, c: { p: 55 }, d: { p: 57, v: 1.1 } };

export function readySting() {
	const ev = [
		...seq("cel", 0, "D5:.25 F#5:.25 E5:.25 A4:.25 C#5:.25 D5:.25", { vel: 0.8 }),
		...ch("pizz", 1.5, ["D4", "A4", "D5", "F#5"], 1, 0.9),
		...ch("bass", 1.5, ["D2"], 1, 0.9),
		...ch("cel", 1.5, ["D6", "A6"], 2, 0.8),
		...pat("snap", 0, "x", { vel: 0.9, beat: 1.5 }),
	];
	return sting("SS_Ready_Sting", { bpm: 120, bars: 2, lengthSec: 1.7, fadeSec: 0.45, tracks: ["cel", "pizz", "bass", "snap"], events: ev, key: "D major ending" });
}

export function topKeepersSting() {
	const ev = [
		// beats 0-5: D minor, drum roll under the Curl
		...pat("tom", 0, "x.x.xxxx", { step: 0.5, p: 45, vel: 0.6 }),
		...seq("clar", 0, "D5:.5 F5:.5 E5:1 A4:1.5 C#5:.5 D5:1", { vel: 0.85 }),
		...seq("cel", 0, "D6:.5 F6:.5 E6:1 A5:1.5 C#6:.5 D6:1", { vel: 0.7 }),
		...ch("pizz", 0, ["D4", "F4", "A4"], 1, 0.8),
		...ch("pizz", 2, ["D4", "F4", "A4"], 1, 0.7),
		...ch("bass", 0, ["D2"], 2, 0.9),
		// beats 5-6.5: dominant flourish on A major
		...arp("cel", 1, "A", [0, 1, 2, 3, 4, 5], { lo: 69, step: 0.25, beat: 1, vel: 0.7 }),
		...pat("tom", 1, "abcdabcd", { step: 0.1875, beat: 1, vel: 0.65, map: ROLL }),
		...ch("str", 5, ["A3", "E4"], 4, 0.7),
		...ch("bass", 5, ["A1"], 3, 0.9),
		// beats 6.5-9: the major Curl diminished into 16ths
		...seq("cel", 1, "D6:.25 F#6:.25 E6:.5 A5:.75 C#6:.25 D6:.5", { beat: 2.5, vel: 0.85 }),
		...seq("clar", 1, "D5:.25 F#5:.25 E5:.5 A4:.75 C#5:.25 D5:.5", { beat: 2.5, vel: 0.85 }),
		...seq("mar", 1, "D4:.25 F#4:.25 E4:.5 A3:.75 C#4:.25 D4:.5", { beat: 2.5, vel: 0.8 }),
		// beat 9: held D major chord with bell
		...ch("toll", 9, ["D3"], 5, 0.8),
		...ch("warp", 9, ["D5"], 3, 0.8),
		...ch("choir", 9, ["D4", "A4", "D5", "F#5"], 5, 0.8),
		...ch("str", 9, ["D3", "A3", "F#4"], 5, 0.8),
		...ch("bass", 9, ["D2"], 2, 1),
		...ch("cel", 9, ["D6", "F#6", "A6", "D7"], 4, 0.7),
		...ch("pizz", 9, ["D4", "A4", "D5", "F#5"], 1, 0.85),
		...ch("tom", 9, ["D2"], 1, 0.9).map((e) => ({ ...e, p: 43 })),
	];
	return sting("SS_Results_TopKeepers", {
		bpm: 120,
		bars: 4,
		lengthSec: 7.2,
		fadeSec: 0.9,
		tracks: ["cel", "clar", "mar", "pizz", "bass", "tom", "str", "choir", "toll", "warp"],
		events: ev,
		key: "D minor to D major (Picardy), fanfare",
	});
}

export function finishSting() {
	const ev = [
		...seq("mbox", 0, "D5:.5 F5:.5 E5:1 A4:1.5 C#5:.5", { vel: 0.75 }),
		...seq("mar", 0, "D4:.5 F4:.5 E4:1 A3:1.5 C#4:.5", { vel: 0.7 }),
		...ch("pizz", 0, ["D4", "F4", "A4"], 1, 0.7),
		...ch("pizz", 2, ["D4", "F4", "A4"], 1, 0.6),
		...ch("bass", 0, ["D2"], 2, 0.8),
		...seq("mbox", 1, "D5:1 F5:.5 G5:.5 A5:1 G5:1", { vel: 0.7 }),
		...ch("pizz", 4, ["Bb3", "D4", "F4"], 1, 0.6),
		...ch("pizz", 6, ["C4", "E4", "G4"], 1, 0.6),
		...ch("bass", 4, ["Bb1"], 2, 0.8),
		...ch("bass", 6, ["C2"], 2, 0.8),
		...seq("mbox", 2, "C6:.5 A5:.5 F5:3", { vel: 0.8 }),
		...ch("piano", 8, ["F3", "A3", "C4", "F4"], 3, 0.6),
		...ch("pizz", 8, ["F4", "A4", "C5"], 1, 0.75),
		...ch("bass", 8, ["F2"], 2, 0.9),
		...ch("mbox", 9, ["F6", "A6", "C7"], 3, 0.5),
		...ch("clar", 8, ["F4"], 3, 0.55),
	];
	return sting("SS_Results_Finish", {
		bpm: 108,
		bars: 3,
		lengthSec: 5.4,
		fadeSec: 1.0,
		tracks: ["mbox", "mar", "pizz", "bass", "piano", "clar"],
		events: ev,
		key: "D minor to F major, friendly",
	});
}

export function practiceSting() {
	const ev = [
		...seq("mbox", 0, "A5:.25 C6:.25 F6:.25 A6:.25 G6:.5", { vel: 0.7 }),
		...seq("mbox", 0, "F6:.25 E6:.25 D6:.25 C6:.25", { beat: 2, vel: 0.65 }),
		...seq("mar", 0, "F4:.5 A4:.5", { beat: 3, vel: 0.55 }),
		...seq("pizz", 1, "F3:.5 C3:1.5", { vel: 0.9 }),
		...seq("mbox", 1, "Bb5:.5 A5:1.5", { beat: 1.5, vel: 0.5 }),
		...ch("mbox", 6, ["F5", "A5", "C6"], 2, 0.5),
	];
	return sting("SS_Results_Practice", {
		bpm: 120,
		bars: 2,
		lengthSec: 4.0,
		fadeSec: 0.9,
		tracks: ["mbox", "mar", "pizz"],
		events: ev,
		reverb: { room: 0.7, damp: 0.55, wet: 0.45, preDelayMs: 10 },
		key: "F major, light and shrugging",
	});
}

// ------------------------------------------------------------------ optional stings

export function levelUpSting() {
	const ev = [
		...seq("cel", 0, "D5:.25 F#5:.25 A5:.25 D6:.25 F#6:.25 A6:.5", { vel: 0.8 }),
		...ch("pizz", 1.5, ["D4", "A4", "D5", "F#5"], 1, 0.85),
		...ch("bass", 1.5, ["D2"], 1.5, 0.9),
		...ch("warp", 1.5, ["D5"], 2, 0.7),
		...ch("cel", 1.5, ["A6", "D7"], 3, 0.7),
		...pat("snap", 0, "x", { vel: 0.8, beat: 1.5 }),
	];
	return sting("SS_LevelUp_Sting", { bpm: 132, bars: 2, lengthSec: 2.6, fadeSec: 0.8, tracks: ["cel", "pizz", "bass", "warp", "snap"], events: ev, key: "D major, rising" });
}

export function unlockSting() {
	const ev = [
		...seq("mbox", 0, "G5:.25 D6:.75", { vel: 0.8 }),
		...ch("mbox", 1, ["G6", "B6"], 2, 0.5),
		...ch("wood", 0, ["C4"], 0.25, 0.7).map((e) => ({ ...e, p: 93 })),
		...ch("pizz", 1, ["G3", "D4"], 1, 0.7),
	];
	return sting("SS_Unlock_Sting", { bpm: 132, bars: 2, lengthSec: 1.9, fadeSec: 0.6, tracks: ["mbox", "wood", "pizz"], events: ev, key: "G/D, sparkle" });
}

export function masterySting() {
	const ev = [
		...pat("mar", 0, "xxxxxxxx", { step: 0.125, p: 62, vel: 0.5 }),
		...seq("cel", 0, "D5:.5 F#5:.5 E5:1 A4:1.5 C#5:.5", { beat: 1, vel: 0.8 }),
		...seq("clar", 0, "D5:.5 F#5:.5 E5:1 A4:1.5 C#5:.5", { beat: 1, vel: 0.7 }),
		...ch("choir", 5, ["D4", "A4", "D5", "F#5"], 4, 0.75),
		...ch("toll", 5, ["D3"], 4, 0.7),
		...ch("cel", 5, ["D6", "F#6", "A6"], 4, 0.7),
		...ch("pizz", 5, ["D4", "A4", "D5"], 1, 0.8),
		...ch("bass", 5, ["D2"], 2, 0.9),
	];
	return sting("SS_Mastery_Sting", { bpm: 120, bars: 3, lengthSec: 4.4, fadeSec: 1.0, tracks: ["mar", "cel", "clar", "choir", "toll", "pizz", "bass"], events: ev, key: "D major, resolved Curl" });
}

export function rankUpSting() {
	const ev = [
		...ch("toll", 0, ["D3"], 4, 0.8),
		...seq("str", 0, "D3:1 F3:1 E3:2 A2:3 C#3:1", { vel: 0.8 }),
		...seq("clar", 0, "D4:1 F#4:1 E4:2 A3:3 C#4:1", { vel: 0.7 }),
		...pat("tom", 1, "x.x.x.xxxxxx", { step: 0.25, beat: 1, p: 45, vel: 0.6 }),
		...ch("choir", 8, ["D3", "A3", "D4", "F#4"], 5, 0.8),
		...ch("toll", 8, ["D3"], 5, 0.9),
		...ch("warp", 8, ["A5", "D6"], 3, 0.7),
		...ch("bass", 8, ["D2"], 2, 1),
	];
	return sting("SS_RankUp_Sting", { bpm: 120, bars: 5, lengthSec: 6.0, fadeSec: 1.2, tracks: ["toll", "str", "clar", "tom", "choir", "warp", "bass"], events: ev, key: "augmented Curl, D major landing" });
}

export function graduationSting() {
	const ev = [
		...pat("tom", 0, "x.x.xxxx", { step: 0.5, p: 45, vel: 0.6 }),
		...seq("clar", 0, "D5:.5 F#5:.5 E5:1 A4:1.5 C#5:.5", { vel: 0.85 }),
		...seq("cel", 0, "D6:.5 F#6:.5 E6:1 A5:1.5 C#6:.5", { vel: 0.7 }),
		...seq("mar", 0, "D4:.5 F#4:.5 E4:1 A3:1.5 C#4:.5", { vel: 0.7 }),
		...ch("pizz", 0, ["D4", "F#4", "A4"], 1, 0.8),
		...ch("pizz", 2, ["D4", "F#4", "A4"], 1, 0.7),
		...ch("bass", 0, ["D2"], 2, 0.9),
		// second phrase a fourth up (G major)
		...seq("clar", 1, "G5:.5 B5:.5 A5:1 D5:1.5 F#5:.5", { beat: 1, vel: 0.85 }),
		...seq("cel", 1, "G6:.5 B6:.5 A6:1 D6:1.5 F#6:.5", { beat: 1, vel: 0.65 }),
		...ch("pizz", 5, ["G4", "B4", "D5"], 1, 0.7),
		...ch("bass", 5, ["G1"], 2, 0.9),
		...arp("cel", 2, "A", [0, 1, 2, 3, 4, 5, 6, 7], { lo: 69, step: 0.25, beat: 2, vel: 0.7 }),
		...pat("tom", 2, "abcdabcd", { step: 0.25, beat: 2, vel: 0.65, map: ROLL }),
		...ch("str", 10, ["A3", "E4"], 2, 0.7),
		// beat 12: held D major
		...ch("toll", 12, ["D3"], 6, 0.8),
		...ch("choir", 12, ["D4", "A4", "D5", "F#5"], 6, 0.85),
		...ch("str", 12, ["D3", "A3", "F#4", "D4"], 6, 0.8),
		...ch("warp", 12, ["D5", "A5"], 4, 0.8),
		...ch("cel", 12, ["D6", "F#6", "A6", "D7"], 5, 0.7),
		...ch("bass", 12, ["D2"], 2, 1),
		...ch("pizz", 12, ["D4", "A4", "D5", "F#5"], 1, 0.85),
		...seq("clar", 3, "A5:.5 F#5:.5 D5:3", { vel: 0.9 }),
	];
	return sting("SS_Graduation_Sting", { bpm: 120, bars: 6, lengthSec: 9.6, fadeSec: 1.4, tracks: ["tom", "clar", "cel", "mar", "pizz", "bass", "toll", "choir", "str", "warp"], events: ev, key: "D major fanfare, ceremonial" });
}

export const STINGS = {
	SS_Ready_Sting: readySting,
	SS_Results_TopKeepers: topKeepersSting,
	SS_Results_Finish: finishSting,
	SS_Results_Practice: practiceSting,
	SS_LevelUp_Sting: levelUpSting,
	SS_Unlock_Sting: unlockSting,
	SS_Mastery_Sting: masterySting,
	SS_RankUp_Sting: rankUpSting,
	SS_Graduation_Sting: graduationSting,
};
