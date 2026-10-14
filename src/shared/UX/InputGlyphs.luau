--!strict
-- Which input glyphs the UI shows (docs/ui/MOBILE_CONTROLLER_UI_V1.md, FINAL_PASS_V1_1 §4): the
-- real bindings of the player's current input mode, swapped live when they switch devices.
-- Keyboard shows the bound key, a gamepad its button (the client asks the engine for the
-- platform's own glyph image), touch shows no glyph at all: touch players get on-screen buttons,
-- never a key name. Pure: the client passes in the engine's mode and the bound KeyCode names.

local Shared = script.Parent.Parent
local InputBindings = require(Shared.Input.InputBindings)

local InputGlyphs = {}

export type Mode = "keyboard" | "gamepad" | "touch"

export type Glyph = {
	show: boolean, -- false on touch: the on-screen button is the affordance
	keyCode: string?, -- Enum.KeyCode item name (the client may ask the engine for its image)
	label: string?, -- short text for the key cap when no image exists
}

-- The input mode from UserInputService.PreferredInput (Enum.PreferredInput item name), falling
-- back to the last input type (Enum.UserInputType item name) where that is all there is.
function InputGlyphs.mode(preferred: string?, lastInputType: string?): Mode
	if preferred == "Touch" then
		return "touch"
	elseif preferred == "Gamepad" or preferred == "MicroGamepad" then
		return "gamepad"
	elseif preferred == "KeyboardAndMouse" then
		return "keyboard"
	end
	if lastInputType then
		if string.find(lastInputType, "Gamepad", 1, true) then
			return "gamepad"
		elseif lastInputType == "Touch" then
			return "touch"
		end
	end
	return "keyboard"
end

local LABELS: { [string]: string } = {
	LeftShift = "Shift",
	RightShift = "Shift",
	LeftControl = "Ctrl",
	RightControl = "Ctrl",
	LeftAlt = "Alt",
	Space = "Space",
	Return = "Enter",
	Escape = "Esc",
	Tab = "Tab",
	Backspace = "Bksp",
	ButtonA = "A",
	ButtonB = "B",
	ButtonX = "X",
	ButtonY = "Y",
	ButtonL1 = "LB",
	ButtonR1 = "RB",
	ButtonL2 = "LT",
	ButtonR2 = "RT",
	ButtonSelect = "View",
	ButtonStart = "Menu",
	DPadUp = "Up",
	DPadDown = "Down",
	DPadLeft = "Left",
	DPadRight = "Right",
	MouseLeftButton = "LMB",
	MouseRightButton = "RMB",
}

local DIGITS: { [string]: string } = {
	Zero = "0",
	One = "1",
	Two = "2",
	Three = "3",
	Four = "4",
	Five = "5",
	Six = "6",
	Seven = "7",
	Eight = "8",
	Nine = "9",
}

-- A short key-cap label for a KeyCode name ("LeftShift" → "Shift", "E" → "E").
function InputGlyphs.label(keyCode: string): string
	local known = LABELS[keyCode]
	if known then
		return known
	end
	return DIGITS[keyCode] or keyCode
end

-- The glyph for a gameplay action (InputBindings id) in `mode`. `bound` is the KeyCode name the
-- live InputContext actually uses for that mode (a rebinding wins over the default).
function InputGlyphs.forAction(actionId: string, mode: Mode, bound: string?): Glyph
	if mode == "touch" then
		return { show = false, keyCode = nil, label = nil }
	end
	local def = InputBindings.get(actionId)
	local keyCode = bound
		or (def and (if mode == "gamepad" then def.gamepad[1] else def.keyboard[1]))
	if not keyCode then
		return { show = false, keyCode = nil, label = nil }
	end
	return { show = true, keyCode = keyCode, label = InputGlyphs.label(keyCode) }
end

-- Menu glyphs (UI navigation, not gameplay): gamepad only. Mouse and touch players press the
-- control itself, and no keyboard key is bound to a menu action (Escape is the Roblox menu), so
-- showing one would promise a key that does nothing.
local MENU: { [Mode]: { [string]: string } } = {
	keyboard = {},
	gamepad = {
		confirm = "ButtonA",
		back = "ButtonB",
		locker = "ButtonY",
		rewards = "ButtonX",
		settings = "ButtonSelect",
		prev = "ButtonL1",
		next = "ButtonR1",
		ready = "ButtonY",
	},
	touch = {},
}

function InputGlyphs.menu(name: string, mode: Mode): Glyph
	local keyCode = MENU[mode][name]
	if not keyCode then
		return { show = false, keyCode = nil, label = nil }
	end
	return { show = true, keyCode = keyCode, label = InputGlyphs.label(keyCode) }
end

-- The Keep HUD action row, in screen order (left to right on desktop). The Monster Attack shows
-- the equipped attack's own name; Grab reads THROW while carrying.
InputGlyphs.ACTION_ROW = table.freeze({ "GrabThrow", "MonsterAttack", "Dash" })

-- Touch buttons for the right thumb (Jump stays the Roblox button): Grab is the biggest.
InputGlyphs.TOUCH_ACTIONS = table.freeze({ "GrabThrow", "MonsterAttack", "Dash" })

-- The InputAction instance name each action binds to (the server builds them: Input/InputContexts).
function InputGlyphs.actionName(actionId: string): string?
	local def = InputBindings.get(actionId)
	return if def then def.name else nil
end

return table.freeze(InputGlyphs)
