--!strict
-- Data-driven registry of Monster Attacks (docs/architecture/MONSTER_AND_ATTACK_EXPANSION.md §3).
--
-- An attack names the server behavior that implements it and carries that behavior's tunables.
-- Gameplay code looks attacks up by id and dispatches on `behavior`; it never branches on a
-- monster name. Several attacks may share one behavior with different tunables. Replicated to
-- clients, so nothing here is secret, and the server never trusts a client's copy of a value.
--
-- The four starter attacks reproduce the proven greybox behaviors exactly; their tunables are the
-- greybox values from greybox/shared/SimConfig.luau and remain starting points, not final tuning.

export type Tunables = { [string]: number | boolean }

export type AttackStatus = "live" | "disabled"

-- How the attack behaves while its user carries the pumpkin.
--   normal       same as uncarried
--   variant      uses `carrierTunables` in place of the matching `tunables` keys
--   dropsPumpkin using it drops the pumpkin first
--   blocked      cannot be used while carrying
export type CarrierRule = "normal" | "variant" | "dropsPumpkin" | "blocked"

export type UnlockRule = {
	kind: "starter" | "earned" | "event",
	mastery: number?, -- Monster Mastery level required ("earned")
	coins: number?, -- Coin price ("earned")
	source: string?, -- event or challenge id ("event")
}

export type AttackDef = {
	id: string,
	displayName: string,
	description: string,
	monster: string,
	behavior: string,
	tunables: Tunables,
	carrier: CarrierRule,
	carrierTunables: Tunables?,
	unlock: UnlockRule,
	trial: boolean,
	status: AttackStatus,
	featureFlag: string?,
}

local STARTER: UnlockRule = table.freeze({ kind = "starter" }) :: any

local definitions: { AttackDef } = {
	{
		id = "pounce",
		displayName = "Pounce",
		description = "Crouch, then lunge. Lands one heavy hit on the first monster in reach.",
		monster = "werewolf",
		behavior = "Pounce",
		tunables = {
			COOLDOWN = 7,
			WINDUP = 0.15,
			SPEED = 75,
			LIFT = 30,
			DURATION = 0.35,
			HIT_RADIUS = 4.5,
			HEAVY = true,
		},
		carrier = "variant",
		carrierTunables = {
			SPEED = 40,
			LIFT = 0,
			DURATION = 0.2,
			HEAVY = false,
		} :: Tunables,
		unlock = STARTER,
		trial = false,
		status = "live",
	},
	{
		id = "hex_gust",
		displayName = "Hex Gust",
		description = "A cone of wind that shoves monsters away and nudges a loose pumpkin.",
		monster = "witch",
		behavior = "HexGust",
		tunables = {
			COOLDOWN = 6,
			WINDUP = 0.2,
			RANGE = 12,
			HALF_ANGLE = 30,
			PUMPKIN_NUDGE = 40,
			PUMPKIN_NUDGE_UP = 12,
		},
		carrier = "normal",
		unlock = STARTER,
		trial = false,
		status = "live",
	},
	{
		id = "phase_glide",
		displayName = "Phase Glide",
		description = "Glide through the night, shrugging off light hits. The fuse burns faster.",
		monster = "ghost",
		behavior = "PhaseGlide",
		tunables = {
			COOLDOWN = 6,
			DURATION = 0.6,
			SPEED = 35,
			HEAT_MULT = 2,
		},
		carrier = "normal",
		unlock = STARTER,
		trial = false,
		status = "live",
	},
	{
		id = "rattle_apart",
		displayName = "Rattle Apart",
		description = "Fall to pieces, ignore light hits, then snap back together with a shove.",
		monster = "skeleton",
		behavior = "RattleApart",
		tunables = {
			COOLDOWN = 8,
			DURATION = 0.5,
			RADIUS = 8,
		},
		carrier = "dropsPumpkin",
		unlock = STARTER,
		trial = false,
		status = "live",
	},
	-- DEV-ONLY with the Vampire (MonsterCatalog devOnly, Flags/DevTestGate). Final values from
	-- docs/art/vampire/vampire-design.md section 12.2, still PROPOSED until a playtest.
	{
		id = "bat_burst",
		displayName = "Bat Burst",
		description = "Vault over the crowd in a bat arc, shrugging off light hits in the air. Tap again to cut.",
		monster = "vampire",
		behavior = "BatBurst",
		tunables = {
			COOLDOWN = 7, -- starts when the last hop ends, or the re-hop window lapses
			-- Hop 1 is a parabolic vault (BAT-ARC VAULT, PROPOSED), not a ground burst.
			HOP1_REACH = 12, -- studs forward on a locked line
			HOP1_APEX = 6.5, -- studs above the launch height, mid-flight
			HOP1_AIRTIME = 0.45, -- seconds in the air; light-hit immunity lasts exactly this
			HOP1_SETTLE = 0.15, -- seconds after landing with Dash and Grab locked
			REHOP_WINDOW = 0.7, -- seconds after the landing in which a second press fires hop 2
			HOP2_SPEED = 60, -- a low cut, about 6 studs, immune for exactly its length
			HOP2_DURATION = 0.1,
		},
		carrier = "normal",
		unlock = STARTER,
		trial = false,
		status = "live",
		featureFlag = "vampireTest",
	},
	-- DEV-ONLY with the Mummy (MonsterCatalog devOnly + disabled, Flags/DevTestGate `mummyTest`).
	-- STAGE 1: every value is PROPOSED (docs/art/mummy/mummy-design.md section 8).
	{
		id = "tangle_wrap",
		displayName = "Tangle Wrap",
		description = "Fling a bandage that snags the first monster it meets and slows them. Dash breaks free.",
		monster = "mummy",
		behavior = "TangleWrap",
		tunables = {
			COOLDOWN = 8,
			WINDUP = 0.25, -- an arm unwinds the bandage; a stun or hit during it cancels the throw
			SPEED = 55, -- studs/s along a direction locked at the press
			RANGE = 15, -- studs; the bandage is gone past this
			WIDTH = 3, -- studs across; the first eligible body inside it is wrapped
			REACH_UP = 6, -- studs above or below the Mummy's root that still count
			WRAP_DURATION = 1.4, -- seconds the target is wrapped
			SLOW_MULT = 0.65, -- walk speed share while wrapped (16 -> 10.4 studs/s)
			THROW_CAP = 0.4, -- a wrapped carrier cannot charge a throw past this (heavy needs 0.6)
			REWRAP_GRACE = 1, -- seconds after a wrap ends in which that target cannot be wrapped
		},
		carrier = "normal",
		unlock = STARTER,
		trial = false,
		status = "live",
		featureFlag = "mummyTest",
	},
	-- DEV / ANIMATION PREVIEW (Flags/DevTestGate `launchMonsterTest`, production-test only). Static
	-- Slam is PROPOSED, NOT implemented (owner decision): this row plays the preview clip and does
	-- nothing else (Gameplay/AttackBehaviors/AnimationPreview). No gameplay value of the proposed
	-- ability (docs/design/LAUNCH_ROSTER_KIT_MATRIX.md 3.3) is written here.
	{
		id = "static_slam_preview",
		displayName = "Static Slam (preview)",
		description = "DEV ANIMATION PREVIEW: plays the slam clip. No hit, no force, no cooldown yet.",
		monster = "patchwork",
		behavior = "AnimationPreview",
		tunables = { COOLDOWN = 0 },
		carrier = "normal",
		unlock = STARTER,
		trial = false,
		status = "live",
		featureFlag = "launchMonsterTest",
	},
	-- DEV / ANIMATION PREVIEW (same rules as static_slam_preview): Sludge Slide is PROPOSED, NOT
	-- implemented; this row plays the preview clip and does nothing else.
	{
		id = "sludge_slide_preview",
		displayName = "Sludge Slide (preview)",
		description = "DEV ANIMATION PREVIEW: plays the slide clip. No movement, no trail, no cooldown yet.",
		monster = "slime",
		behavior = "AnimationPreview",
		tunables = { COOLDOWN = 0 },
		carrier = "normal",
		unlock = STARTER,
		trial = false,
		status = "live",
		featureFlag = "launchMonsterTest",
	},
	-- DEV / ANIMATION PREVIEW (same rules as static_slam_preview): Crow Scatter is PROPOSED, NOT
	-- implemented; this row plays the preview clip and does nothing else.
	{
		id = "crow_scatter_preview",
		displayName = "Crow Scatter (preview)",
		description = "DEV ANIMATION PREVIEW: plays the scatter clip. No zone, no slow, no cooldown yet.",
		monster = "scarecrow",
		behavior = "AnimationPreview",
		tunables = { COOLDOWN = 0 },
		carrier = "normal",
		unlock = STARTER,
		trial = false,
		status = "live",
		featureFlag = "launchMonsterTest",
	},
	-- DEV / ANIMATION PREVIEW (same rules as static_slam_preview): Stone Drop is PROPOSED, NOT
	-- implemented; this row plays the preview clip and does nothing else.
	{
		id = "stone_drop_preview",
		displayName = "Stone Drop (preview)",
		description = "DEV ANIMATION PREVIEW: plays the drop clip. No flight, no landing ring, no cooldown yet.",
		monster = "gargoyle",
		behavior = "AnimationPreview",
		tunables = { COOLDOWN = 0 },
		carrier = "normal",
		unlock = STARTER,
		trial = false,
		status = "live",
		featureFlag = "launchMonsterTest",
	},
}

local byId: { [string]: AttackDef } = {}
-- Carrier variants merged once at load, so the per-step lookups never allocate.
local carriedTunables: { [string]: Tunables } = {}
for _, def in definitions do
	assert(byId[def.id] == nil, "duplicate attack id " .. def.id)
	table.freeze(def.tunables)
	local overrides = def.carrierTunables
	if overrides then
		table.freeze(overrides)
		if def.carrier == "variant" then
			local merged = table.clone(def.tunables)
			for key, value in overrides do
				merged[key] = value
			end
			carriedTunables[def.id] = table.freeze(merged)
		end
	end
	byId[def.id] = table.freeze(def)
end
table.freeze(definitions)

local AttackCatalog = {}

function AttackCatalog.get(id: string): AttackDef?
	return byId[id]
end

-- Every attack, in declaration order.
function AttackCatalog.all(): { AttackDef }
	return definitions
end

function AttackCatalog.forMonster(monsterId: string): { AttackDef }
	local list = {}
	for _, def in definitions do
		if def.monster == monsterId then
			table.insert(list, def)
		end
	end
	return list
end

-- The tunables to use for one activation. Carrier variants override only the keys they declare.
function AttackCatalog.tunablesFor(def: AttackDef, carrying: boolean): Tunables
	return if carrying then carriedTunables[def.id] or def.tunables else def.tunables
end

function AttackCatalog.number(def: AttackDef, key: string, carrying: boolean?): number
	local value = AttackCatalog.tunablesFor(def, carrying == true)[key]
	assert(typeof(value) == "number", string.format("attack %s has no number %s", def.id, key))
	return value :: number
end

return table.freeze(AttackCatalog)
