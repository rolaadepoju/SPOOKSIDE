// Synthesised instruments. Every voice is (freqHz, durSec, vel 0..1, opts, rng) -> mono Float32Array
// that includes its own release/decay tail. Pure synthesis, no samples.

import { SR, TWO_PI, Biquad, clamp, midiToHz } from "./dsp.mjs";

const len = (sec) => Math.max(1, Math.ceil(sec * SR));
const expDecay = (t, tau) => Math.exp(-t / tau);
/** Smooth attack/release envelope for sustained instruments. */
function sustainEnv(t, dur, atk, rel) {
	const a = t < atk ? 0.5 - 0.5 * Math.cos((Math.PI * t) / atk) : 1;
	const r = t > dur ? Math.exp(-(t - dur) / (rel / 4)) : 1;
	return a * r;
}

// ---------------------------------------------------------------- tuned mallets / bells

/** FM celesta: bright glassy bell with fast-decaying modulation index. */
export function celesta(f, dur, vel, o, rng) {
	const T = clamp(2.3 - f / 1400, 0.6, 2.3) * (o.long ?? 1);
	const n = len(T * 2.6);
	const out = new Float32Array(n);
	const ratio = o.ratio ?? 4.0;
	for (let i = 0; i < n; i++) {
		const t = i / SR;
		const idx = 2.4 * expDecay(t, 0.18) + 0.25;
		const mod = Math.sin(TWO_PI * f * ratio * t);
		const y =
			Math.sin(TWO_PI * f * t + idx * mod) * expDecay(t, T * 0.55) +
			0.18 * Math.sin(TWO_PI * f * 2 * t + 0.6 * mod) * expDecay(t, 0.25);
		out[i] = y * vel * 0.42;
	}
	return out;
}

/** Music box: additive tine partials, slight shimmer detune and a metallic comb click. */
export function musicbox(f, dur, vel, o, rng) {
	const T = clamp(2.0 - f / 2000, 0.5, 2.0) * (o.long ?? 1);
	const n = len(T * 2.5);
	const out = new Float32Array(n);
	const partials = [
		[1, 1, 1],
		[2.0, 0.28, 0.55],
		[3.01, 0.2, 0.3],
		[4.97, 0.1, 0.18],
		[7.2, 0.05, 0.1],
	];
	const ph = rng() * 6;
	for (let i = 0; i < n; i++) {
		const t = i / SR;
		let y = 0;
		for (const [r, a, d] of partials) {
			const fr = f * r;
			if (fr > 16000) continue;
			y +=
				a *
				expDecay(t, T * 0.5 * d) *
				(Math.sin(TWO_PI * fr * t + ph) + 0.5 * Math.sin(TWO_PI * fr * 1.0025 * t));
		}
		out[i] = y * vel * 0.3;
	}
	const click = new Biquad("bp", 6500, 2);
	for (let i = 0; i < SR * 0.01; i++) out[i] += click.process(rng() * 2 - 1) * expDecay(i / SR, 0.002) * vel * 0.12;
	return out;
}

/** Modal marimba / xylophone: a few decaying modes with a soft mallet knock. */
export function marimba(f, dur, vel, o, rng) {
	const xylo = o.xylo === true;
	const T = clamp((xylo ? 0.55 : 1.5) - f / 1600, 0.12, 1.4);
	const modes = xylo
		? [
				[1, 1, 1],
				[3.0, 0.55, 0.3],
				[6.0, 0.25, 0.12],
			]
		: [
				[1, 1, 1],
				[3.93, 0.4, 0.22],
				[9.9, 0.12, 0.07],
			];
	const n = len(T * 3.2);
	const out = new Float32Array(n);
	for (let i = 0; i < n; i++) {
		const t = i / SR;
		let y = 0;
		for (const [r, a, d] of modes) y += a * expDecay(t, T * d) * Math.sin(TWO_PI * f * r * t);
		out[i] = y * vel * 0.55;
	}
	const knock = new Biquad("lp", 1800, 0.7);
	for (let i = 0; i < SR * 0.012; i++) out[i] += knock.process(rng() * 2 - 1) * expDecay(i / SR, 0.003) * vel * 0.25;
	return out;
}

/** Church-style tolled bell: inharmonic partials with a low hum, long decay. */
export function toll(f, dur, vel, o, rng) {
	const T = (o.T ?? 4.2) * 1;
	const n = len(T * 2.4);
	const out = new Float32Array(n);
	const parts = [
		[0.5, 0.55, 1.6],
		[1.0, 1.0, 1.0],
		[1.183, 0.55, 0.8],
		[1.506, 0.45, 0.6],
		[2.0, 0.5, 0.5],
		[2.514, 0.3, 0.4],
		[3.011, 0.22, 0.3],
		[4.166, 0.12, 0.2],
	];
	for (let i = 0; i < n; i++) {
		const t = i / SR;
		let y = 0;
		for (const [r, a, d] of parts) y += a * expDecay(t, T * 0.45 * d) * Math.sin(TWO_PI * f * r * t);
		out[i] = y * vel * 0.3 * Math.min(1, t / 0.002);
	}
	return out;
}

/** Warped bell: FM bell with a downward pitch bend and a detuned twin, uncanny but cute. */
export function warpbell(f, dur, vel, o, rng) {
	const T = o.T ?? 2.4;
	const n = len(T * 2.2);
	const out = new Float32Array(n);
	const bend = o.bend ?? 0.025;
	let p1 = 0;
	let p2 = 0;
	let m1 = 0;
	for (let i = 0; i < n; i++) {
		const t = i / SR;
		const fb = f * (1 - bend * (1 - expDecay(t, 0.7)));
		p1 += (TWO_PI * fb) / SR;
		p2 += (TWO_PI * fb * 1.006) / SR;
		m1 += (TWO_PI * fb * 1.414) / SR;
		const idx = 3.2 * expDecay(t, 0.45) + 0.3;
		const y = Math.sin(p1 + idx * Math.sin(m1)) + 0.6 * Math.sin(p2 + 0.7 * idx * Math.sin(m1 * 0.5));
		out[i] = y * expDecay(t, T * 0.5) * vel * 0.26;
	}
	return out;
}

// ---------------------------------------------------------------- plucked strings

/** Karplus-Strong plucked string with fractional-delay allpass tuning. */
function karplus(f, T60, damp, pluck, rng, seconds, brightness) {
	const n = len(seconds);
	const out = new Float32Array(n);
	const D0 = SR / f - 0.5;
	const D = Math.max(2, Math.floor(D0 - 0.5));
	const frac = D0 - D;
	const apc = (1 - frac) / (1 + frac);
	const buf = new Float32Array(D + 1);
	// excitation: lowpassed noise burst, DC removed
	let lp = 0;
	let mean = 0;
	for (let i = 0; i <= D; i++) {
		lp += (rng() * 2 - 1 - lp) * brightness;
		buf[i] = lp;
		mean += lp;
	}
	mean /= D + 1;
	let peak = 0;
	for (let i = 0; i <= D; i++) {
		buf[i] -= mean;
		peak = Math.max(peak, Math.abs(buf[i]));
	}
	for (let i = 0; i <= D; i++) buf[i] = (buf[i] / (peak || 1)) * pluck;
	const g = Math.pow(0.001, 1 / (f * T60));
	let idx = 0;
	let last = 0;
	let apx = 0;
	let apy = 0;
	const Dn = D + 1;
	for (let i = 0; i < n; i++) {
		const o = buf[idx];
		out[i] = o;
		const avg = damp * o + (1 - damp) * last;
		last = o;
		const y = apc * avg + apx - apc * apy;
		apx = avg;
		apy = y;
		buf[idx] = y * g;
		if (++idx >= Dn) idx = 0;
	}
	return out;
}

/** Pizzicato strings: short bright pluck. */
export function pizz(f, dur, vel, o, rng) {
	const out = karplus(f, o.T ?? 0.55, 0.5, 1, rng, (o.T ?? 0.55) * 1.3, 0.55);
	const body = new Biquad("peak", 900, 1.2, 4);
	for (let i = 0; i < out.length; i++) out[i] = body.process(out[i]) * vel * 0.9;
	return out;
}

/** Plucked upright bass: low KS string, rounded, with a woody thump. */
export function upright(f, dur, vel, o, rng) {
	const T = o.T ?? 0.9;
	const out = karplus(f, T, 0.42, 1, rng, T * 1.2, 0.18);
	const lp = new Biquad("lp", 520 + vel * 300, 0.7);
	const body = new Biquad("peak", 110, 1.0, 5);
	for (let i = 0; i < out.length; i++) out[i] = body.process(lp.process(out[i])) * vel * 1.3;
	const thump = new Biquad("bp", 180, 1.5);
	for (let i = 0; i < SR * 0.03; i++) out[i] += thump.process(rng() * 2 - 1) * expDecay(i / SR, 0.01) * vel * 0.15;
	return out;
}

// ---------------------------------------------------------------- reeds, strings, voices

/** Odd-harmonic clarinet / bass clarinet with breath noise and delayed vibrato. */
export function clarinet(f, dur, vel, o, rng) {
	const bass = o.bass === true;
	const rel = 0.14;
	const n = len(dur + rel * 2);
	const out = new Float32Array(n);
	const harm = bass
		? [1, 0.06, 0.62, 0.04, 0.34, 0.03, 0.16, 0.02, 0.08]
		: [1, 0.05, 0.52, 0.03, 0.3, 0.02, 0.14, 0.015, 0.08];
	const breath = new Biquad("bp", 2400, 0.8);
	const tone = new Biquad("lp", bass ? 1700 : 3200, 0.7);
	const vibRate = o.vibRate ?? 5.1;
	const vibDepth = o.vib ?? 0.0035;
	let ph = rng() * 6;
	for (let i = 0; i < n; i++) {
		const t = i / SR;
		const vib = vibDepth * clamp((t - 0.22) / 0.35, 0, 1) * Math.sin(TWO_PI * vibRate * t);
		ph += (TWO_PI * f * (1 + vib)) / SR;
		let y = 0;
		for (let h = 0; h < harm.length; h++) y += harm[h] * Math.sin(ph * (h + 1));
		const e = sustainEnv(t, dur, o.atk ?? 0.045, rel);
		const swell = 0.88 + 0.12 * Math.sin(TWO_PI * 0.7 * t + 1);
		const b = breath.process(rng() * 2 - 1) * 0.035 * (t < 0.08 ? 3 : 1);
		out[i] = tone.process((y * 0.34 + b) * e * swell) * vel;
	}
	return out;
}

/** Detuned-saw string ensemble (low strings) with slow bow attack. */
export function strings(f, dur, vel, o, rng) {
	const rel = 0.35;
	const n = len(dur + rel * 2);
	const out = new Float32Array(n);
	const detunes = [-9, 0, 8];
	const phs = detunes.map(() => rng());
	const lp = new Biquad("lp", clamp(f * 4 + 500, 600, 3200), 0.6);
	const lp2 = new Biquad("lp", clamp(f * 5, 700, 3500), 0.5);
	for (let i = 0; i < n; i++) {
		const t = i / SR;
		const vib = 0.0025 * clamp((t - 0.3) / 0.5, 0, 1) * Math.sin(TWO_PI * 4.8 * t);
		let y = 0;
		for (let k = 0; k < 3; k++) {
			const fk = f * Math.pow(2, detunes[k] / 1200) * (1 + vib);
			phs[k] += fk / SR;
			if (phs[k] >= 1) phs[k] -= 1;
			y += 2 * phs[k] - 1;
		}
		const e = sustainEnv(t, dur, o.atk ?? 0.18, rel);
		out[i] = lp2.process(lp.process(y)) * e * vel * 0.3;
	}
	return out;
}

/** "Oo" choir pad: detuned saws through vocal formants F1 300, F2 870, F3 2240. */
export function choir(f, dur, vel, o, rng) {
	const rel = 0.6;
	const n = len(dur + rel * 2);
	const out = new Float32Array(n);
	const f1 = new Biquad("bp", 300, 5);
	const f2 = new Biquad("bp", 870, 8);
	const f3 = new Biquad("bp", 2240, 10);
	const detunes = [-11, -3, 4, 12];
	const phs = detunes.map(() => rng());
	for (let i = 0; i < n; i++) {
		const t = i / SR;
		const vib = 0.003 * clamp((t - 0.4) / 0.6, 0, 1) * Math.sin(TWO_PI * 5.2 * t + 0.5);
		let y = 0;
		for (let k = 0; k < detunes.length; k++) {
			phs[k] += (f * Math.pow(2, detunes[k] / 1200) * (1 + vib)) / SR;
			if (phs[k] >= 1) phs[k] -= 1;
			y += 2 * phs[k] - 1;
		}
		y *= 0.25;
		const s = f1.process(y) * 1.0 + f2.process(y) * 0.5 + f3.process(y) * 0.12;
		out[i] = s * sustainEnv(t, dur, o.atk ?? 0.4, rel) * vel * 1.2;
	}
	return out;
}

/** Theremin-ish sine with vibrato, portamento (from) and an optional bend in semitones. */
export function theremin(f, dur, vel, o, rng) {
	const rel = 0.2;
	const n = len(dur + rel * 2);
	const out = new Float32Array(n);
	const from = o.from ? midiToHz(o.from) : f;
	const glide = o.glide ?? 0.12;
	const bend = o.bend ?? 0;
	let ph = 0;
	for (let i = 0; i < n; i++) {
		const t = i / SR;
		const base = f * Math.pow(from / f, Math.exp(-t / (glide / 3)));
		const bnd = Math.pow(2, (bend * clamp(t / Math.max(dur, 0.1), 0, 1) ** 2) / 12);
		const vib = 0.012 * clamp((t - 0.1) / 0.3, 0, 1) * Math.sin(TWO_PI * 5.8 * t);
		ph += (TWO_PI * base * bnd * (1 + vib)) / SR;
		const y = Math.sin(ph) + 0.12 * Math.sin(2 * ph) + 0.03 * Math.sin(3 * ph);
		out[i] = y * sustainEnv(t, dur, 0.07, rel) * vel * 0.4;
	}
	return out;
}

/** Muted upright piano: inharmonic partials, felt-damped, soft hammer. */
export function piano(f, dur, vel, o, rng) {
	const T = clamp(2.4 - f / 450, 0.35, 2.2) * 0.55 * (o.long ?? 1);
	const n = len(T * 2.4);
	const out = new Float32Array(n);
	const B = 0.0005;
	const amps = [1, 0.62, 0.38, 0.22, 0.14, 0.08, 0.05];
	for (let i = 0; i < n; i++) {
		const t = i / SR;
		let y = 0;
		for (let h = 1; h <= amps.length; h++) {
			const fh = f * h * Math.sqrt(1 + B * h * h);
			if (fh > 6000) break;
			const d = expDecay(t, T / (1 + 0.8 * h));
			y += amps[h - 1] * d * (Math.sin(TWO_PI * fh * t) + Math.sin(TWO_PI * fh * 1.0013 * t + 1)) * 0.5;
		}
		out[i] = y * vel * 0.5 * Math.min(1, t / 0.003);
	}
	const felt = new Biquad("lp", 1500 + vel * 900, 0.7);
	const thump = new Biquad("lp", 500, 0.7);
	for (let i = 0; i < n; i++) {
		const nz = i < SR * 0.02 ? thump.process(rng() * 2 - 1) * expDecay(i / SR, 0.006) * 0.2 * vel : 0;
		out[i] = felt.process(out[i] + nz);
	}
	return out;
}

// ---------------------------------------------------------------- percussion

export function kick(f, dur, vel, o, rng) {
	const n = len(0.45);
	const out = new Float32Array(n);
	const base = o.base ?? 46;
	let ph = 0;
	for (let i = 0; i < n; i++) {
		const t = i / SR;
		ph += (TWO_PI * (base + 85 * expDecay(t, 0.03))) / SR;
		out[i] = Math.sin(ph) * expDecay(t, o.tau ?? 0.13) * vel * 0.9;
	}
	const click = new Biquad("lp", 2500, 0.7);
	for (let i = 0; i < SR * 0.004; i++) out[i] += click.process(rng() * 2 - 1) * (1 - i / (SR * 0.004)) * vel * 0.15;
	return out;
}

/** Brushed snare: noisy swish with a soft rise and a little body. o.long = sweep length multiplier. */
export function brush(f, dur, vel, o, rng) {
	const L = o.long ?? 1;
	const n = len(0.32 * L + 0.05);
	const out = new Float32Array(n);
	const hp = new Biquad("hp", 1800, 0.7);
	const bp = new Biquad("bp", 5200, 0.55);
	const body = new Biquad("bp", 190, 2);
	for (let i = 0; i < n; i++) {
		const t = i / SR;
		const x = rng() * 2 - 1;
		const e = (1 - Math.exp(-t / (0.012 * L))) * Math.exp(-t / (0.085 * L));
		const sw = bp.process(hp.process(x));
		out[i] = (sw * e * 0.8 + body.process(x) * Math.exp(-t / 0.05) * (o.body ?? 0.35)) * vel * 0.7;
	}
	return out;
}

export function snap(f, dur, vel, o, rng) {
	const n = len(0.18);
	const out = new Float32Array(n);
	const hp = new Biquad("hp", 1300, 0.7);
	const res = new Biquad("bp", 2000, 3.5);
	const res2 = new Biquad("bp", 1150, 5);
	for (let i = 0; i < n; i++) {
		const t = i / SR;
		const x = rng() * 2 - 1;
		out[i] = (hp.process(x) * 0.4 + res.process(x) * 1.2) * expDecay(t, 0.016) * vel * 0.8 + res2.process(x) * expDecay(t, 0.03) * vel * 0.4;
	}
	return out;
}

export function clap(f, dur, vel, o, rng) {
	const n = len(0.3);
	const out = new Float32Array(n);
	const bp = new Biquad("bp", 1500, 1.1);
	const hp = new Biquad("hp", 600, 0.7);
	const burst = [0, 0.009, 0.019, 0.03];
	for (let i = 0; i < n; i++) {
		const t = i / SR;
		let e = 0;
		for (let b = 0; b < burst.length; b++) if (t >= burst[b]) e = Math.max(e, expDecay(t - burst[b], b === 3 ? 0.07 : 0.005));
		out[i] = bp.process(hp.process(rng() * 2 - 1)) * e * vel * 0.9;
	}
	return out;
}

export function shaker(f, dur, vel, o, rng) {
	const tau = o.tau ?? 0.03;
	const n = len(tau * 8);
	const out = new Float32Array(n);
	const hp = new Biquad("hp", 5500, 0.7);
	const bp = new Biquad("bp", 8500, 0.6);
	for (let i = 0; i < n; i++) {
		const t = i / SR;
		out[i] = bp.process(hp.process(rng() * 2 - 1)) * (1 - Math.exp(-t / 0.004)) * expDecay(t, tau) * vel * 0.55;
	}
	return out;
}

export function tom(f, dur, vel, o, rng) {
	const n = len(0.6);
	const out = new Float32Array(n);
	let ph = 0;
	for (let i = 0; i < n; i++) {
		const t = i / SR;
		ph += (TWO_PI * f * (1 + 0.55 * expDecay(t, 0.035))) / SR;
		out[i] = (Math.sin(ph) * expDecay(t, o.tau ?? 0.2) + 0.25 * Math.sin(ph * 1.5) * expDecay(t, 0.07)) * vel * 0.8;
	}
	const thud = new Biquad("lp", 900, 0.7);
	for (let i = 0; i < SR * 0.01; i++) out[i] += thud.process(rng() * 2 - 1) * expDecay(i / SR, 0.003) * vel * 0.2;
	return out;
}

export function woodblock(f, dur, vel, o, rng) {
	const n = len(0.12);
	const out = new Float32Array(n);
	for (let i = 0; i < n; i++) {
		const t = i / SR;
		out[i] =
			(Math.sin(TWO_PI * f * t) * expDecay(t, 0.012) + 0.5 * Math.sin(TWO_PI * f * 1.5 * t) * expDecay(t, 0.008)) *
			vel *
			0.6;
	}
	return out;
}

/** Soft creak: filtered noise whose centre frequency slides, very quiet. */
export function creak(f, dur, vel, o, rng) {
	const n = len(dur + 0.2);
	const out = new Float32Array(n);
	const bp = new Biquad("bp", f, 9);
	for (let i = 0; i < n; i++) {
		const t = i / SR;
		if (i % 64 === 0) bp.set("bp", f * (1 + 0.45 * (t / dur)) * (1 + 0.04 * Math.sin(t * 60)), 9);
		out[i] = bp.process(rng() * 2 - 1) * Math.sin((Math.PI * clamp(t / dur, 0, 1))) * vel * 0.9;
	}
	return out;
}

export const INSTRUMENTS = {
	celesta,
	musicbox,
	marimba,
	toll,
	warpbell,
	pizz,
	upright,
	clarinet,
	strings,
	choir,
	theremin,
	piano,
	kick,
	brush,
	snap,
	clap,
	shaker,
	tom,
	woodblock,
	creak,
};
