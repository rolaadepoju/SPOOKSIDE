--!strict
-- Per-player, per-bucket rate limiting for every client request on the server: platform intents
-- (RemoteGateway) and the runtime remotes (MatchService: loadout, settings). Named policies sit
-- on top of the one generic token bucket, Shared/Util/RateLimiter. A bucket holds `burst` tokens
-- and refills at `perMinute`; a request spends one token. Bursts of normal use fit inside
-- `burst`; scripted spam runs dry and is refused. Limits are config, not constants in handlers.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TokenBucket = require(ReplicatedStorage.Shared.Util.RateLimiter)

export type Policy = { burst: number, perMinute: number }

export type Limiter = {
	policies: { [string]: Policy },
	buckets: { [string]: TokenBucket.Limiter }, -- one token bucket per policy, keyed by userId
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
	customLobby = table.freeze({ burst = 8, perMinute = 40 }), -- the host's settings and START
	promo = table.freeze({ burst = 3, perMinute = 5 }),
	reward = table.freeze({ burst = 12, perMinute = 40 }),
	query = table.freeze({ burst = 15, perMinute = 90 }),
	-- Client UX reports (store visits/previews, pass views): telemetry only.
	ux = table.freeze({ burst = 10, perMinute = 40 }),
	report = table.freeze({ burst = 2, perMinute = 4 }),
	feedback = table.freeze({ burst = 2, perMinute = 4 }), -- FeedbackPolicy adds the 45 s cooldown
	-- Runtime remotes (Remotes.luau via MatchService)
	loadout = table.freeze({ burst = 5, perMinute = 60 }),
	settings = table.freeze({ burst = 3, perMinute = 30 }),
	-- The First Knock's pick and leave: generous for a real player, cheap to refuse when spammed.
	tutorial = table.freeze({ burst = 4, perMinute = 30 }),
	-- Launch store spends (buy, claim, equip, crate): generous for a real player, strict for spam.
	store = table.freeze({ burst = 6, perMinute = 30 }),
	-- Hub emotes: a few in a row, then paced (the handler adds a per-player cooldown on top).
	emote = table.freeze({ burst = 3, perMinute = 20 }),
} :: { [string]: Policy })

function RateLimiter.new(policies: { [string]: Policy }?): Limiter
	return { policies = policies or RateLimiter.DEFAULT_POLICIES, buckets = {} }
end

-- Spends a token. Returns false when the bucket is empty.
function RateLimiter.take(limiter: Limiter, userId: number, bucket: string, now: number): boolean
	local name = if limiter.policies[bucket] then bucket else "default"
	local policy = limiter.policies[name]
	assert(policy, "rate limiter has no default policy")
	local tokens = limiter.buckets[name]
	if not tokens then
		tokens = TokenBucket.new(policy.burst, policy.perMinute / 60)
		limiter.buckets[name] = tokens
	end
	return TokenBucket.allow(tokens, userId, now)
end

-- Drops a player's buckets when they leave the server.
function RateLimiter.forget(limiter: Limiter, userId: number)
	for _, tokens in limiter.buckets do
		TokenBucket.forget(tokens, userId)
	end
end

return table.freeze(RateLimiter)
