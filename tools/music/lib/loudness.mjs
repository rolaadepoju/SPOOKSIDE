// Loudness + dynamics: BS.1770 K-weighted integrated loudness, 4x oversampled true peak,
// a gentle bus compressor and a lookahead peak limiter. Loop-aware via circular processing.

import { SR, Biquad, dbToLin, linToDb } from "./dsp.mjs";

/** BS.1770 K-weighting filters (shelf + RLB highpass) as two Biquad-like objects. */
function kFilters() {
	const mk = (b0, b1, b2, a1, a2) => {
		const f = new Biquad("lp", 1000);
		Object.assign(f, { b0, b1, b2, a1, a2, z1: 0, z2: 0 });
		return f;
	};
	// stage 1: high shelf
	let f0 = 1681.974450955533;
	let G = 3.999843853973347;
	let Q = 0.7071752369554196;
	let K = Math.tan((Math.PI * f0) / SR);
	const Vh = Math.pow(10, G / 20);
	const Vb = Math.pow(Vh, 0.4996667741545416);
	let a0 = 1 + K / Q + K * K;
	const s1 = mk(
		(Vh + (Vb * K) / Q + K * K) / a0,
		(2 * (K * K - Vh)) / a0,
		(Vh - (Vb * K) / Q + K * K) / a0,
		(2 * (K * K - 1)) / a0,
		(1 - K / Q + K * K) / a0,
	);
	// stage 2: RLB highpass
	f0 = 38.13547087602444;
	Q = 0.5003270373238773;
	K = Math.tan((Math.PI * f0) / SR);
	a0 = 1 + K / Q + K * K;
	const s2 = mk(1, -2, 1, (2 * (K * K - 1)) / a0, (1 - K / Q + K * K) / a0);
	return [s1, s2];
}

/** Integrated loudness (LUFS) of stereo arrays, gated per BS.1770-4. */
export function integratedLufs(L, R) {
	const chans = [L, R].map((x) => {
		const [a, b] = kFilters();
		const y = new Float64Array(x.length);
		for (let i = 0; i < x.length; i++) y[i] = b.process(a.process(x[i]));
		return y;
	});
	const block = Math.round(0.4 * SR);
	const hop = Math.round(0.1 * SR);
	const n = L.length;
	if (n < block) return -Infinity;
	// prefix sums of squares
	const ps = chans.map((y) => {
		const p = new Float64Array(y.length + 1);
		for (let i = 0; i < y.length; i++) p[i + 1] = p[i] + y[i] * y[i];
		return p;
	});
	const blocks = [];
	for (let s = 0; s + block <= n; s += hop) {
		let z = 0;
		for (const p of ps) z += (p[s + block] - p[s]) / block;
		blocks.push(z);
	}
	const lk = (z) => -0.691 + 10 * Math.log10(z);
	const abs = blocks.filter((z) => z > 0 && lk(z) > -70);
	if (!abs.length) return -Infinity;
	const rel = lk(abs.reduce((a, b) => a + b, 0) / abs.length) - 10;
	const gated = abs.filter((z) => lk(z) > rel);
	if (!gated.length) return -Infinity;
	return lk(gated.reduce((a, b) => a + b, 0) / gated.length);
}

// 4x polyphase windowed-sinc interpolation taps (Kaiser-ish via Blackman window).
const TP_TAPS = 32;
const tpKernel = (() => {
	const k = [];
	for (let ph = 1; ph < 4; ph++) {
		const frac = ph / 4;
		const h = [];
		for (let j = -TP_TAPS / 2 + 1; j <= TP_TAPS / 2; j++) {
			const x = j - frac;
			const sinc = Math.abs(x) < 1e-9 ? 1 : Math.sin(Math.PI * x) / (Math.PI * x);
			const w = 0.42 + 0.5 * Math.cos((Math.PI * x) / (TP_TAPS / 2 + 0.5)) + 0.08 * Math.cos((2 * Math.PI * x) / (TP_TAPS / 2 + 0.5));
			h.push(sinc * w);
		}
		k.push(h);
	}
	return k;
})();

/** Sample peak and approximate true peak (linear) of the arrays. */
export function peaks(chs) {
	let sp = 0;
	for (const c of chs) for (let i = 0; i < c.length; i++) sp = Math.max(sp, Math.abs(c[i]));
	let tp = sp;
	const thr = sp * 0.6;
	for (const c of chs) {
		const n = c.length;
		for (let i = 0; i < n; i++) {
			if (Math.abs(c[i]) < thr && Math.abs(c[Math.min(n - 1, i + 1)]) < thr) continue;
			for (const h of tpKernel) {
				let s = 0;
				for (let j = 0; j < TP_TAPS; j++) {
					const idx = i + j - TP_TAPS / 2 + 1;
					if (idx >= 0 && idx < n) s += c[idx] * h[j];
				}
				tp = Math.max(tp, Math.abs(s));
			}
		}
	}
	return { sample: sp, truePeak: tp };
}

/** Run fn on circularly-extended copies (loop) or directly (one-shot); keeps arrays in place. */
export function circ(L, R, loop, fn) {
	if (!loop) return fn(L, R);
	const n = L.length;
	const L3 = new Float32Array(n * 3);
	const R3 = new Float32Array(n * 3);
	for (let k = 0; k < 3; k++) {
		L3.set(L, k * n);
		R3.set(R, k * n);
	}
	fn(L3, R3);
	L.set(L3.subarray(n, 2 * n));
	R.set(R3.subarray(n, 2 * n));
}

/** Feed-forward stereo-linked compressor with soft knee. */
export function compress(L, R, { thresh = -22, ratio = 2, attack = 0.012, release = 0.18, knee = 8 } = {}) {
	const n = L.length;
	const ac = Math.exp(-1 / (attack * SR));
	const rc = Math.exp(-1 / (release * SR));
	let env = 0;
	for (let i = 0; i < n; i++) {
		const lv = Math.max(Math.abs(L[i]), Math.abs(R[i]));
		env = lv > env ? ac * env + (1 - ac) * lv : rc * env + (1 - rc) * lv;
		const db = linToDb(env);
		const over = db - thresh;
		let red = 0;
		if (over > knee / 2) red = over * (1 - 1 / ratio);
		else if (over > -knee / 2) red = ((over + knee / 2) ** 2 / (2 * knee)) * (1 - 1 / ratio);
		const g = dbToLin(-red);
		L[i] *= g;
		R[i] *= g;
	}
}

/** Lookahead peak limiter: gain curve = box-smoothed sliding minimum of the required gain. */
export function limit(L, R, ceiling, lookMs = 4) {
	const n = L.length;
	const w = Math.max(2, Math.round((lookMs / 1000) * SR));
	const req = new Float32Array(n);
	for (let i = 0; i < n; i++) {
		const m = Math.max(Math.abs(L[i]), Math.abs(R[i]));
		req[i] = m > ceiling ? ceiling / m : 1;
	}
	// sliding minimum over [i-w, i+w] with a monotonic deque
	const mn = new Float32Array(n);
	const dq = new Int32Array(n);
	let head = 0;
	let tail = 0;
	let nextIn = 0;
	for (let i = 0; i < n; i++) {
		const hiIdx = Math.min(n - 1, i + w);
		while (nextIn <= hiIdx) {
			while (tail > head && req[dq[tail - 1]] >= req[nextIn]) tail--;
			dq[tail++] = nextIn++;
		}
		while (dq[head] < i - w) head++;
		mn[i] = req[dq[head]];
	}
	// box smooth of width 2w+1 (<= min window width keeps gain <= required)
	const ps = new Float64Array(n + 1);
	for (let i = 0; i < n; i++) ps[i + 1] = ps[i] + mn[i];
	for (let i = 0; i < n; i++) {
		const a = Math.max(0, i - w);
		const b = Math.min(n, i + w + 1);
		const g = (ps[b] - ps[a]) / (b - a);
		L[i] *= g;
		R[i] *= g;
	}
}

export { dbToLin, linToDb };
