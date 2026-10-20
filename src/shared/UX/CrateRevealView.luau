--!strict
-- The physical crate reveal's pure model (Presentation/Crate/CrateReveal draws it). A crate is not a
-- slot machine, an egg or a toast: the player is taken into a small room, a crooked WARDROBE TRUNK
-- is approached, its wax seal cracks, the padlock drops, the lid heaves open on its hinge, amber
-- light swells and the cosmetic RISES out of it. Then its name, one plain label, the OWNED stamp and
-- two actions (EQUIP, CLOSE). This module is the data and the rules of that scene, with no engine
-- types, so they are headless-tested:
--
--   beats       the story, with absolute times for a mode (full | reduced). Reduced Motion keeps every
--               beat's END STATE and drops all travel: no camera move, the trunk already open, the
--               end state in well under a second. SKIP jumps any running reveal to the same end state.
--   result      what the server's `store.openCrate` answer plus the catalog row become on screen: the
--               name, ONE label (kind and scope, never a rarity tier: the rules doc defines none),
--               the OWNED stamp and the duplicate-protection disclosure.
--   disclosure  the plain-words lines the rules require ("Items you already own are skipped", the pool
--               size, the manifest version), built from Meta/Crate.odds so the words are the odds.
--   actions     EQUIP (EQUIPPED once worn) and CLOSE.
--   kit         the contract with the Blender kit (assets/crate/crate_kit.json): piece, part and
--               anchor names and the suggested cameras. The TEMP greybox and the uploaded
--               ReplicatedStorage.CrateKit answer to the same names.
--   problems    the contract the beats and copy must keep (checked by the spec).
--
-- Rules it keeps (docs/design/CRATE_AND_COSMETICS_RULES.md): cosmetics only, owned items are never
-- rolled, no pity or streak copy, no limited-time urgency, no rarity words, no casino language.
-- Audio: every cue named here is an existing Shared/Audio/SoundRegistry cue; the silent ones (no
-- approved master yet) are listed in docs/design/CRATE_REVEAL.md.

export type Vec = { number }

export type Pose = { pos: Vec, look: Vec, fov: number }

export type Beat = {
	id: string,
	at: number, -- seconds from the start
	seconds: number, -- how long it runs
	cue: string?, -- the SoundRegistry cue it plays, if any
	material: string?, -- the Ink Snap material vocabulary it borrows (WOOD_HEAVY, CANDLE_WAKE, STAMP_HIT)
	text: string?, -- screen text the beat shows (name, stamp, actions)
}

export type Mode = "full" | "reduced"

export type Plan = { action: "play" | "skip", mode: Mode?, reason: string? }

export type Action = { id: string, label: string, primary: boolean, enabled: boolean }

export type Odds = {
	manifestVersion: number?,
	priceCoins: number?,
	pool: number?,
	skippedOwned: number?,
}

export type ItemRow = {
	id: string?,
	kind: string?,
	displayName: string?,
	scopeLabel: string?,
	monsterId: string?,
	previewRef: string?, -- an identity item's "style:<key>" (its real treatment on the reveal)
}

-- What a caller hands to CrateReveal.play (all but `itemId` optional).
export type Input = {
	itemId: string,
	item: ItemRow?, -- the `store.catalog` row of the item (name, kind, scope label)
	odds: Odds?, -- the disclosed odds the player saw before opening (Meta/Crate.odds)
	replay: boolean?, -- the answer was a replay of an earlier opening
	equipped: boolean?, -- already worn
	monsterId: string?, -- the monster the player wears (the target of a universal item's EQUIP)
	-- The crate the reveal shows (UX/CrateTypes: "wardrobe", "curio", "monster", "parcel",
	-- "seasonal"). Presentation only: it never changes what was rolled. Unknown or nil: the default.
	crateType: string?,
}

export type Result = {
	itemId: string,
	name: string, -- "VELVET MOTH"
	kind: string, -- "SKIN"
	scope: string, -- "VAMPIRE ONLY" (may be empty)
	label: string, -- "SKIN · VAMPIRE ONLY": the ONE label (never a rarity)
	stamp: string, -- "OWNED"
	disclosure: { string },
	equip: EquipRequest?, -- the `store.equip` request EQUIP sends; nil when nothing can be worn
	equipped: boolean,
}

export type EquipRequest = { slot: string, itemId: string, monsterId: string? }

local CrateRevealView = {}

CrateRevealView.REDUCED_FADE = 0.12 -- = MotionPolicy.REDUCED_FADE
CrateRevealView.REDUCED_SETTLE = 0.45 -- seconds before the actions of a Reduced Motion reveal
CrateRevealView.REDUCED_MAX = 1.0 -- a Reduced Motion reveal reaches its end state inside this
CrateRevealView.SKIP_LABEL = "SKIP"
CrateRevealView.STAMP = "OWNED"
CrateRevealView.TITLE = "THE WARDROBE TRUNK"

-- The beats every reveal has, in story order.
CrateRevealView.REQUIRED_BEATS = table.freeze({
	"approach",
	"sealCrack",
	"lockDrop",
	"lidHeave",
	"glow",
	"stageCut",
	"itemRises",
	"name",
	"ownedStamp",
	"actions",
})

-- Existing SoundRegistry cues. Silent ones have no approved master yet (see CRATE_REVEAL.md).
CrateRevealView.CUES = table.freeze({
	sealCrack = "UI_Paper_Open",
	lockDrop = "Crate_Latch", -- rattle, shackle release, the lock landing on the rug
	lidHeave = "Crate_LidOpen", -- the hinge creak rising with the lid, the knock at its stop
	glow = "Mastery_CandleLit", -- the approved candle-lighting cue
	itemRises = "Yard_Bell", -- the approved low bell toll
	name = "UI_Paper_Open",
	stamp = "UI_Stamp", -- played by Motion.stamp itself
	actions = "UI_Success",
})

-- The silent cues and the master each still needs (docs/design/CRATE_REVEAL.md).
CrateRevealView.CUE_GAPS = table.freeze({} :: { [string]: string })

-- The pieces that move on their own (the stage must give each its own tween).
CrateRevealView.MOVERS = table.freeze({
	"camera",
	"sealL",
	"sealR",
	"lock",
	"lid",
	"seamGlow",
	"glow",
	"item",
	"candles",
	"dust",
})

-- Words that must never be the presentation. Purchase words (the unlock reveal's rule), casino
-- words (no slot machine), and rarity words (the rules doc defines no tiers).
CrateRevealView.BANNED_COPY = table.freeze({
	"purchase",
	"purchased",
	"successful",
	"success",
	"spin",
	"jackpot",
	"lucky",
	"winner",
	"you win",
	"prize",
	"casino",
	"loot",
	"egg",
	"common",
	"uncommon",
	"rare",
	"epic",
	"legendary",
	"mythic",
	"pity",
	"streak",
	"limited",
	"hurry",
})

-- The kit contract (assets/crate/crate_kit.json; tools/blender/crate/trunk.py) ---------------------

CrateRevealView.KIT_FOLDER = "CrateKit" -- ReplicatedStorage.CrateKit once the Blender kit is imported
CrateRevealView.KIT_PIECE = "CRATE_Trunk"
CrateRevealView.KIT_PARTS = table.freeze({
	body = "CRATE_Trunk",
	lid = "CRATE_Trunk_Lid",
	lock = "CRATE_Trunk_Lock",
	sealL = "CRATE_Trunk_SealL",
	sealR = "CRATE_Trunk_SealR",
	glow = "CRATE_Trunk_Glow",
	seamGlow = "CRATE_Trunk_SeamGlow",
	candles = "CRATE_Trunk_Candles",
	flames = "CRATE_Trunk_Flames",
} :: { [string]: string })
CrateRevealView.KIT_ANCHORS = table.freeze({
	"ItemAnchor",
	"GlowCentre",
	"LidHinge",
	"LockHang",
	"SealCentre",
	"FloorFront",
})
CrateRevealView.LID_OPEN_DEG = 108 -- rotate the lid about its own local X by +this to open it

local function v(x: number, y: number, z: number): Vec
	return table.freeze({ x, y, z })
end

-- The anchors in Roblox space from the trunk's pivot (the same numbers as the manifest's `anchors`;
-- tools/tests/ui-static-checks.mjs keeps them equal). The TEMP greybox uses them as they are; the
-- authored kit is placed so its own parts land on them.
CrateRevealView.KIT_ANCHOR_POS = table.freeze({
	ItemAnchor = v(0, 5.42, -0.35),
	GlowCentre = v(0, 2.88, 0),
	LidHinge = v(0, 3.22, 2.15),
	LockHang = v(0, 2.8, -2.54),
	SealCentre = v(0, 3.1, -2.7),
	FloorFront = v(0, 0, -3.6),
} :: { [string]: Vec })

local function pose(pos: Vec, look: Vec, fov: number): Pose
	return table.freeze({ pos = pos, look = look, fov = fov })
end

-- Suggested cameras in the trunk's space (its pivot is the middle of the body's footprint on the
-- floor; the camera side is -Z). The same numbers are written into the kit contract.
CrateRevealView.CAMERAS = table.freeze({
	main = table.freeze({
		approach = pose(v(5.5, 4.6, -19.0), v(0.0, 2.6, 0.0), 48),
		hero = pose(v(2.4, 4.9, -12.0), v(0.0, 3.2, 0.0), 40),
		reveal = pose(v(1.0, 6.0, -11.0), v(0.0, 5.2, 0.0), 40),
	} :: { [string]: Pose }),
	phone = table.freeze({
		approach = pose(v(5.8, 5.4, -22.0), v(0.0, 3.2, 0.0), 50),
		hero = pose(v(2.2, 6.2, -15.5), v(0.0, 3.8, 0.0), 44),
		-- Phone: the words take the lower half, so the risen item is framed in the upper half
		-- (Studio iPhone review: the title covered the card).
		reveal = pose(v(0.8, 6.0, -17.0), v(0.0, 3.9, 0.0), 44),
	} :: { [string]: Pose }),
})

-- The beats ------------------------------------------------------------------------------------

local function beats(): { Beat }
	return table.freeze({
		{ id = "approach", at = 0.0, seconds = 1.1 },
		{
			id = "sealCrack",
			at = 1.1,
			seconds = 0.45,
			cue = CrateRevealView.CUES.sealCrack,
			material = "STAMP_HIT",
		},
		{
			id = "lockDrop",
			at = 1.55,
			seconds = 0.65,
			cue = CrateRevealView.CUES.lockDrop,
			material = "WOOD_HEAVY",
		},
		{
			id = "lidHeave",
			at = 2.2,
			seconds = 1.1,
			cue = CrateRevealView.CUES.lidHeave,
			material = "WOOD_HEAVY",
		},
		{
			id = "glow",
			at = 2.7,
			seconds = 0.9,
			cue = CrateRevealView.CUES.glow,
			material = "CANDLE_WAKE",
		},
		-- The stage cut: a held breath between the lid and the item. The room dims a touch while the
		-- glow keeps swelling, then the item beat lands on the return. Restrained: light only, no
		-- camera move, no cue (the silence is the point); Reduced Motion skips straight to the end.
		{ id = "stageCut", at = 3.3, seconds = 0.5, material = "CANDLE_WAKE" },
		{
			id = "itemRises",
			at = 3.8,
			seconds = 1.3,
			cue = CrateRevealView.CUES.itemRises,
			material = "PAPER_SETTLE",
		},
		{
			id = "name",
			at = 4.95,
			seconds = 0.45,
			cue = CrateRevealView.CUES.name,
			material = "PAPER_SETTLE",
		},
		{
			id = "ownedStamp",
			at = 5.45,
			seconds = 0.3,
			cue = CrateRevealView.CUES.stamp,
			material = "STAMP_HIT",
			text = CrateRevealView.STAMP,
		},
		{ id = "actions", at = 5.85, seconds = 0.4, cue = CrateRevealView.CUES.actions },
	}) :: any
end

local BEATS: { Beat } = beats()

function CrateRevealView.beat(id: string, list: { Beat }?): Beat?
	for _, beat in list or BEATS do
		if beat.id == id then
			return beat
		end
	end
	return nil
end

-- The total length of a mode, seconds (the moment the actions are ready).
function CrateRevealView.duration(mode: Mode): number
	if mode == "reduced" then
		return CrateRevealView.REDUCED_SETTLE + CrateRevealView.REDUCED_FADE
	end
	local last = BEATS[#BEATS]
	return last.at + last.seconds
end

-- The beats for a mode. Full: the authored times. Reduced Motion: every beat's end state is kept
-- but nothing travels: the open trunk fades in with the item already risen, then the name, the
-- OWNED stamp and the actions fade in one after another.
function CrateRevealView.timeline(mode: Mode): { Beat }
	if mode == "full" then
		return BEATS
	end
	local fade = CrateRevealView.REDUCED_FADE
	local out: { Beat } = {}
	for _, beat in BEATS do
		local at = 0
		if beat.id == "name" then
			at = fade
		elseif beat.id == "ownedStamp" then
			at = fade * 2
		elseif beat.id == "actions" then
			at = CrateRevealView.REDUCED_SETTLE
		end
		table.insert(out, {
			id = beat.id,
			at = at,
			seconds = fade,
			cue = nil,
			material = nil,
			text = beat.text,
		})
	end
	return out
end

-- The end state both modes reach (the stage is put there at once under Reduced Motion and Skip).
function CrateRevealView.final(): { [string]: any }
	return {
		sealCracked = true,
		lockDropped = true,
		lidOpenDegrees = CrateRevealView.LID_OPEN_DEG,
		glow = true,
		itemRisen = true,
		cameraPose = "reveal",
		stamp = CrateRevealView.STAMP,
		actions = true,
	}
end

-- The camera: full mode dollies approach -> hero (during the approach) -> reveal (while the item
-- rises); Reduced Motion (or the player's reduced camera motion) has NO travel: one static pose.
export type CameraPlan = {
	travel: boolean,
	poses: { string }, -- the pose keys in order
	moves: { { to: string, at: number, seconds: number } },
}

function CrateRevealView.cameraPlan(mode: Mode, reducedCamera: boolean): CameraPlan
	if mode == "reduced" or reducedCamera then
		return { travel = false, poses = { "reveal" }, moves = {} }
	end
	local lid = CrateRevealView.beat("lidHeave") :: Beat
	local item = CrateRevealView.beat("itemRises") :: Beat
	return {
		travel = true,
		poses = { "approach", "hero", "reveal" },
		moves = {
			{ to = "hero", at = 0, seconds = (CrateRevealView.beat("approach") :: Beat).seconds },
			{ to = "reveal", at = lid.at + 0.5, seconds = item.at + item.seconds - (lid.at + 0.5) },
		},
	}
end

-- The pose set for the viewport: phone (compact) or main.
function CrateRevealView.poses(compact: boolean): { [string]: Pose }
	return if compact then CrateRevealView.CAMERAS.phone else CrateRevealView.CAMERAS.main
end

-- Memory of which reveals were shown ----------------------------------------------------------

export type Memory = { seen: { [string]: boolean }, playing: boolean }

function CrateRevealView.newMemory(): Memory
	return { seen = {}, playing = false }
end

-- What a play request does. The first view of an item plays (reduced under Reduced Motion); once
-- seen it is skipped (a replayed answer after a reconnect never re-plays) unless `force`; and
-- nothing starts while another reveal is playing.
function CrateRevealView.plan(
	memory: Memory,
	itemId: string,
	reducedMotion: boolean,
	force: boolean?
): Plan
	if typeof(itemId) ~= "string" or itemId == "" then
		return { action = "skip", reason = "noItem" }
	end
	if memory.playing then
		return { action = "skip", reason = "busy" }
	end
	if memory.seen[itemId] and force ~= true then
		return { action = "skip", reason = "seen" }
	end
	return { action = "play", mode = if reducedMotion then "reduced" else "full" }
end

function CrateRevealView.begin(memory: Memory, itemId: string)
	memory.playing = true
	memory.seen[itemId] = true
end

function CrateRevealView.finish(memory: Memory)
	memory.playing = false
end

-- Skip: allowed from the first frame until the actions are shown (after that there is nothing left
-- to skip). It always lands on `final()`.
function CrateRevealView.canSkip(actionsShown: boolean): boolean
	return not actionsShown
end

-- Copy ------------------------------------------------------------------------------------------

local KIND_LABELS: { [string]: string } = {
	skin = "SKIN",
	inkwork = "INKWORK",
	socialIdle = "HUB IDLE",
	selectAnim = "SELECT ANIMATION",
	readyAnim = "READY ANIMATION",
	resultPose = "RESULT POSE",
	emote = "EMOTE",
	abilityVfx = "ABILITY EFFECT",
	stamp = "STAMP",
	nameplate = "NAMEPLATE",
	title = "TITLE",
	badge = "BADGE",
	banner = "BANNER",
}

function CrateRevealView.kindLabel(kind: string?): string
	return (kind and KIND_LABELS[kind]) or "COSMETIC"
end

local function prettify(id: string): string
	local text = string.gsub(id, "_", " ")
	return string.upper(text)
end

-- The profile-slot kinds (equipped on the player, not on a monster).
local PROFILE_KINDS: { [string]: boolean } = {
	nameplate = true,
	title = true,
	badge = true,
	banner = true,
}

-- The `store.equip` request EQUIP sends for an item, or nil when nothing can be worn (a Mastery-only
-- stamp, or a universal monster item with no monster to put it on). The server validates all of it.
function CrateRevealView.equipRequest(
	item: ItemRow?,
	itemId: string,
	wornMonster: string?
): EquipRequest?
	if item == nil or item.kind == nil or item.kind == "stamp" then
		return nil
	end
	local kind = item.kind
	if PROFILE_KINDS[kind] then
		return { slot = kind, itemId = itemId, monsterId = nil }
	end
	local monster = item.monsterId or wornMonster
	if monster == nil then
		return nil
	end
	-- Emotes sit in numbered slots; the first is the one a crate item takes.
	local slot = if kind == "emote" then "emote1" else kind
	return { slot = slot, itemId = itemId, monsterId = monster }
end

local function plural(count: number, one: string, many: string): string
	return if count == 1 then one else many
end

-- The duplicate-protection disclosure the rules require, in plain words, from the same odds the
-- screen shows before opening. The first line is always there.
function CrateRevealView.disclosure(odds: Odds?): { string }
	local lines = { "Items you already own are skipped." }
	if odds == nil then
		return lines
	end
	local pool = odds.pool
	if pool ~= nil and pool > 0 then
		table.insert(
			lines,
			string.format(
				"It chose from %d %s you did not own yet. Each was equally likely.",
				pool,
				plural(pool, "item", "items")
			)
		)
	end
	local skipped = odds.skippedOwned
	if skipped ~= nil and skipped > 0 then
		table.insert(
			lines,
			string.format(
				"%d you already own %s left out.",
				skipped,
				plural(skipped, "was", "were")
			)
		)
	end
	if odds.manifestVersion ~= nil then
		table.insert(lines, string.format("Odds list v%d.", odds.manifestVersion))
	end
	return lines
end

-- The line a full-pool player sees where an opening is impossible (the shop shows it; the reveal
-- never plays then).
CrateRevealView.NOTHING_LEFT = "You own everything this crate can give you."

-- What a play request becomes on screen.
function CrateRevealView.result(input: Input): Result
	local item = input.item
	local name = if item
			and item.displayName
			and item.displayName ~= ""
		then string.upper(item.displayName)
		else prettify(input.itemId)
	local kind = CrateRevealView.kindLabel(if item then item.kind else nil)
	local scope = if item and item.scopeLabel then string.upper(item.scopeLabel) else ""
	local label = if scope ~= "" then kind .. " · " .. scope else kind
	return {
		itemId = input.itemId,
		name = name,
		kind = kind,
		scope = scope,
		label = label,
		stamp = CrateRevealView.STAMP,
		disclosure = CrateRevealView.disclosure(input.odds),
		equip = CrateRevealView.equipRequest(item, input.itemId, input.monsterId),
		equipped = input.equipped == true,
	}
end

-- Actions -------------------------------------------------------------------------------------

-- EQUIP (EQUIPPED, disabled, once worn) and CLOSE. When nothing can be worn CLOSE is the one action.
-- No other button exists on the reveal (SKIP during the sequence is not an action of the finished
-- scene).
function CrateRevealView.actions(canEquip: boolean, equipped: boolean): { Action }
	if not canEquip then
		return { { id = "close", label = "CLOSE", primary = true, enabled = true } }
	end
	return {
		{
			id = if equipped then "equipped" else "equip",
			label = if equipped then "EQUIPPED" else "EQUIP",
			primary = true,
			enabled = not equipped,
		},
		{ id = "close", label = "CLOSE", primary = false, enabled = true },
	}
end

-- Controller focus: SKIP while it runs; then the primary action, then CLOSE. B closes (skips first
-- while running).
CrateRevealView.FOCUS_ORDER = table.freeze({ "skip", "primary", "close" })

-- Contract ------------------------------------------------------------------------------------

-- The banned word `text` says, if any (UX/CrateTypes checks its titles with it).
function CrateRevealView.bannedWord(text: string): string?
	local lower = string.lower(text)
	for _, word in CrateRevealView.BANNED_COPY do
		-- Whole words only ("rare" must not match "rarely" is fine, but "egg" must not match "legged").
		if string.find(lower, "%f[%a]" .. word .. "%f[%A]") then
			return word
		end
	end
	return nil
end

-- Every way the data breaks the contract (empty when it keeps it).
function CrateRevealView.problems(sample: Result?): { string }
	local out: { string } = {}
	local function bad(message: string)
		table.insert(out, message)
	end
	local previous = -1
	local byId: { [string]: Beat } = {}
	for _, beat in BEATS do
		byId[beat.id] = beat
		if beat.at < previous then
			bad("beat " .. beat.id .. " starts before the one before it")
		end
		previous = beat.at
		if beat.seconds <= 0 then
			bad("beat " .. beat.id .. " has no duration")
		end
	end
	for index, id in CrateRevealView.REQUIRED_BEATS do
		if not byId[id] then
			bad("missing beat " .. id)
		elseif index > 1 then
			local before = byId[CrateRevealView.REQUIRED_BEATS[index - 1]]
			if before and byId[id].at < before.at then
				bad("beat " .. id .. " comes before " .. before.id)
			end
		end
	end
	local crack, lock, lid, glow, item =
		byId.sealCrack, byId.lockDrop, byId.lidHeave, byId.glow, byId.itemRises
	if crack and lock and crack.at + crack.seconds > lock.at + 1e-6 then
		bad("the seal must finish cracking before the lock drops")
	end
	if lock and lid and lock.at + lock.seconds > lid.at + 1e-6 then
		bad("the lock must finish dropping before the lid heaves")
	end
	if lid and glow and glow.at < lid.at then
		bad("the glow cannot start before the lid begins to move")
	end
	if glow and item and item.at < glow.at then
		bad("the item cannot rise before the glow starts")
	end
	local cut = byId.stageCut
	if cut and lid and item and (cut.at < lid.at or cut.at + cut.seconds > item.at + 1e-6) then
		bad("the stage cut sits between the lid and the item beat")
	end
	if CrateRevealView.duration("reduced") >= CrateRevealView.REDUCED_MAX then
		bad("Reduced Motion must reach its end state in under a second")
	end
	for _, texts in
		{
			{ CrateRevealView.TITLE, CrateRevealView.STAMP, CrateRevealView.NOTHING_LEFT },
			CrateRevealView.disclosure({ manifestVersion = 1, pool = 12, skippedOwned = 3 }),
			{ KIND_LABELS.skin, KIND_LABELS.emote, KIND_LABELS.abilityVfx, KIND_LABELS.socialIdle },
		}
	do
		for _, text in texts do
			local word = CrateRevealView.bannedWord(text)
			if word then
				bad("copy says '" .. word .. "': " .. text)
			end
		end
	end
	for _, action in CrateRevealView.actions(true, false) do
		local word = CrateRevealView.bannedWord(action.label)
		if word then
			bad("action copy says '" .. word .. "'")
		end
	end
	if sample then
		local word = CrateRevealView.bannedWord(sample.label)
		if word then
			bad("the label says '" .. word .. "' (no rarity, no casino words)")
		end
	end
	return out
end

return table.freeze(CrateRevealView)
