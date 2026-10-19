--!strict
-- The INACTIVE CONTRACT (UX/InputOwnership): what may fire a callback or take controller focus
-- while a modal is open, closing or gone, and while the control itself is hidden. These are the
-- P1 "ghost PLAY" cases (clicking where PLAY used to be fired PLAY under a Hub book, the shop or
-- a panel mid-close). The engine adapter (UI/Ink/InputGate) only reads facts and applies this.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)

local InputOwnership = require(ReplicatedStorage.Shared.UX.InputOwnership)

local function onScreen(over: { [string]: any }?): InputOwnership.Facts
	local facts: InputOwnership.Facts = {
		attached = true,
		screenEnabled = true,
		shown = true,
		interactable = true,
		selectable = true,
	}
	for key, value in over or {} do
		(facts :: any)[key] = value
	end
	return facts
end

local NOT_IN_ANY: { string } = {}

local function fires(stack: InputOwnership.Stack, within: { string }, over: { [string]: any }?)
	return InputOwnership.canFire(stack, within, onScreen(over))
end

return {
	["with no modal open every visible control fires and takes focus"] = function()
		local stack = InputOwnership.newStack()
		Expect.truthy(fires(stack, NOT_IN_ANY))
		Expect.truthy(InputOwnership.canFocus(stack, NOT_IN_ANY, onScreen()))
		Expect.falsy(InputOwnership.gameplayBlocked(stack))
		Expect.falsy(InputOwnership.underlayInert(stack))
	end,

	["a hidden PLAY cannot trigger: not shown, screen off, detached"] = function()
		local stack = InputOwnership.newStack()
		Expect.falsy(fires(stack, NOT_IN_ANY, { shown = false }), "an ancestor is hidden")
		Expect.falsy(fires(stack, NOT_IN_ANY, { screenEnabled = false }), "the Hub gui is off")
		Expect.falsy(fires(stack, NOT_IN_ANY, { attached = false }), "destroyed")
		Expect.equal(
			InputOwnership.verdict(stack, NOT_IN_ANY, onScreen({ shown = false }), "fire").reason,
			"hidden"
		)
	end,

	["a modal blocks the UI underneath it: the Hub's PLAY, tabs and seals are inert"] = function()
		local stack = InputOwnership.newStack()
		InputOwnership.open(stack, "hubBook")
		Expect.truthy(InputOwnership.underlayInert(stack))
		Expect.truthy(InputOwnership.gameplayBlocked(stack))
		local verdict = InputOwnership.verdict(stack, NOT_IN_ANY, onScreen(), "fire")
		Expect.falsy(verdict.ok, "PLAY under an open book")
		Expect.equal(verdict.reason, "modal")
		Expect.truthy(fires(stack, { "hubBook" }), "the book's own control works")
		Expect.falsy(InputOwnership.canFocus(stack, NOT_IN_ANY, onScreen()), "no controller focus")
		Expect.truthy(InputOwnership.canFocus(stack, { "hubBook" }, onScreen()))
	end,

	["a modal under the top modal is covered: only the top one takes input"] = function()
		local stack = InputOwnership.newStack()
		InputOwnership.open(stack, "hubBook") -- the full-canvas shop
		InputOwnership.open(stack, "crate") -- the crate reveal on top of it
		Expect.falsy(fires(stack, { "hubBook" }), "the shop under the reveal")
		Expect.equal(
			InputOwnership.verdict(stack, { "hubBook" }, onScreen(), "fire").reason,
			"covered"
		)
		Expect.truthy(fires(stack, { "crate" }))
		Expect.truthy(InputOwnership.modalInteractable(stack, "crate"))
		Expect.falsy(InputOwnership.modalInteractable(stack, "hubBook"))
		InputOwnership.beginClose(stack, "crate")
		Expect.truthy(
			InputOwnership.modalInteractable(stack, "hubBook"),
			"the shop is on top again"
		)
		Expect.truthy(fires(stack, { "hubBook" }))
	end,

	["a closing panel is inert from the first frame, and holds the Hub inert until it is gone"] = function()
		local stack = InputOwnership.newStack()
		InputOwnership.open(stack, "hubBook")
		Expect.truthy(InputOwnership.beginClose(stack, "hubBook"))
		-- The first frame of the close animation:
		local own = InputOwnership.verdict(stack, { "hubBook" }, onScreen(), "fire")
		Expect.falsy(own.ok, "the closing book's own Close button")
		Expect.equal(own.reason, "closing")
		Expect.falsy(InputOwnership.modalInteractable(stack, "hubBook"))
		local under = InputOwnership.verdict(stack, NOT_IN_ANY, onScreen(), "fire")
		Expect.falsy(under.ok, "PLAY under the fading book")
		Expect.equal(under.reason, "settling")
		Expect.truthy(InputOwnership.underlayInert(stack))
		-- Gameplay input is already handed back (the menu is closed for input purposes).
		Expect.falsy(InputOwnership.gameplayBlocked(stack))
		-- Closing twice is a no-op.
		Expect.falsy(InputOwnership.beginClose(stack, "hubBook"))
		-- Gone: the Hub takes input again.
		InputOwnership.release(stack, "hubBook")
		Expect.truthy(fires(stack, NOT_IN_ANY))
		Expect.falsy(InputOwnership.underlayInert(stack))
	end,

	["a closed Shop, Locker or Monster Select cannot trigger"] = function()
		for _, id in { "hubBook", "select" } do
			local stack = InputOwnership.newStack()
			InputOwnership.open(stack, id)
			InputOwnership.beginClose(stack, id)
			Expect.falsy(fires(stack, { id }), id .. " mid-close")
			InputOwnership.release(stack, id)
			-- Gone from the stack: its leftovers are detached or hidden, never live.
			Expect.falsy(fires(stack, { id }, { attached = false }), id .. " destroyed")
			Expect.falsy(fires(stack, { id }, { shown = false }), id .. " hidden")
			Expect.falsy(fires(stack, { id }, { interactable = false }), id .. " made inert")
		end
	end,

	["a panel swapped for another under the same id replaces the closing one"] = function()
		local stack = InputOwnership.newStack()
		InputOwnership.open(stack, "hubBook")
		InputOwnership.beginClose(stack, "hubBook") -- Locker closes ...
		InputOwnership.open(stack, "hubBook") -- ... and the Shop opens in the same breath
		Expect.equal(#stack.entries, 1)
		Expect.truthy(fires(stack, { "hubBook" }), "the new book takes input")
		Expect.falsy(fires(stack, NOT_IN_ANY), "the Hub stays inert")
	end,

	["hidden UI cannot gain controller focus, and a focus start skips the stack only"] = function()
		local stack = InputOwnership.newStack()
		Expect.falsy(InputOwnership.canFocus(stack, NOT_IN_ANY, onScreen({ shown = false })))
		Expect.falsy(
			InputOwnership.canFocus(stack, NOT_IN_ANY, onScreen({ screenEnabled = false }))
		)
		Expect.falsy(InputOwnership.canFocus(stack, NOT_IN_ANY, onScreen({ selectable = false })))
		Expect.falsy(InputOwnership.canFocus(stack, NOT_IN_ANY, onScreen({ interactable = false })))
		-- A screen picking its start focus may run a moment before its modal registers.
		InputOwnership.open(stack, "hubBook")
		Expect.truthy(
			InputOwnership.verdict(stack, NOT_IN_ANY, onScreen(), "focusStart").ok,
			"start focus does not consult the stack"
		)
		Expect.falsy(
			InputOwnership.verdict(stack, NOT_IN_ANY, onScreen({ shown = false }), "focusStart").ok,
			"but never lands on a hidden control"
		)
		Expect.falsy(
			InputOwnership.verdict(
				stack,
				NOT_IN_ANY,
				onScreen({ selectable = false }),
				"focusStart"
			).ok
		)
		-- A press does not need Selectable (a mouse click on a non-selectable control).
		Expect.truthy(fires(stack, { "hubBook" }, { selectable = false }))
	end,

	["a modal without a root pauses gameplay but gates no callback"] = function()
		local stack = InputOwnership.newStack()
		InputOwnership.open(stack, "firstKnockGate", false)
		Expect.truthy(InputOwnership.gameplayBlocked(stack))
		Expect.falsy(InputOwnership.underlayInert(stack))
		Expect.truthy(fires(stack, NOT_IN_ANY))
		InputOwnership.beginClose(stack, "firstKnockGate")
		Expect.truthy(fires(stack, NOT_IN_ANY))
	end,

	["a control inside both a closing modal and the open one above takes input"] = function()
		local stack = InputOwnership.newStack()
		InputOwnership.open(stack, "outer")
		InputOwnership.open(stack, "inner")
		InputOwnership.beginClose(stack, "outer")
		-- Inside the open inner modal (and, by nesting, the closing outer one): live.
		Expect.truthy(fires(stack, { "outer", "inner" }))
		-- Inside only the closing outer modal: dead.
		Expect.falsy(fires(stack, { "outer" }))
	end,

	["beside a side sheet (a Hub book) the nav layer stays live; other chrome stays inert"] = function()
		local stack = InputOwnership.newStack()
		InputOwnership.open(stack, "hubBook", true, true)
		Expect.falsy(InputOwnership.navInert(stack))
		Expect.truthy(InputOwnership.underlayInert(stack), "plain chrome is still covered")
		Expect.truthy(fires(stack, NOT_IN_ANY, { nav = true }), "a tab switches books")
		Expect.falsy(fires(stack, NOT_IN_ANY), "a plain control outside the book is not nav")
		Expect.truthy(fires(stack, { "hubBook" }), "the book's own controls")
		Expect.falsy(fires(stack, NOT_IN_ANY, { nav = true, shown = false }), "a hidden tab")
	end,

	["the nav goes inert under any full-screen modal: the shop, the PLAY card, Settings"] = function()
		local stack = InputOwnership.newStack()
		InputOwnership.open(stack, "hubBook", true, false) -- the full-canvas shop
		Expect.truthy(InputOwnership.navInert(stack))
		Expect.falsy(fires(stack, NOT_IN_ANY, { nav = true }), "hidden PLAY under the shop")
		InputOwnership.release(stack, "hubBook")
		InputOwnership.open(stack, "hubBook", true, true)
		InputOwnership.open(stack, "modeCard", true, false)
		Expect.falsy(fires(stack, NOT_IN_ANY, { nav = true }), "the card over a book")
		Expect.falsy(fires(stack, { "hubBook" }), "the book under the card")
		-- While the full-screen modal is still leaving, the nav waits for it.
		InputOwnership.beginClose(stack, "modeCard")
		Expect.falsy(fires(stack, NOT_IN_ANY, { nav = true }), "closing card still covers")
		InputOwnership.release(stack, "modeCard")
		Expect.truthy(fires(stack, NOT_IN_ANY, { nav = true }), "only the book is left")
	end,

	["releasing an unknown id changes nothing"] = function()
		local stack = InputOwnership.newStack()
		InputOwnership.release(stack, "ghost")
		Expect.equal(#stack.entries, 0)
		Expect.falsy(InputOwnership.beginClose(stack, "ghost"))
		Expect.falsy(InputOwnership.has(stack, "ghost"))
	end,
}
