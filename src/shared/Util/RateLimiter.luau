--!strict
-- The one generic token bucket, per key (usually a UserId). Pure: the caller
-- passes the time. Endpoint policies (named buckets) live in Server/Platform/RateLimiter.

export type Limiter = {
	capacity: number,
	refillPerSecond: number,
	buckets: { [any]: { tokens: number, at: number } },
}

local RateLimiter = {}

function RateLimiter.new(capacity: number, refillPerSecond: number): Limiter
	return { capacity = capacity, refillPerSecond = refillPerSecond, buckets = {} }
end

-- Spends one token for `key`; returns false when the key is over its limit.
function RateLimiter.allow(limiter: Limiter, key: any, now: number): boolean
	local bucket = limiter.buckets[key]
	if not bucket then
		bucket = { tokens = limiter.capacity, at = now }
		limiter.buckets[key] = bucket
	end
	local elapsed = math.max(0, now - bucket.at)
	bucket.tokens = math.min(limiter.capacity, bucket.tokens + elapsed * limiter.refillPerSecond)
	bucket.at = now
	if bucket.tokens < 1 then
		return false
	end
	bucket.tokens -= 1
	return true
end

function RateLimiter.forget(limiter: Limiter, key: any)
	limiter.buckets[key] = nil
end

return table.freeze(RateLimiter)
