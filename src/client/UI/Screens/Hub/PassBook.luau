--!strict
-- The Battle Pass book (the Rewards book's "Open pass" door; Books id "pass"). Midnight Paper &
-- Ink: a night sheet holding paper things. Top to bottom:
--   * the pass header: tier hex, XP tube toward the next tier, the next reward, the owner's dates
--     when the server gives them and the season countdown (the server's end time against server
--     time, re-read every 30 seconds while the book is open);
--   * the premium plate: Unlock premium (Robux, only with a product), Owned, Waiting (the prompt
--     closed and the server has not confirmed) or "Not on sale yet";
--   * the reward stage for the selected cell: its real preview (identity items through Ink/
--     Identity, skins and emotes through the Hero preview, a calm "Art coming" plate for an
--     unfinished row) and the individual CLAIM;
--   * Claim all (sequential single claims, stops at the first failure, says what landed);
--   * the tier list: Free and Premium cells per tier (locked / claimable / claimed / premium-
--     locked / art coming), selectable by touch, mouse and controller;
--   * the season policy line.
-- Every word and state is UX/PassBookView (headless-tested) over the Hub's `battlePass` section
-- and the `store.catalog` pass row. The ONLY Robux path is Screens/Hub/ShopPurchase; success is
-- the server's answer (premiumOwned), never the prompt closing. Built per open and redrawn after a
-- claim: no per-frame work. Reduced Motion: no extra motion here beyond the Ink controls' own.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SkinTemplates = require(Shared:WaitForChild("Catalog"):WaitForChild("SkinTemplates"))
local UX = Shared:WaitForChild("UX")
local PassBookView = require(UX:WaitForChild("PassBookView"))
local SliceViews = require(UX:WaitForChild("SliceViews"))

local UI = script.Parent.Parent.Parent
local Theme = require(UI.Theme)
local Kit = require(UI.Kit)
local Session = require(UI.Session)
local Ink = UI:WaitForChild("Ink")
local Shapes = require(Ink.Shapes)
local Controls = require(Ink.Controls)
local Pieces = require(Ink.Pieces)
local Identity = require(Ink.Identity)
local Type = require(Ink.Type)
local Icons = require(Ink.Icons)
local Focus = require(Ink.Focus)
local Feel = require(Ink.Feel)
local HeroPreviewPresenter = require(
	UI.Parent
		:WaitForChild("Presentation")
		:WaitForChild("HeroPreview")
		:WaitForChild("HeroPreviewPresenter")
)
local ShopPurchase = require(script.Parent.ShopPurchase)

local PassBook = {}

export type Hooks = {
	root: GuiObject, -- where toasts land
	state: () -> { [string]: any }?, -- the latest Hub view
	refresh: () -> (), -- re-reads the Hub view (yields)
}

local CELL_HEIGHT = 64
local CHIP_WIDTH = 44
local STAGE_HEIGHT = 196
local PREVIEW_SIDE = 150
local CLAIM_PACE_SECONDS = 0.25
-- The purchase flow's key for the pass (ShopPurchase.cosmetic tracks one pending item id).
local PASS_ID = "battle_pass"

local STATE_SHORT: { [string]: string } = {
	claimable = "Ready",
	claimed = "Claimed",
	premiumLocked = "Premium",
	pending = "Art coming",
}

local function stateLine(c: PassBookView.Cell): string
	local short = STATE_SHORT[c.state]
	if c.state == "locked" then
		short = "Tier " .. c.tier
	end
	if c.kindLabel then
		return c.kindLabel .. " · " .. (short or "")
	end
	return short or ""
end

local function longState(c: PassBookView.Cell): string
	if c.state == "claimable" then
		return "Ready to claim."
	elseif c.state == "claimed" then
		return "Claimed."
	elseif c.state == "locked" then
		return "Reach tier " .. c.tier .. " to claim this."
	elseif c.state == "premiumLocked" then
		return "Part of the premium track."
	end
	return PassBookView.ART_COMING_LINE
end

local function skinReady(c: PassBookView.Cell): boolean
	local id, monster = c.itemId, c.monsterId
	if not (id and monster) then
		return false
	end
	local templates = ReplicatedStorage:FindFirstChild("MonsterSkins")
	return SkinTemplates.isSkinItem(id, monster)
		and templates ~= nil
		and templates:FindFirstChild(SkinTemplates.templateName(id)) ~= nil
end

local function key(c: PassBookView.Claim): string
	return c.track .. ":" .. c.tier
end

-- Fills `body` (the sheet's scrolling body). `close` is the sheet's close seal; `holder` the sheet
-- (its destruction ends this book's work). Focus: the HUB-PANEL contract (close, then the list).
function PassBook.fill(body: ScrollingFrame, close: TextButton, holder: Frame, hooks: Hooks)
	local alive = true
	-- Telemetry only (Handlers/UxReportHandlers).
	task.spawn(pcall, Session.request, "ux.report", { event = "pass_view", value = "book" })
	local storeCatalog: any = nil
	local storeLoading = true
	local waiting = false
	local busy = false
	local selected: PassBookView.Claim? = nil
	local view: PassBookView.View = PassBookView.build(hooks.state(), nil, { loading = true })
	local hero: HeroPreviewPresenter.Preview? = nil
	local premium: ShopPurchase.CosmeticController? = nil
	local hits: { [string]: TextButton } = {}
	local edges: { [string]: Shapes.Shape } = {}
	local stage: Frame? = nil
	local rebuild: () -> ()

	holder.Destroying:Connect(function()
		alive = false
		if hero then
			hero.destroy()
			hero = nil
		end
		if premium then
			premium.destroy()
			premium = nil
		end
	end)

	local layout = Pieces.list(body, 12, false)
	layout.VerticalAlignment = Enum.VerticalAlignment.Top
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 8)
	pad.PaddingLeft = UDim.new(0, 4)
	pad.PaddingBottom = UDim.new(0, 12)
	pad.Parent = body

	local function toast(kind: Pieces.ToastKind, title: string, detail: string?)
		Pieces.toast(hooks.root, kind, title, detail)
	end

	local function readStore()
		local result = Session.request("store.catalog", {})
		if not alive then
			return
		end
		storeLoading = false
		if result.ok then
			storeCatalog = result.data
		end
	end

	local function rebuildView()
		view = PassBookView.build(hooks.state(), storeCatalog, {
			waiting = waiting,
			loading = storeLoading,
		})
		if not selected or not PassBookView.find(view, selected) then
			selected = view.selected
		end
	end

	-- Claims -----------------------------------------------------------------------------------------

	local function claimRequest(claim: PassBookView.Claim): (boolean, string?)
		local result = Session.request("reward.battlePass", {
			tier = claim.tier,
			track = claim.track,
		})
		return result.ok, result.code
	end

	local function claimOne(c: PassBookView.Cell)
		if busy or not c.canClaim then
			return
		end
		busy = true
		task.spawn(function()
			local ok, code = claimRequest({ tier = c.tier, track = c.track })
			hooks.refresh()
			busy = false
			if not alive then
				return
			end
			if ok then
				toast("success", "Claimed", c.title)
			else
				toast("error", SliceViews.errorText(code))
			end
			rebuild()
		end)
	end

	local function claimAll()
		if busy or #view.batch == 0 then
			return
		end
		busy = true
		local before = view
		task.spawn(function()
			local sent = 0
			local summary = PassBookView.runClaims(before.batch, function(claim)
				if sent > 0 then
					task.wait(CLAIM_PACE_SECONDS) -- calm pacing under the reward bucket
				end
				sent += 1
				return claimRequest(claim)
			end)
			hooks.refresh()
			busy = false
			if not alive then
				return
			end
			local lines = PassBookView.landedLines(before, summary.landed)
			local shown = {}
			for index = 1, math.min(#lines, 3) do
				table.insert(shown, lines[index])
			end
			local detail = if #shown > 0
				then table.concat(shown, "; ") .. (if #lines > 3 then "; and more" else "")
				else nil
			toast(
				if summary.failed then "warning" else "success",
				PassBookView.summaryText(summary),
				detail
			)
			rebuild()
		end)
	end

	-- Premium purchase (the only Robux path is ShopPurchase) ----------------------------------------

	local function premiumEvent(event: ShopPurchase.CosmeticEvent, _itemId: string)
		if not alive then
			return
		end
		if event == "waiting" then
			waiting = true
			rebuildView()
			rebuild()
			-- No push exists for the pass: the server's catalog is read until it says premium is
			-- owned (or the wait limit passes; reopening the book reads it again).
			task.spawn(function()
				local waited = 0
				while alive and waiting and waited < ShopPurchase.POLL_LIMIT_SECONDS do
					task.wait(ShopPurchase.POLL_SECONDS)
					waited += ShopPurchase.POLL_SECONDS
					if not (alive and waiting) then
						return
					end
					readStore()
					local pass = if typeof(storeCatalog) == "table" then storeCatalog.pass else nil
					if typeof(pass) == "table" and pass.premiumOwned == true and premium then
						premium.owned(PASS_ID)
						return
					end
				end
			end)
		elseif event == "cancelled" then
			waiting = false
		elseif event == "failed" then
			waiting = false
			toast("error", SliceViews.errorText("SERVICE_UNAVAILABLE"))
		elseif event == "granted" then
			waiting = false
			hooks.refresh()
			readStore()
			if alive then
				toast("success", "Premium unlocked", "Its rewards are ready as you reach them.")
				rebuild()
			end
		end
	end

	local function buyPremium()
		local plate = view.premium
		if not plate.canBuy or waiting then
			return
		end
		local controller = premium
		if not controller then
			controller = ShopPurchase.cosmetic(premiumEvent)
			premium = controller
		end
		-- The id comes from the server's `store.catalog` pass row (productId > 0 only while the
		-- pass may be sold); ownership is confirmed by the server's answer, never by the prompt.
		(controller :: ShopPurchase.CosmeticController).buy({
			id = PASS_ID,
			productId = plate.productId,
		})
	end

	-- Drawing ------------------------------------------------------------------------------------------

	local function framed(
		parent: Instance,
		height: number,
		order: number,
		name: string
	): Shapes.Shape
		return Shapes.new({
			kind = "panel",
			material = "paperRaised",
			parent = parent,
			size = UDim2.new(1, -8, 0, height),
			name = name,
			plate = "s",
			padding = 12,
			order = order,
		})
	end

	local function headerCard(order: number)
		local countdown = PassBookView.countdown(view.endsAt, Session.serverNow())
		local shape = framed(
			body,
			-- The countdown row (20 + the list gap) sits under the next-reward line and the dates;
			-- the card grows by a full row so it is never clipped (live check 2026-10-22).
			96 + (if view.window then 16 else 0) + (if countdown then 34 else 0),
			order,
			"Header"
		)
		local hex = Pieces.levelHex(shape.content, view.tier, 56)
		hex.Position = UDim2.fromOffset(0, 0)
		local column = Instance.new("Frame")
		column.Name = "Column"
		column.BackgroundTransparency = 1
		column.Position = UDim2.fromOffset(72, 0)
		column.Size = UDim2.new(1, -72, 1, 0)
		column.Parent = shape.content
		Pieces.list(column, 4, false).VerticalAlignment = Enum.VerticalAlignment.Top
		Type.label({
			parent = column,
			text = string.format("%s · tier %d of %d", view.name, view.tier, view.maxTier),
			role = Theme.type.section,
			color = Theme.text.onPaper,
			scaled = true,
			box = UDim2.new(1, 0, 0, 26),
			order = 1,
		})
		local _, setTube = Pieces.tube(column, UDim2.new(1, -8, 0, 12), Theme.accent.xp, 2)
		setTube(view.fraction)
		Type.label({
			parent = column,
			text = view.progressText,
			role = Theme.type.caption,
			color = Theme.text.onPaperSecondary,
			order = 3,
		})
		if view.nextText then
			Type.label({
				parent = column,
				text = view.nextText,
				role = Theme.type.caption,
				color = Theme.text.onPaperSecondary,
				wrap = true,
				order = 4,
			})
		end
		if view.window then
			Type.label({
				parent = column,
				text = view.window,
				role = Theme.type.caption,
				color = Theme.text.onPaperMuted,
				order = 5,
			})
		end
		if countdown then
			local label = Type.label({
				parent = column,
				text = countdown,
				role = Theme.type.section,
				color = Theme.text.onPaper,
				box = UDim2.new(1, 0, 0, 20),
				scaled = true,
				order = 6,
				name = "Countdown",
			})
			local endsAt = view.endsAt
			local function tick()
				if not label.Parent then
					return
				end
				label.Text = Type.caseFor(
					Theme.type.section,
					PassBookView.countdown(endsAt, Session.serverNow()) or "Season over"
				)
				task.delay(30, tick)
			end
			task.delay(30, tick)
		end
	end

	local function premiumCard(order: number)
		local plate = view.premium
		local shape = framed(body, 84, order, "Premium")
		local action = Instance.new("Frame")
		action.Name = "Action"
		action.BackgroundTransparency = 1
		action.AnchorPoint = Vector2.new(1, 0.5)
		action.Position = UDim2.fromScale(1, 0.5)
		action.Size = UDim2.fromOffset(230, 56)
		action.Parent = shape.content
		Pieces.list(action, 4, false, Enum.HorizontalAlignment.Right)
		local words = Instance.new("Frame")
		words.Name = "Words"
		words.BackgroundTransparency = 1
		words.Size = UDim2.new(1, -246, 1, 0)
		words.Parent = shape.content
		Pieces.list(words, 2, false).VerticalAlignment = Enum.VerticalAlignment.Center
		Type.label({
			parent = words,
			text = "Premium track",
			role = Theme.type.compact,
			color = Theme.text.onPaper,
			order = 1,
		})
		if plate.line ~= "" then
			Type.label({
				parent = words,
				text = plate.line,
				role = Theme.type.caption,
				color = Theme.text.onPaperSecondary,
				wrap = true,
				order = 2,
			})
		end
		if plate.state == "buy" then
			Controls.button({
				parent = action,
				text = string.format("%s · %s Robux", plate.label, plate.priceText or ""),
				style = "candle",
				small = true,
				size = UDim2.fromOffset(230, 52),
				name = "UnlockPremium",
				onClick = buyPremium,
			})
		elseif plate.state == "owned" then
			Pieces.stamp({
				parent = action,
				text = "Unlocked",
				tone = "success",
				size = 15,
				icon = "check",
			})
		else
			-- Waiting, loading and "Not on sale yet" are plain words, never a dead button.
			Type.label({
				parent = action,
				text = plate.label,
				role = Theme.type.hudLabel,
				color = Theme.text.onPaperSecondary,
				align = Enum.TextXAlignment.Right,
				box = UDim2.fromOffset(230, 22),
				name = "State",
			})
		end
	end

	local function plateArt(area: Frame, icon: Icons.Name, line: string?)
		Pieces.list(area, 6, false, Enum.HorizontalAlignment.Center)
		local mark = Icons.new(icon, 56, area, Theme.text.onPaperSecondary)
		mark.LayoutOrder = 1
		if line then
			Type.label({
				parent = area,
				text = line,
				role = Theme.type.caption,
				color = Theme.text.onPaperSecondary,
				align = Enum.TextXAlignment.Center,
				wrap = true,
				box = UDim2.new(1, 0, 0, 16),
				order = 2,
			})
		end
	end

	-- The rich preview of the selected cell. Returns an optional action label + callback (PLAY).
	local function drawPreview(area: Frame, c: PassBookView.Cell): (string?, (() -> ())?)
		if hero then
			hero.destroy()
			hero = nil
		end
		if c.preview == "identity" and c.identityKind then
			Pieces.list(area, 0, false, Enum.HorizontalAlignment.Center)
			Identity.preview(
				area,
				c.identityKind,
				{ id = c.itemId, name = c.title, style = c.style },
				"paper",
				Players.LocalPlayer.DisplayName,
				1,
				PREVIEW_SIDE
			)
			return nil, nil
		elseif c.preview == "coins" then
			plateArt(area, "coin", c.title)
			return nil, nil
		elseif (c.preview == "skin" or c.preview == "emote") and c.monsterId then
			if c.preview == "skin" and not skinReady(c) then
				plateArt(area, "candle", "Preview comes with the skin")
				return nil, nil
			end
			local stageShape = Shapes.new({
				kind = "panel",
				material = "nightRaised",
				parent = area,
				size = UDim2.fromScale(1, 1),
				name = "HeroStage",
				plate = "night",
				padding = 4,
			})
			local presenter = HeroPreviewPresenter.new({
				parent = stageShape.content,
				zIndex = 5,
				name = "PassPreview",
				reduced = Kit.reducedMotion(),
			})
			hero = presenter
			presenter.show(c.monsterId, {
				skinItem = if c.preview == "skin" then c.itemId else nil,
				locked = c.state ~= "claimed",
			})
			if presenter.shown() == nil then
				presenter.destroy()
				hero = nil
				stageShape.holder:Destroy()
				plateArt(area, "candle", "Preview not ready here")
				return nil, nil
			end
			local itemId = c.itemId
			if c.preview == "emote" and itemId and presenter.canEmote(itemId) then
				return "Play", function()
					presenter.playEmote(itemId)
				end
			end
			return nil, nil
		end
		plateArt(area, if c.state == "pending" then "candle" else "rewards", c.kindLabel)
		return nil, nil
	end

	local function drawStage()
		local host = stage
		if not host then
			return
		end
		for _, child in host:GetChildren() do
			child:Destroy()
		end
		if hero then
			hero.destroy()
			hero = nil
		end
		local c = PassBookView.find(view, selected)
		host.Visible = c ~= nil
		if not c then
			return
		end
		local area = Instance.new("Frame")
		area.Name = "Preview"
		area.BackgroundTransparency = 1
		area.Size = UDim2.fromOffset(PREVIEW_SIDE, STAGE_HEIGHT - 24)
		area.Parent = host
		local playLabel, play = drawPreview(area, c)
		local words = Instance.new("Frame")
		words.Name = "Words"
		words.BackgroundTransparency = 1
		words.Position = UDim2.fromOffset(PREVIEW_SIDE + 16, 0)
		words.Size = UDim2.new(1, -(PREVIEW_SIDE + 16), 1, 0)
		words.Parent = host
		Pieces.list(words, 4, false).VerticalAlignment = Enum.VerticalAlignment.Top
		Type.label({
			parent = words,
			text = string.format(
				"%s · tier %d",
				if c.track == "free" then "Free" else "Premium",
				c.tier
			),
			role = Theme.type.kicker,
			color = Theme.text.onPaperSecondary,
			box = UDim2.new(1, 0, 0, 16),
			order = 1,
		})
		Type.label({
			parent = words,
			text = c.title,
			role = Theme.type.screen,
			size = 26,
			color = Theme.text.onPaper,
			scaled = true,
			box = UDim2.new(1, 0, 0, 32),
			order = 2,
		})
		local what = {}
		if c.kindLabel then
			table.insert(what, c.kindLabel)
		end
		if c.monsterName then
			table.insert(what, c.monsterName)
		end
		if c.note and c.state ~= "locked" and c.state ~= "premiumLocked" then
			table.insert(what, c.note)
		end
		if #what > 0 then
			Type.label({
				parent = words,
				text = table.concat(what, " · "),
				role = Theme.type.caption,
				color = Theme.text.onPaperSecondary,
				order = 3,
			})
		end
		Type.label({
			parent = words,
			text = longState(c),
			role = Theme.type.caption,
			color = Theme.text.onPaperSecondary,
			wrap = true,
			order = 4,
		})
		local buttons = Instance.new("Frame")
		buttons.Name = "Buttons"
		buttons.BackgroundTransparency = 1
		buttons.Size = UDim2.new(1, 0, 0, 48)
		buttons.LayoutOrder = 5
		buttons.Parent = words
		Pieces.list(buttons, 8, true, Enum.HorizontalAlignment.Left)
		if c.canClaim then
			Controls.button({
				parent = buttons,
				text = "Claim",
				style = "candle",
				small = true,
				size = UDim2.fromOffset(130, 44),
				name = "Claim",
				order = 1,
				onClick = function()
					claimOne(c)
				end,
			})
		elseif c.state == "claimed" then
			Pieces.stamp({
				parent = buttons,
				text = "Claimed",
				tone = "success",
				size = 14,
				icon = "check",
			})
		end
		if playLabel and play then
			Controls.button({
				parent = buttons,
				text = playLabel,
				style = "paper",
				small = true,
				size = UDim2.fromOffset(110, 44),
				name = "PlayPreview",
				order = 2,
				onClick = play,
			})
		end
	end

	local function paintEdges()
		for id, shape in edges do
			local on = selected ~= nil and key(selected) == id
			if on then
				shape.setEdge(Theme.state.focus, 3)
			else
				shape.setEdge(nil, nil)
			end
		end
	end

	local function choose(c: PassBookView.Cell)
		selected = { tier = c.tier, track = c.track }
		paintEdges()
		drawStage()
	end

	local function emptyCell(parent: Instance, order: number, track: string)
		local slot = Instance.new("Frame")
		slot.Name = "None_" .. track
		slot.BackgroundTransparency = 1
		slot.Size = UDim2.new(0.5, -(CHIP_WIDTH / 2 + 6), 1, 0)
		slot.LayoutOrder = order
		slot.Parent = parent
		Type.label({
			parent = slot,
			text = "No reward",
			role = Theme.type.caption,
			color = Theme.text.onNightSecondary,
			align = Enum.TextXAlignment.Center,
			box = UDim2.fromScale(1, 1),
		})
	end

	local function cellCard(parent: Instance, c: PassBookView.Cell, order: number)
		local dim = c.state == "locked" or c.state == "pending" or c.state == "premiumLocked"
		local shape = Shapes.new({
			kind = "slip",
			material = if c.state == "claimed" then "paper" else "paperRaised",
			parent = parent,
			size = UDim2.new(0.5, -(CHIP_WIDTH / 2 + 6), 1, 0),
			name = "Cell_" .. key(c),
			plate = "s",
			padding = 8,
			order = order,
		})
		local column = Instance.new("Frame")
		column.Name = "Column"
		column.BackgroundTransparency = 1
		column.Size = UDim2.fromScale(1, 1)
		column.Parent = shape.content
		Pieces.list(column, 2, false)
		Type.label({
			parent = column,
			text = c.title,
			role = Theme.type.compact,
			color = if dim then Theme.text.onPaperSecondary else Theme.text.onPaper,
			scaled = true,
			box = UDim2.new(1, 0, 0, 22),
			order = 1,
		})
		Type.label({
			parent = column,
			text = stateLine(c),
			role = Theme.type.caption,
			color = if c.state == "claimable" then Theme.text.onPaper else Theme.text.onPaperMuted,
			scaled = true,
			box = UDim2.new(1, 0, 0, 16),
			order = 2,
		})
		local hit = Instance.new("TextButton")
		hit.Name = "Select"
		hit.Text = ""
		hit.AutoButtonColor = false
		hit.BackgroundTransparency = 1
		hit.Size = UDim2.fromScale(1, 1)
		hit.ZIndex = 10
		hit.Parent = shape.holder
		Focus.prepare(hit)
		Feel.wire({
			hit = hit,
			holder = shape.holder,
			shape = shape,
			enabled = function()
				return true
			end,
		})
		Controls.onActivated(hit, function()
			choose(c)
		end)
		hits[key(c)] = hit
		edges[key(c)] = shape
	end

	local function tierRow(entry: PassBookView.Tier, order: number)
		local row = Instance.new("Frame")
		row.Name = "Tier_" .. entry.tier
		row.BackgroundTransparency = 1
		row.Size = UDim2.new(1, -8, 0, CELL_HEIGHT)
		row.LayoutOrder = order
		row.Parent = body
		local list = Pieces.list(row, 6, true, Enum.HorizontalAlignment.Left)
		list.VerticalAlignment = Enum.VerticalAlignment.Center
		local chip = Instance.new("Frame")
		chip.Name = "Chip"
		chip.BackgroundTransparency = 1
		chip.Size = UDim2.fromOffset(CHIP_WIDTH, CHIP_WIDTH)
		chip.LayoutOrder = 1
		chip.Parent = row
		local _, number = Pieces.levelHex(chip, entry.tier, CHIP_WIDTH)
		number.TextColor3 = if entry.reached
			then Theme.text.onNight
			else Theme.text.onNightSecondary
		if entry.free then
			cellCard(row, entry.free, 2)
		else
			emptyCell(row, 2, "free")
		end
		if entry.premium then
			cellCard(row, entry.premium, 3)
		else
			emptyCell(row, 3, "premium")
		end
	end

	local function sectionLabel(text: string, order: number, color: Color3?)
		Type.label({
			parent = body,
			text = text,
			role = Theme.type.section,
			color = color or Theme.text.onNight,
			box = UDim2.new(1, -8, 0, 28),
			order = order,
		})
	end

	function rebuild()
		if not alive then
			return
		end
		rebuildView()
		-- A controller whose selection is inside the book lands back on its cell after the redraw.
		local chosen = GuiService.SelectedObject
		local hadFocus = chosen ~= nil and chosen:IsDescendantOf(body)
		for _, child in body:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		if hero then
			hero.destroy()
			hero = nil
		end
		hits = {}
		edges = {}
		local order = 0
		local function nextOrder(): number
			order += 1
			return order
		end
		if not view.available then
			Type.label({
				parent = body,
				text = "No pass is running right now.",
				role = Theme.type.body,
				color = Theme.text.onNightSecondary,
				wrap = true,
				order = nextOrder(),
			})
			return
		end
		headerCard(nextOrder())
		premiumCard(nextOrder())
		-- The reward stage for the selected cell.
		local panel = framed(body, STAGE_HEIGHT, nextOrder(), "Stage")
		stage = panel.content
		if view.claimAllLabel then
			Controls.button({
				parent = body,
				text = view.claimAllLabel,
				style = "candle",
				size = UDim2.new(1, -8, 0, 52),
				name = "ClaimAll",
				order = nextOrder(),
				onClick = claimAll,
			})
		end
		sectionLabel("Tiers", nextOrder())
		local marked = false
		for _, entry in view.tiers do
			if not entry.reached and not marked then
				marked = true
				if entry.tier > 1 then
					sectionLabel(
						string.format("You are here · tier %d", view.tier),
						nextOrder(),
						Theme.palette.candle
					)
				end
			end
			tierRow(entry, nextOrder())
		end
		Type.label({
			parent = body,
			text = view.policy,
			role = Theme.type.caption,
			color = Theme.text.onNightSecondary,
			wrap = true,
			order = nextOrder(),
			name = "Policy",
		})
		paintEdges()
		drawStage()
		if hadFocus and Focus.directional() and selected then
			local again = hits[key(selected)]
			if again then
				Focus.start(again)
			end
		end
	end

	rebuildView()
	rebuild()
	local start = Focus.apply("HUB-PANEL", { close = close, content = body })
	if start then
		Focus.start(start)
	end
	-- The shop's pass row (premium state and price) arrives a moment later; the plate says
	-- "Checking the shop" until it does.
	task.spawn(function()
		readStore()
		if alive then
			rebuild()
		end
	end)
end

return table.freeze(PassBook)
