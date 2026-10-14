--!strict
-- Controller focus contracts for interactive screens (MIDNIGHT_PAPER_AND_INK §9.2,
-- RESPONSIVE_INPUT_MATRIX §2.3, docs/ux/overnight-player-slice/INPUT_MATRIX.md). Every screen
-- declares a deterministic initial focus, its focusable nodes with explicit directional links,
-- and what Back does. `problems` rejects a contract that could strand a gamepad player:
-- a missing or unknown initial focus, a link to nothing, a node focus can never reach, a region
-- focus can enter but never leave (a focus trap), or an undeclared Back.
--
-- Abstract on purpose: nodes are roles ("rail", "ready"), not pixels. Figma owns the layout;
-- the client maps each node to its GuiObject and sets `NextSelection*` from these links.
-- Pure: no engine access.

local FocusGraph = {}

export type Direction = "up" | "down" | "left" | "right"

export type Node = {
	up: string?,
	down: string?,
	left: string?,
	right: string?,
	-- A list or rail that moves focus inside itself (D-pad left/right through cards) and is
	-- entered and left as one node. Documentation only; the validator treats it as one stop.
	group: boolean?,
}

-- What Back (B / Esc / the phone back button) does on this screen.
--   close      leave to `target` (a screen id or "hud")
--   node       move focus to `target` (e.g. a secondary button)
--   action     run the named action `target` (e.g. "unready", "skip", "secondary")
--   none       Back does nothing here; `reason` is required and the screen must be `timed`
export type Back = {
	kind: "close" | "node" | "action" | "none",
	target: string?,
	reason: string?,
}

export type Screen = {
	id: string,
	initialFocus: string,
	nodes: { [string]: Node },
	back: Back,
	-- The server moves the player on by itself (a deadline), so a screen without a Back exit
	-- still cannot hold anyone.
	timed: boolean?,
	-- A choice only the player answers (the first pick): answering is the way out, focus can
	-- always reach it, and nothing answers it for them.
	required: boolean?,
	-- The place's base HUD (the Hub): Back has nothing to return to, and the player can always
	-- walk away from it.
	root: boolean?,
	-- Specified but not in the runtime yet: the contract is the design target, with no
	-- GuiObjects to map until the screen is built.
	planned: boolean?,
}

local DIRECTIONS: { Direction } = { "up", "down", "left", "right" }

local function neighbours(node: Node): { string }
	local out = {}
	for _, direction in DIRECTIONS do
		local target = (node :: any)[direction]
		if target then
			table.insert(out, target)
		end
	end
	return out
end

-- Every node reachable from `start` by following links (including `start`).
local function reach(nodes: { [string]: Node }, start: string): { [string]: boolean }
	local seen: { [string]: boolean } = {}
	local stack = { start }
	while #stack > 0 do
		local id = table.remove(stack) :: string
		local node = nodes[id]
		if seen[id] or not node then
			continue
		end
		seen[id] = true
		for _, next in neighbours(node) do
			if not seen[next] then
				table.insert(stack, next)
			end
		end
	end
	return seen
end

local function sortedKeys(map: { [string]: any }): { string }
	local keys = {}
	for key in map do
		table.insert(keys, key)
	end
	table.sort(keys)
	return keys
end

-- Returns every problem found; an empty list means a controller player can always see where
-- focus starts, reach every control, and get back out.
function FocusGraph.problems(screen: Screen): { string }
	local problems: { string } = {}
	local function fail(message: string, ...: any)
		table.insert(problems, string.format("%s: " .. message, screen.id, ...))
	end

	local ids = sortedKeys(screen.nodes)
	if #ids == 0 then
		fail("no focusable nodes; a screen without controls needs no focus contract")
		return problems
	end
	if not screen.nodes[screen.initialFocus] then
		fail("initial focus %q is not a node", screen.initialFocus)
	end

	for _, id in ids do
		local node = screen.nodes[id]
		for _, direction in DIRECTIONS do
			local target = (node :: any)[direction]
			if target == id then
				fail("node %q links %s to itself", id, direction)
			elseif target and not screen.nodes[target] then
				fail("node %q links %s to unknown node %q", id, direction, target)
			end
		end
	end

	if screen.nodes[screen.initialFocus] then
		local fromStart = reach(screen.nodes, screen.initialFocus)
		for _, id in ids do
			if not fromStart[id] then
				fail("node %q cannot be reached from the initial focus", id)
			elseif not reach(screen.nodes, id)[screen.initialFocus] then
				fail("focus trap: node %q cannot get back to %q", id, screen.initialFocus)
			end
		end
	end

	local back = screen.back
	if back.kind == "none" then
		if not back.reason or back.reason == "" then
			fail("Back does nothing but no reason is given")
		end
		if not (screen.timed or screen.required or screen.root) then
			fail(
				"Back does nothing and the screen is not timed, a required choice or a base HUD: "
					.. "the player could be stuck"
			)
		end
	elseif not back.target or back.target == "" then
		fail("Back %s has no target", back.kind)
	elseif back.kind == "node" and not screen.nodes[back.target] then
		fail("Back moves focus to unknown node %q", back.target)
	end

	return problems
end

-- The node focus moves to from `id` in `direction`, or `id` itself when there is no link
-- (focus never disappears; it stays put).
function FocusGraph.move(screen: Screen, id: string, direction: Direction): string
	local node = screen.nodes[id]
	if not node then
		return screen.initialFocus
	end
	local target = (node :: any)[direction]
	if target and screen.nodes[target] then
		return target
	end
	return id
end

return table.freeze(FocusGraph)
