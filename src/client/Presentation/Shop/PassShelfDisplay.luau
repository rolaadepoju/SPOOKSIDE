--!strict
-- The Patron shelf's PHYSICAL display: the chosen Game Pass staged as objects on the Patron plinth,
-- in a transparent ViewportFrame over the room (the same pattern as Presentation/Shop/
-- IdentityDisplay). Night Patron stands as a crooked engraved key beside a candle-lit patron
-- plaque; Wardrobe+ as a keyring beside a coat-check ticket rack; Emote Wheel+ as a wind-up music
-- box with its wheel; Showcase+ as a display cabinet beside a scrapbook (UX/ShopMerchView.passProps).
-- Every piece is a clone of the imported Blender mesh, else its marked TEMP greybox block
-- (Presentation/Shop/ShopTempKit.merchPiece), so the shelf reads before the art is uploaded.
--
-- Motion: one slow looping camera sway (the props seem to breathe in the candlelight) and one short
-- glide when the pass changes; both are TweenService tweens cancelled by `destroy`, no per-frame
-- callback. Reduced Motion: the picture holds still and a pass change cuts.

local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ShopMerchView = require(Shared:WaitForChild("UX"):WaitForChild("ShopMerchView"))
local ShopTempKit = require(script.Parent:WaitForChild("ShopTempKit"))

local PassShelfDisplay = {}

export type Options = {
	parent: GuiObject,
	position: UDim2,
	size: UDim2,
	zIndex: number?,
	reduced: boolean,
	aspect: number?, -- width over height before the viewport is laid out
}

export type Display = {
	viewport: ViewportFrame,
	temp: boolean, -- a TEMP greybox block is on show
	setPass: (passId: string, animate: boolean) -> (),
	setRect: (position: UDim2, size: UDim2) -> (),
	setReduced: (reduced: boolean) -> (),
	destroy: () -> (),
}

local GLIDE_SECONDS = 0.4
local SWAY_SECONDS = 5.5
local SWAY_DEGREES = 5
local ELEVATION = 7 -- degrees the camera looks down from

-- Viewer space (u right, v up, d away) to the world the viewport renders (the camera looks +Z).
local function world(u: number, v: number, d: number): Vector3
	return Vector3.new(-u, v, d)
end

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

function PassShelfDisplay.mount(o: Options): Display?
	local alive = true
	local reduced = o.reduced
	local temp = false
	local passId: string? = nil

	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "PassShelfDisplay"
	viewport.BackgroundTransparency = 1
	viewport.BorderSizePixel = 0
	viewport.Position = o.position
	viewport.Size = o.size
	viewport.ZIndex = o.zIndex or 1
	viewport.Ambient = Color3.fromRGB(132, 108, 112)
	viewport.LightColor = Color3.fromRGB(255, 214, 150)
	viewport.LightDirection = Vector3.new(0.3, -0.6, 0.75)
	viewport.Active = false
	viewport.Parent = o.parent
	local worldModel = Instance.new("WorldModel")
	worldModel.Parent = viewport
	local camera = Instance.new("Camera")
	camera.Parent = viewport
	viewport.CurrentCamera = camera

	-- The plinth template (cloned once per stage) and the staged props.
	local plinthTemplate, plinthTemp = ShopTempKit.merchPiece(ShopMerchView.PLINTH)
	if not plinthTemplate then
		viewport:Destroy()
		return nil
	end
	dress(plinthTemplate)
	temp = plinthTemp
	local stage: Model? = nil
	local sway: Tween? = nil
	local move: Tween? = nil
	local connections: { RBXScriptConnection } = {}

	local function aspect(): number
		local size = viewport.AbsoluteSize
		if size.X > 4 and size.Y > 4 then
			return size.X / size.Y
		end
		return o.aspect or 1.6
	end

	local function cancel()
		if sway then
			sway:Cancel()
			sway = nil
		end
		if move then
			move:Cancel()
			move = nil
		end
	end

	-- The camera on its circle around the point looked at: `yaw` degrees off straight on.
	local function eye(shot: ShopMerchView.PassShot, yaw: number): CFrame
		local target = world(shot.u, shot.v, shot.d)
		local lift = math.rad(ELEVATION)
		local offset = Vector3.new(0, math.sin(lift), -math.cos(lift)) * shot.distance
		return CFrame.lookAt(target + CFrame.Angles(0, math.rad(yaw), 0) * offset, target)
	end

	local function frame(animate: boolean)
		cancel()
		local id = passId
		if not id then
			return
		end
		local shot = ShopMerchView.passShot(id, aspect())
		camera.FieldOfView = shot.fov
		local settle = eye(shot, if reduced then 0 else -SWAY_DEGREES)
		local function start()
			if not alive or reduced then
				return
			end
			camera.CFrame = settle
			local loop = TweenService:Create(
				camera,
				TweenInfo.new(
					SWAY_SECONDS,
					Enum.EasingStyle.Sine,
					Enum.EasingDirection.InOut,
					-1,
					true
				),
				{ CFrame = eye(shot, SWAY_DEGREES) }
			)
			sway = loop
			loop:Play()
		end
		if animate and not reduced then
			local glide = TweenService:Create(
				camera,
				TweenInfo.new(GLIDE_SECONDS, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
				{ CFrame = settle }
			)
			move = glide
			glide.Completed:Once(function(state: Enum.PlaybackState)
				if state == Enum.PlaybackState.Completed and alive then
					move = nil
					start()
				end
			end)
			glide:Play()
		else
			camera.CFrame = settle
			start()
		end
	end

	-- Builds the stage for a pass: the plinth with its props standing on top.
	local function build(id: string)
		if stage then
			stage:Destroy()
			stage = nil
		end
		local model = Instance.new("Model")
		model.Name = "PassStage_" .. id
		local base = plinthTemplate:Clone()
		base.Name = "Plinth"
		-- The plinth's top is v = 0, so its base sits PLINTH_TOP below.
		base:PivotTo(CFrame.new(world(0, -ShopMerchView.PLINTH_TOP, 0)))
		base.Parent = model
		for _, prop in ShopMerchView.passProps(id) do
			local template, isTemp = ShopTempKit.merchPiece(prop.piece)
			if not template then
				continue
			end
			temp = temp or isTemp
			dress(template)
			template:ScaleTo(template:GetScale() * prop.scale)
			template:PivotTo(
				CFrame.new(world(prop.u, 0, prop.d)) * CFrame.Angles(0, math.rad(-prop.yaw), 0)
			)
			template.Parent = model
		end
		model.Parent = worldModel
		stage = model
	end

	table.insert(
		connections,
		viewport:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			if alive then
				frame(false)
			end
		end)
	)

	local function destroy()
		if not alive then
			return
		end
		alive = false
		cancel()
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		if stage then
			stage:Destroy()
			stage = nil
		end
		plinthTemplate:Destroy()
		viewport:Destroy()
	end
	table.insert(
		connections,
		viewport.AncestryChanged:Connect(function()
			if alive and not viewport:IsDescendantOf(game) then
				destroy()
			end
		end)
	)

	local display: Display
	display = {
		viewport = viewport,
		temp = temp,
		setPass = function(id: string, animate: boolean)
			if not alive or id == passId then
				return
			end
			local first = passId == nil
			passId = id
			build(id)
			display.temp = temp
			frame(animate and not first)
		end,
		setRect = function(position: UDim2, size: UDim2)
			viewport.Position = position
			viewport.Size = size
		end,
		setReduced = function(value: boolean)
			if not alive or value == reduced then
				return
			end
			reduced = value
			frame(false)
		end,
		destroy = destroy,
	}
	return display
end

return PassShelfDisplay
