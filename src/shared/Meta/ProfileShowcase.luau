--!strict
-- The profile SHOWCASE: a short shelf on the profile card where a player shows favourites. Three
-- slots for everyone, six with Showcase+ (Entitlements/GamePassEntitlements). Pure and
-- server-authoritative: the server validates every entry against the profile it loaded, never a
-- client claim. Looks only: a showcase changes no number, no unlock and no match.
--
-- Entries (stored in Store.Showcase, in order):
--   "c:<cosmetic id>"   a favourite cosmetic or badge the player OWNS (any catalog kind)
--   "m:<monster id>"    a monster the player has MASTERED (all ten candles lit)

local Shared = script.Parent.Parent
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local LaunchStore = require(script.Parent.LaunchStore)
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)
local MonsterMastery = require(script.Parent.MonsterMastery)
local ProfileSchema = require(Shared.Profile.ProfileSchema)

type Profile = ProfileSchema.Profile

-- Stable reasons (Platform/ErrorCodes maps them, domain "showcase").
--   INVALID       a malformed list or entry
--   TOO_MANY      more entries than the player's slots (needs Showcase+ beyond three)
--   DUPLICATE     the same entry twice
--   NOT_OWNED     a cosmetic the player does not own
--   NOT_MASTERED  a monster that is not mastered yet
--   UNKNOWN       an id the catalog does not know
export type Reason = "INVALID" | "TOO_MANY" | "DUPLICATE" | "NOT_OWNED" | "NOT_MASTERED" | "UNKNOWN"

export type Result = { ok: boolean, reason: Reason?, count: number? }

export type Entry = {
	kind: "cosmetic" | "monster",
	id: string,
	name: string,
	cosmeticKind: string?, -- the cosmetic's kind (badge, title, skin...), nil for a monster
	style: string?, -- the Paper & Ink recipe key for an identity cosmetic
}

local ProfileShowcase = {}

-- The most entries any player can ever show (Showcase+).
ProfileShowcase.MAX = 6

local function fail(reason: Reason): Result
	return { ok = false, reason = reason }
end

-- Splits "c:id" / "m:id"; nil when malformed.
function ProfileShowcase.parse(entry: any): (string?, string?)
	if typeof(entry) ~= "string" or #entry > 70 then
		return nil, nil
	end
	local tag, id = string.match(entry, "^([cm]):([%w_]+)$")
	return tag, id
end

function ProfileShowcase.mastered(profile: Profile, monsterId: string): boolean
	return LaunchStore.candlesLit(profile, monsterId) >= MonsterMastery.CANDLES
end

-- Replaces the showcase with `entries` (in order) after validating every one. `limit` is the
-- player's slot count. Atomic: on any problem nothing changes.
function ProfileShowcase.set(
	profile: Profile,
	catalog: LaunchCatalog.Catalog,
	entries: any,
	limit: number
): Result
	if typeof(entries) ~= "table" then
		return fail("INVALID")
	end
	local count = #entries
	for key in entries do
		if typeof(key) ~= "number" or key < 1 or key > count or math.floor(key) ~= key then
			return fail("INVALID") -- a hole or a non-list key
		end
	end
	if count > ProfileShowcase.MAX then
		return fail("INVALID")
	end
	if count > limit then
		return fail("TOO_MANY")
	end
	local seen: { [string]: boolean } = {}
	for _, entry in entries do
		local tag, id = ProfileShowcase.parse(entry)
		if tag == nil or id == nil then
			return fail("INVALID")
		end
		if seen[entry] then
			return fail("DUPLICATE")
		end
		seen[entry] = true
		if tag == "c" then
			if catalog.byId[id] == nil then
				return fail("UNKNOWN")
			end
			if not LaunchStore.ownsItem(profile, id) then
				return fail("NOT_OWNED")
			end
		else
			if catalog.monsterById[id] == nil then
				return fail("UNKNOWN")
			end
			if
				not LaunchStore.ownsMonster(profile, id)
				or not ProfileShowcase.mastered(profile, id)
			then
				return fail("NOT_MASTERED")
			end
		end
	end
	local list: { string } = {}
	for _, entry in entries do
		table.insert(list, entry)
	end
	profile.Store.Showcase = list
	return { ok = true, count = #list }
end

-- What to draw: the saved entries that still hold (owned / mastered), in order, at most `limit`
-- (never more than MAX). A stale entry is skipped, not shown.
function ProfileShowcase.entries(
	profile: Profile,
	catalog: LaunchCatalog.Catalog?,
	limit: number?
): { Entry }
	local book = catalog or LaunchCatalog.DEFAULT
	local out: { Entry } = {}
	local cap = math.min(limit or ProfileShowcase.MAX, ProfileShowcase.MAX)
	for _, raw in profile.Store.Showcase do
		if #out >= cap then
			break
		end
		local tag, id = ProfileShowcase.parse(raw)
		if tag == "c" and id then
			local item = book.byId[id]
			if item and LaunchStore.ownsItem(profile, id) then
				local ref = item.previewRef
				table.insert(out, {
					kind = "cosmetic",
					id = id,
					name = item.displayName,
					cosmeticKind = item.kind :: string,
					style = if ref then string.match(ref, "^style:([%w_]+)$") else nil,
				})
			end
		elseif tag == "m" and id then
			if
				book.monsterById[id]
				and LaunchStore.ownsMonster(profile, id)
				and ProfileShowcase.mastered(profile, id)
			then
				local def = MonsterCatalog.get(id)
				table.insert(
					out,
					{ kind = "monster", id = id, name = if def then def.displayName else id }
				)
			end
		end
	end
	return out
end

return table.freeze(ProfileShowcase)
