--!strict
-- The Roblox BADGE ids of SPOOKSIDE, PER UNIVERSE (a badge belongs to one experience). This file
-- is the ONLY place a badge id is written; Catalog/BadgeCatalog holds the names, descriptions and
-- rules, Platform/BadgeAwarder awards. Same discipline as Economy/ProductIds:
--   * an id is pasted from Creator Hub AFTER the badge exists, never guessed. 0 = not created yet:
--     nothing is awarded and nothing errors (the rules still run, the award is skipped, and no
--     "already awarded" record is written, so the badge is awarded once the id is pasted);
--   * every universe lists the SAME eight keys (tests/Badges.spec checks it against the catalog);
--   * a universe not listed here awards nothing. Studio's unpublished places (GameId 0) and the
--     headless specs resolve to the PRIVATE DEV table, whose ids stay 0 until the owner creates
--     the dev badges.
-- Roblox grants only a few free badge creations per experience per day (more cost Robux), so the
-- launch set is EIGHT (docs/architecture/BADGES.md).

local ProductIds = require(script.Parent.ProductIds)

export type Table = { [string]: number }

local BadgeIds = {}

-- Keys must match Catalog/BadgeCatalog. Paste each universe's ids here after creating the badges.
local UNIVERSES: { [number]: Table } = {
	[ProductIds.PRIVATE_DEV] = {
		-- Created 2026-10-20 by the lead (owner-authorized), free quota only, art/launch/badges.
		welcome = 264602991045505, -- "Welcome to Spookside"
		first_keep = 3111278241766121, -- "First Keep"
		first_win = 1872597202037146, -- "Top of the Night"
		first_capture = 260115278559838, -- "Stolen Glow" (created 2026-10-21, free quota)
		yard_graduate = 436838473777842, -- "Yard Graduate"
		level_ten = 344529637769391, -- "Night Regular"
		first_mastery = 2377112881405703, -- "First Mastered" (created 2026-10-21, free quota)
		all_ten = 1309750542581284, -- "Whole Crooked Crew" (created 2026-10-21, free quota)
	},
	[ProductIds.PRODUCTION] = {
		-- Created 2026-10-20 by the lead (owner-authorized), free quota only, art/launch/badges.
		welcome = 3425737513548050, -- "Welcome to Spookside"
		first_keep = 1983786081307713, -- "First Keep"
		first_win = 819577050072674, -- "Top of the Night"
		first_capture = 4391161231421437, -- "Stolen Glow" (created 2026-10-21, free quota)
		yard_graduate = 849625221649562, -- "Yard Graduate"
		level_ten = 378517690288214, -- "Night Regular"
		first_mastery = 2926803195016856, -- "First Mastered" (created 2026-10-21, free quota)
		all_ten = 1312703772158077, -- "Whole Crooked Crew" (created 2026-10-21, free quota)
	},
}

BadgeIds.UNIVERSES = UNIVERSES

local function valid(id: any): number
	if typeof(id) == "number" and id == id and id > 0 and id == math.floor(id) then
		return id
	end
	return 0
end

-- The id table for `universe`: its own, the private dev one for 0 (Studio / headless), or nothing.
function BadgeIds.tableFor(universe: number): Table
	local own = UNIVERSES[universe]
	if own then
		return own
	end
	if universe == 0 then
		return UNIVERSES[ProductIds.STUDIO_FALLBACK] or {}
	end
	return {}
end

-- The badge's id in `universe` (0 = not created there: nothing is awarded).
function BadgeIds.badge(universe: number, key: string): number
	return valid(BadgeIds.tableFor(universe)[key])
end

return table.freeze(BadgeIds)
