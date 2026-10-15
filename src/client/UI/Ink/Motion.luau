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

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local MotionPolicy = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UX"):WaitForChild("MotionPolicy")
)
local Theme = require(script.Parent.Parent.Theme)

local M = Theme.motion

local Motion = {}

local reducedMotion = false
local reducedFlash = false

function Motion.setReduced(motion: boolean, flash: boolean)
	reducedMotion = motion
	reducedFlash = flash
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

-- Slides in from an edge offset (toasts, panels, reward tiles); Reduced Motion: appears in place
-- (callers fade it). `object` must start at its resting Position.
function Motion.enter(object: GuiObject, from: Vector2, seconds: number?)
	if Motion.plan("panel").mode ~= "full" then
		return
	end
	local rest = object.Position
	object.Position = rest + UDim2.fromOffset(from.X, from.Y)
	Motion.tween(object, seconds or M.panelIn, { Position = rest }, Enum.EasingStyle.Quint)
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
	task.delay(delay or 0, function()
		if not object.Parent then
			return
		end
		object.Position = rest - UDim2.fromOffset(0, 46)
		object.Rotation = lean - 9
		object.Visible = true
		TweenService:Create(object, info(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = rest,
			Rotation = lean + 3,
		}):Play()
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
	task.delay(delay or 0, function()
		if not object.Parent then
			return
		end
		object.Position = rest + UDim2.fromOffset(0, rise or 70)
		object.Visible = true
		TweenService:Create(
			object,
			info(0.34, Enum.EasingStyle.Quart),
			{ Position = rest - UDim2.fromOffset(0, 5) }
		):Play()
		task.delay(0.34, function()
			TweenService
				:Create(object, info(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
					Position = rest,
				})
				:Play()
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

-- GHOST_GLIDE: a long soft drift sideways into place (the Ghost's own entrance).
function Motion.ghostGlide(object: GuiObject, from: Vector2, delay: number?)
	local rest = object.Position
	if not revealing() then
		object.Visible = true
		return
	end
	object.Visible = false
	task.delay(delay or 0, function()
		if not object.Parent then
			return
		end
		object.Position = rest + UDim2.fromOffset(from.X, from.Y)
		object.Visible = true
		TweenService:Create(object, info(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {
			Position = rest,
		}):Play()
	end)
end

return table.freeze(Motion)
