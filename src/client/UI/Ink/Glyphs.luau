--!strict
-- Live input glyphs (UX/InputGlyphs decides; this draws). The current mode follows
-- UserInputService.PreferredInput and switches live when the player picks up another device.
-- Keyboard: a paper key cap with the bound key ("E", "Shift"). Gamepad: the platform's own button
-- image from the engine (UserInputService:GetImageForKeyCode), else a round seal with the letter.
-- Touch: nothing (touch players get on-screen buttons). Bound keys are read from the player's
-- live GameplayInput context, so a rebinding shows its new key.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local InputGlyphs =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UX"):WaitForChild("InputGlyphs"))
local Theme = require(script.Parent.Parent.Theme)
local Type = require(script.Parent.Type)

local Glyphs = {}

export type Mode = InputGlyphs.Mode

local listeners: { (Mode) -> () } = {}
local current: Mode = "keyboard"

local function read(): Mode
	local ok, preferred = pcall(function()
		return (UserInputService :: any).PreferredInput
	end)
	local name = if ok and typeof(preferred) == "EnumItem" then preferred.Name else nil
	return InputGlyphs.mode(name, UserInputService:GetLastInputType().Name)
end

local function refresh()
	local mode: Mode = read()
	if mode == current then
		return
	end
	current = mode
	for _, listener in listeners do
		task.spawn(listener, mode)
	end
end

current = read()
pcall(function()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refresh)
end)
UserInputService.LastInputTypeChanged:Connect(refresh)

function Glyphs.mode(): Mode
	return current
end

-- Calls `fn(mode)` now and on every change. Returns a disconnect function.
function Glyphs.watch(fn: (Mode) -> ()): () -> ()
	table.insert(listeners, fn)
	task.spawn(fn, current)
	return function()
		local index = table.find(listeners, fn)
		if index then
			table.remove(listeners, index)
		end
	end
end

local function isGamepadKey(name: string): boolean
	return string.sub(name, 1, 6) == "Button"
		or string.sub(name, 1, 4) == "DPad"
		or string.sub(name, 1, 10) == "Thumbstick"
end

-- The KeyCode name the live GameplayInput context binds to an action for `mode`, if any.
function Glyphs.bound(actionId: string, mode: Mode): string?
	local actionName = InputGlyphs.actionName(actionId)
	local context = Players.LocalPlayer:FindFirstChild("GameplayInput")
	local action = actionName and context and context:FindFirstChild(actionName)
	if not action then
		return nil
	end
	for _, binding in action:GetChildren() do
		if binding:IsA("InputBinding") then
			local name = binding.KeyCode.Name
			if
				name ~= "Unknown"
				and name ~= "None"
				and (mode == "gamepad") == isGamepadKey(name)
			then
				return name
			end
		end
	end
	return nil
end

export type Cap = {
	holder: Frame,
	set: (Mode) -> (),
	-- Dims the cap while its action is not ready (cooling, disabled): the key is still the key, it
	-- just does nothing yet. Survives mode changes.
	setDim: (boolean) -> (),
}

-- A glyph cap `size` canvas pixels tall for a gameplay action (InputBindings id) or a menu glyph
-- (`menu = true`: confirm, back, locker…). Follows the mode by itself when `live`.
function Glyphs.cap(parent: Instance, id: string, size: number, menu: boolean?, live: boolean?): Cap
	local holder = Instance.new("Frame")
	holder.Name = "Glyph"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromOffset(size, size)
	holder.AutomaticSize = Enum.AutomaticSize.X
	local key = Instance.new("Frame")
	key.Name = "Key"
	key.BorderSizePixel = 0
	key.Size = UDim2.fromOffset(size, size)
	key.AutomaticSize = Enum.AutomaticSize.X
	key.Parent = holder
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Color = Theme.line.ink
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = key
	local corner = Instance.new("UICorner")
	corner.Parent = key
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, math.floor(size * 0.22))
	pad.PaddingRight = UDim.new(0, math.floor(size * 0.22))
	pad.Parent = key
	local text = Type.label({
		parent = key,
		text = "",
		role = Theme.type.buttonSmall,
		size = math.floor(size * 0.58),
		color = Theme.text.onPaper,
		align = Enum.TextXAlignment.Center,
		box = UDim2.fromScale(0, 1),
	})
	text.AutomaticSize = Enum.AutomaticSize.X
	local image = Instance.new("ImageLabel")
	image.Name = "Image"
	image.BackgroundTransparency = 1
	image.Size = UDim2.fromOffset(size, size)
	image.Visible = false
	image.Parent = holder

	local function set(mode: Mode)
		local glyph = if menu
			then InputGlyphs.menu(id, mode)
			else InputGlyphs.forAction(id, mode, Glyphs.bound(id, mode))
		holder.Visible = glyph.show
		if not glyph.show or not glyph.keyCode then
			return
		end
		local imageId = ""
		if mode == "gamepad" then
			local enumItem = (Enum.KeyCode :: any)[glyph.keyCode]
			local ok, found = pcall(function()
				return UserInputService:GetImageForKeyCode(enumItem)
			end)
			imageId = if ok and typeof(found) == "string" then found else ""
		end
		image.Image = imageId
		image.Visible = imageId ~= ""
		key.Visible = imageId == ""
		-- Keyboard: a paper key cap. Gamepad without an engine image: a round bone seal.
		key.BackgroundColor3 = if mode == "gamepad"
			then Theme.palette.bone
			else Theme.surface.paperRaised
		corner.CornerRadius = if mode == "gamepad" then UDim.new(1, 0) else UDim.new(0, 4)
		text.Text = glyph.label or ""
	end
	local function setDim(dim: boolean)
		key.BackgroundTransparency = if dim then 0.55 else 0
		stroke.Transparency = if dim then 0.5 else 0
		text.TextTransparency = if dim then 0.45 else 0
		image.ImageTransparency = if dim then 0.55 else 0
	end
	holder.Parent = parent
	if live ~= false then
		local stop = Glyphs.watch(set)
		holder.Destroying:Connect(stop)
	else
		set(current)
	end
	return { holder = holder, set = set, setDim = setDim }
end

return Glyphs
