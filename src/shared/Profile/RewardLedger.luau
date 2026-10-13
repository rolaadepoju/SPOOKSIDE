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
	| "dailyReward"
	| "playtime"
	| "challenge"
	| "mastery"
	| "unlock"
	| "milestone"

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
	dailyReward = true,
	playtime = true,
	challenge = true,
	mastery = true,
	unlock = true,
	milestone = true,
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

return table.freeze(RewardLedger)
