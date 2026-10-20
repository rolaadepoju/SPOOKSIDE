--!strict
-- The reveal of an IDENTITY item (title, nameplate, banner, badge, stamp): never a tiny icon over
-- the trunk. The real treatment stands at readable size over the room while the item beat plays
-- (docs/design/CRATE_REVEAL.md "Per-item presentation"):
--
--   TITLE      the title's real words on a hanging tag at the physical display's size, then the same
--              title on a sample player card ("ON YOUR PROFILE": the viewer's own name over it).
--   NAMEPLATE  the world / profile treatment: the physical hanging tag with the viewer's own name.
--   BANNER     the placard pinned to its rod with a sample profile card on it (the profile frame).
--   BADGE/STAMP  the physical collectible first (a card with its wax seal), then its placement on the
--              profile: the seal pinned beside the viewer's name on a sample player card.
--
-- It reuses the Shop's pieces, not a second look: Presentation/Shop/IdentityDisplay for the physical
-- display (a ViewportFrame of the shop kit with 2D faces laid over it, because a SurfaceGui does not
-- render inside a ViewportFrame) and UI/Ink/Identity for the 2D profile card. Presentation only:
-- it is handed an item the server already granted and reads no roll.
--
-- Motion: the display settles in (one scale tween, 0.92 to 1) and the profile card follows; Reduced
-- Motion and Skip call `final` for the same end state, at once. No per-frame work here (the display
-- keeps its own throttled refresh); `destroy` removes everything.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local IdentityDisplayView = require(Shared:WaitForChild("UX"):WaitForChild("IdentityDisplayView"))
local IdentityStyles = require(Shared:WaitForChild("Catalog"):WaitForChild("IdentityStyles"))
local Presentation = script.Parent.Parent
local IdentityDisplay = require(Presentation:WaitForChild("Shop"):WaitForChild("IdentityDisplay"))
local UI = Presentation.Parent:WaitForChild("UI")
local Theme = require(UI:WaitForChild("Theme"))
local Ink = UI:WaitForChild("Ink")
local Identity = require(Ink:WaitForChild("Identity"))
local IdentityFace = require(Ink:WaitForChild("IdentityFace"))
local Shapes = require(Ink:WaitForChild("Shapes"))
local Type = require(Ink:WaitForChild("Type"))

local CrateIdentityShowcase = {}

CrateIdentityShowcase.SETTLE_FROM = 0.92 -- the display's scale before it settles to 1
CrateIdentityShowcase.CARD_DELAY = 0.7 -- seconds after the display starts to settle: the profile card
CrateIdentityShowcase.CARD_KICKER = "ON YOUR PROFILE"

export type Input = {
	itemId: string,
	kind: string,
	name: string?, -- the item's display name
	previewRef: string?, -- the catalog row's "style:<key>" reference
	monsterId: string?,
}

export type Options = {
	parent: GuiObject,
	zIndex: number,
	reduced: boolean,
	compact: boolean,
	item: Input,
}

export type Showcase = {
	show: (seconds: number) -> (),
	placement: (seconds: number) -> (), -- the profile card (badge, stamp, title)
	final: () -> (), -- the end state at once (Reduced Motion, Skip)
	setCompact: (compact: boolean) -> (),
	destroy: () -> (),
}

local warned: { [string]: boolean } = {}
local function warnOnce(key: string, message: string)
	if not warned[key] then
		warned[key] = true
		warn("[CrateIdentityShowcase] " .. message)
	end
end

-- Whether this kind has a reveal treatment here.
function CrateIdentityShowcase.wants(kind: string?): boolean
	return IdentityDisplayView.isIdentityKind(kind)
end

-- Which kinds also get the sample profile card after the physical display: the ones whose physical
-- piece does not already show the profile (the banner's placard carries its own card, the
-- nameplate's tag carries the viewer's name).
function CrateIdentityShowcase.hasCard(kind: string?): boolean
	return kind == "title" or kind == "badge" or kind == "stamp"
end

-- The display's rectangle as fractions of the host: centred over the room, higher on a phone.
function CrateIdentityShowcase.rect(
	compact: boolean
): { x: number, y: number, w: number, h: number }
	if compact then
		return { x = 0.5, y = 0.28, w = 0.8, h = 0.3 }
	end
	return { x = 0.46, y = 0.34, w = 0.5, h = 0.44 }
end

-- Where the sample profile card sits: right of the display (the name and the OWNED stamp keep the
-- lower half); on a phone, under it.
local function cardPosition(compact: boolean): UDim2
	return if compact then UDim2.fromScale(0.5, 0.47) else UDim2.fromScale(0.86, 0.36)
end

local function refOf(item: Input): Identity.Ref
	return {
		id = item.itemId,
		name = item.name or item.itemId,
		style = IdentityStyles.keyOf(item.previewRef),
	} :: any
end

-- Builds the showcase inside `o.parent`. Returns nil (after one warning) when the kit cannot be
-- shown; the stage's own card then stays (the caller does not hide it).
function CrateIdentityShowcase.new(o: Options): Showcase?
	local item = o.item
	if not CrateIdentityShowcase.wants(item.kind) then
		return nil
	end
	local alive = true
	local reduced = o.reduced
	local compact = o.compact
	local sample = Players.LocalPlayer.DisplayName
	local tweens: { Tween } = {}

	local holder = Instance.new("Frame")
	holder.Name = "IdentityShowcase"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.ZIndex = o.zIndex
	holder.Visible = false
	holder.Parent = o.parent
	local scale = Instance.new("UIScale")
	scale.Scale = if reduced then 1 else CrateIdentityShowcase.SETTLE_FROM
	scale.Parent = holder

	local function place()
		local r = CrateIdentityShowcase.rect(compact)
		holder.Position = UDim2.fromScale(r.x, r.y)
		holder.Size = UDim2.fromScale(r.w, r.h)
	end
	place()

	local piece = IdentityDisplayView.pieceOfItem({
		id = item.itemId,
		kind = item.kind,
		displayName = item.name or "",
		previewRef = item.previewRef,
		acquisition = {},
		monsterId = item.monsterId,
	}, true, item.name)

	local ok, display = pcall(function(): IdentityDisplay.Display?
		return IdentityDisplay.single(piece, sample, {
			parent = holder,
			position = UDim2.fromScale(0, 0),
			size = UDim2.fromScale(1, 1),
			zIndex = o.zIndex,
			reduced = reduced,
			colour = Identity.colour,
			paint = IdentityFace.paint,
			aspect = 1.4,
		})
	end)
	if not ok or display == nil then
		warnOnce(
			"display:" .. item.kind,
			"the physical display could not be built (" .. tostring(display) .. ")"
		)
		holder:Destroy()
		return nil
	end

	-- The sample profile card: the viewer's name with the item placed on it.
	local card: Shapes.Shape? = nil
	if CrateIdentityShowcase.hasCard(item.kind) then
		local shape = Shapes.new({
			kind = "slip",
			material = "paperRaised",
			parent = o.parent,
			size = UDim2.fromOffset(if compact then 300 else 360, if compact then 92 else 112),
			position = cardPosition(compact),
			anchor = Vector2.new(0.5, 0.5),
			name = "ProfileCard",
			plate = "m",
			padding = 10,
			tilt = -1.2,
			zIndex = o.zIndex + 3,
		})
		shape.holder.Visible = false
		Type.label({
			parent = shape.content,
			text = CrateIdentityShowcase.CARD_KICKER,
			role = Theme.type.kicker,
			size = 12,
			color = Theme.text.onPaperSecondary,
			box = UDim2.new(1, 0, 0, 16),
			name = "Kicker",
			zIndex = o.zIndex + 4,
		})
		local row = Instance.new("Frame")
		row.Name = "Row"
		row.BackgroundTransparency = 1
		row.Position = UDim2.fromOffset(0, 20)
		row.Size = UDim2.new(1, 0, 1, -20)
		row.ZIndex = o.zIndex + 4
		row.Parent = shape.content
		local ref = refOf(item)
		if item.kind == "title" then
			-- The viewer's name with the title under it, as on the player card.
			Type.label({
				parent = row,
				text = sample,
				role = Theme.type.screen,
				size = if compact then 22 else 28,
				color = Theme.text.onPaper,
				box = UDim2.fromScale(1, 0.55),
				name = "Name",
				scaled = true,
				zIndex = o.zIndex + 5,
			})
			local line = Instance.new("Frame")
			line.Name = "TitleLine"
			line.BackgroundTransparency = 1
			line.Position = UDim2.fromScale(0, 0.55)
			line.Size = UDim2.fromScale(1, 0.45)
			line.ZIndex = o.zIndex + 5
			line.Parent = row
			Identity.title(line, ref, "paper", {
				size = if compact then 18 else 22,
				box = UDim2.fromScale(1, 1),
				name = "Title",
			})
		else
			-- A badge or stamp: the viewer's name and the seal pinned beside it.
			local size = if compact then 52 else 64
			Identity.badge(row, ref, {
				surface = "paper",
				size = size,
				position = UDim2.fromOffset(0, 0),
				name = "Badge",
			})
			Type.label({
				parent = row,
				text = sample,
				role = Theme.type.screen,
				size = if compact then 22 else 28,
				color = Theme.text.onPaper,
				box = UDim2.new(1, -(size + 12), 1, 0),
				position = UDim2.fromOffset(size + 12, 0),
				name = "Name",
				scaled = true,
				zIndex = o.zIndex + 5,
			})
		end
		card = shape
	end

	local function tween(instance: Instance, seconds: number, goal: { [string]: any })
		if not alive then
			return
		end
		local t = TweenService:Create(
			instance,
			TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			goal
		)
		table.insert(tweens, t)
		t.Completed:Once(function()
			local at = table.find(tweens, t)
			if at then
				table.remove(tweens, at)
			end
		end)
		t:Play()
	end

	local showcase = {} :: Showcase

	function showcase.show(seconds: number)
		if not alive then
			return
		end
		holder.Visible = true
		if reduced or seconds <= 0 then
			scale.Scale = 1
		else
			tween(scale, seconds, { Scale = 1 })
		end
	end

	function showcase.placement(seconds: number)
		if not alive or card == nil then
			return
		end
		card.holder.Visible = true
		if not reduced and seconds > 0 then
			-- A card drops in: it starts a little high and settles.
			local rest = card.holder.Position
			card.holder.Position = rest - UDim2.fromOffset(0, 14)
			tween(card.holder, seconds, { Position = rest })
		end
	end

	function showcase.final()
		if not alive then
			return
		end
		for _, t in table.clone(tweens) do
			t:Cancel()
		end
		table.clear(tweens)
		holder.Visible = true
		scale.Scale = 1
		if card then
			card.holder.Visible = true
			card.holder.Position = cardPosition(compact)
		end
	end

	function showcase.setCompact(nowCompact: boolean)
		if not alive or nowCompact == compact then
			return
		end
		compact = nowCompact
		place()
		display.setRect(UDim2.fromScale(0, 0), UDim2.fromScale(1, 1))
		if card then
			card.holder.Position = cardPosition(compact)
		end
	end

	function showcase.destroy()
		if not alive then
			return
		end
		alive = false
		for _, t in tweens do
			t:Cancel()
		end
		table.clear(tweens)
		display.destroy()
		if card then
			card.holder:Destroy()
		end
		holder:Destroy()
	end

	return showcase
end

return CrateIdentityShowcase
