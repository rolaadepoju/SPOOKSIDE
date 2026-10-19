--!strict
-- The engine side of the INACTIVE CONTRACT (decisions: Shared/UX/InputOwnership, headless-tested).
-- Everything that must not take input is made inert here, in one place, with the engine's own
-- mechanism: GuiObject.Interactable = false (no mouse, touch or gamepad events; it is also set on
-- every descendant, so nothing depends on how the engine inherits it) and Selectable = false (no
-- gamepad focus). The previous values are remembered and restored.
--
--   modal open     the modal's root takes the clicks (Active); the registered underlay (the screen's
--                  own chrome, e.g. the Hub's Gate Ticket, tabs and seals) and any modal below the
--                  top one go inert
--   modal closing  the modal is inert from the FIRST frame of its close and keeps the underlay
--                  inert until it is gone (Destroying, unparented, or MAX_CLOSE_SECONDS)
--   callbacks      Controls (and Focus) ask `allows` before they act: a hidden control, a disabled
--                  screen or a control outside the top modal refuses, whatever the properties say
--                  (belt and braces for objects created while the stack was busy)
--
-- Used by UI/Kit (modal stack), UI/Ink/Motion (panelOut / dismiss) and UI/Ink/Controls.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local InputOwnership = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UX"):WaitForChild("InputOwnership")
)

local InputGate = {}

-- A close that never reports it is gone must not hold the screen under it dead.
InputGate.MAX_CLOSE_SECONDS = 0.6

local stack = InputOwnership.newStack()
local roots: { [string]: GuiObject } = {}
local generation: { [string]: number } = {}

type Record = { interactable: boolean, selectable: boolean }
local records: { [GuiObject]: Record } = setmetatable({}, { __mode = "k" }) :: any
-- The covered layers: "plain" (inert under any rooted modal) or "nav" (live beside side sheets).
local underlay: { [GuiObject]: "plain" | "nav" } = setmetatable({}, { __mode = "k" }) :: any
local inertRoots: { [GuiObject]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local settled: { () -> () } = {}
local goneHandler: ((string) -> ())? = nil

local function inertOne(object: GuiObject)
	if not records[object] then
		records[object] = { interactable = object.Interactable, selectable = object.Selectable }
	end
	object.Interactable = false
	object.Selectable = false
end

-- True when `object` is one of `spared`, inside one, or an ancestor of one: the engine inherits
-- Interactable down the tree, so a live modal nested inside an inert one (the shop's confirm card
-- inside the shop) needs its whole ancestor chain left interactable.
local function isSpared(object: GuiObject, spared: { GuiObject }): boolean
	for _, keep in spared do
		if object == keep or object:IsDescendantOf(keep) or keep:IsDescendantOf(object) then
			return true
		end
	end
	return false
end

-- Makes `object` and everything under it take no input and no gamepad focus, except `spared`
-- subtrees (live modals nested inside it) and their ancestor chain. Focus that sat inside is
-- released. Reversible with `restore`; a panel that is about to be destroyed never needs it.
function InputGate.makeInert(object: GuiObject, spared: { GuiObject }?)
	local keep = spared or {}
	if #keep == 0 and inertRoots[object] then
		return -- already inert (a stack change re-applies without walking the tree again)
	end
	if #keep == 0 then
		inertRoots[object] = true
	else
		inertRoots[object] = nil -- partly live: the next apply walks it again
	end
	if not isSpared(object, keep) then
		inertOne(object)
	end
	for _, descendant in object:GetDescendants() do
		if descendant:IsA("GuiObject") and not isSpared(descendant, keep) then
			inertOne(descendant)
		end
	end
	local selected = GuiService.SelectedObject
	if selected and (selected == object or selected:IsDescendantOf(object)) then
		GuiService.SelectedObject = nil
	end
end

-- Gives back what `makeInert` took (objects it never touched keep what they have).
function InputGate.restore(object: GuiObject)
	inertRoots[object] = nil
	local function back(target: GuiObject)
		inertRoots[target] = nil
		local record = records[target]
		if record then
			records[target] = nil
			target.Interactable = record.interactable
			target.Selectable = record.selectable
		end
	end
	back(object)
	for _, descendant in object:GetDescendants() do
		if descendant:IsA("GuiObject") then
			back(descendant)
		end
	end
end

-- Facts + containment for a control, as InputOwnership reads them.
function InputGate.facts(control: GuiObject): (InputOwnership.Facts, { string })
	local gui = control:FindFirstAncestorOfClass("ScreenGui")
	local shown = true
	local interactable = true
	local node: Instance? = control
	while node and node ~= gui do
		if node:IsA("GuiObject") then
			if not node.Visible then
				shown = false
			end
			if not node.Interactable then
				interactable = false
			end
		end
		node = node.Parent
	end
	local within: { string } = {}
	for _, entry in stack.entries do
		local root = roots[entry.id]
		if root and (control == root or control:IsDescendantOf(root)) then
			table.insert(within, entry.id)
		end
	end
	local nav = false
	for object, kind in underlay do
		if kind == "nav" and (control == object or control:IsDescendantOf(object)) then
			nav = true
			break
		end
	end
	return {
		attached = control:IsDescendantOf(game),
		screenEnabled = gui == nil or gui.Enabled,
		shown = shown,
		interactable = interactable,
		selectable = control.Selectable,
		nav = nav,
	},
		within
end

function InputGate.verdict(
	control: GuiObject,
	purpose: InputOwnership.Purpose?
): InputOwnership.Verdict
	local facts, within = InputGate.facts(control)
	return InputOwnership.verdict(stack, within, facts, purpose or "fire")
end

-- Whether `control` may act (purpose "fire"), take gamepad focus ("focus") or be where focus starts
-- ("focusStart"). The second value is the reason when it may not.
function InputGate.allows(control: GuiObject, purpose: InputOwnership.Purpose?): (boolean, string?)
	local verdict = InputGate.verdict(control, purpose)
	return verdict.ok, verdict.reason
end

-- Runs `action` only while the control may act.
function InputGate.guard(control: GuiObject, action: () -> ()): () -> ()
	return function()
		if InputGate.allows(control, "fire") then
			action()
		end
	end
end

-- Applies the stack to the objects: the underlay is inert under any modal; a modal takes input only
-- while it is the top open one.
local function layerInert(kind: "plain" | "nav"): boolean
	return if kind == "nav"
		then InputOwnership.navInert(stack)
		else InputOwnership.underlayInert(stack)
end

local function apply()
	for object, kind: "plain" | "nav" in underlay do
		if object.Parent then
			if layerInert(kind) then
				InputGate.makeInert(object)
			else
				InputGate.restore(object)
			end
		end
	end
	-- The live modals' roots: a covered modal that contains one (a confirm card inside the shop)
	-- keeps that subtree and its ancestor chain interactable.
	local live: { GuiObject } = {}
	for _, entry in stack.entries do
		local root = roots[entry.id]
		if root and entry.rooted and entry.state == "open" and root.Parent then
			if InputOwnership.modalInteractable(stack, entry.id) then
				table.insert(live, root)
			end
		end
	end
	for _, entry in stack.entries do
		local root = roots[entry.id]
		if root and entry.rooted and entry.state == "open" and root.Parent then
			if InputOwnership.modalInteractable(stack, entry.id) then
				InputGate.restore(root)
			else
				local nested: { GuiObject } = {}
				for _, keep in live do
					if keep:IsDescendantOf(root) then
						table.insert(nested, keep)
					end
				end
				if #nested > 0 then
					InputGate.restore(root) -- re-walk with the live subtree spared
				end
				InputGate.makeInert(root, nested)
			end
		end
	end
	-- A closing panel stays dead whatever was restored around it (a panel nested in the one that
	-- just became the top modal again).
	for _, entry in stack.entries do
		local root = roots[entry.id]
		if root and entry.rooted and entry.state == "closing" and root.Parent then
			InputGate.makeInert(root)
		end
	end
end

local function closingCount(): number
	local count = 0
	for _, entry in stack.entries do
		if entry.state == "closing" then
			count += 1
		end
	end
	return count
end

local function release(id: string, token: number)
	if generation[id] ~= token or not InputOwnership.isClosing(stack, id) then
		return
	end
	InputOwnership.release(stack, id)
	roots[id] = nil
	apply()
	if closingCount() == 0 then
		for _, listener in table.clone(settled) do
			listener()
		end
	end
end

-- A modal opened. A rooted modal takes the clicks inside its root (Active); a modal without a root
-- (`root` nil) only pauses gameplay input and gates nothing.
-- `side`: a sheet beside the screen's nav (a Hub book), which leaves the nav layer live.
function InputGate.openModal(id: string, root: GuiObject?, side: boolean?)
	generation[id] = (generation[id] or 0) + 1
	local token = generation[id]
	InputOwnership.open(stack, id, root ~= nil, side)
	if root then
		roots[id] = root
		InputGate.restore(root) -- a root that closed before and is shown again
		root.Active = true
		root.Destroying:Once(function()
			-- A modal whose frame is destroyed without closing never leaves the screen under it dead.
			if roots[id] == root and generation[id] == token then
				if InputOwnership.isClosing(stack, id) then
					release(id, token)
				elseif goneHandler then
					goneHandler(id)
				end
			end
		end)
	else
		roots[id] = nil
	end
	apply()
end

-- The modal started to close: inert now, the layers under it stay inert until it is gone.
function InputGate.beginClose(id: string)
	if not InputOwnership.has(stack, id) then
		return
	end
	local token = generation[id] or 0
	local root = roots[id]
	InputOwnership.beginClose(stack, id)
	if root and root.Parent and root:IsDescendantOf(game) then
		InputGate.makeInert(root)
		apply()
		root.AncestryChanged:Connect(function()
			if not root:IsDescendantOf(game) then
				release(id, token)
			end
		end)
		task.delay(InputGate.MAX_CLOSE_SECONDS, function()
			release(id, token)
		end)
	else
		apply()
		release(id, token)
	end
end

-- Called once the last closing modal is gone (focus can return to the layer under it).
function InputGate.onSettled(listener: () -> ())
	table.insert(settled, listener)
end

-- Called when an OPEN modal's root was destroyed without being closed (Kit closes it).
function InputGate.onModalGone(handler: (string) -> ())
	goneHandler = handler
end

function InputGate.settling(): boolean
	return closingCount() > 0
end

-- Registers a screen's chrome (a frame and everything under it) as the layer modals cover: inert
-- while any rooted modal is open or closing, live again after. Controls added later are covered too.
-- `nav`: the screen's navigation (tabs, seals, PLAY), which stays live beside side sheets.
function InputGate.registerUnderlay(object: GuiObject, nav: boolean?)
	if underlay[object] then
		return
	end
	local kind: "plain" | "nav" = if nav then "nav" else "plain"
	underlay[object] = kind
	object.DescendantAdded:Connect(function(descendant: Instance)
		if descendant:IsA("GuiObject") and layerInert(kind) then
			inertOne(descendant)
		end
	end)
	if layerInert(kind) then
		InputGate.makeInert(object)
	end
end

function InputGate.modalOpen(): boolean
	return InputOwnership.top(stack) ~= nil
end

return table.freeze(InputGate)
