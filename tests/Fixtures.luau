--!strict
-- Shared builders for match-result specs.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LaunchCatalog = require(ReplicatedStorage.Shared.Catalog.LaunchCatalog)
local MatchResult = require(ReplicatedStorage.Shared.Match.MatchResult)

local Fixtures = {}

-- A returning player's profile: The First Knock is done (Onboarding version 1), so routing goes
-- by level exactly as before the tutorial existed. Returns the same profile.
function Fixtures.onboarded<T>(profile: T): T
	local onboarding = (profile :: any).Onboarding
	onboarding.TutorialVersionCompleted = 1
	onboarding.TutorialRewardVersionClaimed = 1
	return profile
end

function Fixtures.entry(userId: number, overrides: { [string]: any }?): MatchResult.Entry
	local entry: { [string]: any } = {
		userId = userId,
		placement = 0,
		score = 0,
		team = 0,
		monster = "werewolf",
		attack = "pounce",
		playedSeconds = 240,
		possession = 0,
		longestPossession = 0,
		grabs = 0,
		steals = 0,
		recoveries = 0,
		forcedDrops = 0,
		chargedThrows = 0,
		bursts = 0,
		modeStats = {},
		participation = "active",
		participated = true,
		finished = true,
	}
	for key, value in overrides or {} do
		entry[key] = value
	end
	return entry :: any
end

function Fixtures.result(
	matchType: string,
	entries: { MatchResult.Entry },
	overrides: { [string]: any }?
): MatchResult.Result
	local result: { [string]: any } = {
		matchId = "m-test-0001",
		matchType = matchType,
		beginner = false,
		mode = "keep_the_pumpkin",
		map = "crooked_suburb",
		seasonId = if matchType == "Ranked" then "S1" else nil,
		startedAt = 100,
		endedAt = 340,
		completion = "scoreTarget",
		entries = MatchResult.place(entries),
	}
	for key, value in overrides or {} do
		result[key] = value
	end
	return result :: any
end

-- The launch catalog as the shop specs were written against it: only the Vampire's two skins and
-- its emote are finished art (every other monster's Coin finish and premium skin back to PLANNED). The shelf,
-- featured and navigation behaviour those specs prove does not depend on how many monsters have
-- real skins; tests/LaunchCatalog.spec and ShopSkinsInventory.spec cover the real inventory.
function Fixtures.vampireOnlyDefinition(): LaunchCatalog.Definition
	local def = LaunchCatalog.seed()
	for _, item in def.items do
		local real = string.match(item.id, "^(%a+)_skin_alt$")
			or string.match(item.id, "^(%a+)_skin_premium$")
		if real and real ~= "vampire" then
			item.art = "PLANNED"
			item.previewRef = nil
		end
		-- the personality emotes too (their clips were uploaded 2026-10-20): placeholders again
		local emote = string.match(item.id, "^(%a+)_emote_coin$")
		if emote and emote ~= "vampire" then
			item.art = "PLANNED"
			item.displayName = string.upper(string.sub(emote, 1, 1))
				.. string.sub(emote, 2)
				.. " Emote"
		end
	end
	return def
end

-- The launch catalog with one item's art taken back to PLANNED (the "unfinished row" behaviour of
-- the pass specs, now that every Midnight Mail reward is uploaded).
function Fixtures.withUnfinished(itemId: string): LaunchCatalog.Catalog
	local def = LaunchCatalog.seed()
	for _, item in def.items do
		if item.id == itemId then
			item.art = "PLANNED"
			item.previewRef = nil
		end
	end
	return LaunchCatalog.new(def)
end

local vampireOnly: LaunchCatalog.Catalog? = nil
function Fixtures.vampireOnlySkins(): LaunchCatalog.Catalog
	if vampireOnly then
		return vampireOnly
	end
	local built = LaunchCatalog.new(Fixtures.vampireOnlyDefinition())
	vampireOnly = built
	return built
end

return Fixtures
