--!strict
-- The Hub's books (FINAL_PASS_V1_1 §2): Locker, Shop (the Curiosity Shop), Mastery and Profile from
-- the Gate Ticket's index tabs; Rewards from its seal beside Settings; Ranked and Custom from
-- PLAY's mode card. Each is a night sheet (places are night) holding paper things, apart from the
-- Shop, a full-canvas room. One book at a time; B / the close seal closes it and focus returns to
-- where it came from. Every number comes from query.hub (UX/HubViews), every action is an intent
-- the server validates. Ranked: the rank and the queue once the server unlocks it, its
-- eligibility checklist until then (Hub/RankedPanel).
--
-- Every book is a Kit modal ("hubBook"): while one is open or closing, the Hub's own controls
-- (PLAY, the tabs, the seals) are inert (UX/InputOwnership, UI/Ink/InputGate).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MonsterCatalog = require(Shared:WaitForChild("Catalog"):WaitForChild("MonsterCatalog"))
local UX = Shared:WaitForChild("UX")
local HubViews = require(UX:WaitForChild("HubViews"))
local MonsterSelectView = require(UX:WaitForChild("MonsterSelectView"))
local RetentionView = require(UX:WaitForChild("RetentionView"))
local RosterView = require(UX:WaitForChild("RosterView"))
local SliceViews = require(UX:WaitForChild("SliceViews"))
local StoreView = require(UX:WaitForChild("StoreView"))

local UI = script.Parent.Parent.Parent
local Theme = require(UI.Theme)
local Kit = require(UI.Kit)
local ChatShade = require(UI.ChatShade)
local Session = require(UI.Session)
local Ink = UI:WaitForChild("Ink")
local Shapes = require(Ink.Shapes)
local Controls = require(Ink.Controls)
local Pieces = require(Ink.Pieces)
local Type = require(Ink.Type)
local Icons = require(Ink.Icons)
local Focus = require(Ink.Focus)
local Feel = require(Ink.Feel)
local Motion = require(Ink.Motion)
local EmotePanel = require(script.Parent.EmotePanel) -- EMOTE HOOK
local MasteryPanel = require(script.Parent.MasteryPanel) -- MASTERY HOOK
local ProfileBook = require(script.Parent.ProfileBook)
local RetentionPanel = require(script.Parent.RetentionPanel) -- RETENTION HOOK
local RankedPanel = require(script.Parent.RankedPanel) -- RANKED HOOK
local CuriosityShop = require(script.Parent.CuriosityShop) -- INTERNAL Coins table tester (DevStoreTable)
local ShopV2 = require(script.Parent.ShopV2) -- the Curiosity Shop (storePreview)
local CustomPanel = require(script.Parent.CustomPanel) -- CUSTOM HOOK (Custom Matches)

local Books = {}

export type Context = {
	root: Frame,
	state: () -> { [string]: any }?,
	refresh: () -> (),
	onOpened: (string?) -> (), -- the open tab id (nil when closed)
}

local open: { id: string, holder: Frame }? = nil
local context: Context

-- The Roblox chat window spreads over the left of the screen on hover and takes clicks meant for a
-- book (live check 2026-10-18: CREATE in the Custom book opened chat instead). While a book is open
-- the window is hidden; closing the book releases its hold once (UI/ChatShade counts the holds, so
-- the shop's late close never shows chat over the Locker that replaced it).
local releaseChat: (() -> ())? = nil

local function hideChat()
	if releaseChat then
		return
	end
	releaseChat = ChatShade.hold()
end

local function showChat()
	local release = releaseChat
	releaseChat = nil
	if release then
		release()
	end
end

local TITLES: { [string]: { kicker: string, title: string } } = {
	locker = { kicker = "Your monster", title = "Locker" },
	mastery = { kicker = "Ten candles each", title = "Mastery" },
	rewards = { kicker = "Today", title = "Rewards" },
	profile = { kicker = Session.player.DisplayName, title = "Profile" },
	ranked = { kicker = "Solo queue", title = "Ranked" },
	welcome = { kicker = "First Haunt complete", title = "Welcome" },
	custom = { kicker = "With friends", title = "Custom game" },
}

function Books.close()
	local current = open
	open = nil
	Kit.closeModal("hubBook")
	showChat()
	if current then
		-- The book slides down off the table, then is gone.
		local holder = current.holder
		Motion.panelOut(holder, "book", function()
			holder:Destroy()
		end)
	end
	if context then
		context.onOpened(nil)
	end
end

function Books.current(): string?
	return if open then open.id else nil
end

-- A night sheet on the left of the Hub (or centred on short canvases) with its kicker, title and
-- close seal. Returns the scrolling body and the close button.
local function sheet(id: string): (ScrollingFrame, TextButton, Frame)
	Books.close()
	local canvas = Kit.canvas(context.root)
	local compact = canvas.h < 760
	local width = math.min(780, canvas.w - 64)
	local height = math.min(if compact then canvas.h - 24 else 560, canvas.h - 48)
	local shape = Shapes.new({
		kind = "sheet",
		material = "night",
		parent = context.root,
		size = UDim2.fromOffset(width, height),
		position = if compact
			then UDim2.fromScale(0.5, 0.5)
			else UDim2.fromOffset(32, math.max(140, (canvas.h - height) / 2)),
		anchor = if compact then Vector2.new(0.5, 0.5) else Vector2.zero,
		name = "Book_" .. id,
		plate = "night",
		padding = 24,
		zIndex = 20,
	})
	shape.setFill(Theme.surface.night, Theme.alpha.nightSheet)
	local holder = shape.holder
	open = { id = id, holder = holder }
	local titles = TITLES[id]
	Type.label({
		parent = shape.content,
		text = titles.kicker,
		role = Theme.type.kicker,
		color = Theme.text.onNightSecondary,
		box = UDim2.new(1, -80, 0, 18),
	})
	Type.label({
		parent = shape.content,
		text = titles.title,
		role = Theme.type.screen,
		color = Theme.text.onNight,
		box = UDim2.new(1, -80, 0, 36),
		position = UDim2.fromOffset(0, 18),
	})
	local _, close = Controls.seal({
		parent = shape.content,
		icon = "close",
		size = math.max(48, 44 / canvas.s),
		position = UDim2.fromScale(1, 0),
		anchor = Vector2.new(1, 0),
		name = "Close",
		onClick = Books.close,
	})
	local body = Instance.new("ScrollingFrame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.Position = UDim2.fromOffset(0, 72)
	body.Size = UDim2.new(1, 0, 1, -72)
	body.CanvasSize = UDim2.new()
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.ScrollingDirection = Enum.ScrollingDirection.Y
	body.ScrollBarThickness = 6
	body.ScrollBarImageColor3 = Theme.text.onNightSecondary
	body.Selectable = false
	body.Parent = shape.content
	-- A short book (one line, a checklist) shrinks to its content instead of a tall empty slab;
	-- a long one keeps the full height and scrolls.
	-- (The canvas size never reports less than the window, so the children are measured.)
	local function contentPx(): number
		local layout = body:FindFirstChildWhichIsA("UIGridStyleLayout")
		if layout then
			return layout.AbsoluteContentSize.Y
		end
		local top = body.AbsolutePosition.Y - body.CanvasPosition.Y
		local bottom = 0
		for _, child in body:GetChildren() do
			if child:IsA("GuiObject") and child.Visible then
				bottom = math.max(bottom, child.AbsolutePosition.Y + child.AbsoluteSize.Y - top)
			end
		end
		return bottom
	end
	local function fitToContent()
		if not holder.Parent then
			return
		end
		local needed = 72 + contentPx() / math.max(canvas.s, 0.01) + 2 * 24 + 8
		holder.Size = UDim2.fromOffset(width, math.clamp(needed, math.min(220, height), height))
	end
	body:GetPropertyChangedSignal("AbsoluteCanvasSize"):Connect(fitToContent)
	body.ChildAdded:Connect(function()
		task.defer(fitToContent)
	end)
	task.defer(fitToContent)
	task.delay(0.25, fitToContent)
	Kit.openModal("hubBook", Books.close, holder)
	hideChat()
	Motion.panelIn(holder, "book")
	context.onOpened(id)
	return body, close, holder
end

-- A book's empty, loading or locked state is never a bare line on the night sheet: it is a torn
-- paper note slip (slip_torn) pinned in the book with the book's inked icon, the line in the
-- hand-written note face and, once the slip has landed, an optional rubber stamp (stamp_frame).
-- PAPER_SETTLE in, then a gentle sway on its pin; Reduced Motion: it simply rests there.
type NoteSlip = {
	icon: Icons.Name,
	line: string,
	stamp: string?,
	tone: ("candle" | "ink" | "paper" | "success")?,
	stampIcon: Icons.Name?,
	order: number?,
}
local NOTE_LEAN = -1

local function noteSlip(parent: Instance, o: NoteSlip): Frame
	local slot = Instance.new("Frame")
	slot.Name = "NoteSlip"
	slot.BackgroundTransparency = 1
	slot.Size = UDim2.new(1, -8, 0, 132) -- room above the slip for its stamp
	slot.LayoutOrder = o.order or 0
	slot.Parent = parent
	local slip = Shapes.new({
		kind = "slip",
		material = "paperRaised",
		parent = slot,
		size = UDim2.new(1, -40, 0, 96),
		position = UDim2.new(0.5, 0, 0, 24),
		anchor = Vector2.new(0.5, 0),
		name = "Slip",
		plate = "m",
		padding = 14,
		tilt = NOTE_LEAN,
	})
	local icon = Icons.new(o.icon, 52, slip.content, Theme.text.onPaper)
	icon.AnchorPoint = Vector2.new(0, 0.5)
	icon.Position = UDim2.new(0, 6, 0.5, 0)
	icon.Rotation = -6
	Type.label({
		parent = slip.content,
		text = o.line,
		role = Theme.type.note,
		size = 24,
		color = Theme.text.onPaper,
		wrap = true,
		box = UDim2.new(1, -80, 1, 0),
		position = UDim2.fromOffset(76, 0),
		name = "Line",
	})
	local holder = slip.holder
	Motion.paperSettle(holder, NOTE_LEAN, 0.15, function()
		if o.stamp and holder.Parent then
			Pieces.stamp({
				parent = holder,
				text = o.stamp,
				tone = o.tone or "ink",
				size = 22,
				tilt = -8,
				position = UDim2.new(1, -12, 0, -2),
				anchor = Vector2.new(1, 0.5),
				icon = o.stampIcon,
				name = "Stamp",
				lettering = true, -- LOCKED / UNLOCKED; other words keep their label
			}).ZIndex =
				6 -- over the slip's face and line (siblings sort by ZIndex)
		end
		task.delay(0.3, function()
			if holder.Parent then
				Motion.sway(holder, NOTE_LEAN, 0.4, 3)
			end
		end)
	end)
	return slot
end

local function focusMap(close: TextButton, content: GuiObject?)
	local start = Focus.apply("HUB-PANEL", { close = close, content = content })
	if start then
		Focus.start(start)
	end
end

-- Locker: the monster you play next. OWNED, PREVIEWED, EQUIPPED and LOCKED are kept apart:
--   previewed  hover, controller focus or a tap on a card shows it in the panel (name, attack,
--              what state it is in); nothing is saved
--   equipped   EQUIP saves the previewed monster (loadout.save: the server validates ownership,
--              saves the profile and shows it on your plaza body at once); the EQUIPPED stamp
--   owned      every other monster you have unlocked
--   locked     veiled, with the level it unlocks at (the launch roster, Meta/MonsterRoster)
-- During your own round the Locker is read-only: Monster Select holds the pick until the lock and
-- the server refuses an equip (no hot-swap), so the panel says so. Each monster has one attack
-- (its starter attack); no paid power, ever.
local locker: (string?) -> ()

function locker(previewId: string?)
	local body, close = sheet("locker")
	local state = context.state()
	local view = state and state.locker or {}
	local roster = view.roster
	local saved = view.loadout or {}
	local equipped: string? = (if typeof(roster) == "table" then roster.equipped else nil)
		or saved.Monster
	local owned = RosterView.owned(roster)
	local lines = RosterView.lines(roster)
	local action = state and state.actions and state.actions["loadout.save"]
	local inRound = typeof(action) == "table" and action.enabled == false
	local playable = MonsterCatalog.playable()
	local preview: string = previewId or equipped or (playable[1] and playable[1].id) or ""
	local function isOwned(id: string): boolean
		return owned == nil or owned[id] == true
	end

	local rail = Instance.new("Frame")
	rail.Name = "Rail"
	rail.BackgroundTransparency = 1
	rail.Size = UDim2.new(1, 0, 0, 250)
	rail.LayoutOrder = 1
	rail.Parent = body
	Pieces.list(rail, 16, true, Enum.HorizontalAlignment.Left).VerticalAlignment =
		Enum.VerticalAlignment.Top

	-- The preview panel: what the previewed monster is, and EQUIP.
	local panel = Instance.new("Frame")
	panel.Name = "Preview"
	panel.BackgroundTransparency = 1
	panel.Size = UDim2.new(1, -8, 0, 84)
	panel.LayoutOrder = 2
	panel.Parent = body
	local stateLine = Type.label({
		parent = panel,
		text = "",
		role = Theme.type.kicker,
		color = Theme.text.onNightSecondary,
		box = UDim2.new(1, -240, 0, 18),
		name = "State",
	})
	local nameLine = Type.label({
		parent = panel,
		text = "",
		role = Theme.type.section,
		color = Theme.text.onNight,
		box = UDim2.new(1, -240, 0, 32),
		position = UDim2.fromOffset(0, 20),
		name = "Monster",
	})
	local epithetLine = Type.label({
		parent = panel,
		text = "",
		role = Theme.type.caption,
		color = Theme.state.focus,
		box = UDim2.new(1, -240, 0, 22),
		position = UDim2.fromOffset(0, 54),
		name = "Epithet",
	})
	local equip: Controls.Button
	local attackCard, setAttack = Pieces.attackCard(body, UDim2.new(1, -8, 0, 104))
	attackCard.outer.LayoutOrder = 3

	local marks: { [string]: Frame } = {}
	local function showPreview(id: string)
		preview = id
		local def = MonsterCatalog.get(id)
		if not def then
			return
		end
		for markId, mark in marks do
			mark.Visible = markId == id
		end
		nameLine.Text = def.displayName
		epithetLine.Text = def.title
		local attack = MonsterSelectView.attack(id)
		if attack then
			setAttack(attack.name, attack.line, attack.carrierTag)
		end
		local text, enabled
		if not isOwned(id) then
			stateLine.Text = string.upper(lines[id] or RosterView.LOCKED)
			text, enabled = "Locked", false
		elseif id == equipped then
			stateLine.Text = "EQUIPPED"
			text, enabled = "Equipped", false
		elseif inRound then
			stateLine.Text = "SET FOR THIS GAME · CHANGE IT AFTER"
			text, enabled = "Equip", false
		else
			stateLine.Text = "PREVIEWING · OWNED"
			text, enabled = "Equip " .. def.displayName, true
		end
		equip.setText(text)
		equip.setEnabled(enabled)
	end

	local equipping = false
	equip = Controls.button({
		parent = panel,
		text = "Equip",
		style = "candle",
		size = UDim2.fromOffset(224, 56),
		position = UDim2.new(1, 0, 0, 14),
		anchor = Vector2.new(1, 0),
		glyph = "confirm",
		name = "Equip",
		onClick = function()
			local def = MonsterCatalog.get(preview)
			if equipping or not def then
				return
			end
			equipping = true
			local result = Session.request("loadout.save", {
				monster = def.id,
				attack = def.starterAttack or "",
				skin = def.defaultSkin or "",
			})
			equipping = false
			if result.ok then
				Pieces.toast(context.root, "success", def.displayName .. " equipped")
				context.refresh()
				if Books.current() == "locker" then
					locker(def.id)
				end
			else
				Pieces.toast(context.root, "error", SliceViews.errorText(result.code))
				context.refresh()
			end
		end,
	})

	local focusTarget: GuiObject? = nil
	for index, def in playable do
		local id = def.id
		local isEquipped = id == equipped
		local card = Pieces.doorway({
			parent = rail,
			monsterId = id,
			name = def.displayName,
			size = UDim2.fromOffset(160, 235),
			order = index,
			tilt = if isEquipped then 0 else ({ -1.2, 0.8, -0.6, 1 })[index] or 0,
		})
		if not isOwned(id) then
			Pieces.lockVeil(card.holder, lines[id] or RosterView.LOCKED, 160)
		elseif isEquipped then
			card.setEdge(Theme.state.selected, 3)
			Pieces.stamp({
				parent = card.holder,
				text = "Equipped",
				tone = "success",
				size = 15,
				icon = "check",
				position = UDim2.fromOffset(10, 6),
				lettering = true,
			}).ZIndex =
				9
		end
		-- The previewed card's candle underline (moves with the preview, no redraw).
		local mark = Instance.new("Frame")
		mark.Name = "PreviewMark"
		mark.BorderSizePixel = 0
		mark.BackgroundColor3 = Theme.state.focus
		mark.AnchorPoint = Vector2.new(0.5, 0)
		mark.Position = UDim2.new(0.5, 0, 1, 4)
		mark.Size = UDim2.new(0.6, 0, 0, 4)
		mark.Visible = false
		mark:SetAttribute("TempArt", "previewMark")
		mark.Parent = card.holder
		marks[id] = mark
		local hit = Instance.new("TextButton")
		hit.Name = "Preview"
		hit.Text = ""
		hit.BackgroundTransparency = 1
		hit.Size = UDim2.fromScale(1, 1)
		hit.ZIndex = 10
		hit.Parent = card.holder
		Focus.prepare(hit)
		Feel.wire({ hit = hit, holder = card.holder, shape = card, straighten = true })
		if id == preview or not focusTarget then
			focusTarget = hit
		end
		-- Previewing only: hover, focus and a tap never equip.
		hit.MouseEnter:Connect(function()
			showPreview(id)
		end)
		hit.SelectionGained:Connect(function()
			showPreview(id)
		end)
		hit.Activated:Connect(function()
			showPreview(id)
		end)
	end
	showPreview(preview)
	-- EMOTE HOOK: the equipped emotes of the monster you wear (Screens/Hub/EmotePanel), only when
	-- you have one. A played emote closes the book so you see your monster perform.
	EmotePanel.mount(body, state, 3, context.root, Books.close)
	-- MASTERY HOOK: the monster's Mastery page (Screens/Hub/MasteryPanel), after its preview.
	MasteryPanel.mount(body, saved.Monster or "", state, 3, context.root)
	-- STORE HOOK: the Curiosity Shop's door, only while the server's storePreview flag is on (OFF
	-- by default; Studio's DevStoreEnable turns it on with the Coin counter).
	if StoreView.build(state).open then
		Controls.button({
			parent = body,
			text = "The Curiosity Shop",
			style = "paper",
			small = true,
			size = UDim2.fromOffset(300, 52),
			order = 4,
			name = "CuriosityShopDoor",
			onClick = function()
				Books.open("store")
			end,
		})
	end
	local listLayout = Pieces.list(body, 16, false)
	listLayout.VerticalAlignment = Enum.VerticalAlignment.Top
	focusMap(close, rail)
	if focusTarget then
		Focus.start(focusTarget)
	end
end

-- Rewards: taped paper tiles for the daily reward and today's playtime milestones.
local function rewards()
	local body, close = sheet("rewards")
	local state = context.state()
	if RetentionView.available(state) then
		-- Level, today's bonuses, the daily reward, playtime and the challenges in one list.
		local first = RetentionPanel.render(body, state, {
			root = context.root,
			refresh = context.refresh,
			reopen = function()
				if Books.current() == "rewards" then
					rewards()
				end
			end,
		})
		focusMap(close, body)
		if first then
			Focus.start(first)
		end
		return
	end
	local view = HubViews.rewards(state)
	if view.note then
		-- Nothing on offer: the rewards ribbon on an inked note slip, stamped NOT YET.
		noteSlip(body, { icon = "rewards", line = view.note, stamp = "Not yet" })
		focusMap(close, nil)
		Focus.start(close)
		return
	end
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(170, 196)
	grid.CellPadding = UDim2.fromOffset(18, 22)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = body
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 14)
	pad.PaddingLeft = UDim.new(0, 4)
	pad.Parent = body
	for index, tile in view.tiles do
		local shape = Shapes.new({
			kind = "panel",
			material = "paperRaised",
			parent = body,
			name = tile.id,
			plate = "s",
			padding = 12,
			order = index,
		})
		local tape = Instance.new("Frame")
		tape.Name = "Tape"
		tape.BorderSizePixel = 0
		tape.BackgroundColor3 = Theme.surface.paperShade
		tape.BackgroundTransparency = 0.15
		tape.Size = UDim2.fromOffset(58, 20)
		tape.AnchorPoint = Vector2.new(0.5, 0.5)
		tape.Position = UDim2.fromScale(0.5, 0)
		tape.Rotation = -3
		tape.ZIndex = 6
		tape:SetAttribute("TempArt", "tape")
		tape.Parent = shape.holder
		local watermark = Instance.new("CanvasGroup")
		watermark.Name = "CurlWatermark"
		watermark.BackgroundTransparency = 1
		watermark.GroupTransparency = 0.9
		watermark.Size = UDim2.fromOffset(56, 56)
		watermark.AnchorPoint = Vector2.new(1, 1)
		watermark.Position = UDim2.fromScale(1, 1)
		watermark.Parent = shape.content
		Icons.new("curl", 56, watermark, Theme.text.onPaper)
		Pieces.list(shape.content, 6, false, Enum.HorizontalAlignment.Center)
		Type.label({
			parent = shape.content,
			text = tile.title,
			role = Theme.type.hudLabel,
			color = Theme.text.onPaperSecondary,
			align = Enum.TextXAlignment.Center,
			wrap = true,
			order = 1,
		})
		Type.label({
			parent = shape.content,
			text = tile.amount,
			role = Theme.type.score,
			size = 24,
			color = Theme.text.onPaper,
			align = Enum.TextXAlignment.Center,
			scaled = true,
			order = 2,
		})
		if tile.state == "claim" and tile.intent then
			local intent = tile.intent :: string
			local payload = tile.payload or {}
			Controls.button({
				parent = shape.content,
				text = "Claim",
				style = "candle",
				small = true,
				size = UDim2.fromOffset(120, 44),
				order = 3,
				onClick = function()
					local result = Session.request(intent, payload)
					if result.ok then
						Pieces.toast(context.root, "success", "Claimed")
					else
						Pieces.toast(context.root, "error", SliceViews.errorText(result.code))
					end
					context.refresh()
					task.delay(0.3, function()
						if Books.current() == "rewards" then
							rewards()
						end
					end)
				end,
			})
		elseif tile.state == "claimed" then
			Pieces.stamp({
				parent = shape.content,
				text = "Claimed",
				tone = "success",
				size = 15,
				icon = "check",
			}).LayoutOrder =
				3
		else
			Type.label({
				parent = shape.content,
				text = tile.note or "Later",
				role = Theme.type.caption,
				color = Theme.text.onPaperMuted,
				align = Enum.TextXAlignment.Center,
				order = 3,
			})
		end
	end
	focusMap(close, body)
end

-- Profile: the town record book (Screens/Hub/ProfileBook: Keeper · Record · Candles), only the
-- numbers the server keeps.
local function profile()
	Books.close()
	local book = ProfileBook.open(context.root, context.state(), {
		displayName = Session.player.DisplayName,
		name = Session.player.Name,
	}, Books.close)
	open = { id = "profile", holder = book.holder }
	Kit.openModal("hubBook", Books.close, book.holder)
	hideChat()
	Motion.panelIn(book.holder, "book")
	context.onOpened("profile")
end

-- The Curiosity Shop (Screens/Hub/ShopV2): a 3D room over the whole Hub canvas, reached from the
-- Hub's SHOP tab (or a Locker / Monster Select "view in shop" door) while the server's store flag
-- is on. Closing it returns where it came from: the Hub for the tab, the Locker for the Locker's
-- door. `focus` (a monster id or a catalog item id) is handed to the shop through `hooks.focus`: it
-- opens on that monster's or item's shelf. The old Coins table (Screens/Hub/CuriosityShop) opens
-- instead only in Studio with Workspace attribute DevStoreTable: an internal tester, never for
-- players.
type ShopHandle = { holder: Frame, start: GuiObject?, back: (() -> boolean)?, destroy: () -> () }

local function store(focus: string?)
	local cameFrom = Books.current()
	Books.close()
	if not StoreView.build(context.state()).open then
		-- The flag went off since the door was drawn (a locked SHOP tab says so before this).
		Pieces.toast(context.root, "warning", StoreView.CLOSED_NOTE)
		return
	end
	local shop: ShopHandle? = nil
	local function back()
		if shop and shop.back and shop.back() then
			return -- a controller steps back one level before the shop closes
		end
		Books.close()
		if cameFrom == "locker" then
			Books.open("locker") -- the Locker's own door leads back to the Locker
		end
	end
	local hooks = {
		state = context.state,
		refresh = context.refresh,
		toast = function(kind: string, text: string)
			Pieces.toast(context.root, kind :: any, text)
		end,
		focus = focus,
	}
	local opened: ShopHandle = if ShopV2.devTable()
		then CuriosityShop.open(context.root, context.state(), back, hooks)
		else ShopV2.open(context.root, context.state(), back, hooks)
	shop = opened
	open = { id = "store", holder = opened.holder }
	Kit.openModal("hubBook", back, opened.holder)
	Motion.panelIn(opened.holder, "book")
	context.onOpened("store")
	if opened.start then
		Focus.start(opened.start)
	end
end

-- Ranked: the player's rank, QUEUE / CANCEL and, while locked, the server's eligibility checklist
-- (Hub/RankedPanel over UX/RankedView). Locked until the server says otherwise.
local function ranked()
	local body, close = sheet("ranked")
	Pieces.list(body, 12, false).VerticalAlignment = Enum.VerticalAlignment.Top
	local panel = RankedPanel.mount(body, {
		state = context.state,
		refresh = context.refresh,
		toast = function(kind: Pieces.ToastKind, text: string)
			Pieces.toast(context.root, kind, text)
		end,
	})
	focusMap(close, panel.focus)
	Focus.start(panel.focus or close)
end

-- Mastery: every playable monster's candles and the chosen one's shrine (Hub/MasteryPanel).
local function mastery(monster: string?)
	local body, close = sheet("mastery")
	MasteryPanel.fillBook(body, close, {
		state = context.state(),
		root = context.root,
		monster = monster,
	})
end

-- Openers take the optional `focus` of Books.open (the monster or item a book opens on).
local OPENERS: { [string]: (string?) -> () } = {
	locker = function()
		locker(nil)
	end,
	rewards = rewards,
	profile = profile,
	ranked = ranked,
	store = store,
	mastery = mastery,
	-- CUSTOM HOOK: JOIN with a code or CREATE (Screens/Hub/CustomPanel), opened from its seal.
	custom = function()
		local body, close = sheet("custom")
		CustomPanel.fill(body, close, { close = Books.close })
	end,
}

-- `preview` is what the book opens on, for the books that have a focus:
--   locker   the monster the Locker shows first (the unlock reveal's "VIEW IN LOCKER"); it
--            previews it, nothing is equipped by opening
--   store    a monster id or a catalog item id: the Curiosity Shop opens on it ("VIEW IN SHOP")
--   mastery  the monster whose shrine is shown first
-- A book opened again with a focus is redrawn on it; without one, the same tab closes its book.
function Books.open(id: string, preview: string?)
	local opener = OPENERS[id]
	if not opener then
		return
	end
	if id == "locker" and preview then
		locker(preview)
		return
	end
	if preview and (id == "store" or id == "mastery") then
		opener(preview)
		return
	end
	if open and open.id == id then
		Books.close() -- the same tab again closes its book
		return
	end
	opener()
end

-- First Hub arrival after graduating (GRAD-01): the welcome card, then the Gate.
function Books.welcome(onDone: () -> ())
	local body, close = sheet("welcome")
	Pieces.list(body, 16, false).VerticalAlignment = Enum.VerticalAlignment.Top
	Type.label({
		parent = body,
		text = "You've graduated from the First Haunt. Spookside is open: press PLAY for your first game here.",
		role = Theme.type.body,
		color = Theme.text.onNight,
		wrap = true,
		order = 1,
	})
	local go = Controls.button({
		parent = body,
		text = "Let's go",
		style = "candle",
		size = UDim2.fromOffset(240, 60),
		order = 2,
		onClick = function()
			Session.request("graduation.complete", {})
			Books.close()
			onDone()
		end,
	})
	local start = Focus.apply("GRAD-01", { letsGo = go.button, close = close })
	if start then
		Focus.start(start)
	end
end

function Books.init(ctx: Context)
	context = ctx
end

return Books
