--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)
local InputBindings = require(ReplicatedStorage.Shared.Input.InputBindings)

local function anyKey(_key: string): boolean
	return true
end

return {
	["the five universal inputs exist on every platform"] = function()
		for _, id in { "Move", "Jump", "Dash", "GrabThrow", "MonsterAttack" } do
			local def = InputBindings.get(id)
			Expect.truthy(def, id)
			local action = def :: InputBindings.ActionDef
			Expect.truthy(#action.keyboard > 0, id .. " keyboard")
			Expect.truthy(#action.gamepad > 0, id .. " gamepad")
			Expect.truthy(action.touchSlot ~= "", id .. " touch")
		end
	end,

	["gameplay InputActions keep the greybox simulation names"] = function()
		local names = {}
		for _, def in InputBindings.gameplayActions(false) do
			table.insert(names, def.name)
		end
		Expect.deepEqual(names, { "Dash", "Grab", "Ability" })
	end,

	["no key or button is bound to two actions"] = function()
		for _, device in { "keyboard", "gamepad" } do
			local seen: { [string]: string } = {}
			for _, def in InputBindings.all() do
				for _, key in (def :: any)[device] do
					Expect.equal(seen[key], nil, device .. " " .. key)
					seen[key] = def.id
				end
			end
		end
	end,

	["rebinding overrides drop unknown, built-in and conflicting entries"] = function()
		local clean = InputBindings.sanitizeOverrides({
			Dash = { "F", "E" }, -- E belongs to GrabThrow
			Jump = { "J" }, -- built in
			Teleport = { "T" }, -- unknown
			MonsterAttack = { "R", 7 },
		}, "keyboard", anyKey)
		Expect.deepEqual(clean, { Dash = { "F" }, MonsterAttack = { "R" } })
		Expect.deepEqual(InputBindings.sanitizeOverrides("nope", "keyboard", anyKey), {})
		Expect.deepEqual(InputBindings.sanitizeOverrides({ Dash = { "F" } }, "touch", anyKey), {})
	end,
}
