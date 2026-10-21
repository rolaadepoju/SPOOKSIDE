--!strict
-- The item that rises out of a crate, as the real cosmetic (docs/design/CRATE_REVEAL.md): the
-- `itemPreview` option of CrateReveal.play / CrateStage. `CrateItemPreview.plan` decides what is
-- shown and is HONEST about it (never a faked animation):
--
--   skin      the monster wearing that skin: the template ReplicatedStorage.MonsterSkins names by
--             Catalog/SkinTemplates.templateName, else the monster's default skin
--             (PresentationRegistry.templateFor), never a broken model; idle clip looping.
--   clip      an animation cosmetic whose clip is uploaded (Presentation/EmoteClips: an emote plays ONCE; a READY
--             animation, result pose or social idle loops): the compatible monster in its default
--             skin plays it as the item appears (the stage sets the attribute `CrateRisen` on the
--             model), idle before.
--   idle      an animation kind (emote, READY, Select, result pose, social idle) with no uploaded
--             clip yet, Inkwork or an effect: the compatible monster in its idle pose, plus a note
--             the reveal prints ("this animation is not in the build yet"). Nothing is faked.
--   identity  a title, nameplate, banner, badge or stamp: no figure; the reveal mounts the real
--             treatment (Presentation/Crate/CrateIdentityShowcase).
--   card      nothing to show here (no monster, no template): the stage keeps the TEMP card.
--
-- The model is built facing the camera (the stage's camera looks along +Z, so the front is the
-- pivot's LookVector = -Z), scaled to the card's height, with its pivot at the middle of its VISIBLE
-- parts (the hidden RootPart hangs below the feet), so the stage's pivot moves place it exactly like
-- the card. Parts keep their authored transparency (`CrateBaseTransparency`) and the animated skin
-- parts stay unanchored under the anchored root (`CrateAnimated`); the stage honours both.
-- Reduced Motion: the idle pose holds and the emote plays once, in place. No per-frame work: the
-- Animator is the only thing that moves, and it dies with the stage's world.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SkinTemplates = require(Shared:WaitForChild("Catalog"):WaitForChild("SkinTemplates"))
local IdentityDisplayView = require(Shared:WaitForChild("UX"):WaitForChild("IdentityDisplayView"))
local Presentation = script.Parent.Parent
local EmoteClips = require(Presentation:WaitForChild("EmoteClips"))
local MonsterPresentation = require(Presentation:WaitForChild("MonsterPresentation"))
local PresentationRegistry = require(Presentation:WaitForChild("PresentationRegistry"))

local CrateItemPreview = {}

CrateItemPreview.TARGET_HEIGHT = 3.4 -- studs: the height of the paper card it replaces
CrateItemPreview.RISEN_ATTRIBUTE = "CrateRisen" -- set by the stage when the item rises / final
CrateItemPreview.BASE_ATTRIBUTE = "CrateBaseTransparency"
CrateItemPreview.ANIMATED_ATTRIBUTE = "CrateAnimated"

export type Input = {
	itemId: string,
	kind: string?, -- the catalog row's kind (see the plan above)
	monsterId: string?, -- the item's monster, else the worn one
	reduced: boolean?,
}

export type Mode = "skin" | "clip" | "idle" | "identity" | "card"
export type Plan = { mode: Mode, note: string? }

CrateItemPreview.IDLE_NOTE =
	"This animation is not in the build yet. The monster stands in its idle pose."
CrateItemPreview.LOOK_NOTE = "No preview of this one yet. The monster stands in its default look."

local ANIMATION_KINDS: { [string]: boolean } = {
	emote = true,
	readyAnim = true,
	selectAnim = true,
	resultPose = true,
	socialIdle = true,
}

-- The role an animation cosmetic plays under (Presentation/EmoteClips.roleClip): READY, result pose and social idle loop on
-- the revealed figure; an emote plays once.
local ROLE_OF_KIND: { [string]: string } = {
	readyAnim = "ready",
	resultPose = "result",
	socialIdle = "idle",
}

-- The real uploaded clip `input` reveals, and whether it loops; nil while the clip is not in the build.
local function revealClip(input: Input): (EmoteClips.Clip?, boolean)
	local kind, monsterId = input.kind, input.monsterId
	if kind == nil or monsterId == nil then
		return nil, false
	end
	if kind == "emote" then
		return EmoteClips.get(input.itemId, monsterId), false
	end
	local role = ROLE_OF_KIND[kind]
	if role then
		return EmoteClips.roleClip(input.itemId, monsterId, role :: any), true
	end
	return nil, false
end

local warned: { [string]: boolean } = {}
local function warnOnce(key: string, message: string)
	if not warned[key] then
		warned[key] = true
		warn("[CrateItemPreview] " .. message)
	end
end

-- The world-space box around the visible parts (the hidden `root` and fully transparent parts are
-- ignored). Shared by anything that grounds or centres a figure.
function CrateItemPreview.visibleBounds(model: Model, root: Instance?): (Vector3?, Vector3?)
	local low = Vector3.new(math.huge, math.huge, math.huge)
	local high = Vector3.new(-math.huge, -math.huge, -math.huge)
	local found = false
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d ~= root and d.Transparency < 1 then
			local half = d.Size / 2
			for _, sx in { -1, 1 } do
				for _, sy in { -1, 1 } do
					for _, sz in { -1, 1 } do
						local corner = Vector3.new(half.X * sx, half.Y * sy, half.Z * sz)
						local p = d.CFrame:PointToWorldSpace(corner)
						low = low:Min(p)
						high = high:Max(p)
						found = true
					end
				end
			end
		end
	end
	if not found then
		return nil, nil
	end
	return low, high
end

local function loadTrack(animator: Animator, id: string): AnimationTrack?
	local animation = Instance.new("Animation")
	animation.AnimationId = id
	local ok, loaded = pcall(function()
		return animator:LoadAnimation(animation)
	end)
	if ok and loaded then
		return loaded
	end
	return nil
end

-- Clones, faces, scales, centres and dresses the template. Returns the model and its Animator.
local function buildFigure(parent: Instance, template: Model): (Model, Animator?)
	local copy = template:Clone()
	local root = copy:FindFirstChild("RootPart")
	for _, d in copy:GetDescendants() do
		if d:IsA("BasePart") then
			d:SetAttribute(CrateItemPreview.BASE_ATTRIBUTE, d.Transparency)
			if d == root then
				d:SetAttribute(CrateItemPreview.BASE_ATTRIBUTE, 1)
			elseif root ~= nil then
				d:SetAttribute(CrateItemPreview.ANIMATED_ATTRIBUTE, true)
			end
			d.Massless = true
			d.Anchored = root == nil or d == root
		elseif d:IsA("LuaSourceContainer") then
			d:Destroy()
		end
	end
	copy.Name = "ItemFigure"
	copy.Parent = parent
	-- Face -Z (toward the camera) about the origin, scale, then put the pivot at the visible centre.
	local pivot = copy:GetPivot()
	local look = pivot.LookVector
	local yaw = math.atan2(-look.X, -look.Z)
	copy:PivotTo(CFrame.Angles(0, -yaw, 0) * CFrame.new(-pivot.Position) * pivot)
	local low, high = CrateItemPreview.visibleBounds(copy, root)
	if low and high then
		local height = high.Y - low.Y
		if height > 1e-3 then
			copy:ScaleTo(copy:GetScale() * CrateItemPreview.TARGET_HEIGHT / height)
		end
		low, high = CrateItemPreview.visibleBounds(copy, root)
	end
	if low and high then
		copy.WorldPivot = CFrame.new((low + high) / 2)
	end
	local animator: Animator? = nil
	local controller = copy:FindFirstChildOfClass("AnimationController")
	if controller then
		local ready = controller:FindFirstChildOfClass("Animator") or Instance.new("Animator")
		ready.Parent = controller
		animator = ready
	end
	return copy, animator
end

-- What the reveal shows for `input` (pure: reads the clip table and the skin catalog only).
function CrateItemPreview.plan(input: Input): Plan
	local kind = input.kind
	if kind == nil then
		return { mode = "card" }
	end
	if IdentityDisplayView.isIdentityKind(kind) then
		return { mode = "identity" }
	end
	local monsterId = input.monsterId
	if monsterId == nil then
		return { mode = "card" }
	end
	if kind == "skin" then
		-- Not a catalogued skin of this monster: the default look would misname the item.
		if SkinTemplates.isSkinItem(input.itemId, monsterId) then
			return { mode = "skin" }
		end
		return { mode = "card" }
	end
	if ANIMATION_KINDS[kind] then
		if revealClip(input) ~= nil then
			return { mode = "clip" }
		end
		return { mode = "idle", note = CrateItemPreview.IDLE_NOTE }
	end
	if kind == "inkwork" or kind == "abilityVfx" then
		return { mode = "idle", note = CrateItemPreview.LOOK_NOTE }
	end
	return { mode = "card" }
end

-- The builder for `input`, or nil when the item keeps the paper card or has its own treatment
-- (`plan`: card / identity).
function CrateItemPreview.builder(input: Input): ((parent: Instance) -> Model?)?
	local plan = CrateItemPreview.plan(input)
	local kind = input.kind
	local monsterId = input.monsterId
	if plan.mode == "card" or plan.mode == "identity" or monsterId == nil then
		return nil
	end
	local clip, looped = nil, false
	if plan.mode == "clip" then
		clip, looped = revealClip(input)
	end
	return function(parent: Instance): Model?
		local templates = ReplicatedStorage:FindFirstChild("MonsterSkins")
		local name = PresentationRegistry.templateFor(
			monsterId,
			if kind == "skin" then input.itemId else nil,
			templates
		)
		local template = name and templates and templates:FindFirstChild(name)
		if not (template and template:IsA("Model")) then
			warnOnce("template:" .. monsterId, "no " .. monsterId .. " skin template: paper card")
			return nil
		end
		local model, animator = buildFigure(parent, template)
		if animator == nil then
			return model
		end
		MonsterPresentation.registerAll()
		local key = PresentationRegistry.keyFor(monsterId)
		local controller = key and MonsterPresentation.controller(key)
		local idleId = controller and controller.profile.clips.idle
		local idle = if idleId then loadTrack(animator, idleId) else nil
		if idle then
			idle.Looped = true
			idle:Play(0)
			if input.reduced then
				idle:AdjustSpeed(0)
			end
		end
		if clip then
			local track = loadTrack(animator, clip.id)
			if track then
				track.Priority = Enum.AnimationPriority.Action
				-- A READY animation, result pose or social idle keeps playing on the revealed figure (a pose holds
				-- still under Reduced Motion); an emote plays once.
				track.Looped = looped
				local played = false
				local function play()
					if not played and model:GetAttribute(CrateItemPreview.RISEN_ATTRIBUTE) then
						played = true
						track:Play(0.15)
						if looped and input.reduced then
							track:AdjustSpeed(0)
						end
					end
				end
				model:GetAttributeChangedSignal(CrateItemPreview.RISEN_ATTRIBUTE):Connect(play)
				play()
			end
		end
		return model
	end
end

return CrateItemPreview
