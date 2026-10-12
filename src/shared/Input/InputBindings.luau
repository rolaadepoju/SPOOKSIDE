--!strict
-- Gameplay actions and their default bindings for every platform
-- (docs/architecture/CROSS_PLATFORM_REQUIREMENTS.md §2). Gameplay code reads actions by name and
-- never mentions a key or button. Key and button names are Enum.KeyCode item names kept as
-- strings, so this table stays pure; the server turns them into InputBindings.
--
-- Move and Jump come from the Roblox character controls on every platform and are listed for
-- completeness (UI hints, rebinding). The action `name` is the InputAction instance name the
-- simulation reads; it matches the proven greybox contexts ("Dash", "Grab", "Ability").

export type Device = "keyboard" | "gamepad" | "touch"

export type ActionDef = {
	id: string, -- product name, used by UI and settings
	name: string, -- InputAction instance name read by the simulation
	keyboard: { string },
	gamepad: { string },
	-- Touch button slot in the Figma-owned layout. Every gameplay action must have one.
	touchSlot: string,
	-- Built by the engine's character controls rather than an InputAction.
	builtIn: boolean,
	studioOnly: boolean,
}

local actions: { ActionDef } = {
	{
		id = "Move",
		name = "Move",
		keyboard = { "W", "A", "S", "D" },
		gamepad = { "Thumbstick1" },
		touchSlot = "Thumbstick",
		builtIn = true,
		studioOnly = false,
	},
	{
		id = "Jump",
		name = "Jump",
		keyboard = { "Space" },
		gamepad = { "ButtonA" },
		touchSlot = "Jump",
		builtIn = true,
		studioOnly = false,
	},
	{
		id = "Dash",
		name = "Dash",
		keyboard = { "LeftShift" },
		gamepad = { "ButtonB" },
		touchSlot = "Dash",
		builtIn = false,
		studioOnly = false,
	},
	{
		-- Contextual: grab near a loose objective, throw while carrying (hold to charge).
		id = "GrabThrow",
		name = "Grab",
		keyboard = { "E" },
		gamepad = { "ButtonX" },
		touchSlot = "Grab",
		builtIn = false,
		studioOnly = false,
	},
	{
		-- The one equipped Monster Attack, whatever it is.
		id = "MonsterAttack",
		name = "Ability",
		keyboard = { "Q" },
		gamepad = { "ButtonY" },
		touchSlot = "Attack",
		builtIn = false,
		studioOnly = false,
	},
}

local byId: { [string]: ActionDef } = {}
for _, def in actions do
	assert(byId[def.id] == nil, "duplicate action " .. def.id)
	assert(
		#def.keyboard > 0 and #def.gamepad > 0 and def.touchSlot ~= "",
		def.id .. " misses a platform"
	)
	table.freeze(def.keyboard)
	table.freeze(def.gamepad)
	byId[def.id] = table.freeze(def)
end
table.freeze(actions)

local InputBindings = {}

function InputBindings.all(): { ActionDef }
	return actions
end

function InputBindings.get(id: string): ActionDef?
	return byId[id]
end

-- Actions the server must create as InputActions (everything the engine doesn't provide).
function InputBindings.gameplayActions(includeStudioOnly: boolean): { ActionDef }
	local list = {}
	for _, def in actions do
		if not def.builtIn and (includeStudioOnly or not def.studioOnly) then
			table.insert(list, def)
		end
	end
	return list
end

-- Validates a player's saved rebinding overrides (Settings.Controls): action id → key names for
-- one device. Unknown actions, built-in actions, empty lists and keys used by two actions are
-- dropped. `isValidKey` checks a name against Enum.KeyCode on the server.
function InputBindings.sanitizeOverrides(
	overrides: unknown,
	device: Device,
	isValidKey: (string) -> boolean
): { [string]: { string } }
	local clean: { [string]: { string } } = {}
	if typeof(overrides) ~= "table" or device == "touch" then
		return clean
	end
	local used: { [string]: string } = {}
	for _, def in actions do
		local keys = def[device] :: { string }
		for _, key in keys do
			used[key] = def.id
		end
	end
	for id, keys in overrides :: { [any]: any } do
		local def = if typeof(id) == "string" then byId[id] else nil
		if not def or def.builtIn or typeof(keys) ~= "table" then
			continue
		end
		local accepted: { string } = {}
		for _, key in keys do
			if
				typeof(key) == "string"
				and #key <= 32
				and isValidKey(key)
				and (used[key] == nil or used[key] == def.id)
			then
				used[key] = def.id
				table.insert(accepted, key)
			end
		end
		if #accepted > 0 then
			clean[def.id] = accepted
		end
	end
	return clean
end

return table.freeze(InputBindings)
