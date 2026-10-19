// Core DSP helpers for the SPOOKSIDE music toolkit: deterministic noise, biquads,
// a Freeverb-style stereo reverb and WAV read/write. Pure JS, no dependencies.

export const SR = 44100;
export const TWO_PI = Math.PI * 2;

/** Deterministic 32-bit hash of any mix of numbers/strings (used for humanising). */
export function hash32(...vals) {
	let h = 2166136261 >>> 0;
	for (const v of vals) {
		const s = typeof v === "number" ? String(Math.round(v * 1000)) : String(v);
		for (let i = 0; i < s.length; i++) {
			h ^= s.charCodeAt(i);
			h = Math.imul(h, 16777619) >>> 0;
		}
		h ^= 0x9e37;
		h = Math.imul(h, 16777619) >>> 0;
	}
	h ^= h >>> 15;
	h = Math.imul(h, 2246822519) >>> 0;
	h ^= h >>> 13;
	return h >>> 0;
}

/** Uniform 0..1 from a hash of the arguments. */
export function rnd(...vals) {
	return hash32(...vals) / 4294967296;
}

/** Seeded PRNG (mulberry32), returns a function giving 0..1. */
export function makeRng(seed) {
	let a = seed >>> 0;
	return () => {
		a = (a + 0x6d2b79f5) >>> 0;
		let t = a;
		t = Math.imul(t ^ (t >>> 15), t | 1);
		t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
		return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
	};
}

export const dbToLin = (db) => Math.pow(10, db / 20);
export const linToDb = (x) => 20 * Math.log10(Math.max(x, 1e-12));
export const midiToHz = (m) => 440 * Math.pow(2, (m - 69) / 12);
export const clamp = (x, lo, hi) => Math.min(hi, Math.max(lo, x));

/** RBJ biquad (transposed direct form II). type: lp, hp, bp, notch, peak, lowshelf, highshelf. */
export class Biquad {
	constructor(type, f, q = 0.7071, gainDb = 0) {
		this.z1 = 0;
		this.z2 = 0;
		this.set(type, f, q, gainDb);
	}
	set(type, f, q = 0.7071, gainDb = 0) {
		const w0 = (TWO_PI * Math.min(f, SR * 0.45)) / SR;
		const cw = Math.cos(w0);
		const sw = Math.sin(w0);
		const alpha = sw / (2 * q);
		const A = Math.pow(10, gainDb / 40);
		let b0, b1, b2, a0, a1, a2;
		switch (type) {
			case "lp":
				b0 = (1 - cw) / 2;
				b1 = 1 - cw;
				b2 = b0;
				a0 = 1 + alpha;
				a1 = -2 * cw;
				a2 = 1 - alpha;
				break;
			case "hp":
				b0 = (1 + cw) / 2;
				b1 = -(1 + cw);
				b2 = b0;
				a0 = 1 + alpha;
				a1 = -2 * cw;
				a2 = 1 - alpha;
				break;
			case "bp": // constant 0 dB peak gain
				b0 = alpha;
				b1 = 0;
				b2 = -alpha;
				a0 = 1 + alpha;
				a1 = -2 * cw;
				a2 = 1 - alpha;
				break;
			case "notch":
				b0 = 1;
				b1 = -2 * cw;
				b2 = 1;
				a0 = 1 + alpha;
				a1 = -2 * cw;
				a2 = 1 - alpha;
				break;
			case "peak":
				b0 = 1 + alpha * A;
				b1 = -2 * cw;
				b2 = 1 - alpha * A;
				a0 = 1 + alpha / A;
				a1 = -2 * cw;
				a2 = 1 - alpha / A;
				break;
			case "lowshelf": {
				const s = 2 * Math.sqrt(A) * alpha;
				b0 = A * (A + 1 - (A - 1) * cw + s);
				b1 = 2 * A * (A - 1 - (A + 1) * cw);
				b2 = A * (A + 1 - (A - 1) * cw - s);
				a0 = A + 1 + (A - 1) * cw + s;
				a1 = -2 * (A - 1 + (A + 1) * cw);
				a2 = A + 1 + (A - 1) * cw - s;
				break;
			}
			case "highshelf": {
				const s = 2 * Math.sqrt(A) * alpha;
				b0 = A * (A + 1 + (A - 1) * cw + s);
				b1 = -2 * A * (A - 1 + (A + 1) * cw);
				b2 = A * (A + 1 + (A - 1) * cw - s);
				a0 = A + 1 - (A - 1) * cw + s;
				a1 = 2 * (A - 1 - (A + 1) * cw);
				a2 = A + 1 - (A - 1) * cw - s;
				break;
			}
			default:
				throw new Error("biquad type " + type);
		}
		this.b0 = b0 / a0;
		this.b1 = b1 / a0;
		this.b2 = b2 / a0;
		this.a1 = a1 / a0;
		this.a2 = a2 / a0;
		return this;
	}
	process(x) {
		const y = this.b0 * x + this.z1;
		this.z1 = this.b1 * x - this.a1 * y + this.z2;
		this.z2 = this.b2 * x - this.a2 * y;
		return y;
	}
	run(arr) {
		for (let i = 0; i < arr.length; i++) arr[i] = this.process(arr[i]);
		return arr;
	}
}

/** One-pole lowpass coefficient helper. */
export function onePole(fc) {
	const a = Math.exp((-TWO_PI * fc) / SR);
	let y = 0;
	return (x) => {
		y = (1 - a) * x + a * y;
		return y;
	};
}

/**
 * Freeverb-style stereo reverb. Input is a mono array; returns [wetL, wetR].
 * room 0..1 (decay length), damp 0..1 (HF absorption), width 0..1.
 */
export function freeverb(input, { room = 0.82, damp = 0.45, width = 1, preDelayMs = 18 } = {}) {
	const combT = [1116, 1188, 1277, 1356, 1422, 1491, 1557, 1617];
	const apT = [556, 441, 341, 225];
	const spread = 23;
	const feedback = 0.7 + 0.28 * room;
	const n = input.length;
	const pre = Math.round((preDelayMs / 1000) * SR);
	const outs = [new Float32Array(n), new Float32Array(n)];
	for (let ch = 0; ch < 2; ch++) {
		const combs = combT.map((t) => ({
			buf: new Float32Array(t + (ch ? spread : 0)),
			idx: 0,
			store: 0,
		}));
		const aps = apT.map((t) => ({ buf: new Float32Array(t + (ch ? spread : 0)), idx: 0 }));
		const out = outs[ch];
		const d1 = damp;
		const d2 = 1 - damp;
		for (let i = 0; i < n; i++) {
			const x = (i >= pre ? input[i - pre] : 0) * 0.015;
			let acc = 0;
			for (let c = 0; c < combs.length; c++) {
				const cb = combs[c];
				const o = cb.buf[cb.idx];
				cb.store = o * d2 + cb.store * d1;
				cb.buf[cb.idx] = x + cb.store * feedback;
				if (++cb.idx >= cb.buf.length) cb.idx = 0;
				acc += o;
			}
			for (let a = 0; a < aps.length; a++) {
				const ap = aps[a];
				const bo = ap.buf[ap.idx];
				const o = -acc + bo;
				ap.buf[ap.idx] = acc + bo * 0.5;
				if (++ap.idx >= ap.buf.length) ap.idx = 0;
				acc = o;
			}
			out[i] = acc;
		}
	}
	// stereo width mix
	const w1 = 0.5 * (1 + width);
	const w2 = 0.5 * (1 - width);
	const L = outs[0];
	const R = outs[1];
	for (let i = 0; i < n; i++) {
		const l = L[i];
		const r = R[i];
		L[i] = l * w1 + r * w2;
		R[i] = r * w1 + l * w2;
	}
	return [L, R];
}

/** Encode stereo float arrays (-1..1) as 16-bit PCM WAV (44.1 kHz). Light TPDF dither. */
export function encodeWav(L, R, sampleRate = SR, ditherSeed = 12345) {
	const n = L.length;
	const buf = Buffer.alloc(44 + n * 4);
	buf.write("RIFF", 0);
	buf.writeUInt32LE(36 + n * 4, 4);
	buf.write("WAVE", 8);
	buf.write("fmt ", 12);
	buf.writeUInt32LE(16, 16);
	buf.writeUInt16LE(1, 20);
	buf.writeUInt16LE(2, 22);
	buf.writeUInt32LE(sampleRate, 24);
	buf.writeUInt32LE(sampleRate * 4, 28);
	buf.writeUInt16LE(4, 32);
	buf.writeUInt16LE(16, 34);
	buf.write("data", 36);
	buf.writeUInt32LE(n * 4, 40);
	const rng = makeRng(ditherSeed);
	let o = 44;
	for (let i = 0; i < n; i++) {
		for (let ch = 0; ch < 2; ch++) {
			const x = (ch ? R[i] : L[i]) * 32767 + (rng() - rng()) * 0.5;
			buf.writeInt16LE(Math.max(-32768, Math.min(32767, Math.round(x))), o);
			o += 2;
		}
	}
	return buf;
}

/** Decode a 16-bit PCM stereo/mono WAV into {sampleRate, channels: Float32Array[]}. */
export function decodeWav(buf) {
	if (buf.toString("ascii", 0, 4) !== "RIFF") throw new Error("not a RIFF file");
	let pos = 12;
	let fmt = null;
	let data = null;
	while (pos + 8 <= buf.length) {
		const id = buf.toString("ascii", pos, pos + 4);
		const size = buf.readUInt32LE(pos + 4);
		if (id === "fmt ") {
			fmt = {
				format: buf.readUInt16LE(pos + 8),
				channels: buf.readUInt16LE(pos + 10),
				sampleRate: buf.readUInt32LE(pos + 12),
				bits: buf.readUInt16LE(pos + 22),
			};
		} else if (id === "data") {
			data = buf.subarray(pos + 8, pos + 8 + size);
		}
		pos += 8 + size + (size & 1);
	}
	if (!fmt || !data || fmt.bits !== 16) throw new Error("unsupported wav");
	const frames = Math.floor(data.length / (2 * fmt.channels));
	const channels = [];
	for (let c = 0; c < fmt.channels; c++) channels.push(new Float32Array(frames));
	for (let i = 0; i < frames; i++) {
		for (let c = 0; c < fmt.channels; c++) {
			channels[c][i] = data.readInt16LE((i * fmt.channels + c) * 2) / 32768;
		}
	}
	return { sampleRate: fmt.sampleRate, channels };
}
