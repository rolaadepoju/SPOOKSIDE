--!strict
-- Button feel: the ONE way every important control answers the player (UI overhaul 2026-10-15).
-- PLAY, READY, EQUIP, CHOOSE, YES / LOOK AGAIN, claims, tabs, close and every other Ink control
-- wire their hit area here instead of Roblox's AutoButtonColor:
--
--   rest      the face sits on its ink plate
--   hover     the face lifts off its plate (the plate shows deeper), the ink edge thickens, a soft
--             candle glow wakes behind it
--   focus     gamepad selection: as hover with a stronger glow, plus the candle focus mat
--             (Ink/Focus, the control's SelectionImageObject)
--   press     a squash (Ink Snap), the face sinks onto its plate, the edge thickens most
--   disabled  no lift, no glow, no squash; the authored disabled face (hatched, broken edge) or
--             the shade material; still focusable, and a press shakes it (it says why elsewhere)
--
-- With the authored button plates uploaded (Ink/Art button_plate_*), the face swaps to the state's
-- texture (Shapes.setState); until then the TEMP edge and plate are animated. Reduced Motion: every
-- change lands at once (no squash, no lift), the state is still shown.
--
-- Sound (Presentation/Audio/AudioPlayer, cues in Shared/Audio/SoundRegistry, silent until approved):
-- hover whispers (rate-limited, so a sweep across a row is not a slot machine; never on touch),
-- gamepad focus ticks only where the focus comes to rest, and a press plays its `sound` kind
-- (primary, secondary, back, tab or none). A disabled control makes no sound.

local Theme = require(script.Parent.Parent.Theme)
local Art = require(script.Parent.Art)
local Motion = require(script.Parent.Motion)
local Shapes = require(script.Parent.Shapes)
local AudioPlayer = require(script.Parent.Parent.Parent.Presentation.Audio.AudioPlayer)

local Feel = {}

export type State = "rest" | "hover" | "focus" | "press" | "disabled"
export type Sound = AudioPlayer.Press

export type Options = {
	hit: GuiButton,
	holder: GuiObject, -- what squashes
	shape: Shapes.Shape?, -- its face, plate and edge (nil: squash and glow only)
	glow: boolean?, -- the candle glow on hover and focus (default true)
	round: boolean?, -- a round control (seals): a round glow
	straighten: boolean?, -- a tilted control levels while hovered or focused
	enabled: (() -> boolean)?,
	sound: Sound?, -- the press sound (default "secondary")
}

export type Handle = {
	refresh: () -> (), -- re-reads `enabled` (call after enabling or disabling the control)
	state: () -> State,
}

local GLOW_HOVER = 0.7
local GLOW_FOCUS = 0.5

-- The candle glow behind a control: the authored soft glow once uploaded, else a TEMP soft ring.
local function makeGlow(holder: GuiObject, round: boolean): (GuiObject, (number) -> ())
	local image = Art.label("glow_soft")
	if image then
		image.Name = "CandleGlow"
		image.AnchorPoint = Vector2.new(0.5, 0.5)
		image.Position = UDim2.fromScale(0.5, 0.5)
		image.Size = UDim2.new(1, 48, 1, 48)
		image.ImageColor3 = Theme.palette.candleBright
		image.ImageTransparency = 1
		image.ZIndex = 0
		image.Parent = holder
		return image,
			function(alpha: number)
				Motion.tween(image, Theme.motion.hover, { ImageTransparency = alpha })
			end
	end
	local ring = Instance.new("Frame")
	ring.Name = "CandleGlow"
	ring.BackgroundTransparency = 1
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.5)
	ring.Size = UDim2.new(1, 8, 1, 8)
	ring.ZIndex = 0
	ring:SetAttribute("TempArt", "candleGlow")
	local corner = Instance.new("UICorner")
	corner.CornerRadius = if round then UDim.new(1, 0) else UDim.new(0, 20)
	corner.Parent = ring
	local stroke = Instance.new("UIStroke")
	stroke.Color = Theme.palette.candleBright
	stroke.Thickness = 7
	stroke.Transparency = 1
	stroke.Parent = ring
	ring.Parent = holder
	return ring,
		function(alpha: number)
			-- The ring is a wide soft stroke: more transparent than the image glow for the same alpha.
			local goal = if alpha >= 1 then 1 else 0.35 + alpha * 0.6
			Motion.tween(stroke, Theme.motion.hover, { Transparency = goal })
		end
end

function Feel.wire(o: Options): Handle
	local hit, holder, shape = o.hit, o.holder, o.shape
	hit.AutoButtonColor = false
	local enabled = o.enabled or function()
		return true
	end
	local hovering, focused, pressing = false, false, false
	local current: State = "rest"
	local baseRotation = holder.Rotation
	local plate = shape and shape.plate
	local plateRest = if plate then plate.Position else nil
	local stroke: UIStroke? = nil
	local strokeRest = 0
	local setGlow: ((number) -> ())? = nil

	local function edge(): UIStroke?
		if not shape or shape.face:IsA("ImageLabel") then
			return nil
		end
		local found = shape.face:FindFirstChildOfClass("UIStroke")
		if found and found.Transparency < 1 then
			return found
		end
		return nil
	end

	local function glow(alpha: number)
		if o.glow == false then
			return
		end
		if not setGlow then
			if alpha >= 1 then
				return
			end
			local _, set = makeGlow(holder, o.round == true)
			setGlow = set
		end
		(setGlow :: (number) -> ())(alpha)
	end

	local function apply(next: State)
		local previous = current
		if next == previous then
			return
		end
		current = next
		-- The ink edge: remember its resting width when it first leaves rest.
		if previous == "rest" or previous == "disabled" then
			stroke = edge()
			strokeRest = if stroke then stroke.Thickness else 0
		end
		local artState: Shapes.State = if next == "focus"
			then "hover"
			elseif next == "hover" or next == "press" or next == "disabled" then next
			else "rest"
		local authored = shape ~= nil and shape.setState(artState)
		local lift = if next == "hover" or next == "focus"
			then 1.6
			elseif next == "press" then 0.35
			else 1
		if plate and plateRest then
			local offset = Vector2.new(plateRest.X.Offset, plateRest.Y.Offset) * lift
			Motion.tween(plate, Theme.motion.hover, {
				Position = UDim2.new(
					plateRest.X.Scale,
					math.round(offset.X),
					plateRest.Y.Scale,
					math.round(offset.Y)
				),
			})
		end
		local s = stroke
		if s and not authored then
			local extra = if next == "press"
				then 1.5
				elseif next == "hover" or next == "focus" then 1
				else 0
			Motion.tween(s, Theme.motion.hover, { Thickness = strokeRest + extra })
		end
		glow(if next == "focus" then GLOW_FOCUS elseif next == "hover" then GLOW_HOVER else 1)
		if next == "press" then
			Motion.pressIn(holder)
		elseif previous == "press" then
			Motion.pressOut(holder)
		end
		if o.straighten then
			local level = next == "hover" or next == "focus" or next == "press"
			Motion.tween(
				holder,
				Theme.motion.focus,
				{ Rotation = if level then 0 else baseRotation }
			)
		end
	end

	local function refresh()
		if not enabled() then
			apply("disabled")
		elseif pressing then
			apply("press")
		elseif focused then
			apply("focus")
		elseif hovering then
			apply("hover")
		else
			apply("rest")
		end
	end

	hit.MouseEnter:Connect(function()
		hovering = true
		refresh()
		if current == "hover" then
			AudioPlayer.hover()
		end
	end)
	hit.MouseLeave:Connect(function()
		hovering = false
		pressing = false
		refresh()
	end)
	hit.SelectionGained:Connect(function()
		focused = true
		refresh()
		if enabled() then
			AudioPlayer.focus()
		end
	end)
	hit.SelectionLost:Connect(function()
		focused = false
		pressing = false
		refresh()
	end)
	local lastDown = -math.huge
	hit.MouseButton1Down:Connect(function()
		lastDown = os.clock()
		pressing = true
		refresh()
		if enabled() then
			AudioPlayer.press(o.sound)
		end
	end)
	hit.MouseButton1Up:Connect(function()
		pressing = false
		refresh()
	end)
	-- A gamepad A or a keyboard activation has no button-down: it gets a short press blip.
	hit.Activated:Connect(function()
		if current == "press" or not enabled() or os.clock() - lastDown < 0.8 then
			return -- a click or tap already pressed it
		end
		pressing = true
		refresh()
		AudioPlayer.press(o.sound)
		task.delay(Theme.motion.pressIn + 0.03, function()
			pressing = false
			if hit.Parent then
				refresh()
			end
		end)
	end)
	refresh()
	return {
		refresh = refresh,
		state = function()
			return current
		end,
	}
end

return table.freeze(Feel)
