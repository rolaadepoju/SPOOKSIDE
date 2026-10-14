--!strict
-- The slice's runtime UI kit: Midnight Paper & Ink surfaces, type and buttons built in code from
-- Theme tokens (docs/ux/MIDNIGHT_PAPER_AND_INK.md). Pre-Figma and intentionally plain: matte
-- cards with an ink border and a hard ink shadow, candle primary buttons with a press squash, one
-- stamp animation. The spec's cut corners and hand-inked borders are 9-slice art exported from the
-- approved Figma components (§5); until then cards use a 4 u radius, never pills.
--
-- Reduced Motion (Settings.ReducedMotion) removes every animation here; nothing gameplay-relevant
-- is ever only shown by motion.

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Theme = require(script.Parent.Theme)

local C = Theme.color

local Kit = {}

local reducedMotion = false
local uiScaleSetting = 1
local scales: { UIScale } = {}

function Kit.setReducedMotion(on: boolean)
	reducedMotion = on
end

function Kit.reducedMotion(): boolean
	return reducedMotion
end

local function viewportScale(): number
	local camera = workspace.CurrentCamera
	local height = if camera then camera.ViewportSize.Y else 1080
	return math.clamp(height / 1080, 0.6, 1.25) * uiScaleSetting
end

-- The player's UI scale setting (0.8–1.4) on top of the viewport fit.
function Kit.setUiScale(value: number)
	uiScaleSetting = math.clamp(value, 0.8, 1.4)
	for _, scale in scales do
		scale.Scale = viewportScale()
	end
end

function Kit.tween(
	instance: Instance,
	seconds: number,
	goal: { [string]: any },
	style: Enum.EasingStyle?
)
	if reducedMotion then
		for key, value in goal do
			(instance :: any)[key] = value
		end
		return
	end
	TweenService:Create(
		instance,
		TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		goal
	):Play()
end

-- A full-screen layer in PlayerGui, scaled to the viewport (1080p reference).
function Kit.screen(name: string, order: number): ScreenGui
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local existing = playerGui:FindFirstChild(name)
	if existing then
		existing:Destroy()
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.DisplayOrder = order
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local root = Instance.new("Frame")
	root.Name = "Root"
	root.BackgroundTransparency = 1
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.5)
	root.Size = UDim2.fromScale(1, 1)
	root.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Scale = viewportScale()
	scale.Parent = root
	table.insert(scales, scale)
	-- Root size compensates the scale so children lay out in reference pixels.
	local function fit()
		local s = viewportScale()
		scale.Scale = s
		root.Size = UDim2.fromScale(1 / s, 1 / s)
	end
	fit()
	local camera = workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end
	gui.Parent = playerGui
	return gui
end

-- Modal input capture: menus and gameplay never both take a button. While any blocking menu is
-- open, the player's gameplay InputContext (Dash, Grab, Monster Attack...; Input/InputContexts) is
-- off, so gamepad B never dashes behind a menu, and B is Back: it closes the top menu (or does
-- nothing on a menu that must be answered, like the first pick). Gameplay input returns with the
-- last menu. B stays Dash in gameplay; nothing is remapped.
-- Gamepad focus (review P2-9): a menu's root is a selection group that stops at its edges, so
-- focus never wanders to buttons behind it, and closing a menu puts focus back where it was.
type Modal = {
	id: string,
	onBack: (() -> ())?,
	root: GuiObject?,
	returnFocus: GuiObject?,
}
local modals: { Modal } = {}
local BACK_ACTION = "SpooksideMenuBack"
local GAMEPLAY_CONTEXT = "GameplayInput"

-- On a Hub, gameplay actions (Dash, Grab, Monster Attack) belong to the players in its Casual
-- round only: a social or queued player in the plaza has them off (their body is never an actor
-- anyway). The server publishes CasualState; elsewhere there is none and nothing changes.
local function inPlaza(): boolean
	local casual = Players.LocalPlayer:GetAttribute("CasualState")
	return casual == "social" or casual == "queued"
end

local function syncModalInput()
	local blocking = #modals > 0
	local context = Players.LocalPlayer:FindFirstChild(GAMEPLAY_CONTEXT)
	if context and context:IsA("InputContext") then
		context.Enabled = not blocking and not inPlaza()
	end
	if blocking then
		ContextActionService:BindActionAtPriority(
			BACK_ACTION,
			function(_, inputState: Enum.UserInputState)
				if inputState == Enum.UserInputState.Begin then
					local top = modals[#modals]
					if top and top.onBack then
						task.spawn(top.onBack)
					end
				end
				return Enum.ContextActionResult.Sink
			end,
			false,
			Enum.ContextActionPriority.High.Value,
			Enum.KeyCode.ButtonB
		)
	else
		ContextActionService:UnbindAction(BACK_ACTION)
	end
end

-- A context rebuilt by the server while a menu is open starts disabled too.
Players.LocalPlayer.ChildAdded:Connect(function(child: Instance)
	if child.Name == GAMEPLAY_CONTEXT then
		syncModalInput()
	end
end)

local function usable(object: GuiObject?): boolean
	return object ~= nil and object:IsDescendantOf(game) and object.Visible
end

-- A blocking menu opened: gameplay input pauses; `onBack` (B) closes it, if it can be closed.
-- `root` (the menu's frame) keeps gamepad focus inside the menu while it is open.
function Kit.openModal(id: string, onBack: (() -> ())?, root: GuiObject?)
	local returnFocus = GuiService.SelectedObject
	for index = #modals, 1, -1 do
		if modals[index].id == id then
			-- Reopened in place (a panel swapped for another): focus still returns to the start.
			returnFocus = modals[index].returnFocus
			table.remove(modals, index)
		end
	end
	if root then
		root.SelectionGroup = true
		root.SelectionBehaviorUp = Enum.SelectionBehavior.Stop
		root.SelectionBehaviorDown = Enum.SelectionBehavior.Stop
		root.SelectionBehaviorLeft = Enum.SelectionBehavior.Stop
		root.SelectionBehaviorRight = Enum.SelectionBehavior.Stop
	end
	table.insert(modals, { id = id, onBack = onBack, root = root, returnFocus = returnFocus })
	syncModalInput()
end

function Kit.closeModal(id: string)
	local closed: Modal? = nil
	for index = #modals, 1, -1 do
		if modals[index].id == id then
			closed = table.remove(modals, index)
		end
	end
	if not closed then
		return
	end
	syncModalInput()
	-- Focus goes back where it was, unless the player already moved it somewhere still on screen.
	local selected = GuiService.SelectedObject
	local root = closed.root
	local stranded = selected == nil
		or not usable(selected)
		or (root ~= nil and (selected == root or selected:IsDescendantOf(root)))
	if stranded then
		GuiService.SelectedObject = if usable(closed.returnFocus) then closed.returnFocus else nil
	end
end

-- Re-applies who owns input after the player's Hub Casual state changed (UiController).
function Kit.refreshInput()
	syncModalInput()
end

function Kit.modalOpen(): boolean
	return #modals > 0
end

-- The layout root of a screen (where children go).
function Kit.root(gui: ScreenGui): Frame
	return gui:FindFirstChild("Root") :: Frame
end

-- The height of a root's reference canvas (its pixels before the viewport scale): ~1080 on a
-- desktop, ~550 on a phone in landscape below the Roblox top bar.
function Kit.canvasHeight(root: GuiObject): number
	local scale = root:FindFirstChildOfClass("UIScale")
	return root.AbsoluteSize.Y / math.max(if scale then scale.Scale else 1, 0.01)
end

-- True on short canvases (phones in landscape): screens use their compact layout.
function Kit.compact(root: GuiObject): boolean
	return Kit.canvasHeight(root) < 760
end

-- Calls `apply(compact)` now and again whenever the canvas crosses the compact threshold (window
-- resizes, phone rotation, a viewport that settles after the screen was built). Stops when
-- `owner` is destroyed.
function Kit.whenCompact(root: GuiObject, owner: Instance, apply: (boolean) -> ())
	local last: boolean? = nil
	local function check()
		local now = Kit.compact(root)
		if now ~= last then
			last = now
			apply(now)
		end
	end
	check()
	local connection = root:GetPropertyChangedSignal("AbsoluteSize"):Connect(check)
	owner.Destroying:Connect(function()
		connection:Disconnect()
	end)
end

export type Box = {
	parent: Instance,
	size: UDim2,
	position: UDim2?,
	anchor: Vector2?,
	fill: Color3?,
	border: Color3?,
	borderAlpha: number?,
	name: string?,
	transparency: number?,
}

-- A paper card: face + hard ink shadow (a sibling under it) + ink border. Returns (holder, face).
function Kit.card(box: Box): (Frame, Frame)
	local holder = Instance.new("Frame")
	holder.Name = box.name or "Card"
	holder.BackgroundTransparency = 1
	holder.Size = box.size
	holder.Position = box.position or UDim2.new()
	holder.AnchorPoint = box.anchor or Vector2.zero
	local shadow = Instance.new("Frame")
	shadow.Name = "Shadow"
	shadow.BackgroundColor3 = C.ink950
	shadow.BackgroundTransparency = 0.2
	shadow.BorderSizePixel = 0
	shadow.Size = UDim2.fromScale(1, 1)
	shadow.Position = UDim2.fromOffset(0, Theme.shadow)
	shadow.Parent = holder
	local face = Instance.new("Frame")
	face.Name = "Face"
	face.BackgroundColor3 = box.fill or C.plum800
	face.BackgroundTransparency = box.transparency or 0
	face.BorderSizePixel = 0
	face.Size = UDim2.fromScale(1, 1)
	face.Parent = holder
	for _, target in { shadow, face } do
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 4)
		corner.Parent = target
	end
	local stroke = Instance.new("UIStroke")
	stroke.Color = box.border or C.bone100
	stroke.Transparency = box.borderAlpha or 0.3
	stroke.Thickness = Theme.border
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = face
	holder.Parent = box.parent
	return holder, face
end

function Kit.padding(parent: Instance, px: number)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, px)
	pad.PaddingRight = UDim.new(0, px)
	pad.PaddingTop = UDim.new(0, px)
	pad.PaddingBottom = UDim.new(0, px)
	pad.Parent = parent
end

function Kit.list(
	parent: Instance,
	gap: number,
	horizontal: boolean?,
	align: Enum.HorizontalAlignment?
): UIListLayout
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, gap)
	layout.FillDirection = if horizontal
		then Enum.FillDirection.Horizontal
		else Enum.FillDirection.Vertical
	layout.HorizontalAlignment = align or Enum.HorizontalAlignment.Left
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = parent
	return layout
end

export type Text = {
	parent: Instance,
	text: string,
	size: number?,
	font: Font?,
	color: Color3?,
	align: Enum.TextXAlignment?,
	wrap: boolean?,
	box: UDim2?,
	position: UDim2?,
	anchor: Vector2?,
	order: number?,
	name: string?,
}

function Kit.text(t: Text): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = t.name or "Text"
	label.BackgroundTransparency = 1
	label.FontFace = t.font or Theme.font.ui
	label.TextSize = t.size or Theme.size.bodyM
	label.TextColor3 = t.color or C.bone100
	label.Text = t.text
	label.TextXAlignment = t.align or Enum.TextXAlignment.Left
	label.TextWrapped = t.wrap == true
	label.RichText = false
	label.Size = t.box or UDim2.new(1, 0, 0, (t.size or Theme.size.bodyM) * 1.3)
	label.Position = t.position or UDim2.new()
	label.AnchorPoint = t.anchor or Vector2.zero
	label.LayoutOrder = t.order or 0
	if t.wrap then
		label.AutomaticSize = Enum.AutomaticSize.Y
	end
	label.Parent = t.parent
	return label
end

export type ButtonOptions = {
	parent: Instance,
	text: string,
	kind: ("primary" | "secondary" | "tertiary")?,
	size: UDim2?,
	position: UDim2?,
	anchor: Vector2?,
	order: number?,
	name: string?,
	onClick: () -> (),
}

export type Button = {
	holder: Frame,
	button: TextButton,
	setText: (string) -> (),
	setEnabled: (boolean) -> (),
}

-- A physical button: candle (primary), plum (secondary) or text (tertiary); press squash; gamepad
-- selectable. Labels of primary buttons are upper case (≤ 3 words, §3.2).
function Kit.button(o: ButtonOptions): Button
	local kind = o.kind or "secondary"
	local holder = Instance.new("Frame")
	holder.Name = o.name or "Button"
	holder.BackgroundTransparency = 1
	holder.Size = o.size or UDim2.fromOffset(260, 56)
	holder.Position = o.position or UDim2.new()
	holder.AnchorPoint = o.anchor or Vector2.zero
	holder.LayoutOrder = o.order or 0
	if kind ~= "tertiary" then
		local shadow = Instance.new("Frame")
		shadow.Name = "Shadow"
		shadow.BackgroundColor3 = C.ink950
		shadow.BackgroundTransparency = 0.2
		shadow.BorderSizePixel = 0
		shadow.Size = UDim2.fromScale(1, 1)
		shadow.Position = UDim2.fromOffset(0, Theme.shadow)
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 4)
		corner.Parent = shadow
		shadow.Parent = holder
	end
	local button = Instance.new("TextButton")
	button.Name = "Face"
	button.AutoButtonColor = false
	button.Size = UDim2.fromScale(1, 1)
	button.BorderSizePixel = 0
	button.FontFace = if kind == "primary" then Theme.font.uiBold else Theme.font.ui
	button.TextSize = if kind == "primary" then Theme.size.bodyL else Theme.size.bodyM
	button.Selectable = true
	local fill = if kind == "primary"
		then C.candle400
		elseif kind == "secondary" then C.plum700
		else C.ink900
	local textColor = if kind == "primary" then C.ink950 else C.bone100
	button.BackgroundColor3 = fill
	button.BackgroundTransparency = if kind == "tertiary" then 1 else 0
	button.TextColor3 = textColor
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 4)
	corner.Parent = button
	if kind ~= "tertiary" then
		local stroke = Instance.new("UIStroke")
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Thickness = if kind == "primary" then 3 else Theme.border
		stroke.Color = if kind == "primary" then C.ink950 else C.bone100
		stroke.Transparency = if kind == "primary" then 0 else 0.3
		stroke.Parent = button
	end
	local scale = Instance.new("UIScale")
	scale.Parent = button
	button.Parent = holder
	holder.Parent = o.parent

	local enabled = true
	local function setText(text: string)
		button.Text = if kind == "primary" then string.upper(text) else text
	end
	setText(o.text)
	button.MouseButton1Down:Connect(function()
		if enabled then
			Kit.tween(scale, 0.06, { Scale = 0.95 })
		end
	end)
	button.MouseButton1Up:Connect(function()
		Kit.tween(scale, 0.12, { Scale = 1 }, Enum.EasingStyle.Back)
	end)
	button.MouseLeave:Connect(function()
		Kit.tween(scale, 0.12, { Scale = 1 })
	end)
	button.Activated:Connect(function()
		if enabled then
			o.onClick()
		end
	end)
	return {
		holder = holder,
		button = button,
		setText = setText,
		setEnabled = function(on: boolean)
			enabled = on
			button.Active = on
			button.TextColor3 = if on then textColor else C.bone500
			button.BackgroundColor3 = if on then fill else C.plum800
		end,
	}
end

-- Gamepad and console focus on a screen's main action (§ focus: every screen has a start). Also
-- for a PC player whose last input was a gamepad, so focus is never lost after a menu closes.
function Kit.focus(button: GuiObject)
	if
		GuiService:IsTenFootInterface()
		or GuiService.SelectedObject ~= nil
		or string.find(UserInputService:GetLastInputType().Name, "Gamepad", 1, true) ~= nil
	then
		GuiService.SelectedObject = button
	end
end

-- A display-type stamp (MATCH FOUND, LEVEL UP): lands with a short overshoot, then fades.
function Kit.stamp(parent: Instance, text: string, color: Color3?, seconds: number?): TextLabel
	local label = Kit.text({
		parent = parent,
		text = text,
		size = Theme.size.displayXl,
		font = Theme.font.display,
		color = color or C.candle400,
		align = Enum.TextXAlignment.Center,
		box = UDim2.fromOffset(1200, 110),
		position = UDim2.fromScale(0.5, 0.36),
		anchor = Vector2.new(0.5, 0.5),
		name = "Stamp",
	})
	local stroke = Instance.new("UIStroke")
	stroke.Color = C.ink950
	stroke.Thickness = 3
	stroke.Parent = label
	local scale = Instance.new("UIScale")
	scale.Scale = if reducedMotion then 1 else 1.35
	scale.Parent = label
	Kit.tween(scale, 0.22, { Scale = 1 }, Enum.EasingStyle.Back)
	task.delay(seconds or 1.6, function()
		if label.Parent then
			Kit.tween(label, 0.3, { TextTransparency = 1 })
			Kit.tween(stroke, 0.3, { Transparency = 1 })
			task.delay(0.35, function()
				label:Destroy()
			end)
		end
	end)
	return label
end

-- A horizontal progress bar (track + fill). Returns a setter for 0..1.
function Kit.bar(parent: Instance, size: UDim2, fillColor: Color3?): (number) -> ()
	local _, track = Kit.card({ parent = parent, size = size, fill = C.teal600, name = "Bar" })
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BorderSizePixel = 0
	fill.BackgroundColor3 = fillColor or C.candle400
	fill.Size = UDim2.fromScale(0, 1)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 4)
	corner.Parent = fill
	fill.Parent = track
	return function(fraction: number)
		fill.Size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1)
	end
end

return Kit
