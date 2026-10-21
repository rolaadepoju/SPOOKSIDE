--!strict
-- The Coin-pack purchase flow of the Curiosity Shop v2 (docs/architecture/LAUNCH_STORE.md, the
-- same rules as the internal table tester Screens/Hub/CoinShopPanel), without any drawing: the
-- Roblox prompt, the wait for the receipt, the balance fallback and the server push. The shop
-- screen (Screens/Hub/ShopV2) draws whatever this reports.
--
-- The ONLY purchase path is MarketplaceService:PromptProductPurchase(player, productId) with the id
-- read from CoinPacks through UX/CoinShopView's Tile (never typed here). Coins are NEVER shown or
-- awarded because the prompt finished: the prompt result moves the flow to "waiting for the
-- receipt", and the flow is confirmed only by the server's `store.coinsGranted` push (sent after
-- ProcessReceipt saved) or by a published Coin balance that rose above the one seen when the prompt
-- opened.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UX = Shared:WaitForChild("UX")
local CoinShopView = require(UX:WaitForChild("CoinShopView"))

local UI = script.Parent.Parent.Parent
local Session = require(UI.Session)

local ShopPurchase = {}

ShopPurchase.PUSH_TOPIC = "store.coinsGranted"
ShopPurchase.POLL_SECONDS = 4
ShopPurchase.POLL_LIMIT_SECONDS = 300

export type Hooks = {
	state: () -> { [string]: any }?, -- the latest Hub view
	refresh: () -> (), -- re-reads the Hub view (and the HUD's Coins) from the server
	toast: (kind: string, text: string) -> (),
	-- The Hub's open request (Books.open("store", focusId)): a monster id like "patchwork" or a
	-- LaunchCatalog item id. The shop opens on its category with it previewed; nothing is bought.
	focus: string?,
	-- Opens a monster's Mastery track (Books.open("mastery", id)): a locked MASTERED goal's way on.
	mastery: ((monsterId: string) -> ())?,
}

export type Controller = {
	flow: () -> CoinShopView.Flow,
	balance: () -> number?,
	waited: () -> number, -- seconds since the receipt wait began
	buy: (tile: CoinShopView.Tile) -> (),
	destroy: () -> (),
}

-- The controller on screen, so the one push listener (registered once) can reach it.
local active: { onGranted: (any) -> () }? = nil
local listening = false

local function listen()
	if listening then
		return
	end
	listening = true
	Session.on(ShopPurchase.PUSH_TOPIC, function(data: any)
		if active then
			active.onGranted(data)
		end
	end)
end

-- `onChange(prev, next)` runs after every flow change (the balance getter is already updated).
function ShopPurchase.new(
	view: CoinShopView.View,
	hooks: Hooks,
	onChange: (prev: CoinShopView.Flow, next: CoinShopView.Flow) -> ()
): Controller
	local localPlayer = Players.LocalPlayer
	local flow = CoinShopView.idle()
	local balance: number? = view.balance
	local waitedFrom = 0
	local pollToken = 0
	local alive = true

	local function change(updated: CoinShopView.Flow)
		if updated == flow then
			return
		end
		local prev = flow
		flow = updated
		onChange(prev, flow)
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
				task.wait(ShopPurchase.POLL_SECONDS)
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
						change(updated)
						return
					end
				end
				if os.clock() - waitedFrom > ShopPurchase.POLL_LIMIT_SECONDS then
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
		stopPolling()
		if typeof(data) == "table" and typeof(data.balance) == "number" then
			balance = data.balance -- the server's saved balance
		end
		hooks.refresh() -- the HUD's Coins follow the server
		change(updated)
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
		balance = seen
		waitedFrom = os.clock()
		change(CoinShopView.begin(flow, tile.id, seen))
		-- The id comes from CoinPacks through the view model.
		local ok = pcall(function()
			MarketplaceService:PromptProductPurchase(localPlayer, tile.productId)
		end)
		if not ok then
			change(CoinShopView.promptFailed(flow))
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
			change(CoinShopView.promptFinished(flow, isPurchased))
			if flow.phase == "waiting" then
				startPolling()
			end
		end
	)

	local mine = { onGranted = onGranted }
	active = mine
	listen()

	return {
		flow = function()
			return flow
		end,
		balance = function()
			return balance
		end,
		waited = function()
			return os.clock() - waitedFrom
		end,
		buy = buy,
		destroy = function()
			alive = false
			stopPolling()
			finished:Disconnect()
			if active == mine then
				active = nil
			end
		end,
	}
end

-- PREMIUM (Robux) COSMETICS ---------------------------------------------------------------------
-- The same rules for a premium cosmetic (docs/architecture/LAUNCH_STORE.md, "Launch monetization"):
-- the id comes from the server's catalog (`robuxProductId`, Economy/ProductIds for this universe,
-- through UX/ShopCosmeticsView's Entry); a finished prompt only means WAITING; the item is confirmed
-- only by the server's `store.cosmeticGranted` push (sent after ProcessReceipt saved) or by the
-- catalog showing it owned (the screen re-reads it while waiting).

ShopPurchase.COSMETIC_TOPIC = "store.cosmeticGranted"

export type CosmeticEvent = "prompting" | "waiting" | "cancelled" | "failed" | "granted"

export type CosmeticController = {
	busy: () -> boolean,
	waitingFor: () -> string?, -- the paid item awaiting its receipt, if any
	buy: (entry: { id: string, productId: number }) -> (),
	owned: (itemId: string) -> (),
	destroy: () -> (),
}

local cosmeticActive: { onGranted: (any) -> () }? = nil
local cosmeticListening = false

-- `onEvent(event, itemId)` reports each step; the screen draws it.
function ShopPurchase.cosmetic(
	onEvent: (event: CosmeticEvent, itemId: string) -> ()
): CosmeticController
	local localPlayer = Players.LocalPlayer
	local pending: { itemId: string, productId: number, paid: boolean }? = nil

	local function buy(entry: { id: string, productId: number })
		if pending or entry.productId <= 0 then
			return
		end
		pending = { itemId = entry.id, productId = entry.productId, paid = false }
		onEvent("prompting", entry.id)
		-- The id comes from the server's catalog through the view model.
		local ok = pcall(function()
			MarketplaceService:PromptProductPurchase(localPlayer, entry.productId)
		end)
		if not ok then
			pending = nil
			onEvent("failed", entry.id)
		end
	end

	local finished = MarketplaceService.PromptProductPurchaseFinished:Connect(
		function(userId: number, productId: number, isPurchased: boolean)
			local open = pending
			if userId ~= localPlayer.UserId or not open or open.paid then
				return
			end
			if productId ~= open.productId then
				return
			end
			-- Not a grant: a purchased prompt only starts the wait for the server's receipt.
			if isPurchased then
				open.paid = true
				onEvent("waiting", open.itemId)
			else
				pending = nil
				onEvent("cancelled", open.itemId)
			end
		end
	)

	local function onGranted(data: any)
		local open = pending
		if not open or typeof(data) ~= "table" or typeof(data.items) ~= "table" then
			return
		end
		if table.find(data.items, open.itemId) == nil then
			return
		end
		pending = nil
		onEvent("granted", open.itemId)
	end

	local mine = { onGranted = onGranted }
	cosmeticActive = mine
	if not cosmeticListening then
		cosmeticListening = true
		Session.on(ShopPurchase.COSMETIC_TOPIC, function(data: any)
			local current = cosmeticActive
			if current then
				current.onGranted(data)
			end
		end)
	end

	return {
		busy = function()
			return pending ~= nil
		end,
		waitingFor = function(): string?
			local open = pending
			return if open and open.paid then open.itemId else nil
		end,
		buy = buy,
		-- The server's catalog shows `itemId` owned while it is paid for and waiting (the push was
		-- lost or came first): the wait is over. Ownership is the server's word, never the prompt's.
		owned = function(itemId: string)
			local open = pending
			if open and open.paid and open.itemId == itemId then
				pending = nil
				onEvent("granted", itemId)
			end
		end,
		destroy = function()
			pending = nil
			finished:Disconnect()
			if cosmeticActive == mine then
				cosmeticActive = nil
			end
		end,
	}
end

return ShopPurchase
