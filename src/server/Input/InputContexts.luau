--!strict
-- Builds each player's gameplay InputContext from shared/Input/InputBindings, following the proven
-- greybox setup (greybox/server/init.server.luau, makeAction): under Server Authority the
-- InputContext must be a descendant of the Player, so the server creates it.
--
-- Touch buttons are bound by the production HUD once its Figma layout exists; every action
-- already declares its touch slot. Not yet exercised in Studio from production src/.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local InputBindings = require(ReplicatedStorage.Shared.Input.InputBindings)

local InputContexts = {}

InputContexts.CONTEXT_NAME = "GameplayInput"

local function keyCode(name: string): Enum.KeyCode?
	local ok, value = pcall(function()
		return (Enum.KeyCode :: any)[name]
	end)
	return if ok then value else nil
end

function InputContexts.isValidKey(name: string): boolean
	return keyCode(name) ~= nil
end

function InputContexts.build(player: Player, includeStudioOnly: boolean): InputContext
	local existing = player:FindFirstChild(InputContexts.CONTEXT_NAME)
	if existing then
		existing:Destroy()
	end
	local context = Instance.new("InputContext")
	context.Name = InputContexts.CONTEXT_NAME
	for _, def in InputBindings.gameplayActions(includeStudioOnly) do
		local action = Instance.new("InputAction")
		action.Name = def.name
		action.Type = Enum.InputActionType.Bool
		for _, keys in { def.keyboard, def.gamepad } do
			for _, name in keys do
				local code = keyCode(name)
				if code then
					local binding = Instance.new("InputBinding")
					binding.KeyCode = code
					binding.Parent = action
				else
					warn(string.format("[InputContexts] %s: unknown KeyCode %s", def.id, name))
				end
			end
		end
		action.Parent = context
	end
	context.Parent = player
	return context
end

return table.freeze(InputContexts)
