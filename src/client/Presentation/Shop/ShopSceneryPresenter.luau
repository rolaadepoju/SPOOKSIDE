--!strict
-- The Curiosity Shop's room SCENERY: the modular dressing (skin mannequins, wardrobe rack, hanging
-- title boards, profile frame wall, banner rack, badge board, coin register, crate corner, ticket
-- roll, candle stands, signs, the Battle Pass board, the emote stage, shelving, parcel stacks)
-- placed by DATA (UX/ShopMerchView.SCENERY) into the scene's WorldModel. One mesh, many instances:
-- every piece is built once as a template (Presentation/Shop/ShopTempKit.merchPiece: the imported
-- Blender mesh, else ONE marked TEMP greybox block) and cloned per placement. Static: no tween, no
-- per-frame work. The candle flames are plain parts, lit like the rest of the scene.
--
-- In the TEMP greybox room (a different, smaller frame) the same placements are carried over by
-- ShopMerchView.tempPlacement.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ShopMerchView = require(Shared:WaitForChild("UX"):WaitForChild("ShopMerchView"))
local ShopTempKit = require(script.Parent:WaitForChild("ShopTempKit"))

local ShopSceneryPresenter = {}

export type Scenery = {
	model: Model,
	temp: boolean, -- some piece is a TEMP greybox block
	count: number, -- instances placed
	destroy: () -> (),
}

local function dress(root: Instance)
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.CastShadow = false
			if
				d:IsA("MeshPart")
				and string.find(d.Name, "Flame", 1, true)
				and not d:FindFirstChildOfClass("SurfaceAppearance")
			then
				d.Material = Enum.Material.Neon
				d.Color = ShopTempKit.COLORS.candle
			end
		elseif d:IsA("LuaSourceContainer") then
			d:Destroy()
		end
	end
end

-- Places the scenery under `parent`. `inTempRoom`: the TEMP greybox room is on show.
function ShopSceneryPresenter.build(parent: Instance, inTempRoom: boolean): Scenery
	local model = Instance.new("Model")
	model.Name = "ShopScenery"
	local templates: { [string]: Model } = {}
	local temp = false
	for _, name in ShopMerchView.sceneryPieces() do
		local template, isTemp = ShopTempKit.merchPiece(name)
		if template then
			dress(template)
			templates[name] = template
			temp = temp or isTemp
		end
	end
	local count = 0
	for _, placement in ShopMerchView.SCENERY do
		local template = templates[placement.piece]
		if not template then
			continue
		end
		local at = placement.position
		local yaw = placement.yaw
		local scale = placement.scale
		if inTempRoom then
			local carried = ShopMerchView.tempPlacement(placement)
			at, yaw, scale = carried.position, carried.yaw, carried.scale
		end
		local clone = template:Clone()
		clone:ScaleTo(clone:GetScale() * scale)
		clone:PivotTo(CFrame.new(at[1], at[2], at[3]) * CFrame.Angles(0, math.rad(yaw), 0))
		clone.Name = placement.piece
		clone:SetAttribute("SceneryGroup", placement.group)
		clone.Parent = model
		count += 1
	end
	for _, template in templates do
		template:Destroy()
	end
	model.Parent = parent
	return {
		model = model,
		temp = temp,
		count = count,
		destroy = function()
			model:Destroy()
		end,
	}
end

return ShopSceneryPresenter
