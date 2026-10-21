--!strict
-- The Mastery shrine, the Candle Moon (docs/art/mastery/mastery-shrine.md): the pure answers the
-- client's Presentation/Mastery/MasteryShrinePresenter plays. Nothing here touches the engine:
--
--   contract    the imported kit (ReplicatedStorage.MasteryKit.MasteryShrine) and its parts
--   geometry    candle wicks, flames, the plaque and the moon in model space (from
--               assets/mastery/shrine.json, written by tools/blender/mastery/build_mastery_shrine.py)
--   states      each candle unlit / current / lit, the shrine awake when all ten are lit
--   copy        "2 / 10 candles", the way to the next candle, MASTERED, tooltips, "CANDLE III LIT"
--   ignition    which candle the postmatch lights (from the settled before/after XP) and the beats
--   framing     the camera for any aspect, screen projection and the candle hit targets
--   lighting    ViewportFrames render one directional light and ambient only, so warmth is the
--               light's colour, rising with the candles lit
--
-- Model space is Roblox's from the shrine's single pivot (the monster's stand point on the
-- ground): X, Y up, Z; the front faces -Z and the viewer's right is -X. Data is the server's
-- through UX/MasteryView: nothing here grants or decides anything.

local MasteryView = require(script.Parent.MasteryView)

local MasteryShrineView = {}

MasteryShrineView.CANDLES = MasteryView.CANDLES

-- Contract -------------------------------------------------------------------------------------

MasteryShrineView.KIT = "MasteryKit"
MasteryShrineView.MODEL = "MasteryShrine"
MasteryShrineView.PRIMARY = "Mantle"
MasteryShrineView.PARTS = table.freeze({
	"Mantle",
	"Rear",
	"MoonGlass",
	"Seal",
	"Candle01",
	"Candle02",
	"Candle03",
	"Candle04",
	"Candle05",
	"Candle06",
	"Candle07",
	"Candle08",
	"Candle09",
	"Candle10",
})
MasteryShrineView.TEMPLATES = table.freeze({ "CandleWick", "CandleFlame" })

-- The names the contract needs that `parts` (name -> true, the model's children and the kit's
-- templates together) lacks, in contract order. Empty when the kit can be used.
function MasteryShrineView.missing(parts: { [string]: boolean }): { string }
	local out = {}
	for _, name in MasteryShrineView.PARTS do
		if not parts[name] then
			table.insert(out, name)
		end
	end
	for _, name in MasteryShrineView.TEMPLATES do
		if not parts[name] then
			table.insert(out, name)
		end
	end
	return out
end

function MasteryShrineView.partName(index: number): string
	return string.format("Candle%02d", index)
end

-- Geometry (assets/mastery/shrine.json; a Blender rebuild rewrites the manifest: copy here) -----

export type Vec = { number }

export type CandleGeometry = {
	index: number,
	foot: Vec, -- the wax's foot on its pad
	wickBase: Vec, -- where the wick template's base goes
	wickTip: Vec, -- the flame's base
	wickUp: Vec, -- the wick's axis (unit)
	height: number,
	radius: number,
	milestone: boolean,
}

local function candleAt(
	index: number,
	foot: Vec,
	wickBase: Vec,
	wickTip: Vec,
	wickUp: Vec,
	height: number,
	radius: number
): CandleGeometry
	return table.freeze({
		index = index,
		foot = table.freeze(foot),
		wickBase = table.freeze(wickBase),
		wickTip = table.freeze(wickTip),
		wickUp = table.freeze(wickUp),
		height = height,
		radius = radius,
		milestone = MasteryView.isMilestone(index),
	})
end

MasteryShrineView.GEOMETRY = table.freeze({
	-- The Mantle MeshPart's bounding-box centre from the pivot: the importer centres a MeshPart on
	-- its bounds, so the pivot is Mantle.CFrame * CFrame.new(-MANTLE_CENTRE).
	mantleCentre = table.freeze({ -0.075, 2.471, -0.143 }),
	stand = table.freeze({ 0, 0.36, 0 }),
	plaque = table.freeze({ 0, 0.74, -3.54 }),
	plaqueTilt = -3.5,
	plaqueSize = table.freeze({ 2.15, 0.72 }),
	moon = table.freeze({ -0.25, 7.35, 3.02 }),
	moonRadius = 2.45,
	-- Template pivots: each template's bounding-box centre from its own base.
	wickCentre = table.freeze({ -0.022, 0.1, 0.003 }),
	flameCentre = table.freeze({ 0.003, 0.275, 0 }),
	flameSize = table.freeze({ 0.256, 0.55, 0.236 }),
	candles = table.freeze({
		candleAt(
			1,
			{ 6.25, 3.732, -1.31 },
			{ 6.349, 4.868, -1.31 },
			{ 6.282, 5.109, -1.31 },
			{ -0.0698, 0.9976, 0 },
			1.2,
			0.22
		),
		candleAt(
			2,
			{ 5.05, 2.982, -1.892 },
			{ 4.975, 4.42, -1.892 },
			{ 4.959, 4.67, -1.892 },
			{ 0.1392, 0.9903, 0 },
			1.5,
			0.23
		),
		candleAt(
			3,
			{ 3.75, 2.477, -2.374 },
			{ 3.781, 3.366, -2.374 },
			{ 3.714, 3.607, -2.374 },
			{ -0.0698, 0.9976, 0 },
			0.95,
			0.25
		),
		candleAt(
			4,
			{ 2.4, 2.204, -2.711 },
			{ 2.273, 3.518, -2.711 },
			{ 2.23, 3.764, -2.711 },
			{ 0.0262, 0.9997, 0 },
			1.38,
			0.21
		),
		candleAt(
			5,
			{ 0.95, 1.892, -2.892 },
			{ 0.95, 3.632, -2.892 },
			{ 0.891, 3.875, -2.892 },
			{ -0.0349, 0.9994, 0 },
			1.8,
			0.28
		),
		candleAt(
			6,
			{ -0.8, 2.008, -2.9 },
			{ -0.727, 3.045, -2.9 },
			{ -0.811, 3.281, -2.9 },
			{ -0.1392, 0.9903, 0 },
			1.1,
			0.22
		),
		candleAt(
			7,
			{ -2.2, 2.232, -2.747 },
			{ -2.234, 3.191, -2.747 },
			{ -2.258, 3.44, -2.747 },
			{ 0.1045, 0.9945, 0 },
			1.02,
			0.25
		),
		candleAt(
			8,
			{ -3.6, 2.748, -2.419 },
			{ -3.444, 4.23, -2.419 },
			{ -3.499, 4.474, -2.419 },
			{ -0.0175, 0.9998, 0 },
			1.55,
			0.21
		),
		candleAt(
			9,
			{ -4.9, 3.263, -1.956 },
			{ -4.986, 4.5, -1.956 },
			{ -5.002, 4.749, -1.956 },
			{ 0.1392, 0.9903, 0 },
			1.3,
			0.23
		),
		candleAt(
			10,
			{ -6.2, 4.056, -1.337 },
			{ -6.256, 6.196, -1.337 },
			{ -6.295, 6.443, -1.337 },
			{ 0.0436, 0.999, 0 },
			2.2,
			0.31
		),
	}) :: { CandleGeometry },
})

-- How far above a flame's base its top reaches (studs), for hit targets and the halo.
MasteryShrineView.FLAME_REACH = 0.62
-- A milestone's flame is this much bigger.
MasteryShrineView.MILESTONE_FLAME = 1.3
-- The bright inner core's size against its flame.
MasteryShrineView.CORE = 0.58

-- Where a flame's (or its core's) centre sits from the wick tip, in the candle's turned frame, for
-- a candle `scale` (MILESTONE_FLAME or 1) and a momentary `grow` (a catch or a flare tweens it). A
-- part scales about its centre, so the centre moves with the size and the base stays on the tip.
function MasteryShrineView.flameOffset(scale: number, grow: number, core: boolean?): Vec
	local c = MasteryShrineView.GEOMETRY.flameCentre
	if core then
		return { 0, c[2] * scale * MasteryShrineView.CORE * grow, -0.03 }
	end
	return { c[1] * scale * grow, c[2] * scale * grow, c[3] * scale * grow }
end

-- Roman numerals ----------------------------------------------------------------------------------

local NUMERALS: { { value: number, text: string } } = {
	{ value = 1000, text = "M" },
	{ value = 900, text = "CM" },
	{ value = 500, text = "D" },
	{ value = 400, text = "CD" },
	{ value = 100, text = "C" },
	{ value = 90, text = "XC" },
	{ value = 50, text = "L" },
	{ value = 40, text = "XL" },
	{ value = 10, text = "X" },
	{ value = 9, text = "IX" },
	{ value = 5, text = "V" },
	{ value = 4, text = "IV" },
	{ value = 1, text = "I" },
}

-- "III" for 3; "" outside 1..3999.
function MasteryShrineView.roman(n: number): string
	if typeof(n) ~= "number" or n ~= n or n < 1 or n >= 4000 then
		return ""
	end
	local value = math.floor(n)
	local out = {}
	for _, pair in NUMERALS do
		while value >= pair.value do
			table.insert(out, pair.text)
			value -= pair.value
		end
	end
	return table.concat(out)
end

-- States ---------------------------------------------------------------------------------------

export type CandleState = "unlit" | "current" | "lit"

export type CandleView = {
	index: number,
	numeral: string,
	state: CandleState,
	milestone: boolean,
	ember: number, -- 0..1: the current candle's wick glow (its progress); 0 otherwise
}

export type ShrineState = {
	candles: { CandleView },
	lit: number,
	current: number?,
	awake: boolean, -- all ten lit: the shrine wakes, the seal shows
}

-- The current candle's wick never goes fully dark: a fresh candle still shows a faint ember.
MasteryShrineView.EMBER_FLOOR = 0.15

function MasteryShrineView.state(track: MasteryView.Track): ShrineState
	local candles: { CandleView } = {}
	for _, c in track.candles do
		local state: CandleState = if c.state == "lit"
			then "lit"
			elseif c.state == "glow" then "current"
			else "unlit"
		local floor = MasteryShrineView.EMBER_FLOOR
		table.insert(candles, {
			index = c.index,
			numeral = MasteryShrineView.roman(c.index),
			state = state,
			milestone = c.milestone,
			ember = if state == "current"
				then floor + (1 - floor) * math.clamp(c.progress, 0, 1)
				else 0,
		})
	end
	return { candles = candles, lit = track.lit, current = track.current, awake = track.mastered }
end

-- Copy -----------------------------------------------------------------------------------------

export type Labels = {
	name: string,
	count: string, -- "2 / 10 candles"
	progress: number, -- 0..1 toward the next candle (1 when mastered)
	next: string?, -- "1,250 Mastery XP to candle III"
	mastered: string?, -- "MASTERED"
}

MasteryShrineView.MASTERED = "MASTERED"

function MasteryShrineView.labels(track: MasteryView.Track): Labels
	return {
		name = track.name,
		count = string.format("%d / %d candles", track.lit, track.total),
		progress = track.progress,
		next = if track.current and track.toNext
			then string.format(
				"%s Mastery XP to candle %s",
				MasteryView.number(track.toNext),
				MasteryShrineView.roman(track.current)
			) .. (if track.nextReward then ": " .. track.nextReward else "")
			else nil,
		mastered = if track.mastered then MasteryShrineView.MASTERED else nil,
	}
end

-- The candle's tooltip (hover, tap, controller focus): what it is and what it takes.
function MasteryShrineView.tooltip(track: MasteryView.Track, index: number): string?
	local c = track.candles[index]
	if not c then
		return nil
	end
	local name = "Candle " .. MasteryShrineView.roman(index)
	local reward = MasteryView.rewardName(track.monster, index)
	local tail = if reward then "  ·  " .. reward else ""
	if c.state == "lit" then
		return name .. "  ·  lit" .. tail
	elseif c.state == "glow" and track.toNext then
		return string.format("%s  ·  %s Mastery XP to go", name, MasteryView.number(track.toNext))
			.. tail
	end
	return string.format("%s  ·  lights at %s Mastery XP", name, MasteryView.number(c.threshold))
		.. tail
end

-- "CANDLE III LIT".
function MasteryShrineView.stampText(index: number): string
	return string.format("CANDLE %s LIT", MasteryShrineView.roman(index))
end

-- Ignition (the postmatch candle moment) ---------------------------------------------------------

export type BeatKind =
	"focus" -- the camera pushes to the candle (none under Reduced Motion)
	| "chain" -- an earlier candle lit this match catches quickly (rare: two candles at once)
	| "wick" -- the wick's ember brightens
	| "spark" -- a spark at the wick (none under Reduced Motion or Reduced Flash)
	| "flame" -- the flame catches (its ignition cue)
	| "light" -- warm light spreads: the halo and the scene's light colour (a fade, always kept)
	| "react" -- the monster reacts (none under Reduced Motion)
	| "wake" -- candle X: every flame flares in turn (none under Reduced Motion or Reduced Flash)
	| "seal" -- candle X: the wax seal lands on the plaque
	| "stamp" -- "CANDLE III LIT" (and MASTERED after X)
	| "settle" -- the camera eases back (none under Reduced Motion)
	| "continue" -- the Continue prompt appears

export type Beat = { at: number, kind: BeatKind, candle: number? }

export type Ignition = {
	candle: number, -- the candle the sequence focuses on (the highest lit this match)
	chain: { number }, -- earlier candles this match also lit, caught quickly first
	mastered: boolean, -- the tenth candle
	stamp: string,
	beats: { Beat },
	continueAt: number,
	total: number, -- auto-continue after this many seconds
}

MasteryShrineView.IGNITION = table.freeze({
	chainStep = 0.3,
	focus = 0.65, -- the camera push
	wick = 0.45,
	spark = 0.85,
	flame = 0.95,
	light = 1.0,
	react = 1.25,
	stamp = 1.75,
	settle = 2.5,
	continue = 2.7,
	hold = 1.6, -- after Continue shows, the moment closes by itself
	-- Candle X, after its flame.
	wake = 1.5,
	wakeStep = 0.08,
	seal = 2.45,
	masteredSettle = 3.3,
	masteredContinue = 3.5,
	-- Reduced Motion starts sooner (no push to wait for).
	reducedLead = 0.3,
	-- The settle beat's camera ease back (seconds).
	settleCamera = 0.8,
})

-- Whether the paper plaque's lettering is held hidden after `kind` (it was `held` before): the
-- camera push moves the plaque away from a label placed for the resting view, so the label hides
-- on "focus" and comes back on "continue" (the settle beat re-places it once its ease is done).
function MasteryShrineView.plaqueHeld(held: boolean, kind: BeatKind): boolean
	if kind == "focus" then
		return true
	elseif kind == "continue" then
		return false
	end
	return held
end

-- Which candle a postmatch moment ignites: the highest candle this match lit (the settled
-- before/after XP through MasteryView.postmatch), the others caught first. Nil when no candle was
-- lit (the band then only warms the current candle's ember).
function MasteryShrineView.ignition(
	moment: MasteryView.Moment?,
	reduced: boolean,
	flashAllowed: boolean
): Ignition?
	if not moment or #moment.newlyLit == 0 then
		return nil
	end
	local lit = moment.newlyLit
	local target = lit[#lit]
	local chain = table.move(lit, 1, #lit - 1, 1, {})
	local T = MasteryShrineView.IGNITION
	local beats: { Beat } = {}
	local function add(at: number, kind: BeatKind, c: number?)
		table.insert(beats, { at = math.floor(at * 1000 + 0.5) / 1000, kind = kind, candle = c })
	end
	local t0 = 0
	for i, c in chain do
		add((i - 1) * T.chainStep, "chain", c)
	end
	t0 = #chain * T.chainStep
	local shift = if reduced then t0 - T.wick + T.reducedLead else t0
	if not reduced then
		add(t0, "focus", target)
	end
	add(shift + T.wick, "wick", target)
	if not reduced and flashAllowed then
		add(shift + T.spark, "spark", target)
	end
	add(shift + T.flame, "flame", target)
	add(shift + T.light, "light", target)
	if not reduced then
		add(shift + T.react, "react", target)
	end
	local mastered = target == MasteryShrineView.CANDLES
	local settleAt = shift + (if mastered then T.masteredSettle else T.settle)
	local continueAt = shift + (if mastered then T.masteredContinue else T.continue)
	if mastered then
		if not reduced and flashAllowed then
			add(shift + T.wake, "wake", nil)
		end
		add(shift + T.seal, "seal", nil)
	end
	add(shift + T.stamp, "stamp", target)
	if not reduced then
		add(settleAt, "settle", target)
	end
	add(continueAt, "continue", nil)
	local order: { [Beat]: number } = {}
	for i, beat in beats do
		order[beat] = i
	end
	table.sort(beats, function(a, b)
		if a.at ~= b.at then
			return a.at < b.at
		end
		return order[a] < order[b]
	end)
	continueAt = math.floor(continueAt * 1000 + 0.5) / 1000
	return {
		candle = target,
		chain = chain,
		mastered = mastered,
		stamp = MasteryShrineView.stampText(target),
		beats = beats,
		continueAt = continueAt,
		total = continueAt + T.hold,
	}
end

-- Lighting -------------------------------------------------------------------------------------

export type RGB = { number }

export type Lighting = {
	ambient: RGB,
	light: RGB,
	direction: Vec, -- the ViewportFrame's LightDirection (toward where the light travels)
	moon: RGB, -- MoonGlass (Neon)
	wax: { unlit: RGB, current: RGB, lit: RGB },
}

-- Cold moonlight with no candles, candlelight by ten; the moon warms a touch when it wakes.
MasteryShrineView.COLD = table.freeze({
	ambient = table.freeze({ 74, 70, 104 }),
	light = table.freeze({ 170, 182, 232 }),
	moon = table.freeze({ 196, 204, 236 }),
})
MasteryShrineView.WARM = table.freeze({
	ambient = table.freeze({ 112, 86, 92 }),
	light = table.freeze({ 255, 206, 150 }),
	moon = table.freeze({ 238, 226, 206 }),
})
MasteryShrineView.WAX = table.freeze({
	unlit = table.freeze({ 170, 172, 192 }),
	current = table.freeze({ 214, 196, 176 }),
	lit = table.freeze({ 246, 226, 188 }),
})
MasteryShrineView.FLAME = table.freeze({
	outer = table.freeze({ 255, 176, 84 }),
	core = table.freeze({ 255, 236, 186 }),
	ember = table.freeze({ 255, 128, 52 }),
	halo = table.freeze({ 255, 196, 120 }),
})

local function mix(a: RGB, b: RGB, t: number): RGB
	return {
		math.floor(a[1] + (b[1] - a[1]) * t + 0.5),
		math.floor(a[2] + (b[2] - a[2]) * t + 0.5),
		math.floor(a[3] + (b[3] - a[3]) * t + 0.5),
	}
end
MasteryShrineView.mix = mix

-- The scene's light for `lit` candles (0..10). Warmth eases in (the first candles matter most).
function MasteryShrineView.lighting(lit: number, awake: boolean): Lighting
	local share = math.clamp(lit / MasteryShrineView.CANDLES, 0, 1)
	local t = 1 - (1 - share) ^ 1.6
	local cold, warm = MasteryShrineView.COLD, MasteryShrineView.WARM
	return {
		ambient = mix(cold.ambient, warm.ambient, t * 0.85),
		light = mix(cold.light, warm.light, t * 0.75),
		-- From the viewer's upper left (+X), a little from the front (-Z): it travels right, down
		-- and into the scene.
		direction = { -0.45, -1, 0.65 },
		moon = mix(cold.moon, warm.moon, if awake then 1 else t * 0.35),
		wax = {
			unlit = MasteryShrineView.WAX.unlit,
			current = MasteryShrineView.WAX.current,
			lit = MasteryShrineView.WAX.lit,
		},
	}
end

-- The current candle's wax warms a little with its progress.
function MasteryShrineView.waxFor(view: CandleView): RGB
	local W = MasteryShrineView.WAX
	if view.state == "lit" then
		return W.lit
	elseif view.state == "current" then
		return mix(W.unlit, W.current, view.ember)
	end
	return W.unlit
end

-- Framing --------------------------------------------------------------------------------------

export type FramingKind = "portrait" | "row" | "mastered" | "focus"

export type Framing = {
	centre: Vec?,
	width: number,
	height: number,
	fov: number,
	pitch: number,
	yaw: number,
	lift: number?,
	inward: number?,
}

local function framing(f: Framing): Framing
	return table.freeze(f)
end

-- From assets/mastery/shrine.json "framings" (the builder renders its review images with them).
local FRAMINGS: { [string]: Framing } = {
	portrait = framing({
		centre = { 0, 4.55, -0.8 },
		width = 16.4,
		height = 10.9,
		fov = 30,
		pitch = 6,
		yaw = 4,
	}),
	row = framing({
		centre = { 0, 4.2, -1.6 },
		width = 16.8,
		height = 5.4,
		fov = 22,
		pitch = 7,
		yaw = 0,
	}),
	mastered = framing({
		centre = { -0.15, 5.6, -0.6 },
		width = 17.4,
		height = 13,
		fov = 30,
		pitch = 5,
		yaw = 0,
	}),
	focus = framing({
		width = 5.8,
		height = 3.9,
		fov = 26,
		pitch = 7,
		yaw = 9,
		lift = -0.35,
		inward = 0.9,
	}),
}
MasteryShrineView.FRAMINGS = table.freeze(FRAMINGS)

export type Camera = { eye: Vec, target: Vec, fov: number }

-- The camera for a framing at `aspect` (width / height): the framing's box stays in view whatever
-- the screen. `candle` is required for "focus".
function MasteryShrineView.camera(kind: FramingKind, aspect: number, candle: number?): Camera
	local spec = MasteryShrineView.FRAMINGS[kind] or MasteryShrineView.FRAMINGS.portrait
	local a = if aspect > 0.2 and aspect < 8 then aspect else 16 / 9
	local centre: Vec
	local yaw = spec.yaw
	if kind == "focus" then
		local geometry = MasteryShrineView.GEOMETRY.candles[candle or 1]
		local tip = geometry.wickTip
		-- The viewer's right is -X: a candle on the right swings the eye out to the right and
		-- centres a little toward the middle, so the monster and the moon stand behind it.
		local side = if tip[1] < 0 then 1 else -1
		centre = { tip[1] + (spec.inward or 0) * side, tip[2] + (spec.lift or 0), tip[3] }
		yaw = yaw * side
	else
		centre = spec.centre :: Vec
	end
	local half = math.tan(math.rad(spec.fov) / 2)
	local distance = math.max(spec.height / 2 / half, spec.width / 2 / (half * a))
	local p, y = math.rad(spec.pitch), math.rad(yaw)
	local dir = { -math.sin(y) * math.cos(p), math.sin(p), -math.cos(y) * math.cos(p) }
	return {
		eye = {
			centre[1] + dir[1] * distance,
			centre[2] + dir[2] * distance,
			centre[3] + dir[3] * distance,
		},
		target = { centre[1], centre[2], centre[3] },
		fov = spec.fov,
	}
end

local function sub(a: Vec, b: Vec): Vec
	return { a[1] - b[1], a[2] - b[2], a[3] - b[3] }
end
local function dot(a: Vec, b: Vec): number
	return a[1] * b[1] + a[2] * b[2] + a[3] * b[3]
end
local function cross(a: Vec, b: Vec): Vec
	return { a[2] * b[3] - a[3] * b[2], a[3] * b[1] - a[1] * b[3], a[1] * b[2] - a[2] * b[1] }
end
local function unit(a: Vec): Vec
	local m = math.sqrt(dot(a, a))
	return if m > 1e-9 then { a[1] / m, a[2] / m, a[3] / m } else { 0, 0, 1 }
end

-- Where a model-space point lands in the view: u right, v DOWN, both 0..1 inside the frame.
-- `ahead` is false behind the camera.
function MasteryShrineView.project(
	camera: Camera,
	aspect: number,
	point: Vec
): (number, number, boolean)
	local forward = unit(sub(camera.target, camera.eye))
	local right = unit(cross(forward, { 0, 1, 0 }))
	local up = cross(right, forward)
	local d = sub(point, camera.eye)
	local z = dot(d, forward)
	if z <= 1e-6 then
		return 0, 0, false
	end
	local half = math.tan(math.rad(camera.fov) / 2)
	local u = 0.5 + dot(d, right) / (z * half * aspect) / 2
	local v = 0.5 - dot(d, up) / (z * half) / 2
	return u, v, true
end

export type Box = { u0: number, v0: number, u1: number, v1: number } -- v DOWN

-- The candle hit targets in a view: each spans its candle from the foot to above its flame and is
-- as wide as half the gap to its neighbours allows, never narrower than `minHalf` (a share of the
-- view's width: callers pass 22 px / width so a phone still gets 44 px).
function MasteryShrineView.hitBoxes(camera: Camera, aspect: number, minHalf: number): { Box }
	local centres: { number } = {}
	local feet: { number } = {}
	local tops: { number } = {}
	for i, c in MasteryShrineView.GEOMETRY.candles do
		local fu, fv = MasteryShrineView.project(camera, aspect, c.foot)
		local tip = c.wickTip
		local tu, tv = MasteryShrineView.project(
			camera,
			aspect,
			{ tip[1], tip[2] + MasteryShrineView.FLAME_REACH, tip[3] }
		)
		centres[i] = (fu + tu) / 2
		feet[i] = fv
		tops[i] = tv
	end
	local boxes: { Box } = {}
	local n = #centres
	for i = 1, n do
		local gap = math.huge
		if i > 1 then
			gap = math.min(gap, math.abs(centres[i] - centres[i - 1]))
		end
		if i < n then
			gap = math.min(gap, math.abs(centres[i + 1] - centres[i]))
		end
		local half = math.max(minHalf, gap / 2 * 0.96)
		table.insert(boxes, {
			u0 = centres[i] - half,
			v0 = tops[i] - 0.02,
			u1 = centres[i] + half,
			v1 = feet[i] + 0.02,
		})
	end
	return boxes
end

-- Locker UI zones over the portrait framing (u right, v DOWN): the name top-left, the candles
-- count top-right, MASTERED by the plaque. Keep supporting text inside them.
MasteryShrineView.SAFE = table.freeze({
	name = table.freeze({ u0 = 0.03, v0 = 0.04, u1 = 0.36, v1 = 0.2 }),
	count = table.freeze({ u0 = 0.66, v0 = 0.04, u1 = 0.97, v1 = 0.2 }),
	mastered = table.freeze({ u0 = 0.36, v0 = 0.84, u1 = 0.64, v1 = 0.98 }),
})

-- Monster motion (presentation only, never gameplay) -------------------------------------------

export type IdleKind = "breathe" | "sway" | "float" | "rattle"

export type Idle = {
	kind: IdleKind,
	amplitude: number, -- studs (breathe, float, rattle) or degrees (sway)
	seconds: number, -- one leg
}

local function idleOf(kind: IdleKind, amplitude: number, seconds: number): Idle
	return table.freeze({ kind = kind, amplitude = amplitude, seconds = seconds })
end

-- The shrine's idle touch per monster (on top of its own idle clip): the Werewolf heaves heavy and
-- hunched, the Witch's hat sways like a charm, the Ghost floats and stretches, the Skeleton
-- rattles now and then. None under Reduced Motion.
local IDLE: { [string]: Idle } = {
	werewolf = idleOf("breathe", 0.07, 1.6),
	witch = idleOf("sway", 2.2, 1.9),
	ghost = idleOf("float", 0.28, 1.7),
	skeleton = idleOf("rattle", 0.05, 3.2),
}
MasteryShrineView.IDLE = table.freeze(IDLE)

MasteryShrineView.DEFAULT_IDLE = idleOf("breathe", 0.05, 1.8)

function MasteryShrineView.idle(monsterId: string): Idle
	return MasteryShrineView.IDLE[monsterId] or MasteryShrineView.DEFAULT_IDLE
end

return table.freeze(MasteryShrineView)
