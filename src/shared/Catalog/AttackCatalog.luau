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
	-- LAUNCH-LOCKED 2026-10-18 (docs/design/LAUNCH_ROSTER_KIT_MATRIX.md 3.3). The brute's slam:
	-- a planted, slowed windup, then a heavy inner ring (the forced drop) and a light outer ring
	-- that only displaces. Gameplay/AttackBehaviors/StaticSlam.
	{
		id = "static_slam",
		displayName = "Static Slam",
		description = "Plant and slam the ground. Close up it knocks monsters flat and the pumpkin loose; further out it only shoves.",
		monster = "patchwork",
		behavior = "StaticSlam",
		tunables = {
			COOLDOWN = 9, -- the longest kit
			WINDUP = 0.45, -- planted; a stun, hit-stop or ragdoll cancels the slam
			WINDUP_SPEED_MULT = 0.3, -- walk speed share during the windup
			OUTER_RADIUS = 7, -- studs from the root: the light ring
			INNER_RADIUS = 3, -- studs from the root: the heavy ring (drops a carrier)
			OUTER_PUSH = 38, -- the light ring's horizontal impulse
			OUTER_LIFT = 20, -- the light ring's vertical impulse
			OUTER_STUN = 0, -- pure displacement
			REACH_UP = 6, -- studs above or below the root that still count
		},
		carrier = "variant",
		carrierTunables = {
			WINDUP = 0.6,
			OUTER_RADIUS = 5,
			INNER_RADIUS = 2.5,
		} :: Tunables,
		unlock = STARTER,
		trial = false,
		status = "live",
		featureFlag = "launchMonsterTest",
	},
	-- LAUNCH-LOCKED 2026-10-18 (docs/design/LAUNCH_ROSTER_KIT_MATRIX.md 3.6). A fast steerable slide
	-- that leaves slowing puddles and ends in a wobble. Gameplay/AttackBehaviors/SludgeSlide.
	{
		id = "sludge_slide",
		displayName = "Sludge Slide",
		description = "Slide fast and low, steering as you go. The sticky trail slows everyone else. You wobble at the end.",
		monster = "slime",
		behavior = "SludgeSlide",
		tunables = {
			COOLDOWN = 7,
			SPEED = 55, -- studs/s, no windup
			DURATION = 0.5, -- about 27 studs
			TURN_RATE = 100, -- degrees per second the stick can turn the slide
			PUDDLE_INTERVAL = 0.1, -- seconds between trail puddles (one on the press tick)
			PUDDLE_RADIUS = 3, -- studs; overlapping puddles cover the whole path
			PUDDLE_LIFE = 1.5, -- seconds each puddle lasts
			PUDDLE_MULT = 0.8, -- walk speed share for anyone else standing in one
			RECOVERY = 0.3, -- the wobble after the slide
			RECOVERY_MULT = 0.6, -- walk speed share during the wobble
			REACH_UP = 6, -- studs above or below a puddle that still count
		},
		carrier = "normal",
		unlock = STARTER,
		trial = false,
		status = "live",
		featureFlag = "launchMonsterTest",
	},
	-- LAUNCH-LOCKED 2026-10-18 (docs/design/LAUNCH_ROSTER_KIT_MATRIX.md 3.4). A flock that settles
	-- into a slowing patch; the Scarecrow itself is immune. Gameplay/AttackBehaviors/CrowScatter.
	{
		id = "crow_scatter",
		displayName = "Crow Scatter",
		description = "Send a flock ahead. Where it settles, everyone else walks and dashes slower and loose pumpkins are harder to grab.",
		monster = "scarecrow",
		behavior = "CrowScatter",
		tunables = {
			COOLDOWN = 9,
			WINDUP = 0.3, -- the placement point shows from the press; a hit cancels the cast
			DISTANCE = 14, -- studs along the aim to the zone centre
			FLOCK_SPEED = 40, -- studs/s: the zone exists 0.35 s after the windup
			RADIUS = 6, -- studs
			DURATION = 2.5, -- seconds the zone lasts
			MOVE_MULT = 0.75, -- walk speed share inside (16 -> 12 studs/s)
			DASH_MULT = 0.75, -- Dash speed share inside (12.6 -> about 9.5 studs)
			GRAB_RANGE = 5, -- studs: grab range for a loose pumpkin inside (7 elsewhere)
			REACH_UP = 6, -- studs above or below the zone centre that still count
		},
		carrier = "normal",
		unlock = STARTER,
		trial = false,
		status = "live",
		featureFlag = "launchMonsterTest",
	},
	-- LAUNCH-LOCKED 2026-10-18 (docs/design/LAUNCH_ROSTER_KIT_MATRIX.md 3.5). A vertical hop that
	-- ends in a landing shockwave. Gameplay/AttackBehaviors/StoneDrop.
	{
		id = "stone_drop",
		displayName = "Stone Drop",
		description = "Leap straight up, steer, then drop. Landing on monsters knocks them flat; nearby ones are shoved. Tap again to dive early.",
		monster = "gargoyle",
		behavior = "StoneDrop",
		tunables = {
			COOLDOWN = 8, -- starts at the landing
			WINDUP = 0.25, -- planted wing-flare crouch
			RISE_HEIGHT = 12, -- studs above the takeoff
			RISE_TIME = 0.45,
			APEX_HOLD = 0.2, -- the auto-dive starts when it ends
			DROP_TIME = 0.25, -- a full flight is 0.9 s of airtime
			MIN_DIVE_AT = 0.15, -- seconds after takeoff before a second press can dive (about 6.7 studs up)
			AIR_STEER = 10, -- studs/s of air control
			OUTER_RADIUS = 5, -- studs from the landing point: the light ring
			INNER_RADIUS = 2, -- studs from the landing point: the heavy ring (drops a carrier)
			OUTER_PUSH = 30,
			OUTER_LIFT = 12,
			OUTER_STUN = 0, -- pure displacement
			REACH_UP = 6,
		},
		carrier = "variant",
		carrierTunables = {
			RISE_HEIGHT = 8,
			OUTER_RADIUS = 3.5,
			INNER_RADIUS = 0, -- no heavy ring while carrying
		} :: Tunables,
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
