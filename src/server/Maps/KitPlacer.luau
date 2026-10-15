--!strict
-- Places the imported Crooked Suburb kit (ServerStorage.MapKit pass 1, MapKit2 pass 2: RolaWorks
-- Blender meshes) as visual-only art (Maps/MapVisuals): pivot at the base centre, the occluder rule,
-- no moon shadow for flat scatter, the per-instance and per-asset SurfaceAppearance tints, fences
-- and hedges tiled along a box. One implementation for every builder: the Crooked Suburb map
-- (Maps/MapLoader) and The First Knock (Tutorial/FirstKnockWorld).

local ServerStorage = game:GetService("ServerStorage")

local MapVisuals = require(script.Parent.MapVisuals)

local KitPlacer = {}

-- Kit pieces big enough to stand between the camera and a player (see MapVisuals).
KitPlacer.OCCLUDERS = table.freeze({
	CS_House_A = true,
	CS_House_B = true,
	CS_Crypt = true,
	CS_Tree_Spiral = true,
	CS_BellTower2 = true,
	CS_WoodsGate2 = true,
	CS_Terrace = true,
	CS_HayMound = true,
	CS_Tree_Pine = true,
	CS_Tree_Broad = true,
	CS_Tree_Dead = true,
	CS_Tree_Snag = true,
} :: { [string]: boolean })
-- Segment length (studs) of kit pieces that tile along a box's long axis.
KitPlacer.TILES = table.freeze({
	CS_Fence_Iron = 8,
	CS_Fence_Iron2 = 8,
	CS_Fence_Picket = 8,
	CS_Hedge_Curl = 11.65,
} :: { [string]: number })
-- Flat or small pieces that never need to cast a moon shadow (the shadow pass is the expensive
-- one with ShadowMap; ground, paths and scatter only receive shadows).
local NO_SHADOW: { [string]: boolean } = {
	CS_PlazaPaving = true,
	CS_RingPaving = true,
	CS_Path_Cobble = true,
	CS_Path_Flag = true,
	CS_Path_Dirt = true,
	CS_Ground_A = true,
	CS_Ground_B = true,
	CS_GrassClump = true,
	CS_LeafPile = true,
	CS_Roots = true,
	CS_StonePatch = true,
	CS_Mushrooms = true,
	CS_Puddle = true,
	CS_Undergrowth = true,
	CS_Rocks = true,
	CS_PumpkinRow = true,
	CS_Pumpkin_Cluster = true,
	CS_GraveMound = true,
	CS_WoodsBackdrop = true,
}
-- Sockets in kit-local studs (Blender sockets in Roblox axes: x = -x, y = z, z = y).
KitPlacer.LAMP_LIGHT = Vector3.new(-0.95, 7.15, 0)
KitPlacer.SIGN_HINGE = Vector3.new(-1.5, 4.2, 0)
-- Subtle per-instance SurfaceAppearance tints (within the palette) so a repeated mesh never
-- reads identically: neutral, cool moonlit, warm candlelit, mossy.
local TINTS = {
	Color3.new(1, 1, 1),
	Color3.new(0.92, 0.95, 1),
	Color3.new(1, 0.94, 0.9),
	Color3.new(0.94, 1, 0.95),
	Color3.new(0.96, 0.92, 0.98),
}

-- Per-asset SurfaceAppearance multipliers from the Studio review: the ground stays a dark moonlit
-- green (not a lit lawn), and harvest pieces stay muted so no decor pumpkin competes with the
-- objective's glowing orange (art-bible §5).
local ASSET_TINT: { [string]: Color3 } = {
	CS_Ground_A = Color3.new(0.5, 0.55, 0.6),
	CS_Ground_B = Color3.new(0.5, 0.55, 0.6),
	CS_HayMound = Color3.new(0.72, 0.68, 0.62),
	CS_HayBales = Color3.new(0.72, 0.68, 0.62),
	CS_PumpkinRow = Color3.new(0.74, 0.66, 0.7),
	CS_PumpkinCart = Color3.new(0.78, 0.72, 0.74),
}

local function hash(text: string): number
	local h = 7
	for i = 1, #text do
		h = (h * 31 + string.byte(text, i)) % 1000003
	end
	return h
end
KitPlacer.hash = hash

-- `occluder` overrides the per-asset occluder rule (a builder whose camera can reach a piece's
-- back, like The First Knock's narrow passages, makes it an occluder so the camera pulls in front).
export type PlaceOptions = {
	scale: number?,
	stretch: { number }?,
	tint: boolean?,
	occluder: boolean?,
}

export type Placer = {
	template: (asset: string) -> Model,
	place: (
		asset: string,
		cframe: CFrame,
		name: string,
		parent: Instance,
		opts: PlaceOptions?
	) -> Model,
	placeTiled: (asset: string, base: CFrame, size: Vector3, id: string, parent: Instance) -> (),
}

-- The kits this place carries (MapKit and MapKit2), or nil when either is missing.
function KitPlacer.kits(): { Instance }?
	local kit1 = ServerStorage:FindFirstChild("MapKit")
	local kit2 = ServerStorage:FindFirstChild("MapKit2")
	if not (kit1 and kit2) then
		return nil
	end
	return { kit1, kit2 }
end

function KitPlacer.new(kits: { Instance }): Placer
	local function template(asset: string): Model
		for _, kit in kits do
			local found = kit:FindFirstChild(asset)
			if found and found:IsA("Model") then
				return found
			end
		end
		error("kit asset missing from MapKit/MapKit2: " .. asset)
	end

	-- A kit model with its pivot (base centre) at `cframe`, visual only.
	local function place(
		asset: string,
		cframe: CFrame,
		name: string,
		parent: Instance,
		opts: PlaceOptions?
	): Model
		local model = template(asset):Clone()
		model.Name = name
		local scale = opts and opts.scale
		if scale and scale ~= 1 then
			model:ScaleTo(scale)
		end
		local stretch = opts and opts.stretch
		if stretch then
			for _, mesh in model:GetDescendants() do
				if mesh:IsA("MeshPart") then
					local pivot = mesh:GetPivot()
					local offset = mesh.PivotOffset
					mesh.Size =
						Vector3.new(mesh.Size.X * stretch[1], mesh.Size.Y, mesh.Size.Z * stretch[2])
					mesh.PivotOffset = CFrame.new(
						offset.Position.X * stretch[1],
						offset.Position.Y,
						offset.Position.Z * stretch[2]
					)
					mesh:PivotTo(pivot)
				end
			end
		end
		model:PivotTo(cframe)
		local occluder = opts and opts.occluder
		MapVisuals.prepare(
			model,
			if occluder ~= nil then occluder else KitPlacer.OCCLUDERS[asset] == true
		)
		if NO_SHADOW[asset] then
			for _, mesh in model:GetDescendants() do
				if mesh:IsA("BasePart") then
					mesh.CastShadow = false
				end
			end
		end
		local fixed = ASSET_TINT[asset]
		if fixed or (opts and opts.tint) then
			local tint = fixed or TINTS[hash(name) % #TINTS + 1]
			for _, sa in model:GetDescendants() do
				if sa:IsA("SurfaceAppearance") then
					sa.Color = tint
				end
			end
		end
		model:SetAttribute("KitAsset", asset)
		model.Parent = parent
		return model
	end

	-- Fences and hedges: whole segments along the box's long axis, stretched by at most a few
	-- percent to fill it exactly.
	local function placeTiled(
		asset: string,
		base: CFrame,
		size: Vector3,
		id: string,
		parent: Instance
	)
		local alongX = size.X >= size.Z
		local length = if alongX then size.X else size.Z
		local count = math.max(1, math.floor(length / KitPlacer.TILES[asset] + 0.5))
		local step = length / count
		local turn = if alongX then CFrame.identity else CFrame.Angles(0, math.rad(90), 0)
		for i = 1, count do
			local offset = (i - 0.5) * step - length / 2
			local at = base
				* (if alongX then CFrame.new(offset, 0, 0) else CFrame.new(0, 0, offset))
				* turn
			local model = place(asset, at, string.format("%s_%s_%d", asset, id, i), parent)
			local mesh = model:FindFirstChildWhichIsA("MeshPart", true)
			if mesh then
				local stretch = step / mesh.Size.X
				local pivot = mesh:GetPivot()
				mesh.Size = Vector3.new(mesh.Size.X * stretch, mesh.Size.Y, mesh.Size.Z)
				mesh:PivotTo(pivot)
			end
		end
	end

	return { template = template, place = place, placeTiled = placeTiled }
end

return table.freeze(KitPlacer)
