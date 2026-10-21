--!strict
-- The Profile book (Profile Book V2): a crooked town record book on the Hub table, a plum board
-- holding painted paper pages, with three paper bookmarks along its top edge:
--
--   Keeper    a taped photo of your equipped monster (its live portrait), your name, level and XP,
--             Coins, the monster you play most
--   Record    the Keep record on four tally slips (matches, wins, Top 3, pumpkin held) and the
--             last haunts from your match history
--   Candles   each launch monster's ten Mastery candles and the total
--
-- Every number comes from UX/ProfileBookView (query.hub): nothing invented, an empty part says
-- so. Two facing pages when the canvas has room (desktop, tablet, a phone's landscape canvas),
-- one scrolling column otherwise. Motion: the book slides onto the table (Motion.panelIn "book"),
-- the open bookmark rises, a turned page slides in from its side (Motion.pageTurn) and the photo
-- settles on its tape (Motion.paperSettle); Reduced Motion shows each state at once. Controller:
-- the HUB-PROFILE focus map (bookmarks · close), A opens a bookmark, LB / RB turn pages, B closes.
-- TEMP: the board, pages, tape and gutter are Ink/Shapes and TempArt frames until the book art
-- is exported.

local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UX = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UX")
local GamePassBookView = require(UX:WaitForChild("GamePassBookView"))
local ProfileBookView = require(UX:WaitForChild("ProfileBookView"))
local UiLayout = require(UX:WaitForChild("UiLayout"))

local UI = script.Parent.Parent.Parent
local Theme = require(UI.Theme)
local Kit = require(UI.Kit)
local Ink = UI:WaitForChild("Ink")
local Shapes = require(Ink.Shapes)
local Controls = require(Ink.Controls)
local Pieces = require(Ink.Pieces)
local Type = require(Ink.Type)
local Icons = require(Ink.Icons)
local Focus = require(Ink.Focus)
local Motion = require(Ink.Motion)
local MasteryCandles = require(Ink.MasteryCandles)
local RankedPanel = require(script.Parent.RankedPanel)
local Identity = require(Ink.Identity)

local ProfileBook = {}

-- Set by ProfileBook.open: the door to the Outfits and Passes book (nil: no door is drawn).
local openPasses: (() -> ())? = nil

local PAGE_KEYS = "SpooksideProfilePages"
local LIFT = 6 -- the open bookmark rises this far

export type Book = { holder: Frame, close: TextButton }

type Halves = {
	left: Frame,
	right: Frame,
	readable: (number) -> number,
	spread: boolean, -- facing pages (false: one scrolling column)
	minHeight: number, -- the visible page height: spread halves are at least this tall
	vAlign: Enum.VerticalAlignment, -- Center on a spread so content sits mid-page, Top in a column
}

local function list(
	parent: Instance,
	gap: number,
	align: Enum.HorizontalAlignment?,
	vAlign: Enum.VerticalAlignment?
): UIListLayout
	local layout = Pieces.list(parent, gap, false, align)
	layout.VerticalAlignment = vAlign or Enum.VerticalAlignment.Top
	return layout
end

local function kicker(parent: Instance, text: string, order: number, readable: (number) -> number)
	Type.label({
		parent = parent,
		text = text,
		role = Theme.type.kicker,
		size = readable(Theme.type.kicker.size),
		color = Theme.text.onPaperSecondary,
		box = UDim2.new(1, 0, 0, readable(Theme.type.kicker.size) + 6),
		order = order,
	})
end

local function note(parent: Instance, text: string, order: number, readable: (number) -> number)
	Type.label({
		parent = parent,
		text = text,
		role = Theme.type.note,
		size = readable(Theme.type.note.size),
		color = Theme.text.onPaper,
		wrap = true,
		box = UDim2.new(1, -8, 0, readable(Theme.type.note.size) + 8),
		order = order,
	})
end

-- A strip of paper tape across the top of a pinned thing (TEMP frame).
local function tape(parent: GuiObject, rotation: number)
	local strip = Instance.new("Frame")
	strip.Name = "Tape"
	strip.BorderSizePixel = 0
	strip.BackgroundColor3 = Theme.surface.paperShade
	strip.BackgroundTransparency = 0.2
	strip.AnchorPoint = Vector2.new(0.5, 0.5)
	strip.Position = UDim2.fromScale(0.5, 0)
	strip.Size = UDim2.new(0.42, 0, 0, 22)
	strip.Rotation = rotation
	strip.ZIndex = 8
	strip:SetAttribute("TempArt", "tape")
	strip.Parent = parent
end

-- The Keeper's identity card (UI/Ink/Identity): the equipped banner is the card, your name sits on
-- the equipped nameplate, the title under it and the badge in the corner. Any slot left empty draws
-- its calm default (a plain field, a plain slip), so a half-dressed profile still reads as one card.
local function identityCard(
	parent: Instance,
	keeper: ProfileBookView.Keeper,
	order: number,
	readable: (number) -> number
)
	local worn = keeper.identity
	local height = readable(150)
	local card = Instance.new("Frame")
	card.Name = "IdentityCard"
	card.BackgroundTransparency = 1
	card.Size = UDim2.new(1, -8, 0, height)
	card.LayoutOrder = order
	card.Parent = parent
	local banner = Identity.banner(card, worn.banner, { surface = "paper", name = "Banner" })
	local front = banner.content
	local plateH = readable(54)
	Identity.nameplate(front, keeper.name, worn.nameplate, {
		surface = "paper",
		size = UDim2.new(0.76, 0, 0, plateH),
		position = UDim2.new(0.5, 0, 0, readable(16)),
		anchor = Vector2.new(0.5, 0),
		name = "Nameplate",
		textSize = readable(26),
	})
	local title = Identity.title(front, worn.title, "paper", {
		size = readable(20),
		name = "Title",
		box = UDim2.new(0.62, 0, 0, readable(26)),
		align = Enum.TextXAlignment.Left,
	})
	if title then
		title.Position = UDim2.new(0, readable(14), 1, -readable(40))
		title.TextColor3 = Identity.textOn(banner.base)
	end
	if worn.badge then
		Identity.badge(front, worn.badge, {
			surface = "paper",
			size = readable(52),
			position = UDim2.new(1, -readable(12), 1, -readable(10)),
			anchor = Vector2.new(1, 1),
			name = "Badge",
		})
	end
end

-- Keeper: the photo of your monster on the left, who you are on the right.
local function keeperPage(halves: Halves, view: ProfileBookView.Book)
	local readable = halves.readable
	local keeper = view.keeper
	list(halves.left, 10, Enum.HorizontalAlignment.Center, halves.vAlign)
	list(halves.right, 12, nil, halves.vAlign)
	if not keeper then
		note(halves.left, "Opening your book…", 1, readable)
		return
	end
	-- On a spread the photo grows with the page (270 to 360 tall) so the left page is not a small
	-- picture floating in empty paper.
	local photoH = if halves.spread then math.clamp(halves.minHeight * 0.58, 270, 360) else 270
	local slot = Instance.new("Frame")
	slot.Name = "PhotoSlot"
	slot.BackgroundTransparency = 1
	slot.Size = UDim2.fromOffset(math.floor(photoH * 0.85), photoH)
	slot.LayoutOrder = 1
	slot.Parent = halves.left
	local photo = Shapes.new({
		kind = "panel",
		material = "paperRaised",
		parent = slot,
		size = UDim2.new(1, -16, 1, -16),
		position = UDim2.fromScale(0.5, 0.5),
		anchor = Vector2.new(0.5, 0.5),
		name = "Photo",
		plate = "s",
		padding = 10,
		tilt = -3,
	})
	local window = Instance.new("Frame")
	window.Name = "Window"
	window.BackgroundColor3 = Theme.surface.night
	window.BorderSizePixel = 0
	window.Size = UDim2.fromScale(1, 1)
	window:SetAttribute("TempArt", "photoWindow")
	window.Parent = photo.content
	if keeper.monster then
		Pieces.portrait(window, keeper.monster, UDim2.fromScale(1, 1), 20)
	else
		local icon = Icons.new("profile", 72, window, Theme.text.onNightMuted)
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.5, 0.5)
	end
	-- The Mastery Inkwork worn on this monster (Meta/ProfileCard.identity): an ink frame, the
	-- monster's own corner devices and the candle seal, drawn over the portrait.
	if keeper.monster and keeper.identity.inkwork then
		Identity.inkwork(window, keeper.identity.inkwork, { surface = "night", name = "Inkwork" })
	end
	tape(photo.holder, 4)
	Motion.paperSettle(photo.holder, -3, 0.12)
	Type.label({
		parent = halves.left,
		text = keeper.monsterName or "No monster yet",
		role = Theme.type.section,
		size = readable(22),
		color = Theme.text.onPaper,
		align = Enum.TextXAlignment.Center,
		box = UDim2.new(1, 0, 0, readable(22) + 6),
		order = 2,
	})
	if keeper.monsterTitle then
		Type.label({
			parent = halves.left,
			text = keeper.monsterTitle,
			role = Theme.type.note,
			size = readable(20),
			color = Theme.text.onPaperSecondary,
			align = Enum.TextXAlignment.Center,
			box = UDim2.new(1, 0, 0, readable(20) + 6),
			order = 3,
		})
	end

	kicker(halves.right, "This book belongs to", 1, readable)
	local worn = keeper.identity
	if worn.banner or worn.nameplate or worn.title or worn.badge then
		identityCard(halves.right, keeper, 2, readable)
	else
		Type.label({
			parent = halves.right,
			text = keeper.name,
			role = Theme.type.screen,
			size = readable(40),
			color = Theme.text.onPaper,
			box = UDim2.new(1, 0, 0, readable(40) + 8),
			scaled = true,
			order = 2,
			name = "Name",
		})
	end
	if keeper.handle then
		Type.label({
			parent = halves.right,
			text = keeper.handle,
			role = Theme.type.caption,
			size = readable(Theme.type.caption.size),
			color = Theme.text.onPaperSecondary,
			box = UDim2.new(1, 0, 0, readable(Theme.type.caption.size) + 4),
			order = 3,
		})
	end
	local levelRow = Instance.new("Frame")
	levelRow.Name = "Level"
	levelRow.BackgroundTransparency = 1
	levelRow.Size = UDim2.new(1, 0, 0, 64)
	levelRow.LayoutOrder = 4
	levelRow.Parent = halves.right
	local hex = Pieces.levelHex(levelRow, keeper.level, 56)
	hex.AnchorPoint = Vector2.new(0, 0.5)
	hex.Position = UDim2.fromScale(0, 0.5)
	local tube, setTube = Pieces.tube(levelRow, UDim2.new(1, -76, 0, 18), Theme.accent.xp)
	tube.Position = UDim2.new(0, 72, 0.5, -14)
	setTube(keeper.xpFraction)
	Type.label({
		parent = levelRow,
		text = string.format("Level %d · %s", keeper.level, keeper.xpText),
		role = Theme.type.caption,
		size = readable(Theme.type.caption.size),
		color = Theme.text.onPaperSecondary,
		box = UDim2.new(1, -76, 0, readable(Theme.type.caption.size) + 4),
		position = UDim2.new(0, 72, 0.5, 8),
	})
	local coinRow = Instance.new("Frame")
	coinRow.Name = "CoinRow"
	coinRow.BackgroundTransparency = 1
	coinRow.Size = UDim2.new(1, 0, 0, 36)
	coinRow.LayoutOrder = 5
	coinRow.Parent = halves.right
	local coins, count = Pieces.coins(coinRow, keeper.coins, readable(24))
	coins.Position = UDim2.fromScale(0, 0)
	count.TextColor3 = Theme.text.onPaper
	if keeper.favorite then
		note(halves.right, keeper.favorite, 6, readable)
	end
	-- The server's visible rank (placements until the fifth one), the same words as the Record page.
	note(halves.right, "Ranked: " .. keeper.rank, 6, readable)
	-- Night Patron (Game Pass): a small status mark, never a rank or a number.
	if keeper.patron then
		Pieces.stamp({
			parent = halves.right,
			text = "Night Patron",
			tone = "ink",
			size = readable(14),
			tilt = -2,
			name = "PatronMark",
		}).LayoutOrder =
			6
	end

	-- The collection headline: how much of the launch roster and its candles are yours.
	local collection = view.collection
	local heads = Instance.new("Frame")
	heads.Name = "Collection"
	heads.BackgroundTransparency = 1
	heads.Size = UDim2.new(1, 0, 0, 124)
	heads.LayoutOrder = 7
	heads.Parent = halves.right
	local cells = Instance.new("UIGridLayout")
	cells.CellSize = UDim2.new(0.5, -7, 1, -6)
	cells.CellPadding = UDim2.fromOffset(14, 0)
	cells.SortOrder = Enum.SortOrder.LayoutOrder
	cells.VerticalAlignment = Enum.VerticalAlignment.Center
	cells.Parent = heads
	local heading = {
		{ name = "Roster", label = "Roster", value = collection.rosterText, unit = "Monsters" },
		{ name = "Mastery", label = "Mastery", value = collection.candleText, unit = "Candles" },
	}
	for index, head in heading do
		local slip = Shapes.new({
			kind = "slip",
			material = "paperRaised",
			parent = heads,
			name = head.name,
			plate = "s",
			padding = 8,
			order = index,
			tilt = if index == 1 then -1 else 1,
		})
		Type.label({
			parent = slip.content,
			text = string.upper(head.label),
			role = Theme.type.kicker,
			size = readable(Theme.type.kicker.size),
			color = Theme.text.onPaperSecondary,
			align = Enum.TextXAlignment.Center,
			box = UDim2.fromScale(1, 0.24),
			scaled = true,
			name = "Label",
		})
		Type.label({
			parent = slip.content,
			text = head.value,
			role = Theme.type.score,
			size = readable(36),
			color = Theme.text.onPaper,
			align = Enum.TextXAlignment.Center,
			box = UDim2.fromScale(1, 0.46),
			position = UDim2.fromScale(0, 0.24),
			scaled = true,
			name = "Value",
		})
		Type.label({
			parent = slip.content,
			text = string.upper(head.unit),
			role = Theme.type.kicker,
			size = readable(Theme.type.kicker.size),
			color = Theme.text.onPaperSecondary,
			align = Enum.TextXAlignment.Center,
			box = UDim2.fromScale(1, 0.24),
			position = UDim2.fromScale(0, 0.72),
			scaled = true,
			name = "Unit",
		})
	end

	-- The showcase: the favourites the player chose (Meta/ProfileShowcase), then the door to the
	-- Outfits and Passes book where they are chosen. Looks only.
	local shelf = Instance.new("Frame")
	shelf.Name = "Showcase"
	shelf.BackgroundTransparency = 1
	shelf.AutomaticSize = Enum.AutomaticSize.Y
	shelf.Size = UDim2.fromScale(1, 0)
	shelf.LayoutOrder = 8
	shelf.Parent = halves.right
	list(shelf, 6)
	kicker(shelf, "SHOWCASE", 1, readable)
	if #keeper.showcase == 0 then
		note(shelf, "Nothing on your shelf yet.", 2, readable)
	else
		local labels: { { name: string, kind: string? } } = {}
		for _, entry in keeper.showcase do
			table.insert(
				labels,
				{ name = tostring(entry.name), kind = GamePassBookView.entryKind(entry) }
			)
		end
		note(shelf, table.concat(GamePassBookView.distinctNames(labels), " · "), 2, readable)
	end
	local door = openPasses
	if door then
		Controls.button({
			parent = shelf,
			text = "Outfits and passes",
			style = "paper",
			small = true,
			size = UDim2.fromOffset(240, 48),
			order = 3,
			name = "PassesDoor",
			onClick = door,
		})
	end
end

-- Record: four tally slips and the last haunts.
local function recordPage(halves: Halves, view: ProfileBookView.Book)
	local readable = halves.readable
	local record = view.record
	list(halves.left, 10, nil, halves.vAlign)
	list(halves.right, 8, nil, halves.vAlign)
	kicker(halves.left, "The Keep record", 0, readable)
	if #record.stats > 0 then
		local grid = Instance.new("Frame")
		grid.Name = "Tallies"
		grid.BackgroundTransparency = 1
		grid.Size = UDim2.new(1, 0, 0, 2 * 112 + 14)
		grid.LayoutOrder = 1
		grid.Parent = halves.left
		local cells = Instance.new("UIGridLayout")
		cells.CellSize = UDim2.new(0.5, -10, 0, 112)
		cells.CellPadding = UDim2.fromOffset(14, 14)
		cells.SortOrder = Enum.SortOrder.LayoutOrder
		cells.Parent = grid
		for index, stat in record.stats do
			local slip = Shapes.new({
				kind = "slip",
				material = "paperRaised",
				parent = grid,
				name = stat.label,
				plate = "s",
				padding = 10,
				order = index,
				tilt = ({ -1.2, 0.8, 0.6, -0.9 })[index] or 0,
			})
			Type.label({
				parent = slip.content,
				text = stat.value,
				role = Theme.type.score,
				size = readable(38),
				color = Theme.text.onPaper,
				align = Enum.TextXAlignment.Center,
				box = UDim2.fromScale(1, 0.62),
				scaled = true,
				name = "Value",
			})
			Type.label({
				parent = slip.content,
				text = stat.label,
				role = Theme.type.kicker,
				size = readable(Theme.type.kicker.size),
				color = Theme.text.onPaperSecondary,
				align = Enum.TextXAlignment.Center,
				box = UDim2.fromScale(1, 0.38),
				position = UDim2.fromScale(0, 0.62),
				scaled = true,
			})
		end
	end
	-- Ranked: the badge and the server's visible rank, the season, its peak and finished seasons.
	local ranked = view.ranked
	kicker(halves.left, "Ranked", 2, readable)
	local rankRow = Instance.new("Frame")
	rankRow.Name = "RankedLine"
	rankRow.BackgroundTransparency = 1
	rankRow.Size = UDim2.new(1, 0, 0, readable(64))
	rankRow.LayoutOrder = 3
	rankRow.Parent = halves.left
	RankedPanel.badge(rankRow, ranked.badge, readable(64))
	Type.label({
		parent = rankRow,
		text = ranked.label,
		role = Theme.type.compact,
		size = readable(Theme.type.compact.size),
		color = Theme.text.onPaper,
		wrap = true,
		box = UDim2.new(1, -(readable(64) + 14), 1, 0),
		position = UDim2.fromOffset(readable(64) + 14, 0),
		name = "Rank",
	})
	local lines = {}
	for _, line in { ranked.season, ranked.peak, ranked.record } do
		if line then
			table.insert(lines, line)
		end
	end
	for index = 1, math.min(#ranked.history, 2) do
		table.insert(lines, ranked.history[index])
	end
	if ranked.empty and #ranked.history == 0 then
		table.insert(lines, ranked.empty)
	end
	for index, line in lines do
		note(halves.left, line, 3 + index, readable)
	end
	kicker(halves.right, "Last haunts", 0, readable)
	if record.empty and #record.haunts == 0 then
		note(halves.right, record.empty, 1, readable)
	end
	for index, haunt in record.haunts do
		local row = Instance.new("Frame")
		row.Name = "Haunt" .. index
		row.BackgroundTransparency = 1
		row.Size = UDim2.new(1, 0, 0, readable(22) * 2 + 14)
		row.LayoutOrder = index
		row.Parent = halves.right
		Pieces.stamp({
			parent = row,
			text = haunt.place,
			tone = if haunt.top3 then "candle" else "ink",
			size = readable(18),
			tilt = if index % 2 == 0 then 3 else -4,
			position = UDim2.new(0, 4, 0.5, 0),
			anchor = Vector2.new(0, 0.5),
		})
		Type.label({
			parent = row,
			text = haunt.line,
			role = Theme.type.compact,
			size = readable(Theme.type.compact.size),
			color = Theme.text.onPaper,
			box = UDim2.new(1, -96, 0.5, 0),
			position = UDim2.fromOffset(96, 2),
			scaled = true,
		})
		if haunt.monster then
			Type.label({
				parent = row,
				text = "as " .. haunt.monster,
				role = Theme.type.note,
				size = readable(18),
				color = Theme.text.onPaperSecondary,
				box = UDim2.new(1, -96, 0.5, -2),
				position = UDim2.new(0, 96, 0.5, 0),
				scaled = true,
			})
		end
		local rule = Instance.new("Frame")
		rule.Name = "Rule"
		rule.BorderSizePixel = 0
		rule.BackgroundColor3 = Theme.line.paper
		rule.Size = UDim2.new(1, 0, 0, 1)
		rule.Position = UDim2.fromScale(0, 1)
		rule.Parent = row
	end
end

-- Candles: two monsters to a page, each with its ten candles.
local function candlesPage(halves: Halves, view: ProfileBookView.Book)
	local readable = halves.readable
	local candles = view.candles
	-- Few monsters on a tall spread: open the rows up (to 56px apart) instead of leaving the
	-- lower half of each page bare.
	local perPage = math.max(1, math.ceil(#candles.rows / 2))
	local gap = 12
	if halves.spread then
		gap = math.clamp(math.floor((halves.minHeight - 80 - perPage * 112) / perPage), 12, 56)
	end
	list(halves.left, gap, nil, halves.vAlign)
	list(halves.right, gap, nil, halves.vAlign)
	for index, row in candles.rows do
		local half = if index <= math.ceil(#candles.rows / 2) then halves.left else halves.right
		local entry = Instance.new("Frame")
		entry.Name = row.monster
		entry.BackgroundTransparency = 1
		entry.Size = UDim2.new(1, 0, 0, 112)
		entry.LayoutOrder = index
		entry.Parent = half
		local frame = Shapes.new({
			kind = "doorway",
			material = "paperShade",
			parent = entry,
			size = UDim2.fromOffset(88, 104),
			position = UDim2.fromOffset(0, 4),
			name = "Door",
			plate = "s",
			tilt = if index % 2 == 0 then 1.5 else -1.5,
		})
		Pieces.portrait(frame.content, row.monster, UDim2.fromScale(1, 1), 20)
		Type.label({
			parent = entry,
			text = row.name,
			role = Theme.type.section,
			size = readable(20),
			color = Theme.text.onPaper,
			box = UDim2.new(1, -104, 0, readable(20) + 4),
			position = UDim2.fromOffset(104, 6),
		})
		local pips = MasteryCandles.pips(entry, 200, 34)
		pips.holder.Position = UDim2.fromOffset(104, 38)
		pips.set({ lit = row.lit, total = row.total, mastered = row.mastered, label = row.line })
		Type.label({
			parent = entry,
			text = row.line,
			role = Theme.type.caption,
			size = readable(Theme.type.caption.size),
			color = Theme.text.onPaperSecondary,
			box = UDim2.new(1, -104, 0, readable(Theme.type.caption.size) + 4),
			position = UDim2.fromOffset(104, 78),
		})
		if row.mastered then
			Pieces.stamp({
				parent = entry,
				text = "Mastered",
				tone = "candle",
				size = readable(16),
				tilt = -7,
				position = UDim2.new(1, -4, 0, 4),
				anchor = Vector2.new(1, 0),
				lettering = true,
			}).ZIndex =
				9
		end
	end
	local total = Instance.new("Frame")
	total.Name = "Total"
	total.BackgroundTransparency = 1
	total.Size = UDim2.new(1, 0, 0, 40)
	total.LayoutOrder = 99
	total.Parent = halves.right
	local flame = Icons.new("candle", 28, total, Theme.palette.candleDeep)
	flame.AnchorPoint = Vector2.new(0, 0.5)
	flame.Position = UDim2.fromScale(0, 0.5)
	Type.label({
		parent = total,
		text = candles.text,
		role = Theme.type.section,
		size = readable(18),
		color = Theme.text.onPaper,
		box = UDim2.new(1, -36, 1, 0),
		position = UDim2.fromOffset(36, 0),
	})
end

local BUILDERS: { [ProfileBookView.PageId]: (Halves, ProfileBookView.Book) -> () } = {
	keeper = keeperPage,
	record = recordPage,
	candles = candlesPage,
}

-- Opens the book on `root` (the Hub's canvas root). The caller (Hub/Books) owns the "one book at a
-- time" bookkeeping, the modal and the entry motion.
function ProfileBook.open(
	root: Frame,
	state: { [string]: any }?,
	player: { displayName: string, name: string },
	onClose: () -> (),
	onPasses: (() -> ())?
): Book
	openPasses = onPasses
	local view = ProfileBookView.build(state, player)
	local current: ProfileBookView.PageId = "keeper"

	local wrapper = Instance.new("Frame")
	wrapper.Name = "Book_profile"
	wrapper.BackgroundTransparency = 1
	wrapper.ZIndex = 20
	wrapper.Parent = root

	-- Bookmarks first (under the board's top edge), then the board, then the close seal.
	local tabSlots: { Frame } = {}
	local tabs: { Controls.Tab } = {}
	local show: (ProfileBookView.PageId, number) -> ()
	for index, page in ProfileBookView.PAGES do
		local slot = Instance.new("Frame")
		slot.Name = "Bookmark_" .. page.id
		slot.BackgroundTransparency = 1
		slot.ZIndex = 1
		slot.Parent = wrapper
		tabSlots[index] = slot
		local id = page.id
		tabs[index] = Controls.tab({
			parent = slot,
			text = page.label,
			icon = page.icon :: Icons.Name,
			name = "Tab",
			tuck = ProfileBookView.TAB_TUCK,
			onClick = function()
				show(id, 0)
			end,
		})
	end
	local board = Shapes.new({
		kind = "panel",
		material = "nightRaised",
		parent = wrapper,
		size = UDim2.fromScale(1, 1),
		name = "Board",
		plate = "l",
		zIndex = 2,
	})
	board.setFill(Theme.palette.plumDeep, 0)
	local paper = Shapes.new({
		kind = "panel",
		material = "paper",
		parent = board.holder,
		name = "Pages",
		plate = "s",
		padding = 20,
		-- No tilt: a rotated ancestor stops the scrolling page from clipping. The hand-cut layer
		-- and the off-true plate keep the paper crooked.
		zIndex = 3,
	})
	local gutter = Instance.new("Frame")
	gutter.Name = "Gutter"
	gutter.BorderSizePixel = 0
	gutter.BackgroundColor3 = Theme.line.paper
	gutter.AnchorPoint = Vector2.new(0.5, 0)
	gutter.Position = UDim2.fromScale(0.5, 0)
	gutter.Size = UDim2.new(0, 2, 1, 0)
	gutter:SetAttribute("TempArt", "bookGutter")
	gutter.Parent = paper.content
	local closeHolder, close = Controls.seal({
		parent = wrapper,
		icon = "close",
		size = 52,
		name = "Close",
		material = "paperRaised",
		onClick = onClose,
	})
	closeHolder.ZIndex = 4

	local pageHolder: GuiObject? = nil
	local layout: ProfileBookView.Layout? = nil
	local readableFor = function(px: number): number
		return px
	end

	function show(id: ProfileBookView.PageId, direction: number)
		current = id
		for index, page in ProfileBookView.PAGES do
			local open = page.id == id
			tabs[index].setOpen(open)
			-- The open bookmark rises out of the book.
			Motion.tween(tabs[index].holder, Theme.motion.select, {
				Position = UDim2.fromOffset(0, if open then -LIFT else 0),
			})
		end
		local l = layout
		if not l then
			return
		end
		if pageHolder then
			pageHolder:Destroy()
		end
		-- The paper's inner height (the plate and its padding take the rest of the page rect).
		local minHeight = math.max(240, l.page.h - 80)
		local scroll = Instance.new("ScrollingFrame")
		scroll.Name = "Spread_" .. id
		scroll.BackgroundTransparency = 1
		scroll.BorderSizePixel = 0
		scroll.Size = UDim2.fromScale(1, 1)
		scroll.ScrollBarThickness = 6
		scroll.ScrollBarImageColor3 = Theme.text.onPaperSecondary
		scroll.ScrollingDirection = Enum.ScrollingDirection.Y
		scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
		scroll.CanvasSize = UDim2.new()
		scroll.Selectable = false
		scroll.Parent = paper.content
		pageHolder = scroll
		local left = Instance.new("Frame")
		left.Name = "Left"
		left.BackgroundTransparency = 1
		local right = Instance.new("Frame")
		right.Name = "Right"
		right.BackgroundTransparency = 1
		if l.spread then
			-- Facing pages either side of the gutter.
			-- At least a page tall (and growing past it, scrolling): the list layouts centre
			-- their content in that height.
			left.Size = UDim2.new(0.5, -24, 0, minHeight)
			right.Size = UDim2.new(0.5, -24, 0, minHeight)
			right.Position = UDim2.new(0.5, 24, 0, 0)
		else
			list(scroll, 18)
			left.Size = UDim2.fromScale(1, 0)
			right.Size = UDim2.fromScale(1, 0)
			left.LayoutOrder = 1
			right.LayoutOrder = 2
		end
		left.AutomaticSize = Enum.AutomaticSize.Y
		right.AutomaticSize = Enum.AutomaticSize.Y
		left.Parent = scroll
		right.Parent = scroll
		gutter.Visible = l.spread
		BUILDERS[id]({
			left = left,
			right = right,
			readable = readableFor,
			spread = l.spread,
			minHeight = minHeight,
			vAlign = if l.spread then Enum.VerticalAlignment.Center else Enum.VerticalAlignment.Top,
		}, view)
		Motion.pageTurn(scroll, direction)
	end

	local function turn(delta: number)
		local nextId = ProfileBookView.step(current, delta)
		if nextId == current then
			return
		end
		show(nextId, delta)
		for index, page in ProfileBookView.PAGES do
			if page.id == nextId then
				Focus.start(tabs[index].button)
			end
		end
	end

	Kit.layout(root, wrapper, function(canvas: UiLayout.Canvas)
		local l = ProfileBookView.layout(canvas)
		layout = l
		readableFor = function(px: number): number
			return UiLayout.readablePx(px, canvas.s)
		end
		Kit.place(wrapper, l.book)
		paper.holder.Position = UDim2.fromOffset(l.page.x, l.page.y)
		paper.holder.Size = UDim2.fromOffset(l.page.w, l.page.h)
		for index, slot in tabSlots do
			Kit.place(slot, l.tabs[index])
		end
		Kit.place(closeHolder, l.close)
		show(current, 0)
	end)

	ContextActionService:BindActionAtPriority(
		PAGE_KEYS,
		function(_, inputState: Enum.UserInputState, input: InputObject)
			if inputState ~= Enum.UserInputState.Begin then
				return Enum.ContextActionResult.Pass
			end
			turn(if input.KeyCode == Enum.KeyCode.ButtonL1 then -1 else 1)
			return Enum.ContextActionResult.Sink
		end,
		false,
		Enum.ContextActionPriority.High.Value,
		Enum.KeyCode.ButtonL1,
		Enum.KeyCode.ButtonR1
	)
	wrapper.Destroying:Connect(function()
		ContextActionService:UnbindAction(PAGE_KEYS)
	end)

	local start = Focus.apply("HUB-PROFILE", {
		keeper = tabs[1].button,
		record = tabs[2].button,
		candles = tabs[3].button,
		close = close,
	})
	if start then
		Focus.start(start)
	end
	return { holder = wrapper, close = close }
end

return ProfileBook
