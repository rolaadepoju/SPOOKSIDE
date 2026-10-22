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
-- Slices D and E (SKINS, ANIMATIONS / EMOTES shelves): when the server's `store.catalog` lists a
-- cosmetic with real art for a monster the player can use, its tag goes live. A row of paper tags
-- (the wardrobe) picks the item; the monster stands on the stage in the skin or plays the emote;
-- the SAME ticket sells it in Coins (BUY via store.buyCosmetic with a request id), stamps OWNED, and
-- becomes EQUIP NOW / EQUIPPED (store.equip). A premium (Robux) item is a buy only with a product id
-- for this universe (ShopPurchase.cosmetic); with productId 0 it is "Coming soon", never a BUY.
-- A Coin cosmetic's BUY opens the same paper confirm card first (PURCHASE, SUCCESS, OWNED, EQUIP
-- NOW). A Mastery reward has no ticket at all (EARNED THROUGH MASTERY).
-- The words and rules are UX/ShopCosmeticsView; the server decides every outcome.
--
-- SHELVES (the owner's launch organisation, phone-friendly): a SHORT top rail, FEATURED · MONSTERS ·
-- COSMETICS · CRATES · COINS · BUNDLES, and a COSMETICS SUB-RAIL under it (Skins · Emotes ·
-- Animations / Poses · Titles & Tags · Profile Flair) while a cosmetic sub-shelf is open. FEATURED
-- is real items not owned yet (identity items included), else the Coin-pack hero. A shelf with no
-- real (finished) content is HIDDEN, never a "coming soon" tag; BUNDLES is the honest "No bundles
-- on sale yet" sign until the catalog lists bundles. The rails are rebuilt when the catalog
-- arrives and adds the real shelves. `hooks.focus` (the Hub's Books.open("store", focusId)) opens
-- the shop on that monster's or item's shelf with it previewed.
--
-- IDENTITY items (titles, nameplates "Tags", banners, badges "Profile Flair") have no figure: the
-- stage is empty and a paper PLATE PREVIEW (`drawIdentity`, the one function the identity renderer
-- replaces) shows how it reads. Their EQUIP NOW fills a profile slot (store.equip, no monster).
--
-- Controller: A on a top tag enters its shelf (COSMETICS lands on its sub-rail); Down goes tag to
-- sub-rail to the wardrobe row to the ticket; B steps back one level at a time (ticket, row,
-- sub-rail, then the top rail) and closes the shop from the top rail. Focus is always visible.
--
-- MONSTERS: the same wardrobe row lists the Coin monsters (not owned first). The monster stands on
-- the stage in its default look; the ticket is its Coin price (LEVEL 5 below the gate). BUY opens
-- the paper confirm card (the crate's card, re-worded), then `store.buyMonster` with a request id;
-- on the saved answer Presentation/Unlock/MonsterUnlockReveal plays (its primary is EQUIP NOW).
-- Owned: OWNED with an EQUIP NOW ticket (`loadout.save`, the Locker's own intent), then EQUIPPED.
--
-- The confirm card is a Kit modal while it is up (`Kit.openModal`; its scrim is Active so nothing
-- under it is pressed) and leaves with `Motion.panelOut`.
--
-- Slice F (CRATES): when `store.catalog` reports the crate the tag goes live. The counter is calm
-- paper: a slip naming The Wardrobe Trunk, an ODDS slip (pool, owned items skipped, equal chance,
-- the odds list version and every item's own percentage, all from `crate.odds`) shown BEFORE the
-- confirm step, ONE Coin ticket (OPEN), then a paper confirm card restating the price and the odds
-- line. Confirmed: `store.openCrate` with a request id (reused only for a SERVICE_UNAVAILABLE
-- retry), then Presentation/Crate/CrateReveal plays the server's result over this shop. The words
-- and rules are UX/ShopCrateView; the server rolls, charges and grants.
--
-- The old Coins table (Screens/Hub/CoinShopPanel inside Screens/Hub/CuriosityShop) is an internal
-- tester only: it opens in Studio when Workspace attribute DevStoreTable = true (`devTable`).
-- Nothing here is per-frame work: tweens and events only.

local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UX = Shared:WaitForChild("UX")
local CoinShopView = require(UX:WaitForChild("CoinShopView"))
local ShopArt = require(UX:WaitForChild("ShopArt"))
local ShopBundleView = require(UX:WaitForChild("ShopBundleView"))
local ShopCosmeticsView = require(UX:WaitForChild("ShopCosmeticsView"))
local ShopCrateView = require(UX:WaitForChild("ShopCrateView"))
local ShopKitContract = require(UX:WaitForChild("ShopKitContract"))
local ShopSceneView = require(UX:WaitForChild("ShopSceneView"))
local UiLayout = require(UX:WaitForChild("UiLayout"))
local MusicState = require(Shared:WaitForChild("Audio"):WaitForChild("MusicState"))
local IdentityStyles = require(Shared:WaitForChild("Catalog"):WaitForChild("IdentityStyles"))
local ShopFeatured = require(UX:WaitForChild("ShopFeatured"))
local IdentityDisplayView = require(UX:WaitForChild("IdentityDisplayView"))
local LaunchCatalog = require(Shared:WaitForChild("Catalog"):WaitForChild("LaunchCatalog"))

local UI = script.Parent.Parent.Parent
local Theme = require(UI.Theme)
local Kit = require(UI.Kit)
local ChatShade = require(UI.ChatShade)
local Session = require(UI.Session)
local UxReport = require(ReplicatedStorage.Shared.Analytics.UxReport)
local Ink = UI:WaitForChild("Ink")
local Shapes = require(Ink.Shapes)
local Controls = require(Ink.Controls)
local Icons = require(Ink.Icons)
local Pieces = require(Ink.Pieces)
local Type = require(Ink.Type)
local Focus = require(Ink.Focus)
local Feel = require(Ink.Feel)
local Identity = require(Ink.Identity)
local IdentityFace = require(Ink.IdentityFace)
local Motion = require(Ink.Motion)
local Presentation = UI.Parent:WaitForChild("Presentation")
local AudioPlayer = require(Presentation:WaitForChild("Audio"):WaitForChild("AudioPlayer"))
local ShopScenePresenter =
	require(Presentation:WaitForChild("Shop"):WaitForChild("ShopScenePresenter"))
local IdentityDisplay = require(Presentation:WaitForChild("Shop"):WaitForChild("IdentityDisplay"))
local CrateReveal = require(Presentation:WaitForChild("Crate"):WaitForChild("CrateReveal"))
local CrateItemPreview =
	require(Presentation:WaitForChild("Crate"):WaitForChild("CrateItemPreview"))
local MonsterUnlockReveal =
	require(Presentation:WaitForChild("Unlock"):WaitForChild("MonsterUnlockReveal"))
local ShopPurchase = require(script.Parent.ShopPurchase)
local ShopPassShelf = require(script.Parent.ShopPassShelf)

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
-- review): the full-screen shop holds UI/ChatShade while it is open and releases it once.
-- The Roblox player list lives in the top-right corner, over the close seal: even collapsed it
-- took the click, so a mouse player could not leave the shop (live private-dev check 2026-10-18).
-- Core UI draws ABOVE every game ScreenGui and takes the click wherever it sits, so while the
-- full-screen shop is open every Roblox core panel that can float over its right column (the player
-- list, the self view, captures, the backpack, the emotes menu, health) is off; each one that was on
-- is restored exactly once with the chat window. Types an engine does not know are skipped.
ShopV2.HIDDEN_CORE_GUI =
	table.freeze({ "PlayerList", "SelfView", "Captures", "Backpack", "EmotesMenu", "Health" })

local function hideCoreGui(): () -> ()
	local hidden: { Enum.CoreGuiType } = {}
	for _, name in ShopV2.HIDDEN_CORE_GUI do
		local ok, kind = pcall(function(): any
			return (Enum.CoreGuiType :: any)[name]
		end)
		if not ok or typeof(kind) ~= "EnumItem" then
			continue
		end
		local readOk, enabled = pcall(function()
			return StarterGui:GetCoreGuiEnabled(kind)
		end)
		if readOk and enabled then
			local setOk = pcall(function()
				StarterGui:SetCoreGuiEnabled(kind, false)
			end)
			if setOk then
				table.insert(hidden, kind :: Enum.CoreGuiType)
			end
		end
	end
	local restored = false
	return function()
		if restored then
			return
		end
		restored = true
		for _, kind in hidden do
			pcall(function()
				StarterGui:SetCoreGuiEnabled(kind, true)
			end)
		end
	end
end

-- DEV ONLY (the dead live BUY, private DEV 2026-10-18): while the shop is open, each mouse press
-- reports what lies under it. Active only where the dev client-log relay exists (Studio and the
-- private dev universe, Systems/DevInspectorSystem), so production never runs it.
local function devClickProbe(): () -> ()
	if not ReplicatedStorage:FindFirstChild("SpooksideClientLog") then
		return function() end
	end
	local playerGui = Session.player:FindFirstChildOfClass("PlayerGui")
	if playerGui then
		local hubs, tickets = 0, 0
		for _, child in playerGui:GetChildren() do
			if child.Name == "SpooksideHub" then
				hubs += 1
			end
		end
		for _, d in playerGui:GetDescendants() do
			if d.Name == "BuyTicket" then
				tickets += 1
			end
		end
		warn(
			string.format(
				"[Shop] open: hubGuis=%d buyTickets=%d inset=%s",
				hubs,
				tickets,
				tostring(GuiService:GetGuiInset())
			)
		)
	end
	local connection = game:GetService("UserInputService").InputBegan
		:Connect(function(input: InputObject, processed: boolean)
			if input.UserInputType ~= Enum.UserInputType.MouseButton1 or not playerGui then
				return
			end
			local at = input.Position
			local top = {}
			for _, object in
				playerGui:GetGuiObjectsAtPosition(at.X, at.Y + GuiService:GetGuiInset().Y)
			do
				table.insert(top, object.Name)
				if #top >= 5 then
					break
				end
			end
			warn(
				string.format(
					"[Shop] press %d,%d processed=%s top=%s",
					at.X,
					at.Y,
					tostring(processed),
					table.concat(top, ">")
				)
			)
		end)
	return function()
		connection:Disconnect()
	end
end

-- The emote slots the server lets this player fill, from the Hub view the Locker reads the same way
-- (passes.limits.emoteSlots: 4, or 6 with Emote Wheel+); nil keeps the base four.
local function emoteSlotsOf(hub: { [string]: any }?): number?
	local passes = if hub and typeof(hub.passes) == "table" then hub.passes else nil
	local limits = if passes and typeof(passes.limits) == "table" then passes.limits else nil
	return if limits and typeof(limits.emoteSlots) == "number" then limits.emoteSlots else nil
end

-- Opens the shop over `root` (the Hub canvas). `state` is the Hub view; `onClose` runs on the close
-- seal (Books returns to the Locker). `hooks` are the purchase flow's (Books supplies them).
function ShopV2.open(
	root: Frame,
	state: { [string]: any }?,
	onClose: () -> (),
	hooks: ShopPurchase.Hooks
): Shop
	-- FEATURED rotates by the UTC day (presentation only: the server checks every purchase).
	local function today(): number
		return ShopFeatured.dayOf(workspace:GetServerTimeNow())
	end
	local view = ShopSceneView.build(state, { day = today() })
	local st = ShopSceneView.initial()
	local reduced = Motion.reduced()
	local first = Kit.canvas(root)

	local restoreChat = ChatShade.hold()
	local restoreCoreGui = hideCoreGui()
	local stopProbe = devClickProbe()
	-- The music director follows this flag (Shared/Audio/MusicState: the shop has its own bed).
	Players.LocalPlayer:SetAttribute(MusicState.SHOP_ATTRIBUTE, true)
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
	-- The cosmetic shelves' action state (a buy or an equip in flight, or a calm failure).
	local cflow = ShopCosmeticsView.idle()
	local cosmeticNoteUntil = 0
	local pending: ShopCosmeticsView.Pending? = nil
	-- Premium (Robux) cosmetics: Roblox's prompt and the wait for the saved receipt (ShopPurchase).
	local premium: ShopPurchase.CosmeticController? = nil
	local catalogData: { [string]: any }? = nil
	-- The CRATES counter: an opening in flight or refused, its pending request id, and whether the
	-- paper confirm card is up.
	local crateFlow = ShopCrateView.idle()
	local crateNoteUntil = 0
	local cratePending: ShopCosmeticsView.Pending? = nil
	local confirmOn = false
	-- What the paper confirm card confirms: a crate opening, buying the monster on the stage, or
	-- buying the Coin cosmetic on the stage.
	local confirmKind: "crate" | "monster" | "item" = "crate"
	local openConfirm: (kind: "crate" | "monster" | "item") -> ()
	local closeConfirm: (refocus: boolean) -> ()
	-- The confirm card is a Kit modal while it is up (gameplay input paused, B steps back, focus
	-- kept inside it) and leaves with Motion.panelOut.
	local confirmModal = false
	local confirmClosing = false
	local oddsSig: string? = nil -- the odds rows drawn (redrawn only when the catalog changed them)
	-- The Hub's open request (hooks.focus): a monster id or a LaunchCatalog item id to open on,
	-- applied once when the first catalog answer lands.
	local focusId: string? = hooks.focus
	-- The monster the player just made the lead (loadout.save answered): fresher than the Hub view.
	local wornOverride: string? = nil
	-- The category ids the rail was built for: it is rebuilt when the real shelves change.
	local railSig = ""
	local build: (c: UiLayout.Canvas) -> ()
	local readCatalog: () -> boolean

	type Chip = { slot: Frame, shape: Shapes.Shape, dot: Frame, hit: TextButton, word: TextLabel }
	type Tag = {
		shape: Shapes.Shape,
		dot: Frame,
		hit: TextButton,
		word: TextLabel,
		order: number,
	}

	-- Handles of the paper layer; rebuilt whenever the canvas changes.
	type Paper = {
		layer: Frame,
		layout: ShopSceneView.Layout,
		canvas: UiLayout.Canvas,
		px: (number) -> number,
		-- The top-rail tags (by TopId) and the COSMETICS sub-rail tags (by leaf shelf id).
		tags: { [string]: Tag },
		subTags: { [string]: Tag },
		subGroup: Frame, -- the sub-rail's holder (strip and its "more" nibs): shown with COSMETICS
		subRail: ScrollingFrame,
		itemsScroll: ScrollingFrame,
		pickScroll: ScrollingFrame, -- the Monster Trunk's monster picker
		pickChips: { [string]: Chip },
		chips: { [string]: Chip },
		slipTag: Frame,
		lineWith: number, -- the slip sentence's y under the Coins line, and without one
		lineWithout: number,
		coinIcon: GuiObject,
		priceWord: TextLabel,
		ownedSlot: Frame,
		rail: ScrollingFrame,
		slip: Shapes.Shape,
		slipKicker: TextLabel,
		slipName: TextLabel,
		slipCoins: Frame,
		slipCoinsText: TextLabel,
		slipLine: TextLabel,
		slipStamp: Frame,
		slipIcon: ImageLabel,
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
		-- The identity plate preview (titles, tags, flair) and "SHOP THE SHELVES" (CRATES).
		preview: Shapes.Shape,
		previewStage: Frame,
		-- The bundle showcase's previous / next strip (over the bottom of the physical display).
		focusBar: Frame,
		focusPrev: Controls.Button,
		focusNext: Controls.Button,
		focusKicker: TextLabel,
		focusName: TextLabel,
		direct: Controls.Button,
		note: Shapes.Shape,
		noteLabel: TextLabel,
		balancePill: Shapes.Shape,
		balanceLabel: TextLabel,
		close: TextButton,
		odds: Shapes.Shape,
		oddsSummary: TextLabel,
		oddsScroll: ScrollingFrame,
		oddsLineSize: number,
		confirmLayer: Frame,
		confirmCard: Shapes.Shape,
		confirmTitle: TextLabel,
		confirmPrice: TextLabel,
		confirmBody: TextLabel,
		confirmOpen: Controls.Button,
		confirmBack: Controls.Button,
	}
	local paper: Paper? = nil
	-- The PATRON shelf (Screens/Hub/ShopPassShelf): mounted while that tag is open, on the paper layer
	-- it was built for (a rebuilt layer takes its paper with it, so the shelf is mounted again).
	local passShelf: ShopPassShelf.Shelf? = nil
	local passShelfPaper: any = nil

	local function packTile(id: string): CoinShopView.Tile?
		return ShopSceneView.tile(view, id)
	end

	-- Whether "SHOP THE SHELVES" shows: the CRATES counter when some trunk item is cheaper direct, or
	-- the restricted-crate sign (everything in the trunk is bought directly), with a shelf to go to.
	local function directOn(): boolean
		if st.category == "bundles" then
			-- A partly owned bundle: "SHOP THE REMAINING PIECES" leads to a missing piece's shelf.
			return ShopSceneView.piecesState(view, st) ~= nil
		end
		if st.category ~= "crates" then
			return false
		end
		local direct = ShopSceneView.directState(view, st)
		if direct == nil then
			return false
		end
		if ShopSceneView.crateOn(view, st) then
			return #ShopSceneView.crateView(view, st).directIds > 0
		end
		return ShopSceneView.crateView(view, st).restricted
	end

	-- The row's selected tag id (the cosmetic or bundle on the stage).
	local function selectedRowId(): string?
		if ShopSceneView.crateOn(view, st) then
			return ShopSceneView.crateId(view, st)
		end
		local entry = ShopSceneView.entry(view, st)
		if entry then
			return entry.id
		end
		local bundle = ShopSceneView.bundle(view, st)
		return if bundle then bundle.id else nil
	end

	-- Controller focus links: the contract's rail, tray and ticket (SHOP-01), plus the COSMETICS
	-- sub-rail between the top rail and the wardrobe row (Down enters it from the COSMETICS tag),
	-- and "SHOP THE SHELVES" on the CRATES counter.
	local function wireFocus()
		local p = paper
		if not p then
			return
		end
		local topId = ShopSceneView.activeTop(st)
		local activeHit: GuiObject? = nil
		local lastHit: GuiObject? = nil
		for _, tag in ShopSceneView.topRail(view) do
			local entry = p.tags[tag.id]
			if entry then
				lastHit = entry.hit
				if tag.id == topId then
					activeHit = entry.hit
				end
			end
		end
		local subOn = topId == "cosmetics"
		local activeSubHit: GuiObject? = nil
		for _, category in ShopSceneView.subRail(view) do
			local entry = p.subTags[category.id]
			if entry and category.id == st.category then
				activeSubHit = entry.hit
			end
		end
		-- The tag above the row: the open sub-shelf's tag, else the open top tag.
		local upperHit: GuiObject? = if subOn and activeSubHit then activeSubHit else activeHit
		-- The row under the hero is the Coin tray or, on a shelf, the wardrobe tags.
		local trayOn = ShopSceneView.hero(view, st).tray
		local rowId = selectedRowId()
		local wardrobeOn = rowId ~= nil
		local rowOn = trayOn or wardrobeOn
		local chosen: GuiObject? = nil
		if trayOn then
			for index, id in ShopKitContract.PACK_ORDER do
				if id == st.pack then
					chosen = p.slots[index]
				end
			end
		elseif wardrobeOn then
			local chip = if rowId then p.chips[rowId] else nil
			chosen = if chip then chip.hit else nil
		end
		local ticketHit = p.ticketHit
		local ticketOn = ticketHit ~= nil and p.ticket ~= nil and p.ticket.holder.Visible
		-- A bundle's previous / next strip sits between the rail and the wardrobe row.
		local stepOn = p.focusBar.Visible
		local prevHit: GuiObject? = if stepOn then p.focusPrev.button else nil
		local nextHit: GuiObject? = if stepOn then p.focusNext.button else nil
		local direct = directOn()
		local directHit: GuiObject? = if direct then p.direct.button else nil
		Focus.apply("SHOP-01", {
			rail = p.rail,
			tray = if trayOn
				then p.trayGroup
				elseif wardrobeOn then p.itemsScroll
				elseif passShelf then passShelf.stepGroup
				else nil,
			ticket = if ticketOn then ticketHit elseif passShelf then passShelf.ticketHit else nil,
			close = p.close,
		})
		p.subRail.SelectionGroup = true
		-- The groups' containers are not themselves selectable: their links lead out of the tags
		-- and slots (the engine only follows a link set on a selectable child).
		local belowTags: GuiObject? = if prevHit
			then prevHit
			elseif passShelf then passShelf.firstHit
			elseif rowOn then chosen
			elseif directHit then directHit
			elseif ticketOn then ticketHit
			else nil
		local cosmeticsEntry = p.tags.cosmetics
		for id, entry in p.tags do
			-- COSMETICS leads down into its sub-rail; every other tag straight to its row.
			entry.hit.NextSelectionDown = if id == "cosmetics"
					and subOn
					and activeSubHit
				then activeSubHit
				else belowTags
			entry.hit.NextSelectionUp = nil
			entry.hit.NextSelectionRight = nil
		end
		for _, entry in p.subTags do
			entry.hit.NextSelectionUp = if cosmeticsEntry then cosmeticsEntry.hit else nil
			entry.hit.NextSelectionDown = belowTags
			entry.hit.NextSelectionLeft = nil
			entry.hit.NextSelectionRight = nil
		end
		if lastHit then
			lastHit.NextSelectionRight = p.close
		end
		p.close.NextSelectionLeft = lastHit
		p.close.NextSelectionDown = if ticketOn then ticketHit else nil
		local rowButtons: { GuiObject } = {}
		for _, button in p.slots do
			table.insert(rowButtons, button)
		end
		for _, chip in p.chips do
			table.insert(rowButtons, chip.hit)
		end
		for _, button in rowButtons do
			button.NextSelectionUp = prevHit or upperHit
			button.NextSelectionDown = if ticketOn then ticketHit else nil
		end
		-- The Monster Trunk's picker sits between the tags above and the crate tags below: the crate
		-- tags go up to the chosen monster, the monster tags go up to the rail and down to the crate.
		local pickOn = p.pickScroll.Visible
		local pickChosen: GuiObject? = nil
		local wantedMonster = ShopSceneView.crateMonster(view, st)
		for id, chip in p.pickChips do
			if id == wantedMonster then
				pickChosen = chip.hit
			end
			chip.hit.NextSelectionUp = upperHit
			chip.hit.NextSelectionDown = chosen
			chip.hit.NextSelectionLeft = nil
			chip.hit.NextSelectionRight = nil
			chip.hit.Selectable = pickOn and not confirmOn
		end
		if pickOn and pickChosen then
			for _, chip in p.chips do
				chip.hit.NextSelectionUp = pickChosen
			end
		end
		p.focusPrev.button.NextSelectionUp = activeHit
		p.focusPrev.button.NextSelectionDown = chosen
		p.focusPrev.button.NextSelectionLeft = nil
		p.focusPrev.button.NextSelectionRight = nextHit
		p.focusNext.button.NextSelectionUp = activeHit
		p.focusNext.button.NextSelectionDown = chosen
		p.focusNext.button.NextSelectionLeft = prevHit
		p.focusNext.button.NextSelectionRight = if ticketOn then ticketHit else nil
		if ticketHit then
			ticketHit.NextSelectionUp = if rowOn then chosen else upperHit
			ticketHit.NextSelectionLeft = directHit
			ticketHit.NextSelectionRight = nil
		end
		p.direct.button.NextSelectionUp = activeHit
		p.direct.button.NextSelectionRight = if ticketOn then ticketHit else nil
		p.direct.button.NextSelectionLeft = nil
		-- On the CRATES counter the button's row is above the crate tags; the picker (if shown) is
		-- to its right.
		p.direct.button.NextSelectionDown = if st.category == "crates" then chosen else nil
		if st.category == "crates" and pickOn and pickChosen then
			p.direct.button.NextSelectionRight = pickChosen
		end
		-- The confirm card is a modal: while it is up nothing behind it takes the selection, and
		-- its two buttons link to each other.
		local blocked = confirmOn
		for _, entry in p.tags do
			entry.hit.Selectable = not blocked
		end
		for _, entry in p.subTags do
			entry.hit.Selectable = not blocked
		end
		p.direct.button.Selectable = direct and not blocked
		p.focusPrev.button.Selectable = stepOn and not blocked
		p.focusNext.button.Selectable = stepOn and not blocked
		p.close.Selectable = not blocked
		if ticketHit then
			ticketHit.Selectable = ticketOn and not blocked
		end
		p.confirmOpen.button.NextSelectionRight = p.confirmBack.button
		p.confirmOpen.button.NextSelectionLeft = nil
		p.confirmBack.button.NextSelectionLeft = p.confirmOpen.button
		p.confirmBack.button.NextSelectionRight = nil
	end

	-- Dynamic content ------------------------------------------------------------------------------
	local function styleTag(entry: Tag, active: boolean, live: boolean, animate: boolean)
		entry.shape.setMaterial(if active then "candle" else "paperRaised")
		entry.dot.Visible = active
		-- A shelf that went live once the catalog arrived reads like the other live tags.
		entry.word.TextColor3 = if live then Theme.text.onPaper else Theme.text.onPaperSecondary
		local holder_ = entry.shape.holder
		local lean = if active or reduced then 0 else TAG_TILTS[(entry.order - 1) % #TAG_TILTS + 1]
		holder_.Rotation = lean
		if animate and active then
			-- A tag lifts level and gets its wax dot (STAMP_HIT).
			Motion.stamp(entry.dot)
		end
		holder_.Position = UDim2.new(0.5, 0, 0, if active then 0 else 6)
	end

	-- The top-rail tags and the COSMETICS sub-rail tags: the open shelf's are lit.
	local function restyleTags(animate: boolean)
		local p = paper
		if not p then
			return
		end
		local activeTop = ShopSceneView.activeTop(st)
		for _, tag in ShopSceneView.topRail(view) do
			local entry = p.tags[tag.id]
			if entry then
				styleTag(entry, tag.id == activeTop, tag.state == "live", animate)
			end
		end
		-- The sub-rail is shown only while a cosmetic sub-shelf is open.
		local subOn = activeTop == "cosmetics"
		p.subGroup.Visible = subOn
		for id, entry in p.subTags do
			styleTag(entry, id == st.category, true, animate)
		end
	end

	-- Whether the stage can show this cosmetic's own art in this place (else: "Preview soon").
	local function previewReady(itemId: string): boolean
		if not scene then
			return false
		end
		local entry = ShopCosmeticsView.find(view.cosmetics, itemId)
		return scene.previewReady(itemId, if entry then entry.monsterId else nil)
	end

	-- The plate preview of an identity item (title, nameplate, banner, badge) on paper. This is the
	-- ONE place that draws it: UI/Ink/Identity renders the real recipe from the item's style.
	local function drawIdentity(
		stage: Frame,
		entry: ShopCosmeticsView.Entry,
		px: (number) -> number
	)
		local name = Players.LocalPlayer.DisplayName
		local ref = {
			id = entry.id,
			name = entry.name,
			style = IdentityStyles.keyOf(entry.previewRef),
		}
		-- A pumpkin skin has no plate recipe: its name is drawn as a paper title until the physical
		-- preview exists.
		local kind = if entry.kind == "pumpkinSkin" then "title" else entry.kind
		Identity.preview(stage, kind, ref, "paper", name, nil, px(190))
	end

	-- The PHYSICAL showcase (Presentation/Shop/IdentityDisplay): a title, tag, banner or badge as a
	-- hanging tag / placard / wax seal from the shop kit, or a whole bundle on the stage, in a
	-- transparent viewport over the room. It is mounted when the chosen item changes (the paper
	-- plate below is the fallback when the kit cannot be shown) and only moved when the canvas does.
	local display: IdentityDisplay.Display? = nil
	local displaySig: string? = nil
	local physical = false -- the showcase stands: the flat plate preview stays hidden
	local bundlePieces: { IdentityDisplayView.Piece } = {}
	local bundleFocus = 1 -- index into IdentityDisplayView.focusList (1: the whole bundle)
	local displayFailed: { [string]: boolean } = {}

	local function clearDisplay()
		if display then
			display.destroy()
			display = nil
		end
		displaySig = nil
		physical = false
	end

	-- The monster of the bundle's skin (and its emote) for the stage: the same figure the crate
	-- reveal shows (Presentation/Crate/CrateItemPreview), or none when this place lacks the art.
	local function bundleFigures(pieces: { IdentityDisplayView.Piece }): IdentityDisplay.Figures
		local skin: IdentityDisplayView.Piece? = nil
		local emote: IdentityDisplayView.Piece? = nil
		for _, piece in pieces do
			if piece.kind == "skin" and skin == nil then
				skin = piece
			elseif piece.kind == "emote" and emote == nil then
				emote = piece
			end
		end
		local reducedNow = Kit.reducedMotion()
		local monster = if skin then skin.monsterId elseif emote then emote.monsterId else nil
		return {
			skin = if skin
				then CrateItemPreview.builder({
					itemId = skin.id,
					kind = "skin",
					monsterId = skin.monsterId,
					reduced = reducedNow,
				})
				else nil,
			emote = if emote
				then CrateItemPreview.builder({
					itemId = emote.id,
					kind = "emote",
					monsterId = emote.monsterId or monster,
					reduced = reducedNow,
				})
				else nil,
			emoteItem = if emote then emote.id else nil,
			play = function(model: Model)
				model:SetAttribute(CrateItemPreview.RISEN_ATTRIBUTE, true)
			end,
		}
	end

	local function focusTexts(bundle: ShopBundleView.Bundle?)
		local p = paper
		if not p then
			return
		end
		p.focusBar.Visible = bundle ~= nil and display ~= nil
		if not bundle then
			return
		end
		local list = IdentityDisplayView.focusList(bundlePieces)
		local at = list[bundleFocus] or list[1]
		if at.id == nil then
			p.focusKicker.Text = ShopBundleView.KICKER
				.. " \u{00B7} "
				.. IdentityDisplayView.WHOLE_LABEL
			local count = string.format("%d pieces", #bundlePieces)
			local value = ShopBundleView.valueLine(bundle)
			p.focusName.Text = bundle.name
				.. ": "
				.. (if value then count .. ". " .. value else count)
		else
			p.focusKicker.Text = string.format(
				"%s \u{00B7} %d OF %d",
				IdentityDisplayView.kicker(at.kind or ""),
				bundleFocus - 1,
				#list - 1
			)
			p.focusName.Text = at.label
		end
	end

	-- Moves the bundle showcase to the previous / next piece (wrapping through the whole bundle).
	local function stepFocus(direction: number)
		if not display then
			return
		end
		local list = IdentityDisplayView.focusList(bundlePieces)
		bundleFocus = IdentityDisplayView.stepFocus(bundleFocus, direction, #list)
		AudioPlayer.play("UI_Tab")
		display.setFocus(list[bundleFocus].id, true)
		focusTexts(ShopSceneView.bundle(view, st))
	end

	-- Mounts, keeps or clears the physical showcase for the chosen identity item or bundle.
	local function showcaseTexts()
		local p = paper
		if not p then
			return
		end
		local entry = ShopSceneView.entry(view, st)
		local bundle = ShopSceneView.bundle(view, st)
		local wantEntry = entry ~= nil
			and entry.identity
			and IdentityDisplayView.isIdentityKind(entry.kind)
		if not wantEntry and not bundle then
			clearDisplay()
			p.focusBar.Visible = false
			return
		end
		local rect = ShopSceneView.showcaseRect(p.layout)
		local sample = Players.LocalPlayer.DisplayName
		local sig: string
		if bundle then
			local owned: { string } = {}
			for _, piece in bundle.items do
				table.insert(owned, if piece.owned then "1" else "0")
			end
			sig = "b:" .. bundle.id .. ":" .. table.concat(owned) .. ":" .. sample
		else
			local row = entry :: ShopCosmeticsView.Entry
			sig = "i:" .. row.id .. ":" .. (if row.owned then "1" else "0") .. ":" .. sample
		end
		if display ~= nil and displaySig == sig then
			display.setRect(UDim2.fromOffset(rect.x, rect.y), UDim2.fromOffset(rect.w, rect.h))
			physical = true
			focusTexts(bundle)
			return
		end
		clearDisplay()
		if displayFailed[sig] then
			p.focusBar.Visible = false
			return
		end
		local options: IdentityDisplay.Options = {
			parent = holder,
			position = UDim2.fromOffset(rect.x, rect.y),
			size = UDim2.fromOffset(rect.w, rect.h),
			zIndex = 22,
			reduced = Kit.reducedMotion(),
			colour = Identity.colour,
			paint = IdentityFace.paint,
			inset = if bundle then p.layout.focus.h / math.max(rect.h, 1) else 0,
			aspect = rect.w / math.max(rect.h, 1),
		}
		local ok, made = pcall(function(): IdentityDisplay.Display?
			if bundle then
				bundlePieces = ShopBundleView.displayPieces(bundle, function(id: string)
					return LaunchCatalog.DEFAULT.byId[id] :: any
				end)
				options.figures = bundleFigures(bundlePieces)
				return IdentityDisplay.bundle(bundlePieces, sample, options)
			end
			local row = entry :: ShopCosmeticsView.Entry
			return IdentityDisplay.single(IdentityDisplayView.pieceOfRow(row), sample, options)
		end)
		if not ok or made == nil then
			if not ok then
				warn("[ShopV2] the physical showcase failed (" .. tostring(made) .. "): flat plate")
			end
			displayFailed[sig] = true
			p.focusBar.Visible = false
			return
		end
		display = made
		displaySig = sig
		physical = true
		bundleFocus = 1
		focusTexts(bundle)
	end

	-- The identity preview panel: the flat plate, shown only while an identity item is on the stage
	-- and the physical showcase could not stand; redrawn only when the chosen item changes.
	local identitySig: string? = nil
	local function previewTexts()
		local p = paper
		if not p then
			return
		end
		local entry = ShopSceneView.entry(view, st)
		local on = entry ~= nil and entry.identity and not physical
		p.preview.holder.Visible = on
		if not on or not entry then
			return
		end
		if identitySig == entry.id then
			return
		end
		identitySig = entry.id
		for _, child in p.previewStage:GetChildren() do
			if not child:IsA("UIListLayout") then
				child:Destroy()
			end
		end
		drawIdentity(p.previewStage, entry, p.px)
	end

	local function slipTexts()
		local p = paper
		if not p then
			return
		end
		local slip = ShopSceneView.slip(view, st, previewReady)
		p.slip.holder.Visible = slip ~= nil
		if not slip then
			return
		end
		-- The paper tag of a cosmetic whose art is not on the stage yet.
		for _, child in p.slipTag:GetChildren() do
			child:Destroy()
		end
		p.slipTag.Visible = slip.tag ~= nil
		if slip.tag then
			Pieces.stamp({
				parent = p.slipTag,
				text = slip.tag,
				tone = "paper",
				size = p.px(12),
				tilt = 3,
				position = UDim2.fromScale(0, 0.5),
				anchor = Vector2.new(0, 0.5),
				name = "PreviewSoon",
			})
		end
		p.slipKicker.Text = slip.kicker
		p.slipName.Text = slip.name
		local image = if slip.packId then ShopArt.image(slip.packId, "icon") else nil
		p.slipIcon.Visible = image ~= nil
		if image then
			p.slipIcon.Image = image
		end
		p.slipName.Size = UDim2.new(1, if image then -p.px(64) else 0, 0, p.slipName.Size.Y.Offset)
		p.slipCoins.Visible = slip.coinsText ~= nil
		p.slipCoinsText.Text = slip.coinsText or ""
		p.slipLine.Text = slip.line
		-- A cosmetic has no Coins line, so its sentence moves up under the name.
		p.slipLine.Position =
			UDim2.fromOffset(0, if slip.coinsText then p.lineWith else p.lineWithout)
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
		-- The CRATES counter: the Coin ticket with OPEN, or none when nothing can be opened.
		if ShopSceneView.crateOn(view, st) then
			local crate = ShopCrateView.ticket(ShopSceneView.crateView(view, st), crateFlow)
			p.ticket.holder.Visible = crate ~= nil
			if p.ticketHit then
				p.ticketHit.Selectable = crate ~= nil
			end
			if not crate then
				return
			end
			p.coinIcon.Visible = true
			p.ownedSlot.Visible = false
			p.priceWord.Visible = true
			p.priceWord.Text = "COINS"
			if p.priceLabel then
				p.priceLabel.Visible = true
				p.priceLabel.Text = crate.priceText
				p.priceLabel.Position = UDim2.new(0, p.px(34), 0.04, 0)
				p.priceLabel.Size = UDim2.new(1, -p.px(34), 0.62, 0)
			end
			if p.sealLabel then
				p.sealLabel.Text = crate.label
			end
			if p.sealShape then
				p.sealShape.setMaterial(if crate.enabled then "candle" else "paperShade")
			end
			return
		end
		-- A cosmetic shelf has its own ticket (Coins, OWNED, EQUIP); the Coin packs keep theirs. A
		-- bundle's is a Robux ticket (or none: fully owned, or no product in this universe).
		local entry = ShopSceneView.entry(view, st)
		local bundle = ShopSceneView.bundle(view, st)
		if entry or bundle then
			local ticket: ShopCosmeticsView.Ticket? = nil
			if entry then
				ticket = ShopCosmeticsView.ticket(entry, cflow)
			elseif bundle then
				ticket = ShopBundleView.ticket(bundle, cflow.phase == "working") :: any
			end
			p.ticket.holder.Visible = ticket ~= nil
			if p.ticketHit then
				p.ticketHit.Selectable = ticket ~= nil
			end
			if not ticket then
				return
			end
			local priced = ticket.priceText ~= nil
			local robux = ticket.currency == "robux"
			p.coinIcon.Visible = priced and not robux
			p.ownedSlot.Visible = ticket.owned
			p.priceWord.Visible = priced
			if p.priceLabel then
				p.priceLabel.Visible = priced
				-- A premium item: the official Robux glyph and the number, like a Coin pack.
				p.priceLabel.Text = if robux
					then ShopSceneView.ROBUX_GLYPH .. (ticket.priceText or "")
					else ticket.priceText or ""
				p.priceLabel.Position = if robux
					then UDim2.fromScale(0, 0.04)
					else UDim2.new(0, p.px(34), 0.04, 0)
				p.priceLabel.Size = if robux
					then UDim2.fromScale(1, 0.62)
					else UDim2.new(1, -p.px(34), 0.62, 0)
			end
			p.priceWord.Text = if robux then "ROBUX" else "COINS"
			if p.sealLabel then
				p.sealLabel.Text = ticket.label
			end
			if p.sealShape then
				p.sealShape.setMaterial(if ticket.enabled then "candle" else "paperShade")
			end
			return
		end
		p.coinIcon.Visible = false
		p.ownedSlot.Visible = false
		p.priceWord.Text = "ROBUX"
		if p.priceLabel then
			p.priceLabel.Visible = true
			p.priceLabel.Position = UDim2.fromScale(0, 0.04)
			p.priceLabel.Size = UDim2.fromScale(1, 0.62)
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
		p.priceWord.Visible = true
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
		if ShopSceneView.crateOn(view, st) then
			-- The CRATES counter: a refused opening is one calm paper line for a few seconds.
			p.note.holder.Visible = crateFlow.phase == "failed" and os.clock() < crateNoteUntil
			p.noteLabel.Text = crateFlow.message
			return
		end
		if ShopSceneView.entry(view, st) or ShopSceneView.bundle(view, st) then
			-- A cosmetic shelf: a refused buy or equip is one calm paper line for a few seconds.
			p.note.holder.Visible = cflow.phase == "failed" and os.clock() < cosmeticNoteUntil
			p.noteLabel.Text = cflow.message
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
		local directShown = directOn()
		p.direct.holder.Visible = directShown
		-- On the CRATES counter the button sits in the row above the crate tags (left of the monster
		-- picker); on a bundle it keeps the wardrobe row's place.
		local at = if st.category == "crates" then p.layout.crateDirect else p.layout.direct
		p.direct.holder.Position = UDim2.fromOffset(at.x, at.y)
		p.direct.holder.Size = UDim2.fromOffset(at.w, at.h)
		if directShown then
			p.direct.setText(
				if st.category == "bundles"
					then ShopBundleView.PIECES_BUTTON
					else ShopCrateView.DIRECT_BUTTON
			)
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
			-- A pack not for sale in this universe has no slot (ShopSceneView.sellable).
			local forSale = ShopSceneView.sellable(view, id)
			p.slots[index].Visible = forSale
			p.marks[index].Visible = hero.tray and forSale and id == hero.packId
			p.slots[index].Selectable = hero.tray and forSale
		end
	end

	-- Chooses a cosmetic on the open shelf (defined with the other choosers below).
	local chooseItem: (id: string) -> ()
	-- Picks the Monster Trunk's monster (defined with the other choosers below).
	local chooseMonster: (id: string) -> ()

	-- Scrolls a tag strip so a tag sits fully in view (the wardrobe row, the rails).
	local revealedId: string? = nil
	local pickRevealed: string? = nil -- the Monster Trunk picker's tag last scrolled into view
	local function revealChip(scroll: ScrollingFrame, slot: GuiObject)
		local left = slot.AbsolutePosition.X - scroll.AbsolutePosition.X + scroll.CanvasPosition.X
		local right = left + slot.AbsoluteSize.X
		if left < scroll.CanvasPosition.X then
			scroll.CanvasPosition = Vector2.new(left, 0)
		elseif right > scroll.CanvasPosition.X + scroll.AbsoluteSize.X then
			scroll.CanvasPosition = Vector2.new(right - scroll.AbsoluteSize.X, 0)
		end
	end

	-- Brings a tag into view once the strip has laid out. Right after a strip is built (or its
	-- canvas grew with new tags) the tag's position is not final, so this retries a few times
	-- across the next moments, and stops as soon as the tag is fully inside the strip. This is
	-- the fix for the tag rail opening scrolled past the selected tag (P2): the old one-shot
	-- reveal ran once at 0.05 s and never again when the strip was rebuilt for the same tag.
	local function revealWhenLaidOut(scroll: ScrollingFrame, slot: GuiObject)
		local function inView(): boolean
			local left = slot.AbsolutePosition.X - scroll.AbsolutePosition.X
			return left >= -1 and left + slot.AbsoluteSize.X <= scroll.AbsoluteSize.X + 1
		end
		task.spawn(function()
			for _, wait in { 0, 0.05, 0.15, 0.4 } do
				if wait > 0 then
					task.wait(wait)
				end
				if not (alive and scroll.Parent and slot.Parent) then
					return
				end
				if scroll.AbsoluteSize.X > 0 and slot.AbsoluteSize.X > 0 then
					revealChip(scroll, slot)
					if inView() then
						return
					end
				end
			end
		end)
	end

	-- One paper tag in a strip (the wardrobe row, the Monster Trunk's picker): the shape, the word, the
	-- wax dot that marks the chosen one and the hit target. `pick` runs on activation and on focus (focus is
	-- selection: nothing is bought).
	local function makeChip(
		scroll: ScrollingFrame,
		id: string,
		label: string,
		pick: (id: string) -> ()
	): Chip
		local p = paper :: Paper
		local l = p.layout
		local slot = Instance.new("Frame")
		slot.Name = "Item_" .. id
		slot.BackgroundTransparency = 1
		slot.Size = UDim2.fromOffset(ShopSceneView.tagWidth(label, p.canvas) + 16, l.chipH)
		slot.ZIndex = 26
		slot.Parent = scroll
		local tag = Shapes.new({
			kind = "slip",
			material = "paperRaised",
			parent = slot,
			size = UDim2.new(1, 0, 0, l.chipH - 8),
			position = UDim2.new(0.5, 0, 0, 4),
			anchor = Vector2.new(0.5, 0),
			name = "Tag",
			plate = "s",
			padding = 4,
			zIndex = 27,
		})
		local word = Type.label({
			parent = tag.content,
			text = label,
			role = Theme.type.kicker,
			size = p.px(if l.phone then 15 else 14),
			color = Theme.text.onPaper,
			align = Enum.TextXAlignment.Center,
			box = UDim2.fromScale(1, 1),
			name = "Word",
			zIndex = 28,
		})
		-- The wax dot marks the chosen tag (TEMP until the authored tag art exists).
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
		hit.Name = "Hit_" .. id
		hit.Text = ""
		hit.BackgroundTransparency = 1
		hit.Size = UDim2.fromScale(1, 1)
		hit.ZIndex = 30
		hit.Parent = tag.holder
		Focus.prepare(hit)
		Feel.wire({ hit = hit, holder = tag.holder, shape = tag })
		Controls.onActivated(hit, function()
			pick(id)
		end)
		hit.SelectionGained:Connect(function()
			pick(id) -- focus is selection: nothing is bought
			revealChip(scroll, slot)
		end)
		return { slot = slot, shape = tag, dot = dot, hit = hit, word = word }
	end

	-- The wardrobe row: one paper tag per cosmetic on the open shelf. Tags are kept (not rebuilt) when
	-- the catalog is read again after a buy or an equip, so a controller's focus stays where it is.
	local function syncChips()
		local p = paper
		if not p then
			return
		end
		local entries = ShopSceneView.rows(view, st)
		local wanted: { [string]: boolean } = {}
		for _, entry in entries do
			wanted[entry.id] = true
		end
		for id, chip in p.chips do
			if not wanted[id] then
				chip.slot:Destroy()
				p.chips[id] = nil
			end
		end
		local chosenId = selectedRowId()
		for order, entry in entries do
			local chip = p.chips[entry.id]
			if not chip then
				chip = makeChip(p.itemsScroll, entry.id, entry.name, function(id: string)
					chooseItem(id)
				end)
				p.chips[entry.id] = chip
			end
			local active = chosenId ~= nil and chosenId == entry.id
			chip.slot.LayoutOrder = order
			chip.shape.setMaterial(if active then "candle" else "paperRaised")
			chip.dot.Visible = active
			chip.hit.Selectable = true
			-- An item that cannot be bought or worn yet reads quieter.
			chip.word.TextColor3 = if entry.quiet
				then Theme.text.onPaperSecondary
				else Theme.text.onPaper
		end
		p.itemsScroll.Visible = #entries > 0
		-- The chosen tag starts in view (the strip could open scrolled past it, e.g. a Hub focus on
		-- a far monster, or the strip rebuilt on a resize). It is revealed when the choice changes,
		-- and again after any rebuild (`revealedId` is reset by build), so a catalog re-read never
		-- snaps back a strip the player scrolled by hand.
		local activeChip = if chosenId then p.chips[chosenId] else nil
		if activeChip and chosenId and chosenId ~= revealedId then
			revealedId = chosenId
			revealWhenLaidOut(p.itemsScroll, activeChip.slot)
		end
	end

	-- The Monster Trunk's picker: one tag per OWNED monster, "Vampire · 3 left" or the honest reason it
	-- cannot be opened ("Ghost · all owned", "Witch · too few left"). Shown only with the Monster Trunk
	-- on the counter; a tag that cannot be opened reads quieter but stays choosable (the slip says why).
	local function syncPicker()
		local p = paper
		if not p then
			return
		end
		local choices = ShopSceneView.monsterChoices(view, st)
		local wanted: { [string]: boolean } = {}
		for _, choice in choices do
			wanted[choice.id] = true
		end
		for id, chip in p.pickChips do
			if not wanted[id] then
				chip.slot:Destroy()
				p.pickChips[id] = nil
			end
		end
		local chosen = ShopSceneView.crateMonster(view, st)
		for order, choice in choices do
			local chip = p.pickChips[choice.id]
			if not chip then
				chip = makeChip(p.pickScroll, choice.id, choice.label, function(id: string)
					chooseMonster(id)
				end)
				p.pickChips[choice.id] = chip
			end
			-- The label follows the catalog (a buy elsewhere changes the count).
			if chip.word.Text ~= choice.label then
				chip.word.Text = choice.label
				chip.slot.Size = UDim2.fromOffset(
					ShopSceneView.tagWidth(choice.label, p.canvas) + 16,
					p.layout.chipH
				)
			end
			local active = chosen ~= nil and chosen == choice.id
			chip.slot.LayoutOrder = order
			chip.shape.setMaterial(if active then "candle" else "paperRaised")
			chip.dot.Visible = active
			chip.hit.Selectable = true
			chip.word.TextColor3 = if choice.canOpen
				then Theme.text.onPaper
				else Theme.text.onPaperSecondary
		end
		p.pickScroll.Visible = #choices > 0
		local activeChip = if chosen then p.pickChips[chosen] else nil
		if activeChip and chosen and chosen ~= pickRevealed then
			pickRevealed = chosen
			revealWhenLaidOut(p.pickScroll, activeChip.slot)
		end
	end

	-- The odds slip (CRATES): the summary sentences on top, every item's own percentage in a list
	-- that scrolls. Rows are redrawn only when the catalog changed them.
	local function oddsTexts()
		local p = paper
		if not p then
			return
		end
		local on = ShopSceneView.crateOn(view, st)
		p.odds.holder.Visible = on
		if not on then
			return
		end
		local slip = ShopCrateView.oddsSlip(ShopSceneView.crateView(view, st))
		p.oddsSummary.Text = table.concat(slip.lines, "\n")
		-- The summary's height from its text (a wrapped line may take two), so the list starts under it.
		local size = p.oddsLineSize
		local perLine = math.max(12, math.floor((p.layout.odds.w - 40) / (size * 0.52)))
		local lines = 0
		for _, line in slip.lines do
			lines += math.max(1, math.ceil(#line / perLine))
		end
		local summaryH = lines * math.ceil(size * 1.32) + 4
		p.oddsSummary.Size = UDim2.new(1, 0, 0, summaryH)
		local top = p.px(16) + 8 + summaryH + 8
		p.oddsScroll.Position = UDim2.fromOffset(0, top)
		p.oddsScroll.Size = UDim2.new(1, 0, 1, -top)
		p.oddsScroll.Visible = #slip.rows > 0
		-- The paper is as tall as its words (Studio review: a two-item pool left a tall blank sheet),
		-- never taller than the space the layout reserved; a long list scrolls inside it.
		local wanted = top + #slip.rows * (math.ceil(size * 1.5) + 2) + p.px(40)
		local l = p.layout.odds
		p.odds.holder.Size = UDim2.fromOffset(l.w, math.min(l.h, wanted))
		local parts: { string } = {}
		for _, row in slip.rows do
			table.insert(
				parts,
				row.id
					.. ":"
					.. tostring(row.bps)
					.. ":"
					.. row.name
					.. ":"
					.. (row.kindLabel or "")
			)
		end
		local sig = table.concat(parts, "|")
		if sig == oddsSig then
			return
		end
		oddsSig = sig
		for _, child in p.oddsScroll:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		local rowH = math.ceil(size * 1.5)
		for order, row in slip.rows do
			local line = Instance.new("Frame")
			line.Name = "Odds_" .. row.id
			line.BackgroundTransparency = 1
			line.BorderSizePixel = 0
			line.Size = UDim2.new(1, -p.px(8), 0, rowH)
			line.LayoutOrder = order
			line.ZIndex = 28
			line.Parent = p.oddsScroll
			Type.label({
				parent = line,
				text = if row.kindLabel then row.kindLabel .. " · " .. row.name else row.name,
				role = Theme.type.body,
				size = size,
				color = Theme.text.onPaper,
				box = UDim2.new(1, -p.px(78), 1, 0),
				name = "Name",
				scaled = true,
				zIndex = 29,
			})
			Type.label({
				parent = line,
				text = row.percentText,
				role = Theme.type.caption,
				size = size,
				color = Theme.text.onPaperSecondary,
				align = Enum.TextXAlignment.Right,
				box = UDim2.new(0, p.px(74), 1, 0),
				position = UDim2.new(1, -p.px(74), 0, 0),
				name = "Percent",
				zIndex = 29,
			})
		end
	end

	-- The confirm card (CRATES): up only after OPEN on the ticket, and only while an opening is
	-- still possible.
	local function confirmTexts()
		local p = paper
		if not p then
			return
		end
		if confirmKind == "monster" or confirmKind == "item" then
			-- Only while what is on the stage can still be bought.
			local entry = ShopSceneView.entry(view, st)
			local ticket = if entry then ShopCosmeticsView.ticket(entry, cflow) else nil
			local wanted = if confirmKind == "monster" then "buyMonster" else "buy"
			local still = entry ~= nil
				and ticket ~= nil
				and ticket.enabled
				and ticket.action == wanted
			if confirmOn and not still then
				confirmOn = false
			end
			if confirmOn and entry then
				local confirm = ShopCosmeticsView.confirm(entry)
				p.confirmTitle.Text = confirm.title
				p.confirmPrice.Text = confirm.priceText
				p.confirmBody.Text = table.concat(confirm.lines, "\n")
				p.confirmOpen.setText(confirm.open)
				p.confirmBack.setText(confirm.back)
			end
		else
			local ticket = ShopCrateView.ticket(ShopSceneView.crateView(view, st), crateFlow)
			if
				confirmOn and not (ShopSceneView.crateOn(view, st) and ticket and ticket.enabled)
			then
				confirmOn = false
			end
			if confirmOn then
				local confirm = ShopCrateView.confirm(ShopSceneView.crateView(view, st))
				p.confirmTitle.Text = confirm.title
				p.confirmPrice.Text = confirm.priceText
				p.confirmBody.Text = table.concat(confirm.lines, "\n")
				p.confirmOpen.setText(confirm.open)
				p.confirmBack.setText(confirm.back)
			end
		end
		-- The card's layer stays up while its Motion.panelOut leaves.
		p.confirmLayer.Visible = confirmOn or confirmClosing
		-- Kit modal: input paused behind it, B steps back, controller focus kept inside.
		if confirmOn and not confirmModal then
			confirmModal = true
			Kit.openModal("shopConfirm", function()
				closeConfirm(true)
			end, p.confirmLayer)
		elseif not confirmOn and confirmModal then
			confirmModal = false
			Kit.closeModal("shopConfirm")
		end
	end

	-- Mounts, keeps or clears the PATRON shelf for the open category.
	local function passShelfTexts()
		local p = paper
		local want = p ~= nil and ShopSceneView.passesOn(view, st)
		if passShelf and (not want or passShelfPaper ~= p) then
			passShelf.destroy()
			passShelf = nil
			passShelfPaper = nil
		end
		if not want or not p or passShelf then
			return
		end
		passShelfPaper = p
		passShelf = ShopPassShelf.mount({
			layer = p.layer,
			viewports = holder,
			layout = p.layout,
			px = p.px,
			reduced = Kit.reducedMotion(),
			state = hooks.state,
			refresh = hooks.refresh,
			toast = hooks.toast,
		})
	end

	local function render()
		syncChips()
		syncPicker()
		showcaseTexts()
		passShelfTexts()
		previewTexts()
		slipTexts()
		ticketTexts()
		noteTexts()
		signTexts()
		trayTexts()
		oddsTexts()
		confirmTexts()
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

	-- Centres a tag on its phone strip (the strip's tags run off both edges).
	local function centreTag(strip: ScrollingFrame, tag: Tag?)
		if not tag then
			return
		end
		local holder_ = tag.shape.holder.Parent :: GuiObject
		local target = holder_.AbsolutePosition.X
			- strip.AbsolutePosition.X
			+ strip.CanvasPosition.X
			+ holder_.AbsoluteSize.X / 2
			- strip.AbsoluteSize.X / 2
		Motion.tween(strip, 0.2, { CanvasPosition = Vector2.new(math.max(target, 0), 0) })
	end

	-- A new selection (a top tag or a sub-shelf): restyle the rails, swap the slip and the stage.
	local function applySelection(next: ShopSceneView.State)
		if next == st then
			return
		end
		local groupBefore = ShopSceneView.activeTop(st)
		st = next
		AudioPlayer.play("UI_Tab")
		restyleTags(true)
		render()
		swapSlip()
		show(true)
		local p = paper
		if p and p.layout.phone then
			centreTag(p.rail, p.tags[ShopSceneView.activeTop(st)])
			if ShopSceneView.activeTop(st) == "cosmetics" then
				-- The sub-rail has just appeared (or changed shelf): its open tag starts in view.
				local tag = p.subTags[st.category]
				if tag and groupBefore ~= "cosmetics" then
					revealWhenLaidOut(p.subRail, tag.shape.holder.Parent :: GuiObject)
				else
					centreTag(p.subRail, tag)
				end
			end
		end
	end

	-- Telemetry only (Handlers/UxReportHandlers): never waits, never fails the shop.
	local function report(event: string, value: string?)
		if value == nil then
			return
		end
		task.spawn(pcall, Session.request, "ux.report", { event = event, value = value })
	end

	-- A leaf shelf (a sub-shelf tag, or any shelf by id).
	local function chooseCategory(id: ShopSceneView.CategoryId)
		report("store_visit", id)
		applySelection(ShopSceneView.selectCategory(view, st, id))
	end

	-- A top-rail tag: COSMETICS opens the sub-shelf last used (else the first one with content).
	local function chooseTop(id: ShopSceneView.TopId)
		report("store_visit", id)
		applySelection(ShopSceneView.selectGroup(view, st, id))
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

	chooseItem = function(id: string)
		local next = ShopSceneView.selectItem(view, st, id)
		if next == st then
			return
		end
		report("store_preview", UxReport.previewValue(id))
		if ShopSceneView.crateOn(view, st) then
			report("crate_view", id) -- a crate of the lineup (the server allowlists the type)
		end
		st = next
		AudioPlayer.play("UI_Press_Secondary")
		render()
		swapSlip()
		show(true)
	end

	-- The Monster Trunk's monster: the slip, the odds, the ticket and the confirm card follow it. A
	-- different monster is a different pool, so a pending request id (a retry after an unconfirmed
	-- save) is never reused for it (the id is kept per crate and monster).
	chooseMonster = function(id: string)
		local next = ShopSceneView.selectMonster(view, st, id)
		if next == st then
			return
		end
		report("crate_pick", id)
		st = next
		AudioPlayer.play("UI_Press_Secondary")
		render()
		swapSlip()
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

	-- The Coins on hand count to `target`. Overlapping counts (a buy answering while a pack's count
	-- still runs) must not leave an older target on the label: whichever finishes last, the label
	-- ends on the latest value (`displayed`, the newest server answer).
	local balanceStamp = 0
	local function countLabel(label: TextLabel, from: number, target: number)
		balanceStamp += 1
		local stamp = balanceStamp
		Motion.count(label, from, target, Pieces.number, function()
			if alive and label.Parent and (stamp ~= balanceStamp or displayed ~= target) then
				label.Text = Pieces.number(displayed or target)
			end
		end)
	end

	-- The balance counts up in the same beat as the stamp.
	local function countBalance()
		local p = paper
		if not p then
			return
		end
		local label = p.balanceLabel
		local function to(target: number?)
			if typeof(target) ~= "number" or not displayed or target <= displayed then
				return
			end
			local from = displayed
			displayed = target
			countLabel(label, from, target)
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
			-- The shelves' prices, canBuy and the Coins are the server's: read them again now that the
			-- pack is saved, or a Coin cosmetic stays "not enough Coins" until the shop is reopened.
			if view.open then
				task.spawn(readCatalog)
			end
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

	-- Cosmetic shelves --------------------------------------------------------------------------------
	-- The Coins on hand follow the LATEST server answer, up or down: a catalog read, a purchase
	-- result's `balance`, a pack's saved grant. (P2: the count used to refresh only on a catalog
	-- read that could fail, and only upward after a pack, so it went stale after purchases.)
	local function setBalance(coins: number)
		local from = displayed
		displayed = coins
		local p = paper
		if not p then
			return
		end
		if from == nil then
			-- The first balance we learn (the Hub view had none): the pill appears with it.
			p.balanceLabel.Text = Pieces.number(coins)
			p.balancePill.holder.Visible = true
		elseif from ~= coins then
			countLabel(p.balanceLabel, from, coins)
			local node = p.balanceLabel.Parent
			if node and node:IsA("GuiObject") then
				Motion.squash(node) -- LIGHT_BOUNCE
			end
		end
	end

	-- The `balance` in a purchase's durable answer (store.buyCosmetic / buyMonster / openCrate).
	local function applyBalance(data: any)
		if typeof(data) == "table" and typeof(data.balance) == "number" then
			setBalance(data.balance)
		end
	end

	-- Reads the server's catalog (owned, equipped, price, Coins) and redraws the shelves. Yields.
	function readCatalog(): boolean
		local result = Session.request("store.catalog", {})
		if not alive then
			return false
		end
		local data = result.data
		if not (result.ok and typeof(data) == "table") then
			return false
		end
		catalogData = data
		view = ShopSceneView.build(hooks.state() or state, {
			day = today(),
			catalog = catalogData,
			worn = wornOverride,
			emoteSlots = emoteSlotsOf(hooks.state() or state),
		})
		if typeof(data.coins) == "number" then
			setBalance(data.coins)
		end
		-- A category that left the rail cannot stay open.
		if not ShopSceneView.category(view, st.category) then
			st = ShopSceneView.initial()
		end
		-- The Hub's open request (Books.open("store", focusId)): open on that item's category with
		-- it previewed. Applied once; nothing is bought or equipped by it.
		local wanted = focusId
		if wanted then
			focusId = nil
			local focused = ShopSceneView.focusState(view, st, wanted)
			if focused then
				st = focused
			end
		end
		-- A paid premium item the server now reports owned: its receipt was saved.
		local controller = premium
		local waitingFor = if controller then controller.waitingFor() else nil
		if controller and waitingFor then
			local entry = ShopCosmeticsView.find(view.cosmetics, waitingFor)
			local bundle = ShopBundleView.find(view.bundles, waitingFor)
			if (entry and entry.owned) or (bundle and bundle.owned) then
				task.defer(controller.owned, waitingFor)
			end
		end
		local p = paper
		if p then
			if ShopSceneView.railSignature(view) ~= railSig then
				-- Real shelves arrived (or left): the rail is rebuilt for them.
				build(p.canvas)
			end
			restyleTags(false)
			render()
			show(false)
		end
		return true
	end

	local function failCosmetic(itemId: string, code: string?)
		cflow = ShopCosmeticsView.failed(itemId, code)
		cosmeticNoteUntil = os.clock() + ShopV2.NOTE_SECONDS
		AudioPlayer.play("UI_Back")
		if scene then
			scene.knock()
		end
		render()
		task.delay(ShopV2.NOTE_SECONDS, function()
			if alive then
				render()
			end
		end)
	end

	-- The Coins and the shelf after a Coin purchase answered ok: read again, then the receipt beat.
	local function afterPurchase(entry: ShopCosmeticsView.Entry)
		pending = nil
		-- Still WAITING while the shelf is read again, so the ticket never flickers.
		readCatalog()
		hooks.refresh() -- the HUD's Coins follow the server
		cflow = ShopCosmeticsView.idle()
		if not alive then
			return
		end
		AudioPlayer.play("UI_Success")
		if scene then
			scene.confirm()
		end
		showReceipt(entry.name)
		render()
	end

	-- BUY on the confirm card (a Coin cosmetic): store.buyCosmetic with a request id. The ticket then
	-- reads OWNED / EQUIP NOW from the server's saved answer.
	local function buyItem()
		local entry = ShopSceneView.entry(view, st)
		local ticket = if entry then ShopCosmeticsView.ticket(entry, cflow) else nil
		if not (entry and ticket and ticket.enabled and ticket.action == "buy") then
			render()
			return
		end
		local bought = entry
		cflow = ShopCosmeticsView.working(bought.id)
		render()
		task.spawn(function()
			-- A fresh request id per purchase; a retry after an unconfirmed save replays its own.
			local fresh = "shop-" .. (string.gsub(HttpService:GenerateGUID(false), "-", ""))
			local requestId = ShopCosmeticsView.requestFor(pending, bought.id, fresh)
			pending = { itemId = bought.id, requestId = requestId }
			local result = Session.request("store.buyCosmetic", {
				requestId = requestId,
				itemId = bought.id,
			})
			if not alive then
				return
			end
			if not result.ok then
				if not ShopCosmeticsView.keepPending(result.code) then
					pending = nil
				end
				failCosmetic(bought.id, result.code)
				return
			end
			applyBalance(result.data)
			afterPurchase(bought)
		end)
	end

	-- EQUIP NOW on a monster: it becomes the lead of the saved loadout (loadout.save, the same
	-- intent the Locker and the unlock reveal use; the server checks ownership and the round gate).
	local function equipMonster(entry: ShopCosmeticsView.Entry)
		cflow = ShopCosmeticsView.working(entry.id)
		render()
		task.spawn(function()
			local latest = hooks.state() or state
			local request = ShopCosmeticsView.loadoutRequest(
				entry.monsterId,
				if latest then latest.locker else nil
			)
			local result = Session.request("loadout.save", request)
			if not alive then
				return
			end
			if not result.ok then
				failCosmetic(entry.id, result.code)
				return
			end
			wornOverride = entry.monsterId
			readCatalog()
			hooks.refresh() -- the Locker and the plaza body follow the saved loadout
			cflow = ShopCosmeticsView.idle()
			if not alive then
				return
			end
			AudioPlayer.play("UI_Press_Primary")
			render()
		end)
	end

	-- The ticket on the open cosmetic: BUY asks for the confirm card (Coins) or Roblox's prompt
	-- (Robux); EQUIP NOW equips. The server answers; the shelf is read again afterwards.
	local function actOnItem()
		local entry = ShopSceneView.entry(view, st)
		local bundle = ShopSceneView.bundle(view, st)
		if (not entry and not bundle) or cflow.phase == "working" then
			return
		end
		if bundle then
			-- A bundle is a Robux purchase through Roblox's prompt; the pieces arrive only with the
			-- server's saved receipt (the catalog then shows them owned).
			local bundleTicket = ShopBundleView.ticket(bundle, false)
			if not (bundleTicket and bundleTicket.enabled) then
				return
			end
			cflow = ShopCosmeticsView.working(bundle.id)
			render()
			local controller = premium
			if controller then
				controller.buy(ShopBundleView.offer(bundle))
			else
				failCosmetic(bundle.id, "SERVICE_UNAVAILABLE")
			end
			return
		end
		if not entry then
			return
		end
		local ticket = ShopCosmeticsView.ticket(entry, cflow)
		local action = if ticket and ticket.enabled then ticket.action else nil
		if not action then
			return
		end
		if action == "viewMastery" then
			local openMastery = hooks.mastery
			if openMastery and entry.monsterId ~= "" then
				openMastery(entry.monsterId)
			end
			return
		end
		if action == "buyMonster" then
			-- The paper confirm card first; nothing is sent from here.
			openConfirm("monster")
			return
		end
		if action == "buy" then
			openConfirm("item")
			return
		end
		if action == "equipMonster" then
			equipMonster(entry)
			return
		end
		cflow = ShopCosmeticsView.working(entry.id)
		render()
		if action == "robuxBuy" then
			-- Roblox's prompt; the item arrives only with the server's saved receipt (premiumEvent).
			local controller = premium
			if controller then
				controller.buy(entry)
			else
				failCosmetic(entry.id, "SERVICE_UNAVAILABLE")
			end
			return
		end
		task.spawn(function()
			-- An identity item fills a profile slot and names no monster (equipRequest).
			local result = Session.request("store.equip", ShopCosmeticsView.equipRequest(entry))
			if not alive then
				return
			end
			if not result.ok then
				failCosmetic(entry.id, result.code)
				return
			end
			-- Still WAITING while the shelf is read again, so the ticket never flickers.
			readCatalog()
			hooks.refresh() -- the plaza body wears a new skin at once
			cflow = ShopCosmeticsView.idle()
			if not alive then
				return
			end
			AudioPlayer.play("UI_Press_Primary")
			render()
		end)
	end

	-- A premium (Robux) purchase's steps (ShopPurchase.cosmetic). WAITING holds until the server's
	-- saved receipt (the push, or the catalog showing the item owned); a cancel or failure is calm.
	local premiumToken = 0
	local function premiumEvent(event: ShopPurchase.CosmeticEvent, itemId: string)
		if not alive then
			return
		end
		if event == "cancelled" then
			cflow = ShopCosmeticsView.idle()
			AudioPlayer.play("UI_Back")
			render()
		elseif event == "failed" then
			failCosmetic(itemId, "SERVICE_UNAVAILABLE")
		elseif event == "waiting" then
			-- Fallback for a lost push: re-read the catalog every few seconds for a while.
			premiumToken += 1
			local token = premiumToken
			task.spawn(function()
				local waited = 0
				while
					alive
					and token == premiumToken
					and waited < ShopPurchase.POLL_LIMIT_SECONDS
				do
					task.wait(ShopPurchase.POLL_SECONDS)
					waited += ShopPurchase.POLL_SECONDS
					local controller = premium
					if not (alive and token == premiumToken and controller) then
						return
					end
					if controller.waitingFor() ~= itemId then
						return
					end
					readCatalog()
				end
			end)
		elseif event == "granted" then
			premiumToken += 1
			readCatalog()
			hooks.refresh()
			cflow = ShopCosmeticsView.idle()
			if not alive then
				return
			end
			AudioPlayer.play("UI_Success")
			if scene then
				scene.confirm()
			end
			local entry = ShopCosmeticsView.find(view.cosmetics, itemId)
			local bundle = ShopBundleView.find(view.bundles, itemId)
			showReceipt(if entry then entry.name elseif bundle then bundle.name else itemId)
			render()
		end
	end
	premium = ShopPurchase.cosmetic(premiumEvent)

	-- The CRATES counter's actions -------------------------------------------------------------------------
	local function failCrate(code: string?)
		crateFlow = ShopCrateView.failed(code)
		crateNoteUntil = os.clock() + ShopV2.NOTE_SECONDS
		AudioPlayer.play("UI_Back")
		if scene then
			scene.knock()
		end
		render()
		task.delay(ShopV2.NOTE_SECONDS, function()
			if alive then
				render()
			end
		end)
	end

	-- OPEN on the ticket: the paper confirm card comes up (price and odds line restated). Nothing is
	-- sent yet.
	openConfirm = function(kind: "crate" | "monster" | "item")
		local p = paper
		if not p or confirmOn then
			return
		end
		if kind == "monster" or kind == "item" then
			local entry = ShopSceneView.entry(view, st)
			local ticket = if entry then ShopCosmeticsView.ticket(entry, cflow) else nil
			local wanted = if kind == "monster" then "buyMonster" else "buy"
			if not (ticket and ticket.enabled and ticket.action == wanted) then
				return
			end
		else
			if not ShopSceneView.crateOn(view, st) then
				return
			end
			local ticket = ShopCrateView.ticket(ShopSceneView.crateView(view, st), crateFlow)
			if not (ticket and ticket.enabled) then
				return
			end
		end
		confirmKind = kind
		confirmOn = true
		confirmClosing = false
		p.confirmCard.holder.Interactable = true
		AudioPlayer.play("UI_Press_Secondary")
		render()
		Motion.paperSettle(p.confirmCard.holder, 0)
		-- A controller lands on the safe answer; a second A opens.
		Focus.start(p.confirmBack.button)
	end

	-- The card leaves with Motion.panelOut (it stops taking input at once; Reduced Motion: now).
	local function dismissConfirmCard()
		local p = paper
		if not p then
			return
		end
		local node = p.confirmCard.holder
		local rest, lean = node.Position, node.Rotation
		confirmClosing = true
		Motion.panelOut(node, "feedback", function()
			confirmClosing = false
			if node.Parent then
				node.Position = rest
				node.Rotation = lean
				node.Interactable = true
				Motion.scaleOf(node).Scale = 1
			end
			if alive and paper == p then
				p.confirmLayer.Visible = confirmOn
			end
		end)
	end

	closeConfirm = function(refocus: boolean)
		if not confirmOn then
			return
		end
		confirmOn = false
		dismissConfirmCard()
		render()
		local p = paper
		if refocus and p and p.ticketHit and p.ticket and p.ticket.holder.Visible then
			Focus.start(p.ticketHit)
		end
	end

	-- After the reveal closes (or an equip was accepted): read the shop again so the Coins and the
	-- pool are the server's, and hand the controller its place back.
	local function afterReveal(refocus: boolean)
		if not alive then
			return
		end
		task.spawn(function()
			readCatalog()
			hooks.refresh()
			local p = paper
			if refocus and alive and p then
				local ticketOn = p.ticket ~= nil and p.ticket.holder.Visible and p.ticketHit ~= nil
				local entry = p.subTags[st.category] or p.tags[ShopSceneView.activeTop(st)]
				local target: GuiObject? = if ticketOn
					then p.ticketHit
					else if entry then entry.hit else nil
				if target then
					Focus.start(target)
				end
			end
		end)
	end

	-- BUY on the confirm card (MONSTERS): store.buyMonster with a request id. The price, the level
	-- gate and ownership are all the server's; the unlock reveal plays once the purchase is SAVED
	-- (its own first-view rule skips the copy UnlockController starts from the server's push).
	local function buyMonster()
		local entry = ShopSceneView.entry(view, st)
		local ticket = if entry then ShopCosmeticsView.ticket(entry, cflow) else nil
		if confirmOn then
			confirmOn = false
			dismissConfirmCard()
		end
		if not (entry and ticket and ticket.enabled and ticket.action == "buyMonster") then
			render()
			return
		end
		local monsterId = entry.id
		cflow = ShopCosmeticsView.working(monsterId)
		render()
		task.spawn(function()
			-- A retry after an unconfirmed save replays its own id; anything else is a fresh purchase.
			local fresh = "shop-" .. (string.gsub(HttpService:GenerateGUID(false), "-", ""))
			local requestId = ShopCosmeticsView.requestFor(pending, monsterId, fresh)
			pending = { itemId = monsterId, requestId = requestId }
			local result = Session.request("store.buyMonster", {
				requestId = requestId,
				monsterId = monsterId,
			})
			if not alive then
				return
			end
			if not result.ok then
				if not ShopCosmeticsView.keepPending(result.code) then
					pending = nil
				end
				failCosmetic(monsterId, result.code)
				readCatalog() -- show the server's truth (Coins, level, ownership)
				return
			end
			pending = nil
			applyBalance(result.data)
			readCatalog()
			hooks.refresh() -- the HUD's Coins follow the server
			cflow = ShopCosmeticsView.idle()
			if not alive then
				return
			end
			AudioPlayer.play("UI_Success")
			render()
			-- The reveal's primary is EQUIP NOW (loadout.save); either way the shop reads itself again.
			MonsterUnlockReveal.play(monsterId, {
				onEquipped = function()
					wornOverride = monsterId
					afterReveal(false)
				end,
				onClosed = function()
					afterReveal(true)
				end,
			})
		end)
	end

	-- OPEN on the confirm card: store.openCrate with a request id, then the reveal plays the server's
	-- result over the shop. The roll, the charge and the grant are all the server's.
	local function openCrate()
		if not ShopSceneView.crateOn(view, st) or crateFlow.phase == "working" then
			return
		end
		local ticket = ShopCrateView.ticket(ShopSceneView.crateView(view, st), crateFlow)
		if confirmOn then
			confirmOn = false
			dismissConfirmCard()
		end
		if not (ticket and ticket.enabled) then
			render()
			return
		end
		-- What the odds slip printed: the reveal repeats it afterwards.
		local shown = ShopSceneView.crateView(view, st)
		crateFlow = ShopCrateView.working()
		render()
		task.spawn(function()
			-- A retry after an unconfirmed save replays its own id; anything else is a fresh opening.
			local fresh = "shop-" .. (string.gsub(HttpService:GenerateGUID(false), "-", ""))
			-- The pending id is per crate (and monster): a retry never reuses another crate's id.
			local requestId = ShopCrateView.requestFor(cratePending, fresh, shown)
			cratePending = { itemId = ShopCrateView.pendingKey(shown), requestId = requestId }
			local which = ShopCrateView.request(shown)
			-- The odds the slip showed (items and basis points, naming the crate and the monster):
			-- the server refuses, nothing charged, if anything in them moved.
			local result = Session.request("store.openCrate", {
				requestId = requestId,
				oddsSnapshot = shown.snapshot,
				crateType = which.crateType,
				monsterId = which.monsterId,
			})
			if not alive then
				return
			end
			local answer = result.data
			if not (result.ok and typeof(answer) == "table" and typeof(answer.ref) == "string") then
				if not ShopCrateView.keepPending(result.code) then
					cratePending = nil
				end
				failCrate(result.code)
				-- The shop may have moved on (Coins spent elsewhere, the pool emptied): show the truth.
				if not ShopCrateView.keepPending(result.code) then
					readCatalog()
				end
				return
			end
			cratePending = nil
			applyBalance(answer)
			local itemId: string = answer.ref
			local row: { [string]: any }? = nil
			local items = if catalogData then catalogData.items else nil
			if typeof(items) == "table" then
				for _, item in items do
					if typeof(item) == "table" and item.id == itemId then
						row = item
					end
				end
			end
			-- Still WAITING while the shop is read again, so the ticket never flickers.
			readCatalog()
			hooks.refresh() -- the HUD's Coins follow the server
			crateFlow = ShopCrateView.idle()
			if not alive then
				return
			end
			render()
			-- The crate the server opened (its answer names it; a replay of a receipt from before the
			-- lineup has none and keeps the one the player chose). The reveal derives the item's own
			-- presentation (a monster in its skin or idle, or the real identity treatment) from the
			-- catalog row.
			local crateType: string = if typeof(answer.crateType) == "string"
				then answer.crateType
				else shown.crateType
			CrateReveal.play(holder, {
				itemId = itemId,
				item = row,
				odds = {
					manifestVersion = shown.version,
					priceCoins = shown.price,
					pool = shown.pool,
					skippedOwned = shown.skipped,
				},
				replay = answer.replay == true,
				monsterId = shown.wornMonster,
				crateType = crateType,
			}, {
				onClosed = function()
					afterReveal(true)
				end,
				onEquipped = function()
					afterReveal(false)
				end,
			})
		end)
	end

	-- The paper layer -----------------------------------------------------------------------------------
	function build(c: UiLayout.Canvas)
		local previous = paper
		if previous then
			previous.layer:Destroy()
		end
		railSig = ShopSceneView.railSignature(view)
		-- The wardrobe strip and the identity preview are rebuilt with the layer: reveal the chosen
		-- tag again and redraw the preview.
		revealedId = nil
		pickRevealed = nil
		identitySig = nil
		local l = ShopSceneView.layout(c, view, frame)
		if scene then
			scene.setPhone(l.phone)
		end
		local function px(size: number): number
			return UiLayout.readablePx(size, c.s)
		end
		local layer = blank(holder, "Paper", 24)
		local tagsByCategory: { [string]: Tag } = {}
		local subTagsByCategory: { [string]: Tag } = {}

		-- One strip of small paper tags: the top rail and the COSMETICS sub-rail share it. On a
		-- phone a strip scrolls with a visible "more" nib; the tags are focusable (focus previews,
		-- A / tap enters).
		type StripItem = { id: string, label: string, live: boolean, choose: () -> () }
		local function addStrip(
			parent: Instance,
			name: string,
			area: UiLayout.Rect,
			more: boolean,
			items: { StripItem },
			out: { [string]: Tag }
		): (ScrollingFrame, Frame)
			-- The holder carries the strip and its nibs so the sub-rail can be hidden as one.
			local group = blank(parent, name .. "Group", 25)
			local rail = Instance.new("ScrollingFrame")
			rail.Name = name
			rail.BackgroundTransparency = 1
			rail.BorderSizePixel = 0
			rail.CanvasSize = UDim2.new()
			rail.AutomaticCanvasSize = Enum.AutomaticSize.X
			rail.ScrollingDirection = Enum.ScrollingDirection.X
			rail.ScrollBarThickness = 0
			rail.Selectable = false
			rail.ClipsDescendants = true
			rail.ZIndex = 25
			place(rail, area)
			rail.Parent = group
			local railPad = Instance.new("UIPadding")
			railPad.PaddingLeft = UDim.new(0, 4)
			railPad.PaddingRight = UDim.new(0, 28)
			railPad.Parent = rail
			Pieces.list(rail, 8, true, Enum.HorizontalAlignment.Left).VerticalAlignment =
				Enum.VerticalAlignment.Center

			local order = 0
			for _, item in items do
				order += 1
				local slot = Instance.new("Frame")
				slot.Name = item.id
				slot.BackgroundTransparency = 1
				slot.Size = UDim2.fromOffset(ShopSceneView.tagWidth(item.label, c), l.tagH + 8)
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
				local word = Type.label({
					parent = tag.content,
					text = item.label,
					role = Theme.type.kicker,
					size = px(if l.phone then 16 else 14),
					color = if item.live then Theme.text.onPaper else Theme.text.onPaperSecondary,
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
				hit.Name = "Hit_" .. item.id
				hit.Text = ""
				hit.BackgroundTransparency = 1
				hit.Size = UDim2.fromScale(1, 1)
				hit.ZIndex = 30
				hit.Parent = tag.holder
				Focus.prepare(hit)
				Feel.wire({ hit = hit, holder = tag.holder, shape = tag })
				Controls.onActivated(hit, function()
					item.choose()
				end)
				hit.SelectionGained:Connect(function()
					-- Focus previews the shelf; A / tap enters it (docs: the camera starts to dolly).
					item.choose()
					revealChip(rail, slot)
				end)
				out[item.id] = { shape = tag, dot = dot, hit = hit, word = word, order = order }
			end

			-- The "more" affordance: edge fades with a nib, hidden when there is nothing further.
			if more then
				local function edge(edgeName: string, right: boolean): Frame
					local f = Instance.new("Frame")
					f.Name = edgeName
					f.BorderSizePixel = 0
					f.BackgroundColor3 = Theme.palette.deepMoon
					f.BackgroundTransparency = 0.15
					f.AnchorPoint = Vector2.new(if right then 1 else 0, 0)
					f.Position = UDim2.fromOffset(if right then area.x + area.w else area.x, area.y)
					f.Size = UDim2.fromOffset(px(34), area.h)
					f.ZIndex = 31
					f:SetAttribute("TempArt", "railMore")
					local gradient = Instance.new("UIGradient")
					-- Keypoints must run in time order (Studio phone review: the reversed pair threw
					-- and stopped the paper layer after the rail): clear at the rail side, solid at
					-- the fade's outer edge.
					gradient.Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, if right then 1 else 0.05),
						NumberSequenceKeypoint.new(1, if right then 0.05 else 1),
					})
					gradient.Parent = f
					local nib = Icons.new("back", px(20), f, Theme.state.focus)
					nib.AnchorPoint = Vector2.new(0.5, 0.5)
					nib.Position = UDim2.fromScale(if right then 0.7 else 0.3, 0.5)
					if right then
						nib.Rotation = 180
					end
					f.Parent = group
					return f
				end
				local moreRight = edge("MoreRight", true)
				local moreLeft = edge("MoreLeft", false)
				local function nibs()
					local range = rail.AbsoluteCanvasSize.X - rail.AbsoluteSize.X
					moreRight.Visible = rail.CanvasPosition.X < range - 2
					moreLeft.Visible = rail.CanvasPosition.X > 2
				end
				rail:GetPropertyChangedSignal("CanvasPosition"):Connect(nibs)
				rail:GetPropertyChangedSignal("AbsoluteCanvasSize"):Connect(nibs)
				nibs()
			end
			return rail, group
		end

		local topItems: { StripItem } = {}
		for _, tag in ShopSceneView.topRail(view) do
			table.insert(topItems, {
				id = tag.id :: string,
				label = tag.label,
				live = tag.state == "live",
				choose = function()
					chooseTop(tag.id)
				end,
			})
		end
		local rail = addStrip(layer, "Rail", l.rail, l.railMore, topItems, tagsByCategory)
		-- The COSMETICS sub-rail, right under the top rail; shown only while a sub-shelf is open.
		local subItems: { StripItem } = {}
		for _, category in ShopSceneView.subRail(view) do
			table.insert(subItems, {
				id = category.id :: string,
				label = category.label,
				live = true,
				choose = function()
					chooseCategory(category.id)
				end,
			})
		end
		local subRail, subGroup =
			addStrip(layer, "SubRail", l.subRail, l.subRailMore, subItems, subTagsByCategory)
		subGroup.Visible = ShopSceneView.activeTop(st) == "cosmetics"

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
		-- Always built, hidden until a balance is known, so a later server answer can show it.
		local balanceRow, balanceLabel = Pieces.coins(balancePill.content, displayed or 0, px(20))
		balanceRow.AnchorPoint = Vector2.new(0.5, 0.5)
		balanceRow.Position = UDim2.fromScale(0.5, 0.5)
		balancePill.holder.Visible = displayed ~= nil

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
		local lineWith = coinsY + px(26) + 6
		local slipLine = Type.label({
			parent = slip.content,
			text = "",
			role = Theme.type.body,
			size = px(if l.compact then 14 else 16),
			color = Theme.text.onPaperSecondary,
			wrap = true,
			box = UDim2.new(1, 0, 0, px(20)),
			position = UDim2.fromOffset(0, lineWith),
			name = "Line",
			zIndex = 28,
		})
		-- "Preview soon": a paper tag hung on the slip's lower edge for a cosmetic whose own art is not
		-- on the stage yet (the stage then shows the default look, never a broken model).
		local slipTag = blank(slip.holder, "PreviewTagSlot", 31)
		slipTag.Size = UDim2.fromOffset(px(150), px(30))
		slipTag.AnchorPoint = Vector2.new(0, 0.65)
		slipTag.Position = UDim2.new(0, px(12), 1, 0)
		slipTag.Visible = false
		local slipStamp = blank(slip.content, "StampSlot", 30)
		slipStamp.Size = UDim2.fromOffset(px(110), px(34))
		slipStamp.AnchorPoint = Vector2.new(1, 0)
		slipStamp.Position = UDim2.fromScale(1, 0)
		-- A Coin pack's icon (art/launch/monetization/coin_packs, UX/ShopArt): drawn only once its
		-- PNG is uploaded; until then (id 0) it stays hidden and the slip keeps its TEMP look.
		local slipIcon = Instance.new("ImageLabel")
		slipIcon.Name = "PackIcon"
		slipIcon.BackgroundTransparency = 1
		slipIcon.BorderSizePixel = 0
		slipIcon.ScaleType = Enum.ScaleType.Fit
		slipIcon.AnchorPoint = Vector2.new(1, 0)
		slipIcon.Position = UDim2.new(1, 0, 0, px(38))
		slipIcon.Size = UDim2.fromOffset(px(56), px(56))
		slipIcon.ZIndex = 29
		slipIcon.Visible = false
		slipIcon.Parent = slip.content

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
		local priceWord = Type.label({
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
		-- A Coin item prices in Coins with the Coin glyph; an owned one shows the OWNED stamp instead.
		local priceCoin = Icons.new("coin", px(28), priceBox)
		priceCoin.AnchorPoint = Vector2.new(0, 0.5)
		priceCoin.Position = UDim2.fromScale(0, 0.35)
		priceCoin.ZIndex = 30
		priceCoin.Visible = false
		local ownedSlot = blank(priceBox, "OwnedSlot", 30)
		ownedSlot.Visible = false
		Pieces.stamp({
			parent = ownedSlot,
			text = ShopCosmeticsView.OWNED,
			tone = "success",
			size = px(20),
			tilt = -6,
			position = UDim2.fromScale(0, 0.5),
			anchor = Vector2.new(0, 0.5),
			name = "Owned",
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
			-- Inside the round seal, not its square: a long verb (MASTERY) shrinks to fit the wax.
			box = UDim2.fromScale(0.74, 0.5),
			position = UDim2.fromScale(0.5, 0.5),
			anchor = Vector2.new(0.5, 0.5),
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
				if ShopSceneView.crateOn(view, st) then
					local crate = ShopCrateView.ticket(ShopSceneView.crateView(view, st), crateFlow)
					return crate ~= nil and crate.enabled
				end
				local entry = ShopSceneView.entry(view, st)
				if entry then
					local t = ShopCosmeticsView.ticket(entry, cflow)
					return t ~= nil and t.enabled
				end
				local bundle = ShopSceneView.bundle(view, st)
				if bundle then
					local t = ShopBundleView.ticket(bundle, cflow.phase == "working")
					return t ~= nil and t.enabled
				end
				local flow = if purchase then purchase.flow() else CoinShopView.idle()
				local t = ShopSceneView.ticket(view, st, flow)
				return t ~= nil and t.enabled
			end,
		})
		Controls.onActivated(ticketHit, function()
			-- One line per press that ends in nothing, so a dead BUY is diagnosable from a live
			-- client log (live private-dev 2026-10-18: a monster BUY did nothing on PC).
			local function refused(why: string, extra: string?)
				warn(
					string.format(
						"[Shop] BUY did nothing: %s (category=%s item=%s pack=%s%s)",
						why,
						tostring(st.category),
						tostring(st.item),
						tostring(st.pack),
						if extra then " " .. extra else ""
					)
				)
			end
			if ShopSceneView.crateOn(view, st) then
				-- OPEN: the paper confirm card comes up first; nothing is sent from here.
				local crate = ShopCrateView.ticket(ShopSceneView.crateView(view, st), crateFlow)
				if crate and crate.enabled then
					Motion.stamp(sealShape.holder, 0) -- STAMP_HIT on press
				end
				openConfirm("crate")
				return
			end
			local openBundle = ShopSceneView.bundle(view, st)
			if openBundle then
				local bt = ShopBundleView.ticket(openBundle, cflow.phase == "working")
				if bt and bt.enabled then
					Motion.stamp(sealShape.holder, 0) -- STAMP_HIT on press
				end
				actOnItem()
				return
			end
			if ShopSceneView.entry(view, st) then
				-- A cosmetic: BUY (store.buyCosmetic) or EQUIP (store.equip); the server decides.
				local entry = ShopSceneView.entry(view, st)
				local t = if entry then ShopCosmeticsView.ticket(entry, cflow) else nil
				if t and t.enabled then
					Motion.stamp(sealShape.holder, 0) -- STAMP_HIT on press
				else
					refused(
						"item ticket off",
						string.format(
							"entry=%s state=%s owned=%s canBuy=%s reason=%s phase=%s",
							tostring(entry and entry.id),
							tostring(t and t.state),
							tostring(entry and entry.owned),
							tostring(entry and entry.canBuy),
							tostring(entry and entry.reason),
							tostring(cflow.phase)
						)
					)
				end
				actOnItem()
				return
			end
			local tile = ShopSceneView.buyTile(view, st)
			local flow = if purchase then purchase.flow() else CoinShopView.idle()
			local t = ShopSceneView.ticket(view, st, flow)
			if not (tile and purchase and t and t.enabled) then
				refused(
					"pack ticket off",
					string.format(
						"tile=%s purchase=%s ticket=%s enabled=%s",
						tostring(tile ~= nil),
						tostring(purchase ~= nil),
						tostring(t ~= nil),
						tostring(t and t.enabled)
					)
				)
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
			Controls.onActivated(button, function()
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

		-- The wardrobe row (SKINS, EMOTES): one paper tag per cosmetic, in the tray's place. Scrolls
		-- when the tags outgrow the row; the tags are drawn by `syncChips`.
		local itemsScroll = Instance.new("ScrollingFrame")
		itemsScroll.Name = "Wardrobe"
		itemsScroll.BackgroundTransparency = 1
		itemsScroll.BorderSizePixel = 0
		itemsScroll.CanvasSize = UDim2.new()
		itemsScroll.AutomaticCanvasSize = Enum.AutomaticSize.X
		itemsScroll.ScrollingDirection = Enum.ScrollingDirection.X
		itemsScroll.ScrollBarThickness = 0
		itemsScroll.Selectable = false
		itemsScroll.ClipsDescendants = true
		itemsScroll.Visible = false
		itemsScroll.ZIndex = 26
		place(itemsScroll, l.wardrobe)
		itemsScroll.Parent = layer
		Pieces.list(itemsScroll, 8, true, Enum.HorizontalAlignment.Center).VerticalAlignment =
			Enum.VerticalAlignment.Center

		-- The Monster Trunk's monster picker: one tag per owned monster, in the row above the crate
		-- tags (right of "SHOP THE SHELVES"); drawn by `syncPicker`.
		local pickScroll = Instance.new("ScrollingFrame")
		pickScroll.Name = "MonsterPicker"
		pickScroll.BackgroundTransparency = 1
		pickScroll.BorderSizePixel = 0
		pickScroll.CanvasSize = UDim2.new()
		pickScroll.AutomaticCanvasSize = Enum.AutomaticSize.X
		pickScroll.ScrollingDirection = Enum.ScrollingDirection.X
		pickScroll.ScrollBarThickness = 0
		pickScroll.Selectable = false
		pickScroll.ClipsDescendants = true
		pickScroll.Visible = false
		pickScroll.ZIndex = 26
		place(pickScroll, l.picker)
		pickScroll.Parent = layer
		Pieces.list(pickScroll, 8, true, Enum.HorizontalAlignment.Left).VerticalAlignment =
			Enum.VerticalAlignment.Center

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

		-- The identity PLATE PREVIEW (titles, tags, flair): in the sign's place, a paper panel with the
		-- item drawn on it (`drawIdentity`). Shown only while an identity item is on the stage.
		local preview = Shapes.new({
			kind = "panel",
			material = "paperRaised",
			parent = layer,
			size = UDim2.fromOffset(l.sign.w, l.sign.h),
			position = UDim2.fromOffset(l.sign.x, l.sign.y),
			name = "IdentityPreview",
			plate = "m",
			padding = 16,
			tilt = -1.2,
			zIndex = 25,
		})
		preview.holder.Visible = false
		Type.label({
			parent = preview.content,
			text = "ON YOUR PROFILE",
			role = Theme.type.kicker,
			size = px(13),
			color = Theme.text.onPaperSecondary,
			box = UDim2.new(1, 0, 0, px(16)),
			name = "Kicker",
			zIndex = 28,
		})
		local previewStage = blank(preview.content, "Stage", 28)
		previewStage.Size = UDim2.new(1, 0, 1, -px(24))
		previewStage.Position = UDim2.fromOffset(0, px(22))
		do
			local stageList = Instance.new("UIListLayout")
			stageList.FillDirection = Enum.FillDirection.Vertical
			stageList.HorizontalAlignment = Enum.HorizontalAlignment.Center
			stageList.VerticalAlignment = Enum.VerticalAlignment.Center
			stageList.SortOrder = Enum.SortOrder.LayoutOrder
			stageList.Padding = UDim.new(0, 6)
			stageList.Parent = previewStage
		end

		-- The bundle showcase's previous / next strip, over the bottom of the physical display: the
		-- piece in focus, "n OF m", and two paper buttons (a controller steps with them too).
		local focusBar = blank(layer, "BundleFocus", 26)
		Kit.place(focusBar, l.focus)
		focusBar.Visible = false
		local stepW = math.max(l.focus.h, px(48))
		local focusPrevButton = Controls.button({
			parent = focusBar,
			text = "<",
			style = "paper",
			size = UDim2.fromOffset(stepW, l.focus.h),
			position = UDim2.fromOffset(0, 0),
			name = "PreviousPiece",
			onClick = function()
				stepFocus(-1)
			end,
		})
		focusPrevButton.holder.ZIndex = 27
		local focusNextButton = Controls.button({
			parent = focusBar,
			text = ">",
			style = "paper",
			size = UDim2.fromOffset(stepW, l.focus.h),
			position = UDim2.new(1, -stepW, 0, 0),
			name = "NextPiece",
			onClick = function()
				stepFocus(1)
			end,
		})
		focusNextButton.holder.ZIndex = 27
		local focusCaption = Shapes.new({
			kind = "tag",
			material = "paperRaised",
			parent = focusBar,
			size = UDim2.new(1, -(stepW + 8) * 2, 1, 0),
			position = UDim2.fromOffset(stepW + 8, 0),
			name = "Caption",
			plate = "s",
			padding = 4,
			zIndex = 26,
		})
		local focusKicker = Type.label({
			parent = focusCaption.content,
			text = "",
			role = Theme.type.kicker,
			size = px(12),
			color = Theme.text.onPaperSecondary,
			align = Enum.TextXAlignment.Center,
			box = UDim2.fromScale(1, 0.4),
			name = "Kicker",
			scaled = true,
			zIndex = 28,
		})
		local focusName = Type.label({
			parent = focusCaption.content,
			text = "",
			role = Theme.type.caption,
			size = px(16),
			color = Theme.text.onPaper,
			align = Enum.TextXAlignment.Center,
			box = UDim2.fromScale(1, 0.58),
			position = UDim2.fromScale(0, 0.4),
			name = "Name",
			scaled = true,
			zIndex = 28,
		})

		-- "SHOP THE SHELVES": from the CRATES counter (or the restricted-crate sign) to the direct
		-- shelf that sells what the trunk holds.
		local directButton = Controls.button({
			parent = layer,
			text = ShopCrateView.DIRECT_BUTTON,
			style = "paper",
			size = UDim2.fromOffset(l.direct.w, l.direct.h),
			position = UDim2.fromOffset(l.direct.x, l.direct.y),
			name = "ShopTheShelves",
			onClick = function()
				local target = ShopSceneView.directState(view, st)
				if target then
					applySelection(target)
				end
			end,
		})
		directButton.holder.ZIndex = 27
		directButton.holder.Visible = false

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

		-- The odds slip (CRATES): disclosed BEFORE the confirm step, as plain text on the same screen.
		-- It never carries the price (ONE price per view, on the ticket).
		local oddsLineSize = px(if l.phone or l.compact then 14 else 16)
		local oddsSlip = Shapes.new({
			kind = "slip",
			material = "paperRaised",
			parent = layer,
			size = UDim2.fromOffset(l.odds.w, l.odds.h),
			position = UDim2.fromOffset(l.odds.x, l.odds.y),
			name = "Odds",
			plate = "m",
			padding = 14,
			-- Never tilted: Roblox does not clip under a rotated GuiObject, so a leaning slip let
			-- the scrolling odds list draw past the paper (live check 2026-10-22, Curio Trunk).
			zIndex = 25,
		})
		oddsSlip.holder.Visible = false
		Type.label({
			parent = oddsSlip.content,
			text = ShopCrateView.ODDS_TITLE,
			role = Theme.type.kicker,
			size = px(13),
			color = Theme.text.onPaperSecondary,
			box = UDim2.new(1, 0, 0, px(16)),
			name = "Title",
			zIndex = 28,
		})
		local oddsSummary = Type.label({
			parent = oddsSlip.content,
			text = "",
			role = Theme.type.body,
			size = oddsLineSize,
			color = Theme.text.onPaper,
			wrap = true,
			alignY = Enum.TextYAlignment.Top,
			box = UDim2.new(1, 0, 0, px(60)),
			position = UDim2.fromOffset(0, px(16) + 8),
			name = "Summary",
			zIndex = 28,
		})
		local oddsScroll = Instance.new("ScrollingFrame")
		oddsScroll.Name = "Items"
		oddsScroll.BackgroundTransparency = 1
		oddsScroll.BorderSizePixel = 0
		oddsScroll.CanvasSize = UDim2.new()
		oddsScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
		oddsScroll.ScrollingDirection = Enum.ScrollingDirection.Y
		oddsScroll.ScrollBarThickness = 3
		oddsScroll.ScrollBarImageColor3 = Theme.palette.candleDeep
		oddsScroll.Selectable = false
		oddsScroll.ClipsDescendants = true
		oddsScroll.ZIndex = 27
		oddsScroll.Parent = oddsSlip.content
		local oddsList = Instance.new("UIListLayout")
		oddsList.FillDirection = Enum.FillDirection.Vertical
		oddsList.SortOrder = Enum.SortOrder.LayoutOrder
		oddsList.Padding = UDim.new(0, 2)
		oddsList.Parent = oddsScroll

		-- The confirm card: a paper card over a dimmed shop. The scrim swallows touches so nothing
		-- behind it is pressed; NOT YET (or B) steps back, OPEN sends the request.
		local confirmLayer = blank(layer, "Confirm", 50)
		confirmLayer.Visible = false
		local scrim = Instance.new("TextButton")
		scrim.Name = "Scrim"
		scrim.Text = ""
		scrim.AutoButtonColor = false
		scrim.Active = true -- swallows every click and touch: nothing under the card is pressed
		scrim.Selectable = false
		scrim.BorderSizePixel = 0
		scrim.BackgroundColor3 = Theme.surface.scrim
		scrim.BackgroundTransparency = 0.35
		scrim.Size = UDim2.fromScale(1, 1)
		scrim.ZIndex = 1
		scrim.Parent = confirmLayer
		local card = Shapes.new({
			kind = "panel",
			material = "paperRaised",
			parent = confirmLayer,
			size = UDim2.fromOffset(l.confirm.w, l.confirm.h),
			position = UDim2.fromOffset(l.confirm.x, l.confirm.y),
			name = "Card",
			plate = "m",
			padding = if l.phone then 14 else 22,
			tilt = 0.8,
			zIndex = 5,
		})
		local confirmTitle = Type.label({
			parent = card.content,
			text = ShopCrateView.CONFIRM_TITLE,
			role = Theme.type.screen,
			size = px(if l.phone then 24 else 30),
			color = Theme.text.onPaper,
			box = UDim2.new(1, 0, 0, px(if l.phone then 30 else 38)),
			name = "Title",
			scaled = true,
			zIndex = 52,
		})
		local priceRowY = px(if l.phone then 30 else 38) + 6
		local priceRow = blank(card.content, "Price", 52)
		priceRow.Size = UDim2.new(1, 0, 0, px(30))
		priceRow.Position = UDim2.fromOffset(0, priceRowY)
		local confirmCoin = Icons.new("coin", px(26), priceRow)
		confirmCoin.AnchorPoint = Vector2.new(0, 0.5)
		confirmCoin.Position = UDim2.fromScale(0, 0.5)
		confirmCoin.ZIndex = 53
		local confirmPrice = Type.label({
			parent = priceRow,
			text = "",
			role = Theme.type.currency,
			size = px(26),
			color = Theme.text.onPaper,
			box = UDim2.new(0, px(90), 1, 0),
			position = UDim2.fromOffset(px(34), 0),
			name = "Amount",
			zIndex = 53,
		})
		Type.label({
			parent = priceRow,
			text = "COINS",
			role = Theme.type.kicker,
			size = px(13),
			color = Theme.text.onPaperSecondary,
			box = UDim2.new(0, px(80), 1, 0),
			position = UDim2.fromOffset(px(34) + px(90), 0),
			name = "Word",
			zIndex = 53,
		})
		local confirmBody = Type.label({
			parent = card.content,
			text = "",
			role = Theme.type.body,
			size = px(if l.phone then 14 else 16),
			color = Theme.text.onPaperSecondary,
			wrap = true,
			alignY = Enum.TextYAlignment.Top,
			box = UDim2.new(1, 0, 0, px(60)),
			position = UDim2.fromOffset(0, priceRowY + px(30) + 8),
			name = "Odds",
			zIndex = 52,
		})
		local buttonH = l.confirmOpen.h
		local confirmOpenButton = Controls.button({
			parent = card.content,
			text = ShopCrateView.CONFIRM_OPEN,
			style = "candle",
			size = UDim2.new(0.5, -6, 0, buttonH),
			position = UDim2.fromScale(0, 1),
			anchor = Vector2.new(0, 1),
			name = "ConfirmOpen",
			onClick = function()
				if confirmKind == "monster" then
					buyMonster()
				elseif confirmKind == "item" then
					buyItem()
				else
					openCrate()
				end
			end,
		})
		confirmOpenButton.holder.ZIndex = 54
		local confirmBackButton = Controls.button({
			parent = card.content,
			text = ShopCrateView.CONFIRM_BACK,
			style = "paper",
			size = UDim2.new(0.5, -6, 0, buttonH),
			position = UDim2.fromScale(1, 1),
			anchor = Vector2.new(1, 1),
			name = "ConfirmBack",
			onClick = function()
				closeConfirm(true)
			end,
		})
		confirmBackButton.holder.ZIndex = 54
		oddsSig = nil

		paper = {
			odds = oddsSlip,
			oddsSummary = oddsSummary,
			oddsScroll = oddsScroll,
			oddsLineSize = oddsLineSize,
			confirmLayer = confirmLayer,
			confirmCard = card,
			confirmTitle = confirmTitle,
			confirmPrice = confirmPrice,
			confirmBody = confirmBody,
			confirmOpen = confirmOpenButton,
			confirmBack = confirmBackButton,
			layer = layer,
			layout = l,
			canvas = c,
			px = px,
			tags = tagsByCategory,
			subTags = subTagsByCategory,
			subGroup = subGroup,
			subRail = subRail,
			itemsScroll = itemsScroll,
			chips = {},
			pickScroll = pickScroll,
			pickChips = {},
			slipTag = slipTag,
			lineWith = lineWith,
			lineWithout = coinsY,
			coinIcon = priceCoin,
			priceWord = priceWord,
			ownedSlot = ownedSlot,
			rail = rail,
			slip = slip,
			slipKicker = slipKicker,
			slipName = slipName,
			slipCoins = slipCoins,
			slipCoinsText = slipCoinsText,
			slipLine = slipLine,
			slipStamp = slipStamp,
			slipIcon = slipIcon,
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
			preview = preview,
			previewStage = previewStage,
			focusBar = focusBar,
			focusPrev = focusPrevButton,
			focusNext = focusNextButton,
			focusKicker = focusKicker,
			focusName = focusName,
			direct = directButton,
			note = note,
			noteLabel = noteLabel,
			balancePill = balancePill,
			balanceLabel = balanceLabel,
			close = close,
		}
		if confirmModal then
			-- The layer was rebuilt (a resize): the modal keeps focus inside the new one.
			Kit.openModal("shopConfirm", function()
				closeConfirm(true)
			end, confirmLayer)
		end
		restyleTags(false)
		render()
		if previous ~= nil and Focus.directional() then
			local entry = subTagsByCategory[st.category]
				or tagsByCategory[ShopSceneView.activeTop(st)]
			if entry then
				Focus.start(entry.hit)
			end
		end
		-- The open tags start in view on a freshly built strip.
		do
			local top = tagsByCategory[ShopSceneView.activeTop(st)]
			if top then
				revealWhenLaidOut(rail, top.shape.holder.Parent :: GuiObject)
			end
			local sub = subTagsByCategory[st.category]
			if sub then
				revealWhenLaidOut(subRail, sub.shape.holder.Parent :: GuiObject)
			end
		end
		-- Entering the shop: the rail drops in (PAPER_SETTLE, staggered), the slip settles.
		if previous == nil then
			local index = 0
			for _, category in ShopSceneView.topRail(view) do
				local entry = tagsByCategory[category.id]
				if entry and category.id ~= ShopSceneView.activeTop(st) then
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
		local entry = p0.tags[ShopSceneView.activeTop(st)]
		start = if entry then entry.hit else nil
	end

	-- B / Esc, one level at a time for a controller: confirm card, then ticket, then the wardrobe row
	-- (or "SHOP THE SHELVES"), then the sub-rail / top tag; B on the COSMETICS sub-rail closes the
	-- sub-shelf (the shop returns to FEATURED with its tag focused); B on a top tag closes the shop
	-- (false: the caller closes). Every step lands on a visible, focusable control.
	local function back(): boolean
		local p = paper
		-- B / Esc on the confirm card steps back to the ticket first.
		if confirmOn then
			closeConfirm(true)
			return true
		end
		if not p or not Focus.directional() then
			return false
		end
		local selected = GuiService.SelectedObject
		if not selected then
			return false
		end
		-- One step back lands on a different, visible control; anything else lets the shop close, so B/Esc can
		-- never loop on the same control.
		local function step(target: GuiObject?): boolean
			if target == nil or target == selected or not target.Visible then
				return false
			end
			GuiService.SelectedObject = target
			return true
		end
		local topId = ShopSceneView.activeTop(st)
		-- The tag above the row: the open sub-shelf's, else the open top tag.
		local upper: GuiObject? = nil
		local subEntry = if topId == "cosmetics" then p.subTags[st.category] else nil
		local topEntry = p.tags[topId]
		if subEntry then
			upper = subEntry.hit
		elseif topEntry then
			upper = topEntry.hit
		end
		local ticketHit = p.ticketHit
		if ticketHit and selected == ticketHit then
			local hero = ShopSceneView.hero(view, st)
			local target: GuiObject? = nil
			local rowId = selectedRowId()
			if hero.tray then
				for index, id in ShopKitContract.PACK_ORDER do
					if id == st.pack then
						target = p.slots[index]
					end
				end
			elseif rowId and p.chips[rowId] then
				target = p.chips[rowId].hit
			elseif directOn() then
				target = p.direct.button
			else
				target = upper
			end
			return step(target)
		end
		if selected == p.direct.button then
			return step(if topEntry then topEntry.hit else nil)
		end
		-- A bundle's previous / next strip steps back to the tag above it.
		if selected == p.focusPrev.button or selected == p.focusNext.button then
			return step(upper)
		end
		local rowButtons: { GuiObject } = {}
		for _, slot in p.slots do
			table.insert(rowButtons, slot)
		end
		for _, chip in p.chips do
			table.insert(rowButtons, chip.hit)
		end
		for _, button in rowButtons do
			if selected == button then
				return step(upper)
			end
		end
		-- On the COSMETICS sub-rail: close the sub-shelf and land on FEATURED.
		for _, entry in p.subTags do
			if selected == entry.hit then
				applySelection(ShopSceneView.selectCategory(view, st, "featured"))
				local featured = p.tags.featured
				if featured then
					GuiService.SelectedObject = featured.hit
				end
				return true
			end
		end
		return false
	end

	-- The cosmetic shelves need the server's catalog (`store.catalog`: owned, equipped, price, Coins).
	-- It is read once on opening; a store that is off here answers an error and the SKINS and
	-- EMOTES tags stay "coming soon".
	if view.open then
		task.spawn(readCatalog)
	end

	local function destroy()
		if not alive then
			return
		end
		alive = false
		if confirmModal then
			confirmModal = false
			Kit.closeModal("shopConfirm")
		end
		restoreChat()
		restoreCoreGui()
		stopProbe()
		Players.LocalPlayer:SetAttribute(MusicState.SHOP_ATTRIBUTE, false)
		if purchase then
			purchase.destroy()
		end
		if premium then
			premium.destroy()
		end
		clearDisplay()
		if passShelf then
			passShelf.destroy()
			passShelf = nil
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
		if confirmModal then
			confirmModal = false
			Kit.closeModal("shopConfirm")
		end
		restoreChat()
		restoreCoreGui()
		stopProbe()
		Players.LocalPlayer:SetAttribute(MusicState.SHOP_ATTRIBUTE, false)
		if purchase then
			purchase.destroy()
		end
		if premium then
			premium.destroy()
		end
		clearDisplay()
		if scene then
			scene.destroy()
		end
	end)

	return { holder = holder, start = start, back = back, destroy = destroy }
end

return ShopV2
