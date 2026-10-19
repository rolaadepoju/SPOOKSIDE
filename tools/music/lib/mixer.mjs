// Score -> audio: schedules events onto instrument voices, mixes tracks with pan/reverb sends,
// folds the reverb tail onto the head for seamless loops and masters to a loudness target.

import { SR, Biquad, clamp, freeverb, hash32, makeRng, midiToHz, rnd } from "./dsp.mjs";
import { INSTRUMENTS } from "./instruments.mjs";
import { circ, compress, dbToLin, integratedLufs, limit, linToDb, peaks } from "./loudness.mjs";

/** Swing warp of an absolute beat: the off-8th is delayed by `a` beats (0.1 ~ 60% triplet-ish). */
export function swingBeat(t, a) {
	if (!a) return t;
	const bi = Math.floor(t + 1e-9);
	const fr = t - bi;
	if (fr < 0.5) return bi + (fr * (0.5 + a)) / 0.5;
	return bi + 0.5 + a + ((fr - 0.5) * (0.5 - a)) / 0.5;
}

export function cueSamples(cue) {
	return Math.round(((cue.bars * cue.bpb * 60) / cue.bpm) * SR);
}

/** Render the dry+reverb mix of a cue. Returns stereo arrays of exactly the loop (or cue) length. */
export function renderCue(cue, { log = () => {} } = {}) {
	const bpb = cue.bpb ?? 4;
	const secPerBeat = 60 / cue.bpm;
	const loopLen = cueSamples({ ...cue, bpb });
	const tailLen = Math.round((cue.tailSec ?? (cue.loop ? 6 : 3)) * SR);
	const total = loopLen + tailLen;
	const dryL = new Float32Array(total);
	const dryR = new Float32Array(total);
	const send = new Float32Array(total);
	const tmp = new Float32Array(total);

	const byTrack = new Map();
	for (const e of cue.events) {
		if (!cue.tracks[e.track]) throw new Error(`${cue.stem}: unknown track ${e.track}`);
		if (!byTrack.has(e.track)) byTrack.set(e.track, []);
		byTrack.get(e.track).push(e);
	}

	for (const [name, evs] of byTrack) {
		const cfg = cue.tracks[name];
		const voice = INSTRUMENTS[cfg.inst];
		if (!voice) throw new Error("no instrument " + cfg.inst);
		tmp.fill(0);
		for (const e of evs) {
			const beat = cfg.noSwing ? e.t : swingBeat(e.t, cue.swing ?? 0);
			const hum = cfg.hum ?? 6;
			const jit = ((rnd(name, e.t, e.p, "t") - 0.5) * 2 * hum) / 1000;
			let start = Math.round((beat * secPerBeat + jit) * SR);
			if (start < 0) start = cue.loop ? start + loopLen : 0; // early pickup wraps to the loop end
			if (cue.loop && start >= loopLen) start -= loopLen;
			const dyn = cue.dyn ? cue.dyn(name, e.t) : 1;
			const vel = clamp(e.v * dyn * (1 + (rnd(name, e.t, e.p, "v") - 0.5) * 0.16), 0.02, 1.2);
			const rng = makeRng(hash32(name, e.t, e.p));
			const hz = midiToHz(e.p);
			const o = { ...(cfg.o ?? {}), ...(e.o ?? {}) };
			const buf = voice(hz, e.d * secPerBeat, vel, o, rng);
			const end = Math.min(total, start + buf.length);
			for (let i = start, j = 0; i < end; i++, j++) tmp[i] += buf[j];
		}
		if (cfg.hp) new Biquad("hp", cfg.hp, 0.7).run(tmp);
		if (cfg.lp) new Biquad("lp", cfg.lp, 0.7).run(tmp);
		const g = dbToLin(cfg.gain ?? 0);
		const ang = ((clamp(cfg.pan ?? 0, -1, 1) + 1) * Math.PI) / 4;
		const gl = Math.cos(ang) * g;
		const gr = Math.sin(ang) * g;
		const sd = cfg.send ?? 0.2;
		for (let i = 0; i < total; i++) {
			const x = tmp[i];
			dryL[i] += x * gl;
			dryR[i] += x * gr;
			send[i] += x * g * sd;
		}
		log(`  track ${name}: ${evs.length} notes`);
	}

	const rv = cue.reverb ?? {};
	const [wl, wr] = freeverb(send, rv);
	const wet = rv.wet ?? 1;
	for (let i = 0; i < total; i++) {
		dryL[i] += wl[i] * wet;
		dryR[i] += wr[i] * wet;
	}

	if (cue.loop) {
		// fold everything past the loop end back onto the head (reverb/decay tails)
		for (let i = loopLen; i < total; i++) {
			const j = (i - loopLen) % loopLen;
			dryL[j] += dryL[i];
			dryR[j] += dryR[i];
		}
		return { L: dryL.slice(0, loopLen), R: dryR.slice(0, loopLen), loopLen };
	}
	const outLen = Math.round((cue.lengthSec ?? total / SR) * SR);
	const L = dryL.slice(0, outLen);
	const R = dryR.slice(0, outLen);
	const fade = Math.round((cue.fadeSec ?? 0.5) * SR);
	for (let i = 0; i < fade && i < outLen; i++) {
		const g = Math.pow(0.5 * (1 + Math.cos((Math.PI * i) / fade)), 1.5);
		L[outLen - fade + i] *= g;
		R[outLen - fade + i] *= g;
	}
	return { L, R, loopLen: outLen };
}

/** Master: HPF, glue compression, loudness target, true-peak-safe limiting. */
export function master(L, R, cue, { log = () => {} } = {}) {
	const loop = !!cue.loop;
	const hp1 = () => [new Biquad("hp", 32, 0.7), new Biquad("hp", 32, 0.7)];
	circ(L, R, loop, (l, r) => {
		const [a, b] = hp1();
		a.run(l);
		b.run(r);
		compress(l, r, cue.comp ?? {});
	});
	const target = cue.lufs;
	let ceiling = 0.89;
	let gainDb = 0;
	let result = null;
	const baseL = Float32Array.from(L);
	const baseR = Float32Array.from(R);
	const lufs0 = integratedLufs(baseL, baseR);
	gainDb = target - lufs0;
	for (let iter = 0; iter < 6; iter++) {
		const g = dbToLin(gainDb);
		for (let i = 0; i < L.length; i++) {
			L[i] = baseL[i] * g;
			R[i] = baseR[i] * g;
		}
		circ(L, R, loop, (l, r) => limit(l, r, ceiling));
		const lufs = integratedLufs(L, R);
		const pk = peaks([L, R]);
		const tpDb = linToDb(pk.truePeak);
		result = { lufs, tpDb, spDb: linToDb(pk.sample), gainDb };
		log(`  master iter ${iter}: gain ${gainDb.toFixed(2)} dB, ${lufs.toFixed(2)} LUFS, TP ${tpDb.toFixed(2)} dBTP`);
		const lufsErr = target - lufs;
		const tpOk = tpDb <= -1.0;
		if (tpOk && Math.abs(lufsErr) < 0.35) break;
		if (!tpOk) ceiling *= dbToLin(-1.05 - tpDb);
		gainDb += lufsErr * 0.9;
	}
	return result;
}
