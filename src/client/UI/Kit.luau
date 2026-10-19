--!strict
-- The runtime UI kit: screens (the 1080p reference canvas inside the device safe area), the modal
-- stack (menus pause gameplay input and own B as Back) and the legacy helpers older screens use
-- (button, text, list, stamp, bar), now drawn with the Midnight Paper & Ink primitives in UI/Ink
-- (Controls, Type, Motion). There is no generic card: every panel and slip is an Ink/Shapes kind.
-- New screens use UI/Ink directly.
--
-- Reduced Motion and Reduced Flash (Settings) go to UI/Ink/Motion, which asks the pure
-- UX/MotionPolicy what each animation becomes; nothing gameplay-relevant is shown by motion alone.

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UX = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UX")
local MenuInput = require(UX:WaitForChild("MenuInput"))
local UiLayout = require(UX:WaitForChild("UiLayout"))
local Theme = require(script.Parent.Theme)
local Ink = script.Parent:WaitForChild("Ink")
local Motion = require(Ink:WaitForChild("Motion"))
local Controls = require(Ink:WaitForChild("Controls"))
local Type = require(Ink:WaitForChild("Type"))
local Focus = require(Ink:WaitForChild("Focus"))
local InputGate = require(Ink:WaitForChild("InputGate"))
local Glyphs = require(Ink:WaitForChild("Glyphs"))
local Pieces = require(Ink:WaitForChild("Pieces"))

local Kit = {}

local uiScaleSetting = 1
local fits: { () -> () } = {}

function Kit.setReducedMotion(on: boolean, flash: boolean?)
	Motion.setReduced(on, flash == true)
end

function Kit.reducedMotion(): boolean
	return Motion.reduced()
end

local function viewportHeight(): number
	local camera = workspace.CurrentCamera
	return if camera then camera.ViewportSize.Y else 1080
end

-- Canvas pixel → device point (the viewport fit times the player's UI size; UX/UiLayout.scale).
function Kit.scale(): number
	return UiLayout.scale(viewportHeight(), uiScaleSetting)
end

-- The player's UI scale setting (0.8–1.4) on top of the viewport fit.
function Kit.setUiScale(value: number)
	uiScaleSetting = math.clamp(value, UiLayout.SCALE_MIN, UiLayout.SCALE_MAX)
	for _, fit in fits do
		fit()
	end
end

function Kit.tween(
	instance: Instance,
	seconds: number,
	goal: { [string]: any },
	style: Enum.EasingStyle?
)
	Motion.tween(instance, seconds, goal, style)
end

-- A full-screen layer in PlayerGui: the device safe area (CoreUISafeInsets: clear of the Roblox
-- top bar, notches and home indicators) holding a 1080p reference canvas scaled to the viewport.
function Kit.screen(name: string, order: number): ScreenGui
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	Focus.installDefault(playerGui)
	local existing = playerGui:FindFirstChild(name)
	if existing then
		existing:Destroy()
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.DisplayOrder = order
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	local root = Instance.new("Frame")
	root.Name = "Root"
	root.BackgroundTransparency = 1
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.5)
	root.Size = UDim2.fromScale(1, 1)
	root.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Scale = Kit.scale()
	scale.Parent = root
	-- Root size compensates the scale so children lay out in reference pixels.
	local function fit()
		local s = Kit.scale()
		scale.Scale = s
		root.Size = UDim2.fromScale(1 / s, 1 / s)
	end
	table.insert(fits, fit)
	gui.Destroying:Connect(function()
		local index = table.find(fits, fit)
		if index then
			table.remove(fits, index)
		end
	end)
	fit()
	local camera = workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end
	gui.Parent = playerGui
	return gui
end

-- A full-bleed scrim under a screen's content. The canvas sits in the safe area, but a scrim must
-- also cover the Roblox top bar strip and any notch edge, so it overdraws past the safe area on
-- every side (a ScreenGui never clips; the viewport cuts the overdraw). Studio review: the results
-- scrim stopped under the top bar and left a bright band of the town above the Top 3.
local BLEED = 400
function Kit.backdrop(parent: Instance, transparency: number): Frame
	local scrim = Instance.new("Frame")
	scrim.Name = "Scrim"
	scrim.BorderSizePixel = 0
	scrim.BackgroundColor3 = Theme.surface.scrim
	scrim.BackgroundTransparency = transparency
	scrim.AnchorPoint = Vector2.new(0.5, 0.5)
	scrim.Position = UDim2.fromScale(0.5, 0.5)
	scrim.Size = UDim2.new(1, BLEED * 2, 1, BLEED * 2)
	-- A scrim sinks input: a non-Active frame lets mouse and touch through to whatever is under it
	-- (the ghost-PLAY bug, UX/InputOwnership).
	scrim.Active = true
	scrim.Parent = parent
	return scrim
end

-- Modal input capture: menus and gameplay never both take a button. While any blocking menu is
-- open, the player's gameplay actions (Dash, Grab, Monster Attack...; Input/InputContexts) are
-- off and the Roblox touch controls are hidden, so gamepad B never dashes behind a menu, and B is
-- Back: it closes the top menu (or does
-- nothing on a menu that must be answered, like the first pick). Gameplay input returns with the
-- last menu. B stays Dash in gameplay; nothing is remapped. A menu never cuts a press: an action
-- held as the menu opens stays live until it is let go (UX/MenuInput), so a charged throw is
-- thrown by its own release, never by a menu opening.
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
-- round only: a social, queued or still-choosing player is in the plaza with them off (their body
-- only enters the round at the lock, so it is never an actor before). The server publishes
-- CasualState; elsewhere there is none and nothing changes.
local releaseWatch: { [InputAction]: boolean } = {}
local syncModalInput: () -> ()

-- The Roblox thumbstick and Jump hide behind a menu (they would sit on its controls and move the
-- body behind it) by switching off the PlayerModule's TouchGui layer, never through
-- GuiService.TouchControlsEnabled: that property disables the engine's touch controller, and a
-- body respawned while it is off (a Match's late-dress respawn under the Custom lobby, the Hub or
-- Yard lock respawn under Monster Select) comes back with a thumbstick that shows but never moves
-- it again (live P1, 2026-10-19). The controller stays enabled; only its layer hides. The engine
-- re-shows or rebuilds that layer on a spawn, so a hide is re-applied while a menu is open.
local touchHidden = false
local watchedTouchGui: ScreenGui? = nil
local hidByUs: ScreenGui? = nil -- the layer this module switched off (it gives back only that)

local function touchGuiWanted(): boolean
	return Players.LocalPlayer.Character ~= nil
		and GuiService.TouchControlsEnabled
		and UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

local function applyTouchGui()
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local touchGui = if playerGui then playerGui:FindFirstChild("TouchGui") else nil
	if not (touchGui and touchGui:IsA("ScreenGui")) then
		return
	end
	if watchedTouchGui ~= touchGui then
		watchedTouchGui = touchGui
		touchGui:GetPropertyChangedSignal("Enabled"):Connect(function()
			if touchHidden and touchGui.Enabled then
				task.defer(applyTouchGui)
			end
		end)
	end
	if touchHidden then
		if touchGui.Enabled then
			hidByUs = touchGui
			touchGui.Enabled = false
		end
	elseif hidByUs == touchGui then
		-- Give back only what a menu hid; with no body yet (or no touch input) the engine shows
		-- it again itself on the next spawn or input change.
		hidByUs = nil
		if not touchGui.Enabled and touchGuiWanted() then
			touchGui.Enabled = true
		end
	end
end

local function hideTouchControls(hidden: boolean)
	if touchHidden == hidden then
		return
	end
	touchHidden = hidden
	applyTouchGui()
end

task.spawn(function()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	Players.LocalPlayer.CharacterAdded:Connect(function()
		task.defer(applyTouchGui)
	end)
	playerGui.ChildAdded:Connect(function(child: Instance)
		if child.Name == "TouchGui" then
			task.defer(applyTouchGui)
		end
	end)
	applyTouchGui()
end)

-- A held action stays live under a menu until it is let go; then the menu takes it.
local function afterRelease(action: InputAction)
	if releaseWatch[action] then
		return
	end
	releaseWatch[action] = true
	action.Released:Once(function()
		releaseWatch[action] = nil
		syncModalInput()
	end)
end

function syncModalInput()
	local blocking = #modals > 0
	local context = Players.LocalPlayer:FindFirstChild(GAMEPLAY_CONTEXT)
	if context and context:IsA("InputContext") then
		context.Enabled = MenuInput.contextEnabled(Players.LocalPlayer:GetAttribute("CasualState"))
		for _, action in context:GetChildren() do
			if action:IsA("InputAction") then
				local held = blocking and action.Enabled and action:GetState() == true
				action.Enabled = MenuInput.actionEnabled(blocking, held)
				if held then
					afterRelease(action)
				end
			end
		end
	end
	-- The Roblox thumbstick and Jump hide behind a menu too; they return with the last menu.
	hideTouchControls(blocking)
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

-- Focus may return to (or start on) a control only while it can really take it: in the game, on a
-- visible, enabled screen, interactable and not covered by an open modal (UI/Ink/InputGate).
local function usable(object: GuiObject?): boolean
	return object ~= nil and InputGate.allows(object, "focus")
end

-- Focus owed to the layer under a modal that is closing; given back once that layer takes input
-- again (the closing modal and everything under it are inert until it is gone).
local pendingReturn: { focus: GuiObject?, root: GuiObject? }? = nil

local function returnFocus(pending: { focus: GuiObject?, root: GuiObject? })
	-- Focus goes back where it was, unless the player already moved it somewhere still on screen.
	local selected = GuiService.SelectedObject
	local root = pending.root
	local stranded = selected == nil
		or not usable(selected)
		or (root ~= nil and (selected == root or selected:IsDescendantOf(root)))
	if stranded then
		GuiService.SelectedObject = if usable(pending.focus) then pending.focus else nil
	end
end

InputGate.onSettled(function()
	local pending = pendingReturn
	pendingReturn = nil
	if pending then
		returnFocus(pending)
	end
end)

-- A blocking menu opened: gameplay input pauses; `onBack` (B) closes it, if it can be closed.
-- `root` (the menu's frame) is the INACTIVE CONTRACT's anchor (UX/InputOwnership): it keeps gamepad
-- focus inside the menu, takes the clicks inside it, and everything outside it (the screen's
-- registered chrome, any modal below) takes no mouse, touch, controller or keyboard input and no
-- focus until the menu is gone. A menu without a root only pauses gameplay input. `side`: a sheet
-- beside the screen's nav (a Hub book), which leaves the registered nav layer live.
function Kit.openModal(id: string, onBack: (() -> ())?, root: GuiObject?, side: boolean?)
	local focusToReturn: GuiObject? = GuiService.SelectedObject
	local carried = pendingReturn
	if carried then
		-- Swapped for another while the last was still leaving: focus still returns to the start.
		focusToReturn = carried.focus
		pendingReturn = nil
	end
	for index = #modals, 1, -1 do
		if modals[index].id == id then
			-- Reopened in place (a panel swapped for another): focus still returns to the start.
			focusToReturn = modals[index].returnFocus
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
	table.insert(modals, { id = id, onBack = onBack, root = root, returnFocus = focusToReturn })
	InputGate.openModal(id, root, side)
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
	-- Inert from the first frame of the close; the layer under it waits until the panel is gone.
	pendingReturn = { focus = closed.returnFocus, root = closed.root }
	InputGate.beginClose(id)
	if not InputGate.settling() then
		local pending = pendingReturn
		pendingReturn = nil
		if pending then
			returnFocus(pending)
		end
	end
end

-- A modal whose frame was destroyed without a close (a screen torn down under it) is closed here,
-- so neither gameplay input nor the screen under it stays dead.
InputGate.onModalGone(function(id: string)
	Kit.closeModal(id)
end)

-- Registers a screen's chrome as the layer modals cover: it takes no input while any modal with a
-- root is open or closing. `nav` (Hub: Gate Ticket, tabs, seals) stays live beside side sheets (the
-- Hub's books) and goes inert under any other modal. See UI/Ink/InputGate.
function Kit.registerUnderlay(object: GuiObject, nav: boolean?)
	InputGate.registerUnderlay(object, nav)
end

-- Re-applies who owns input after the player's Hub Casual state changed (UiController).
function Kit.refreshInput()
	syncModalInput()
end

function Kit.modalOpen(): boolean
	return #modals > 0
end

-- Pointer requests: a screen with a control to click while no menu is open (The First Knock's
-- CHOOSE) asks for the pointer by id, and the gameplay camera (Controllers/CameraController via
-- UX/CameraPolicy) frees the locked cursor while any request stands. Menus need no request: an
-- open modal frees it already.
local pointerRequests: { [string]: boolean } = {}

function Kit.requestPointer(id: string, on: boolean)
	if on then
		pointerRequests[id] = true
	else
		pointerRequests[id] = nil
	end
end

function Kit.pointerNeeded(): boolean
	return next(pointerRequests) ~= nil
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
	local uiScale = root:FindFirstChildOfClass("UIScale")
	local rescaled = if uiScale
		then uiScale:GetPropertyChangedSignal("Scale"):Connect(check)
		else nil
	owner.Destroying:Connect(function()
		connection:Disconnect()
		if rescaled then
			rescaled:Disconnect()
		end
	end)
end

-- The canvas a root lays out on (UX/UiLayout.Canvas): its safe-area size in canvas pixels, the
-- point scale and the input facts the layouts depend on.
function Kit.canvas(root: GuiObject): UiLayout.Canvas
	-- The scale the root really has (its UIScale), so a layout never mixes two fits.
	local applied = root:FindFirstChildOfClass("UIScale")
	local s = if applied then applied.Scale else Kit.scale()
	local gui = root:FindFirstAncestorOfClass("ScreenGui")
	local camera = workspace.CurrentCamera
	local device = if camera then camera.ViewportSize else Vector2.new(1920, 1080)
	local origin = if gui then gui.AbsolutePosition else Vector2.zero
	local size = if gui then gui.AbsoluteSize else device
	return {
		w = size.X / s,
		h = size.Y / s,
		s = s,
		touch = Glyphs.mode() == "touch",
		tv = GuiService:IsTenFootInterface(),
		originX = origin.X,
		originY = origin.Y,
		deviceW = device.X,
		deviceH = device.Y,
	}
end

-- Calls `apply(canvas)` now and whenever the canvas changes (resize, rotation, UI size setting,
-- a switch between touch and other input). Stops when `owner` is destroyed. A new fit or UI size
-- changes the root's UIScale without changing its absolute size, so both are watched.
function Kit.layout(root: GuiObject, owner: Instance, apply: (UiLayout.Canvas) -> ())
	local pending = false
	local function run()
		if pending then
			return
		end
		pending = true
		task.defer(function()
			pending = false
			if owner.Parent then
				-- A running entrance would carry its panel back to the rest pose it captured
				-- from the previous canvas (Ink/Motion.settle).
				Motion.settleWithin(owner)
				apply(Kit.canvas(root))
			end
		end)
	end
	apply(Kit.canvas(root))
	local resized = root:GetPropertyChangedSignal("AbsoluteSize"):Connect(run)
	local uiScale = root:FindFirstChildOfClass("UIScale")
	local rescaled = if uiScale then uiScale:GetPropertyChangedSignal("Scale"):Connect(run) else nil
	local stopWatching = Glyphs.watch(function()
		run()
	end)
	owner.Destroying:Connect(function()
		resized:Disconnect()
		if rescaled then
			rescaled:Disconnect()
		end
		stopWatching()
	end)
end

-- A rect from UX/UiLayout as a frame's position and size (canvas pixels, top-left origin).
function Kit.place(object: GuiObject, rect: { x: number, y: number, w: number, h: number })
	object.AnchorPoint = Vector2.zero
	object.Position = UDim2.fromOffset(rect.x, rect.y)
	object.Size = UDim2.fromOffset(rect.w, rect.h)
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
	local label = Type.label({
		parent = t.parent,
		text = t.text,
		size = t.size or Theme.type.body.size,
		color = t.color or Theme.text.onNight,
		align = t.align,
		wrap = t.wrap,
		box = t.box,
		position = t.position,
		anchor = t.anchor,
		order = t.order,
		name = t.name,
	})
	label.FontFace = t.font or Theme.font.ui
	if t.wrap then
		label.AutomaticSize = Enum.AutomaticSize.Y
	end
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

-- A ticket button (Ink/Controls): candle for the one primary action, paper secondary, quiet
-- tertiary. Gamepad-focusable with the candle mat; presses with the Ink Snap squash.
function Kit.button(o: ButtonOptions): Button
	local kind = o.kind or "secondary"
	local made = Controls.button({
		parent = o.parent,
		text = o.text,
		style = if kind == "primary"
			then "candle"
			elseif kind == "secondary" then "paper"
			else "quiet",
		size = o.size,
		position = o.position,
		anchor = o.anchor,
		order = o.order,
		name = o.name,
		small = kind ~= "primary",
		onClick = o.onClick,
	})
	return {
		holder = made.holder,
		button = made.button,
		setText = made.setText,
		setEnabled = made.setEnabled,
	}
end

-- Gamepad and console focus on a screen's main action (§ focus: every screen has a start). Also
-- for a PC player whose last input was a gamepad, so focus is never lost after a menu closes.
function Kit.focus(button: GuiObject)
	if GuiService.SelectedObject ~= nil then
		Focus.select(button)
		return
	end
	Focus.start(button)
end

-- Whether `control` may act right now (UI/Ink/InputGate: visible, on an enabled screen, not under
-- a modal). For hand-built callbacks outside Ink/Controls.
function Kit.canAct(control: GuiObject): boolean
	return (InputGate.allows(control, "fire"))
end

-- A display-type stamp (WELCOME TO SPOOKSIDE, TIME!): lands with the Ink Snap stamp, then fades.
function Kit.stamp(parent: Instance, text: string, color: Color3?, seconds: number?): TextLabel
	local label = Type.label({
		parent = parent,
		text = text,
		role = Theme.type.display,
		size = 72,
		color = color or Theme.state.focus,
		align = Enum.TextXAlignment.Center,
		box = UDim2.fromOffset(1200, 110),
		position = UDim2.fromScale(0.5, 0.36),
		anchor = Vector2.new(0.5, 0.5),
		name = "Stamp",
		scaled = true,
		shadow = true,
	})
	Motion.stamp(label)
	task.delay(seconds or 1.6, function()
		if label.Parent then
			Motion.fade(label, { TextTransparency = 1, TextStrokeTransparency = 1 }, 0.3)
			local outline = label:FindFirstChildOfClass("UIStroke")
			if outline then
				Motion.fade(outline, { Transparency = 1 }, 0.3)
			end
			task.delay(0.35, function()
				label:Destroy()
			end)
		end
	end)
	return label
end

-- A horizontal progress tube (track + fill). Returns a setter for 0..1.
function Kit.bar(parent: Instance, size: UDim2, fillColor: Color3?): (number) -> ()
	local _, set = Pieces.tube(parent, size, fillColor or Theme.state.focus)
	return set
end

return Kit
