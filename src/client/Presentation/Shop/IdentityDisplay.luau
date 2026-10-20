--!strict
-- The Curiosity Shop's PHYSICAL merchandise for profile identity (titles, nameplates "tags",
-- banners "profile frames", badges / stamps / seals) and for whole bundles: cloned meshes of the
-- imported shop kit in a ViewportFrame, in the room's own candlelit style. The pure layout (which
-- mesh, how big, where, tinted by which palette key, which words on it) is UX/IdentityDisplayView;
-- the words themselves are painted on SurfaceGuis by a callback the screen provides
-- (UI/Ink/IdentityFace), so this module never reaches into the UI.
--
--   title / nameplate   a hanging tag from the rail (SHOP_TagRail + SHOP_TagRail_Tag*), scaled up
--   banner              the ticket as a paper placard pinned to the rod, a mock profile card on it
--   badge               the ticket as a collectible card with SHOP_WaxSeal pressed on its stub
--   premium             a second, darker layer behind, a wax seal pinned on, a warmer light
--   bundle              on SHOP_Stage: the skin's monster in the middle (the screen supplies the
--                       builder that dresses it), the banner behind on the rod, the title and the
--                       tag hung beside, the badge seal in front, and a paper place card per piece
--                       along the front lip with an OWNED stamp where owned. `setFocus` moves the
--                       camera to one piece (or back to the whole bundle).
--
-- No new asset: every visible piece is a clone of a ReplicatedStorage.ShopKit mesh (Presentation/
-- Shop/ShopTempKit.props; a piece the kit lacks is its marked TEMP greybox block). The viewport is
-- transparent, so the room shows behind it. Motion: one looping TweenService tween swings the
-- camera a few degrees either way of the picture (a slow sway: the tags seem to hang); a focus
-- change is one short tween. No per-frame callback. Reduced Motion: the picture holds still and a
-- focus change cuts. Everything is cancelled by `destroy`, and when the viewport leaves the tree.

local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local IdentityDisplayView = require(Shared:WaitForChild("UX"):WaitForChild("IdentityDisplayView"))
local ShopTempKit = require(script.Parent:WaitForChild("ShopTempKit"))

local IdentityDisplay = {}

export type Builder = (parent: Instance) -> Model?

-- The monster a bundle's skin dresses: the screen builds it (it already knows how the Shop and the
-- crate show a skin or an emote); `play` fires the emote clip once on the freshly built figure.
export type Figures = {
	skin: Builder?,
	emote: Builder?,
	emoteItem: string?, -- the bundle piece whose focus plays the emote
	play: ((model: Model) -> ())?,
}

export type Options = {
	parent: GuiObject,
	position: UDim2,
	size: UDim2,
	zIndex: number?,
	reduced: boolean,
	colour: (key: string) -> Color3, -- a Theme.palette key as a colour
	paint: (gui: SurfaceGui, face: IdentityDisplayView.Face) -> (),
	figures: Figures?,
	inset: number?, -- the fraction of the height a strip over the bottom covers (the bundle bar)
	aspect: number?, -- the viewport's width over height when it is not laid out yet
}

export type Display = {
	viewport: ViewportFrame,
	temp: boolean, -- a TEMP greybox block is on show (a kit piece is missing)
	setFocus: (pieceId: string?, animate: boolean) -> (),
	setReduced: (reduced: boolean) -> (),
	destroy: () -> (),
}

local warned: { [string]: boolean } = {}
local function warnOnce(key: string, message: string)
	if not warned[key] then
		warned[key] = true
		warn("[IdentityDisplay] " .. message)
	end
end

local FOCUS_SECONDS = 0.45
local COOL = { ambient = Color3.fromRGB(104, 106, 150), light = Color3.fromRGB(236, 224, 205) }
local WARM = { ambient = Color3.fromRGB(132, 108, 112), light = Color3.fromRGB(255, 214, 150) }

-- Viewer space (u right, v up, d away) to the world the viewport renders.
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
			-- The stage's candle flames are plain parts the code lights (as the shop scene does).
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

-- Tints a clone toward a palette colour: the kit atlas multiplies by its SurfaceAppearance colour;
-- a greybox block takes the colour itself.
local function tint(instance: BasePart, colour: Color3, strength: number)
	local appearance = instance:FindFirstChildOfClass("SurfaceAppearance")
	if appearance then
		appearance.Color = Color3.new(1, 1, 1):Lerp(colour, strength)
	else
		instance.Color = instance.Color:Lerp(colour, strength)
	end
end

local function cframeOf(p: IdentityDisplayView.Part): CFrame
	return CFrame.new(world(p.u, p.v, p.d)) * CFrame.Angles(math.rad(p.pitch), 0, -math.rad(p.roll))
end

local function build(layout: IdentityDisplayView.Layout, o: Options, props: ShopTempKit.Props)
	local model = Instance.new("Model")
	model.Name = "Merchandise"
	local figureAt: CFrame? = nil
	for _, p in layout.parts do
		if p.piece == "figure" then
			figureAt = CFrame.new(world(p.u, p.v, p.d))
			continue
		end
		if p.piece == "stage" then
			local stage = props.stage:Clone()
			dress(stage)
			stage.Parent = model
			stage:PivotTo(CFrame.new(0, 0, 0))
			stage:ScaleTo(stage:GetScale() * p.scale)
			continue
		end
		local template = props.pieces[p.source]
		if not template then
			warnOnce("piece:" .. p.source, "no " .. p.source .. " in the shop kit: skipped")
			continue
		end
		local mesh = template:Clone()
		mesh.Name = p.id
		mesh.Anchored = true
		mesh.CanCollide = false
		mesh.CanTouch = false
		mesh.CanQuery = false
		mesh.CastShadow = false
		mesh.Size = Vector3.new(p.w, p.h, p.t)
		mesh.CFrame = cframeOf(p)
		if p.tint then
			tint(mesh, o.colour(p.tint.key), p.tint.strength)
		end
		if p.face then
			local gui = Instance.new("SurfaceGui")
			gui.Name = "Face"
			gui.Face = Enum.NormalId.Front
			gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			gui.PixelsPerStud = IdentityDisplayView.CANVAS_PPS
			gui.LightInfluence = 0.25
			gui.ZOffset = 0
			gui.Parent = mesh
			o.paint(gui, p.face)
		end
		mesh.Parent = model
	end
	return model, figureAt
end

local function mount(
	layoutFor: (props: ShopTempKit.Props) -> IdentityDisplayView.Layout?,
	o: Options
): Display?
	local props = ShopTempKit.props()
	local layout = layoutFor(props)
	if not layout then
		ShopTempKit.destroyProps(props)
		return nil
	end
	local alive = true
	local reduced = o.reduced
	local palette = if layout.warm then WARM else COOL

	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "IdentityDisplay"
	viewport.BackgroundTransparency = 1
	viewport.BorderSizePixel = 0
	viewport.Position = o.position
	viewport.Size = o.size
	viewport.ZIndex = o.zIndex or 1
	viewport.Ambient = palette.ambient
	viewport.LightColor = palette.light
	viewport.LightDirection = Vector3.new(0.3, -0.6, 0.75)
	viewport.Active = false
	viewport.Parent = o.parent
	local worldModel = Instance.new("WorldModel")
	worldModel.Parent = viewport
	local camera = Instance.new("Camera")
	camera.Parent = viewport
	viewport.CurrentCamera = camera

	local model, figureAt = build(layout, o, props)
	model.Parent = worldModel

	-- The monster of a bundle's skin (kept in step with the focused piece).
	local figure: Model? = nil
	local figureKind: string? = nil
	local function setFigure(kind: "skin" | "emote")
		local at = figureAt
		local figures = o.figures
		if not at or not figures or figureKind == kind then
			return
		end
		local builder = if kind == "emote" then figures.emote else figures.skin
		if not builder then
			return
		end
		local built = builder(worldModel)
		if not built then
			return
		end
		if figure then
			figure:Destroy()
		end
		figure = built
		figureKind = kind
		built:PivotTo(at)
		if kind == "emote" and figures.play then
			figures.play(built)
		end
	end
	setFigure("skin")

	-- Camera ------------------------------------------------------------------------------------
	local focus: string? = nil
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
	local function eye(shot: IdentityDisplayView.Shot, yaw: number): CFrame
		local target = world(shot.u, shot.v, shot.d)
		local lift = math.rad(shot.elevation)
		local offset = Vector3.new(0, math.sin(lift), -math.cos(lift)) * shot.distance
		local turned = CFrame.Angles(0, math.rad(yaw), 0) * offset
		return CFrame.lookAt(target + turned, target)
	end
	local function frame(animate: boolean)
		cancel()
		local part = IdentityDisplayView.focusPart(layout, focus)
		local shot = IdentityDisplayView.shot(layout, part, aspect(), o.inset)
		camera.FieldOfView = shot.fov
		local swing = layout.sway
		local settle = eye(shot, if reduced then 0 else -swing)
		local function start()
			if not alive or reduced or swing <= 0 then
				return
			end
			camera.CFrame = settle
			local loop = TweenService:Create(
				camera,
				TweenInfo.new(
					IdentityDisplayView.SWAY_SECONDS,
					Enum.EasingStyle.Sine,
					Enum.EasingDirection.InOut,
					-1,
					true
				),
				{ CFrame = eye(shot, swing) }
			)
			sway = loop
			loop:Play()
		end
		if animate and not reduced then
			local glide = TweenService:Create(
				camera,
				TweenInfo.new(FOCUS_SECONDS, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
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
	frame(false)
	table.insert(
		connections,
		viewport:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			if alive then
				frame(false)
			end
		end)
	)

	local display: Display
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
		viewport:Destroy()
		ShopTempKit.destroyProps(props)
	end
	table.insert(
		connections,
		viewport.AncestryChanged:Connect(function()
			if alive and not viewport:IsDescendantOf(game) then
				destroy()
			end
		end)
	)

	display = {
		viewport = viewport,
		temp = props.temp,
		setFocus = function(pieceId: string?, animate: boolean)
			if not alive or pieceId == focus then
				return
			end
			focus = pieceId
			local figures = o.figures
			-- The emote's piece plays the emote on the monster; any other piece shows its skin.
			if figures and pieceId ~= nil and pieceId == figures.emoteItem then
				setFigure("emote")
			elseif figures then
				setFigure("skin")
			end
			frame(animate)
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

-- The display of one identity item; nil when its kind has none (the screen keeps its plate).
function IdentityDisplay.single(
	piece: IdentityDisplayView.Piece,
	sample: string,
	o: Options
): Display?
	return mount(function()
		return IdentityDisplayView.single(piece, sample)
	end, o)
end

-- The hero arrangement of a bundle on the stage.
function IdentityDisplay.bundle(
	pieces: { IdentityDisplayView.Piece },
	sample: string,
	o: Options
): Display?
	return mount(function(props: ShopTempKit.Props)
		-- The stage is measured from the kit (or its greybox) so the arrangement fits its dais.
		local stage: IdentityDisplayView.Stage =
			{ w = props.stageSize.X, ground = props.stageGround }
		return IdentityDisplayView.bundle(pieces, sample, stage)
	end, o)
end

return IdentityDisplay
