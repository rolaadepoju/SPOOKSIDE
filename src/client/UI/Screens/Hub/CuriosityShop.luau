--!strict
-- The Curiosity Shop PROTOTYPE (docs/architecture/STORE_PROTOTYPE.md, design sheet
-- docs/art/reference/store/Store_DesignSheet.png): a crooked monster curiosity shop, not a grid
-- of cards. A tall dressing mirror on the left holds the previewed look in 3D (the real imported
-- skin, large, idling; drag, the turn seals or LB / RB turn it) with a small "wearing now" inset;
-- on the right a shelf rod of hanging paper tags (one per look) over a paper catalog page with the
-- look's name, its ownership stamp, one plain line, a DEV ONLY price placeholder and the purchase
-- action, which is always disabled: "Not available in this test".
--
-- Read-only: every word comes from UX/StoreView over the server's Hub view (query.hub). The shop
-- asks the server for nothing and has no purchase path. It only opens while the server's
-- `storePreview` flag is on (Books shows its entry in the Locker then).
--
-- Layout: UX/StoreView.layout over the safe canvas (phones and tablets tighten the header and the
-- shelf; touch targets keep 44 pt). Controller: STORE-01 (UX/SliceFocusMaps). Reduced Motion: the
-- idle clip holds still, turns snap, the tags do not sway.

local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UX = Shared:WaitForChild("UX")
local CoinShopView = require(UX:WaitForChild("CoinShopView"))
local StoreView = require(UX:WaitForChild("StoreView"))
local UiLayout = require(UX:WaitForChild("UiLayout"))

local UI = script.Parent.Parent.Parent
local Theme = require(UI.Theme)
local Kit = require(UI.Kit)
local Ink = UI:WaitForChild("Ink")
local Shapes = require(Ink.Shapes)
local Controls = require(Ink.Controls)
local Pieces = require(Ink.Pieces)
local Type = require(Ink.Type)
local Focus = require(Ink.Focus)
local Feel = require(Ink.Feel)
local Motion = require(Ink.Motion)
local CoinShopPanel = require(script.Parent.CoinShopPanel)
local StoreMirrorPresenter = require(
	UI.Parent
		:WaitForChild("Presentation")
		:WaitForChild("Store")
		:WaitForChild("StoreMirrorPresenter")
)

local CuriosityShop = {}

CuriosityShop.DRAG_DEGREES_PER_PX = 0.45
CuriosityShop.TURN_STEP = 45
local TURN_ACTION = "SpooksideShopTurn"
local TAG_TILTS = { -2.2, 1.6, -1.1, 2.4, -1.7, 1.2 }

export type Shop = { holder: Frame, start: GuiObject?, destroy: () -> () }

local function blank(parent: Instance, name: string, z: number?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Size = UDim2.fromScale(1, 1)
	f.ZIndex = z or 1
	f.Parent = parent
	return f
end

-- The mirror's night glass: plum at the top falling to moon blue (TEMP until the authored mirror
-- frame art exists; the frame itself is the Ink doorway arch).
local function glass(parent: Instance, z: number): Frame
	local f = blank(parent, "Glass", z)
	f.BackgroundTransparency = 0
	f.BackgroundColor3 = Theme.palette.plumDeep
	f:SetAttribute("TempArt", "mirrorGlass")
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Theme.palette.plumDeep),
		ColorSequenceKeypoint.new(0.6, Theme.palette.tealDeep),
		ColorSequenceKeypoint.new(1, Theme.palette.moonBase),
	})
	gradient.Parent = f
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 18)
	corner.Parent = f
	return f
end

-- Opens the shop over `root` (the Hub canvas). `state` is the Hub view; `onClose` runs on the close
-- seal (Books returns to the Locker).
-- `hooks` (Books supplies them) turn the Coins tab on: it appears only while the server says
-- `store.coins` (launchStore and launchReceipts both on).
function CuriosityShop.open(
	root: Frame,
	state: { [string]: any }?,
	onClose: () -> (),
	hooks: CoinShopPanel.Hooks?
): Shop
	local view = StoreView.build(state)
	local locker = state and state.locker
	local canvas = Kit.canvas(root)
	local coinsView = CoinShopView.build(state)
	local withCoins = coinsView.open and hooks ~= nil
	local l = StoreView.layout(canvas, withCoins)
	local s = canvas.s
	local function px(size: number): number
		return UiLayout.readablePx(size, s)
	end
	local reduced = Motion.reduced()

	local holder = Instance.new("Frame")
	holder.Name = "CuriosityShop"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromScale(1, 1)
	holder.ZIndex = 20
	holder.Parent = root
	Kit.backdrop(holder, 0.18).ZIndex = 20
	local connections: { RBXScriptConnection } = {}

	-- Header --------------------------------------------------------------------------------------
	local header = blank(holder, "Header", 22)
	Kit.place(header, l.header)
	Type.label({
		parent = header,
		text = if withCoins
			then "Test build · only Coin packs are for sale"
			else "Prototype · nothing here is for sale",
		role = Theme.type.kicker,
		size = px(14),
		color = Theme.state.focus,
		box = UDim2.new(1, 0, 0, px(18)),
		name = "Kicker",
	})
	Type.label({
		parent = header,
		text = "The Curiosity Shop",
		role = Theme.type.screen,
		size = px(if l.compact then 24 else 30),
		color = Theme.text.onNight,
		box = UDim2.new(1, 0, 0, px(36)),
		position = UDim2.fromOffset(0, px(18) + 2),
		name = "Title",
	})
	local closeHolder, close = Controls.seal({
		parent = holder,
		icon = "close",
		size = l.close.w,
		name = "Close",
		onClick = onClose,
	})
	Kit.place(closeHolder, l.close)
	closeHolder.ZIndex = 23

	-- The dressing mirror ---------------------------------------------------------------------------
	local mirrorShape = Shapes.new({
		kind = "doorway",
		material = "nightRaised",
		parent = holder,
		size = UDim2.fromOffset(l.mirror.w, l.mirror.h),
		position = UDim2.fromOffset(l.mirror.x, l.mirror.y),
		name = "Mirror",
		plate = "night",
		padding = 14,
		zIndex = 21,
	})
	mirrorShape.setEdge(Theme.palette.candleDeep, 3)
	glass(mirrorShape.content, 22)
	local mirror = StoreMirrorPresenter.new({
		parent = mirrorShape.content,
		zIndex = 23,
		reduced = reduced,
		name = "MirrorView",
	})
	local mirrorKicker = Type.label({
		parent = mirrorShape.content,
		text = "",
		role = Theme.type.kicker,
		size = px(14),
		color = Theme.state.focus,
		box = UDim2.new(1, -24, 0, px(18)),
		position = UDim2.fromOffset(12, 10),
		name = "MirrorKicker",
		shadow = true,
		zIndex = 25,
	})
	local missing = Type.label({
		parent = mirrorShape.content,
		text = "This look is not loaded in this place.",
		role = Theme.type.caption,
		size = px(15),
		color = Theme.text.onNightSecondary,
		align = Enum.TextXAlignment.Center,
		wrap = true,
		box = UDim2.new(1, -40, 0, px(40)),
		position = UDim2.fromScale(0.5, 0.5),
		anchor = Vector2.new(0.5, 0.5),
		name = "Missing",
		zIndex = 25,
	})
	missing.Visible = false

	-- "Wearing now": a small inset of the look this monster wears today (current vs preview).
	local insetW = math.clamp(math.floor(l.mirror.w * 0.26), 96, 150)
	local inset = Shapes.new({
		kind = "slip",
		material = "nightRaised",
		parent = mirrorShape.content,
		size = UDim2.fromOffset(insetW, math.floor(insetW * 1.3)),
		position = UDim2.new(1, -10, 0, px(18) + 18),
		anchor = Vector2.new(1, 0),
		name = "WearingNow",
		plate = "none",
		padding = 6,
		tilt = 1.5,
		zIndex = 24,
	})
	local insetView = StoreMirrorPresenter.new({
		parent = inset.content,
		zIndex = 25,
		reduced = true, -- the inset is a still reference
		fill = 0.8,
		name = "WearingNowView",
	})
	insetView.viewport.Size = UDim2.new(1, 0, 1, -px(18))
	local insetCaption = Type.label({
		parent = inset.content,
		text = "",
		role = Theme.type.caption,
		size = px(13),
		color = Theme.text.onNightSecondary,
		align = Enum.TextXAlignment.Center,
		box = UDim2.new(1, 0, 0, px(18)),
		position = UDim2.fromScale(0, 1),
		anchor = Vector2.new(0, 1),
		name = "Caption",
		scaled = true,
		zIndex = 26,
	})

	-- Drag to turn (mouse and touch), and the focus stop for a controller (LB / RB turn).
	local drag = Instance.new("TextButton")
	drag.Name = "Turn"
	drag.Text = ""
	drag.BackgroundTransparency = 1
	drag.Size = UDim2.fromScale(1, 1)
	drag.ZIndex = 24
	drag.Parent = mirrorShape.content
	Focus.prepare(drag)
	Feel.wire({ hit = drag, holder = drag, glow = false })
	local dragging: InputObject? = nil
	local lastX = 0
	table.insert(
		connections,
		drag.InputBegan:Connect(function(input: InputObject)
			local kind = input.UserInputType
			if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
				dragging = input
				lastX = input.Position.X
			end
		end)
	)
	table.insert(
		connections,
		UserInputService.InputChanged:Connect(function(input: InputObject)
			if not dragging then
				return
			end
			local kind = input.UserInputType
			local same = (
				kind == Enum.UserInputType.MouseMovement
				and dragging.UserInputType == Enum.UserInputType.MouseButton1
			) or input == dragging
			if same then
				local dx = input.Position.X - lastX
				lastX = input.Position.X
				mirror.turn(-dx * CuriosityShop.DRAG_DEGREES_PER_PX, true)
			end
		end)
	)
	table.insert(
		connections,
		UserInputService.InputEnded:Connect(function(input: InputObject)
			if
				dragging
				and (input == dragging or input.UserInputType == Enum.UserInputType.MouseButton1)
			then
				dragging = nil
			end
		end)
	)
	local turnSeals: { Frame } = {}
	for index, rect in { l.turnLeft, l.turnRight } do
		local sealHolder = Controls.seal({
			parent = holder,
			icon = "back",
			size = rect.w,
			name = if index == 1 then "TurnLeft" else "TurnRight",
			onClick = function()
				mirror.turn(
					if index == 1 then CuriosityShop.TURN_STEP else -CuriosityShop.TURN_STEP
				)
			end,
		})
		Kit.place(sealHolder, rect)
		sealHolder.ZIndex = 26
		if index == 2 then
			sealHolder.Rotation = 180 -- the same inked arrow, pointing the other way
		end
		table.insert(turnSeals, sealHolder)
	end

	-- The catalog page -------------------------------------------------------------------------------
	local page = Shapes.new({
		kind = "panel",
		material = "paper",
		parent = holder,
		size = UDim2.fromOffset(l.detail.w, l.detail.h),
		position = UDim2.fromOffset(l.detail.x, l.detail.y),
		name = "CatalogPage",
		plate = "m",
		padding = 16,
		zIndex = 21,
	})
	local pageKicker = Type.label({
		parent = page.content,
		text = "",
		role = Theme.type.kicker,
		size = px(14),
		color = Theme.text.onPaperSecondary,
		box = UDim2.new(1, -150, 0, px(18)),
		name = "Kicker",
	})
	local pageName = Type.label({
		parent = page.content,
		text = "",
		role = Theme.type.screen,
		size = px(if l.compact then 22 else 28),
		color = Theme.text.onPaper,
		box = UDim2.new(1, -150, 0, px(34)),
		position = UDim2.fromOffset(0, px(18) + 4),
		name = "LookName",
		scaled = true,
	})
	local pageNote = Type.label({
		parent = page.content,
		text = "",
		role = Theme.type.body,
		size = px(if l.compact then 16 else 19),
		color = Theme.text.onPaper,
		wrap = true,
		box = UDim2.new(1, 0, 0, px(48)),
		position = UDim2.fromOffset(0, px(18) + px(34) + 10),
		name = "Note",
	})
	local priceRow = blank(page.content, "Price", 4)
	priceRow.Size = UDim2.new(1, 0, 0, px(30))
	priceRow.Position = UDim2.new(0, 0, 1, -(l.action.h + 16 + px(30) + 8))
	Type.label({
		parent = priceRow,
		text = "Price",
		role = Theme.type.hudLabel,
		size = px(14),
		color = Theme.text.onPaperSecondary,
		box = UDim2.new(0, px(56), 1, 0),
		alignY = Enum.TextYAlignment.Center,
	})
	local priceLine = Type.label({
		parent = priceRow,
		text = "",
		role = Theme.type.caption,
		size = px(15),
		color = Theme.text.onPaperMuted,
		box = UDim2.new(1, -px(64), 1, 0),
		position = UDim2.fromOffset(px(64), 0),
		alignY = Enum.TextYAlignment.Center,
		name = "Placeholder",
	})
	local stampSlot = blank(page.content, "StampSlot", 6)
	stampSlot.Size = UDim2.fromOffset(140, 40)
	stampSlot.AnchorPoint = Vector2.new(1, 0)
	stampSlot.Position = UDim2.new(1, -4, 0, 6)
	local purchase = Controls.button({
		parent = holder,
		text = StoreView.NOT_AVAILABLE,
		style = "paper",
		small = true,
		size = UDim2.fromOffset(l.action.w, l.action.h),
		position = UDim2.fromOffset(l.action.x, l.action.y),
		name = "Purchase",
		onClick = function()
			-- Never a purchase: the prototype has no product and no purchase path.
			Pieces.toast(root, "warning", StoreView.NOT_AVAILABLE)
		end,
	})
	purchase.holder.ZIndex = 24
	purchase.setEnabled(false)

	-- The shelf ---------------------------------------------------------------------------------------
	local shelf = blank(holder, "Shelf", 21)
	Kit.place(shelf, l.shelf)
	local rod = Instance.new("Frame")
	rod.Name = "Rod"
	rod.BorderSizePixel = 0
	rod.BackgroundColor3 = Theme.palette.candleDeep
	rod.Size = UDim2.new(1, 0, 0, 8)
	rod.ZIndex = 22
	rod:SetAttribute("TempArt", "shelfRod")
	local rodCorner = Instance.new("UICorner")
	rodCorner.CornerRadius = UDim.new(1, 0)
	rodCorner.Parent = rod
	rod.Parent = shelf
	local rail = Instance.new("ScrollingFrame")
	rail.Name = "Tags"
	rail.BackgroundTransparency = 1
	rail.BorderSizePixel = 0
	rail.Position = UDim2.fromOffset(0, 4)
	rail.Size = UDim2.new(1, 0, 1, -4)
	rail.CanvasSize = UDim2.new()
	-- Tags hang in a row above the page, or in a column beside it on short canvases.
	local row = l.shelfAxis == "x"
	rail.AutomaticCanvasSize = if row then Enum.AutomaticSize.X else Enum.AutomaticSize.Y
	rail.ScrollingDirection = if row then Enum.ScrollingDirection.X else Enum.ScrollingDirection.Y
	rail.ScrollBarThickness = 4
	rail.ScrollBarImageColor3 = Theme.text.onNightSecondary
	rail.Selectable = false
	rail.ZIndex = 22
	rail.Parent = shelf
	local railPad = Instance.new("UIPadding")
	railPad.PaddingLeft = UDim.new(0, 12)
	railPad.PaddingRight = UDim.new(0, 12)
	railPad.Parent = rail
	Pieces.list(
		rail,
		if row then 18 else 8,
		row,
		if row then Enum.HorizontalAlignment.Left else Enum.HorizontalAlignment.Center
	).VerticalAlignment =
		Enum.VerticalAlignment.Top

	local marks: { [string]: Frame } = {}
	local selected: string? = nil

	local stamp: Frame? = nil
	local function previewLook(item: StoreView.Item)
		selected = item.id
		for id, mark in marks do
			mark.Visible = id == item.id
		end
		local m = StoreView.mirror(item, locker)
		mirrorKicker.Text = string.upper(m.kicker)
		local category = ""
		for _, c in view.categories do
			if c.id == item.category then
				category = c.label
			end
		end
		pageKicker.Text = string.upper(category .. " · " .. item.tag)
		pageName.Text = item.displayName
		pageNote.Text = if item.monsterName
			then item.monsterName .. " · " .. item.note
			else item.note
		priceLine.Text = item.price.text
		purchase.setText(item.purchase.label)
		purchase.setEnabled(item.purchase.enabled) -- always false in the prototype
		if stamp then
			stamp:Destroy()
		end
		stamp = Pieces.stamp({
			parent = stampSlot,
			text = item.stateLabel,
			tone = if item.state == "equipped"
				then "success"
				elseif item.state == "owned" then "candle"
				else "ink",
			size = px(15),
			tilt = -6,
			icon = if item.state == "equipped"
				then "check"
				elseif item.state == "locked" then "lock"
				else nil,
			position = UDim2.fromScale(1, 0),
			anchor = Vector2.new(1, 0),
			name = "Stamp",
		})
		if item.kind == "skin" and item.monster then
			local shown = mirror.show(item.monster, item.id)
			missing.Visible = not shown
			if m.currentSkin then
				insetView.show(item.monster, m.currentSkin)
			end
			insetCaption.Text = m.compare
			inset.holder.Visible = m.currentSkin ~= nil
		else
			missing.Visible = false
			inset.holder.Visible = false
		end
	end

	local start: GuiObject? = nil
	local first: StoreView.Item? = StoreView.initial(view, locker)
	local order = 0
	for _, category in view.categories do
		for _, item in category.items do
			order += 1
			local tilt = if reduced then 0 else TAG_TILTS[(order - 1) % #TAG_TILTS + 1]
			local slot = Instance.new("Frame")
			slot.Name = item.id
			slot.BackgroundTransparency = 1
			slot.Size = UDim2.fromOffset(l.tag.w, l.tag.h + 16)
			slot.LayoutOrder = order
			slot.ZIndex = 22
			slot.Parent = rail
			-- The tag's string from the rod (TEMP until the authored tag art exists).
			local string_ = Instance.new("Frame")
			string_.Name = "String"
			string_.BorderSizePixel = 0
			string_.BackgroundColor3 = Theme.palette.paperLine
			string_.AnchorPoint = Vector2.new(0.5, 0)
			string_.Position = UDim2.fromScale(0.5, 0)
			string_.Size = UDim2.fromOffset(2, 20)
			string_.ZIndex = 22
			string_:SetAttribute("TempArt", "tagString")
			string_.Parent = slot
			local tag = Shapes.new({
				kind = "slip",
				material = if item.state == "locked" or item.state == "unavailable"
					then "paperShade"
					else "paperRaised",
				parent = slot,
				size = UDim2.fromOffset(l.tag.w, l.tag.h - 4),
				position = UDim2.new(0.5, 0, 0, 18),
				anchor = Vector2.new(0.5, 0),
				name = "Tag",
				plate = "s",
				padding = 8,
				tilt = tilt,
				zIndex = 23,
			})
			Type.label({
				parent = tag.content,
				text = item.tag,
				role = Theme.type.kicker,
				size = px(13),
				color = Theme.text.onPaperSecondary,
				box = UDim2.new(1, 0, 0, px(16)),
				name = "Number",
			})
			if item.kind == "skin" and item.monster then
				local portraitH = math.floor(l.tag.h * 0.5)
				local portrait =
					Pieces.portrait(tag.content, item.monster, UDim2.new(1, 0, 0, portraitH), -18)
				portrait.Position = UDim2.fromOffset(0, px(16) + 2)
				portrait.ZIndex = 24
			end
			Type.label({
				parent = tag.content,
				text = item.displayName,
				role = Theme.type.caption,
				size = px(14),
				color = Theme.text.onPaper,
				align = Enum.TextXAlignment.Center,
				wrap = true,
				box = UDim2.new(1, 0, 0, px(36)),
				position = UDim2.new(0, 0, 1, -(px(36) + px(18))),
				name = "Name",
			})
			Type.label({
				parent = tag.content,
				text = string.upper(item.stateLabel),
				role = Theme.type.hudLabel,
				size = px(13),
				color = if item.state == "equipped"
					then Theme.palette.mossInk
					else Theme.text.onPaperMuted,
				align = Enum.TextXAlignment.Center,
				box = UDim2.new(1, 0, 0, px(16)),
				position = UDim2.new(0, 0, 1, -px(16)),
				name = "State",
			})
			-- The previewed tag's candle underline.
			local mark = Instance.new("Frame")
			mark.Name = "PreviewMark"
			mark.BorderSizePixel = 0
			mark.BackgroundColor3 = Theme.state.focus
			mark.AnchorPoint = Vector2.new(0.5, 1)
			mark.Position = UDim2.fromScale(0.5, 1)
			mark.Size = UDim2.new(0.6, 0, 0, 4)
			mark.Visible = false
			mark.ZIndex = 24
			mark:SetAttribute("TempArt", "previewMark")
			mark.Parent = slot
			marks[item.id] = mark
			local hit = Instance.new("TextButton")
			hit.Name = "Preview"
			hit.Text = ""
			hit.BackgroundTransparency = 1
			hit.Size = UDim2.fromScale(1, 1)
			hit.ZIndex = 26
			hit.Parent = slot
			Focus.prepare(hit)
			Feel.wire({ hit = hit, holder = tag.holder, shape = tag, straighten = true })
			-- Previewing only: focus and a tap show the look in the mirror; nothing is saved.
			table.insert(
				connections,
				hit.Activated:Connect(function()
					previewLook(item)
				end)
			)
			table.insert(
				connections,
				hit.SelectionGained:Connect(function()
					if selected ~= item.id then
						previewLook(item)
					end
				end)
			)
			if not start or (first and first.id == item.id) then
				start = hit
			end
		end
	end

	if view.note then
		Type.label({
			parent = shelf,
			text = view.note,
			role = Theme.type.note,
			size = px(22),
			color = Theme.text.onNightSecondary,
			box = UDim2.fromScale(1, 1),
			align = Enum.TextXAlignment.Center,
			name = "Empty",
			zIndex = 23,
		})
	end

	if first then
		previewLook(first)
	else
		pageName.Text = "Nothing on the shelves"
		pageNote.Text = view.note or ""
		priceLine.Text = StoreView.PRICE_PLACEHOLDER
		mirrorKicker.Text = ""
		inset.holder.Visible = false
	end

	-- Controller and keyboard: LB / RB (and Q / E) turn the look while the shop is open.
	ContextActionService:BindActionAtPriority(
		TURN_ACTION,
		function(_, inputState: Enum.UserInputState, input: InputObject)
			if inputState ~= Enum.UserInputState.Begin then
				return Enum.ContextActionResult.Pass
			end
			local left = input.KeyCode == Enum.KeyCode.ButtonL1 or input.KeyCode == Enum.KeyCode.Q
			mirror.turn(if left then CuriosityShop.TURN_STEP else -CuriosityShop.TURN_STEP)
			return Enum.ContextActionResult.Sink
		end,
		false,
		Enum.ContextActionPriority.High.Value,
		Enum.KeyCode.ButtonL1,
		Enum.KeyCode.ButtonR1,
		Enum.KeyCode.Q,
		Enum.KeyCode.E
	)

	-- Focus contract STORE-01: the shelf first, the mirror to its left, the action under it.
	local railFocus = start
	local looksTab: Controls.Button? = nil
	local coinsTab: Controls.Button? = nil
	local function applyLooksFocus()
		Focus.apply("STORE-01", {
			looksTab = if looksTab then looksTab.button else nil,
			coinsTab = if coinsTab then coinsTab.button else nil,
			close = close,
			shelf = rail,
			mirror = drag,
			action = purchase.button,
		})
		if railFocus then
			-- The group's container is not itself selectable: its links lead out of the tags.
			railFocus.NextSelectionUp = close
			railFocus.NextSelectionLeft = drag
			railFocus.NextSelectionDown = purchase.button
			drag.NextSelectionRight = railFocus
			close.NextSelectionDown = railFocus
			purchase.button.NextSelectionUp = railFocus
		end
	end
	applyLooksFocus()

	-- The Coins tab (only while the server says store.coins): the Looks / Coins tabs in the
	-- header, and the Coins page over the shop's body. Looks stays the opening tab.
	local coinsPanel: CoinShopPanel.Panel? = nil
	if withCoins and l.tabs and hooks then
		local lookNodes: { GuiObject } = { mirrorShape.holder, page.holder, purchase.holder, shelf }
		for _, seal in turnSeals do
			table.insert(lookNodes, seal)
		end
		local tabsRect = l.tabs
		local tabW = math.floor((tabsRect.w - 8) / 2)
		local function tab(text: string, index: number, name: string): Controls.Button
			local button = Controls.button({
				parent = holder,
				text = text,
				style = "quiet",
				small = true,
				size = UDim2.fromOffset(tabW, tabsRect.h),
				name = name,
				onClick = function() end,
			})
			Kit.place(button.holder, {
				x = tabsRect.x + (index - 1) * (tabW + 8),
				y = tabsRect.y,
				w = tabW,
				h = tabsRect.h,
			})
			button.holder.ZIndex = 23
			return button
		end
		local looks = tab("Looks", 1, "TabLooks")
		local coins = tab("Coins", 2, "TabCoins")
		looksTab, coinsTab = looks, coins
		local panel =
			CoinShopPanel.mount(holder, CoinShopView.layout(canvas, l.body), coinsView, s, hooks)
		coinsPanel = panel
		panel.setVisible(false)
		local function showCoins(on: boolean)
			for _, node in lookNodes do
				node.Visible = not on
			end
			panel.setVisible(on)
			looks.setStyle(if on then "quiet" else "candle")
			coins.setStyle(if on then "candle" else "quiet")
			if on then
				Focus.apply("STORE-02", {
					looksTab = looks.button,
					coinsTab = coins.button,
					close = close,
					packs = panel.rail,
				})
				if panel.start then
					close.NextSelectionDown = panel.start
					Focus.start(panel.start)
				end
			else
				applyLooksFocus()
				if railFocus then
					Focus.start(railFocus)
				end
			end
		end
		Controls.onActivated(looks.button, function()
			showCoins(false)
		end)
		Controls.onActivated(coins.button, function()
			showCoins(true)
		end)
		showCoins(false)
	end

	local function destroy()
		if coinsPanel then
			coinsPanel.destroy()
		end
		ContextActionService:UnbindAction(TURN_ACTION)
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		mirror.destroy()
		insetView.destroy()
		for _, seal in turnSeals do
			seal:Destroy()
		end
		if holder.Parent then
			holder:Destroy()
		end
	end
	holder.Destroying:Once(function()
		ContextActionService:UnbindAction(TURN_ACTION)
		for _, connection in connections do
			connection:Disconnect()
		end
	end)

	return { holder = holder, start = start, destroy = destroy }
end

return CuriosityShop
