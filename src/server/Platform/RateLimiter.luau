--!strict
-- Per-player, per-bucket token-bucket rate limiting for client intents. A bucket holds
-- `burst` tokens and refills at `perMinute`; a request spends one token. Bursts of normal use
-- (tapping claim on several rewards, browsing a leaderboard) fit inside `burst`; scripted spam
-- runs dry and gets RATE_LIMITED. Limits are config, not constants in handlers.

export type Policy = { burst: number, perMinute: number }

export type Limiter = {
	policies: { [string]: Policy },
	buckets: { [string]: { tokens: number, at: number } },
}

local RateLimiter = {}

-- TUNABLE defaults per bucket. Guessing endpoints (promo and Custom codes) are strict; normal
-- menu actions are generous.
RateLimiter.DEFAULT_POLICIES = table.freeze({
	default = table.freeze({ burst = 10, perMinute = 60 }),
	party = table.freeze({ burst = 8, perMinute = 30 }),
	partyInvite = table.freeze({ burst = 5, perMinute = 12 }),
	queue = table.freeze({ burst = 6, perMinute = 20 }),
	customCreate = table.freeze({ burst = 2, perMinute = 4 }),
	customJoin = table.freeze({ burst = 5, perMinute = 10 }),
	promo = table.freeze({ burst = 3, perMinute = 5 }),
	reward = table.freeze({ burst = 12, perMinute = 40 }),
	query = table.freeze({ burst = 15, perMinute = 90 }),
	report = table.freeze({ burst = 2, perMinute = 4 }),
} :: { [string]: Policy })

function RateLimiter.new(policies: { [string]: Policy }?): Limiter
	return { policies = policies or RateLimiter.DEFAULT_POLICIES, buckets = {} }
end

-- Spends a token. Returns false when the bucket is empty.
function RateLimiter.take(limiter: Limiter, userId: number, bucket: string, now: number): boolean
	local policy = limiter.policies[bucket] or limiter.policies.default
	assert(policy, "rate limiter has no default policy")
	local key = userId .. "|" .. bucket
	local state = limiter.buckets[key]
	if not state then
		state = { tokens = policy.burst, at = now }
		limiter.buckets[key] = state
	end
	local elapsed = math.max(0, now - state.at)
	state.tokens = math.min(policy.burst, state.tokens + elapsed * policy.perMinute / 60)
	state.at = now
	if state.tokens < 1 then
		return false
	end
	state.tokens -= 1
	return true
end

-- Drops a player's buckets when they leave the server.
function RateLimiter.forget(limiter: Limiter, userId: number)
	local prefix = userId .. "|"
	for key in limiter.buckets do
		if string.sub(key, 1, #prefix) == prefix then
			limiter.buckets[key] = nil
		end
	end
end

return table.freeze(RateLimiter)
