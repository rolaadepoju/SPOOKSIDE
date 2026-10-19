// Note names, chords and small sequencing helpers for writing scores compactly.
//
// Note strings: "D5:.5 F5:.5 E5:1 r:1 D4+F4+A4:2 A4:1.5@0.6"
//   NAME:beats[@velocity]; "r" is a rest; "+" stacks a chord; a missing duration repeats the last.

import { rnd } from "./dsp.mjs";

const PC = { C: 0, D: 2, E: 4, F: 5, G: 7, A: 9, B: 11 };

export function midi(name) {
	const m = /^([A-G])([#b]?)(-?\d)$/.exec(name);
	if (!m) throw new Error("bad note " + name);
	return 12 * (Number(m[3]) + 1) + PC[m[1]] + (m[2] === "#" ? 1 : m[2] === "b" ? -1 : 0);
}

/** Parse a note string into relative-time events [{t,d,p,v}]; also returns total length. */
export function parseNotes(str, { vel = 0.8, tr = 0 } = {}) {
	const ev = [];
	let t = 0;
	let lastD = 1;
	for (const tok of str.trim().split(/\s+/)) {
		if (!tok) continue;
		const [head, rest] = tok.split(":");
		let d = lastD;
		let v = vel;
		if (rest !== undefined) {
			const [ds, vs] = rest.split("@");
			if (ds !== "") d = Number(ds);
			if (vs !== undefined) v = Number(vs) * (vel / 0.8);
		}
		lastD = d;
		if (head !== "r") {
			for (const nm of head.split("+")) ev.push({ t, d, p: midi(nm) + tr, v });
		}
		t += d;
	}
	return { ev, len: t };
}

const QUAL = {
	"": [0, 4, 7],
	m: [0, 3, 7],
	7: [0, 4, 7, 10],
	m7: [0, 3, 7, 10],
	dim: [0, 3, 6],
	maj7: [0, 4, 7, 11],
	m7b5: [0, 3, 6, 10],
	6: [0, 4, 7, 9],
	m6: [0, 3, 7, 9],
	sus: [0, 5, 7],
	"7sus": [0, 5, 7, 10],
	5: [0, 7, 12],
};

export function chordInfo(name) {
	const m = /^([A-G][#b]?)(.*)$/.exec(name);
	if (!m || !(m[2] in QUAL)) throw new Error("bad chord " + name);
	const rootPc = (midi(m[1] + "4") % 12 + 12) % 12;
	return { rootPc, ints: QUAL[m[2]], pcs: QUAL[m[2]].map((i) => (rootPc + i) % 12) };
}

/** Chord tones ascending from the first root >= lo. */
export function voice(name, lo) {
	const { rootPc, ints } = chordInfo(name);
	let root = lo;
	while (((root % 12) + 12) % 12 !== rootPc) root++;
	return ints.map((i) => root + i);
}

/** Root note of a chord inside [lo, lo+12). */
export function rootIn(name, lo) {
	return voice(name, lo)[0];
}

/** Index i into the (cyclic, octave-extending) chord tone list. */
export function tone(tones, i) {
	const n = tones.length;
	return tones[((i % n) + n) % n] + 12 * Math.floor(i / n);
}

/**
 * Harmony string -> per-bar list of {name, t, d}. Tokens are space separated bars; "A+B" splits a
 * bar into equal halves ("A+B+C" thirds).
 */
export function harmony(str, beatsPerBar = 4) {
	return str
		.trim()
		.split(/\s+/)
		.map((tok) => {
			const parts = tok.split("+");
			const d = beatsPerBar / parts.length;
			return parts.map((name, i) => ({ name, t: i * d, d }));
		});
}

/** Chord active at an absolute beat in a per-bar harmony list. */
export function chordAt(harm, beat, beatsPerBar) {
	const bar = Math.floor(beat / beatsPerBar) % harm.length;
	const inBar = beat - Math.floor(beat / beatsPerBar) * beatsPerBar;
	let cur = harm[bar][0];
	for (const c of harm[bar]) if (inBar + 1e-6 >= c.t) cur = c;
	return cur.name;
}

/** Place a note string at a bar (0-based) of a track. */
export function seq(track, bar, str, { bpb = 4, beat = 0, vel = 0.8, tr = 0, o } = {}) {
	const { ev } = parseNotes(str, { vel, tr });
	return ev.map((e) => ({ track, t: bar * bpb + beat + e.t, d: e.d, p: e.p, v: e.v, o }));
}

/**
 * Step pattern: chars per step; '.' rest, 'x' normal, 'X' accent, 'o' ghost. A map can send
 * letters to {p,v,o}. step in beats.
 */
export function pat(track, bar, str, { step = 0.5, bpb = 4, beat = 0, p = 0, vel = 0.8, map, o } = {}) {
	const out = [];
	[...str].forEach((c, i) => {
		if (c === "." || c === " " || c === "|") return;
		let v = vel;
		let pp = p;
		let oo = o;
		if (map && map[c]) {
			pp = map[c].p ?? pp;
			v = (map[c].v ?? 1) * vel;
			oo = map[c].o ?? oo;
		} else if (c === "X") v = Math.min(1, vel * 1.25);
		else if (c === "o") v = vel * 0.5;
		out.push({ track, t: bar * bpb + beat + i * step, d: step, p: pp, v, o: oo });
	});
	return out;
}

/** Arpeggio from chord tones. idx pattern entries: number (tone index) or null; step in beats. */
export function arp(track, bar, chordName, idx, { lo = 57, step = 0.5, bpb = 4, beat = 0, vel = 0.7, dur, accent = 0.12, o } = {}) {
	const tones = voice(chordName, lo);
	const out = [];
	idx.forEach((k, i) => {
		if (k === null || k === undefined) return;
		out.push({
			track,
			t: bar * bpb + beat + i * step,
			d: dur ?? step,
			p: tone(tones, k),
			v: vel * (1 + (i % 2 === 0 ? accent : -accent)),
			o,
		});
	});
	return out;
}

/** Deterministic pick from a list for (key...). */
export function pick(list, ...key) {
	return list[Math.floor(rnd(...key) * list.length) % list.length];
}

/** Concatenate event arrays. */
export const cat = (...a) => a.flat();

/** Transform helper: scale velocity and shift pitch of events. */
export const mod = (events, { v = 1, tr = 0, track, t = 0 } = {}) =>
	events.map((e) => ({ ...e, v: Math.min(1, e.v * v), p: e.p + tr, track: track ?? e.track, t: e.t + t }));

/** Names -> allowed pitch classes for the lint. */
export function pcSet(names) {
	return new Set(names.map((n) => (midi(n + "4") % 12 + 12) % 12));
}
