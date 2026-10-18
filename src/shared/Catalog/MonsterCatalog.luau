--!strict
-- Data-driven monster registry (docs/architecture/MONSTER_AND_ATTACK_EXPANSION.md §2).
--
-- Adding a monster is one entry here plus its skin, presentation and attack data. Selection,
-- loadout, profile and mode code read this catalog and never name a monster. "comingSoon"
-- entries are the "???" teaser slots in selection UI: they have no attacks and cannot be picked.
--
-- Ids are saved in player data, so an id is never renamed or reused.
--
-- A `devOnly` entry (the Vampire) is a pipeline-proof monster for the owner's test places: it is
-- complete data (so the simulation, presentation and tests can use it) but `playable()` and
-- `isPlayable()` list it only while its `featureFlag` gate is open (Flags/DevTestGate: unpublished
-- Studio place that opts in), so every roster, Locker, Monster Select and store surface that reads
-- the playable list never shows it anywhere else.

local DevTestGate = require(script.Parent.Parent.Flags.DevTestGate)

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
	-- Offered only while DevTestGate.open(featureFlag) (see the header).
	devOnly: boolean?,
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
	-- The Vampire: DEV-ONLY pipeline proof (docs/art/vampire/vampire-design.md, kit matrix 3.1). A
	-- 600-Coin Level-5 monster once approved (Economy/LaunchCatalogPricing); never player-visible
	-- until the owner approves. Its order sits between Skeleton and the teasers.
	{
		id = "vampire",
		displayName = "Vampire",
		title = "The Velvet Flicker",
		role = "Dodger / feinter",
		order = 4.5,
		status = "live",
		starterAttack = "bat_burst",
		attacks = { "bat_burst" },
		defaultSkin = "vampire_default",
		masteryTrack = "vampire",
		presentation = {
			animationSet = "vampire",
			skinBody = "SS_Vampire_Default_Body",
			-- Moon-lilac skin and a pale face: a lighter beacon so the face stays readable.
			carrierGlow = 0.7,
		},
		featureFlag = "vampireTest",
		devOnly = true,
	},
	-- The Mummy: Tangle Wrap is IMPLEMENTED gameplay (docs/art/mummy/mummy-design.md), so it is wired
	-- like the Vampire: `live` + devOnly + gated by `mummyTest` (opt-in attribute SS_MummyTest, set
	-- only by production-test.project.json). Status is "live" because the gate, not the status, keeps
	-- it out: playable()/isPlayable() list a devOnly entry only while its gate is open, so it is in no
	-- roster, Locker, Monster Select, store or loadout anywhere else (a "disabled" status would hide
	-- it even in production-test).
	{
		id = "mummy",
		displayName = "Mummy",
		title = "The Unwound",
		role = "Tagger / slower",
		order = 4.6,
		status = "live",
		starterAttack = "tangle_wrap",
		attacks = { "tangle_wrap" },
		defaultSkin = "mummy_default",
		masteryTrack = "mummy",
		presentation = {
			animationSet = "mummy",
			skinBody = "SS_Mummy_Default_Body",
			carrierGlow = 0.8,
		},
		featureFlag = "mummyTest",
		devOnly = true,
	},
	-- The launch monsters wired for the production-test place (DEV-ONLY, one shared gate
	-- `launchMonsterTest`; docs/art/launch-monsters/LAUNCH_MONSTER_TEST_WIRING.md). Each is
	-- devOnly + gated: in no roster, Locker, Monster Select, store or loadout anywhere else. Each
	-- ability is PROPOSED, NOT implemented; its starter attack is an AnimationPreview row.
	-- Pricing is the existing launch pricing (Economy/LaunchCatalogPricing); carry offsets stay empty.
	{
		id = "patchwork",
		displayName = "Patchwork",
		title = "Old Stitch",
		role = "Heavy brute",
		order = 4.7,
		status = "live",
		starterAttack = "static_slam_preview",
		attacks = { "static_slam_preview" },
		defaultSkin = "patchwork_default",
		masteryTrack = "patchwork",
		presentation = {
			animationSet = "patchwork",
			skinBody = "SS_Patchwork_Default_Body",
			-- Cream mitten, linen sack head: take a little off the beacon so the face stays readable.
			carrierGlow = 0.8,
		},
		featureFlag = "launchMonsterTest",
		devOnly = true,
	},
	{
		id = "slime",
		displayName = "Slime",
		title = "The Drippy Menace",
		role = "Goo bruiser / space-taker",
		order = 4.8,
		status = "live",
		starterAttack = "sludge_slide_preview",
		attacks = { "sludge_slide_preview" },
		defaultSkin = "slime_default",
		masteryTrack = "slime",
		presentation = {
			animationSet = "slime",
			skinBody = "SS_Slime_Default_Body",
			carrierGlow = 0.8,
		},
		featureFlag = "launchMonsterTest",
		devOnly = true,
	},
	{
		id = "scarecrow",
		displayName = "Scarecrow",
		title = "The Straw Stalker",
		role = "Zone-setter / scatterer",
		order = 4.9,
		status = "live",
		starterAttack = "crow_scatter_preview",
		attacks = { "crow_scatter_preview" },
		defaultSkin = "scarecrow_default",
		masteryTrack = "scarecrow",
		presentation = {
			animationSet = "scarecrow",
			skinBody = "SS_Scarecrow_Default_Body",
			carrierGlow = 0.8,
		},
		featureFlag = "launchMonsterTest",
		devOnly = true,
	},
	{
		id = "gargoyle",
		displayName = "Gargoyle",
		title = "The Rooftop Grump",
		role = "Heavy diver / anchor",
		order = 4.95,
		status = "live",
		starterAttack = "stone_drop_preview",
		attacks = { "stone_drop_preview" },
		defaultSkin = "gargoyle_default",
		masteryTrack = "gargoyle",
		presentation = {
			animationSet = "gargoyle",
			skinBody = "SS_Gargoyle_Default_Body",
			carrierGlow = 0.8,
		},
		featureFlag = "launchMonsterTest",
		devOnly = true,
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

-- False for a devOnly entry whose gate is closed in this place.
local function offered(def: MonsterDef): boolean
	return def.devOnly ~= true or DevTestGate.open(def.featureFlag)
end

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
		if def.status == "live" and offered(def) then
			table.insert(list, def)
		end
	end
	return list
end

function MonsterCatalog.isPlayable(id: string): boolean
	local def = byId[id]
	return def ~= nil and def.status == "live" and offered(def)
end

function MonsterCatalog.fromSimKey(simKey: string): MonsterDef?
	return bySimKey[simKey]
end

-- True if `attackId` is one of the attacks this monster can ever equip.
function MonsterCatalog.hasAttack(def: MonsterDef, attackId: string): boolean
	return table.find(def.attacks, attackId) ~= nil
end

return table.freeze(MonsterCatalog)
