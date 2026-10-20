--!strict
-- Mastery Ability VFX (candle 8, kind "abilityVfx"): for each launch monster, a MASTERED variant of
-- its ONE attack effect. It is a recolour of the effect the monster already has, never a new mesh:
-- the client (Presentation/MasteryVfx) swaps the effect's accent colours for the candle-edge
-- colours below at the moment the effect is created, so it costs nothing per frame beyond the
-- original effect.
--
-- Rules (docs/design/CRATE_AND_COSMETICS_RULES.md section 5):
--   * cosmetic only: it never changes a hull, a number, a timing or a hit window. The threat
--     telegraphs other players read (windup rings, the Hex cone outline) keep their standard
--     colours; only the release / impact look takes the accent;
--   * earned only: the item is the monster's candle-8 Mastery reward, never priced, rolled or sold;
--   * the server decides who wears it: it publishes the verified item id as the body's "mvx"
--     attribute (Meta/CosmeticLook.vfxFor); the client re-derives the look from this table and
--     refuses an id that is not this monster's, so a stale or forged attribute shows nothing.
--
-- Colours are plain 0-255 triples so the module stays engine-free.

export type Rgb = { number }

export type Variant = {
	monsterId: string,
	attackId: string, -- the AttackCatalog attack whose effect this recolours
	name: string, -- the Mastery item's display name
	edge: Rgb, -- the candle-edge accent that replaces the effect's accent colour
	deep: Rgb, -- the darker partner for two-colour effects
	effect: string, -- which authored effect takes it (one line, for the docs and the checks)
}

local VARIANTS: { [string]: Variant } = {
	werewolf = {
		monsterId = "werewolf",
		attackId = "pounce",
		name = "Gilt Claw Marks",
		edge = { 244, 196, 84 },
		deep = { 150, 100, 40 },
		effect = "Ink Snap: the ink silhouette's outline and the impact light",
	},
	witch = {
		monsterId = "witch",
		attackId = "hex_gust",
		name = "Candlelit Gust",
		edge = { 255, 214, 120 },
		deep = { 190, 140, 60 },
		effect = "Hex Gust: the unfurling ribbons end in candle gold",
	},
	ghost = {
		monsterId = "ghost",
		attackId = "phase_glide",
		name = "Lantern Wake",
		edge = { 255, 232, 170 },
		deep = { 214, 176, 108 },
		effect = "Phase Glide: the echo streak fades to lantern light",
	},
	skeleton = {
		monsterId = "skeleton",
		attackId = "rattle_apart",
		name = "Bone Dust Rattle",
		edge = { 236, 214, 150 },
		deep = { 170, 146, 96 },
		effect = "Rattle Apart: a bone-dust ring marks the collapse",
	},
	vampire = {
		monsterId = "vampire",
		attackId = "bat_burst",
		name = "Candlewing Burst",
		edge = { 255, 196, 96 },
		deep = { 176, 118, 48 },
		effect = "Bat Burst: the ribbons end in candle gold and the ready glint warms",
	},
	mummy = {
		monsterId = "mummy",
		attackId = "tangle_wrap",
		name = "Gilt Linen Wrap",
		edge = { 214, 172, 92 },
		deep = { 142, 108, 56 },
		effect = "Tangle Wrap: a gilt-linen ring marks the throw",
	},
	patchwork = {
		monsterId = "patchwork",
		attackId = "static_slam",
		name = "Golden Stitch Slam",
		edge = { 226, 152, 72 },
		deep = { 150, 90, 40 },
		effect = "Static Slam: the landing ring takes the stitch gold",
	},
	scarecrow = {
		monsterId = "scarecrow",
		attackId = "crow_scatter",
		name = "Straw Gold Scatter",
		edge = { 230, 190, 80 },
		deep = { 160, 120, 44 },
		effect = "Crow Scatter: the zone ring blends toward straw gold",
	},
	gargoyle = {
		monsterId = "gargoyle",
		attackId = "stone_drop",
		name = "Belfry Brass Drop",
		edge = { 200, 170, 96 },
		deep = { 130, 106, 56 },
		effect = "Stone Drop: the landing ring takes belfry brass",
	},
	slime = {
		monsterId = "slime",
		attackId = "sludge_slide",
		name = "Honeyed Sludge",
		edge = { 240, 176, 64 },
		deep = { 170, 110, 30 },
		effect = "Sludge Slide: the puddle rings blend toward honey",
	},
}

local MasteryVfx = {}

MasteryVfx.VARIANTS = table.freeze(VARIANTS)

-- How far a hazard-shaped ring (a lingering zone or puddle) blends toward the accent. Half keeps
-- the monster's own colour readable as the threat.
MasteryVfx.HAZARD_BLEND = 0.5

-- The catalog id of a monster's candle-8 reward (LaunchCatalog LADDER: suffix "vfx_mastery").
function MasteryVfx.itemId(monsterId: string): string
	return monsterId .. "_vfx_mastery"
end

-- The catalog `previewRef` of that item ("vfx:<monster>"); CosmeticReadiness resolves it here.
function MasteryVfx.ref(monsterId: string): string
	return "vfx:" .. monsterId
end

function MasteryVfx.get(monsterId: any): Variant?
	if typeof(monsterId) ~= "string" then
		return nil
	end
	return VARIANTS[monsterId]
end

-- The variant a `previewRef` names, or nil.
function MasteryVfx.fromRef(ref: any): Variant?
	if typeof(ref) ~= "string" then
		return nil
	end
	local monsterId = string.match(ref, "^vfx:([%w_]+)$")
	return if monsterId then VARIANTS[monsterId] else nil
end

-- The variant an equipped item id stands for on `monsterId`, or nil when the id is not that
-- monster's candle-8 item (what the client checks against the server's "mvx" attribute).
function MasteryVfx.forItem(itemId: any, monsterId: any): Variant?
	local variant = MasteryVfx.get(monsterId)
	if variant and itemId == MasteryVfx.itemId(variant.monsterId) then
		return variant
	end
	return nil
end

return table.freeze(MasteryVfx)
