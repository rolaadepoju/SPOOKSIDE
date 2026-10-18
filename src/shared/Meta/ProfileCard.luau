--!strict
-- Profile identity views. `public` is what OTHER players may see (Hub inspect, scoreboards,
-- leaderboards); `self` adds what only the owner sees. Neither ever includes ledger keys,
-- entitlements, settings, MMR or anything that could leak another player's private state.

local Shared = script.Parent.Parent
local CosmeticCatalog = require(Shared.Catalog.CosmeticCatalog)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local CosmeticInventory = require(script.Parent.CosmeticInventory)
local FirstNight = require(script.Parent.FirstNight)
local MonsterMastery = require(script.Parent.MonsterMastery)

export type PublicCard = {
	level: number,
	title: string?,
	banner: string?,
	badges: { string },
	-- Founder identity tags other players may see (earned, never sold): "first_night".
	founder: { string },
	favoriteMonster: string?,
	rank: string,
	peakRank: string,
	rankedSeasonId: string?,
	mastery: { { monster: string, level: number } }, -- top three
	career: { matches: number, wins: number, top3: number, possessionHours: number },
	recent: {
		{
			mode: string,
			map: string,
			placement: number,
			monster: string,
			matchType: string,
			at: number,
		}
	},
}

local ProfileCard = {}

ProfileCard.RECENT = 5

function ProfileCard.public(
	profile: ProfileSchema.Profile,
	catalog: CosmeticCatalog.Catalog
): PublicCard
	local equipped = CosmeticInventory.equipped(profile, catalog)
	local badges = {}
	for index = 1, CosmeticCatalog.BADGE_SLOTS do
		local id = equipped["Badge:" .. index]
		if id then
			table.insert(badges, id)
		end
	end
	local founder = {}
	if FirstNight.earned(profile) then
		table.insert(founder, "first_night")
	end
	local favorite: string? = nil
	local most = 0
	for monster, stats in profile.CareerStats.PerMonster do
		if
			stats.Seconds > most
			or (stats.Seconds == most and favorite ~= nil and monster < favorite)
		then
			favorite, most = monster, stats.Seconds
		end
	end
	local mastery = {}
	for monster, track in profile.MonsterMastery do
		table.insert(mastery, { monster = monster, level = MonsterMastery.levelFor(track.XP) })
	end
	table.sort(mastery, function(a, b)
		if a.level ~= b.level then
			return a.level > b.level
		end
		return a.monster < b.monster
	end)
	while #mastery > 3 do
		table.remove(mastery)
	end
	local recent = {}
	for index = 1, math.min(ProfileCard.RECENT, #profile.MatchHistory) do
		local entry = profile.MatchHistory[index]
		table.insert(recent, {
			mode = entry.Mode,
			map = entry.Map,
			placement = entry.Placement,
			monster = entry.Monster,
			matchType = entry.MatchType,
			at = entry.At,
		})
	end
	local career = profile.CareerStats
	return {
		level = profile.Progression.Level,
		title = equipped.Title,
		banner = equipped.Banner,
		badges = badges,
		founder = founder,
		favoriteMonster = favorite,
		rank = profile.Ranked.Rank,
		peakRank = profile.Ranked.PeakRank,
		rankedSeasonId = profile.Ranked.SeasonId,
		mastery = mastery,
		career = {
			matches = career.Matches,
			wins = career.Wins,
			top3 = career.Top3,
			possessionHours = math.floor(career.PossessionSeconds / 36) / 100,
		},
		recent = recent,
	}
end

-- The owner's own card: the public card plus wallet, XP and Ranked placement progress (never the
-- raw rating or ledger data).
function ProfileCard.self(
	profile: ProfileSchema.Profile,
	catalog: CosmeticCatalog.Catalog
): { [string]: any }
	local card: { [string]: any } = ProfileCard.public(profile, catalog) :: any
	card.coins = profile.Wallet.Coins
	card.xp = profile.Progression.XP
	card.placementsPlayed = profile.Ranked.PlacementsPlayed
	card.owned = CosmeticInventory.owned(profile, catalog)
	return card
end

return table.freeze(ProfileCard)
