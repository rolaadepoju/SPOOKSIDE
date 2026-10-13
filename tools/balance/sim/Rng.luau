--!strict
-- Deterministic random streams for the balance simulations. xorshift32 on bit32, so a run is
-- byte-for-byte reproducible on any machine running the same Luau. Never use math.random in the
-- simulator: every stream comes from a seed and a label (`Rng.fork`).

export type Rng = {
	state: number,
	spare: number?,
}

local Rng = {}

local TWO32 = 4294967296

-- FNV-1a over a string: stable seeds from labels.
function Rng.hash(text: string): number
	local h = 2166136261
	for index = 1, #text do
		h = bit32.bxor(h, string.byte(text, index))
		h = (h * 16777619) % TWO32
	end
	return h
end

function Rng.new(seed: number): Rng
	local state = math.floor(seed) % TWO32
	if state == 0 then
		state = 2463534242
	end
	return { state = state, spare = nil }
end

-- An independent stream for a sub-purpose ("player:12", "match:3"...).
function Rng.fork(rng: Rng, label: string): Rng
	return Rng.new(Rng.hash(tostring(rng.state) .. ":" .. label))
end

function Rng.nextU32(rng: Rng): number
	local x = rng.state
	x = bit32.bxor(x, bit32.lshift(x, 13))
	x = bit32.bxor(x, bit32.rshift(x, 17))
	x = bit32.bxor(x, bit32.lshift(x, 5))
	rng.state = x
	return x
end

-- Uniform in [0, 1).
function Rng.float(rng: Rng): number
	return Rng.nextU32(rng) / TWO32
end

function Rng.range(rng: Rng, low: number, high: number): number
	return low + (high - low) * Rng.float(rng)
end

-- Uniform integer in [low, high].
function Rng.int(rng: Rng, low: number, high: number): number
	return low + math.floor(Rng.float(rng) * (high - low + 1))
end

function Rng.chance(rng: Rng, p: number): boolean
	return Rng.float(rng) < p
end

-- Standard normal (Box-Muller, caching the second value).
function Rng.normal(rng: Rng, mean: number?, sd: number?): number
	local z: number
	if rng.spare then
		z = rng.spare :: number
		rng.spare = nil
	else
		local u1 = math.max(Rng.float(rng), 1e-12)
		local u2 = Rng.float(rng)
		local r = math.sqrt(-2 * math.log(u1))
		z = r * math.cos(2 * math.pi * u2)
		rng.spare = r * math.sin(2 * math.pi * u2)
	end
	return (mean or 0) + (sd or 1) * z
end

-- Poisson count (Knuth for small means, a rounded normal for large ones).
function Rng.poisson(rng: Rng, lambda: number): number
	if lambda <= 0 then
		return 0
	end
	if lambda > 30 then
		return math.max(0, math.floor(Rng.normal(rng, lambda, math.sqrt(lambda)) + 0.5))
	end
	local limit = math.exp(-lambda)
	local k, p = 0, 1
	repeat
		k += 1
		p *= Rng.float(rng)
	until p <= limit
	return k - 1
end

function Rng.pick<T>(rng: Rng, list: { T }): T
	return list[Rng.int(rng, 1, #list)]
end

-- Index chosen by weight.
function Rng.weighted(rng: Rng, weights: { number }): number
	local total = 0
	for _, w in weights do
		total += w
	end
	local roll = Rng.float(rng) * total
	for index, w in weights do
		roll -= w
		if roll < 0 then
			return index
		end
	end
	return #weights
end

-- Normal CDF inverse (Acklam's approximation): skill percentile -> latent z.
function Rng.zOf(p: number): number
	local q = math.clamp(p, 1e-6, 1 - 1e-6)
	local a = {
		-39.69683028665376,
		220.9460984245205,
		-275.9285104469687,
		138.357751867269,
		-30.66479806614716,
		2.506628277459239,
	}
	local b = {
		-54.47609879822406,
		161.5858368580409,
		-155.6989798598866,
		66.80131188771972,
		-13.28068155288572,
	}
	local c = {
		-0.007784894002430293,
		-0.3223964580411365,
		-2.400758277161838,
		-2.549732539343734,
		4.374664141464968,
		2.938163982698783,
	}
	local d = { 0.007784695709041462, 0.3224671290700398, 2.445134137142996, 3.754408661907416 }
	local low = 0.02425
	if q < low then
		local r = math.sqrt(-2 * math.log(q))
		return (((((c[1] * r + c[2]) * r + c[3]) * r + c[4]) * r + c[5]) * r + c[6])
			/ ((((d[1] * r + d[2]) * r + d[3]) * r + d[4]) * r + 1)
	elseif q > 1 - low then
		local r = math.sqrt(-2 * math.log(1 - q))
		return -(((((c[1] * r + c[2]) * r + c[3]) * r + c[4]) * r + c[5]) * r + c[6])
			/ ((((d[1] * r + d[2]) * r + d[3]) * r + d[4]) * r + 1)
	end
	local r = q - 0.5
	local s = r * r
	return (((((a[1] * s + a[2]) * s + a[3]) * s + a[4]) * s + a[5]) * s + a[6])
		* r
		/ (((((b[1] * s + b[2]) * s + b[3]) * s + b[4]) * s + b[5]) * s + 1)
end

return table.freeze(Rng)
