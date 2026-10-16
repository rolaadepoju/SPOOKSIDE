--!strict
-- Cosmetic content registry (titles, banners, emotes, victory poses, podium effects, pumpkin
-- skins, attack VFX, profile badges). Monster skins stay in SkinCatalog. Cosmetics are visual
-- only: nothing here can change gameplay, and no category carries a stat.
--
-- Content is DATA: the default list is empty until real cosmetics are designed (Figma/Blender
-- source of truth); specs and the dev place build catalogs with `CosmeticCatalog.new`. Ids are
-- saved in player data, so an id is never renamed or reused.

export type Category =
	"Title"
	| "Banner"
	| "Emote"
	| "VictoryPose"
	| "PodiumEffect"
	| "PumpkinSkin"
	| "AttackVFX"
	| "ProfileBadge"

export type Source =
	"default"
	| "shop"
	| "battlePass"
	| "premium"
	| "group"
	| "promo"
	| "mastery"
	| "milestone"
	| "challenge"
	| "event"
	| "rankedSeason"

export type CosmeticDef = {
	id: string,
	category: Category,
	displayName: string,
	status: "live" | "planned" | "retired", -- retired: still owned and equippable, no longer granted
	sources: { Source },
	starter: boolean?, -- owned by everyone
	monster: string?, -- restricts to one monster (e.g. a monster-specific emote)
	attack: string?, -- AttackVFX: the attack it reskins
	featureFlag: string?,
}

export type Catalog = {
	byId: { [string]: CosmeticDef },
	list: { CosmeticDef },
}

local CATEGORIES: { [string]: boolean } = {
	Title = true,
	Banner = true,
	Emote = true,
	VictoryPose = true,
	PodiumEffect = true,
	PumpkinSkin = true,
	AttackVFX = true,
	ProfileBadge = true,
}

local CosmeticCatalog = {}

-- Equip slots. Emotes and badges have several numbered slots; attack VFX one per attack.
CosmeticCatalog.EMOTE_SLOTS = 4
CosmeticCatalog.BADGE_SLOTS = 3

function CosmeticCatalog.validate(defs: { CosmeticDef }): { string }
	local problems = {}
	local seen: { [string]: boolean } = {}
	for _, def in defs do
		if seen[def.id] or not string.match(def.id, "^[%w_]+$") or #def.id > 64 then
			table.insert(problems, "bad or duplicate id " .. tostring(def.id))
		end
		seen[def.id] = true
		if not CATEGORIES[def.category] then
			table.insert(problems, def.id .. ": unknown category")
		end
		if def.category == "AttackVFX" and not def.attack then
			table.insert(problems, def.id .. ": AttackVFX needs an attack")
		end
		-- Mastery rewards are earned only: never bought (shop, Premium) with Coins or Robux.
		if
			table.find(def.sources, "mastery")
			and (table.find(def.sources, "shop") or table.find(def.sources, "premium"))
		then
			table.insert(problems, def.id .. ": a Mastery reward cannot be bought")
		end
		if #def.sources == 0 and not def.starter then
			table.insert(problems, def.id .. ": no way to obtain it")
		end
	end
	return problems
end

function CosmeticCatalog.new(defs: { CosmeticDef }): Catalog
	local problems = CosmeticCatalog.validate(defs)
	assert(#problems == 0, "invalid cosmetic catalog: " .. table.concat(problems, "; "))
	local byId: { [string]: CosmeticDef } = {}
	for _, def in defs do
		byId[def.id] = table.freeze(def)
	end
	return table.freeze({ byId = table.freeze(byId), list = table.freeze(table.clone(defs)) })
end

CosmeticCatalog.DEFAULT = CosmeticCatalog.new({})

function CosmeticCatalog.get(catalog: Catalog, id: string): CosmeticDef?
	return catalog.byId[id]
end

-- Which slot a cosmetic goes in, given an index for multi-slot categories.
function CosmeticCatalog.slotFor(def: CosmeticDef, index: number?): string?
	if def.category == "Emote" then
		local i = index or 1
		return if i >= 1 and i <= CosmeticCatalog.EMOTE_SLOTS then "Emote:" .. i else nil
	elseif def.category == "ProfileBadge" then
		local i = index or 1
		return if i >= 1 and i <= CosmeticCatalog.BADGE_SLOTS then "Badge:" .. i else nil
	elseif def.category == "AttackVFX" then
		return "AttackVFX:" .. tostring(def.attack)
	end
	return def.category
end

-- The category a slot accepts (nil for an unknown slot).
function CosmeticCatalog.slotCategory(slot: string): Category?
	local base, index = string.match(slot, "^(%a+):?(.*)$")
	if base == "Emote" then
		local n = tonumber(index)
		return if n
				and n >= 1
				and n <= CosmeticCatalog.EMOTE_SLOTS
				and math.floor(n) == n
			then "Emote"
			else nil
	elseif base == "Badge" then
		local n = tonumber(index)
		return if n
				and n >= 1
				and n <= CosmeticCatalog.BADGE_SLOTS
				and math.floor(n) == n
			then "ProfileBadge"
			else nil
	elseif base == "AttackVFX" then
		return if index ~= "" then "AttackVFX" else nil
	end
	if
		index ~= ""
		or not base
		or not CATEGORIES[base]
		or base == "Emote"
		or base == "ProfileBadge"
		or base == "AttackVFX"
	then
		return nil
	end
	return base :: Category
end

return table.freeze(CosmeticCatalog)
