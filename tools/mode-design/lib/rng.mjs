// PLANNING ONLY. Deterministic seeded PRNG for the mode-design models (mulberry32).
// Nothing in the game uses this file; it exists so every model run is reproducible.

export function makeRng(seed) {
	let state = seed >>> 0;
	function next() {
		state = (state + 0x6d2b79f5) >>> 0;
		let t = state;
		t = Math.imul(t ^ (t >>> 15), t | 1);
		t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
		return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
	}
	return {
		next,
		chance: (p) => next() < p,
		range: (min, max) => min + (max - min) * next(),
		int: (n) => Math.floor(next() * n),
		// Exponential wait with the given mean (seconds).
		wait: (mean) => -Math.log(1 - next()) * mean,
		pick: (list) => list[Math.floor(next() * list.length)],
	};
}

// Stable 32-bit hash of a string (FNV-1a), used to derive per-run seeds and result digests.
export function hash32(text) {
	let h = 0x811c9dc5;
	for (let i = 0; i < text.length; i++) {
		h ^= text.charCodeAt(i);
		h = Math.imul(h, 0x01000193) >>> 0;
	}
	return h >>> 0;
}
