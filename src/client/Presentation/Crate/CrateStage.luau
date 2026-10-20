--!strict
-- The 3D room of a crate reveal, in a ViewportFrame (Presentation/Crate/CrateReveal runs it from
-- UX/CrateRevealView's beats and owns every word and button).
--
--   Layers     BACKGROUND: the night wall and the moon window. MIDGROUND: the trunk (the Blender kit
--              when ReplicatedStorage.CrateKit has it, else the TEMP greybox) on a rug, candles
--              beside it, the light that leaks from its seam and then swells inside it. FOREGROUND:
--              dark posts near the lens that slide across the frame as the camera moves.
--   Movers     independent physical pieces, each on its own tween: the camera, the two halves of
--              the wax seal, the latch (the padlock, a turn-button, a bolt, a sealed band, a hook),
--              the lid (hinge swing), the seam light, the inner glow, the item, the candle flames and
--              the dust in the beam.
--   Crates     UX/CrateTypes says which crate stands on the stage (`crateType`) and owns its curves:
--              how its lid swings (`lidAngle`), how its latch lets go (`latchPose`, a rattle in the
--              seal beat when it has no seal) and how the item comes out (`itemPose` by the item's
--              kind). The stage drives each mover linearly and applies those poses.
--   Light      a ViewportFrame renders one directional light and an ambient colour and no Light
--              instances, so the lighting buildup is those two values (dark ambient, then warmer
--              as the glow swells) plus the Neon plates.
--   Art        every piece answers to the crate's `parts` and pivots on its swing point, so
--              the kit and the greybox animate through the same `PivotTo`. All code-built geometry
--              comes from Presentation/Crate/CrateTempKit (TEMP, marked); this module builds none.
--   Motion     tween-driven only (NumberValue + Changed for the swings), never a per-frame callback.
--              Reduced Motion: `final()` puts everything in its end state at once, nothing drifts,
--              no flame flicker. Reduced Flash: no flicker either. Everything stops and is destroyed
--              with `destroy`.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CrateTypes = require(Shared:WaitForChild("UX"):WaitForChild("CrateTypes"))
local CrateItemPreview = require(script.Parent:WaitForChild("CrateItemPreview"))
local CrateTempKit = require(script.Parent:WaitForChild("CrateTempKit"))

local CrateStage = {}

export type Options = {
	parent: GuiObject,
	reduced: boolean, -- Reduced Motion: no travel
	flash: boolean, -- flashes allowed (not Reduced Flash)
	cameraMotion: boolean, -- the camera may travel (not Reduced Motion / reduced camera motion)
	compact: boolean, -- the phone camera set
	zIndex: number?,
	crateType: string?, -- UX/CrateTypes id (nil: the wardrobe trunk)
	itemKind: string?, -- the item's catalog kind (its reveal archetype)
	-- The item has its own treatment on top of the stage (an identity showcase): the stage keeps its
	-- card (the archetype still plays) fully transparent, so nothing generic shows under it.
	itemHidden: boolean?,
	-- The caller's own preview of the item (a Model it built in `parent`'s WorldModel-free space): the
	-- stage clones nothing, it parents the returned model into the room and pivots it.
	itemPreview: ((parent: Instance) -> Model?)?,
}

export type Stage = {
	viewport: ViewportFrame,
	temp: boolean,
	crateType: string, -- the crate really on the stage (the wardrobe trunk when it stood in)
	title: string, -- that crate's header
	approach: (seconds: number) -> (),
	crackSeal: (seconds: number) -> (),
	releaseLatch: (seconds: number) -> (),
	heaveLid: (seconds: number) -> (),
	stageCut: (seconds: number) -> (),
	swellGlow: (seconds: number) -> (),
	riseItem: (seconds: number) -> (),
	setCompact: (compact: boolean) -> (),
	final: () -> (),
	destroy: () -> (),
}

local warned: { [string]: boolean } = {}
local function warnOnce(key: string, message: string)
	if not warned[key] then
		warned[key] = true
		warn("[CrateStage] " .. message)
	end
end

local function vec(t: { number }): Vector3
	return Vector3.new(t[1], t[2], t[3])
end

-- Sets Transparency on a piece (a MeshPart, or every part of a greybox Model).
local function setTransparency(piece: Instance, value: number)
	if piece:IsA("BasePart") then
		piece.Transparency = value
	end
	for _, d in piece:GetDescendants() do
		if d:IsA("BasePart") then
			d.Transparency = value
		end
	end
end

-- The item's fade: `value` 1 hides, 0 shows; a part keeps its authored transparency (a figure's
-- hidden RootPart stays hidden: CrateItemPreview.BASE_ATTRIBUTE).
local function fadeItem(model: Model, value: number)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local base = d:GetAttribute(CrateItemPreview.BASE_ATTRIBUTE)
			local floor = if typeof(base) == "number" then base else 0
			d.Transparency = floor + (1 - floor) * value
		end
	end
end

local function quiet(root: Instance)
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			-- An animated figure keeps its welded parts free under the anchored root.
			d.Anchored = d:GetAttribute(CrateItemPreview.ANIMATED_ATTRIBUTE) ~= true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.CastShadow = false
		end
	end
end

local DARK_AMBIENT = Color3.fromRGB(22, 18, 34)
local LIT_AMBIENT = Color3.fromRGB(96, 78, 92)
local DARK_LIGHT = Color3.fromRGB(70, 60, 92)
local LIT_LIGHT = Color3.fromRGB(255, 232, 200)
local CUT_DIP = 0.2 -- how far the stage cut dims the lit room (a fraction of the buildup)

local function build(o: Options, made: { viewport: ViewportFrame? }): Stage
	local alive = true
	local reduced = o.reduced
	local tweens: { Tween } = {}
	local loops: { Tween } = {}
	local values: { NumberValue } = {}

	-- One generic driver: a NumberValue tweened 0 -> 1, `step(alpha)` on every change.
	local function drive(
		seconds: number,
		style: Enum.EasingStyle?,
		direction: Enum.EasingDirection?,
		step: (alpha: number) -> (),
		done: (() -> ())?
	)
		if not alive then
			return
		end
		if reduced or seconds <= 0 then
			step(1)
			if done then
				done()
			end
			return
		end
		local value = Instance.new("NumberValue")
		table.insert(values, value)
		value.Changed:Connect(function(alpha: number)
			if alive then
				step(alpha)
			end
		end)
		local tween = TweenService:Create(
			value,
			TweenInfo.new(
				seconds,
				style or Enum.EasingStyle.Quad,
				direction or Enum.EasingDirection.Out
			),
			{ Value = 1 }
		)
		table.insert(tweens, tween)
		tween.Completed:Once(function()
			local at = table.find(tweens, tween)
			if at then
				table.remove(tweens, at)
			end
			if alive then
				step(1)
				if done then
					done()
				end
			end
		end)
		tween:Play()
	end

	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "CrateStage"
	viewport.BackgroundColor3 = Color3.fromRGB(14, 16, 24)
	viewport.BackgroundTransparency = 0
	viewport.Size = UDim2.fromScale(1, 1)
	viewport.ZIndex = o.zIndex or 2
	viewport.Ambient = DARK_AMBIENT
	viewport.LightColor = DARK_LIGHT
	viewport.LightDirection = Vector3.new(0.35, -0.5, 0.85) -- from the camera's side, low
	made.viewport = viewport
	viewport.Parent = o.parent
	local world = Instance.new("WorldModel")
	world.Parent = viewport
	local camera = Instance.new("Camera")
	camera.Parent = viewport
	viewport.CurrentCamera = camera

	-- The kit (authored or TEMP) and the TEMP room -----------------------------------------------
	local kit = CrateTempKit.load(o.crateType)
	local crate = kit.crate
	local room = CrateTempKit.room(world)
	kit.trunk.Parent = world
	quiet(kit.trunk)
	local anchors = kit.anchors
	local parts = crate.parts
	local archetype = CrateTypes.archetypeFor(crate, o.itemKind)

	local function piece(key: string): Instance?
		local name = parts[key]
		return if name then kit.trunk:FindFirstChild(name) else nil
	end
	local function base(key: string): CFrame
		local found = piece(key)
		if found and (found:IsA("Model") or found:IsA("BasePart")) then
			return (found :: any):GetPivot()
		end
		return CFrame.new()
	end
	local function pivot(key: string, cframe: CFrame)
		local found = piece(key)
		if found and (found:IsA("Model") or found:IsA("BasePart")) then
			(found :: any):PivotTo(cframe)
		end
	end

	local lidBase, latchBase = base("lid"), base("latch")
	local sealLBase, sealRBase = base("sealL"), base("sealR")
	local glowPiece, seamPiece = piece("glow"), piece("seamGlow")
	local flames = piece("flames")
	if glowPiece then
		setTransparency(glowPiece, 1)
	end
	if seamPiece then
		setTransparency(seamPiece, 1)
	end

	-- The item: the caller's preview, else the TEMP card. Hidden until it rises.
	local item: Model? = nil
	if o.itemPreview then
		local ok, preview = pcall(o.itemPreview, world)
		if ok and preview then
			item = preview
		else
			warnOnce("preview", "the item preview failed; the TEMP card stands in")
		end
	end
	if item == nil then
		item = CrateTempKit.itemCard(world)
	end
	local card = item :: Model
	quiet(card)
	local itemStart = anchors.GlowCentre + Vector3.new(0, -0.3, -0.1)
	local itemEnd = anchors.ItemAnchor

	local dust = CrateTempKit.dust(world, 10)

	-- Camera: three poses blended by one number each ---------------------------------------------
	local poseSet = CrateTypes.poses(crate, o.compact)
	local currentPose = "approach"
	local function poseValues(key: string): (Vector3, Vector3, number)
		local p = poseSet[key]
		return vec(p.pos), vec(p.look), p.fov
	end
	local function setPose(key: string)
		currentPose = key
		local pos, look, fov = poseValues(key)
		camera.CFrame = CFrame.lookAt(pos, look)
		camera.FieldOfView = fov
	end
	local function moveCamera(key: string, seconds: number)
		if reduced or not o.cameraMotion then
			setPose(key)
			return
		end
		local fromPos, fromLook, fromFov = poseValues(currentPose)
		local toPos, toLook, toFov = poseValues(key)
		currentPose = key
		drive(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut, function(alpha: number)
			camera.CFrame = CFrame.lookAt(fromPos:Lerp(toPos, alpha), fromLook:Lerp(toLook, alpha))
			camera.FieldOfView = fromFov + (toFov - fromFov) * alpha
		end, nil)
	end
	setPose("approach")

	-- Piece movers -------------------------------------------------------------------------------

	-- The lid turns about its hinge (+X opens it, per the kit contract) on the crate's own curve
	-- (the trunk's heave and knock, the curio's lift, the monster's snap, ...).
	local function setLid(alpha: number)
		pivot("lid", lidBase * CFrame.Angles(math.rad(CrateTypes.lidAngle(crate, alpha)), 0, 0))
	end

	-- A CrateTypes pose on a piece: the offset in the room, then the piece's own turn.
	local function applyPose(key: string, from: CFrame, p: CrateTypes.Pose)
		local r = p.rotation
		pivot(
			key,
			CFrame.new(p.offset[1], p.offset[2], p.offset[3])
				* from
				* CFrame.Angles(math.rad(r[1]), math.rad(r[2]), math.rad(r[3]))
		)
	end

	-- The latch lets go its own way (the padlock drops, the turn-button turns, the bolt draws, the
	-- band peels and falls, the hook swings down).
	local function setLatch(alpha: number)
		applyPose("latch", latchBase, CrateTypes.latchPose(crate, alpha))
	end
	local function setRattle(alpha: number)
		applyPose("latch", latchBase, CrateTypes.rattlePose(crate, alpha))
	end

	-- The seal halves part along +-X and fall; the lock drops from its staple and tumbles.
	local function setSeal(alpha: number)
		local part = math.clamp(alpha / 0.45, 0, 1) -- the crack: they part first
		local fall = math.clamp((alpha - 0.3) / 0.7, 0, 1)
		fall = fall * fall
		local floorY = anchors.SealCentre.Y - 2.45
		local drop = (anchors.SealCentre.Y - floorY) * fall
		pivot(
			"sealL",
			CFrame.new(-1.35 * part - 0.2 * fall, -drop, -1.1 * fall)
				* sealLBase
				* CFrame.Angles(math.rad(-72 * fall), 0, math.rad(20 * fall))
		)
		pivot(
			"sealR",
			CFrame.new(1.35 * part + 0.3 * fall, -drop, -1.45 * fall)
				* sealRBase
				* CFrame.Angles(math.rad(-76 * fall), 0, math.rad(-26 * fall))
		)
	end

	-- The item comes out on its archetype (UX/CrateTypes.itemPose): a figure turns on the spot,
	-- paper unfolds upright as it grows, a token flips, an effect spirals, the monster trunk's leap
	-- overshoots and settles. Only an unfurling item is scaled (and back to 1 at the end).
	local scaled = 1
	local function setItem(alpha: number)
		local p = CrateTypes.itemPose(archetype, alpha)
		local at = itemStart:Lerp(itemEnd, p.lift) + Vector3.new(p.orbit[1], p.orbit[2], p.orbit[3])
		card:PivotTo(
			CFrame.new(at)
				* CFrame.Angles(0, math.rad(p.yaw), 0)
				* CFrame.Angles(math.rad(p.pitch), 0, math.rad(p.roll))
		)
		if archetype.unfurl and math.abs(p.scale - scaled) > 1e-3 then
			scaled = p.scale
			pcall(function()
				card:ScaleTo(p.scale)
			end)
		end
		fadeItem(card, if o.itemHidden == true then 1 else p.fade)
	end
	setItem(0)

	-- The room's light is the glow's buildup (`litAlpha`) less the stage cut's dip, so the two
	-- overlapping beats never fight over the viewport's two light values.
	local litAlpha, dip = 0, 0
	local function applyLight()
		local a = litAlpha * (1 - dip)
		viewport.Ambient = DARK_AMBIENT:Lerp(LIT_AMBIENT, a)
		viewport.LightColor = DARK_LIGHT:Lerp(LIT_LIGHT, a)
	end
	local function setLight(alpha: number)
		litAlpha = alpha
		applyLight()
	end

	-- A small living flicker on the candle flames and a drift of dust in the beam (not under
	-- Reduced Motion or Reduced Flash).
	local flickering = false
	local function startFlicker()
		if flickering or reduced or not o.flash or not alive then
			return
		end
		flickering = true
		if flames then
			for index, flame in flames:GetChildren() do
				if flame:IsA("BasePart") then
					local tween = TweenService:Create(
						flame,
						TweenInfo.new(
							0.5 + (index % 3) * 0.17,
							Enum.EasingStyle.Sine,
							Enum.EasingDirection.InOut,
							-1,
							true
						),
						{ Size = flame.Size * Vector3.new(0.9, 1.15, 0.9) }
					)
					table.insert(loops, tween)
					tween:Play()
				end
			end
		end
	end
	local drifting = false
	local function startDust()
		if drifting or reduced or not alive then
			return
		end
		drifting = true
		for index, mote in dust do
			mote.Transparency = 0.45
			local tween = TweenService:Create(
				mote,
				TweenInfo.new(
					3.2 + (index % 4) * 0.7,
					Enum.EasingStyle.Sine,
					Enum.EasingDirection.InOut,
					-1,
					true
				),
				{ Position = mote.Position + Vector3.new((index % 3 - 1) * 0.5, 1.3, 0.3) }
			)
			table.insert(loops, tween)
			tween:Play()
		end
	end

	-- Controls -----------------------------------------------------------------------------------
	local stage = {} :: Stage
	stage.viewport = viewport
	stage.temp = kit.temp
	stage.crateType = crate.id
	stage.title = crate.title

	function stage.approach(seconds: number)
		-- The trunk sits in its starting pose from the first frame; the camera dollies in.
		moveCamera("hero", seconds)
		startFlicker()
	end

	function stage.crackSeal(seconds: number)
		if crate.seal then
			drive(seconds * 1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In, setSeal, nil)
		else
			-- no wax seal on this crate: the latch rattles in place (anticipation)
			drive(seconds, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, setRattle, nil)
		end
	end

	function stage.releaseLatch(seconds: number)
		drive(seconds, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, setLatch, nil)
	end

	function stage.heaveLid(seconds: number)
		-- Light leaks from the seam first, then the lid goes on the crate's own curve.
		if seamPiece then
			setTransparency(seamPiece, 0.2)
		end
		drive(seconds, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, setLid, nil)
		moveCamera("reveal", seconds + 1.0)
	end

	-- The stage cut: a held breath between the lid and the item. The room dims a little and comes
	-- back (a sine, once), restrained: light only, no flash, no camera move. Reduced Motion and
	-- Skip never run it (`final` puts the light at full).
	function stage.stageCut(seconds: number)
		if reduced then
			return
		end
		drive(seconds, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, function(alpha: number)
			dip = CUT_DIP * math.sin(math.pi * alpha)
			applyLight()
		end, function()
			dip = 0
			applyLight()
		end)
	end

	function stage.swellGlow(seconds: number)
		-- CANDLE_WAKE: the inner glow comes up, the seam light gives way to it, the room warms.
		drive(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, function(alpha: number)
			if glowPiece then
				setTransparency(glowPiece, 1 - 0.78 * alpha)
			end
			if seamPiece then
				setTransparency(seamPiece, 0.2 + 0.8 * alpha)
			end
			setLight(alpha)
		end, nil)
		startDust()
	end

	function stage.riseItem(seconds: number)
		card:SetAttribute(CrateItemPreview.RISEN_ATTRIBUTE, true) -- a figure's emote starts
		drive(seconds, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, setItem, nil)
	end

	function stage.setCompact(compact: boolean)
		if not alive then
			return
		end
		poseSet = CrateTypes.poses(crate, compact)
		-- Re-aim at the pose the camera is on (a rotation or resize between beats).
		local pos, look, fov = poseValues(currentPose)
		camera.CFrame = CFrame.lookAt(pos, look)
		camera.FieldOfView = fov
	end

	function stage.final()
		for _, tween in table.clone(tweens) do
			tween:Cancel()
		end
		table.clear(tweens)
		if crate.seal then
			setSeal(1)
		end
		setLatch(1)
		setLid(1)
		if glowPiece then
			setTransparency(glowPiece, 0.22)
		end
		if seamPiece then
			setTransparency(seamPiece, 1)
		end
		card:SetAttribute(CrateItemPreview.RISEN_ATTRIBUTE, true)
		setItem(1)
		dip = 0
		setLight(1)
		setPose("reveal")
		startFlicker()
		startDust()
	end

	function stage.destroy()
		if not alive then
			return
		end
		alive = false
		for _, tween in tweens do
			tween:Cancel()
		end
		for _, tween in loops do
			tween:Cancel()
		end
		for _, value in values do
			value:Destroy()
		end
		table.clear(tweens)
		table.clear(loops)
		table.clear(values)
		room:Destroy()
		viewport:Destroy()
	end

	return stage
end

-- Builds the room inside `o.parent`. Returns nil (after one warning) if it cannot be built, and
-- the caller then shows the end state without a 3D stage.
function CrateStage.new(o: Options): Stage?
	local made: { viewport: ViewportFrame? } = { viewport = nil }
	local ok, result = pcall(build, o, made)
	if ok then
		return result
	end
	warnOnce("build", "the room could not be built: " .. tostring(result))
	local viewport = made.viewport
	if viewport then
		viewport:Destroy()
	end
	return nil
end

return CrateStage
