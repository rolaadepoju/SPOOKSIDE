--!strict
-- The hero 3D preview (Monster Select and the Locker): ONE monster, large, in a ViewportFrame with
-- a WorldModel, the same pattern as the Curiosity Shop's stage (Presentation/Shop/ShopScenePresenter)
-- and the Mastery shrine. It shows the real imported skin from ReplicatedStorage.MonsterSkins (the
-- equipped cosmetic skin template when this place holds it, else the monster's default skin) and
-- plays the monster's own presentation-profile clips on that skin's Animator:
--
--   idle     looped, always (held on its first frame under Reduced Motion)
--   select   once when the monster is previewed (profile clip `select`, when it has one)
--   ready    once on READY (the player's equipped READY animation, else profile clip `ready`, when it has one)
--   result   the result pose, held (the equipped result pose, else profile clip `victory`, else `topKeepers`)
--   emote    a catalog emote's clip once (Presentation/EmoteClips), when the clip exists
--
-- A monster whose profile has no select / ready / result clip keeps its idle; nothing is invented
-- and `canPlay` tells the UI which buttons to offer. UI words, stamps and buttons belong to the
-- screens; this module owns only the figure, its light, camera and clips.
--
-- Figures are cached per (monster, skin) so a browse across the roster clones each template once.
-- Everything is cancelled by `destroy` (and the viewport leaving the tree). No per-frame callback.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MasteryArt = require(Shared:WaitForChild("Catalog"):WaitForChild("MasteryArt"))
local MonsterSelectView = require(Shared:WaitForChild("UX"):WaitForChild("MonsterSelectView"))
local Presentation = script.Parent.Parent
local EmoteClips = require(Presentation:WaitForChild("EmoteClips"))
local MonsterPresentation = require(Presentation:WaitForChild("MonsterPresentation"))
local PresentationRegistry = require(Presentation:WaitForChild("PresentationRegistry"))

local HeroPreviewPresenter = {}

local FOV = 30
local YAW = math.rad(18) -- a little turned from the camera: three-quarter, never a flat front
local FIT = 0.56 -- half the visible height over the figure's height (the hero is meant to be large)
local SELECT_DELAY = 0.12 -- seconds after a swap before the select clip plays
local MAX_FIGURES = 14
local LOCKED_TINT = Color3.fromRGB(108, 108, 132)
local AMBIENT = Color3.fromRGB(150, 150, 170)
local CANDLE_LIGHT = Color3.fromRGB(255, 214, 150)

export type Options = {
	parent: GuiObject,
	zIndex: number?,
	name: string?,
	reduced: boolean, -- Reduced Motion: idle held on its first frame, no fade-in
}

export type ShowOptions = {
	skinItem: string?, -- the equipped cosmetic skin (a catalog item id); nil: the default skin
	locked: boolean?, -- stands back in the dark: previewable, not yours yet
	select: boolean?, -- play the monster's select clip (a preview), when it has one
}

export type Preview = {
	viewport: ViewportFrame,
	show: (monsterId: string, o: ShowOptions?) -> (),
	-- Whether the monster on stage has a clip for `role` (the UI offers a button only then).
	canPlay: (role: MonsterSelectView.ClipRole) -> boolean,
	-- Plays the select / ready / result clip. False: no such clip (nothing happens).
	play: (role: MonsterSelectView.ClipRole) -> boolean,
	canEmote: (itemId: string) -> boolean,
	playEmote: (itemId: string) -> boolean,
	-- Where the figure's feet stand in the viewport, 0 (top) .. 1 (bottom), for the candle pool.
	feet: () -> number,
	-- The shown monster, if any.
	shown: () -> string?,
	setReduced: (reduced: boolean) -> (),
	destroy: () -> (),
}

type Figure = {
	key: string,
	monsterId: string,
	model: Model,
	animator: Animator?,
	clips: { [string]: string },
	tracks: { [string]: AnimationTrack },
	center: Vector3,
	size: Vector3,
	idle: AnimationTrack?,
	action: AnimationTrack?,
}

local warned: { [string]: boolean } = {}

local function warnOnce(key: string, message: string)
	if not warned[key] then
		warned[key] = true
		warn("[HeroPreview] " .. message)
	end
end

-- The figure for a template: scripts stripped, parts inert, only the root anchored (so the welded
-- skin follows the animated rig), centred on the origin.
local function dress(template: Model): Model
	local model = template:Clone()
	local root = model:FindFirstChild("RootPart")
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
			d.Massless = true
			-- Only the root is anchored, so moving it carries the welded skin with it. A template
			-- without a root stays a still pose: everything anchored.
			d.Anchored = root == nil or d == root
		elseif d:IsA("LuaSourceContainer") then
			d:Destroy()
		end
	end
	if root and root:IsA("BasePart") then
		root.Transparency = 1
	end
	model:PivotTo(CFrame.Angles(0, YAW, 0))
	return model
end

-- The centre and size of what can be seen of `model`: the hidden RootPart hangs below the feet, so
-- the figure is measured from its visible parts (their boxes), else from the whole model.
local function visibleBounds(model: Model): (Vector3, Vector3)
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	local found = false
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			found = true
			local half = d.Size / 2
			low = low:Min(d.Position - half)
			high = high:Max(d.Position + half)
		end
	end
	if not found then
		local box, size = model:GetBoundingBox()
		return box.Position, size
	end
	return (low + high) / 2, high - low
end

-- The player's own equipped READY animation / result pose for `monsterId` (a Mastery rung or a pass piece), when the server
-- published one for the monster they wear (Meta/CosmeticLook.clipsOf, Player attributes) and its clip is registered for this
-- rig; nil: the monster's own presentation clip plays. Read only when a button is shown or pressed, never per frame.
local ROLE_ATTRIBUTE: { [string]: string } = {
	ready = MasteryArt.CLIP_ATTRIBUTES.readyAnim,
	result = MasteryArt.CLIP_ATTRIBUTES.resultPose,
}
local function equippedClip(monsterId: string, role: MonsterSelectView.ClipRole): string?
	local attribute = ROLE_ATTRIBUTE[role]
	local player = Players.LocalPlayer
	if not (attribute and player) then
		return nil
	end
	local clip = EmoteClips.roleClip(player:GetAttribute(attribute), monsterId, role :: any)
	return if clip then clip.id else nil
end

local function clipsFor(monsterId: string): { [string]: string }
	MonsterPresentation.registerAll()
	local key = PresentationRegistry.keyFor(monsterId)
	local controller = key and MonsterPresentation.controller(key)
	return if controller then controller.profile.clips else {}
end

function HeroPreviewPresenter.new(o: Options): Preview
	local alive = true
	local reduced = o.reduced
	local ticket = 0

	local viewport = Instance.new("ViewportFrame")
	viewport.Name = o.name or "HeroPreview"
	viewport.BackgroundTransparency = 1
	viewport.Size = UDim2.fromScale(1, 1)
	viewport.Ambient = AMBIENT
	viewport.LightColor = CANDLE_LIGHT
	-- Candle light from above the camera's shoulder (the camera sits on the figure's front, -Z).
	viewport.LightDirection = Vector3.new(-0.5, -1, 0.7)
	if o.zIndex then
		viewport.ZIndex = o.zIndex
	end
	viewport.Parent = o.parent
	local world = Instance.new("WorldModel")
	world.Parent = viewport
	local camera = Instance.new("Camera")
	camera.FieldOfView = FOV
	camera.Parent = viewport
	viewport.CurrentCamera = camera

	local figures: { [string]: Figure } = {}
	local order: { string } = {}
	local current: Figure? = nil
	local feetAt = 0.9
	local fadeTween: Tween? = nil

	-- Camera ---------------------------------------------------------------------------------------

	-- Frames the whole figure (height and width) for the viewport's current shape.
	local function fit()
		local figure = current
		if not figure then
			return
		end
		local absolute = viewport.AbsoluteSize
		local aspect = if absolute.Y > 1 then absolute.X / absolute.Y else 1.2
		local half = math.tan(math.rad(FOV / 2))
		local byHeight = (figure.size.Y * FIT) / half
		local byWidth = (math.max(figure.size.X, figure.size.Z) * 0.6) / (half * aspect)
		local distance = math.max(byHeight, byWidth)
		local lift = figure.size.Y * 0.05
		camera.CFrame = CFrame.lookAt(
			figure.center + Vector3.new(0, lift, -distance),
			figure.center + Vector3.new(0, lift * 0.4, 0)
		)
		-- The feet's place on screen, for the candle pool under them.
		local visibleHalf = distance * half
		feetAt = math.clamp(0.5 + (figure.size.Y / 2 - lift) / (2 * visibleHalf), 0.55, 0.97)
	end
	local sizeConnection = viewport:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)

	-- Tracks ---------------------------------------------------------------------------------------

	local function load(figure: Figure, id: string): AnimationTrack?
		local animator = figure.animator
		if not animator then
			return nil
		end
		local known = figure.tracks[id]
		if known then
			return known
		end
		local animation = Instance.new("Animation")
		animation.AnimationId = id
		local ok, loaded = pcall(function()
			return animator:LoadAnimation(animation)
		end)
		if not (ok and loaded) then
			return nil
		end
		figure.tracks[id] = loaded
		return loaded
	end

	local function stopAction(figure: Figure)
		local action = figure.action
		if action then
			action:Stop(0.1)
			figure.action = nil
		end
	end

	local function startIdle(figure: Figure)
		local id = MonsterSelectView.clipFor(figure.clips, "idle")
		local track = if id then load(figure, id) else nil
		if not track then
			return
		end
		track.Looped = true
		track.Priority = Enum.AnimationPriority.Idle
		track:Play(0.2)
		if reduced then
			track:AdjustSpeed(0)
		end
		figure.idle = track
	end

	local function stopAll(figure: Figure)
		stopAction(figure)
		for _, track in figure.tracks do
			track:Stop(0)
		end
		figure.idle = nil
	end

	local function playId(figure: Figure, id: string, loop: boolean): boolean
		local track = load(figure, id)
		if not track then
			return false
		end
		stopAction(figure)
		track.Looped = loop
		track.Priority = Enum.AnimationPriority.Action
		track:Play(0.15)
		figure.action = track
		return true
	end

	-- Figures --------------------------------------------------------------------------------------

	local function figureFor(monsterId: string, skinItem: string?): Figure?
		local key = monsterId .. "|" .. (skinItem or "")
		local known = figures[key]
		if known then
			return known
		end
		local templates = ReplicatedStorage:FindFirstChild("MonsterSkins")
		local name = PresentationRegistry.templateFor(monsterId, skinItem, templates)
		local template = name and templates and templates:FindFirstChild(name)
		if not (template and template:IsA("Model")) then
			warnOnce("skin:" .. monsterId, "no " .. monsterId .. " skin template in this place")
			return nil
		end
		local model = dress(template)
		local center, size = visibleBounds(model)
		local controller = model:FindFirstChildOfClass("AnimationController")
		local animator: Animator? = nil
		if controller then
			local ready = controller:FindFirstChildOfClass("Animator") or Instance.new("Animator")
			ready.Parent = controller
			animator = ready
		end
		local figure: Figure = {
			key = key,
			monsterId = monsterId,
			model = model,
			animator = animator,
			clips = clipsFor(monsterId),
			tracks = {},
			center = center,
			size = size,
		}
		figures[key] = figure
		table.insert(order, key)
		-- Keep the cache small: the oldest figure that is not on stage goes.
		if #order > MAX_FIGURES then
			for index, oldKey in order do
				local old = figures[oldKey]
				if old and old ~= current then
					stopAll(old)
					old.model:Destroy()
					figures[oldKey] = nil
					table.remove(order, index)
					break
				end
			end
		end
		return figure
	end

	local function retire(figure: Figure)
		stopAll(figure)
		figure.model.Parent = nil
	end

	local function show(monsterId: string, options: ShowOptions?)
		if not alive then
			return
		end
		local settings: ShowOptions = options or {}
		ticket += 1
		local mine = ticket
		local previous = current
		local figure = figureFor(monsterId, settings.skinItem)
		if previous and previous ~= figure then
			retire(previous)
		end
		current = figure
		viewport.ImageColor3 = if settings.locked then LOCKED_TINT else Color3.new(1, 1, 1)
		if not figure then
			return
		end
		if previous == figure then
			-- The same figure again (a state change, not a swap): keep it playing.
			fit()
			return
		end
		figure.model.Parent = world
		fit()
		startIdle(figure)
		if fadeTween then
			fadeTween:Cancel()
			fadeTween = nil
		end
		if not reduced then
			viewport.ImageTransparency = 0.7
			local tween =
				TweenService:Create(viewport, TweenInfo.new(0.16), { ImageTransparency = 0 })
			fadeTween = tween
			tween:Play()
		else
			viewport.ImageTransparency = 0
		end
		if settings.select and not settings.locked then
			task.delay(SELECT_DELAY, function()
				if alive and mine == ticket and current == figure then
					local id = MonsterSelectView.clipFor(figure.clips, "select")
					if id then
						playId(figure, id, false)
					end
				end
			end)
		end
	end

	local function canPlay(role: MonsterSelectView.ClipRole): boolean
		local figure = current
		return figure ~= nil
			and figure.animator ~= nil
			and (
				equippedClip(figure.monsterId, role) ~= nil
				or MonsterSelectView.clipFor(figure.clips, role) ~= nil
			)
	end

	local function play(role: MonsterSelectView.ClipRole): boolean
		local figure = current
		if not (alive and figure) then
			return false
		end
		local id = equippedClip(figure.monsterId, role)
			or MonsterSelectView.clipFor(figure.clips, role)
		if not id then
			return false
		end
		return playId(figure, id, role == "result" and not reduced)
	end

	local function canEmote(itemId: string): boolean
		local figure = current
		return figure ~= nil
			and figure.animator ~= nil
			and EmoteClips.get(itemId, figure.monsterId) ~= nil
	end

	local function playEmote(itemId: string): boolean
		local figure = current
		local clip = if figure then EmoteClips.get(itemId, figure.monsterId) else nil
		if not (alive and figure and clip) then
			return false
		end
		return playId(figure, clip.id, false)
	end

	local function setReduced(on: boolean)
		reduced = on
		local figure = current
		if figure and figure.idle then
			figure.idle:AdjustSpeed(if on then 0 else 1)
		end
	end

	local function destroy()
		if not alive then
			return
		end
		alive = false
		ticket += 1
		sizeConnection:Disconnect()
		if fadeTween then
			fadeTween:Cancel()
		end
		for _, figure in figures do
			stopAll(figure)
			figure.model:Destroy()
		end
		table.clear(figures)
		table.clear(order)
		current = nil
		viewport:Destroy()
	end

	viewport.Destroying:Once(function()
		alive = false
	end)

	return {
		viewport = viewport,
		show = show,
		canPlay = canPlay,
		play = play,
		canEmote = canEmote,
		playEmote = playEmote,
		feet = function()
			return feetAt
		end,
		shown = function()
			local figure = current
			return if figure then figure.monsterId else nil
		end,
		setReduced = setReduced,
		destroy = destroy,
	}
end

return table.freeze(HeroPreviewPresenter)
