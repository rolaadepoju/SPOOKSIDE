--!strict
-- The physical monster unlock reveal's pure model (Presentation/Unlock/MonsterUnlockReveal draws
-- it). A new monster is not announced by a toast or a "purchased" line: the player is taken into a
-- small 3D room, a lock lets go, candles wake, a heavy door opens on light, a backlit silhouette
-- steps into it, the camera pushes in, and the monster plays one trait of its own. This module is
-- the data and the rules of that scene, with no engine types, so they are headless-tested:
--
--   profile     one record per monster: its words, the door and light it gets, the camera, the
--               clips it plays, the timeline of beats and its personality values. Every monster
--               shares the structure and the default choreography; the Vampire overrides the
--               values that make it itself (a slow, sleepy, stooped entrance; a capelet flick; the
--               bats and the candles answer it).
--   timeline    the beats with absolute times for a mode (full | reduced). Reduced Motion keeps
--               every beat's END STATE and drops the travel: no camera move, short fades only.
--   plan        what a play request does: the first view plays (full, or reduced under Reduced
--               Motion); a monster already seen this session is skipped.
--   actions     EQUIP (or VIEW IN LOCKER once worn) and CLOSE.
--   final       the one end state both modes reach.
--   problems    the contract a profile must keep (checked by the spec for every monster).
--
-- Audio: every cue named here is an existing Shared/Audio/SoundRegistry cue. Where the registry
-- has no approved master yet the cue is silent by design and the gap is listed in
-- docs/audio/AUDIO_RUNTIME.md (the Vampire reveal section).

local MonsterCatalog = require(script.Parent.Parent.Catalog.MonsterCatalog)

export type Vec = { number }

export type Pose = {
	pos: Vec, -- camera position, relative to the door's ground centre (+Z is into the room)
	look: Vec, -- the point it looks at, same space
	fov: number,
}

export type Beat = {
	id: string,
	at: number, -- seconds from the start
	seconds: number, -- how long it runs
	cue: string?, -- the SoundRegistry cue it plays, if any
	material: string?, -- the Ink Snap material vocabulary it borrows (WOOD_HEAVY, CANDLE_WAKE)
}

export type Personality = {
	-- The entrance: how long the silhouette takes to straighten from its stoop, and how far
	-- (degrees of forward lean) it starts.
	entrance: { seconds: number, leanDegrees: number, dropStuds: number },
	-- Heavy, sleepy eyes: the beats of the hold before it moves (the clip carries the lids; this
	-- is the pause that makes it read as unhurried).
	sleepyHold: number,
	-- The capelet flick: the short burst flourish and the small twist of the whole figure.
	flick: { at: number, seconds: number, twistDegrees: number },
	-- The bats stir above the door and the candle flames dip toward the figure.
	bats: { count: number, startAt: number, seconds: number, rise: number },
	candleLean: { dip: number, seconds: number },
}

export type Profile = {
	monsterId: string,
	name: string, -- "VAMPIRE"
	epithet: string, -- "THE VELVET FLICKER"
	title: string, -- "VAMPIRE · THE VELVET FLICKER"
	lettering: string?, -- the display lettering entry for the name, when one is drawn
	door: {
		asset: string, -- the YardKit door the stage clones (UnlockKit); a stand-in until art
		leafTint: Vec?, -- the TEMP leaf colour when no kit door exists
		swingDegrees: number,
		spill: Vec, -- the colour of the light leaking out
	},
	candles: { count: number, interval: number },
	light: {
		silhouette: Vec, -- the viewport tint that turns the figure into a silhouette
		lit: Vec, -- the tint at the end
		ambientDark: Vec,
		ambientLit: Vec,
	},
	camera: { wide: Pose, push: Pose, pushSeconds: number },
	-- Clip roles -> the profile clip each plays. `reveal` is a hook: when the monster's profile
	-- gains a dedicated Reveal clip the stage plays it instead of idle + the flourish.
	clips: {
		hold: string,
		flourish: string?,
		reveal: string,
		fallbackHold: string?,
		fallbackFlourish: string?,
	},
	personality: Personality,
	beats: { Beat },
}

export type Mode = "full" | "reduced"

export type Plan = { action: "play" | "skip", mode: Mode?, reason: string? }

export type Action = { id: string, label: string, primary: boolean }

local MonsterUnlockView = {}

MonsterUnlockView.REDUCED_FADE = 0.12 -- = MotionPolicy.REDUCED_FADE
MonsterUnlockView.REDUCED_SETTLE = 0.45 -- seconds before the actions of a Reduced Motion reveal

-- The beats every profile must have, in order.
MonsterUnlockView.REQUIRED_BEATS = table.freeze({
	"handoff",
	"lockRelease",
	"candlesWake",
	"doorOpen",
	"silhouette",
	"cameraPush",
	"personality",
	"title",
	"ownedStamp",
	"actions",
})

-- The layers the stage must populate (depth), and the pieces that move on their own.
MonsterUnlockView.LAYERS = table.freeze({ "foreground", "midground", "background" })
MonsterUnlockView.MOVERS = table.freeze({
	"lockBar",
	"bolts",
	"candleFlames",
	"doorLeaf",
	"lightSpill",
	"bats",
	"dust",
	"camera",
	"figure",
})

-- Words that must never be the presentation (the owner's rule: no "PURCHASE SUCCESSFUL").
MonsterUnlockView.BANNED_COPY = table.freeze({ "purchase", "purchased", "successful", "success" })

-- Existing, approved SoundRegistry cues, and the gaps the registry still has.
MonsterUnlockView.CUES = table.freeze({
	lockRelease = "Yard_DoorWake", -- silent: no door master recorded yet
	candle = "Mastery_CandleLit", -- the approved candle-lighting cue
	doorOpen = "Yard_DoorOpen", -- the unlock sting (a music-box sparkle on the Curl)
	silhouette = "Yard_Bell", -- the approved low bell toll
	flourish = "Ability_Werewolf", -- the sharp air rush Bat Burst already reuses
	title = "UI_Paper_Open",
	stamp = "UI_Stamp", -- played by Motion.stamp itself
	actions = "Roster_Unlock",
})

-- Cues that are silent today for lack of an approved master (documented, not hidden).
MonsterUnlockView.CUE_GAPS = table.freeze({
	Yard_DoorWake = "lock release: a door/latch master",
	Yard_DoorOpen = "the unlock sting (SS_Unlock_Sting) until it is uploaded",
})

local function beats(list: { Beat }): { Beat }
	for _, beat in list do
		table.freeze(beat)
	end
	return table.freeze(list)
end

-- The default choreography (full motion). Times are seconds from the start of the reveal.
local function defaultBeats(candles: number, interval: number): { Beat }
	local wakeStart = 1.5
	local wakeEnd = wakeStart + (candles - 1) * interval + 0.3
	local doorAt = wakeEnd + 0.4
	return beats({
		{ id = "handoff", at = 0, seconds = 0.6 },
		{
			id = "lockRelease",
			at = 0.7,
			seconds = 0.7,
			cue = MonsterUnlockView.CUES.lockRelease,
		},
		{
			id = "candlesWake",
			at = wakeStart,
			seconds = wakeEnd - wakeStart,
			cue = MonsterUnlockView.CUES.candle,
			material = "CANDLE_WAKE",
		},
		{
			id = "doorOpen",
			at = doorAt,
			seconds = 1.7,
			cue = MonsterUnlockView.CUES.doorOpen,
			material = "WOOD_HEAVY",
		},
		{
			id = "silhouette",
			at = doorAt + 1.2,
			seconds = 0.9,
			cue = MonsterUnlockView.CUES.silhouette,
		},
		{ id = "cameraPush", at = doorAt + 1.9, seconds = 2.2 },
		{ id = "personality", at = doorAt + 3.4, seconds = 2.4 },
		{
			id = "title",
			at = doorAt + 5.0,
			seconds = 0.5,
			cue = MonsterUnlockView.CUES.title,
		},
		{
			id = "ownedStamp",
			at = doorAt + 5.7,
			seconds = 0.3,
			cue = MonsterUnlockView.CUES.stamp,
		},
		{
			id = "actions",
			at = doorAt + 6.3,
			seconds = 0.4,
			cue = MonsterUnlockView.CUES.actions,
		},
	})
end

local function v(x: number, y: number, z: number): Vec
	return table.freeze({ x, y, z })
end

-- Camera poses are relative to the door's ground centre; the room runs +Z. The door opening is
-- 4.6 x 7.0 studs (assets/yard/doors.json).
local DEFAULT_CAMERA = table.freeze({
	wide = table.freeze({ pos = v(3.2, 4.4, -17), look = v(0, 3.4, 0), fov = 52 }),
	push = table.freeze({ pos = v(0.5, 3.9, -8.2), look = v(0, 3.5, 3.0), fov = 40 }),
	pushSeconds = 2.2,
})

local DEFAULT_PERSONALITY: Personality = table.freeze({
	entrance = table.freeze({ seconds = 0.9, leanDegrees = 8, dropStuds = 0.15 }),
	sleepyHold = 0.4,
	flick = table.freeze({ at = 0.9, seconds = 1.0, twistDegrees = 5 }),
	bats = table.freeze({ count = 0, startAt = 0.9, seconds = 1.2, rise = 1.5 }),
	candleLean = table.freeze({ dip = 0.8, seconds = 0.8 }),
}) :: any

-- The values that make the Vampire itself. A heavy-lidded, aristocratic creature is never in a
-- hurry: the entrance is slow and begins already stooped, the pause before it moves is long, the
-- capelet flick is one small, deliberate sweep rather than a pop, and the room answers it quietly
-- (bats shift above the lintel, the candle flames dip toward it).
local VAMPIRE: { [string]: any } = {
	door = table.freeze({
		-- The Vampire's own door (Blender, RolaWorks; ServerStorage.UnlockDoors). Its bat-wing
		-- lintel reads mirrored from the Blender render (the import kept Blender's X); cosmetic.
		asset = "YARD_Door_Vampire",
		leafTint = v(52, 30, 66), -- plum, for the TEMP leaf only
		swingDegrees = 96,
		spill = v(255, 168, 92), -- the same candle amber as every Yard door
	}),
	candles = table.freeze({ count = 5, interval = 0.3 }),
	light = table.freeze({
		silhouette = v(34, 26, 44),
		lit = v(255, 255, 255),
		ambientDark = v(10, 8, 16),
		ambientLit = v(86, 70, 92),
	}),
	camera = table.freeze({
		wide = table.freeze({ pos = v(3.4, 4.6, -17.5), look = v(0, 3.6, 0), fov = 52 }),
		push = table.freeze({ pos = v(0.4, 4.0, -8.6), look = v(0, 3.7, 3.2), fov = 38 }),
		pushSeconds = 2.4,
	}),
	-- Select is the stooped aristocratic loop; Mastery the reaction flourish. The stage falls back
	-- to idle / burst if a clip is absent, and prefers `reveal` once that clip exists.
	clips = table.freeze({
		hold = "select",
		flourish = "mastery",
		reveal = "reveal",
		fallbackHold = "idle",
		fallbackFlourish = "burst",
	}),
	personality = table.freeze({
		entrance = table.freeze({ seconds = 1.5, leanDegrees = 14, dropStuds = 0.3 }),
		sleepyHold = 1.1,
		flick = table.freeze({ at = 1.2, seconds = 1.1, twistDegrees = 7 }),
		bats = table.freeze({ count = 3, startAt = 1.2, seconds = 1.5, rise = 1.8 }),
		candleLean = table.freeze({ dip = 0.7, seconds = 0.9 }),
	}),
}

local OVERRIDES: { [string]: { [string]: any } } = { vampire = VAMPIRE }

local DEFAULT_DOOR = table.freeze({
	asset = "YARD_Door_Witch",
	leafTint = v(60, 44, 36),
	swingDegrees = 96,
	spill = v(255, 168, 92),
})
local DEFAULT_LIGHT = table.freeze({
	silhouette = v(40, 34, 40),
	lit = v(255, 255, 255),
	ambientDark = v(12, 10, 14),
	ambientLit = v(92, 80, 86),
})

local cache: { [string]: Profile } = {}

local function upper(text: string): string
	return string.upper(text)
end

-- The reveal profile for a monster, or nil for an unknown id. Monsters without overrides get the
-- shared default choreography (door, light, camera, timing) with their own name and title.
function MonsterUnlockView.profile(monsterId: string): Profile?
	local cached = cache[monsterId]
	if cached then
		return cached
	end
	local def = MonsterCatalog.get(monsterId)
	if not def then
		return nil
	end
	local o: { [string]: any } = OVERRIDES[monsterId] or {}
	local candles = o.candles or table.freeze({ count = 4, interval = 0.34 })
	local name = upper(def.displayName)
	local epithet = upper(def.title)
	local lettering = "monster_" .. monsterId
	local profile: Profile = {
		monsterId = monsterId,
		name = name,
		epithet = epithet,
		title = name .. " · " .. epithet,
		lettering = lettering,
		door = o.door or DEFAULT_DOOR,
		candles = candles,
		light = o.light or DEFAULT_LIGHT,
		camera = o.camera or DEFAULT_CAMERA,
		clips = o.clips or table.freeze({ hold = "idle", flourish = nil, reveal = "reveal" }),
		personality = o.personality or DEFAULT_PERSONALITY,
		beats = defaultBeats(candles.count, candles.interval),
	}
	table.freeze(profile)
	cache[monsterId] = profile
	return profile
end

-- The beat named `id`, or nil.
function MonsterUnlockView.beat(profile: Profile, id: string): Beat?
	for _, beat in profile.beats do
		if beat.id == id then
			return beat
		end
	end
	return nil
end

-- The total length of a mode, seconds (the moment the actions are ready).
function MonsterUnlockView.duration(profile: Profile, mode: Mode): number
	if mode == "reduced" then
		return MonsterUnlockView.REDUCED_SETTLE + MonsterUnlockView.REDUCED_FADE
	end
	local last = profile.beats[#profile.beats]
	return last.at + last.seconds
end

-- The beats for a mode. Full: the authored times. Reduced Motion: every beat's end state is kept
-- but nothing travels: the stage fades in with its final state, then the title, the OWNED stamp
-- and the actions fade in one after another. Candles and the door are already in their end state.
function MonsterUnlockView.timeline(profile: Profile, mode: Mode): { Beat }
	if mode == "full" then
		return profile.beats
	end
	local fade = MonsterUnlockView.REDUCED_FADE
	local out: { Beat } = {}
	for _, beat in profile.beats do
		local at = 0
		if beat.id == "title" then
			at = fade
		elseif beat.id == "ownedStamp" then
			at = fade * 2
		elseif beat.id == "actions" then
			at = MonsterUnlockView.REDUCED_SETTLE
		end
		table.insert(out, { id = beat.id, at = at, seconds = fade, cue = nil, material = nil })
	end
	return out
end

-- The end state both modes reach (the stage is put there at once under Reduced Motion).
function MonsterUnlockView.final(profile: Profile): { [string]: any }
	return {
		lockReleased = true,
		candlesLit = profile.candles.count,
		doorDegrees = profile.door.swingDegrees,
		lit = true,
		cameraPose = "push",
		title = profile.title,
		stamp = "OWNED",
		actions = true,
	}
end

-- The kit (Systems/UnlockKitSystem publishes it from the YardKit) ------------------------------

MonsterUnlockView.KIT_DOOR_PREFIX = "YARD_Door_"
MonsterUnlockView.KIT_PIECES = table.freeze({ "YARD_Candle", "YARD_LockBar", "YARD_DoorInterior" })

-- Whether a place with this role (nil = unconfigured test place) publishes the kit.
function MonsterUnlockView.kitWanted(role: string?): boolean
	return role == nil or role == "Hub"
end

-- Whether a YardKit child belongs to the reveal kit.
function MonsterUnlockView.kitIncludes(name: string): boolean
	return string.sub(name, 1, #MonsterUnlockView.KIT_DOOR_PREFIX)
			== MonsterUnlockView.KIT_DOOR_PREFIX
		or table.find(MonsterUnlockView.KIT_PIECES, name) ~= nil
end

-- Memory of which reveals were shown ----------------------------------------------------------

export type Memory = { seen: { [string]: boolean }, playing: boolean }

function MonsterUnlockView.newMemory(): Memory
	return { seen = {}, playing = false }
end

-- What a play request does. The first view of a monster plays (reduced under Reduced Motion);
-- once seen it is skipped (a replayed push, a second caller such as the Shop after the push
-- already played it) unless `force`; and nothing starts while another reveal is playing.
function MonsterUnlockView.plan(
	memory: Memory,
	monsterId: string,
	reducedMotion: boolean,
	force: boolean?
): Plan
	if MonsterUnlockView.profile(monsterId) == nil then
		return { action = "skip", reason = "unknownMonster" }
	end
	if memory.playing then
		return { action = "skip", reason = "busy" }
	end
	if memory.seen[monsterId] and force ~= true then
		return { action = "skip", reason = "seen" }
	end
	return { action = "play", mode = if reducedMotion then "reduced" else "full" }
end

function MonsterUnlockView.begin(memory: Memory, monsterId: string)
	memory.playing = true
	memory.seen[monsterId] = true
end

function MonsterUnlockView.finish(memory: Memory)
	memory.playing = false
end

-- Actions -------------------------------------------------------------------------------------

-- The two actions: the primary one is EQUIP (VIEW IN LOCKER once the monster is already worn)
-- and CLOSE. No other button exists on the reveal (a Skip control during the sequence is not
-- an action of the finished scene).
function MonsterUnlockView.actions(equipped: boolean): { Action }
	return {
		{
			id = if equipped then "locker" else "equip",
			label = if equipped then "VIEW IN LOCKER" else "EQUIP NOW",
			primary = true,
		},
		{ id = "close", label = "CLOSE", primary = false },
	}
end

-- Controller focus: the primary action first, then CLOSE; B closes.
MonsterUnlockView.FOCUS_ORDER = table.freeze({ "primary", "close" })
MonsterUnlockView.SKIP_LABEL = "SKIP"

-- Contract ------------------------------------------------------------------------------------

local function containsBanned(text: string): string?
	local lower = string.lower(text)
	for _, word in MonsterUnlockView.BANNED_COPY do
		if string.find(lower, word, 1, true) then
			return word
		end
	end
	return nil
end

-- Every way a profile breaks the contract (empty when it keeps it).
function MonsterUnlockView.problems(profile: Profile): { string }
	local out: { string } = {}
	local function bad(message: string)
		table.insert(out, profile.monsterId .. ": " .. message)
	end
	local previous = -1
	local byId: { [string]: Beat } = {}
	for _, beat in profile.beats do
		byId[beat.id] = beat
		if beat.at < previous then
			bad("beat " .. beat.id .. " starts before the one before it")
		end
		previous = beat.at
		if beat.seconds <= 0 then
			bad("beat " .. beat.id .. " has no duration")
		end
	end
	for index, id in MonsterUnlockView.REQUIRED_BEATS do
		if not byId[id] then
			bad("missing beat " .. id)
		elseif index > 1 then
			local before = byId[MonsterUnlockView.REQUIRED_BEATS[index - 1]]
			if before and byId[id].at < before.at then
				bad("beat " .. id .. " comes before " .. before.id)
			end
		end
	end
	-- The story order that must hold: the lock before the candles before the door before the
	-- silhouette before the push before the title before the stamp before the actions.
	local door, wake, lock = byId.doorOpen, byId.candlesWake, byId.lockRelease
	if door and wake and lock and not (lock.at < wake.at and wake.at + wake.seconds <= door.at) then
		bad("the lock, then the candles, must finish before the door opens")
	end
	for _, text in { profile.title, profile.name, profile.epithet, "OWNED" } do
		local word = containsBanned(text)
		if word then
			bad("copy says '" .. word .. "'")
		end
	end
	for _, action in MonsterUnlockView.actions(false) do
		local word = containsBanned(action.label)
		if word then
			bad("action copy says '" .. word .. "'")
		end
	end
	if profile.candles.count < 3 then
		bad("fewer than three candles")
	end
	if profile.title ~= profile.name .. " · " .. profile.epithet then
		bad("title is not NAME · EPITHET")
	end
	if profile.camera.push.fov >= profile.camera.wide.fov then
		bad("the push must narrow the field of view")
	end
	if profile.camera.pushSeconds <= 0 then
		bad("camera push has no duration")
	end
	return out
end

return table.freeze(MonsterUnlockView)
