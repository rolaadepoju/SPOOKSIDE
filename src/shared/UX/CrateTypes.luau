--!strict
-- The crate family's catalog (docs/design/CRATE_FAMILY.md): which crates exist on the reveal stage
-- and, for each, its Blender model, how its lid swings and its latch lets go, the two sounds of
-- those moments, and how each kind of item comes out of it (its reveal archetype). Pure data and
-- pure curves with no engine types, so all of it is headless-tested (tests/CrateTypes.spec.luau).
--
--   wardrobe   THE WARDROBE TRUNK, the shipped trunk (assets/crate/crate_kit.json): a wax seal over
--              a padlock that drops. The default and the fallback.
--   curio      THE CURIO TRUNK: a brass turn-button turns a quarter, a stepped lid lifts.
--   monster    THE MONSTER TRUNK: an iron bolt draws sideways, the fanged lid snaps open.
--   parcel     THE PAPER & INK PARCEL: a wax-sealed band peels off and drops, the box lid flutters up.
--   seasonal   THE SEASONAL PARCEL: a crescent hook swings down, the hatbox lid swings up.
--
-- The four new crates are tools/blender/crate/crate_family.py (assets/crate/crate_family.json: the
-- part, anchor and lid numbers here are that manifest's; tools/tests/ui-static-checks.mjs keeps them
-- equal). Until a crate's meshes are imported into ReplicatedStorage.CrateKit the stage falls back to
-- the wardrobe trunk (Presentation/Crate/CrateTempKit).
--
-- PRESENTATION ONLY. A crate type never changes what can roll, the odds, the price or the grant:
-- those are Meta/Crate and the server's `store.openCrate`, decided before any of this plays, and
-- nothing here is read by them. Skip and Reduced Motion land on `final`, the same end state for
-- every type; nothing in the reveal grants anything, so neither can grant twice.
--
-- Curves: every `*Pose` / `lidAngle` takes alpha 0..1 (linear time through its beat) and owns its own
-- easing, so the stage drives each mover linearly and the shapes are tested here. alpha 0 is the
-- closed pose, alpha 1 is the end state, exactly.

local CrateRevealView = require(script.Parent.CrateRevealView)

export type Vec = { number }

export type LatchStyle = "drop" | "turn" | "slide" | "peel" | "swing"
export type LidStyle = "heave" | "lift" | "snap" | "flutter" | "swing"
export type ArchetypeId = "rise" | "turntable" | "unfurl" | "flip" | "spiral" | "leap"

export type Latch = {
	style: LatchStyle,
	degrees: number?, -- turn (about local Z), peel and swing (about local X)
	studs: number?, -- slide (along local X)
}

-- The cues of the three opening moments (each an existing SoundRegistry cue; nil is silent).
export type Cues = { sealCrack: string?, latch: string, lid: string }

export type CrateType = {
	id: string,
	title: string, -- the reveal's header
	piece: string, -- the Model under ReplicatedStorage.CrateKit
	-- MeshPart names by role. Every crate has body, lid, latch, glow and seamGlow; the wardrobe
	-- trunk also has its seal halves and floor candles.
	parts: { [string]: string },
	required: { string }, -- the roles the stage cannot play without
	anchors: { [string]: Vec }, -- Roblox model space from the piece's pivot
	lidOpenDeg: number,
	lid: LidStyle,
	latch: Latch,
	seal: boolean, -- a wax seal cracks in the sealCrack beat (else the latch rattles there)
	cues: Cues,
	archetypes: { [string]: ArchetypeId }, -- item kind -> how it comes out (others: DEFAULT_ARCHETYPE)
}

-- How an item comes out of the crate. `spin` / `flip` are degrees it turns through and settles out
-- of (about Y / X), `roll` the small tilt it settles into, `hop` how far past the anchor it
-- overshoots (a fraction of the rise), `orbit` the radius it spirals in from, `unfurl` whether it
-- grows to full size as it unfolds (paper things; `scale` in the pose).
export type Archetype = {
	id: ArchetypeId,
	spin: number,
	flip: number,
	roll: number,
	hop: number,
	orbit: number,
	unfurl: boolean,
}

-- A latch or item pose: an offset in studs (applied in the parent space, before the piece's own
-- base frame) and Euler degrees about the piece's own X, Y, Z.
export type Pose = { offset: Vec, rotation: Vec }

export type ItemPose = {
	lift: number, -- 0 at the glow, 1 at ItemAnchor (may pass 1 on a hop)
	yaw: number,
	pitch: number,
	roll: number,
	orbit: Vec, -- the spiral's sideways offset {x, 0, z}
	scale: number, -- 1 except while a paper item unfurls (never 0)
	fade: number, -- 1 hidden, 0 shown
}

local CrateTypes = {}

CrateTypes.DEFAULT = "wardrobe"
CrateTypes.ORDER = table.freeze({ "wardrobe", "curio", "monster", "parcel", "seasonal" })
CrateTypes.ROLES = table.freeze({ "body", "lid", "latch", "glow", "seamGlow" })

-- The anchors every crate names (the wardrobe trunk also names SealCentre and LockHang).
CrateTypes.ANCHORS = table.freeze({
	"ItemAnchor",
	"GlowCentre",
	"LidHinge",
	"LatchPivot",
	"FloorFront",
})

-- Keys that would mean a crate type touches what is rolled, charged or granted. None may appear
-- anywhere in the catalog (a spec walks every row).
CrateTypes.FORBIDDEN_KEYS = table.freeze({
	"odds",
	"pool",
	"weight",
	"weights",
	"chance",
	"probability",
	"bps",
	"price",
	"priceCoins",
	"grant",
	"reward",
	"rolls",
})

-- Archetypes ------------------------------------------------------------------------------------

local function archetype(id: ArchetypeId, o: { [string]: any }): Archetype
	return table.freeze({
		id = id,
		spin = o.spin or 0,
		flip = o.flip or 0,
		roll = o.roll or 0,
		hop = o.hop or 0,
		orbit = o.orbit or 0,
		unfurl = o.unfurl == true,
	})
end

CrateTypes.ARCHETYPES = table.freeze({
	-- the TEMP card's rise: up out of the glow with a small turn (the wardrobe trunk's first look)
	rise = archetype("rise", { spin = 24, roll = -3 }),
	-- a figure on display: a slow turn that settles facing the camera
	turntable = archetype("turntable", { spin = 200, roll = -2 }),
	-- paper things: it comes up lying flat (edge-on, a thin strip) and unfolds upright as it grows
	unfurl = archetype("unfurl", { flip = 90, roll = -4, unfurl = true }),
	-- tokens: a coin-flip hop
	flip = archetype("flip", { flip = 360, hop = 0.18, roll = -3 }),
	-- effects (and the seasonal leaves): a spiral up out of the glow
	spiral = archetype("spiral", { spin = 540, orbit = 0.9, roll = -2 }),
	-- the monster trunk spits it out: up past the anchor and back down
	leap = archetype("leap", { spin = 90, hop = 0.35, roll = -6 }),
} :: { [string]: Archetype })

CrateTypes.DEFAULT_ARCHETYPE = "rise" :: ArchetypeId

-- The kinds that are worn by a monster (a figure rises), and the paper and token kinds.
local FIGURE_KINDS =
	{ "skin", "inkwork", "socialIdle", "selectAnim", "readyAnim", "resultPose", "emote" }
local PAPER_KINDS = { "banner", "nameplate", "title" }
local TOKEN_KINDS = { "badge", "stamp" }

local function kinds(figure: ArchetypeId, paper: ArchetypeId, token: ArchetypeId, vfx: ArchetypeId)
	local out: { [string]: ArchetypeId } = {}
	for _, kind in FIGURE_KINDS do
		out[kind] = figure
	end
	for _, kind in PAPER_KINDS do
		out[kind] = paper
	end
	for _, kind in TOKEN_KINDS do
		out[kind] = token
	end
	out.abilityVfx = vfx
	return table.freeze(out)
end

-- The catalog ------------------------------------------------------------------------------------

local function v(x: number, y: number, z: number): Vec
	return table.freeze({ x, y, z })
end

local function family(prefix: string): { [string]: string }
	return table.freeze({
		body = prefix,
		lid = prefix .. "_Lid",
		latch = prefix .. "_Latch",
		glow = prefix .. "_Glow",
		seamGlow = prefix .. "_SeamGlow",
	})
end

local REQUIRED = table.freeze({ "body", "lid", "latch", "glow" })

local wardrobeParts = table.clone(CrateRevealView.KIT_PARTS)
wardrobeParts.latch = CrateRevealView.KIT_PARTS.lock
local wardrobeAnchors = table.clone(CrateRevealView.KIT_ANCHOR_POS)
wardrobeAnchors.LatchPivot = CrateRevealView.KIT_ANCHOR_POS.LockHang

local TYPES: { [string]: CrateType } = {
	wardrobe = {
		id = "wardrobe",
		title = CrateRevealView.TITLE,
		piece = CrateRevealView.KIT_PIECE,
		parts = table.freeze(wardrobeParts),
		required = table.freeze({ "body", "lid", "latch", "sealL", "sealR", "glow" }),
		anchors = table.freeze(wardrobeAnchors),
		lidOpenDeg = CrateRevealView.LID_OPEN_DEG,
		lid = "heave",
		latch = { style = "drop" },
		seal = true,
		cues = {
			sealCrack = CrateRevealView.CUES.sealCrack,
			latch = CrateRevealView.CUES.lockDrop,
			lid = CrateRevealView.CUES.lidHeave,
		},
		archetypes = kinds("turntable", "unfurl", "flip", "spiral"),
	},
	curio = {
		id = "curio",
		title = "THE CURIO TRUNK",
		piece = "CRATE_Curio",
		parts = family("CRATE_Curio"),
		required = REQUIRED,
		anchors = table.freeze({
			ItemAnchor = v(0, 5.25, -0.3),
			GlowCentre = v(0, 2.75, 0),
			LidHinge = v(0, 3.05, 1.94),
			LatchPivot = v(0, 2.73, -2.1),
			FloorFront = v(0, 0, -3.3),
		}),
		lidOpenDeg = 100,
		lid = "lift",
		latch = { style = "turn", degrees = 90 },
		seal = false,
		cues = { sealCrack = nil, latch = "Crate_Curio_Turn", lid = "Crate_Curio_Lid" },
		-- a collector's chest: figures on a turntable, like specimens on display
		archetypes = kinds("turntable", "unfurl", "flip", "spiral"),
	},
	monster = {
		id = "monster",
		title = "THE MONSTER TRUNK",
		piece = "CRATE_Monster",
		parts = family("CRATE_Monster"),
		required = REQUIRED,
		anchors = table.freeze({
			ItemAnchor = v(0, 5.42, -0.3),
			GlowCentre = v(0, 2.88, 0),
			LidHinge = v(0, 3.22, 2.261),
			LatchPivot = v(-0.35, 2.92, -2.621),
			FloorFront = v(0, 0, -3.6),
		}),
		lidOpenDeg = 118,
		lid = "snap",
		latch = { style = "slide", studs = -1.45 },
		seal = false,
		cues = { sealCrack = nil, latch = "Crate_Monster_Bolt", lid = "Crate_Monster_Lid" },
		-- the trunk spits figures and tokens out
		archetypes = kinds("leap", "unfurl", "leap", "spiral"),
	},
	parcel = {
		id = "parcel",
		title = "THE PAPER & INK PARCEL",
		piece = "CRATE_Parcel",
		parts = family("CRATE_Parcel"),
		required = REQUIRED,
		anchors = table.freeze({
			ItemAnchor = v(0, 4.9, -0.3),
			GlowCentre = v(0, 2.3, 0),
			LidHinge = v(0, 2.9, 2.14),
			LatchPivot = v(0, 2.9, -2.17),
			FloorFront = v(0, 0, -3.4),
		}),
		lidOpenDeg = 96,
		lid = "flutter",
		latch = { style = "peel", degrees = 118 },
		-- no seal halves: the band's wax seal strains in the sealCrack beat (a rattle, a paper cue)
		seal = false,
		cues = {
			sealCrack = CrateRevealView.CUES.sealCrack,
			latch = "Crate_Parcel_Peel",
			lid = "Crate_Parcel_Lid",
		},
		-- unwrapped from tissue: figures lift gently, everything paper unfurls
		archetypes = kinds("rise", "unfurl", "flip", "unfurl"),
	},
	seasonal = {
		id = "seasonal",
		title = "THE SEASONAL PARCEL",
		piece = "CRATE_Seasonal",
		parts = family("CRATE_Seasonal"),
		required = REQUIRED,
		anchors = table.freeze({
			ItemAnchor = v(0, 4.91, -0.3),
			GlowCentre = v(0, 2.39, 0),
			LidHinge = v(0, 2.86, 2.69),
			LatchPivot = v(0, 2.29, -2.79),
			FloorFront = v(0, 0, -3.95),
		}),
		lidOpenDeg = 104,
		lid = "swing",
		latch = { style = "swing", degrees = -150 },
		seal = false,
		cues = { sealCrack = nil, latch = "Crate_Seasonal_Hook", lid = "Crate_Seasonal_Lid" },
		-- everything spirals up like a gust of leaves
		archetypes = kinds("spiral", "unfurl", "flip", "spiral"),
	},
}

for _, crate in TYPES do
	table.freeze(crate.latch)
	table.freeze(crate.cues)
	table.freeze(crate)
end
table.freeze(TYPES)

CrateTypes.TYPES = TYPES

-- Whether `id` names a crate in the catalog.
function CrateTypes.has(id: string?): boolean
	return typeof(id) == "string" and TYPES[id] ~= nil
end

-- The crate for `id`; an unknown or missing id is the default (the wardrobe trunk).
function CrateTypes.get(id: string?): CrateType
	if typeof(id) == "string" and TYPES[id] then
		return TYPES[id]
	end
	return TYPES[CrateTypes.DEFAULT]
end

-- The archetype an item of `kind` comes out of `crate` with.
function CrateTypes.archetypeFor(crate: CrateType, kind: string?): Archetype
	local id = (kind and crate.archetypes[kind]) or CrateTypes.DEFAULT_ARCHETYPE
	return CrateTypes.ARCHETYPES[id]
end

-- The beats ---------------------------------------------------------------------------------------

-- The reveal's beats with this crate's own cues on its opening moments. The beats, their order and
-- timings are CrateRevealView's (one story for every crate); Reduced Motion keeps no cues at all.
function CrateTypes.timeline(crate: CrateType, mode: CrateRevealView.Mode): { CrateRevealView.Beat }
	local base = CrateRevealView.timeline(mode)
	if mode ~= "full" then
		return base
	end
	local out: { CrateRevealView.Beat } = {}
	for _, beat in base do
		local cue = beat.cue
		if beat.id == "sealCrack" then
			cue = crate.cues.sealCrack
		elseif beat.id == "lockDrop" then
			cue = crate.cues.latch
		elseif beat.id == "lidHeave" then
			cue = crate.cues.lid
		end
		table.insert(out, {
			id = beat.id,
			at = beat.at,
			seconds = beat.seconds,
			cue = cue,
			material = beat.material,
			text = beat.text,
		})
	end
	return out
end

-- Easing ------------------------------------------------------------------------------------------

local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end

local function quadInOut(t: number): number
	return if t < 0.5 then 2 * t * t else 1 - (-2 * t + 2) ^ 2 / 2
end

local function cubicInOut(t: number): number
	return if t < 0.5 then 4 * t * t * t else 1 - (-2 * t + 2) ^ 3 / 2
end

local function quartInOut(t: number): number
	return if t < 0.5 then 8 * t ^ 4 else 1 - (-2 * t + 2) ^ 4 / 2
end

local function sineInOut(t: number): number
	return -(math.cos(math.pi * t) - 1) / 2
end

-- An overshoot that ends exactly on 1 (easeOutBack).
local function backOut(t: number, s: number): number
	local u = t - 1
	return 1 + (s + 1) * u ^ 3 + s * u ^ 2
end

-- A settle that is 0 at both ends: a damped bump in the last part of the move.
local function settle(t: number, from: number, size: number): number
	if t <= from then
		return 0
	end
	return math.sin((t - from) / (1 - from) * math.pi) * size
end

-- The lid -----------------------------------------------------------------------------------------

-- The lid's opening in degrees at alpha (0 closed, 1 exactly `lidOpenDeg`). Each style is the
-- crate's weight: the trunk heaves with a knock back, the curio lifts and settles, the monster's
-- jaw snaps past open and back, the parcel's light lid flutters, the hatbox lid swings and bobs.
function CrateTypes.lidAngle(crate: CrateType, alpha: number): number
	local t = clamp01(alpha)
	local open = crate.lidOpenDeg
	local style = crate.lid
	if style == "heave" then
		return open * quartInOut(t) - settle(t, 0.88, 2.3)
	elseif style == "lift" then
		return open * quadInOut(t) - settle(t, 0.82, 3)
	elseif style == "snap" then
		return open * backOut(t, 1.2)
	elseif style == "flutter" then
		return open * sineInOut(t) + math.sin(t * 3 * math.pi) * (1 - t) * 4
	end
	return open * cubicInOut(t) - settle(t, 0.75, 4)
end

-- The latch ---------------------------------------------------------------------------------------

local ZERO = v(0, 0, 0)

-- Where the peeled band's pivot comes to rest above the floor. The band hangs below its pivot and
-- its paper is the back of the mesh (bounds centre z 0.111 + half depth 0.28 = 0.39 behind the
-- pivot, assets/crate/crate_family.json); after the 90 degree fall that depth points down, so the
-- pivot rests 0.39 above the TEMP rug's top (0.06) and the paper lies on the rug (seen in Studio:
-- at 0.06 the paper sank under the rug and only the wax seal showed).
CrateTypes.PEEL_REST = 0.45

local function pose(offset: Vec, rotation: Vec): Pose
	return { offset = offset, rotation = rotation }
end

-- The latch's pose at alpha (0 closed: no offset, no turn; 1 its released end state).
function CrateTypes.latchPose(crate: CrateType, alpha: number): Pose
	local t = clamp01(alpha)
	local latch = crate.latch
	local style = latch.style
	if style == "drop" then
		-- the padlock lets go of the staple and tumbles to the rug (the wardrobe trunk's beat)
		local fall = t * t
		local drop = (crate.anchors.LatchPivot[2] - 0.5) * fall
		return pose(v(0.5 * t, -drop, -1.7 * t), v(-84 * fall, 0, 18 * fall))
	elseif style == "turn" then
		-- a quarter turn about the forward axis, with a click at the end
		local e = quadInOut(t)
		return pose(ZERO, v(0, 0, (latch.degrees or 90) * e + settle(t, 0.85, -4)))
	elseif style == "slide" then
		-- the bolt is worked loose, then drawn out of the loop
		local e = cubicInOut(t)
		local work = math.sin(t * 6 * math.pi) * (1 - t) * 0.04
		return pose(v((latch.studs or 1) * e + work, 0, 0), ZERO)
	elseif style == "peel" then
		-- the band peels up off the seam toward the camera, then lets go and falls flat to the floor
		local peel = quadInOut(clamp01(t / 0.5))
		local fall = clamp01((t - 0.35) / 0.65)
		local drop = (crate.anchors.LatchPivot[2] - CrateTypes.PEEL_REST) * fall * fall
		local x = (latch.degrees or 110) * peel * (1 - fall) + 90 * fall
		return pose(v(0.6 * fall, -drop, -1.1 * fall), v(x, 0, 25 * fall))
	end
	-- swing: the hook swings out and down, and sways to rest
	local e = backOut(t, 0.9)
	return pose(ZERO, v((latch.degrees or -150) * e, 0, 0))
end

-- The sealCrack beat on a crate with no wax seal: the latch rattles in place (anticipation). Zero at
-- both ends, so the latch beat starts from the closed pose.
function CrateTypes.rattlePose(crate: CrateType, alpha: number): Pose
	local t = clamp01(alpha)
	local shake = math.sin(t * 5 * math.pi) * math.sin(t * math.pi)
	local style = crate.latch.style
	if style == "slide" then
		return pose(v(0.05 * shake, 0, 0), ZERO)
	elseif style == "turn" then
		return pose(ZERO, v(0, 0, 6 * shake))
	elseif style == "peel" then
		return pose(ZERO, v(5 * shake, 0, 0))
	elseif style == "swing" then
		return pose(ZERO, v(-7 * shake, 0, 0))
	end
	return pose(ZERO, v(0, 0, 4 * shake))
end

-- The item ----------------------------------------------------------------------------------------

-- The item's pose at alpha through its rise (0: at the glow, hidden; 1: on ItemAnchor, shown,
-- facing the camera with its small settled tilt). Every archetype ends on the same pose apart from
-- its tilt, so Skip and Reduced Motion show the same item whatever the crate.
function CrateTypes.itemPose(arch: Archetype, alpha: number): ItemPose
	local t = clamp01(alpha)
	local e = 1 - (1 - t) ^ 3 -- cubic out: quick out of the glow, slow onto the anchor
	local lift = e
	if arch.hop > 0 then
		-- up past the anchor, then settle back onto it
		lift = e + math.sin(math.min(t / 0.8, 1) * math.pi) * arch.hop * (1 - t * 0.5)
	end
	local swirl = (1 - e) * arch.orbit
	local angle = math.rad(arch.spin * (1 - e))
	return {
		lift = lift,
		yaw = arch.spin * (1 - e),
		pitch = arch.flip * (1 - e),
		roll = arch.roll * e,
		orbit = v(math.sin(angle) * swirl, 0, math.cos(angle) * swirl),
		scale = if arch.unfurl then 0.4 + 0.6 * e else 1,
		fade = 1 - clamp01(t * 3),
	}
end

-- The end state ----------------------------------------------------------------------------------

-- What Skip and Reduced Motion put on the stage for a crate: the lid open, the latch released, the
-- item risen (CrateRevealView.final, with this crate's own lid angle and latch pose).
function CrateTypes.final(crate: CrateType): { [string]: any }
	local out = CrateRevealView.final()
	out.crateType = crate.id
	out.lidOpenDegrees = crate.lidOpenDeg
	out.latch = CrateTypes.latchPose(crate, 1)
	return out
end

-- The camera poses for a crate: the reveal's poses (CrateRevealView.CAMERAS), raised or lowered with
-- the crate's own ItemAnchor so the risen item sits where it does over the wardrobe trunk.
function CrateTypes.poses(crate: CrateType, compact: boolean): { [string]: CrateRevealView.Pose }
	local base = CrateRevealView.poses(compact)
	local lift = crate.anchors.ItemAnchor[2] - CrateRevealView.KIT_ANCHOR_POS.ItemAnchor[2]
	if math.abs(lift) < 1e-6 then
		return base
	end
	local out: { [string]: CrateRevealView.Pose } = {}
	for key, p in base do
		out[key] = table.freeze({
			pos = v(p.pos[1], p.pos[2] + lift, p.pos[3]),
			look = v(p.look[1], p.look[2] + lift, p.look[3]),
			fov = p.fov,
		})
	end
	return out
end

-- Contract ----------------------------------------------------------------------------------------

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-3
end

local function walkKeys(value: any, path: string, bad: (string) -> ())
	if typeof(value) ~= "table" then
		return
	end
	for key, child in value do
		if typeof(key) == "string" then
			for _, forbidden in CrateTypes.FORBIDDEN_KEYS do
				if key == forbidden then
					bad(path .. "." .. key .. " is a reward/odds field (presentation only)")
				end
			end
		end
		walkKeys(child, path .. "." .. tostring(key), bad)
	end
end

-- Every way the catalog breaks its contract (empty when it keeps it). `cueExists` checks a cue
-- name against the SoundRegistry (the spec passes SoundRegistry.get).
function CrateTypes.problems(cueExists: ((string) -> boolean)?): { string }
	local out: { string } = {}
	local function bad(message: string)
		table.insert(out, message)
	end
	local pieces: { [string]: string } = {}
	for _, id in CrateTypes.ORDER do
		local crate = TYPES[id]
		if not crate then
			bad("ORDER names " .. id .. " but the catalog has no such crate")
			continue
		end
		if crate.id ~= id then
			bad(id .. " says its id is " .. crate.id)
		end
		if pieces[crate.piece] then
			bad(id .. " shares its piece " .. crate.piece .. " with " .. pieces[crate.piece])
		end
		pieces[crate.piece] = id
		local word = CrateRevealView.bannedWord(crate.title)
		if word then
			bad(id .. "'s title says '" .. word .. "'")
		end
		for _, role in CrateTypes.ROLES do
			if not crate.parts[role] then
				bad(id .. " has no " .. role .. " part")
			end
		end
		for _, role in crate.required do
			if not crate.parts[role] then
				bad(id .. " requires a " .. role .. " part it does not name")
			end
		end
		for _, name in CrateTypes.ANCHORS do
			local a = crate.anchors[name]
			if not a or #a ~= 3 then
				bad(id .. " has no anchor " .. name)
			end
		end
		if crate.lidOpenDeg < 80 or crate.lidOpenDeg > 130 then
			bad(id .. "'s lid opens " .. crate.lidOpenDeg .. " degrees (80..130)")
		end
		if not near(CrateTypes.lidAngle(crate, 0), 0) then
			bad(id .. "'s lid does not start closed")
		end
		if not near(CrateTypes.lidAngle(crate, 1), crate.lidOpenDeg) then
			bad(id .. "'s lid does not end at lidOpenDeg")
		end
		local closed = CrateTypes.latchPose(crate, 0)
		for i = 1, 3 do
			if not near(closed.offset[i], 0) or not near(closed.rotation[i], 0) then
				bad(id .. "'s latch does not start closed")
				break
			end
		end
		local released = CrateTypes.latchPose(crate, 1)
		local moved = 0
		for i = 1, 3 do
			moved += math.abs(released.offset[i]) + math.abs(released.rotation[i]) / 90
		end
		if moved < 0.5 then
			bad(id .. "'s latch barely moves when released")
		end
		for _, at in { 0, 1 } do
			local r = CrateTypes.rattlePose(crate, at)
			for i = 1, 3 do
				if not near(r.offset[i], 0) or not near(r.rotation[i], 0) then
					bad(id .. "'s rattle does not return to the closed pose")
					break
				end
			end
		end
		if cueExists then
			local named: { [string]: string } = { latch = crate.cues.latch, lid = crate.cues.lid }
			local seal = crate.cues.sealCrack
			if seal then
				named.sealCrack = seal
			end
			for moment, name in named do
				if not cueExists(name) then
					bad(id .. "'s " .. moment .. " cue " .. name .. " is not a SoundRegistry cue")
				end
			end
		end
		for kind, archetypeId in crate.archetypes do
			if not CrateTypes.ARCHETYPES[archetypeId] then
				bad(id .. " maps " .. kind .. " to an unknown archetype " .. archetypeId)
			end
		end
		walkKeys(crate, id, bad)
	end
	for id in TYPES do
		if not table.find(CrateTypes.ORDER, id) then
			bad(id .. " is missing from ORDER")
		end
	end
	for id, arch in CrateTypes.ARCHETYPES do
		local done = CrateTypes.itemPose(arch, 1)
		if
			not near(done.lift, 1)
			or not near(done.yaw, 0)
			or not near(done.pitch, 0)
			or not near(done.scale, 1)
			or not near(done.fade, 0)
			or not near(done.orbit[1], 0)
			or not near(done.orbit[3], 0)
		then
			bad("archetype " .. id .. " does not end on the anchor, facing the camera, shown")
		end
		local start = CrateTypes.itemPose(arch, 0)
		if not near(start.lift, 0) or not near(start.fade, 1) or start.scale <= 0 then
			bad("archetype " .. id .. " does not start hidden in the glow")
		end
	end
	return out
end

return table.freeze(CrateTypes)
