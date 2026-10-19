--!strict
-- Who owns input (the INACTIVE CONTRACT). Pure decision logic for the client UI, headless-tested;
-- UI/Ink/InputGate applies it to the real GuiObjects.
--
-- The bug it exists for (P1, "ghost PLAY"): non-Active frames do not sink mouse or touch input, so
-- while a Hub book, the full-canvas shop or a panel in its close animation covered the Gate Ticket,
-- clicking where PLAY used to be still fired PLAY. The rule, in one place:
--
--   * While any blocking modal is open, everything outside the TOP open modal is inert: it fires no
--     callback (mouse, touch, controller, keyboard) and cannot take gamepad focus.
--   * A closing modal is inert from the FIRST frame of its close, and keeps the layers under it
--     inert until it is gone (so a click on the fading panel never lands on the Hub behind it).
--   * A control that is not visible on screen (itself or any ancestor hidden, its ScreenGui off,
--     not in the game) fires nothing and takes no focus, whatever the layers above say.
--
-- The stack holds one entry per modal, bottom to top. An entry without a root (a modal that did not
-- name its frame) blocks gameplay input like any modal but cannot say which controls it contains,
-- so it never gates callbacks.
--
-- SIDE modals (the Hub's books: a sheet beside the Gate Ticket, never over it) leave the screen's
-- NAV layer live: the index tabs, the seals and PLAY stay visible next to a book, so they must work
-- (a visible control that does nothing is a dead click). A tab switches books, PLAY opens its card.
-- Anything a book's own frame covers still takes nothing: the modal root is Active and sinks the
-- click. Any non-side modal (the full-canvas shop, the PLAY card, Settings, a confirm card) makes the
-- nav inert again, open or closing.

local InputOwnership = {}

export type EntryState = "open" | "closing"

export type Entry = {
	id: string,
	state: EntryState,
	rooted: boolean,
	side: boolean, -- a side sheet: the nav layer stays live beside it
}

export type Stack = { entries: { Entry } }

-- What the engine adapter reads off a control. `within` (the ids of the modal entries whose root
-- contains the control) is separate: it is the only fact that needs the whole stack.
export type Facts = {
	attached: boolean, -- the control is in the game's DataModel
	screenEnabled: boolean, -- its ScreenGui is Enabled (true when it is not under one)
	shown: boolean, -- it and every ancestor up to the ScreenGui is Visible
	interactable: boolean, -- it and every ancestor is Interactable
	selectable: boolean?, -- focus only: the control itself is Selectable
	nav: boolean?, -- it belongs to the screen's nav layer (live beside side modals)
}

export type Purpose = "fire" | "focus" | "focusStart"

export type Verdict = { ok: boolean, reason: string? }

function InputOwnership.newStack(): Stack
	return { entries = {} }
end

local function indexOf(stack: Stack, id: string): number?
	for index, entry in stack.entries do
		if entry.id == id then
			return index
		end
	end
	return nil
end

-- A modal opened. The same id reopens in place: the earlier entry (open or still closing) is
-- replaced and the new one goes on top.
function InputOwnership.open(stack: Stack, id: string, rooted: boolean?, side: boolean?)
	local existing = indexOf(stack, id)
	if existing then
		table.remove(stack.entries, existing)
	end
	table.insert(
		stack.entries,
		{ id = id, state = "open", rooted = rooted ~= false, side = side == true }
	)
end

-- A modal started to close: it is inert at once but still holds the layers under it inert.
-- Returns whether there was an open entry to close.
function InputOwnership.beginClose(stack: Stack, id: string): boolean
	local index = indexOf(stack, id)
	local entry = if index then stack.entries[index] else nil
	if not entry or entry.state == "closing" then
		return false
	end
	entry.state = "closing"
	return true
end

-- The close finished (the panel is gone) or was never going to animate.
function InputOwnership.release(stack: Stack, id: string)
	local index = indexOf(stack, id)
	if index then
		table.remove(stack.entries, index)
	end
end

function InputOwnership.has(stack: Stack, id: string): boolean
	return indexOf(stack, id) ~= nil
end

function InputOwnership.isClosing(stack: Stack, id: string): boolean
	local index = indexOf(stack, id)
	return index ~= nil and stack.entries[index].state == "closing"
end

-- Gameplay input and the Roblox touch controls pause only while a modal is OPEN: a closing one has
-- already handed them back.
function InputOwnership.gameplayBlocked(stack: Stack): boolean
	for _, entry in stack.entries do
		if entry.state == "open" then
			return true
		end
	end
	return false
end

-- The topmost open entry that can say what it contains (nil: none).
function InputOwnership.top(stack: Stack): Entry?
	for index = #stack.entries, 1, -1 do
		local entry = stack.entries[index]
		if entry.state == "open" and entry.rooted then
			return entry
		end
	end
	return nil
end

-- Whether the layers under the modals are inert: any rooted modal, open or still closing.
function InputOwnership.underlayInert(stack: Stack): boolean
	for _, entry in stack.entries do
		if entry.rooted then
			return true
		end
	end
	return false
end

-- Whether the nav layer is inert: any rooted modal that is not a side sheet, open or still closing.
function InputOwnership.navInert(stack: Stack): boolean
	for _, entry in stack.entries do
		if entry.rooted and not entry.side then
			return true
		end
	end
	return false
end

-- Whether a modal's OWN controls take input: it is open and nothing open sits above it.
function InputOwnership.modalInteractable(stack: Stack, id: string): boolean
	local index = indexOf(stack, id)
	local entry = if index then stack.entries[index] else nil
	if not entry or entry.state ~= "open" then
		return false
	end
	if not entry.rooted then
		return true
	end
	local top = InputOwnership.top(stack)
	return top ~= nil and top.id == id
end

local function contains(list: { string }, id: string): boolean
	return table.find(list, id) ~= nil
end

-- Why a control is blocked by the modal stack, or nil when the stack lets it through.
function InputOwnership.blockedByStack(stack: Stack, within: { string }, nav: boolean?): string?
	-- The nav layer beside side sheets only (outside every modal root).
	if nav and #within == 0 and not InputOwnership.navInert(stack) then
		return nil
	end
	local top = InputOwnership.top(stack)
	-- A closing modal's own controls are dead from the first frame of its close, even while an
	-- open modal above it contains them (a nested root).
	for _, entry in stack.entries do
		if
			entry.rooted
			and entry.state == "closing"
			and contains(within, entry.id)
			and not (top ~= nil and contains(within, top.id))
		then
			return "closing"
		end
	end
	if top then
		if contains(within, top.id) then
			return nil
		end
		return if #within > 0 then "covered" else "modal"
	end
	-- No open modal, but one is still leaving: the layers under it wait for it to be gone.
	for _, entry in stack.entries do
		if entry.rooted and entry.state == "closing" then
			return "settling"
		end
	end
	return nil
end

-- The one decision. `within` lists the ids of the stack entries whose root contains the control.
-- "focusStart" is a screen choosing where its controller focus begins: it may run a moment before
-- the screen registered its modal, so the stack is not consulted (hidden, detached and
-- non-interactable controls are still refused).
function InputOwnership.verdict(
	stack: Stack,
	within: { string },
	facts: Facts,
	purpose: Purpose
): Verdict
	if not facts.attached then
		return { ok = false, reason = "detached" }
	end
	if not facts.screenEnabled then
		return { ok = false, reason = "screenDisabled" }
	end
	if not facts.shown then
		return { ok = false, reason = "hidden" }
	end
	if not facts.interactable then
		return { ok = false, reason = "inert" }
	end
	if purpose ~= "fire" and facts.selectable == false then
		return { ok = false, reason = "unselectable" }
	end
	if purpose ~= "focusStart" then
		local blocked = InputOwnership.blockedByStack(stack, within, facts.nav)
		if blocked then
			return { ok = false, reason = blocked }
		end
	end
	return { ok = true }
end

function InputOwnership.canFire(stack: Stack, within: { string }, facts: Facts): boolean
	return InputOwnership.verdict(stack, within, facts, "fire").ok
end

function InputOwnership.canFocus(stack: Stack, within: { string }, facts: Facts): boolean
	return InputOwnership.verdict(stack, within, facts, "focus").ok
end

return table.freeze(InputOwnership)
