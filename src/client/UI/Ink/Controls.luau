--!strict
-- Interactive pieces (UI_COMPONENT_LIBRARY_V1 §3): ticket buttons (candle = the one primary
-- action, paper = secondary, quiet = tertiary on night, danger), round seals (Settings, back,
-- close), the Gate Ticket's index tabs, steppers and toggles. All built on Ink/Shapes (TEMP art
-- until the exports exist), all gamepad-focusable with the candle mat, all pressing with the Ink
-- Snap squash. A disabled control stays focusable and says why elsewhere, never just greys out.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Lettering =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UX"):WaitForChild("Lettering"))
local Theme = require(script.Parent.Parent.Theme)
local Shapes = require(script.Parent.Shapes)
local Motion = require(script.Parent.Motion)
local Type = require(script.Parent.Type)
local Icons = require(script.Parent.Icons)
local Focus = require(script.Parent.Focus)
local Glyphs = require(script.Parent.Glyphs)
local Feel = require(script.Parent.Feel)
local InputGate = require(script.Parent.InputGate)

local Controls = {}

-- The one way a control's press reaches its callback (the INACTIVE CONTRACT, Shared/UX/
-- InputOwnership): a press fires only while the control is on screen (itself and every ancestor
-- visible, its ScreenGui enabled) and not covered by a modal, whatever the engine delivered.
-- Hand-built clickables outside Ink use this too; nothing else connects Activated or
-- MouseButton1Click for a callback.
function Controls.onActivated(hit: GuiButton, callback: () -> ())
	hit.Activated:Connect(function()
		if InputGate.allows(hit, "fire") then
			callback()
		end
	end)
end

export type Style = "candle" | "paper" | "quiet" | "danger"

local STYLE_MATERIAL: { [Style]: Shapes.Material } = {
	candle = "candle",
	paper = "paperRaised",
	quiet = "nightRaised",
	danger = "paperRaised",
}

local function textColor(style: Style): Color3
	if style == "quiet" then
		return Theme.text.onNight
	elseif style == "danger" then
		return Theme.state.dangerInk
	end
	return Theme.text.onPaper
end

-- The transparent hit area every control uses: one Selectable TextButton over the shape.
local function hitArea(holder: Frame, name: string?): TextButton
	local hit = Instance.new("TextButton")
	hit.Name = name or "Hit"
	hit.Text = ""
	hit.AutoButtonColor = false
	hit.BackgroundTransparency = 1
	hit.Size = UDim2.fromScale(1, 1)
	hit.ZIndex = 5
	hit.Parent = holder
	return hit
end

export type ButtonOptions = {
	parent: Instance,
	text: string,
	style: Style?,
	size: UDim2?,
	position: UDim2?,
	anchor: Vector2?,
	order: number?,
	name: string?,
	icon: Icons.Name?,
	glyph: string?, -- a menu glyph shown on the left for controller players ("confirm", "back"…)
	small: boolean?,
	display: boolean?, -- the big moment word (READY, JUMP IN) in the display face (TEMP_FONT)
	-- The face is SPOOKSIDE lettering (Shared/UX/Lettering) whenever an uploaded image says the
	-- button's text (READY, JUMP IN, PLAY NEXT); otherwise, and while pending, the text label.
	-- The text stays the semantic label either way.
	lettering: boolean?,
	sound: Feel.Sound?, -- the press sound; default: back for a back glyph, primary for candle
	onClick: () -> (),
}

export type Button = {
	holder: Frame,
	button: TextButton,
	shape: Shapes.Shape,
	label: TextLabel,
	setText: (string) -> (),
	setEnabled: (boolean) -> (),
	setStyle: (Style) -> (),
	enabled: () -> boolean,
	-- Locks a committed choice (READY): the face clears for the stamp the caller lands on it, a
	-- press only nudges it, and it stays focusable and lit (never the disabled look).
	lock: () -> (),
}

-- The tint of a lettering face per style: a pale cut-paper face on candle and night, candle on
-- paper; the ink outline in the image does the edge.
local function letteringTint(style: Style): Color3
	if style == "paper" then
		return Theme.palette.candleDeep
	elseif style == "danger" then
		return Theme.state.dangerInk
	end
	return Theme.surface.paperRaised
end

function Controls.button(o: ButtonOptions): Button
	local style: Style = o.style or "paper"
	local shape = Shapes.new({
		kind = "ticket",
		material = STYLE_MATERIAL[style],
		parent = o.parent,
		size = o.size or UDim2.fromOffset(260, 56),
		position = o.position,
		anchor = o.anchor,
		name = o.name or "Button",
		order = o.order,
		plate = if style == "quiet"
			then "night"
			elseif o.display then "l"
			elseif style == "candle" then "m"
			else "s",
		padding = 10,
	})
	local holder = shape.holder
	local row = Instance.new("Frame")
	row.Name = "Row"
	row.BackgroundTransparency = 1
	row.Size = UDim2.fromScale(1, 1)
	row.Parent = shape.content
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Padding = UDim.new(0, 8)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = row
	local role = if o.display
		then Theme.type.hero
		elseif o.small then Theme.type.buttonSmall
		else Theme.type.button
	if o.glyph then
		local cap = Glyphs.cap(row, o.glyph, math.floor(role.size * 1.2), true)
		cap.holder.LayoutOrder = 0
	end
	if o.icon then
		local icon = Icons.new(o.icon, math.floor(role.size * 1.1), row, textColor(style))
		icon.LayoutOrder = 1
	end
	local label = Type.label({
		parent = row,
		text = o.text,
		role = role,
		color = textColor(style),
		align = Enum.TextXAlignment.Center,
		box = UDim2.fromScale(0, 1),
		order = 2,
	})
	label.AutomaticSize = Enum.AutomaticSize.X
	-- The lettering face: fitted to the row's height at the word's own aspect, beside the glyph.
	local art: ImageLabel? = nil
	local artAspect: UIAspectRatioConstraint? = nil
	local function showLettering(text: string)
		local entry = if o.lettering then Lettering.forWord(text) else nil
		local image = entry and Lettering.image(entry.name)
		if entry and image then
			local shown: ImageLabel
			if art then
				shown = art
			else
				local picture = Instance.new("ImageLabel")
				picture.Name = "Lettering"
				picture.BackgroundTransparency = 1
				picture.ScaleType = Enum.ScaleType.Fit
				picture.Size = UDim2.fromScale(0.86, 1.18) -- the image's padding sits in the plate
				picture.LayoutOrder = 2
				local aspect = Instance.new("UIAspectRatioConstraint")
				aspect.Parent = picture
				artAspect = aspect
				picture.Parent = row
				art = picture
				shown = picture
			end
			shown.Image = image
			local aspect = artAspect
			if aspect then
				aspect.AspectRatio = entry.w / entry.h
			end
			shown.ImageColor3 = letteringTint(style)
			shown.Visible = true
			label.Visible = false
		else
			if art then
				art.Visible = false
			end
			label.Visible = true
		end
	end
	showLettering(o.text)
	local hit = hitArea(holder)
	Focus.prepare(hit)
	local enabled = true
	local locked = false
	local feel = Feel.wire({
		hit = hit,
		holder = holder,
		shape = shape,
		straighten = true,
		sound = o.sound or (if o.glyph == "back"
			then "back"
			elseif style == "candle" then "primary"
			else "secondary"),
		enabled = function()
			return enabled
		end,
	})
	Controls.onActivated(hit, function()
		if locked then
			Motion.squash(holder) -- already committed: a nudge, not an error
		elseif enabled then
			o.onClick()
		else
			Motion.shake(holder, holder.Position)
		end
	end)
	local function setStyle(next: Style)
		style = next
		shape.setMaterial(STYLE_MATERIAL[next])
		label.TextColor3 = textColor(next)
		if art then
			art.ImageColor3 = letteringTint(next)
		end
	end
	if style == "danger" then
		shape.setEdge(Theme.state.dangerInk, Theme.shape.borderStrong)
	end
	return {
		holder = holder,
		button = hit,
		shape = shape,
		label = label,
		setText = function(text: string)
			Type.set(label, role, text)
			showLettering(text)
		end,
		setEnabled = function(on: boolean)
			enabled = on
			if on then
				setStyle(style)
				label.TextTransparency = 0
			else
				shape.setMaterial("paperShade")
				label.TextColor3 = Theme.text.onPaperMuted
				if art then
					art.ImageColor3 = Theme.surface.paperShade
				end
			end
			feel.refresh()
		end,
		setStyle = setStyle,
		enabled = function()
			return enabled
		end,
		lock = function()
			locked = true
			row.Visible = false
		end,
	}
end

export type SealOptions = {
	parent: Instance,
	icon: Icons.Name,
	size: number,
	caption: string?, -- "SETTINGS" under the seal
	position: UDim2?,
	anchor: Vector2?,
	name: string?,
	material: Shapes.Material?,
	onClick: () -> (),
}

-- A round seal button (Settings, back, close; FINAL_PASS_V1_1: Settings never hides in a menu).
function Controls.seal(o: SealOptions): (Frame, TextButton)
	local shape = Shapes.new({
		kind = "seal",
		material = o.material or "night",
		parent = o.parent,
		size = UDim2.fromOffset(o.size, o.size),
		position = o.position,
		anchor = o.anchor,
		name = o.name or "Seal",
		plate = "night",
	})
	local iconColor = if o.material == "paperRaised" or o.material == "candle"
		then Theme.text.onPaper
		else Theme.text.onNight
	local icon = Icons.new(o.icon, math.floor(o.size * 0.5), shape.content, iconColor)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	if o.caption then
		Type.label({
			parent = shape.holder,
			text = o.caption,
			role = Theme.type.hudLabel,
			size = 12,
			color = Theme.text.onNightSecondary,
			align = Enum.TextXAlignment.Center,
			box = UDim2.new(1, 40, 0, 16),
			position = UDim2.new(0.5, 0, 1, 6),
			anchor = Vector2.new(0.5, 0),
			shadow = true,
		})
	end
	local hit = hitArea(shape.holder)
	Focus.prepare(hit, true)
	Feel.wire({
		hit = hit,
		holder = shape.holder,
		shape = shape,
		round = true,
		sound = if o.icon == "back" or o.icon == "close" then "back" else "secondary",
	})
	Controls.onActivated(hit, o.onClick)
	return shape.holder, hit
end

-- The "something new to claim" dot on a seal's top-right edge (the Hub's Rewards seal). Returns
-- the setter; the words that explain it live in the book it opens (never colour alone).
function Controls.sealDot(holder: GuiObject): (boolean) -> ()
	local dot = Instance.new("Frame")
	dot.Name = "NewDot"
	dot.BorderSizePixel = 0
	dot.BackgroundColor3 = Theme.state.focus
	dot.Size = UDim2.fromOffset(14, 14)
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.fromScale(0.86, 0.14)
	dot.ZIndex = 7
	dot.Visible = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = dot
	local edge = Instance.new("UIStroke")
	edge.Color = Theme.line.ink
	edge.Thickness = 2
	edge.Parent = dot
	dot.Parent = holder
	return function(on: boolean)
		dot.Visible = on
	end
end

export type Tab = {
	holder: Frame,
	button: TextButton,
	setOpen: (boolean) -> (),
	setLocked: (boolean, string?) -> (),
	setDot: (boolean) -> (),
}

export type TabOptions = {
	parent: Instance,
	text: string,
	icon: Icons.Name,
	name: string,
	tuck: number, -- pixels hidden under the ticket's top edge
	onClick: () -> (),
}

-- A paper index tab riding on the Gate Ticket (Locker · Shop · Mastery · Profile). Open = candle;
-- locked shows the lock and a small flag ("Soon"); the dot marks something new.
function Controls.tab(o: TabOptions): Tab
	local shape = Shapes.new({
		kind = "tab",
		material = "paperRaised",
		parent = o.parent,
		size = UDim2.new(1, 0, 1, o.tuck),
		name = o.name,
		plate = "s",
		padding = 6,
	})
	local holder = shape.holder
	local row = Instance.new("Frame")
	row.Name = "Row"
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 1, -o.tuck)
	row.Parent = shape.content
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Padding = UDim.new(0, 6)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = row
	local iconHolder = Instance.new("Frame")
	iconHolder.Name = "IconHolder"
	iconHolder.BackgroundTransparency = 1
	iconHolder.Size = UDim2.fromOffset(22, 22)
	iconHolder.Parent = row
	Icons.new(o.icon, 22, iconHolder, Theme.text.onPaper)
	local label = Type.label({
		parent = row,
		text = o.text,
		role = Theme.type.tab,
		color = Theme.text.onPaper,
		box = UDim2.fromScale(0, 1),
		order = 1,
		scaled = true,
	})
	label.AutomaticSize = Enum.AutomaticSize.X
	-- A narrow tab (a phone's Hub: four tabs in ~70 px each) drops its icon rather than letting the
	-- word run past the paper edge. Re-checked only when a size changes.
	local function fitIcon()
		local need = label.AbsoluteSize.X + iconHolder.AbsoluteSize.X + list.Padding.Offset
		iconHolder.Visible = row.AbsoluteSize.X >= need
	end
	row:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitIcon)
	label:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitIcon)
	local dot = Instance.new("Frame")
	dot.Name = "NewDot"
	dot.BorderSizePixel = 0
	dot.BackgroundColor3 = Theme.state.focus
	dot.Size = UDim2.fromOffset(12, 12)
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.new(1, -6, 0, 2)
	dot.ZIndex = 6
	dot.Visible = false
	local dotCorner = Instance.new("UICorner")
	dotCorner.CornerRadius = UDim.new(1, 0)
	dotCorner.Parent = dot
	local dotEdge = Instance.new("UIStroke")
	dotEdge.Color = Theme.line.ink
	dotEdge.Thickness = 2
	dotEdge.Parent = dot
	dot.Parent = holder
	local flag = Type.label({
		parent = holder,
		text = "",
		role = Theme.type.hudLabel,
		size = 12,
		color = Theme.text.onNight,
		align = Enum.TextXAlignment.Right,
		box = UDim2.new(1, -4, 0, 14),
		position = UDim2.fromOffset(0, -16),
		name = "LockFlag",
		shadow = true,
	})
	flag.Visible = false
	local lock = Icons.new("lock", 18, holder, Theme.text.onPaper)
	lock.AnchorPoint = Vector2.new(1, 0)
	lock.Position = UDim2.new(1, -4, 0, 4)
	lock.ZIndex = 6
	lock.Visible = false
	local hit = hitArea(holder)
	hit.Size = UDim2.new(1, 0, 1, -o.tuck)
	Focus.prepare(hit)
	Feel.wire({ hit = hit, holder = holder, shape = shape, sound = "tab" })
	Controls.onActivated(hit, o.onClick)
	return {
		holder = holder,
		button = hit,
		setOpen = function(open: boolean)
			shape.setMaterial(if open then "candle" else "paperRaised")
		end,
		setLocked = function(locked: boolean, note: string?)
			lock.Visible = locked
			flag.Visible = locked and note ~= nil
			flag.Text = note or ""
			label.TextColor3 = if locked then Theme.text.onPaperSecondary else Theme.text.onPaper
		end,
		setDot = function(on: boolean)
			dot.Visible = on
		end,
	}
end

export type StepperOptions = {
	parent: Instance,
	label: string,
	value: number,
	min: number,
	max: number,
	step: number,
	format: (number) -> string,
	order: number?,
	onChange: (number) -> (),
}

export type Row = { holder: Frame, focus: GuiObject, set: (any) -> () }

local function settingRow(parent: Instance, labelText: string, order: number?): Frame
	local row = Instance.new("Frame")
	row.Name = labelText
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, 56)
	row.LayoutOrder = order or 0
	row.Parent = parent
	Type.label({
		parent = row,
		text = labelText,
		role = Theme.type.body,
		color = Theme.text.onNight,
		box = UDim2.fromScale(0.5, 1),
	})
	local divider = Instance.new("Frame")
	divider.Name = "Divider"
	divider.BorderSizePixel = 0
	divider.BackgroundColor3 = Theme.line.moon
	divider.BackgroundTransparency = Theme.alpha.moonLine
	divider.Size = UDim2.new(1, 0, 0, 1)
	divider.Position = UDim2.fromScale(0, 1)
	divider.Parent = row
	return row
end

-- A setting with − value + (volumes, UI size). Left/Right on a gamepad steps it.
function Controls.stepper(o: StepperOptions): Row
	local row = settingRow(o.parent, o.label, o.order)
	local value = o.value
	local box = Instance.new("Frame")
	box.Name = "Stepper"
	box.BackgroundTransparency = 1
	box.Size = UDim2.new(0.5, 0, 0, 48)
	box.AnchorPoint = Vector2.new(1, 0.5)
	box.Position = UDim2.fromScale(1, 0.5)
	box.Parent = row
	local readout = Type.label({
		parent = box,
		text = o.format(value),
		role = Theme.type.currency,
		color = Theme.text.onNight,
		align = Enum.TextXAlignment.Center,
		box = UDim2.new(1, -112, 1, 0),
		position = UDim2.fromOffset(56, 0),
		name = "Value",
	})
	local function set(next: number)
		value = math.clamp(math.floor(next / o.step + 0.5) * o.step, o.min, o.max)
		readout.Text = o.format(value)
	end
	local function change(delta: number)
		local before = value
		set(value + delta)
		if value ~= before then
			o.onChange(value)
		end
	end
	local minus = Controls.button({
		parent = box,
		text = "−",
		style = "quiet",
		size = UDim2.fromOffset(48, 48),
		name = "Minus",
		onClick = function()
			change(-o.step)
		end,
	})
	local plus = Controls.button({
		parent = box,
		text = "+",
		style = "quiet",
		size = UDim2.fromOffset(48, 48),
		position = UDim2.fromScale(1, 0),
		anchor = Vector2.new(1, 0),
		name = "Plus",
		onClick = function()
			change(o.step)
		end,
	})
	minus.button.NextSelectionRight = plus.button
	plus.button.NextSelectionLeft = minus.button
	return { holder = row, focus = plus.button, set = set }
end

export type ToggleOptions = {
	parent: Instance,
	label: string,
	value: boolean,
	order: number?,
	onChange: (boolean) -> (),
}

-- An on/off setting. The state is written ("On"/"Off"), never colour alone.
function Controls.toggle(o: ToggleOptions): Row
	local row = settingRow(o.parent, o.label, o.order)
	local value = o.value
	local button: Button
	button = Controls.button({
		parent = row,
		text = if value then "On" else "Off",
		style = if value then "candle" else "quiet",
		size = UDim2.fromOffset(120, 44),
		position = UDim2.fromScale(1, 0.5),
		anchor = Vector2.new(1, 0.5),
		name = "Toggle",
		small = true,
		onClick = function()
			value = not value
			button.setText(if value then "On" else "Off")
			button.setStyle(if value then "candle" else "quiet")
			o.onChange(value)
		end,
	})
	return {
		holder = row,
		focus = button.button,
		set = function(next: any)
			value = next == true
			button.setText(if value then "On" else "Off")
			button.setStyle(if value then "candle" else "quiet")
		end,
	}
end

return table.freeze(Controls)
