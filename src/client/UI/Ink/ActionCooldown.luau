--!strict
-- The action cooldown dial (UI_COMPONENT_LIBRARY_V1 TouchActionButton: Ready · Cooldown · Pressed
-- · Carrying · Disabled; FINAL_PASS_V1_1 §5 "cooldown ring 36"). One component for every action
-- on every input: it sits ON the action's icon, in the keyboard/gamepad action row and on the
-- touch seals alike, and draws a UX/ActionCooldownView View:
--   COOLING      an ink shroud over the icon wipes away clockwise from 12 o'clock as the cooldown
--                runs; the rim goes dim moon; long cooldowns add a small numeral badge in their
--                final seconds (never a big number in the middle)
--   READY        a candle rim (an ink rim on the candle Grab seal)
--   CONTEXT      the rim takes the pumpkin (Grab reads THROW while carrying)
--   PRESSED      the shroud closes at once: the cooldown the press starts continues from it, and
--                a refused press simply opens it again
--   READY_AGAIN  the small Candle Wake (Ink/Motion.candleWake): the rim flares and the dial snaps
--                a touch. Reduced Motion: the rim fades in. Reduced Flash: no brightening
--   DISABLED     a flat veil and no rim: a press would do nothing
-- The wipe is TweenService on two UIGradient rotations, set up once per cooldown: no per-frame
-- Lua. It is information, not decoration, so it runs (slow, linear, flat) under Reduced Motion.
--
-- ActionCooldown.track drives one action: it steps the view model when what it reads changes,
-- when the player presses, and at the moments the view changes on its own (View.nextCheck, one
-- task.delay at a time), and hands each View to the screen.
--
-- TEMP ART: shroud, veil, rim and badge are runtime frames (TempArt "cooldownDial"). The approved
-- build is the exported ring with a runtime UIGradient (FINAL_PASS_V1_1 §6).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local ActionCooldownView = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UX"):WaitForChild("ActionCooldownView")
)
local Theme = require(script.Parent.Parent.Theme)
local Motion = require(script.Parent.Motion)
local Type = require(script.Parent.Type)
local Art = require(script.Parent.Art)

local ActionCooldown = {}

export type View = ActionCooldownView.View

-- What the dial sits on: a night plaque or seal, or the candle Grab seal.
export type Face = "night" | "candle"

export type Options = {
	parent: GuiObject, -- the dial fills it (kept square) and sits over its icon
	face: Face?,
	rim: number?, -- rim thickness, canvas pixels (default 2)
	numeral: boolean?, -- the small final-seconds numeral badge (default on)
	numeralSize: number?, -- the badge's largest text size, canvas pixels (default 22)
	zIndex: number?, -- among the parent's children (above the icon)
	name: string?,
}

export type Dial = {
	holder: Frame,
	set: (View) -> (),
	destroy: () -> (),
}

type Palette = {
	shroud: Color3,
	shroudAlpha: number,
	veil: Color3,
	veilAlpha: number,
	rim: { [string]: Color3 }, -- by state; DISABLED has none
}

local PALETTES: { [Face]: Palette } = {
	night = {
		shroud = Theme.surface.scrim,
		shroudAlpha = 0.28,
		veil = Theme.surface.scrim,
		veilAlpha = 0.42,
		rim = {
			READY = Theme.state.focus,
			CONTEXT = Theme.accent.objective,
			PRESSED = Theme.surface.candlePressed,
			COOLING = Theme.line.moon,
			READY_AGAIN = Theme.state.focus,
		},
	},
	candle = {
		shroud = Theme.line.ink,
		shroudAlpha = 0.42,
		veil = Theme.line.ink,
		veilAlpha = 0.5,
		rim = {
			READY = Theme.line.ink,
			CONTEXT = Theme.line.ink,
			PRESSED = Theme.line.ink,
			COOLING = Theme.surface.candlePressed,
			READY_AGAIN = Theme.line.ink,
		},
	},
}

-- Transparent below the gradient's midline, opaque beyond it: rotating it sweeps a half-plane
-- edge through the dial's centre.
local HALF_STEP = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.5, 1),
	NumberSequenceKeypoint.new(0.502, 0),
	NumberSequenceKeypoint.new(1, 0),
})

-- A cooldown end that moved by less than this keeps the running wipe (seconds).
local RETIME = 0.05

local function disc(parent: Instance, name: string, color: Color3, alpha: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = alpha
	frame.Size = UDim2.fromScale(1, 1)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = frame
	frame.Parent = parent
	return frame
end

function ActionCooldown.dial(o: Options): Dial
	local face: Face = o.face or "night"
	local palette = PALETTES[face]
	local holder = Instance.new("Frame")
	holder.Name = o.name or "Cooldown"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.5)
	holder.Size = UDim2.fromScale(1, 1)
	holder.ZIndex = o.zIndex or 2
	holder:SetAttribute("TempArt", "cooldownDial")
	local square = Instance.new("UIAspectRatioConstraint")
	square.AspectRatio = 1
	square.Parent = holder

	-- The shroud: two clipped halves, each a full disc whose gradient edge sweeps its side. With
	-- the swept angle a (0 → 360, clockwise from 12 o'clock), the right half's gradient turns
	-- min(a, 180) and the left half's max(a, 180): what stays opaque is the arc from a to 12.
	local shroud = Instance.new("Frame")
	shroud.Name = "Shroud"
	shroud.BackgroundTransparency = 1
	shroud.Size = UDim2.fromScale(1, 1)
	shroud.ZIndex = 1
	shroud.Visible = false
	shroud.Parent = holder
	local function half(x: number): UIGradient
		local clip = Instance.new("Frame")
		clip.Name = if x == 0 then "Left" else "Right"
		clip.BackgroundTransparency = 1
		clip.ClipsDescendants = true
		clip.Size = UDim2.fromScale(0.5, 1)
		clip.Position = UDim2.fromScale(x, 0)
		clip.Parent = shroud
		local cover = disc(clip, "Disc", palette.shroud, palette.shroudAlpha)
		cover.Size = UDim2.fromScale(2, 1)
		cover.Position = UDim2.fromScale(-2 * x, 0)
		local gradient = Instance.new("UIGradient")
		gradient.Transparency = HALF_STEP
		gradient.Parent = cover
		return gradient
	end
	local left = half(0)
	local right = half(0.5)

	local veil = disc(holder, "Veil", palette.veil, palette.veilAlpha)
	veil.ZIndex = 2
	veil.Visible = false

	local thickness = o.rim or 2
	local rimFrame = Instance.new("Frame")
	rimFrame.Name = "Rim"
	rimFrame.BackgroundTransparency = 1
	-- UIStroke draws outside its frame: inset by its thickness so the rim stays on the dial.
	rimFrame.Position = UDim2.fromOffset(thickness, thickness)
	rimFrame.Size = UDim2.new(1, -2 * thickness, 1, -2 * thickness)
	rimFrame.ZIndex = 3
	local rimCorner = Instance.new("UICorner")
	rimCorner.CornerRadius = UDim.new(1, 0)
	rimCorner.Parent = rimFrame
	local rim = Instance.new("UIStroke")
	rim.Thickness = thickness
	rim.Color = palette.rim.READY
	rim.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	rim.Parent = rimFrame
	rimFrame.Parent = holder

	-- The candle ring: a soft candle halo just outside the rim that flickers (Motion.flicker, tween
	-- legs ≤ 1 Hz) while the action is READY; still under Reduced Motion / Reduced Flash, hidden in
	-- every other state. The authored dial_candle_ring texture once uploaded.
	local haloImage = Art.label("dial_candle_ring")
	local halo: GuiObject
	local haloTarget: Instance
	local haloProperty: string
	if haloImage then
		haloImage.Name = "CandleRing"
		haloImage.AnchorPoint = Vector2.new(0.5, 0.5)
		haloImage.Position = UDim2.fromScale(0.5, 0.5)
		haloImage.Size = UDim2.fromScale(1.22, 1.22)
		haloImage.ImageColor3 = Theme.palette.candleBright
		haloImage.ZIndex = 3
		halo, haloTarget, haloProperty = haloImage, haloImage, "ImageTransparency"
	else
		local ring = Instance.new("Frame")
		ring.Name = "CandleRing"
		ring.BackgroundTransparency = 1
		ring.AnchorPoint = Vector2.new(0.5, 0.5)
		ring.Position = UDim2.fromScale(0.5, 0.5)
		ring.Size = UDim2.new(1, 4, 1, 4)
		ring.ZIndex = 3
		local ringCorner = Instance.new("UICorner")
		ringCorner.CornerRadius = UDim.new(1, 0)
		ringCorner.Parent = ring
		local ringStroke = Instance.new("UIStroke")
		ringStroke.Color = Theme.palette.candleBright
		ringStroke.Thickness = math.max(2, thickness + 1)
		ringStroke.Transparency = 0.6
		ringStroke.Parent = ring
		halo, haloTarget, haloProperty = ring, ringStroke, "Transparency"
	end
	halo.Visible = false
	halo.Parent = holder
	local flickering = false
	local function candle(on: boolean)
		halo.Visible = on
		if on and not flickering then
			flickering = true
			Motion.flicker(haloTarget :: any, haloProperty, 0.55, 0.85)
		elseif not on and flickering then
			flickering = false
			Motion.stopIdle(haloTarget)
		end
	end

	-- The final-seconds badge: a small ink disc at the bottom-right edge with the numeral.
	local showNumeral = o.numeral ~= false
	local badge = disc(holder, "Badge", Theme.surface.scrim, 0.12)
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.Position = UDim2.fromScale(0.86, 0.86)
	badge.Size = UDim2.fromScale(0.44, 0.44)
	badge.ZIndex = 4
	badge.Visible = false
	local numeral = Type.label({
		parent = badge,
		text = "",
		role = Theme.type.hudNumber,
		size = o.numeralSize or 22,
		color = Theme.text.onNight,
		align = Enum.TextXAlignment.Center,
		box = UDim2.fromScale(1, 1),
		scaled = true,
		name = "Numeral",
	})

	local tweens: { Tween } = {}
	local function stopWipe()
		for _, tween in tweens do
			tween:Cancel()
		end
		table.clear(tweens)
	end
	local function setAngle(a: number)
		right.Rotation = math.clamp(a, 0, 180)
		left.Rotation = math.clamp(a, 180, 360)
	end
	-- Opens the shroud from `fraction` still to run to nothing over `seconds`, at one steady rate:
	-- the right half first, then the left half (a delayed tween), both linear.
	local function wipe(fraction: number, seconds: number)
		stopWipe()
		local from = (1 - math.clamp(fraction, 0, 1)) * 360
		setAngle(from)
		if seconds <= 0 or from >= 360 then
			setAngle(360)
			return
		end
		local rightSeconds = seconds * math.max(0, 180 - from) / (360 - from)
		if rightSeconds > 0 then
			local first = TweenService:Create(
				right,
				TweenInfo.new(rightSeconds, Enum.EasingStyle.Linear),
				{ Rotation = 180 }
			)
			first:Play()
			table.insert(tweens, first)
		end
		local second = TweenService:Create(
			left,
			TweenInfo.new(
				seconds - rightSeconds,
				Enum.EasingStyle.Linear,
				Enum.EasingDirection.Out,
				0,
				false,
				rightSeconds
			),
			{ Rotation = 360 }
		)
		second:Play()
		table.insert(tweens, second)
	end

	local current: View? = nil
	local function set(view: View)
		local previous = current
		current = view
		local state = view.state
		if view.remaining > 0 then
			-- A new cooldown (or one re-timed past RETIME) starts its wipe at its true share; the
			-- same one, stepped again (a numeral tick, a disabled spell), keeps the running wipe.
			if
				previous == nil
				or previous.remaining <= 0
				or previous.episode ~= view.episode
				or math.abs(previous.endsAt - view.endsAt) > RETIME
			then
				wipe(view.fraction, view.remaining)
			end
		else
			stopWipe()
			setAngle(if state == "PRESSED" then 0 else 360)
		end
		shroud.Visible = view.remaining > 0 or state == "PRESSED"
		veil.Visible = state == "DISABLED"
		candle(state == "READY")
		local color = palette.rim[state]
		if color and state == "READY_AGAIN" and (previous == nil or previous.state ~= state) then
			Motion.candleWake(holder, rim, color)
		elseif color then
			rim.Color = color
			rim.Transparency = 0
		else
			rim.Transparency = 1
		end
		local number = view.numeral
		badge.Visible = showNumeral and number ~= nil
		if number then
			numeral.Text = tostring(number)
		end
	end

	holder.Destroying:Connect(stopWipe)
	holder.Parent = o.parent
	return {
		holder = holder,
		set = set,
		destroy = function()
			stopWipe()
			holder:Destroy()
		end,
	}
end

export type Tracker = {
	-- Re-reads the action's input: deferred (coalesced to once per frame) unless `now`.
	refresh: (now: boolean?) -> (),
	-- The player pressed the action (a touch button went down, the body's held flag rose).
	press: () -> (),
	view: () -> View?,
	destroy: () -> (),
}

-- Drives one action's view: `read` gives its ActionCooldownView.Input (nil: nothing to show yet),
-- `clock` the simulation clock (Gameplay/Simulation.clock), `apply` receives every new View.
function ActionCooldown.track(
	read: () -> ActionCooldownView.Input?,
	clock: () -> number,
	apply: (View) -> ()
): Tracker
	local memory = ActionCooldownView.new()
	local alive = true
	local pending = false
	local timer: thread? = nil
	local last: View? = nil

	local function evaluate()
		pending = false
		if not alive then
			return
		end
		local input = read()
		if not input then
			return
		end
		local view = ActionCooldownView.step(memory, input)
		last = view
		if timer then
			task.cancel(timer)
			timer = nil
		end
		local wait = view.nextCheck
		if wait then
			-- A hair past the boundary, so the next step lands on the new side of it.
			timer = task.delay(wait + 0.02, function()
				timer = nil
				evaluate()
			end)
		end
		apply(view)
	end

	local function refresh(now: boolean?)
		if now then
			evaluate()
		elseif not pending then
			pending = true
			task.defer(evaluate)
		end
	end

	return {
		refresh = refresh,
		press = function()
			ActionCooldownView.press(memory, clock())
			refresh()
		end,
		view = function(): View?
			return last
		end,
		destroy = function()
			alive = false
			if timer then
				task.cancel(timer)
				timer = nil
			end
		end,
	}
end

return table.freeze(ActionCooldown)
