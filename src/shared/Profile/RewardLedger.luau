--!strict
-- Idempotent reward grants with provenance (docs/architecture/PLAYER_DATA_AND_PROGRESSION.md §5).
-- Every grant has a unique key for the real-world event that earned it (`match:<MatchId>:<UserId>`,
-- `group:rolaworks:join`, `premium:2026-10`, `code:<CODE>` …). Granting the same key twice is a
-- no-op, so retries after a failed save or a duplicated teleport can never double-pay.
-- Server-only in practice; pure so it is tested headless.

local ProfileSchema = require(script.Parent.ProfileSchema)

export type Source =
	"match"
	| "group"
	| "premium"
	| "code"
	| "creator"
	| "event"
	| "anniversary"
	| "rankedSeason"
	| "battlePass"
	| "purchase"
	| "gamepass"
	| "dailyReward"
	| "playtime"
	| "challenge"
	| "mastery"
	| "unlock"
	| "milestone"
	| "shop"
	| "tutorial"

export type Rewards = {
	xp: number?,
	coins: number?,
	attacks: { string }?,
	skins: { string }?,
	cosmetics: { string }?,
}

local SOURCES: { [string]: boolean } = {
	match = true,
	group = true,
	premium = true,
	code = true,
	creator = true,
	event = true,
	anniversary = true,
	rankedSeason = true,
	battlePass = true,
	purchase = true,
	gamepass = true, -- identity marks of an owned Game Pass (Platform/GamePassService)
	dailyReward = true,
	playtime = true,
	challenge = true,
	mastery = true,
	unlock = true,
	milestone = true,
	shop = true, -- cosmetics bought with Coins (Meta/CoinSpend)
	tutorial = true, -- the one-time First Knock welcome reward (Onboarding/Onboarding)
}

local RewardLedger = {}

local NONE: { string } = table.freeze({})

function RewardLedger.has(profile: ProfileSchema.Profile, key: string): boolean
	return profile.Entitlements[key] ~= nil
end

local function summarize(rewards: Rewards): string
	local parts = {}
	if rewards.xp then
		table.insert(parts, "xp=" .. rewards.xp)
	end
	if rewards.coins then
		table.insert(parts, "coins=" .. rewards.coins)
	end
	for _, field in { "attacks", "skins", "cosmetics" } do
		local list = (rewards :: any)[field]
		if list and #list > 0 then
			table.insert(parts, field .. "=" .. table.concat(list, "+"))
		end
	end
	return table.concat(parts, " ")
end

-- Applies `rewards` once per key. Returns true if granted now, false if the key was already
-- granted. XP is added to LifetimeXP and XP; levelling is the progression module's job.
function RewardLedger.grant(
	profile: ProfileSchema.Profile,
	key: string,
	source: Source,
	rewards: Rewards,
	now: number
): boolean
	assert(#key > 0 and #key <= 128, "grant key must be 1-128 characters")
	assert(SOURCES[source], "unknown reward source " .. tostring(source))
	if profile.Entitlements[key] then
		return false
	end
	local xp = rewards.xp or 0
	local coins = rewards.coins or 0
	assert(xp >= 0 and coins >= 0, "rewards are never negative")
	profile.Progression.XP += xp
	profile.Progression.LifetimeXP += xp
	profile.Wallet.Coins += coins
	for _, id in rewards.attacks or NONE do
		profile.Inventory.Attacks[id] = true
	end
	for _, id in rewards.skins or NONE do
		profile.Inventory.Skins[id] = true
	end
	for _, id in rewards.cosmetics or NONE do
		profile.Inventory.Cosmetics[id] = true
	end
	profile.Entitlements[key] = { Source = source, At = now, Summary = summarize(rewards) }
	return true
end

function RewardLedger.matchKey(matchId: string, userId: number): string
	return string.format("match:%s:%d", matchId, userId)
end

-- Match-scoped keys (`match:<MatchId>:…`, `ranked:<MatchId>:rp`) exist only to stop a duplicate
-- settlement, so they would otherwise grow the profile by ~5 entries per match forever. Keeps the
-- newest `keep` of them (by grant time, key as tie-break) and removes the rest. Every other key
-- (purchases, codes, group, Premium, Battle Pass, Mastery, unlocks, milestones, daily, playtime,
-- challenges) is permanent provenance and is never compacted. Returns how many were removed.
function RewardLedger.compactMatchKeys(profile: ProfileSchema.Profile, keep: number): number
	local scoped = {}
	for key, entry in profile.Entitlements do
		local prefix = string.sub(key, 1, 6)
		local isMatch = prefix == "match:"
			or (
				prefix == "ranked"
				and string.sub(key, 1, 7) == "ranked:"
				and string.sub(key, -3) == ":rp"
			)
		if isMatch then
			table.insert(scoped, { key = key, at = tonumber(entry.At) or 0 })
		end
	end
	local excess = #scoped - math.max(0, keep)
	if excess <= 0 then
		return 0
	end
	table.sort(scoped, function(a, b)
		if a.at ~= b.at then
			return a.at < b.at
		end
		return a.key < b.key
	end)
	for i = 1, excess do
		profile.Entitlements[scoped[i].key] = nil
	end
	return excess
end

return table.freeze(RewardLedger)
