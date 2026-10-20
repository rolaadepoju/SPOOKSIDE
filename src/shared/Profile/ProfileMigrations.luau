--!strict
-- Profile versioning (docs/architecture/PLAYER_DATA_AND_PROGRESSION.md §4). On load the server
-- runs `load(raw)`: every migration from the stored version up, then `reconcile`, which fills any
-- field missing from the default without touching existing values. A profile from a NEWER schema
-- than this server knows is returned read-only, so a staged rollout can never downgrade data.
--
-- Migration n turns a version n-1 profile into version n. Migrations are pure and tested.

local RankedMath = require(script.Parent.Parent.Ranked.RankedMath)
local ProfileSchema = require(script.Parent.ProfileSchema)

type Raw = { [string]: any }

-- The version 6 ladder (Bronze I = lowest .. Diamond III, then Haunted and Crowned), frozen as
-- history: migration 6 wrote these names and migration 7 renames them, so neither follows later
-- changes to Ranked/RankedMath. Ascending; the first rung catches everything below.
local V6_RUNGS: { { name: string, floor: number } } = table.freeze({
	{ name = "Bronze I", floor = -math.huge },
	{ name = "Bronze II", floor = 750 },
	{ name = "Bronze III", floor = 800 },
	{ name = "Silver I", floor = 850 },
	{ name = "Silver II", floor = 900 },
	{ name = "Silver III", floor = 950 },
	{ name = "Gold I", floor = 1000 },
	{ name = "Gold II", floor = 1050 },
	{ name = "Gold III", floor = 1100 },
	{ name = "Platinum I", floor = 1150 },
	{ name = "Platinum II", floor = 1200 },
	{ name = "Platinum III", floor = 1250 },
	{ name = "Diamond I", floor = 1300 },
	{ name = "Diamond II", floor = 1350 },
	{ name = "Diamond III", floor = 1400 },
	{ name = "Haunted", floor = 1450 },
	{ name = "Crowned", floor = 1550 },
})

local V6_PLACEMENTS = 5

local function v6VisibleRank(rating: number, placementsPlayed: number): string
	if placementsPlayed < V6_PLACEMENTS then
		return "Unranked"
	end
	local name = V6_RUNGS[1].name
	for _, rung in V6_RUNGS do
		if rating >= rung.floor then
			name = rung.name
		end
	end
	return name
end

-- Version 7 ladder (canonical, 2026-10-18), lowest first, as history for the rename below: the
-- division numeral counts DOWN as a tier climbs (III is the entry division), Haunted became
-- Master and Crowned became Nightmare; Spookside Legend opens at 1700 (Nightmare's old top).
local V7_ORDER = table.freeze({
	"Bronze III",
	"Bronze II",
	"Bronze I",
	"Silver III",
	"Silver II",
	"Silver I",
	"Gold III",
	"Gold II",
	"Gold I",
	"Platinum III",
	"Platinum II",
	"Platinum I",
	"Diamond III",
	"Diamond II",
	"Diamond I",
	"Master",
	"Nightmare",
	"Spookside Legend",
})
local V7_LEGEND_FLOOR = 1700

-- v6 rank name -> v7 rank name. Rung n of the v6 ladder is rung n of the v7 ladder, except that
-- the v6 Crowned band ends at the Legend floor, which is a rating test, not a name.
local function v7RankFor(v6Name: unknown): string?
	for index, rung in V6_RUNGS do
		if rung.name == v6Name then
			return V7_ORDER[index]
		end
	end
	return nil
end

local ProfileMigrations = {}

-- Index n = migration from version n-1 to n. Version 1 is the first schema; the scaffold's
-- pre-schema shape `{ version, coins }` (src/shared/Types.luau before 2026-10-12) counts as 0.
local MIGRATIONS: { (Raw) -> Raw } = {
	[1] = function(old: Raw): Raw
		local profile: Raw = ProfileSchema.default() :: any
		local coins = old.coins
		if typeof(coins) == "number" and coins >= 0 then
			profile.Wallet.Coins = math.floor(coins)
		end
		return profile
	end,
	-- Version 2 adds Onboarding (the First Knock tutorial). Every profile that existed before the
	-- tutorial shipped is grandfathered: marked complete at tutorial and reward version 1 so
	-- existing players are never sent back through it. Nothing is paid: the tutorial reward is
	-- granted only by completing the tutorial (Onboarding.completeAndReward), never by migration.
	-- A genuinely new profile never runs this step (it is created at the current version).
	[2] = function(old: Raw): Raw
		old.Onboarding = {
			TutorialVersionCompleted = 1,
			TutorialRewardVersionClaimed = 1,
			FirstMonsterChoice = nil,
			CompletedAt = 0,
			Grandfathered = true,
		}
		return old
	end,
	-- Version 3 adds Roster: new players now own one starter and unlock the rest of the launch
	-- roster by level (Meta/MonsterRoster). Every profile from before that played all four, so it
	-- is grandfathered: it owns the four launch monsters (as they were on 2026-10-15; this list is
	-- history and never follows later catalog changes) and never loses access. Nothing else moves:
	-- no Coins, no XP, no other inventory. Only the step runs on stored profiles; a new profile is
	-- created at the current version with an empty roster.
	[3] = function(old: Raw): Raw
		local inventory = if typeof(old.Inventory) == "table" then old.Inventory else {}
		old.Inventory = inventory
		local monsters = if typeof(inventory.Monsters) == "table" then inventory.Monsters else {}
		inventory.Monsters = monsters
		local unlocked = {}
		for _, monster in { "werewolf", "witch", "ghost", "skeleton" } do
			monsters[monster] = true
			unlocked[monster] = "legacy"
		end
		old.Roster = { Unlocked = unlocked, Grandfathered = true }
		return old
	end,
	-- Version 4 adds Store (launch store: per-monster equipped cosmetics, Mastery claims, receipts,
	-- crate history). Purely additive: ownership of the original four, Coins and every other field
	-- are untouched. An existing partial Store is kept and only its missing parts are filled.
	[4] = function(old: Raw): Raw
		local store = if typeof(old.Store) == "table" then old.Store else {}
		for key, value in ProfileSchema.newStore() :: any do
			if store[key] == nil then
				store[key] = value
			end
		end
		old.Store = store
		return old
	end,
	-- Version 5 adds FirstOfDay (Meta/FirstOfDay: the first Keep / first top finish of the UTC
	-- day). Purely additive and self-contained: day 0 with nothing earned, so the next official
	-- match decides today's bonuses as usual. Nothing is paid by the migration, and an existing
	-- partial record keeps its values. (Retention lane: renumber on merge if another lane also
	-- adds a step; the step itself does not depend on its index.)
	[5] = function(old: Raw): Raw
		local record = if typeof(old.FirstOfDay) == "table" then old.FirstOfDay else {}
		for key, value in ProfileSchema.newFirstOfDay() :: any do
			if record[key] == nil then
				record[key] = value
			end
		end
		old.FirstOfDay = record
		return old
	end,
	-- Version 6 replaces the RP / Night Fare Ranked model with the rating ladder (RANKED_SYSTEM.md).
	-- The hidden MMR becomes THE rating and is kept as is. RP is removed. The rank is re-derived
	-- from the rating on the new ladder (Unranked until 5 placements; the old PlacementsPlayed
	-- counted every Ranked match, so it carries over, capped at 5). The old ladder's names do not
	-- map onto the new one, so the peak restarts at the re-derived rank. This season's counters
	-- start from the lifetime RankedStats (no Ranked season ever ran before v6). History records
	-- keep their season and peak (display only) and take the current rating as their final one.
	-- Match history's RPDelta is renamed RatingDelta (old RP deltas are dropped: not ratings).
	[6] = function(old: Raw): Raw
		local ranked = if typeof(old.Ranked) == "table" then old.Ranked else {}
		local mmr = if typeof(ranked.MMR) == "number" and ranked.MMR == ranked.MMR
			then math.floor(ranked.MMR)
			else 1000
		local played = if typeof(ranked.PlacementsPlayed) == "number"
			then math.clamp(math.floor(ranked.PlacementsPlayed), 0, RankedMath.CONFIG.PLACEMENTS)
			else 0
		local stats = if typeof(old.RankedStats) == "table" then old.RankedStats else {}
		local function count(value: any): number
			return if typeof(value) == "number" and value >= 0 then math.floor(value) else 0
		end
		local history = {}
		for _, record in (if typeof(ranked.History) == "table" then ranked.History else {}) do
			if typeof(record) == "table" and typeof(record.SeasonId) == "string" then
				table.insert(history, {
					SeasonId = record.SeasonId,
					PeakRank = if typeof(record.PeakRank) == "string"
						then record.PeakRank
						else RankedMath.CONFIG.UNRANKED,
					FinalRating = mmr,
				})
			end
		end
		local rank = v6VisibleRank(mmr, played) -- version 6 names; migration 7 renames them
		old.Ranked = {
			SeasonId = if typeof(ranked.SeasonId) == "string" then ranked.SeasonId else nil,
			MMR = mmr,
			Rank = rank,
			PlacementsPlayed = played,
			Matches = count(stats.Matches),
			Wins = count(stats.Wins),
			TopFinishes = count(stats.Top3),
			PeakRank = rank,
			History = history,
		}
		if typeof(old.MatchHistory) == "table" then
			for _, entry in old.MatchHistory do
				if typeof(entry) == "table" then
					entry.RPDelta = nil
				end
			end
		end
		return old
	end,
	-- Version 7 moves the visible ladder to the canonical one (Bronze III .. Diamond I, Master,
	-- Nightmare, Spookside Legend). The rating (MMR), placements and every counter are untouched;
	-- only the stored rank NAMES change, because "Gold I" used to be the entry division of Gold and
	-- now is its top one. Ranked.Rank, Ranked.PeakRank and each History record's PeakRank are
	-- renamed rung for rung (v6 Haunted -> Master, Crowned -> Nightmare), and a Crowned rating that
	-- already sits at the new Spookside Legend floor is shown as Legend. The peak is never below the
	-- rank. An unrecognised current rank or peak becomes Unranked and an unrecognised history name is
	-- left alone (display only; the next rated match re-derives the rank from the rating). Nothing is paid and no rating moves.
	[7] = function(old: Raw): Raw
		local ranked = old.Ranked
		if typeof(ranked) ~= "table" then
			return old
		end
		local mmr = if typeof(ranked.MMR) == "number" and ranked.MMR == ranked.MMR
			then ranked.MMR
			else 0
		local function order(name: string): number
			return table.find(V7_ORDER, name) or 0
		end
		local rank = v7RankFor(ranked.Rank) or "Unranked"
		if rank == "Nightmare" and mmr >= V7_LEGEND_FLOOR then
			rank = "Spookside Legend"
		end
		local peak = v7RankFor(ranked.PeakRank) or "Unranked"
		if order(rank) > order(peak) then
			peak = rank
		end
		ranked.Rank = rank
		ranked.PeakRank = peak
		if typeof(ranked.History) == "table" then
			for _, record in ranked.History do
				if typeof(record) == "table" then
					-- A name that is not a v6 rung (a pre-v6 record) stays as it was: display only.
					record.PeakRank = v7RankFor(record.PeakRank) or record.PeakRank
				end
			end
		end
		return old
	end,
	-- Version 8 adds Onboarding.HubPointerVersionSeen (Onboarding/HubPointer: the short Hub
	-- pointer sequence shown once on the first Hub visit after graduating). Every profile that has
	-- already graduated is marked as having seen the current revision (1), so nobody who is
	-- already at home in the Hub is walked through it. A profile that has not graduated yet
	-- (including Level 5+ with the graduation still pending) starts at 0 and sees it once, right
	-- after the graduation welcome. Nothing is paid and nothing else moves.
	[8] = function(old: Raw): Raw
		local onboarding = if typeof(old.Onboarding) == "table" then old.Onboarding else {}
		old.Onboarding = onboarding
		if onboarding.HubPointerVersionSeen == nil then
			local beginner = old.Beginner
			local graduated = typeof(beginner) == "table" and beginner.Graduated == true
			onboarding.HubPointerVersionSeen = if graduated then 1 else 0
		end
		return old
	end,
}

local function deepCopy(value: any): any
	if typeof(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, item in value do
		copy[key] = deepCopy(item)
	end
	return copy
end

local function versionOf(raw: Raw): number
	local version = raw.Version or raw.version
	return if typeof(version) == "number" then math.floor(version) else 0
end

-- Fills fields missing from `target` with copies of `template` values. Existing values win, and
-- keys only present in `target` (catalog-keyed maps) are kept.
function ProfileMigrations.reconcile(target: Raw, template: Raw): Raw
	for key, value in template do
		local current = target[key]
		if current == nil then
			target[key] = deepCopy(value)
		elseif typeof(current) == "table" and typeof(value) == "table" then
			ProfileMigrations.reconcile(current, value)
		end
	end
	return target
end

-- Fields whose stored type disagrees with the default's (a table where a number belongs, a string
-- domain...). Reconcile never overwrites existing values, so a damaged field would survive load
-- and break every reader; the persistence layer refuses such a profile instead of "repairing" it
-- by overwriting real data. Catalog-keyed maps are empty in the default, so they are not checked.
function ProfileMigrations.shapeProblems(profile: Raw): { string }
	local problems = {}
	local function walk(target: Raw, template: Raw, path: string)
		for key, expected in template do
			local actual = target[key]
			if actual ~= nil and typeof(actual) ~= typeof(expected) then
				table.insert(
					problems,
					string.format(
						"%s%s: %s, expected %s",
						path,
						key,
						typeof(actual),
						typeof(expected)
					)
				)
			elseif typeof(actual) == "table" then
				walk(actual, expected, path .. key .. ".")
			end
		end
	end
	walk(profile, ProfileSchema.default() :: any, "")
	return problems
end

export type LoadResult = {
	profile: ProfileSchema.Profile,
	readOnly: boolean, -- true when the stored version is newer than this server knows
	migratedFrom: number,
}

function ProfileMigrations.load(raw: unknown): LoadResult
	if typeof(raw) ~= "table" then
		return { profile = ProfileSchema.default(), readOnly = false, migratedFrom = -1 }
	end
	local data: Raw = deepCopy(raw)
	local from = versionOf(data)
	if from > ProfileSchema.VERSION then
		return { profile = data :: any, readOnly = true, migratedFrom = from }
	end
	for version = from + 1, ProfileSchema.VERSION do
		local migrate = MIGRATIONS[version]
		assert(migrate, "missing profile migration to version " .. version)
		data = migrate(data)
		data.Version = version
	end
	ProfileMigrations.reconcile(data, ProfileSchema.default() :: any)
	return { profile = data :: any, readOnly = false, migratedFrom = from }
end

ProfileMigrations.COUNT = #MIGRATIONS

return table.freeze(ProfileMigrations)
