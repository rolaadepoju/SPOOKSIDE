// Reusable accompaniment generators built on theory.mjs (bass lines, pads, stabs).

import { chordInfo, rootIn, tone, voice } from "./theory.mjs";

/** Chord stab: the first n chord tones sounded together at the given beats of a bar. */
export function stab(track, bar, chordName, beats, { lo = 55, n = 3, d = 0.5, vel = 0.5, bpb = 4, spread = 0 } = {}) {
	const out = [];
	const t = voice(chordName, lo).slice(0, n);
	for (const b of beats) t.forEach((p, i) => out.push({ track, t: bar * bpb + b + i * spread, d, p, v: vel }));
	return out;
}

/** Sustained pad per chord of a bar (splits follow the harmony list). */
export function pad(track, bar, harmBar, { lo = 55, n = 3, vel = 0.5, bpb = 4, tr = 0, drop = 0.1 } = {}) {
	const out = [];
	for (const c of harmBar) {
		voice(c.name, lo)
			.slice(0, n)
			.forEach((p) => out.push({ track, t: bar * bpb + c.t, d: c.d - drop, p: p + tr, v: vel }));
	}
	return out;
}

/** Root on beat 1 (long) and fifth/octave on beat 3; optional chromatic approach to the next bar. */
export function rootFifthBass(track, bar, harm, { lo = 33, vel = 0.85, bpb = 4, approach = false } = {}) {
	const out = [];
	const cur = harm[bar % harm.length];
	const next = harm[(bar + 1) % harm.length][0].name;
	cur.forEach((c, i) => {
		const r = rootIn(c.name, lo);
		out.push({ track, t: bar * bpb + c.t, d: Math.min(c.d, 1.5), p: r, v: vel });
		if (c.d >= 2) out.push({ track, t: bar * bpb + c.t + 2 * (c.d / 4) * 1, d: 1, p: r + 7, v: vel * 0.8 });
	});
	if (approach) out.push({ track, t: bar * bpb + bpb - 0.5, d: 0.5, p: rootIn(next, lo) - 1, v: vel * 0.65 });
	return out;
}

/** Walking quarter-note bass (4/4): root, third/fifth colour, fifth, approach to the next root. */
export function walkBass(track, bar, harm, { lo = 33, vel = 0.8, bpb = 4 } = {}) {
	const out = [];
	const cur = harm[bar % harm.length];
	const nextName = harm[(bar + 1) % harm.length][0].name;
	const first = cur[0].name;
	const second = (cur[1] ?? cur[0]).name;
	const r1 = rootIn(first, lo);
	const t1 = voice(first, lo);
	const r2 = rootIn(second, lo);
	const nr = rootIn(nextName, lo);
	const seq = cur.length > 1 ? [r1, t1[1], r2, r2 + 7 > nr + 6 ? nr + 1 : nr - 1] : [r1, t1[1], t1[2], nr + (nr > r1 ? -1 : 1)];
	seq.forEach((p, i) => out.push({ track, t: bar * bpb + i, d: 0.9, p, v: vel * (i === 0 ? 1.05 : i === 3 ? 0.8 : 0.9) }));
	return out;
}

/** 3/4 waltz bass: root on 1 (and the fifth on a later beat in alternate bars). */
export function waltzBass(track, bar, harm, { lo = 33, vel = 0.8 } = {}) {
	const out = [];
	const cur = harm[bar % harm.length];
	cur.forEach((c) => {
		const r = rootIn(c.name, lo);
		out.push({ track, t: bar * 3 + c.t, d: 1.2, p: r, v: vel });
		if (bar % 2 === 1 && c.d >= 3) out.push({ track, t: bar * 3 + c.t + 2, d: 1, p: r + 7, v: vel * 0.6 });
	});
	return out;
}

export { chordInfo, tone, voice, rootIn };
