--!strict
-- Hero prop templates from a ServerStorage kit folder: ServerStorage.YardKit (THE YARD) and
-- ServerStorage.FirstKnockKit (The First Knock), Blender meshes imported under RolaWorks
-- (assets/yard/doors.json, assets/yard/props.json, assets/firstknock/props.json). A builder asks
-- for a model by name with the parts and attachments its code reads; a template missing any of
-- them is refused with one warning and the builder keeps its TEMP stand-in, which carries the same
-- names, so nothing breaks before the art is imported.

local ServerStorage = game:GetService("ServerStorage")

local PropKit = {}

export type Kit = {
	name: string,
	present: boolean,
	-- A visual-only copy of `asset`, or nil (missing or refused: build the TEMP stand-in).
	clone: (asset: string, parts: { string }, attachments: { string }) -> Model?,
}

function PropKit.new(folderName: string, logTag: string): Kit
	local folder = ServerStorage:FindFirstChild(folderName)
	local refused: { [string]: boolean } = {}

	local function refuse(asset: string, what: string): nil
		if not refused[asset] then
			refused[asset] = true
			warn(
				string.format(
					"[%s] %s.%s has no %s: using the TEMP stand-in",
					logTag,
					folderName,
					asset,
					what
				)
			)
		end
		return nil
	end

	local function clone(asset: string, parts: { string }, attachments: { string }): Model?
		local template = folder and folder:FindFirstChild(asset)
		if not template then
			return nil
		end
		if not template:IsA("Model") then
			return refuse(asset, "Model (it is a " .. template.ClassName .. ")")
		end
		if refused[asset] then
			return nil
		end
		for _, name in parts do
			local child = template:FindFirstChild(name)
			if not (child and child:IsA("BasePart")) then
				return refuse(asset, name .. " part")
			end
		end
		for _, name in attachments do
			local found = template:FindFirstChild(name, true)
			if not (found and found:IsA("Attachment")) then
				return refuse(asset, name .. " attachment")
			end
		end
		local copy = template:Clone()
		for _, descendant in copy:GetDescendants() do
			if descendant:IsA("BasePart") then
				descendant.Anchored = true
				descendant.CanCollide = false
				descendant.CanQuery = false
				descendant.CanTouch = false
			end
		end
		copy:SetAttribute("KitAsset", asset)
		return copy
	end

	return { name = folderName, present = folder ~= nil, clone = clone }
end

-- An emissive part (the knock door's eye slit, a candle's flame cup) carries no texture: the code
-- colours it, and the presenters switch it between dark and Neon.
function PropKit.glow(part: BasePart, color: Color3, lit: boolean)
	for _, child in part:GetChildren() do
		if child:IsA("SurfaceAppearance") then
			child:Destroy()
		end
	end
	if part:IsA("MeshPart") then
		part.TextureID = ""
	end
	part.Color = color
	part.Material = if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.CastShadow = false
end

-- Instances with a `TempArt` attribute and no TEMP ancestor below `root`: one per TEMP piece.
function PropKit.countTemp(root: Instance): number
	local count = 0
	for _, descendant in root:GetDescendants() do
		if descendant:GetAttribute("TempArt") ~= nil then
			local parent = descendant.Parent
			local nested = false
			while parent and parent ~= root do
				if parent:GetAttribute("TempArt") ~= nil then
					nested = true
					break
				end
				parent = parent.Parent
			end
			if not nested then
				count += 1
			end
		end
	end
	return count
end

return table.freeze(PropKit)
