--!strict
-- The Coins tab of the Curiosity Shop (docs/architecture/LAUNCH_STORE.md): five paper rows, one
-- per Robux Coin pack (name, Coins, price, a modest "Best value" stamp), over the shop's night
-- sheet. Midnight Paper & Ink: Theme tokens, Ink primitives, the authored reward_coin_icon.
--
-- Every number and word comes from UX/CoinShopView over CoinPacks. The ONLY purchase path is
-- MarketplaceService:PromptProductPurchase(player, productId) with the id read from CoinPacks
-- through the view model (never typed here). Coins are NEVER shown or awarded because the prompt
-- finished: the prompt result moves the flow to "waiting for the receipt", and the flow is
-- confirmed only by the server's `store.coinsGranted` push (sent after ProcessReceipt saved) or by
-- a published Coin balance that rose above the one seen when the prompt opened.
--
-- Controller: STORE-02 (UX/SliceFocusMaps). Phones: price buttons keep 44 pt; the list scrolls.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UX = Shared:WaitForChild("UX")
local CoinShopView = require(UX:WaitForChild("CoinShopView"))
local UiLayout = require(UX:WaitForChild("UiLayout"))

local UI = script.Parent.Parent.Parent
local Theme = require(UI.Theme)
local Session = require(UI.Session)
local Ink = UI:WaitForChild("Ink")
local Art = require(Ink.Art)
local Controls = require(Ink.Controls)
local Icons = require(Ink.Icons)
local Pieces = require(Ink.Pieces)
local Shapes = require(Ink.Shapes)
local Type = require(Ink.Type)

local CoinShopPanel = {}

CoinShopPanel.PUSH_TOPIC = "store.coinsGranted"
CoinShopPanel.POLL_SECONDS = 4
CoinShopPanel.POLL_LIMIT_SECONDS = 300

export type Hooks = {
	state: () -> { [string]: any }?, -- the latest Hub view
	refresh: () -> (), -- re-reads the Hub view (and the HUD's Coins) from the server
	toast: (kind: string, text: string) -> (),
}

export type Panel = {
	holder: Frame,
	rail: ScrollingFrame, -- the focus group of price buttons
	start: GuiObject?, -- the first price button
	setVisible: (boolean) -> (),
	destroy: () -> (),
}

-- The panel on screen, so the one push listener (registered once) can reach it.
local active: { onGranted: (any) -> () }? = nil
local listening = false

local function listen()
	if listening then
		return
	end
	listening = true
	Session.on(CoinShopPanel.PUSH_TOPIC, function(data: any)
		if active then
			active.onGranted(data)
		end
	end)
end

local function icon(parent: Instance, size: number)
	local art = Art.label("reward_coin_icon", parent)
	if art then
		art.Size = UDim2.fromOffset(size, size)
		return
	end
	Icons.new("coin", size, parent) -- TEMP until the authored coin is uploaded
end

-- Mounts the tab into `holder` (the shop's holder) over `l`'s page. `view` must be open.
function CoinShopPanel.mount(
	holder: Frame,
	layout: CoinShopView.Layout,
	view: CoinShopView.View,
	scale: number,
	hooks: Hooks
): Panel
	local function px(size: number): number
		return UiLayout.readablePx(size, scale)
	end
	local localPlayer = Players.LocalPlayer
	local flow = CoinShopView.idle()
	local balance: number? = view.balance
	local waitedFrom = 0
	local pollToken = 0
	local alive = true

	local sheet = Shapes.new({
		kind = "panel",
		material = "nightRaised",
		parent = holder,
		size = UDim2.fromOffset(layout.panel.w, layout.panel.h),
		position = UDim2.fromOffset(layout.panel.x, layout.panel.y),
		name = "CoinsPage",
		plate = "night",
		padding = 0,
		zIndex = 21,
	})
	local page = sheet.holder
	local content = sheet.content
	local function place(object: GuiObject, rect: UiLayout.Rect)
		object.Position = UDim2.fromOffset(rect.x - layout.panel.x, rect.y - layout.panel.y)
		object.Size = UDim2.fromOffset(rect.w, rect.h)
	end

	-- Intro: one plain line and the Coins on hand.
	local intro = Instance.new("Frame")
	intro.Name = "Intro"
	intro.BackgroundTransparency = 1
	intro.ZIndex = 22
	place(intro, layout.intro)
	intro.Parent = content
	Type.label({
		parent = intro,
		text = CoinShopView.INTRO,
		role = Theme.type.body,
		size = px(if layout.intro.h < 50 then 15 else 18),
		color = Theme.text.onNightSecondary,
		wrap = true,
		box = UDim2.new(1, -px(150), 1, 0),
		name = "Line",
		zIndex = 23,
	})
	local coinsHolder = Instance.new("Frame")
	coinsHolder.Name = "OnHand"
	coinsHolder.BackgroundTransparency = 1
	coinsHolder.AnchorPoint = Vector2.new(1, 0.5)
	coinsHolder.Position = UDim2.fromScale(1, 0.5)
	coinsHolder.Size = UDim2.fromOffset(px(140), px(28))
	coinsHolder.ZIndex = 23
	coinsHolder.Parent = intro
	local onHand: TextLabel? = nil
	if balance then
		local row, count = Pieces.coins(coinsHolder, balance, px(24))
		row.AnchorPoint = Vector2.new(1, 0.5)
		row.Position = UDim2.fromScale(1, 0.5)
		onHand = count
	end

	-- Status: the purchase flow's calm message.
	local status = Type.label({
		parent = content,
		text = "",
		role = Theme.type.caption,
		size = px(if layout.status.h < 36 then 15 else 17),
		color = Theme.text.onNight,
		wrap = false,
		box = UDim2.fromOffset(layout.status.w, layout.status.h),
		position = UDim2.fromOffset(
			layout.status.x - layout.panel.x,
			layout.status.y - layout.panel.y
		),
		name = "Status",
		zIndex = 23,
	})

	-- The pack rows.
	local rail = Instance.new("ScrollingFrame")
	rail.Name = "Packs"
	rail.BackgroundTransparency = 1
	rail.BorderSizePixel = 0
	rail.CanvasSize = UDim2.new()
	rail.AutomaticCanvasSize = Enum.AutomaticSize.Y
	rail.ScrollingDirection = Enum.ScrollingDirection.Y
	rail.ScrollBarThickness = 4
	rail.ScrollBarImageColor3 = Theme.text.onNightSecondary
	rail.Selectable = false
	rail.ZIndex = 22
	place(rail, layout.list)
	rail.Parent = content
	Pieces.list(rail, 10, false, Enum.HorizontalAlignment.Center).VerticalAlignment =
		Enum.VerticalAlignment.Top

	local buttons: { [string]: Controls.Button } = {}
	local first: GuiObject? = nil

	local function render()
		status.Text = CoinShopView.words(flow, os.clock() - waitedFrom)
		status.TextColor3 = if flow.phase == "confirmed"
			then Theme.state.focus
			else Theme.text.onNight
		local canBuy = CoinShopView.canBuy(flow)
		for _, tile in view.tiles do
			local button = buttons[tile.id]
			if button then
				button.setEnabled(canBuy and tile.productId > 0)
			end
		end
		if onHand and balance then
			onHand.Text = Pieces.number(balance)
		end
	end

	local function stopPolling()
		pollToken += 1
	end

	-- The balance fallback: while a paid purchase waits, re-read the published balance. Confirms
	-- only when it rose above the baseline; never invents Coins.
	local function startPolling()
		pollToken += 1
		local token = pollToken
		waitedFrom = os.clock()
		task.spawn(function()
			while alive and token == pollToken and flow.phase == "waiting" do
				task.wait(CoinShopPanel.POLL_SECONDS)
				if not (alive and token == pollToken and flow.phase == "waiting") then
					return
				end
				hooks.refresh()
				local state = hooks.state()
				local profile = state and state.profile
				local coins = if typeof(profile) == "table" then profile.coins else nil
				if typeof(coins) == "number" then
					balance = coins
					local updated = CoinShopView.balanceSeen(flow, coins)
					if updated ~= flow then
						flow = updated
						render()
						hooks.toast("success", flow.message)
						return
					end
				end
				render()
				if os.clock() - waitedFrom > CoinShopPanel.POLL_LIMIT_SECONDS then
					return -- the push can still land; the words stay calm
				end
			end
		end)
	end

	local function onGranted(data: any)
		local updated = CoinShopView.granted(flow, data)
		if updated == flow then
			return
		end
		flow = updated
		stopPolling()
		if typeof(data) == "table" and typeof(data.balance) == "number" then
			balance = data.balance -- the server's saved balance
		end
		hooks.refresh() -- the HUD's Coins follow the server
		render()
		hooks.toast("success", flow.message)
	end

	local function buy(tile: CoinShopView.Tile)
		if not CoinShopView.canBuy(flow) or tile.productId <= 0 then
			return
		end
		local state = hooks.state()
		local profile = state and state.profile
		local seen = if typeof(profile) == "table" and typeof(profile.coins) == "number"
			then profile.coins
			else balance
		flow = CoinShopView.begin(flow, tile.id, seen)
		balance = seen
		waitedFrom = os.clock()
		render()
		-- The id comes from CoinPacks through the view model.
		local ok = pcall(function()
			MarketplaceService:PromptProductPurchase(localPlayer, tile.productId)
		end)
		if not ok then
			flow = CoinShopView.promptFailed(flow)
			render()
		end
	end

	local finished = MarketplaceService.PromptProductPurchaseFinished:Connect(
		function(userId: number, productId: number, isPurchased: boolean)
			if userId ~= localPlayer.UserId or flow.phase ~= "prompting" then
				return
			end
			local tile = flow.packId and CoinShopView.find(view, flow.packId)
			if not tile or tile.productId ~= productId then
				return
			end
			-- Not a grant: a purchased prompt only starts the wait for the server's receipt.
			flow = CoinShopView.promptFinished(flow, isPurchased)
			render()
			if flow.phase == "waiting" then
				startPolling()
			end
		end
	)

	for index, tile in view.tiles do
		local row = Shapes.new({
			kind = "slip",
			material = "paperRaised",
			parent = rail,
			size = UDim2.new(1, -px(8), 0, layout.rowH),
			name = "Pack_" .. tile.id,
			plate = "s",
			padding = 10,
			order = index,
			zIndex = 23,
		})
		local face = row.content
		local art = Instance.new("Frame")
		art.Name = "Coin"
		art.BackgroundTransparency = 1
		art.Size = UDim2.fromOffset(px(44), px(44))
		art.AnchorPoint = Vector2.new(0, 0.5)
		art.Position = UDim2.fromScale(0, 0.5)
		art.ZIndex = 24
		art.Parent = face
		icon(art, px(44))
		local textX = px(44) + 14
		Type.label({
			parent = face,
			text = tile.name,
			role = Theme.type.screen,
			size = px(if layout.rowH < 80 then 20 else 24),
			color = Theme.text.onPaper,
			box = UDim2.new(1, -(textX + layout.buy.w + 16), 0, px(28)),
			position = UDim2.new(0, textX, 0.5, -px(if layout.rowH < 80 then 22 else 26)),
			name = "Name",
			scaled = true,
			zIndex = 24,
		})
		Type.label({
			parent = face,
			text = tile.coinsText,
			role = Theme.type.body,
			size = px(if layout.rowH < 80 then 15 else 18),
			color = Theme.text.onPaperSecondary,
			box = UDim2.new(1, -(textX + layout.buy.w + 16), 0, px(24)),
			position = UDim2.new(0, textX, 0.5, px(2)),
			name = "Coins",
			zIndex = 24,
		})
		if tile.note then
			local slot = Instance.new("Frame")
			slot.Name = "NoteSlot"
			slot.BackgroundTransparency = 1
			slot.Size = UDim2.fromOffset(px(110), px(26))
			slot.AnchorPoint = Vector2.new(1, 0)
			slot.Position = UDim2.new(1, -(layout.buy.w + 24), 0, 0)
			slot.ZIndex = 25
			slot.Parent = face
			Pieces.stamp({
				parent = slot,
				text = tile.note,
				tone = "candle",
				size = px(13),
				tilt = -4,
				position = UDim2.fromScale(1, 0),
				anchor = Vector2.new(1, 0),
				name = "Note",
			})
		end
		local buy_ = Controls.button({
			parent = face,
			text = tile.priceText,
			style = "candle",
			small = true,
			size = UDim2.fromOffset(layout.buy.w, layout.buy.h),
			position = UDim2.fromScale(1, 0.5),
			anchor = Vector2.new(1, 0.5),
			name = "Buy_" .. tile.id,
			onClick = function()
				buy(tile)
			end,
		})
		buy_.holder.ZIndex = 26
		buttons[tile.id] = buy_
		if not first then
			first = buy_.button
		end
	end

	active = { onGranted = onGranted }
	listen()
	render()

	local function destroy()
		alive = false
		stopPolling()
		finished:Disconnect()
		if active and active.onGranted == onGranted then
			active = nil
		end
		if page.Parent then
			page:Destroy()
		end
	end
	page.Destroying:Once(function()
		alive = false
		stopPolling()
		finished:Disconnect()
	end)

	return {
		holder = page,
		rail = rail,
		start = first,
		setVisible = function(visible: boolean)
			page.Visible = visible
		end,
		destroy = destroy,
	}
end

return CoinShopPanel
