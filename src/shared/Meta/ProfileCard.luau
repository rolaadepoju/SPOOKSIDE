--!strict
-- Profile identity views. `public` is what OTHER players may see (Hub inspect, scoreboards,
-- leaderboards); `self` adds what only the owner sees. Neither ever includes ledger keys,
-- entitlements, settings, MMR or anything that could leak another player's private state.

local Shared = script.Parent.Parent
local CosmeticCatalog = require(Shared.Catalog.CosmeticCatalog)
local CosmeticReadiness = require(Shared.Catalog.CosmeticReadiness)
local IdentityStyles = require(Shared.Catalog.IdentityStyles)
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local CosmeticInventory = require(script.Parent.CosmeticInventory)
local FirstNight = require(script.Parent.FirstNight)
local MonsterMastery = require(script.Parent.MonsterMastery)
local ProfileShowcase = require(script.Parent.ProfileShowcase)

-- One equipped identity cosmetic as other players may see it: the catalog id, the text to show
-- and the Paper & Ink recipe key (Catalog/IdentityStyles; nil for a plain title).
export type Identity = { id: string, name: string, style: string? }

export type PublicCard = {
	level: number,
	title: string?,
	banner: string?,
	badges: { string },
	-- The canonical launch identity (Store.ProfileEquipped through LaunchCatalog). The legacy
	-- fields above stay for older readers; new screens read these.
	identity: {
		title: Identity?,
		nameplate: Identity?,
		banner: Identity?,
		badge: Identity?,
		inkwork: Identity?, -- the Mastery Inkwork worn on the equipped monster's portrait
	},
	-- Founder identity tags other players may see (earned, never sold): "first_night".
	founder: { string },
	-- Night Patron (Game Pass, Catalog/GamePassCatalog): the small Patron mark on the card. True
	-- when the profile holds the pass's Patron seal (granted while the pass is owned). Status only.
	patron: boolean,
	-- The profile showcase (Meta/ProfileShowcase): favourite cosmetics and mastered monsters.
	showcase: { ProfileShowcase.Entry },
	favoriteMonster: string?,
	rank: string,
	peakRank: string,
	rankedSeasonId: string?,
	-- Finished Ranked seasons, newest first (at most RANKED_HISTORY): the season and its peak rank
	-- only, never a rating.
	rankedHistory: { { seasonId: string, peakRank: string } },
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
ProfileCard.RANKED_HISTORY = 3 -- finished seasons a card shows

-- The canonical equipped identity: Store.ProfileEquipped slots that hold an item the profile
-- still owns (a stale or unknown id shows nothing rather than something it does not own).
function ProfileCard.identity(
	profile: ProfileSchema.Profile,
	catalog: LaunchCatalog.Catalog?
): {
	title: Identity?,
	nameplate: Identity?,
	banner: Identity?,
	badge: Identity?,
	inkwork: Identity?,
}
	local items = (catalog or LaunchCatalog.DEFAULT).byId
	local slots = profile.Store.ProfileEquipped :: { [string]: string? }
	local out: { [string]: Identity } = {}
	for _, slot in LaunchCatalog.PROFILE_SLOTS do
		local id = slots[slot]
		local item = if id then items[id] else nil
		if item and item.kind == slot and profile.Inventory.Cosmetics[item.id] == true then
			local ref = item.previewRef
			out[slot] = {
				id = item.id,
				name = item.displayName,
				style = if ref then string.match(ref, "^style:([%w_]+)$") else nil,
			}
		end
	end
	-- The Mastery Inkwork (candle 4) is per monster: only the one worn on the monster the profile
	-- plays is shown, and only while it is that monster's own, owned and finished.
	local monsterId = profile.Loadout.Monster
	local worn = if typeof(monsterId) == "string" then profile.Store.Equipped[monsterId] else nil
	local inkId = if worn then (worn :: any).inkwork else nil
	local ink = if typeof(inkId) == "string" then items[inkId] else nil
	if
		ink
		and ink.kind == "inkwork"
		and ink.monsterId == monsterId
		and profile.Inventory.Cosmetics[ink.id] == true
		and CosmeticReadiness.isFinished(ink)
	then
		out.inkwork = {
			id = ink.id,
			name = ink.displayName,
			style = IdentityStyles.keyOf(ink.previewRef),
		}
	end
	return {
		title = out.title,
		nameplate = out.nameplate,
		banner = out.banner,
		badge = out.badge,
		inkwork = out.inkwork,
	}
end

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
	local identity = ProfileCard.identity(profile, nil)
	local rankedHistory = {}
	for index = 1, math.min(#profile.Ranked.History, ProfileCard.RANKED_HISTORY) do
		local season = profile.Ranked.History[index]
		table.insert(rankedHistory, { seasonId = season.SeasonId, peakRank = season.PeakRank })
	end
	return {
		level = profile.Progression.Level,
		title = if identity.title then identity.title.name else equipped.Title,
		banner = if identity.banner then identity.banner.id else equipped.Banner,
		badges = badges,
		identity = identity,
		founder = founder,
		patron = profile.Inventory.Cosmetics["badge_night_patron"] == true,
		showcase = ProfileShowcase.entries(profile, nil, ProfileShowcase.MAX),
		favoriteMonster = favorite,
		rank = profile.Ranked.Rank,
		peakRank = profile.Ranked.PeakRank,
		rankedSeasonId = profile.Ranked.SeasonId,
		rankedHistory = rankedHistory,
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
