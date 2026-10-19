--!strict
-- Ink Snap motion (docs/ui/UI_MOTION_V1.md): things arrive fast with a small overshoot, settle,
-- and leave faster than they came. Paper is placed, ink is stamped; never floaty, never constant
-- bouncing, never casino flashing.
--
-- What each motion becomes under Reduced Motion / Reduced Flash is decided by the pure
-- UX/MotionPolicy (headless-tested): slides, drops, lifts and overshoots become short fades or
-- instant state changes, count-ups land on the final value, nothing shakes, no ink-darken frame,
-- no pulses. Nothing gameplay-relevant is ever carried by motion alone.
--
-- Cheap by design: one-shot tweens only, no per-frame loops; a count-up drives a NumberValue.
--
-- Sound: a panel arriving or leaving plays the paper open / close cue and a stamp plays the stamp
-- cue (Presentation/Audio/AudioPlayer; silent until approved, rate-limited). Sound is not motion:
-- it plays under Reduced Motion too.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local MotionPolicy = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UX"):WaitForChild("MotionPolicy")
)
local Theme = require(script.Parent.Parent.Theme)
local Art = require(script.Parent.Art)
local InputGate = require(script.Parent.InputGate)
local AudioPlayer = require(script.Parent.Parent.Parent.Presentation.Audio.AudioPlayer)

local M = Theme.motion

local Motion = {}

local reducedMotion = false
local reducedFlash = false
local syncIdles: () -> ()

function Motion.setReduced(motion: boolean, flash: boolean)
	reducedMotion = motion
	reducedFlash = flash
	syncIdles()
end

function Motion.reduced(): boolean
	return reducedMotion
end

function Motion.flashAllowed(): boolean
	return not reducedFlash
end

function Motion.plan(kind: MotionPolicy.Kind): MotionPolicy.Plan
	return MotionPolicy.plan(kind, reducedMotion, reducedFlash)
end

local function info(
	seconds: number,
	style: Enum.EasingStyle?,
	direction: Enum.EasingDirection?
): TweenInfo
	return TweenInfo.new(
		seconds,
		style or Enum.EasingStyle.Quad,
		direction or Enum.EasingDirection.Out
	)
end

local function apply(instance: Instance, goal: { [string]: any })
	for key, value in goal do
		(instance :: any)[key] = value
	end
end

-- Plays a tween, or applies the goal at once under Reduced Motion. Returns the tween (or nil).
function Motion.tween(
	instance: Instance,
	seconds: number,
	goal: { [string]: any },
	style: Enum.EasingStyle?,
	direction: Enum.EasingDirection?
): Tween?
	if reducedMotion or seconds <= 0 then
		apply(instance, goal)
		return nil
	end
	local tween = TweenService:Create(instance, info(seconds, style, direction), goal)
	tween:Play()
	return tween
end

-- A fade is allowed under Reduced Motion (it is a state change, not movement): short and plain.
function Motion.fade(instance: Instance, goal: { [string]: any }, seconds: number?): Tween
	local duration = if reducedMotion then MotionPolicy.REDUCED_FADE else seconds or M.reveal
	local tween = TweenService:Create(instance, info(duration), goal)
	tween:Play()
	return tween
end

-- The UIScale an object animates with (created on first use).
function Motion.scaleOf(object: GuiObject): UIScale
	local existing = object:FindFirstChild("InkScale")
	if existing and existing:IsA("UIScale") then
		return existing
	end
	local scale = Instance.new("UIScale")
	scale.Name = "InkScale"
	scale.Parent = object
	return scale
end

-- Button press: squash 0.97 in 70 ms; release springs back with a small overshoot (140 ms).
function Motion.pressIn(object: GuiObject)
	if Motion.plan("press").mode ~= "full" then
		return
	end
	Motion.tween(
		Motion.scaleOf(object),
		M.pressIn,
		{ Scale = 0.97 },
		Enum.EasingStyle.Quad,
		Enum.EasingDirection.In
	)
end

function Motion.pressOut(object: GuiObject)
	Motion.tween(Motion.scaleOf(object), M.pressOut, { Scale = 1 }, Enum.EasingStyle.Back)
end

-- A stamp lands: from 1.25 to 1 with a Back Out, then settles (UI_MOTION_V1: Ready lock, Picked,
-- reward reveal, level up). Reduced Motion: it simply appears.
function Motion.stamp(object: GuiObject, settleRotation: number?)
	AudioPlayer.play("UI_Stamp")
	local scale = Motion.scaleOf(object)
	if Motion.plan("stamp").mode ~= "full" then
		scale.Scale = 1
		if settleRotation then
			object.Rotation = settleRotation
		end
		return
	end
	scale.Scale = 1.25
	Motion.tween(scale, M.stamp, { Scale = 1 }, Enum.EasingStyle.Back)
	if settleRotation then
		object.Rotation = settleRotation + 4
		task.delay(M.stamp, function()
			Motion.tween(object, M.stampSettle, { Rotation = settleRotation })
		end)
	end
end

-- The one ink-darken frame a stamp may carry (never with Reduced Flash, never white).
function Motion.inkDarken(overlay: Frame)
	if Motion.plan("inkDarken").mode == "none" then
		return
	end
	overlay.BackgroundColor3 = Theme.surface.scrim
	overlay.BackgroundTransparency = 0.55
	overlay.Visible = true
	task.delay(1 / 30, function()
		overlay.Visible = false
	end)
end

-- Score gain: a tiny squash on the plaque (1.06 → 1).
function Motion.squash(object: GuiObject)
	if Motion.plan("squash").mode ~= "full" then
		return
	end
	local scale = Motion.scaleOf(object)
	scale.Scale = 1.06
	Motion.tween(scale, M.select, { Scale = 1 }, Enum.EasingStyle.Quint)
end

-- Focus / hover lift: the face rises off its plate (translate only; never a size change).
function Motion.lift(object: GuiObject, base: UDim2, up: boolean, pixels: number?)
	local goal = if up then base - UDim2.fromOffset(0, pixels or 3) else base
	Motion.tween(object, M.focus, { Position = goal })
end

-- Error: shakes ±4 u twice (180 ms). Reduced Motion: none (the message carries it).
function Motion.shake(object: GuiObject, base: UDim2)
	if Motion.plan("shake").mode == "none" then
		return
	end
	task.spawn(function()
		local step = M.shake / 4
		for _, dx in { -4, 4, -4, 0 } do
			TweenService:Create(object, info(step), { Position = base + UDim2.fromOffset(dx, 0) })
				:Play()
			task.wait(step)
		end
		object.Position = base
	end)
end

-- Leader change: the plaque flips (scaleY 1 → 0 → 1 over 220 ms), `swap` runs at the edge.
function Motion.flip(inner: GuiObject, swap: () -> ())
	if Motion.plan("flip").mode ~= "full" then
		swap()
		return
	end
	local half = M.flip / 2
	local full = inner.Size
	TweenService:Create(inner, info(half, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Size = UDim2.new(full.X.Scale, full.X.Offset, 0, 0),
	}):Play()
	task.delay(half, function()
		swap()
		TweenService:Create(inner, info(half), { Size = full }):Play()
	end)
end

-- A number counting up to its new value (300–600 ms by distance, Quint Out), then `done`.
-- Reduced Motion: the final value at once.
function Motion.count(
	label: TextLabel,
	from: number,
	to: number,
	format: (number) -> string,
	done: (() -> ())?
)
	if Motion.plan("count").mode ~= "full" or from == to then
		label.Text = format(to)
		if done then
			done()
		end
		return
	end
	local value = Instance.new("NumberValue")
	value.Value = from
	local connection = value.Changed:Connect(function(current: number)
		label.Text = format(current)
	end)
	local duration = math.clamp(M.countMin + math.abs(to - from) * 0.01, M.countMin, M.countMax)
	local tween = TweenService:Create(value, info(duration, Enum.EasingStyle.Quint), { Value = to })
	tween.Completed:Once(function()
		connection:Disconnect()
		value:Destroy()
		label.Text = format(to)
		if done then
			done()
		end
	end)
	tween:Play()
end

-- Entrances still running: the tweens and the rest pose they head for. Every entrance that moves
-- an object to a rest Position it captured registers here, so a re-layout can settle it
-- (Motion.settle / settleWithin) instead of the entrance carrying the object back to a stale pose.
type Intro = { tweens: { Tween }, rest: UDim2, lean: number }
local intros: { [GuiObject]: Intro } = setmetatable({}, { __mode = "k" }) :: any

local function hold(object: GuiObject, intro: Intro, tween: Tween)
	table.insert(intro.tweens, tween)
	tween.Completed:Once(function()
		if intros[object] == intro then
			intros[object] = nil
		end
	end)
end

local function track(object: GuiObject, rest: UDim2, lean: number, tweens: { Tween })
	local intro: Intro = { tweens = {}, rest = rest, lean = lean }
	intros[object] = intro
	for _, tween in tweens do
		hold(object, intro, tween)
	end
end

-- An entrance that starts moving later (after a delay): registered now, so a re-layout before it
-- starts settles it too. `live` says whether it may still move (false once settled).
local function begin(object: GuiObject, rest: UDim2, lean: number): Intro
	local intro: Intro = { tweens = {}, rest = rest, lean = lean }
	intros[object] = intro
	return intro
end

local function live(object: GuiObject, intro: Intro): boolean
	return intros[object] == intro
end

-- Slides in from an edge offset (toasts, panels, reward tiles); Reduced Motion: appears in place
-- (callers fade it). `object` must start at its resting Position.
function Motion.enter(object: GuiObject, from: Vector2, seconds: number?)
	if Motion.plan("panel").mode ~= "full" then
		return
	end
	Motion.settle(object) -- a second entrance starts from the first one's rest, not mid-flight
	local rest = object.Position
	object.Position = rest + UDim2.fromOffset(from.X, from.Y)
	local move =
		Motion.tween(object, seconds or M.panelIn, { Position = rest }, Enum.EasingStyle.Quint)
	if move then
		track(object, rest, object.Rotation, { move })
	end
end

-- Material profiles (the motion vocabulary): each material moves its own way, never one shared
-- Back-out everywhere. Under Reduced Motion every profile lands on its final state at once (the
-- "reveal" plan), so nothing is carried by motion alone.
--   INK_SNAP      stamps and ticks: Motion.stamp (fast overshoot, crooked settle)
--   PAPER_SETTLE  slips and cards: drop in, flap past the lean, settle onto it
--   WOOD_HEAVY    stands and plinths: rise with weight, a small knock, then still
--   CANDLE_FLARE  candles: a quick flare up, a breath back down
--   CANDLE_WAKE   an action ready again: its rim flares, the dial snaps a touch (Motion.candleWake;
--                 Reduced Motion: a short fade)
--   GHOST_GLIDE   the Ghost: a long, soft drift into place
--   LIGHT_BOUNCE  small rewards and counters: Motion.squash
Motion.PROFILES = table.freeze({
	"INK_SNAP",
	"PAPER_SETTLE",
	"WOOD_HEAVY",
	"CANDLE_FLARE",
	"CANDLE_WAKE",
	"GHOST_GLIDE",
	"LIGHT_BOUNCE",
})

local function revealing(): boolean
	return Motion.plan("reveal").mode == "full"
end

-- PAPER_SETTLE: a slip drops from above, overshoots its lean the other way, and settles onto it.
-- `after` runs when it has landed (counts start then).
function Motion.paperSettle(object: GuiObject, lean: number, delay: number?, after: (() -> ())?)
	Motion.stopIdle(object) -- a slip swaying from its last drop lands from rest again
	local rest = object.Position
	if not revealing() then
		object.Rotation = lean
		object.Visible = true
		if after then
			after()
		end
		return
	end
	object.Visible = false
	local intro = begin(object, rest, lean)
	task.delay(delay or 0, function()
		if not object.Parent then
			return
		end
		if not live(object, intro) then
			-- A re-layout placed it meanwhile: land there, never at the stale rest pose.
			object.Rotation = lean
			object.Visible = true
			if after then
				after()
			end
			return
		end
		object.Position = rest - UDim2.fromOffset(0, 46)
		object.Rotation = lean - 9
		object.Visible = true
		local drop = TweenService:Create(
			object,
			info(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{
				Position = rest,
				Rotation = lean + 3,
			}
		)
		hold(object, intro, drop)
		drop:Play()
		task.delay(0.22, function()
			TweenService:Create(object, info(0.26, Enum.EasingStyle.Sine), { Rotation = lean })
				:Play()
			if after then
				after()
			end
		end)
	end)
end

-- WOOD_HEAVY: a stand rises from below with weight, knocks once and is still.
function Motion.woodHeavy(object: GuiObject, delay: number?, after: (() -> ())?, rise: number?)
	local rest = object.Position
	if not revealing() then
		object.Visible = true
		if after then
			after()
		end
		return
	end
	object.Visible = false
	local intro = begin(object, rest, object.Rotation)
	task.delay(delay or 0, function()
		if not object.Parent then
			return
		end
		if not live(object, intro) then
			object.Visible = true -- settled by a re-layout: it stays where that put it
			if after then
				after()
			end
			return
		end
		object.Position = rest + UDim2.fromOffset(0, rise or 70)
		object.Visible = true
		local lift = TweenService:Create(
			object,
			info(0.34, Enum.EasingStyle.Quart),
			{ Position = rest - UDim2.fromOffset(0, 5) }
		)
		table.insert(intro.tweens, lift) -- still registered until the knock lands
		lift:Play()
		task.delay(0.34, function()
			if live(object, intro) then
				local knock = TweenService:Create(
					object,
					info(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
					{ Position = rest }
				)
				hold(object, intro, knock)
				knock:Play()
			end
			if after then
				after()
			end
		end)
	end)
end

-- CANDLE_FLARE: the flame grows bright for a moment and breathes back (no flash, no loop).
function Motion.candleFlare(flame: GuiObject, delay: number?)
	if not revealing() or not Motion.flashAllowed() then
		return
	end
	local scale = Motion.scaleOf(flame)
	task.delay(delay or 0, function()
		scale.Scale = 0.4
		TweenService:Create(scale, info(0.16, Enum.EasingStyle.Quad), { Scale = 1.5 }):Play()
		task.delay(0.16, function()
			TweenService:Create(scale, info(0.42, Enum.EasingStyle.Sine), { Scale = 1 }):Play()
		end)
	end)
end

-- CANDLE_WAKE: an action is READY AGAIN (UI/Ink/ActionCooldown). Small and once: the dial snaps
-- 0.9 → 1 with a little overshoot (Ink Snap) while its rim flares candle-bright and settles on
-- `rest`. Never a big flash. Reduced Motion: nothing moves, the rim just fades in. Reduced Flash:
-- no brightening, the rim lands on its resting colour.
function Motion.candleWake(dial: GuiObject, rim: UIStroke, rest: Color3)
	local plan = Motion.plan("wake")
	if plan.mode ~= "full" then
		rim.Color = rest
		rim.Transparency = 1
		TweenService:Create(rim, info(plan.seconds), { Transparency = 0 }):Play()
		return
	end
	local scale = Motion.scaleOf(dial)
	scale.Scale = 0.9
	TweenService:Create(scale, info(plan.seconds, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	rim.Transparency = 0
	if Motion.flashAllowed() then
		rim.Color = Theme.palette.candleBright
		TweenService:Create(rim, info(plan.seconds * 2, Enum.EasingStyle.Sine), { Color = rest })
			:Play()
	else
		rim.Color = rest
	end
end

-- CANDLE_CONFIRM: a choice is locked in (READY): a warm candle glow blooms once behind the control
-- and fades. Never white, never a loop. Reduced Flash: no glow (the stamp still says it). Reduced
-- Motion: the glow fades in and out without growing.
function Motion.candleConfirm(holder: GuiObject)
	if not Motion.flashAllowed() then
		return
	end
	local glow = Art.label("glow_soft")
	if not glow then
		return -- pending art: the stamp and the locked face carry it
	end
	glow.Name = "CandleConfirm"
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.Position = UDim2.fromScale(0.5, 0.5)
	glow.Size = UDim2.new(1, 40, 1, 40)
	glow.ImageColor3 = Theme.palette.candleBright
	glow.ImageTransparency = 0.15
	glow.ZIndex = 0
	glow.Parent = holder
	if Motion.plan("wake").mode == "full" then
		TweenService
			:Create(glow, info(0.5, Enum.EasingStyle.Quad), { Size = UDim2.new(1, 110, 1, 90) })
			:Play()
	end
	TweenService:Create(glow, info(0.6, Enum.EasingStyle.Sine), { ImageTransparency = 1 }):Play()
	task.delay(0.65, function()
		glow:Destroy()
	end)
end

-- PAGE_TURN: a book's page changes (the Profile book's bookmarks): the new page slides in a short
-- way from the side it was turned from and settles; the old one is already gone. Reduced Motion:
-- it simply shows.
function Motion.pageTurn(page: GuiObject, direction: number)
	local plan = Motion.plan("select")
	if plan.mode ~= "full" then
		return
	end
	local rest = page.Position
	page.Position = rest + UDim2.fromOffset(28 * direction, 0)
	page.Rotation = 1.2 * direction
	TweenService:Create(page, info(0.22, Enum.EasingStyle.Back), { Position = rest, Rotation = 0 })
		:Play()
end

-- GHOST_GLIDE: a long soft drift sideways into place (the Ghost's own entrance).
function Motion.ghostGlide(object: GuiObject, from: Vector2, delay: number?)
	local rest = object.Position
	if not revealing() then
		object.Visible = true
		return
	end
	object.Visible = false
	local intro = begin(object, rest, object.Rotation)
	task.delay(delay or 0, function()
		if not object.Parent then
			return
		end
		object.Visible = true
		if not live(object, intro) then
			return -- settled by a re-layout: it stays where that put it
		end
		object.Position = rest + UDim2.fromOffset(from.X, from.Y)
		local glide = TweenService:Create(
			object,
			info(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
			{ Position = rest }
		)
		hold(object, intro, glide)
		glide:Play()
	end)
end

-- Panel entry and exit ----------------------------------------------------------------------------
-- Every major panel arrives and leaves with its own authored move (MotionPolicy.PANELS: paper slide,
-- unfold, stamp, ink wipe). One-shot tweens only. Under Reduced Motion a panel snaps in and out
-- (its scrim may still fade: a fade is a state change, not movement).

export type Panel = MotionPolicy.Panel

-- The ink brush that wipes off (reveal) or over (cover) a panel. The authored wipe_ink sprite once
-- uploaded (its ragged hairs lead the stroke); until then an ink slab with a soft gradient edge.
local function inkWipe(object: GuiObject, reveal: boolean, seconds: number, done: (() -> ())?)
	local clip = Instance.new("Frame")
	clip.Name = "InkWipe"
	clip.BackgroundTransparency = 1
	clip.ClipsDescendants = true
	clip.AnchorPoint = Vector2.new(0.5, 0.5)
	clip.Position = UDim2.fromScale(0.5, 0.5)
	clip.Size = UDim2.new(1, 14, 1, 14) -- past the plate
	clip.ZIndex = 60
	local tween: Tween
	local sprite = Art.label("wipe_ink")
	if sprite then
		-- The sprite is ink for its first ~77 % and hairs after: covering, it runs in from the left
		-- hairs first; revealing, it is turned round and runs off to the right.
		sprite.Size = UDim2.fromScale(1.6, 1.2)
		sprite.AnchorPoint = Vector2.new(0, 0.5)
		sprite.Rotation = if reveal then 180 else 0
		sprite.ZIndex = 60
		sprite.Position = if reveal then UDim2.fromScale(-0.37, 0.5) else UDim2.fromScale(-1.6, 0.5)
		sprite.Parent = clip
		tween = TweenService:Create(
			sprite,
			info(seconds, Enum.EasingStyle.Quart, Enum.EasingDirection.InOut),
			{ Position = if reveal then UDim2.fromScale(1, 0.5) else UDim2.fromScale(0, 0.5) }
		)
	else
		local slab = Instance.new("Frame")
		slab.Name = "Slab"
		slab.BorderSizePixel = 0
		slab.BackgroundColor3 = Theme.line.ink
		slab.Size = UDim2.fromScale(1, 1)
		slab.ZIndex = 60
		slab:SetAttribute("TempArt", "inkWipe")
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(0, 20)
		round.Parent = slab
		-- A soft brush edge: transparent on one side, ink on the other; the offset carries it across.
		local gradient = Instance.new("UIGradient")
		gradient.Transparency = if reveal
			then NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.4, 1),
				NumberSequenceKeypoint.new(0.6, 0),
				NumberSequenceKeypoint.new(1, 0),
			})
			else NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(0.4, 0),
				NumberSequenceKeypoint.new(0.6, 1),
				NumberSequenceKeypoint.new(1, 1),
			})
		gradient.Offset = Vector2.new(-1, 0)
		gradient.Parent = slab
		slab.Parent = clip
		tween = TweenService:Create(
			gradient,
			info(seconds, Enum.EasingStyle.Quart, Enum.EasingDirection.InOut),
			{ Offset = Vector2.new(1, 0) }
		)
	end
	clip.Parent = object
	tween.Completed:Once(function()
		if reveal then
			clip:Destroy()
		end
		if done then
			done()
		end
	end)
	tween:Play()
end

-- Ends a running entrance at once, at its rest pose. A layout that re-places a panel calls this
-- first: an entrance tween captured the OLD rest Position, and left running it would carry the panel
-- back there after the layout moved it (seen on a phone canvas that resolved a frame late: Monster
-- Select's roster and ability card ended up below the screen).
function Motion.settle(object: GuiObject)
	local intro = intros[object]
	if not intro then
		return
	end
	intros[object] = nil
	for _, tween in intro.tweens do
		tween:Cancel()
	end
	object.Position = intro.rest
	object.Rotation = intro.lean
	Motion.scaleOf(object).Scale = 1
end

-- Settles every entrance still running on `owner` or inside it. UI/Kit.layout calls this before
-- each re-layout, so no screen's entrance can carry a panel back to a stale rest Position (the
-- Yard's starter choice lost its Confirm below a phone screen this way).
function Motion.settleWithin(owner: Instance)
	for object in intros do
		if object == owner or object:IsDescendantOf(owner) then
			Motion.settle(object)
		end
	end
end

-- A panel arrives with its authored move. `object` must already sit at its resting Position and
-- Rotation; it is visible when this returns (Reduced Motion: it simply is).
function Motion.panelIn(object: GuiObject, panel: Panel)
	object.Visible = true
	AudioPlayer.play(
		if MotionPolicy.entrance(panel) == "stamp" then "UI_Stamp" else "UI_Paper_Open"
	)
	if Motion.plan("panel").mode ~= "full" then
		return
	end
	Motion.settle(object)
	local style = MotionPolicy.entrance(panel)
	local rest = object.Position
	local lean = object.Rotation
	local scale = Motion.scaleOf(object)
	scale.Scale = 1
	if style == "paperSlide" then
		object.Position = rest + UDim2.fromOffset(-10, 44)
		object.Rotation = lean - 2.5
		local move = TweenService:Create(object, info(0.26, Enum.EasingStyle.Quint), {
			Position = rest,
			Rotation = lean,
		})
		track(object, rest, lean, { move })
		move:Play()
	elseif style == "unfold" then
		scale.Scale = 0.84
		object.Rotation = lean - 3
		object.Position = rest + UDim2.fromOffset(0, 18)
		local grow = TweenService:Create(scale, info(0.28, Enum.EasingStyle.Back), { Scale = 1 })
		local move = TweenService:Create(object, info(0.24, Enum.EasingStyle.Quint), {
			Position = rest,
			Rotation = lean,
		})
		track(object, rest, lean, { grow, move })
		grow:Play()
		move:Play()
	elseif style == "stamp" then
		Motion.stamp(object, lean)
	else
		object.Position = rest + UDim2.fromOffset(0, 12)
		local move =
			TweenService:Create(object, info(0.3, Enum.EasingStyle.Quint), { Position = rest })
		track(object, rest, lean, { move })
		move:Play()
		inkWipe(object, true, 0.34)
	end
end

-- A panel leaves with its authored move, then `done` runs (destroy it there). The panel is inert
-- from the FIRST frame of the close, not the end of the animation: no click, tap or gamepad focus
-- reaches it or anything in it (UI/Ink/InputGate, the INACTIVE CONTRACT). Reduced Motion: `done`
-- runs now.
function Motion.panelOut(object: GuiObject, panel: Panel, done: () -> ())
	InputGate.makeInert(object)
	AudioPlayer.play("UI_Paper_Close")
	local plan = Motion.plan("exit")
	if plan.mode ~= "full" or not object.Parent then
		done()
		return
	end
	local style = MotionPolicy.entrance(panel)
	local seconds = plan.seconds
	local finished = false
	local function finish()
		if not finished then
			finished = true
			done()
		end
	end
	local scale = Motion.scaleOf(object)
	if style == "paperSlide" then
		TweenService
			:Create(object, info(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Position = object.Position + UDim2.fromOffset(12, 70),
				Rotation = object.Rotation + 3,
			})
			:Play()
		TweenService:Create(scale, info(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Scale = 0.94,
		}):Play()
	elseif style == "unfold" then
		TweenService:Create(scale, info(seconds, Enum.EasingStyle.Back, Enum.EasingDirection.In), {
			Scale = 0.8,
		}):Play()
		TweenService
			:Create(object, info(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Rotation = object.Rotation + 2,
			})
			:Play()
	elseif style == "stamp" then
		TweenService
			:Create(scale, info(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Scale = 1.08,
			})
			:Play()
	else
		inkWipe(object, false, seconds + 0.06, finish)
	end
	task.delay(seconds + 0.08, finish)
end

-- Closes a mounted screen part: its panel leaves (above), its scrim fades, then `container` (the
-- layer, frame or ScreenGui that holds both) is destroyed. Safe to call on something already gone.
function Motion.dismiss(container: Instance, panel: GuiObject?, kind: Panel, scrim: GuiObject?)
	-- Inert from the first frame of the close (a ScreenGui layer: everything on it).
	if container:IsA("GuiObject") then
		InputGate.makeInert(container)
	else
		for _, child in container:GetChildren() do
			if child:IsA("GuiObject") then
				InputGate.makeInert(child)
			end
		end
	end
	if scrim and scrim:IsA("Frame") then
		Motion.fade(scrim, { BackgroundTransparency = 1 }, Theme.motion.panelOut)
	end
	local function gone()
		if container.Parent then
			container:Destroy()
		end
	end
	if panel and panel.Parent then
		Motion.panelOut(panel, kind, gone)
	else
		gone()
	end
end

-- Idle micro-motion ----------------------------------------------------------------------------------
-- Alive touches on resting things: a slip sways on its pin, a ready candle rim flickers. Tween
-- loops and tween-chained legs only (never a per-frame loop), all far under the 1 Hz UI pulse cap.
-- Reduced Motion stops every one of them (Reduced Flash stops the flicker) and they come back when
-- the setting is turned off again; each thing rests in its still pose meanwhile.

type Idle = {
	kind: MotionPolicy.Kind,
	start: (Idle) -> (),
	rest: () -> (),
	tween: Tween?,
}
local idles: { [Instance]: Idle } = {}

local function allowed(kind: MotionPolicy.Kind): boolean
	return Motion.plan(kind).mode == "full"
end

local function halt(entry: Idle)
	local tween = entry.tween
	entry.tween = nil
	if tween then
		tween:Cancel()
	end
	entry.rest()
end

function syncIdles()
	for _, entry in idles do
		if allowed(entry.kind) then
			if not entry.tween then
				entry.start(entry)
			end
		elseif entry.tween then
			halt(entry)
		end
	end
end

local function register(target: Instance, entry: Idle)
	Motion.stopIdle(target)
	idles[target] = entry
	target.Destroying:Once(function()
		if idles[target] == entry then
			idles[target] = nil
			local tween = entry.tween
			entry.tween = nil
			if tween then
				tween:Cancel()
			end
		end
	end)
	if allowed(entry.kind) then
		entry.start(entry)
	end
end

-- Stops a thing's idle motion and puts it back in its still pose.
function Motion.stopIdle(target: Instance)
	local entry = idles[target]
	if entry then
		idles[target] = nil
		halt(entry)
	end
end

-- PAPER SWAY: a pinned slip rocks gently around its lean (±`degrees`, one leg every `seconds`).
function Motion.sway(object: GuiObject, lean: number, degrees: number?, seconds: number?)
	local swing = degrees or 0.7
	local leg = seconds or MotionPolicy.plan("idle", false, false).seconds
	register(object, {
		kind = "idle",
		tween = nil,
		start = function(entry)
			object.Rotation = lean - swing
			local tween = TweenService:Create(
				object,
				TweenInfo.new(leg, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
				{ Rotation = lean + swing }
			)
			entry.tween = tween
			tween:Play()
		end,
		rest = function()
			object.Rotation = lean
		end,
	})
end

-- CANDLE FLICKER: a candle-lit edge breathes between `low` and `high` transparency in uneven legs
-- (0.5–1.1 s each, chained on Completed), never faster than the 1 Hz UI pulse cap.
function Motion.flicker(target: UIStroke | GuiObject, property: string, low: number, high: number)
	local random = Random.new()
	local entry: Idle
	entry = {
		kind = "flicker",
		tween = nil,
		start = function(self)
			local function leg()
				if idles[target] ~= self or not allowed("flicker") then
					return
				end
				local goal = { [property] = random:NextNumber(low, high) }
				local tween = TweenService:Create(
					target,
					info(
						random:NextNumber(0.5, 1.1),
						Enum.EasingStyle.Sine,
						Enum.EasingDirection.InOut
					),
					goal
				)
				self.tween = tween
				tween.Completed:Once(function(state: Enum.PlaybackState)
					if state == Enum.PlaybackState.Completed and self.tween == tween then
						leg()
					end
				end)
				tween:Play()
			end
			leg()
		end,
		rest = function()
			(target :: any)[property] = low
		end,
	}
	register(target, entry)
end

return table.freeze(Motion)
