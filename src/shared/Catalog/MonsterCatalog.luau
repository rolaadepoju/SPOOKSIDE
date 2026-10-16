--!strict
-- Data-driven monster registry (docs/architecture/MONSTER_AND_ATTACK_EXPANSION.md §2).
--
-- Adding a monster is one entry here plus its skin, presentation and attack data. Selection,
-- loadout, profile and mode code read this catalog and never name a monster. "comingSoon"
-- entries are the "???" teaser slots in selection UI: they have no attacks and cannot be picked.
--
-- Ids are saved in player data, so an id is never renamed or reused.

export type MonsterStatus = "live" | "comingSoon" | "disabled"

export type Presentation = {
	-- Key of the client presentation controller (clip set and signature presentation).
	animationSet: string?,
	-- Skin body part that identifies the imported default skin (spike runtime detection).
	skinBody: string?,
	-- Strength (0..1, default 1) of the carrier beacon and the carried pumpkin's Fuse light on this
	-- body (PumpkinVisual.carrierLook). Pale bodies take less so they stay readable under it.
	carrierGlow: number?,
}

export type MonsterDef = {
	id: string,
	displayName: string,
	title: string,
	role: string,
	order: number,
	status: MonsterStatus,
	starterAttack: string?,
	attacks: { string },
	defaultSkin: string?,
	masteryTrack: string,
	presentation: Presentation,
	featureFlag: string?,
	-- Greybox migration key: the `mon` attribute value the greybox Sim uses for this monster.
	-- Only meaningful while greybox/shared/Sim.luau is the gameplay runtime.
	simKey: string?,
}

local function teaser(order: number): MonsterDef
	return {
		id = "coming_soon_" .. order,
		displayName = "???",
		title = "Coming Soon",
		role = "",
		order = order,
		status = "comingSoon",
		attacks = {},
		masteryTrack = "",
		presentation = {},
	}
end

local definitions: { MonsterDef } = {
	{
		id = "werewolf",
		displayName = "Werewolf",
		title = "The Hunchback Hunter",
		role = "Hunter / initiator",
		order = 1,
		status = "live",
		starterAttack = "pounce",
		attacks = { "pounce" },
		defaultSkin = "werewolf_default",
		masteryTrack = "werewolf",
		presentation = { animationSet = "werewolf", skinBody = "SS_Werewolf_Default_Body" },
		simKey = "wolf",
	},
	{
		id = "witch",
		displayName = "Witch",
		title = "The Hat That Walks",
		role = "Controller / space-maker",
		order = 2,
		status = "live",
		starterAttack = "hex_gust",
		attacks = { "hex_gust" },
		defaultSkin = "witch_default",
		masteryTrack = "witch",
		presentation = { animationSet = "witch", skinBody = "SS_Witch_Default_Body" },
		simKey = "witch",
	},
	{
		id = "ghost",
		displayName = "Ghost",
		title = "The Taffy Phantom",
		role = "Evasive thief / repositioner",
		order = 3,
		status = "live",
		starterAttack = "phase_glide",
		attacks = { "phase_glide" },
		defaultSkin = "ghost_default",
		masteryTrack = "ghost",
		presentation = { animationSet = "ghost", skinBody = "SS_Ghost_Default_Body" },
		simKey = "ghost",
	},
	{
		id = "skeleton",
		displayName = "Skeleton",
		title = "The Rattle Bruiser",
		role = "Scramble brawler / defender",
		order = 4,
		status = "live",
		starterAttack = "rattle_apart",
		attacks = { "rattle_apart" },
		defaultSkin = "skeleton_default",
		masteryTrack = "skeleton",
		presentation = {
			animationSet = "skeleton",
			skinBody = "SS_Skeleton_Default_Body",
			-- Bone white: at full strength the pumpkin's light and beacon blew it out to a white
			-- silhouette while carrying (live normal-player audit).
			carrierGlow = 0.45,
		},
		simKey = "skel",
	},
	-- Roster-growth teaser row (TUNABLE count). Replace an entry with a real monster to ship it.
	teaser(5),
	teaser(6),
	teaser(7),
	teaser(8),
}

table.sort(definitions, function(a, b)
	return a.order < b.order
end)

local byId: { [string]: MonsterDef } = {}
local bySimKey: { [string]: MonsterDef } = {}
for _, def in definitions do
	assert(byId[def.id] == nil, "duplicate monster id " .. def.id)
	table.freeze(def.attacks)
	table.freeze(def.presentation)
	byId[def.id] = table.freeze(def)
	if def.simKey then
		assert(bySimKey[def.simKey] == nil, "duplicate simKey " .. def.simKey)
		bySimKey[def.simKey] = def
	end
end
table.freeze(definitions)

local MonsterCatalog = {}

function MonsterCatalog.get(id: string): MonsterDef?
	return byId[id]
end

-- Every entry in selection order, including "comingSoon" teasers.
function MonsterCatalog.all(): { MonsterDef }
	return definitions
end

-- Monsters a player can pick right now (live, ignoring feature flags; see Loadout).
function MonsterCatalog.playable(): { MonsterDef }
	local list = {}
	for _, def in definitions do
		if def.status == "live" then
			table.insert(list, def)
		end
	end
	return list
end

function MonsterCatalog.isPlayable(id: string): boolean
	local def = byId[id]
	return def ~= nil and def.status == "live"
end

function MonsterCatalog.fromSimKey(simKey: string): MonsterDef?
	return bySimKey[simKey]
end

-- True if `attackId` is one of the attacks this monster can ever equip.
function MonsterCatalog.hasAttack(def: MonsterDef, attackId: string): boolean
	return table.find(def.attacks, attackId) ~= nil
end

return table.freeze(MonsterCatalog)
