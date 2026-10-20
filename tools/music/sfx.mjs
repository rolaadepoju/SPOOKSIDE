// Usage: node tools/music/sfx.mjs [SPK_MON_... names]
// Original monster-ability one-shots, pure synthesis (noise, sines, biquads from lib/dsp.mjs; no
// samples). Renders mono 44.1 kHz 16-bit WAVs to assets/audio/sfx/abilities/, fits each to its
// loudness target with the lookahead limiter from lib/loudness.mjs, re-reads the written file and
// prints/writes the measurements (assets/audio/sfx/abilities/measurements.json) that go into
// SoundRegistry ASSETS. Deterministic: every random draw comes from a seeded PRNG.
//
// Voice: "Crooked & Candlelit" (docs/audio/MUSIC_DESIGN.md): cartoony and readable, about 70 %
// cute / 30 % creepy, no gore. Each sound has one strong transient and a short tail so it cuts
// through a busy 16-player match.

import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { Biquad, SR, TWO_PI, clamp, dbToLin, decodeWav, linToDb, makeRng } from "./lib/dsp.mjs";
import { integratedLufs, limit, peaks } from "./lib/loudness.mjs";

const root = join(dirname(fileURLToPath(import.meta.url)), "..", "..");

// --- primitives ---------------------------------------------------------------------------------

const frames = (sec) => Math.round(sec * SR);
const newBuf = (sec) => new Float64Array(frames(sec));

function whiteNoise(n, rng) {
	const out = new Float64Array(n);
	for (let i = 0; i < n; i++) out[i] = rng() * 2 - 1;
	return out;
}

/** Attack (linear, `a` s) then exponential decay (time constant `d` s). */
const shape = (t, a, d) => Math.min(1, t / a) * Math.exp(-t / d);

/** Adds `src` into `dst` starting at `at` seconds, scaled by `gain`. */
function mixIn(dst, src, at, gain = 1) {
	const o = frames(at);
	for (let i = 0; i < src.length && o + i < dst.length; i++) if (o + i >= 0) dst[o + i] += src[i] * gain;
}

/** A tone whose frequency follows hz(t); `wave(phase)` is the oscillator, `env(t)` its level. */
function tone(dur, hz, env, wave = Math.sin) {
	const out = newBuf(dur);
	let phase = 0;
	for (let i = 0; i < out.length; i++) {
		const t = i / SR;
		phase += (TWO_PI * hz(t)) / SR;
		out[i] = wave(phase) * env(t);
	}
	return out;
}

/** Noise through a band-pass whose centre follows hz(t). */
function bandNoise(dur, hz, q, env, rng) {
	const out = newBuf(dur);
	const f = new Biquad("bp", 1000, q);
	for (let i = 0; i < out.length; i++) {
		const t = i / SR;
		f.set("bp", hz(t), q);
		out[i] = f.process(rng() * 2 - 1) * env(t);
	}
	return out;
}

/** Noise through a low-pass whose cutoff follows hz(t). */
function lowNoise(dur, hz, q, env, rng) {
	const out = newBuf(dur);
	const f = new Biquad("lp", 1000, q);
	for (let i = 0; i < out.length; i++) {
		const t = i / SR;
		f.set("lp", hz(t), q);
		out[i] = f.process(rng() * 2 - 1) * env(t);
	}
	return out;
}

/** A modal "hit": a sum of decaying sines (stone, wood, tines). */
function modal(dur, partials) {
	const out = newBuf(dur);
	for (const [hz, amp, tau] of partials) {
		for (let i = 0; i < out.length; i++) {
			const t = i / SR;
			out[i] += Math.sin(TWO_PI * hz * t) * amp * Math.exp(-t / tau);
		}
	}
	return out;
}

/** A short noise click through a high-pass: the transient of a snap or crack. */
function click(dur, hpHz, tau, rng) {
	const out = newBuf(dur);
	const f = new Biquad("hp", hpHz, 0.7);
	for (let i = 0; i < out.length; i++) out[i] = f.process(rng() * 2 - 1) * Math.exp(-(i / SR) / tau);
	return out;
}

/** Smooth random control signal in 0..1 at about `rate` changes per second. */
function wander(n, rate, rng) {
	const step = Math.max(1, Math.round(SR / rate));
	const out = new Float64Array(n);
	let a = rng();
	let b = rng();
	for (let i = 0; i < n; i++) {
		if (i > 0 && i % step === 0) {
			a = b;
			b = rng();
		}
		const u = (i % step) / step;
		out[i] = a + (b - a) * (u * u * (3 - 2 * u));
	}
	return out;
}

/** Band-limited-ish buzzy source: sum of the first `h` harmonics, 1/k rolloff. */
const buzz = (h) => (p) => {
	let s = 0;
	for (let k = 1; k <= h; k++) s += Math.sin(k * p) / k;
	return s * 0.6;
};

function filterInPlace(buf, type, f, q = 0.7071) {
	new Biquad(type, f, q).run(buf);
	return buf;
}

// --- the sounds ---------------------------------------------------------------------------------

/** Vampire, Bat Burst: two quick wing-flutter hops with a soft whoosh and tiny bat squeaks. */
function batBurst() {
	const rng = makeRng(7101);
	const out = newBuf(0.78);
	for (const [at, lo, hi, gain] of [
		[0.0, 650, 2300, 0.9],
		[0.27, 800, 2900, 1.0],
	]) {
		const len = 0.24;
		// the soft whoosh: noise swept up through a band, slightly breathy
		mixIn(out, bandNoise(len, (t) => lo + (hi - lo) * Math.min(1, t / len), 0.9, (t) => shape(t, 0.03, 0.09), rng), at, 0.55 * gain);
		// the flutter: a bandpassed rustle cut into wing-beat pulses (about 26 per second)
		const flutter = bandNoise(len, () => 2600, 1.1, (t) => shape(t, 0.01, 0.1), rng);
		for (let i = 0; i < flutter.length; i++) {
			const beat = Math.sin((Math.PI * 26 * i) / SR);
			flutter[i] *= beat * beat;
		}
		mixIn(out, flutter, at, 0.9 * gain);
		// the soft body of the hop
		mixIn(out, tone(0.16, (t) => 230 - 90 * Math.min(1, t / 0.12), (t) => shape(t, 0.004, 0.06)), at, 0.45 * gain);
		// a tiny bat squeak riding the hop
		mixIn(out, tone(0.07, (t) => 3300 + 2200 * Math.min(1, t / 0.05), (t) => shape(t, 0.004, 0.025)), at + 0.015, 0.2 * gain);
	}
	return filterInPlace(filterInPlace(out, "hp", 140), "lp", 9000);
}

/** Mummy, Tangle Wrap: a bandage lash and cloth snap, then a short wrap rustle. */
function tangleWrap() {
	const rng = makeRng(7202);
	const out = newBuf(0.8);
	// the lash through the air
	mixIn(out, bandNoise(0.14, (t) => 1200 + 6000 * Math.min(1, t / 0.1), 1.3, (t) => shape(t, 0.012, 0.045), rng), 0, 0.75);
	// the snap where the cloth cracks
	mixIn(out, click(0.06, 2200, 0.007, rng), 0.105, 1.0);
	mixIn(out, tone(0.05, (t) => 1900 - 900 * Math.min(1, t / 0.03), (t) => shape(t, 0.002, 0.012)), 0.105, 0.3);
	// the wrap: cloth rustle, gated by a jittery random level, fading
	const len = 0.6;
	const rustle = bandNoise(len, (t) => 3200 - 1800 * (t / len), 0.8, (t) => shape(t, 0.02, 0.2), rng);
	const jitter = wander(rustle.length, 42, rng);
	for (let i = 0; i < rustle.length; i++) rustle[i] *= 0.25 + jitter[i] * jitter[i] * 1.6;
	mixIn(out, rustle, 0.13, 0.55);
	mixIn(out, bandNoise(len, () => 1100, 1.0, (t) => shape(t, 0.03, 0.17), rng), 0.14, 0.22);
	// two papery wrap-ups, the cute part
	mixIn(out, click(0.04, 3000, 0.006, rng), 0.34, 0.3);
	mixIn(out, click(0.04, 2600, 0.006, rng), 0.43, 0.22);
	return filterInPlace(filterInPlace(out, "hp", 220), "lp", 11000);
}

/** Patchwork, Static Slam: a stitched thud with a playful electric crackle and zap ring. */
function staticSlam() {
	const rng = makeRng(7303);
	const out = newBuf(0.95);
	// the slam
	mixIn(out, tone(0.4, (t) => 50 + 100 * Math.exp(-t / 0.05), (t) => shape(t, 0.002, 0.11)), 0, 1.0);
	mixIn(out, lowNoise(0.12, () => 700, 0.7, (t) => shape(t, 0.002, 0.035), rng), 0, 0.8);
	// stitches ripping: a quick run of ticks
	for (const at of [0.012, 0.04, 0.066, 0.09]) mixIn(out, click(0.03, 3500, 0.004, rng), at, 0.28);
	// the crackle: a square wave that jumps pitch about 90 times a second, gated by chance
	const crackLen = 0.55;
	const crack = newBuf(crackLen);
	let phase = 0;
	let hz = 1500;
	let gate = 1;
	const stepLen = Math.round(SR / 90);
	for (let i = 0; i < crack.length; i++) {
		if (i % stepLen === 0) {
			hz = 900 + rng() * 2400;
			gate = rng() > 0.32 ? 1 : 0;
		}
		phase += (TWO_PI * hz) / SR;
		crack[i] = (Math.sin(phase) > 0 ? 1 : -1) * gate * shape(i / SR, 0.004, 0.2);
	}
	filterInPlace(crack, "bp", 2400, 1.2);
	mixIn(out, crack, 0.05, 0.9);
	// the zap ring: a bright FM "bwoooing" falling away
	const ring = newBuf(0.6);
	let cp = 0;
	let mp = 0;
	for (let i = 0; i < ring.length; i++) {
		const t = i / SR;
		mp += (TWO_PI * 70) / SR;
		cp += (TWO_PI * (380 + 1200 * Math.exp(-t / 0.18)) * (1 + 0.05 * Math.sin(mp))) / SR;
		ring[i] = Math.sin(cp) * shape(t, 0.005, 0.2);
	}
	mixIn(out, ring, 0.07, 0.4);
	return filterInPlace(filterInPlace(out, "hp", 35), "lp", 10000);
}

/** One cartoony caw: a buzzy rough voice falling in pitch through two vowel formants. */
function caw(dur, f0, rng) {
	const src = newBuf(dur);
	let phase = 0;
	const wave = buzz(14);
	for (let i = 0; i < src.length; i++) {
		const t = i / SR;
		const u = t / dur;
		const hz = f0 * (1.12 - 0.5 * u) * (1 + 0.012 * (rng() - 0.5));
		phase += (TWO_PI * hz) / SR;
		const rough = 1 + 0.45 * Math.sin(TWO_PI * 78 * t);
		src[i] = wave(phase) * rough * Math.min(1, t / 0.012) * Math.pow(Math.max(0, 1 - u), 0.7);
	}
	const f1 = src.slice();
	const f2 = src.slice();
	new Biquad("bp", 900, 3.5).run(f1);
	new Biquad("bp", 2300, 5).run(f2);
	for (let i = 0; i < src.length; i++) src[i] = src[i] * 0.25 + f1[i] * 1.5 + f2[i] * 1.0;
	return src;
}

/** Scarecrow, Crow Scatter: a burst of caws and flaps that fades as the crows scatter. */
function crowScatter() {
	const rng = makeRng(7404);
	const out = newBuf(1.3);
	for (const [at, f0, dur, gain] of [
		[0.0, 640, 0.2, 1.0],
		[0.17, 760, 0.2, 0.9],
		[0.36, 560, 0.24, 0.85],
		[0.6, 900, 0.16, 0.45],
		[0.82, 1000, 0.14, 0.22],
	]) {
		mixIn(out, caw(dur, f0, rng), at, gain);
	}
	// wing flaps: soft low thumps that speed up and thin out as the flock leaves
	let t = 0.02;
	let rate = 11;
	let level = 0.8;
	while (t < 1.05) {
		mixIn(out, lowNoise(0.05, () => 1100, 0.8, (x) => shape(x, 0.004, 0.014), rng), t, level);
		t += 1 / rate;
		rate += 0.9;
		level *= 0.93;
	}
	// feathers: a airy rustle under the whole burst
	const feathers = bandNoise(1.1, () => 4200, 0.7, (x) => shape(x, 0.02, 0.35), rng);
	const jitter = wander(feathers.length, 30, rng);
	for (let i = 0; i < feathers.length; i++) feathers[i] *= 0.3 + jitter[i];
	mixIn(out, feathers, 0, 0.3);
	return filterInPlace(filterInPlace(out, "hp", 160), "lp", 10500);
}

/** Gargoyle, Stone Drop (dive): a heavy stone whoosh falling away, grit in the wind. */
function stoneDive() {
	const rng = makeRng(7505);
	const out = newBuf(0.62);
	const len = 0.55;
	mixIn(out, lowNoise(len, (t) => 250 + 3300 * Math.exp(-t / 0.16), 1.1, (t) => Math.sin(Math.PI * Math.min(1, (t + 0.02) / len) ** 0.7) * 0.9 + 0.1 * shape(t, 0.01, 0.3), rng), 0, 1.0);
	// the launch: a stone chip cracking loose, so the dive has a clear start
	mixIn(out, click(0.04, 1500, 0.006, rng), 0, 0.5);
	mixIn(out, modal(0.12, [[420, 0.5, 0.04], [690, 0.35, 0.03], [1050, 0.2, 0.025]]), 0, 0.45);
	// gritty stone in the wind
	const grit = bandNoise(len, (t) => 2200 * Math.exp(-t / 0.4) + 400, 1.4, (t) => shape(t, 0.03, 0.25), rng);
	const gate = wander(grit.length, 120, rng);
	for (let i = 0; i < grit.length; i++) grit[i] *= gate[i] > 0.55 ? 1.4 : 0.15;
	mixIn(out, grit, 0, 0.5);
	// falling weight: two detuned tones sliding down
	mixIn(out, tone(len, (t) => 90 + 340 * Math.exp(-t / 0.2), (t) => shape(t, 0.03, 0.3)), 0, 0.3);
	mixIn(out, tone(len, (t) => 60 + 170 * Math.exp(-t / 0.22), (t) => shape(t, 0.03, 0.3), (p) => Math.asin(Math.sin(p)) / 1.57), 0, 0.32);
	for (let i = 0; i < out.length; i++) {
		const t = i / SR;
		out[i] *= Math.min(1, (0.62 - t) / 0.06);
	}
	return filterInPlace(out, "hp", 55);
}

/** Gargoyle, Stone Drop (landing): a chunky thud with a stone crack and a few rolling bits. */
function stoneLand() {
	const rng = makeRng(7506);
	const out = newBuf(0.9);
	mixIn(out, tone(0.5, (t) => 38 + 80 * Math.exp(-t / 0.045), (t) => shape(t, 0.0015, 0.14)), 0, 1.0);
	mixIn(out, lowNoise(0.14, () => 900, 0.7, (t) => shape(t, 0.001, 0.045), rng), 0, 0.9);
	// the crack
	mixIn(out, click(0.05, 1800, 0.005, rng), 0, 0.55);
	mixIn(out, modal(0.25, [[310, 0.5, 0.07], [517, 0.45, 0.06], [803, 0.35, 0.05], [1210, 0.25, 0.04], [1760, 0.15, 0.03]]), 0.003, 0.5);
	mixIn(out, modal(0.2, [[270, 0.4, 0.06], [455, 0.4, 0.05], [931, 0.3, 0.04]]), 0.055, 0.28);
	// the rumble that settles
	mixIn(out, lowNoise(0.5, () => 220, 0.7, (t) => shape(t, 0.01, 0.16), rng), 0.01, 0.55);
	// little stones bouncing away
	let t = 0.13;
	let gap = 0.045;
	let level = 0.16;
	while (t < 0.62) {
		const hz = 900 + rng() * 1700;
		mixIn(out, modal(0.06, [[hz, 1, 0.012], [hz * 1.58, 0.5, 0.009]]), t, level);
		t += gap;
		gap *= 1.28;
		level *= 0.82;
	}
	// a last tiny plink, the cute part
	mixIn(out, modal(0.14, [[1320, 1, 0.04], [2640, 0.3, 0.02]]), 0.6, 0.1);
	for (let i = 0; i < out.length; i++) out[i] *= Math.min(1, (0.9 - i / SR) / 0.08);
	return filterInPlace(out, "hp", 30);
}

/** Slime, Sludge Slide: a gloopy squelchy glide that ends in a few bubble pops. */
function sludgeSlide() {
	const rng = makeRng(7607);
	const out = newBuf(1.0);
	const len = 0.72;
	// the squelch: a wobbling falling glide through a soft waveshaper, bubbling in level
	let phase = 0;
	const squelch = newBuf(len);
	for (let i = 0; i < squelch.length; i++) {
		const t = i / SR;
		const u = t / len;
		const hz = (150 + 380 * Math.pow(1 - u, 1.6)) * (1 + 0.22 * Math.sin(TWO_PI * 9 * t) + 0.08 * Math.sin(TWO_PI * 23 * t));
		phase += (TWO_PI * hz) / SR;
		const bubble = 0.65 + 0.35 * Math.sin(TWO_PI * 15 * t + 1.3);
		squelch[i] = Math.tanh(2.4 * Math.sin(phase)) * bubble * shape(t, 0.02, 0.4) * (1 - u * u);
	}
	mixIn(out, squelch, 0, 0.8);
	// the wet slide: formant-swept noise
	mixIn(out, bandNoise(len, (t) => 1500 - 1000 * (t / len) + 250 * Math.sin(TWO_PI * 9 * t), 2.2, (t) => shape(t, 0.02, 0.3), rng), 0, 0.6);
	// bubble pops: a fast upward chirp with a soft click
	for (const [at, f0, gain] of [
		[0.55, 360, 0.9],
		[0.71, 540, 0.5],
		[0.8, 700, 0.32],
	]) {
		mixIn(out, tone(0.09, (t) => f0 * (1 + 1.8 * (1 - Math.exp(-t / 0.012))), (t) => shape(t, 0.002, 0.02)), at, gain);
		mixIn(out, click(0.02, 1500, 0.002, rng), at, gain * 0.2);
	}
	for (let i = 0; i < out.length; i++) out[i] *= Math.min(1, (1.0 - i / SR) / 0.05);
	return filterInPlace(out, "hp", 70);
}

// --- the Wardrobe Trunk (crate reveal, docs/design/CRATE_REVEAL.md) ------------------------------
// Old iron and heavy painted wood, close and dry: the shop is small. No whooshes, no risers.

/**
 * An iron padlock on its staple: a nervous double rattle, a beat, the shackle lets go, and the lock
 * lands on the rug (the reveal's lockDrop beat, 0.65 s, plays this one cue).
 */
function crateLatch() {
	const rng = makeRng(8101);
	const out = newBuf(1.2);
	const iron = (hz) => [
		[hz, 1, 0.03],
		[hz * 1.47, 0.6, 0.022],
		[hz * 2.31, 0.35, 0.015],
		[hz * 3.9, 0.18, 0.008],
	];
	// the rattle: the body knocking the staple a few times, quick then quicker
	for (const [at, hz, gain] of [
		[0.0, 1820, 0.55],
		[0.045, 1700, 0.42],
		[0.11, 1880, 0.5],
		[0.14, 1760, 0.36],
	]) {
		mixIn(out, modal(0.08, iron(hz)), at, gain);
		mixIn(out, click(0.012, 2500, 0.0018, rng), at, gain * 0.45);
	}
	// the release: a firm spring click and the shackle clacking open
	mixIn(out, click(0.02, 1800, 0.0025, rng), 0.42, 0.9);
	mixIn(out, modal(0.2, [[2380, 1, 0.045], [3510, 0.55, 0.03], [5120, 0.25, 0.015], [960, 0.3, 0.05]]), 0.421, 0.7);
	mixIn(out, modal(0.14, iron(2050)), 0.47, 0.32);
	filterInPlace(out, "hp", 180);
	mixIn(out, crateLockDrop(), 0.58, 0.85);
	for (let i = 0; i < out.length; i++) out[i] *= Math.min(1, (1.2 - i / SR) / 0.06);
	return out;
}

/** The padlock lands on the rug: a soft heavy thud, one small bounce and a last iron tick. */
function crateLockDrop() {
	const rng = makeRng(8102);
	const out = newBuf(0.6);
	mixIn(out, modal(0.3, [[118, 1, 0.07], [196, 0.6, 0.05], [342, 0.3, 0.035]]), 0.0, 0.9);
	mixIn(out, lowNoise(0.25, () => 700, 0.8, (t) => shape(t, 0.002, 0.05), rng), 0.0, 0.5);
	mixIn(out, modal(0.12, [[1450, 1, 0.02], [2210, 0.5, 0.012]]), 0.004, 0.22);
	// the bounce
	mixIn(out, modal(0.2, [[150, 1, 0.05], [260, 0.5, 0.03]]), 0.19, 0.38);
	mixIn(out, lowNoise(0.12, () => 900, 0.8, (t) => shape(t, 0.002, 0.03), rng), 0.19, 0.22);
	// settling on its side
	mixIn(out, modal(0.15, [[1680, 1, 0.025], [2600, 0.4, 0.012]]), 0.33, 0.12);
	for (let i = 0; i < out.length; i++) out[i] *= Math.min(1, (0.6 - i / SR) / 0.05);
	return filterInPlace(out, "hp", 45);
}

/** The heavy lid: a slow hinge creak that rises with the lid, then a wooden knock as it settles. */
function crateLidOpen() {
	const rng = makeRng(8103);
	const out = newBuf(1.45);
	const creakLen = 1.0;
	// the hinge: a stick-slip buzz whose pitch and grain wander as the lid swings
	const grain = wander(frames(creakLen), 22, rng);
	let phase = 0;
	const creak = newBuf(creakLen);
	const wave = buzz(9);
	for (let i = 0; i < creak.length; i++) {
		const t = i / SR;
		const u = t / creakLen;
		const hz = 210 + 260 * u + 90 * (grain[i] - 0.5);
		phase += (TWO_PI * hz) / SR;
		const stick = 0.55 + 0.45 * Math.sin(TWO_PI * (14 + 10 * u) * t);
		creak[i] = wave(phase) * stick * Math.min(1, t / 0.12) * Math.min(1, (creakLen - t) / 0.2);
	}
	filterInPlace(creak, "bp", 900, 1.4);
	mixIn(out, creak, 0.0, 0.7);
	// the wood flexing under it
	mixIn(out, bandNoise(creakLen, (t) => 420 + 300 * (t / creakLen), 1.6, (t) => Math.min(1, t / 0.15) * Math.min(1, (creakLen - t) / 0.25), rng), 0, 0.3);
	// the knock as the lid reaches its stop, and the small knock back
	mixIn(out, modal(0.4, [[104, 1, 0.09], [181, 0.7, 0.07], [329, 0.45, 0.05], [612, 0.2, 0.03]]), 1.0, 0.95);
	mixIn(out, click(0.02, 1200, 0.003, rng), 1.0, 0.35);
	mixIn(out, modal(0.25, [[132, 1, 0.06], [240, 0.5, 0.04]]), 1.16, 0.3);
	for (let i = 0; i < out.length; i++) out[i] *= Math.min(1, (1.45 - i / SR) / 0.06);
	return filterInPlace(out, "hp", 50);
}

// name -> { render, event, lufs target, dir (under assets/audio/sfx, default abilities) }
export const SOUNDS = {
	SPK_UI_Crate_Latch: { render: crateLatch, event: "Crate_Latch", lufs: -24, dir: "crate" },
	SPK_UI_Crate_LidOpen: { render: crateLidOpen, event: "Crate_LidOpen", lufs: -23, dir: "crate" },
	SPK_MON_Vampire_BatBurst: { render: batBurst, event: "Vampire_BatBurst", lufs: -22 },
	SPK_MON_Mummy_TangleWrap: { render: tangleWrap, event: "Mummy_TangleWrap", lufs: -22 },
	SPK_MON_Patchwork_StaticSlam: { render: staticSlam, event: "Patchwork_StaticSlam", lufs: -20 },
	SPK_MON_Scarecrow_CrowScatter: { render: crowScatter, event: "Scarecrow_CrowScatter", lufs: -22 },
	SPK_MON_Gargoyle_StoneDrop_Dive: { render: stoneDive, event: "Gargoyle_StoneDrop_Dive", lufs: -22 },
	SPK_MON_Gargoyle_StoneDrop_Land: { render: stoneLand, event: "Gargoyle_StoneDrop_Land", lufs: -19.5 },
	SPK_MON_Slime_SludgeSlide: { render: sludgeSlide, event: "Slime_SludgeSlide", lufs: -22 },
};

// --- mastering and WAV --------------------------------------------------------------------------

const CEILING_DB = -1.4; // limiter ceiling; the written file is re-measured against -1.0 dBTP

function lufsOf(x) {
	// integratedLufs needs one 400 ms block: pad shorter one-shots with silence for the measurement
	const n = Math.max(x.length, frames(0.4));
	const p = new Float32Array(n);
	p.set(x);
	return integratedLufs(p, p);
}

/** Gain to the target loudness, limited to the ceiling; iterates because the limiter costs level. */
function fit(raw, targetLufs) {
	let x = Float32Array.from(raw);
	const peak = Math.max(...x.map(Math.abs));
	x = x.map((v) => v / (peak || 1));
	let gain = 1;
	let y = x;
	for (let pass = 0; pass < 14; pass++) {
		gain *= dbToLin(clamp(targetLufs - lufsOf(y), -12, 12) * (pass < 8 ? 1 : 0.6));
		y = x.map((v) => v * gain);
		limit(y, y, dbToLin(CEILING_DB), 3);
		if (Math.abs(lufsOf(y) - targetLufs) < 0.1) break;
	}
	return y;
}

function fadeEdges(x) {
	const a = frames(0.0008);
	for (let i = 0; i < a; i++) x[i] *= i / a;
	const b = frames(0.01);
	for (let i = 0; i < b; i++) x[x.length - 1 - i] *= i / b;
	return x;
}

function encodeMono(x) {
	const n = x.length;
	const buf = Buffer.alloc(44 + n * 2);
	buf.write("RIFF", 0);
	buf.writeUInt32LE(36 + n * 2, 4);
	buf.write("WAVE", 8);
	buf.write("fmt ", 12);
	buf.writeUInt32LE(16, 16);
	buf.writeUInt16LE(1, 20);
	buf.writeUInt16LE(1, 22);
	buf.writeUInt32LE(SR, 24);
	buf.writeUInt32LE(SR * 2, 28);
	buf.writeUInt16LE(2, 32);
	buf.writeUInt16LE(16, 34);
	buf.write("data", 36);
	buf.writeUInt32LE(n * 2, 40);
	for (let i = 0; i < n; i++) buf.writeInt16LE(clamp(Math.round(x[i] * 32767), -32768, 32767), 44 + i * 2);
	return buf;
}

function measureFile(path) {
	const wav = decodeWav(readFileSync(path));
	if (wav.sampleRate !== SR || wav.channels.length !== 1) throw new Error(`${path}: expected 44.1 kHz mono`);
	const x = wav.channels[0];
	const pk = peaks([x]);
	let clipped = 0;
	for (const v of x) if (Math.abs(v) >= 0.99997) clipped++;
	return { durationSec: x.length / SR, lufs: lufsOf(x), truePeakDb: linToDb(pk.truePeak), samplePeakDb: linToDb(pk.sample), clipped };
}

// --- main ---------------------------------------------------------------------------------------

if (process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1]) {
	const wanted = process.argv.slice(2);
	const names = Object.keys(SOUNDS).filter((n) => wanted.length === 0 || wanted.includes(n));
	const rowsByDir = new Map();
	for (const name of names) {
		const def = SOUNDS[name];
		const dir = def.dir ?? "abilities";
		const outDir = join(root, "assets", "audio", "sfx", dir);
		mkdirSync(outDir, { recursive: true });
		const y = fadeEdges(fit(def.render(), def.lufs));
		const file = join(outDir, `${name}.wav`);
		writeFileSync(file, encodeMono(y));
		const m = measureFile(file);
		const row = {
			name,
			event: def.event,
			file: `assets/audio/sfx/${dir}/${name}.wav`,
			durationSec: Number(m.durationSec.toFixed(3)),
			lufs: Number(m.lufs.toFixed(1)),
			truePeakDb: Number(m.truePeakDb.toFixed(1)),
			samplePeakDb: Number(m.samplePeakDb.toFixed(1)),
			clipped: m.clipped,
		};
		if (!rowsByDir.has(outDir)) rowsByDir.set(outDir, []);
		rowsByDir.get(outDir).push(row);
		const ok = m.truePeakDb <= -1 && m.clipped === 0 && m.durationSec >= 0.2 && m.durationSec <= 1.5;
		console.log(`${ok ? "ok  " : "FAIL"} ${name}  ${row.durationSec}s  ${row.lufs} LUFS  ${row.truePeakDb} dBTP  clipped ${m.clipped}`);
		if (!ok) process.exitCode = 1;
	}
	for (const [outDir, rows] of rowsByDir) {
		const manifestPath = join(outDir, "measurements.json");
		let all = [];
		try {
			all = JSON.parse(readFileSync(manifestPath, "utf8")).sounds ?? [];
		} catch {
			all = [];
		}
		for (const row of rows) all = all.filter((r) => r.name !== row.name).concat(row);
		all.sort((a, b) => a.name.localeCompare(b.name));
		writeFileSync(manifestPath, JSON.stringify({ generated: "tools/music/sfx.mjs", sampleRate: SR, channels: 1, sounds: all }, null, 2) + "\n");
	}
}
