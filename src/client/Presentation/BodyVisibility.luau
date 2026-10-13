--!strict
-- Hides the shared gameplay body locally while a skin presents it (LocalTransparencyModifier, so
-- nothing replicates and hit/carry geometry is untouched). Event-driven: if something else (the
-- default camera's transparency controller) changes a modifier, it is put back once, instead of
-- rewriting every part every frame.

local BodyVisibility = {}

local hidden: { [Model]: { RBXScriptConnection } } = {}

local function targets(model: Model): { Instance }
	local out: { Instance } = {}
	for _, child in model:GetChildren() do
		if child:IsA("BasePart") and child.Name ~= "HumanoidRootPart" then
			table.insert(out, child)
			local face = child:FindFirstChildOfClass("Decal")
			if face then
				table.insert(out, face)
			end
		end
	end
	return out
end

function BodyVisibility.hide(model: Model)
	BodyVisibility.show(model)
	local connections: { RBXScriptConnection } = {}
	for _, target in targets(model) do
		local item = target :: any
		item.LocalTransparencyModifier = 1
		table.insert(
			connections,
			target:GetPropertyChangedSignal("LocalTransparencyModifier"):Connect(function()
				if item.LocalTransparencyModifier ~= 1 then
					item.LocalTransparencyModifier = 1
				end
			end)
		)
	end
	hidden[model] = connections
end

function BodyVisibility.show(model: Model)
	local connections = hidden[model]
	if not connections then
		return
	end
	hidden[model] = nil
	for _, connection in connections do
		connection:Disconnect()
	end
	if model.Parent then
		for _, target in targets(model) do
			(target :: any).LocalTransparencyModifier = 0
		end
	end
end

function BodyVisibility.count(): number
	local n = 0
	for _ in hidden do
		n += 1
	end
	return n
end

return BodyVisibility
