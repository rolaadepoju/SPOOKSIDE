--!strict
-- The Curiosity Shop v2 (docs/design/SHOP_PRESENTATION_V2.md incl. its "Lead review"; slices A
-- landing shell and B Coins): a lit 3D room with the thing you can buy as the picture, and a small,
-- quiet paper layer over it.
--
--   Scene    Presentation/Shop/ShopScenePresenter in a full-bleed ViewportFrame (the hero object,
--            the tray of five packs, the Vampire on the stage when the dev gate is open).
--   Paper    a SMALL category rail (lead review 1: never heavy), ONE paper slip (name + Coins, no
--            price: lead review 2), ONE perforated ticket (the official Robux glyph, the Robux
--            number alone, and the wax-seal BUY), a calm paper note, and a coming-soon sign for the
--            categories that are not for sale yet.
--   Words    from UX/ShopSceneView over the server's Hub view. No Coins-per-Robux arithmetic and
--            no product id is drawn; the BUY ticket buys the Tile the purchase backend built.
--   Buy      Screens/Hub/ShopPurchase (the same rules as the internal table tester): Coins are
--            confirmed only by the server's push or a published balance above the baseline. The
--            beat then plays: the pack reacts, a few coins jump, a paper receipt stamps PAID, the
--            balance counts up. A cancel or failure is one calm paper note.
--   Phone    ShopSceneView.layout's phone composition: the hero object stays, the rail becomes a
--            scrolling strip with a visible "more" nib, and one large ticket sits along the bottom.
--   Pad      Controller: SHOP-01 (UX/SliceFocusMaps): rail, tray, ticket; B steps back one level
--            (`Shop.back`) and closes from the rail. Reduced Motion: instant swaps, no camera move,
--            the same final state.
--
-- The old Coins table (Screens/Hub/CoinShopPanel inside Screens/Hub/CuriosityShop) is an internal
-- tester only: it opens in Studio when Workspace attribute DevStoreTable = true (`devTable`).
-- Nothing here is per-frame work: tweens and events only.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UX = Shared:WaitForChild("UX")
local CoinShopView = require(UX:WaitForChild("CoinShopView"))
local ShopKitContract = require(UX:WaitForChild("ShopKitContract"))
local ShopSceneView = require(UX:WaitForChild("ShopSceneView"))
local UiLayout = require(UX:WaitForChild("UiLayout"))
local DevTestGate = require(Shared:WaitForChild("Flags"):WaitForChild("DevTestGate"))

local UI = script.Parent.Parent.Parent
local Theme = require(UI.Theme)
local Kit = require(UI.Kit)
local Ink = UI:WaitForChild("Ink")
local Shapes = require(Ink.Shapes)
local Controls = require(Ink.Controls)
local Icons = require(Ink.Icons)
local Pieces = require(Ink.Pieces)
local Type = require(Ink.Type)
local Focus = require(Ink.Focus)
local Feel = require(Ink.Feel)
local Motion = require(Ink.Motion)
local Presentation = UI.Parent:WaitForChild("Presentation")
local AudioPlayer = require(Presentation:WaitForChild("Audio"):WaitForChild("AudioPlayer"))
local ShopScenePresenter =
	require(Presentation:WaitForChild("Shop"):WaitForChild("ShopScenePresenter"))
local ShopPurchase = require(script.Parent.ShopPurchase)

local ShopV2 = {}

-- The internal table tester's switch (Studio only): Workspace attribute DevStoreTable.
ShopV2.DEV_TABLE_ATTRIBUTE = "DevStoreTable"
ShopV2.NOTE_SECONDS = 6
ShopV2.RECEIPT_SECONDS = 1.1

local TAG_TILTS = { -2.2, 1.6, -1.1, 2.4, -1.7, 1.2, -0.8, 1.9 }
local SLIP_LEAN = -1.4

export type Shop = {
	holder: Frame,
	start: GuiObject?,
	-- Steps back one level for a controller (ticket, tray, rail); false: nothing to step, close.
	back: () -> boolean,
	destroy: () -> (),
}

-- Whether the internal Coins table tester replaces the shop (Studio only, never for players).
function ShopV2.devTable(): boolean
	local ok, on = pcall(function()
		return RunService:IsStudio() and workspace:GetAttribute(ShopV2.DEV_TABLE_ATTRIBUTE) == true
	end)
	return ok and on == true
end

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

local function place(object: GuiObject, rect: UiLayout.Rect)
	Kit.place(object, rect)
end

-- The Roblox chat window fades in over the top-left on hover and covered the category rail (Studio
-- review): while the full-screen shop is open it is hidden, then restored exactly once.
local function hideChatWindow(): () -> ()
	local config = TextChatService:FindFirstChildOfClass("ChatWindowConfiguration")
	if not config or not config.Enabled then
		return function() end
	end
	config.Enabled = false
	local restored = false
	return function()
		if not restored then
			restored = true
			config.Enabled = true
		end
	end
end

-- Opens the shop over `root` (the Hub canvas). `state` is the Hub view; `onClose` runs on the close
-- seal (Books returns to the Locker). `hooks` are the purchase flow's (Books supplies them).
function ShopV2.open(
	root: Frame,
	state: { [string]: any }?,
	onClose: () -> (),
	hooks: ShopPurchase.Hooks
): Shop
	local view = ShopSceneView.build(state, { vampire = DevTestGate.vampireTest() })
	local st = ShopSceneView.initial()
	local reduced = Motion.reduced()
	local first = Kit.canvas(root)

	local restoreChat = hideChatWindow()
	local holder = Instance.new("Frame")
	holder.Name = "ShopV2"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromScale(1, 1)
	holder.ZIndex = 20
	holder.Parent = root
	Kit.backdrop(holder, 0).ZIndex = 20

	-- The 3D room. Without it (a failed build) the plain night backdrop stays and the paper layer
	-- still works.
	local scene = ShopScenePresenter.new({
		parent = holder,
		zIndex = 21,
		phone = ShopSceneView.isPhone(first),
		reduced = reduced,
		flash = Motion.flashAllowed(),
		hero = ShopSceneView.hero(view, st),
	})
	local frame: ShopSceneView.KitFrame? = if scene then scene.frame() else nil

	-- The purchase flow's state, drawn by `render`.
	local purchase: ShopPurchase.Controller? = nil
	local displayed: number? = view.balance
	local noteUntil = 0
	local alive = true

	-- Handles of the paper layer; rebuilt whenever the canvas changes.
	type Paper = {
		layer: Frame,
		layout: ShopSceneView.Layout,
		px: (number) -> number,
		tags: { [string]: { shape: Shapes.Shape, dot: Frame, hit: TextButton, order: number } },
		rail: ScrollingFrame,
		moreRight: Frame?,
		moreLeft: Frame?,
		slip: Shapes.Shape,
		slipKicker: TextLabel,
		slipName: TextLabel,
		slipCoins: Frame,
		slipCoinsText: TextLabel,
		slipLine: TextLabel,
		slipStamp: Frame,
		ticket: Shapes.Shape?,
		ticketHit: TextButton?,
		priceLabel: TextLabel?,
		sealShape: Shapes.Shape?,
		sealLabel: TextLabel?,
		trayGroup: Frame,
		slots: { TextButton },
		marks: { Frame },
		sign: Shapes.Shape,
		signTitle: TextLabel,
		signLine: TextLabel,
		note: Shapes.Shape,
		noteLabel: TextLabel,
		balanceLabel: TextLabel?,
		close: TextButton,
	}
	local paper: Paper? = nil

	local function packTile(id: string): CoinShopView.Tile?
		return ShopSceneView.tile(view, id)
	end

	-- Controller focus links: the contract's rail, tray and ticket (SHOP-01).
	local function wireFocus()
		local p = paper
		if not p then
			return
		end
		local activeHit: GuiObject? = nil
		local lastHit: GuiObject? = nil
		for _, category in view.categories do
			local entry = p.tags[category.id]
			if entry then
				lastHit = entry.hit
				if category.id == st.category then
					activeHit = entry.hit
				end
			end
		end
		local trayOn = ShopSceneView.hero(view, st).tray
		local slot: GuiObject? = nil
		for index, id in ShopKitContract.PACK_ORDER do
			if id == st.pack then
				slot = p.slots[index]
			end
		end
		local ticketHit = p.ticketHit
		local ticketOn = ticketHit ~= nil and p.ticket ~= nil and p.ticket.holder.Visible
		Focus.apply("SHOP-01", {
			rail = p.rail,
			tray = if trayOn then p.trayGroup else nil,
			ticket = if ticketOn then ticketHit else nil,
			close = p.close,
		})
		-- The groups' containers are not themselves selectable: their links lead out of the tags
		-- and slots (the engine only follows a link set on a selectable child).
		local down: GuiObject? = if trayOn then slot else if ticketOn then ticketHit else nil
		for _, entry in p.tags do
			entry.hit.NextSelectionDown = down
			entry.hit.NextSelectionUp = nil
			entry.hit.NextSelectionRight = nil
		end
		if lastHit then
			lastHit.NextSelectionRight = p.close
		end
		p.close.NextSelectionLeft = lastHit
		p.close.NextSelectionDown = if ticketOn then ticketHit else nil
		for _, button in p.slots do
			button.NextSelectionUp = activeHit
			button.NextSelectionDown = if ticketOn then ticketHit else nil
		end
		if ticketHit then
			ticketHit.NextSelectionUp = if trayOn then slot else activeHit
			ticketHit.NextSelectionLeft = nil
			ticketHit.NextSelectionRight = nil
		end
	end

	-- Dynamic content ------------------------------------------------------------------------------
	local function restyleTags(animate: boolean)
		local p = paper
		if not p then
			return
		end
		for id, entry in p.tags do
			local active = id == st.category
			entry.shape.setMaterial(if active then "candle" else "paperRaised")
			entry.dot.Visible = active
			local holder_ = entry.shape.holder
			local lean = if active or reduced
				then 0
				else TAG_TILTS[(entry.order - 1) % #TAG_TILTS + 1]
			if animate and active then
				-- A tag lifts level and gets its wax dot (STAMP_HIT).
				holder_.Rotation = lean
				Motion.stamp(entry.dot)
			else
				holder_.Rotation = lean
			end
			holder_.Position = UDim2.new(0.5, 0, 0, if active then 0 else 6)
		end
	end

	local function slipTexts()
		local p = paper
		if not p then
			return
		end
		local slip = ShopSceneView.slip(view, st)
		p.slip.holder.Visible = slip ~= nil
		if not slip then
			return
		end
		p.slipKicker.Text = slip.kicker
		p.slipName.Text = slip.name
		p.slipCoins.Visible = slip.coinsText ~= nil
		p.slipCoinsText.Text = slip.coinsText or ""
		p.slipLine.Text = slip.line
		p.slipStamp.Visible = slip.stamp ~= nil
		for _, child in p.slipStamp:GetChildren() do
			child:Destroy()
		end
		if slip.stamp then
			Pieces.stamp({
				parent = p.slipStamp,
				text = slip.stamp,
				tone = "ink",
				size = p.px(13),
				tilt = -6,
				position = UDim2.fromScale(1, 0),
				anchor = Vector2.new(1, 0),
				name = "State",
			})
		end
	end

	local function ticketTexts()
		local p = paper
		if not p or not p.ticket then
			return
		end
		local flow = if purchase then purchase.flow() else CoinShopView.idle()
		local ticket = ShopSceneView.ticket(view, st, flow)
		p.ticket.holder.Visible = ticket ~= nil
		if p.ticketHit then
			p.ticketHit.Selectable = ticket ~= nil
		end
		if not ticket then
			return
		end
		if p.priceLabel then
			p.priceLabel.Text = ticket.glyph .. " " .. ticket.priceText
		end
		if p.sealLabel then
			p.sealLabel.Text = ticket.label
		end
		if p.sealShape then
			p.sealShape.setMaterial(if ticket.state == "ready" then "candle" else "paperShade")
		end
	end

	local function noteTexts()
		local p = paper
		if not p then
			return
		end
		local flow = if purchase then purchase.flow() else CoinShopView.idle()
		local note = ShopSceneView.note(flow, if purchase then purchase.waited() else 0)
		-- The receipt slip carries the thanks; the note is for the wait and the calm lines.
		local show = note.kind == "wait" or (note.kind == "calm" and os.clock() < noteUntil)
		p.note.holder.Visible = show
		p.noteLabel.Text = note.text
	end

	local function signTexts()
		local p = paper
		if not p then
			return
		end
		local sign = ShopSceneView.sign(view, st)
		p.sign.holder.Visible = sign ~= nil
		if sign then
			p.signTitle.Text = sign.title
			p.signLine.Text = sign.line
		end
	end

	local function trayTexts()
		local p = paper
		if not p then
			return
		end
		local hero = ShopSceneView.hero(view, st)
		p.trayGroup.Visible = hero.tray
		for index, id in ShopKitContract.PACK_ORDER do
			p.marks[index].Visible = hero.tray and id == st.pack
			p.slots[index].Selectable = hero.tray
		end
	end

	local function render()
		slipTexts()
		ticketTexts()
		noteTexts()
		signTexts()
		trayTexts()
		wireFocus()
	end

	-- A new slip drops: the old one lifts and tilts away (PAPER_LIFT = PAPER_SETTLE backwards),
	-- the new one settles (PAPER_SETTLE).
	local function swapSlip()
		local p = paper
		if not p then
			return
		end
		local node = p.slip.holder
		if reduced then
			slipTexts()
			node.Rotation = SLIP_LEAN
			return
		end
		local rest = node.Position
		Motion.tween(node, 0.1, {
			Position = rest - UDim2.fromOffset(0, 18),
			Rotation = SLIP_LEAN + 7,
		}, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.delay(0.1, function()
			if not (alive and node.Parent) then
				return
			end
			node.Position = rest
			slipTexts()
			-- paperSettle shows the node: a category with no slip (a coming-soon sign) keeps it
			-- hidden (Studio review: the Featured slip lingered over the Monsters sign).
			if node.Visible then
				Motion.paperSettle(node, SLIP_LEAN)
			end
		end)
	end

	local function show(animate: boolean)
		if scene then
			scene.show(ShopSceneView.hero(view, st), animate)
		end
	end

	local function chooseCategory(id: ShopSceneView.CategoryId)
		local next = ShopSceneView.selectCategory(view, st, id)
		if next == st then
			return
		end
		st = next
		AudioPlayer.play("UI_Tab")
		restyleTags(true)
		render()
		swapSlip()
		show(true)
		local p = paper
		if p and p.layout.phone then
			local entry = p.tags[id]
			if entry then
				-- The active tag centres on the strip (the strip's tags run off both edges).
				local holder_ = entry.shape.holder.Parent :: GuiObject
				local target = holder_.AbsolutePosition.X
					- p.rail.AbsolutePosition.X
					+ p.rail.CanvasPosition.X
					+ holder_.AbsoluteSize.X / 2
					- p.rail.AbsoluteSize.X / 2
				Motion.tween(p.rail, 0.2, { CanvasPosition = Vector2.new(math.max(target, 0), 0) })
			end
		end
	end

	local function choosePack(id: string)
		local next = ShopSceneView.selectPack(view, st, id)
		if next == st then
			return
		end
		st = next
		AudioPlayer.play("UI_Press_Secondary")
		render()
		swapSlip()
		show(true)
	end

	-- The receipt: a small slip drops, PAID is stamped on it, then it lifts away.
	local function showReceipt(text: string)
		local p = paper
		if not p then
			return
		end
		local l = p.layout
		local rect = {
			x = l.note.x,
			y = l.note.y,
			w = l.note.w,
			h = math.max(l.note.h, p.px(56)),
		}
		local slip = Shapes.new({
			kind = "slip",
			material = "paperRaised",
			parent = p.layer,
			size = UDim2.fromOffset(rect.w, rect.h),
			position = UDim2.fromOffset(rect.x, rect.y),
			name = "Receipt",
			plate = "s",
			padding = 8,
			zIndex = 30,
		})
		Type.label({
			parent = slip.content,
			text = "Receipt · " .. text,
			role = Theme.type.caption,
			size = p.px(16),
			color = Theme.text.onPaper,
			box = UDim2.new(1, -p.px(90), 1, 0),
			name = "Line",
			zIndex = 31,
		})
		local slot = blank(slip.content, "StampSlot", 32)
		slot.Size = UDim2.fromOffset(p.px(86), p.px(34))
		slot.AnchorPoint = Vector2.new(1, 0.5)
		slot.Position = UDim2.fromScale(1, 0.5)
		local node = slip.holder
		local rest = node.Position
		Motion.paperSettle(node, 1.5, 0, function()
			if not alive then
				return
			end
			-- STAMP_HIT: the PAID stamp lands (ink snap, crooked).
			Pieces.stamp({
				parent = slot,
				text = ShopSceneView.PAID,
				tone = "success",
				size = p.px(15),
				tilt = -7,
				position = UDim2.fromScale(1, 0.5),
				anchor = Vector2.new(1, 0.5),
				name = "Paid",
			})
		end)
		task.delay(ShopV2.RECEIPT_SECONDS, function()
			if not (alive and node.Parent) then
				return
			end
			-- PAPER_LIFT: it lifts away.
			Motion.tween(
				node,
				0.16,
				{ Position = rest - UDim2.fromOffset(0, 30) },
				Enum.EasingStyle.Quad,
				Enum.EasingDirection.In
			)
			task.delay(0.18, function()
				node:Destroy()
			end)
		end)
	end

	-- The balance counts up in the same beat as the stamp.
	local function countBalance()
		local p = paper
		if not (p and p.balanceLabel) then
			return
		end
		local label = p.balanceLabel
		local function to(target: number?)
			if typeof(target) ~= "number" or not displayed or target <= displayed then
				return
			end
			local from = displayed
			displayed = target
			Motion.count(label, from, target, Pieces.number)
			local node = label.Parent
			if node and node:IsA("GuiObject") then
				Motion.squash(node) -- LIGHT_BOUNCE
			end
		end
		to(if purchase then purchase.balance() else nil)
		task.delay(1.4, function()
			if not alive then
				return
			end
			-- The published balance can land a moment after the push.
			local latest = hooks.state()
			local profile = if latest then latest.profile else nil
			if typeof(profile) == "table" then
				to(profile.coins)
			end
		end)
	end

	local function onFlow(prev: CoinShopView.Flow, next: CoinShopView.Flow)
		if not alive then
			return
		end
		local beat = ShopSceneView.beat(prev, next)
		if beat == "confirm" then
			noteUntil = 0
			render()
			AudioPlayer.play("UI_Success")
			if scene then
				scene.confirm()
			end
			local coins = ShopSceneView.receipt(next)
			showReceipt(if coins then "+" .. coins else "Coins added")
			countBalance()
			-- The ticket re-arms (CANDLE_WAKE) once the receipt has lifted.
			task.delay(ShopV2.RECEIPT_SECONDS + 0.2, function()
				local p = paper
				if alive and p and p.ticket then
					local rim = p.ticket.face:FindFirstChildOfClass("UIStroke")
					if rim then
						Motion.candleWake(p.ticket.holder, rim, rim.Color)
					end
				end
			end)
			return
		end
		if next.phase == "waiting" then
			-- The words soften after a while (the state does not change).
			task.delay(CoinShopView.SLOW_SECONDS + 0.5, function()
				if alive then
					render()
				end
			end)
		end
		if beat == "knock" then
			noteUntil = os.clock() + ShopV2.NOTE_SECONDS
			AudioPlayer.play("UI_Back")
			if scene then
				scene.knock()
			end
			task.delay(ShopV2.NOTE_SECONDS, function()
				if alive then
					render()
				end
			end)
		end
		render()
	end

	-- The paper layer -----------------------------------------------------------------------------------
	local function build(c: UiLayout.Canvas)
		local previous = paper
		if previous then
			previous.layer:Destroy()
		end
		local l = ShopSceneView.layout(c, view, frame)
		if scene then
			scene.setPhone(l.phone)
		end
		local function px(size: number): number
			return UiLayout.readablePx(size, c.s)
		end
		local layer = blank(holder, "Paper", 24)
		local tagsByCategory: { [string]: { shape: Shapes.Shape, dot: Frame, hit: TextButton, order: number } } =
			{}

		-- Rail: small, quiet; on a phone a strip that scrolls with a visible "more" nib.
		local rail = Instance.new("ScrollingFrame")
		rail.Name = "Rail"
		rail.BackgroundTransparency = 1
		rail.BorderSizePixel = 0
		rail.CanvasSize = UDim2.new()
		rail.AutomaticCanvasSize = Enum.AutomaticSize.X
		rail.ScrollingDirection = Enum.ScrollingDirection.X
		rail.ScrollBarThickness = 0
		rail.Selectable = false
		rail.ClipsDescendants = true
		rail.ZIndex = 25
		place(rail, l.rail)
		rail.Parent = layer
		local railPad = Instance.new("UIPadding")
		railPad.PaddingLeft = UDim.new(0, 4)
		railPad.PaddingRight = UDim.new(0, 28)
		railPad.Parent = rail
		Pieces.list(rail, 8, true, Enum.HorizontalAlignment.Left).VerticalAlignment =
			Enum.VerticalAlignment.Center

		local order = 0
		for _, category in view.categories do
			order += 1
			local slot = Instance.new("Frame")
			slot.Name = category.id
			slot.BackgroundTransparency = 1
			slot.Size = UDim2.fromOffset(ShopSceneView.tagWidth(category.label, c), l.tagH + 8)
			slot.LayoutOrder = order
			slot.ZIndex = 26
			slot.Parent = rail
			local tag = Shapes.new({
				kind = "slip",
				material = "paperRaised",
				parent = slot,
				size = UDim2.fromOffset(slot.Size.X.Offset, l.tagH),
				position = UDim2.new(0.5, 0, 0, 6),
				anchor = Vector2.new(0.5, 0),
				name = "Tag",
				plate = "s",
				padding = 4,
				zIndex = 27,
			})
			Type.label({
				parent = tag.content,
				text = category.label,
				role = Theme.type.kicker,
				size = px(if l.phone then 16 else 14),
				color = if category.state == "live"
					then Theme.text.onPaper
					else Theme.text.onPaperSecondary,
				align = Enum.TextXAlignment.Center,
				box = UDim2.fromScale(1, 1),
				name = "Word",
				zIndex = 28,
			})
			-- The wax dot on the active tag (TEMP until the authored tag art exists).
			local dot = Instance.new("Frame")
			dot.Name = "WaxDot"
			dot.BorderSizePixel = 0
			dot.BackgroundColor3 = Theme.palette.roseInk
			dot.AnchorPoint = Vector2.new(0.5, 0.5)
			dot.Position = UDim2.fromOffset(8, 6)
			dot.Size = UDim2.fromOffset(9, 9)
			dot.Visible = false
			dot.ZIndex = 29
			dot:SetAttribute("TempArt", "waxDot")
			local dotCorner = Instance.new("UICorner")
			dotCorner.CornerRadius = UDim.new(1, 0)
			dotCorner.Parent = dot
			dot.Parent = tag.holder
			local hit = Instance.new("TextButton")
			hit.Name = "Hit_" .. category.id
			hit.Text = ""
			hit.BackgroundTransparency = 1
			hit.Size = UDim2.fromScale(1, 1)
			hit.ZIndex = 30
			hit.Parent = tag.holder
			Focus.prepare(hit)
			Feel.wire({ hit = hit, holder = tag.holder, shape = tag })
			hit.Activated:Connect(function()
				chooseCategory(category.id)
			end)
			hit.SelectionGained:Connect(function()
				-- Focus previews the shelf; A / tap enters it (docs: the camera starts to dolly).
				chooseCategory(category.id)
				local left = slot.AbsolutePosition.X
					- rail.AbsolutePosition.X
					+ rail.CanvasPosition.X
				local right = left + slot.AbsoluteSize.X
				if left < rail.CanvasPosition.X then
					rail.CanvasPosition = Vector2.new(left, 0)
				elseif right > rail.CanvasPosition.X + rail.AbsoluteSize.X then
					rail.CanvasPosition = Vector2.new(right - rail.AbsoluteSize.X, 0)
				end
			end)
			tagsByCategory[category.id] = { shape = tag, dot = dot, hit = hit, order = order }
		end

		-- The "more" affordance: edge fades with a nib, hidden when there is nothing further.
		local moreRight: Frame? = nil
		local moreLeft: Frame? = nil
		if l.railMore then
			local function edge(name: string, right: boolean): Frame
				local f = Instance.new("Frame")
				f.Name = name
				f.BorderSizePixel = 0
				f.BackgroundColor3 = Theme.palette.deepMoon
				f.BackgroundTransparency = 0.15
				f.AnchorPoint = Vector2.new(if right then 1 else 0, 0)
				f.Position =
					UDim2.fromOffset(if right then l.rail.x + l.rail.w else l.rail.x, l.rail.y)
				f.Size = UDim2.fromOffset(px(34), l.rail.h)
				f.ZIndex = 31
				f:SetAttribute("TempArt", "railMore")
				local gradient = Instance.new("UIGradient")
				gradient.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(if right then 0 else 1, 1),
					NumberSequenceKeypoint.new(if right then 1 else 0, 0.05),
				})
				gradient.Parent = f
				local nib = Icons.new("back", px(20), f, Theme.state.focus)
				nib.AnchorPoint = Vector2.new(0.5, 0.5)
				nib.Position = UDim2.fromScale(if right then 0.7 else 0.3, 0.5)
				if right then
					nib.Rotation = 180
				end
				f.Parent = layer
				return f
			end
			moreRight = edge("MoreRight", true)
			moreLeft = edge("MoreLeft", false)
			local function nibs()
				local range = rail.AbsoluteCanvasSize.X - rail.AbsoluteSize.X
				if moreRight then
					moreRight.Visible = rail.CanvasPosition.X < range - 2
				end
				if moreLeft then
					moreLeft.Visible = rail.CanvasPosition.X > 2
				end
			end
			rail:GetPropertyChangedSignal("CanvasPosition"):Connect(nibs)
			rail:GetPropertyChangedSignal("AbsoluteCanvasSize"):Connect(nibs)
			nibs()
		end

		local closeHolder, close = Controls.seal({
			parent = layer,
			icon = "close",
			size = l.close.w,
			name = "Close",
			onClick = onClose,
		})
		place(closeHolder, l.close)
		closeHolder.ZIndex = 26

		-- The Coins on hand.
		local balancePill = Shapes.new({
			kind = "plaque",
			material = "night",
			parent = layer,
			size = UDim2.fromOffset(l.balance.w, l.balance.h),
			position = UDim2.fromOffset(l.balance.x, l.balance.y),
			name = "Balance",
			plate = "night",
			padding = 4,
			zIndex = 25,
		})
		local balanceLabel: TextLabel? = nil
		if displayed then
			local row, count = Pieces.coins(balancePill.content, displayed, px(20))
			row.AnchorPoint = Vector2.new(0.5, 0.5)
			row.Position = UDim2.fromScale(0.5, 0.5)
			balanceLabel = count
		else
			balancePill.holder.Visible = false
		end

		-- The slip: name + Coins. No price (ONE price per view, on the ticket).
		local slip = Shapes.new({
			kind = "slip",
			material = "paperRaised",
			parent = layer,
			size = UDim2.fromOffset(l.slip.w, l.slip.h),
			position = UDim2.fromOffset(l.slip.x, l.slip.y),
			name = "Slip",
			plate = "m",
			padding = 14,
			tilt = SLIP_LEAN,
			zIndex = 25,
		})
		-- The brass hanger bar (TEMP until the authored slip art exists).
		local hanger = Instance.new("Frame")
		hanger.Name = "Hanger"
		hanger.BorderSizePixel = 0
		hanger.BackgroundColor3 = Theme.palette.candleDeep
		hanger.AnchorPoint = Vector2.new(0.5, 0.5)
		hanger.Position = UDim2.fromScale(0.5, 0)
		hanger.Size = UDim2.new(0.7, 0, 0, 6)
		hanger.ZIndex = 29
		hanger:SetAttribute("TempArt", "slipHanger")
		local hangerCorner = Instance.new("UICorner")
		hangerCorner.CornerRadius = UDim.new(1, 0)
		hangerCorner.Parent = hanger
		hanger.Parent = slip.holder
		local slipKicker = Type.label({
			parent = slip.content,
			text = "",
			role = Theme.type.kicker,
			size = px(13),
			color = Theme.text.onPaperSecondary,
			box = UDim2.new(1, -px(110), 0, px(16)),
			name = "Kicker",
			zIndex = 28,
		})
		local slipName = Type.label({
			parent = slip.content,
			text = "",
			role = Theme.type.screen,
			size = px(if l.compact then 24 else 32),
			color = Theme.text.onPaper,
			box = UDim2.new(1, 0, 0, px(if l.compact then 30 else 40)),
			position = UDim2.fromOffset(0, px(16) + 2),
			name = "Name",
			scaled = true,
			zIndex = 28,
		})
		local coinsY = px(16) + px(if l.compact then 30 else 40) + 6
		local slipCoins = blank(slip.content, "Coins", 28)
		slipCoins.Size = UDim2.new(1, 0, 0, px(26))
		slipCoins.Position = UDim2.fromOffset(0, coinsY)
		local coinIcon = Icons.new("coin", px(22), slipCoins)
		coinIcon.AnchorPoint = Vector2.new(0, 0.5)
		coinIcon.Position = UDim2.fromScale(0, 0.5)
		local slipCoinsText = Type.label({
			parent = slipCoins,
			text = "",
			role = Theme.type.currency,
			size = px(20),
			color = Theme.text.onPaper,
			box = UDim2.new(1, -px(30), 1, 0),
			position = UDim2.fromOffset(px(30), 0),
			name = "Amount",
			zIndex = 29,
		})
		local slipLine = Type.label({
			parent = slip.content,
			text = "",
			role = Theme.type.body,
			size = px(if l.compact then 14 else 16),
			color = Theme.text.onPaperSecondary,
			wrap = true,
			box = UDim2.new(1, 0, 0, px(20)),
			position = UDim2.fromOffset(0, coinsY + px(26) + 6),
			name = "Line",
			zIndex = 28,
		})
		local slipStamp = blank(slip.content, "StampSlot", 30)
		slipStamp.Size = UDim2.fromOffset(px(110), px(34))
		slipStamp.AnchorPoint = Vector2.new(1, 0)
		slipStamp.Position = UDim2.fromScale(1, 0)

		-- The ticket: left stub the price (glyph + number + ROBUX), right stub the wax-seal BUY.
		local ticket = Shapes.new({
			kind = "gateTicket",
			material = "paperRaised",
			parent = layer,
			size = UDim2.fromOffset(l.ticket.w, l.ticket.h),
			position = UDim2.fromOffset(l.ticket.x, l.ticket.y),
			name = "Ticket",
			plate = "m",
			stubFraction = 0.4,
			tilt = 0,
			zIndex = 25,
		})
		local priceBox = blank(ticket.content, "Price", 28)
		priceBox.Size = UDim2.fromScale(0.58, 1)
		local priceLabel = Type.label({
			parent = priceBox,
			text = "",
			role = Theme.type.screen,
			size = px(if l.phone then 34 else 32),
			color = Theme.text.onPaper,
			align = Enum.TextXAlignment.Left,
			box = UDim2.fromScale(1, 0.62),
			position = UDim2.fromScale(0, 0.04),
			name = "Robux",
			scaled = true,
			zIndex = 29,
		})
		Type.label({
			parent = priceBox,
			text = "ROBUX",
			role = Theme.type.kicker,
			size = px(13),
			color = Theme.text.onPaperSecondary,
			box = UDim2.fromScale(1, 0.3),
			position = UDim2.fromScale(0, 0.68),
			name = "Word",
			zIndex = 29,
		})
		local sealSize = math.min(l.ticket.h - px(16), math.floor(l.ticket.w * 0.3))
		local sealShape = Shapes.new({
			kind = "seal",
			material = "candle",
			parent = ticket.content,
			size = UDim2.fromOffset(sealSize, sealSize),
			position = UDim2.new(1, -2, 0.5, 0),
			anchor = Vector2.new(1, 0.5),
			name = "WaxSeal",
			plate = "m",
			zIndex = 29,
		})
		local sealLabel = Type.label({
			parent = sealShape.content,
			text = ShopSceneView.BUY,
			role = Theme.type.button,
			size = px(if l.phone then 24 else 22),
			color = Theme.text.onCandle,
			align = Enum.TextXAlignment.Center,
			box = UDim2.fromScale(1, 1),
			name = "Verb",
			scaled = true,
			zIndex = 31,
		})
		local ticketHit = Instance.new("TextButton")
		ticketHit.Name = "BuyTicket"
		ticketHit.Text = ""
		ticketHit.AutoButtonColor = false
		ticketHit.BackgroundTransparency = 1
		ticketHit.Size = UDim2.fromScale(1, 1)
		ticketHit.ZIndex = 36
		ticketHit.Parent = ticket.holder
		Focus.prepare(ticketHit)
		Feel.wire({
			hit = ticketHit,
			holder = ticket.holder,
			shape = ticket,
			enabled = function()
				local flow = if purchase then purchase.flow() else CoinShopView.idle()
				local t = ShopSceneView.ticket(view, st, flow)
				return t ~= nil and t.enabled
			end,
		})
		ticketHit.Activated:Connect(function()
			local tile = ShopSceneView.buyTile(view, st)
			local flow = if purchase then purchase.flow() else CoinShopView.idle()
			local t = ShopSceneView.ticket(view, st, flow)
			if not (tile and purchase and t and t.enabled) then
				return
			end
			-- STAMP_HIT on press (the wax seal), then the Roblox purchase window follows.
			Motion.stamp(sealShape.holder, 0)
			purchase.buy(tile)
		end)

		-- The tray's hit targets, on the projected slots (the five objects ARE the selector).
		local trayGroup = blank(layer, "Tray", 26)
		local slots: { TextButton } = {}
		local marks: { Frame } = {}
		for index, id in ShopKitContract.PACK_ORDER do
			local rect = l.tray[index]
			local button = Instance.new("TextButton")
			button.Name = "Slot_" .. id
			button.Text = ""
			button.AutoButtonColor = false
			button.BackgroundTransparency = 1
			button.ZIndex = 27
			place(button, rect)
			button.Parent = trayGroup
			Focus.prepare(button)
			Feel.wire({ hit = button, holder = button, glow = false })
			button.Activated:Connect(function()
				choosePack(id)
			end)
			button.SelectionGained:Connect(function()
				choosePack(id) -- focus is selection: nothing is bought
			end)
			-- The chosen slot's candle underline (TEMP until the authored step exists).
			local mark = Instance.new("Frame")
			mark.Name = "ChosenMark"
			mark.BorderSizePixel = 0
			mark.BackgroundColor3 = Theme.state.focus
			mark.AnchorPoint = Vector2.new(0.5, 0)
			mark.Position = UDim2.new(0.5, 0, 1, 2)
			mark.Size = UDim2.new(0.6, 0, 0, 4)
			mark.Visible = false
			mark.ZIndex = 28
			mark:SetAttribute("TempArt", "chosenMark")
			mark.Parent = button
			table.insert(slots, button)
			table.insert(marks, mark)
			-- The pack's name under its slot (desktop; the phone's slip names it).
			if not l.phone then
				local chip = Type.label({
					parent = button,
					text = (packTile(id) :: CoinShopView.Tile).name,
					role = Theme.type.hudLabel,
					size = px(13),
					color = Theme.text.onNight,
					align = Enum.TextXAlignment.Center,
					box = UDim2.new(1, 0, 0, px(16)),
					position = UDim2.new(0, 0, 1, 8),
					name = "Name",
					shadow = true,
					zIndex = 28,
				})
				chip.Name = "Name"
			end
		end

		-- The coming-soon / counter-shut sign (a paper sign, never a debug label).
		local sign = Shapes.new({
			kind = "panel",
			material = "paperRaised",
			parent = layer,
			size = UDim2.fromOffset(l.sign.w, l.sign.h),
			position = UDim2.fromOffset(l.sign.x, l.sign.y),
			name = "Sign",
			plate = "m",
			padding = 16,
			tilt = 1.6,
			zIndex = 25,
		})
		Type.label({
			parent = sign.content,
			text = ShopSceneView.TITLE,
			role = Theme.type.kicker,
			size = px(13),
			color = Theme.text.onPaperSecondary,
			box = UDim2.new(1, 0, 0, px(16)),
			name = "Kicker",
			zIndex = 28,
		})
		local signTitle = Type.label({
			parent = sign.content,
			text = "",
			role = Theme.type.screen,
			size = px(30),
			color = Theme.text.onPaper,
			box = UDim2.new(1, 0, 0, px(38)),
			position = UDim2.fromOffset(0, px(16) + 4),
			name = "Title",
			scaled = true,
			zIndex = 28,
		})
		local signLine = Type.label({
			parent = sign.content,
			text = "",
			role = Theme.type.body,
			size = px(17),
			color = Theme.text.onPaperSecondary,
			wrap = true,
			box = UDim2.new(1, 0, 0, px(22)),
			position = UDim2.fromOffset(0, px(16) + px(38) + 10),
			name = "Line",
			zIndex = 28,
		})

		-- The calm paper note (waiting, cancelled, failed).
		local note = Shapes.new({
			kind = "tag",
			material = "paperRaised",
			parent = layer,
			size = UDim2.fromOffset(l.note.w, l.note.h),
			position = UDim2.fromOffset(l.note.x, l.note.y),
			name = "Note",
			plate = "s",
			padding = 8,
			zIndex = 25,
		})
		local noteLabel = Type.label({
			parent = note.content,
			text = "",
			role = Theme.type.caption,
			size = px(15),
			color = Theme.text.onPaper,
			wrap = true,
			box = UDim2.fromScale(1, 1),
			name = "Words",
			zIndex = 28,
		})

		paper = {
			layer = layer,
			layout = l,
			px = px,
			tags = tagsByCategory,
			rail = rail,
			moreRight = moreRight,
			moreLeft = moreLeft,
			slip = slip,
			slipKicker = slipKicker,
			slipName = slipName,
			slipCoins = slipCoins,
			slipCoinsText = slipCoinsText,
			slipLine = slipLine,
			slipStamp = slipStamp,
			ticket = ticket,
			ticketHit = ticketHit,
			priceLabel = priceLabel,
			sealShape = sealShape,
			sealLabel = sealLabel,
			trayGroup = trayGroup,
			slots = slots,
			marks = marks,
			sign = sign,
			signTitle = signTitle,
			signLine = signLine,
			note = note,
			noteLabel = noteLabel,
			balanceLabel = balanceLabel,
			close = close,
		}
		restyleTags(false)
		render()
		if previous ~= nil and Focus.directional() then
			local entry = tagsByCategory[st.category]
			if entry then
				Focus.start(entry.hit)
			end
		end
		-- Entering the shop: the rail drops in (PAPER_SETTLE, staggered), the slip settles.
		if previous == nil then
			local index = 0
			for _, category in view.categories do
				local entry = tagsByCategory[category.id]
				if entry and category.id ~= st.category then
					index += 1
					Motion.paperSettle(
						entry.shape.holder,
						entry.shape.holder.Rotation,
						0.04 * index
					)
				end
			end
			Motion.paperSettle(slip.holder, SLIP_LEAN, 0.1)
		end
	end

	if view.coinsOpen then
		purchase = ShopPurchase.new(view.coins, hooks, onFlow)
	end
	Kit.layout(root, holder, function(c: UiLayout.Canvas)
		build(c)
	end)

	local start: GuiObject? = nil
	local p0 = paper :: Paper?
	if p0 then
		local entry = p0.tags[st.category]
		start = if entry then entry.hit else nil
	end

	local function back(): boolean
		local p = paper
		if not p or not Focus.directional() then
			return false
		end
		local selected = GuiService.SelectedObject
		if not selected then
			return false
		end
		local ticketHit = p.ticketHit
		if ticketHit and selected == ticketHit then
			local hero = ShopSceneView.hero(view, st)
			local target: GuiObject? = nil
			if hero.tray then
				for index, id in ShopKitContract.PACK_ORDER do
					if id == st.pack then
						target = p.slots[index]
					end
				end
			else
				local entry = p.tags[st.category]
				target = if entry then entry.hit else nil
			end
			if target then
				GuiService.SelectedObject = target
				return true
			end
			return false
		end
		for _, slot in p.slots do
			if selected == slot then
				local entry = p.tags[st.category]
				if entry then
					GuiService.SelectedObject = entry.hit
					return true
				end
			end
		end
		return false
	end

	local function destroy()
		if not alive then
			return
		end
		alive = false
		restoreChat()
		if purchase then
			purchase.destroy()
		end
		if scene then
			scene.destroy()
		end
		if holder.Parent then
			holder:Destroy()
		end
	end
	holder.Destroying:Once(function()
		alive = false
		restoreChat()
		if purchase then
			purchase.destroy()
		end
		if scene then
			scene.destroy()
		end
	end)

	return { holder = holder, start = start, back = back, destroy = destroy }
end

return ShopV2
