--!strict
-- The Curiosity Shop's PATRON shelf (the permanent Game Passes shown as objects on the Patron
-- plinth). Mounted by Screens/Hub/ShopV2 while its PATRON tag is open; it owns everything between
-- the rail and the screen's bottom edge:
--
--   Display   Presentation/Shop/PassShelfDisplay: the chosen pass's props on the plinth (a key and a
--             patron plaque, a keyring and a ticket rack, a music box, a cabinet and a scrapbook),
--             in a transparent viewport over the room; or, in WHAT YOU GET for Night Patron, the
--             real profile pieces on the identity stage (Presentation/Shop/IdentityDisplay, the
--             player's own name on the nameplate and no gift box: it is not a bundle).
--   Slip      the pass's name, an OWNED stamp, what it is and what it gives, in plain paper words.
--   Benefit   the slot passes' comparison (3 -> 8 saved outfits, 4 -> 6 emote slots, 3 -> 6 shelf
--             slots) as numbered chips, the extra ones lit, over the display.
--   Ticket    GET (Roblox's own prompt through Screens/Hub/PassPurchase, the ONLY Game Pass prompt),
--             WAITING, or an OWNED stamp. Never a prompt when owned or when the pass has no id here;
--             no Robux number is drawn. Ownership is the server's: the prompt's result is never
--             trusted, `pass.updated` redraws the shelf.
--   Steps     previous / next pass and "n OF m"; THE PASS / WHAT YOU GET toggles the display.
--
-- Mobile: the same rects as the rest of the shop (UX/ShopSceneView.layout), 44 pt targets. Controller:
-- the step strip is the shop's "tray" focus group and the ticket its "ticket" (SHOP-01). Reduced
-- Motion: the displays hold still. Built once per open and redrawn from events: no per-frame work.
-- Every word is UX/ShopPassShelfView.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UX = Shared:WaitForChild("UX")
local IdentityDisplayView = require(UX:WaitForChild("IdentityDisplayView"))
local ShopPassShelfView = require(UX:WaitForChild("ShopPassShelfView"))
local ShopSceneView = require(UX:WaitForChild("ShopSceneView"))
local LaunchCatalog = require(Shared:WaitForChild("Catalog"):WaitForChild("LaunchCatalog"))

local UI = script.Parent.Parent.Parent
local Theme = require(UI.Theme)
local Session = require(UI.Session)
local Ink = UI:WaitForChild("Ink")
local Shapes = require(Ink.Shapes)
local Controls = require(Ink.Controls)
local Pieces = require(Ink.Pieces)
local Type = require(Ink.Type)
local Identity = require(Ink.Identity)
local IdentityFace = require(Ink.IdentityFace)
local PassPurchase = require(script.Parent.PassPurchase)

local Presentation = UI.Parent:WaitForChild("Presentation"):WaitForChild("Shop")
local IdentityDisplay = require(Presentation:WaitForChild("IdentityDisplay"))
local PassShelfDisplay = require(Presentation:WaitForChild("PassShelfDisplay"))

local ShopPassShelf = {}

export type Options = {
	layer: Frame, -- the paper layer (canvas pixels): the slip, the strip, the ticket
	viewports: Frame, -- where the 3D displays go (the same canvas space, below the paper)
	layout: ShopSceneView.Layout,
	px: (number) -> number,
	reduced: boolean,
	state: () -> { [string]: any }?, -- the latest Hub view
	refresh: () -> (), -- re-reads the Hub view (yields)
	toast: (kind: string, text: string) -> (),
}

export type Shelf = {
	stepGroup: GuiObject, -- the controller's "tray": previous / next
	firstHit: GuiObject, -- the first control in it (what the rail's Down reaches)
	ticketHit: GuiObject, -- the controller's "ticket"
	step: (direction: number) -> (),
	select: (passId: string) -> (),
	destroy: () -> (),
}

local WAIT_LIMIT = 25 -- seconds the shelf waits for the server before it asks again

local function fixedText(label: TextLabel)
	label.AutomaticSize = Enum.AutomaticSize.None
	label.TextWrapped = true
	label.TextYAlignment = Enum.TextYAlignment.Top
end

function ShopPassShelf.mount(o: Options): Shelf
	local alive = true
	local l = o.layout
	local px = o.px
	local mode: ShopPassShelfView.Mode = "pass"
	local selectedId: string? = nil
	local waiting = false
	local waitTicket = 0
	local fresh: any = nil -- the passes section the server pushed after a prompt closed
	local reported: { [string]: boolean } = {}
	local view: ShopPassShelfView.View = { entries = {}, loading = true }
	local rect = ShopSceneView.showcaseRect(l)

	local function hubState(): { [string]: any }
		local hub = o.state()
		return { passes = fresh or (if hub then hub.passes else nil) }
	end

	local root = Instance.new("Frame")
	root.Name = "PassShelf"
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromScale(1, 1)
	root.ZIndex = 24
	root.Parent = o.layer

	-- Displays (3D) ------------------------------------------------------------------------------
	local passDisplay: PassShelfDisplay.Display? = nil
	local identityDisplay: IdentityDisplay.Display? = nil
	local displayFailed = false
	local drawnKey: string? = nil

	local function clearIdentity()
		if identityDisplay then
			identityDisplay.destroy()
			identityDisplay = nil
		end
	end

	local function rectPosition(): (UDim2, UDim2)
		return UDim2.fromOffset(rect.x, rect.y), UDim2.fromOffset(rect.w, rect.h)
	end

	-- Paper ----------------------------------------------------------------------------------------
	local slip = Shapes.new({
		kind = "slip",
		material = "paperRaised",
		parent = root,
		size = UDim2.fromOffset(l.slip.w, l.slip.h),
		position = UDim2.fromOffset(l.slip.x, l.slip.y),
		name = "PassSlip",
		plate = "m",
		padding = 14,
		zIndex = 25,
	})
	local kicker = Type.label({
		parent = slip.content,
		text = "",
		role = Theme.type.kicker,
		size = px(13),
		color = Theme.text.onPaperSecondary,
		box = UDim2.new(1, -px(110), 0, px(16)),
		name = "Kicker",
		zIndex = 28,
	})
	local nameHeight = px(if l.compact then 30 else 40)
	local nameLabel = Type.label({
		parent = slip.content,
		text = "",
		role = Theme.type.screen,
		size = px(if l.compact then 24 else 32),
		color = Theme.text.onPaper,
		box = UDim2.new(1, 0, 0, nameHeight),
		position = UDim2.fromOffset(0, px(16) + 2),
		name = "Name",
		scaled = true,
		zIndex = 28,
	})
	local bodyTop = px(16) + nameHeight + 8
	local body = Type.label({
		parent = slip.content,
		text = "",
		role = Theme.type.body,
		size = px(if l.compact then 14 else 16),
		color = Theme.text.onPaperSecondary,
		box = UDim2.new(1, 0, 1, -bodyTop),
		position = UDim2.fromOffset(0, bodyTop),
		name = "Body",
		scaled = true,
		zIndex = 28,
	})
	fixedText(body)
	local stampSlot = Instance.new("Frame")
	stampSlot.Name = "StampSlot"
	stampSlot.BackgroundTransparency = 1
	stampSlot.Size = UDim2.fromOffset(px(110), px(34))
	stampSlot.AnchorPoint = Vector2.new(1, 0)
	stampSlot.Position = UDim2.fromScale(1, 0)
	stampSlot.ZIndex = 30
	stampSlot.Parent = slip.content

	-- THE PASS / WHAT YOU GET, on the strip the rail leaves under it.
	local toggleW = math.floor((l.subRail.w - 8) / 2)
	local setMode: (which: ShopPassShelfView.Mode) -> ()
	local function modeButton(text: string, index: number, which: ShopPassShelfView.Mode)
		local button = Controls.button({
			parent = root,
			text = text,
			style = "paper",
			small = true,
			size = UDim2.fromOffset(toggleW, l.subRail.h),
			position = UDim2.fromOffset(l.subRail.x + (index - 1) * (toggleW + 8), l.subRail.y),
			name = "Mode_" .. which,
			onClick = function()
				setMode(which)
			end,
		})
		button.holder.ZIndex = 27
		return button
	end
	local passButton = modeButton(ShopPassShelfView.MODE_PASS, 1, "pass")
	local benefitButton = modeButton(ShopPassShelfView.MODE_BENEFIT, 2, "benefit")

	-- The step strip (previous / next and "n OF m"), along the bottom of the display.
	local strip = Instance.new("Frame")
	strip.Name = "PassSteps"
	strip.BackgroundTransparency = 1
	strip.ZIndex = 26
	strip.Position = UDim2.fromOffset(l.focus.x, l.focus.y)
	strip.Size = UDim2.fromOffset(l.focus.w, l.focus.h)
	strip.Parent = root
	local stepW = math.max(l.focus.h, px(48))
	local redraw: () -> ()
	local function stepBy(direction: number)
		if #view.entries < 2 then
			return
		end
		local index = ShopPassShelfView.indexOf(view, selectedId)
		local nextIndex = ShopPassShelfView.step(index, direction, #view.entries)
		selectedId = view.entries[nextIndex].id
		redraw()
	end
	local prev = Controls.button({
		parent = strip,
		text = "<",
		style = "paper",
		size = UDim2.fromOffset(stepW, l.focus.h),
		position = UDim2.fromOffset(0, 0),
		name = "PreviousPass",
		onClick = function()
			stepBy(-1)
		end,
	})
	prev.holder.ZIndex = 27
	local nextButton = Controls.button({
		parent = strip,
		text = ">",
		style = "paper",
		size = UDim2.fromOffset(stepW, l.focus.h),
		position = UDim2.new(1, -stepW, 0, 0),
		name = "NextPass",
		onClick = function()
			stepBy(1)
		end,
	})
	nextButton.holder.ZIndex = 27
	local caption = Shapes.new({
		kind = "tag",
		material = "paperRaised",
		parent = strip,
		size = UDim2.new(1, -(stepW + 8) * 2, 1, 0),
		position = UDim2.fromOffset(stepW + 8, 0),
		name = "Caption",
		plate = "s",
		padding = 4,
		zIndex = 26,
	})
	local captionKicker = Type.label({
		parent = caption.content,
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
	local captionName = Type.label({
		parent = caption.content,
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

	-- The slot passes' benefit chips, over the lower part of the display.
	local chipsPanel = Shapes.new({
		kind = "tag",
		material = "paperRaised",
		parent = root,
		size = UDim2.fromOffset(rect.w, math.floor(rect.h * 0.26)),
		position = UDim2.fromOffset(rect.x, l.focus.y - math.floor(rect.h * 0.26) - 8),
		name = "BenefitChips",
		plate = "s",
		padding = 8,
		zIndex = 26,
	})
	local chipsTitle = Type.label({
		parent = chipsPanel.content,
		text = "",
		role = Theme.type.caption,
		size = px(18),
		color = Theme.text.onPaper,
		align = Enum.TextXAlignment.Center,
		box = UDim2.fromScale(1, 0.34),
		name = "Compare",
		scaled = true,
		zIndex = 28,
	})
	local chipsRow = Instance.new("Frame")
	chipsRow.Name = "Chips"
	chipsRow.BackgroundTransparency = 1
	chipsRow.Size = UDim2.fromScale(1, 0.34)
	chipsRow.Position = UDim2.fromScale(0, 0.36)
	chipsRow.ZIndex = 28
	chipsRow.Parent = chipsPanel.content
	local chipsLayout = Instance.new("UIListLayout")
	chipsLayout.FillDirection = Enum.FillDirection.Horizontal
	chipsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	chipsLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	chipsLayout.Padding = UDim.new(0, 6)
	chipsLayout.Parent = chipsRow
	local chipsCaption = Type.label({
		parent = chipsPanel.content,
		text = "",
		role = Theme.type.body,
		size = px(14),
		color = Theme.text.onPaperSecondary,
		align = Enum.TextXAlignment.Center,
		box = UDim2.fromScale(1, 0.28),
		position = UDim2.fromScale(0, 0.72),
		name = "Caption",
		scaled = true,
		zIndex = 28,
	})
	chipsPanel.holder.Visible = false

	-- The ticket (GET / WAITING / OWNED) and the promise note under it.
	local ticket = Controls.button({
		parent = root,
		text = ShopPassShelfView.GET,
		style = "candle",
		size = UDim2.fromOffset(l.ticket.w, l.ticket.h),
		position = UDim2.fromOffset(l.ticket.x, l.ticket.y),
		name = "PassTicket",
		onClick = function()
			local entry = ShopPassShelfView.selected(view, selectedId)
			if not entry or waiting then
				return
			end
			local t = ShopPassShelfView.ticket(entry, waiting)
			if not t.enabled then
				return
			end
			local passes = hubState().passes
			if typeof(passes) ~= "table" then
				return
			end
			if PassPurchase.prompt(passes :: any, entry.id) then
				waiting = true
				waitTicket += 1
				local mine = waitTicket
				task.delay(WAIT_LIMIT, function()
					if alive and waiting and mine == waitTicket then
						-- The server has not answered: ask it directly rather than waiting forever.
						task.spawn(function()
							local answer = PassPurchase.refresh()
							if not alive then
								return
							end
							if answer then
								fresh = answer
							end
							waiting = false
							o.refresh()
							redraw()
						end)
					end
				end)
				redraw()
			else
				o.toast("error", "The purchase window could not open. Try again in a moment.")
			end
		end,
	})
	ticket.holder.ZIndex = 27
	local promise = Shapes.new({
		kind = "tag",
		material = "paperRaised",
		parent = root,
		size = UDim2.fromOffset(l.note.w, l.note.h),
		position = UDim2.fromOffset(l.note.x, l.note.y),
		name = "PassPromise",
		plate = "s",
		padding = 6,
		zIndex = 26,
	})
	local promiseLabel = Type.label({
		parent = promise.content,
		text = ShopPassShelfView.PROMISE,
		role = Theme.type.caption,
		size = px(13),
		color = Theme.text.onPaperSecondary,
		-- Clear of the tag's punched hole on the left edge.
		box = UDim2.new(1, -px(14), 1, 0),
		position = UDim2.fromOffset(px(14), 0),
		name = "Promise",
		scaled = true,
		zIndex = 28,
	})
	fixedText(promiseLabel)
	promiseLabel.TextYAlignment = Enum.TextYAlignment.Center

	-- The sign when the shelf has nothing (the server's passes not here yet).
	local emptyLabel = Type.label({
		parent = root,
		text = ShopPassShelfView.LOADING,
		role = Theme.type.body,
		size = px(18),
		color = Theme.text.onNightSecondary,
		align = Enum.TextXAlignment.Center,
		box = UDim2.fromOffset(rect.w, px(30)),
		position = UDim2.fromOffset(rect.x, rect.y + math.floor(rect.h / 2)),
		name = "Empty",
		zIndex = 27,
	})

	-- Drawing -----------------------------------------------------------------------------------------
	local function setStamp(text: string?)
		for _, child in stampSlot:GetChildren() do
			child:Destroy()
		end
		stampSlot.Visible = text ~= nil
		if text then
			Pieces.stamp({
				parent = stampSlot,
				text = text,
				tone = "ink",
				size = px(13),
				tilt = -6,
				position = UDim2.fromScale(1, 0),
				anchor = Vector2.new(1, 0),
				name = "State",
			})
		end
	end

	local function drawChips(entry: ShopPassShelfView.Entry)
		for _, child in chipsRow:GetChildren() do
			if not child:IsA("UIListLayout") then
				child:Destroy()
			end
		end
		local size = math.max(px(30), 28)
		for _, chip in entry.benefit.chips do
			local shape = Shapes.new({
				kind = "tag",
				material = "paperRaised",
				parent = chipsRow,
				size = UDim2.fromOffset(size, size),
				name = "Chip" .. chip.index,
				plate = "s",
				padding = 2,
				order = chip.index,
				zIndex = 29,
			})
			shape.setFill(if chip.extra then Theme.palette.candle else Theme.palette.paperShade, 0)
			Type.label({
				parent = shape.content,
				text = tostring(chip.index),
				role = Theme.type.caption,
				size = px(15),
				color = Theme.text.onPaper,
				align = Enum.TextXAlignment.Center,
				box = UDim2.fromScale(1, 1),
				name = "Number",
				zIndex = 30,
			})
		end
	end

	local function drawDisplay(entry: ShopPassShelfView.Entry)
		local wantIdentity = mode == "benefit" and entry.benefit.kind == "identity"
		local key = entry.id .. ":" .. mode .. ":" .. (if entry.owned then "1" else "0")
		if key == drawnKey then
			local position, size = rectPosition()
			if passDisplay then
				passDisplay.setRect(position, size)
			end
			if identityDisplay then
				identityDisplay.setRect(position, size)
			end
			return
		end
		drawnKey = key
		if displayFailed then
			return
		end
		if wantIdentity then
			if passDisplay then
				passDisplay.viewport.Visible = false
			end
			clearIdentity()
			local sample = Players.LocalPlayer.DisplayName
			local pieces: { IdentityDisplayView.Piece } = {}
			for _, id in entry.benefit.itemIds do
				local item = LaunchCatalog.DEFAULT.byId[id]
				if item then
					table.insert(
						pieces,
						IdentityDisplayView.pieceOfItem(item :: any, entry.owned, item.displayName)
					)
				end
			end
			local position, size = rectPosition()
			local ok, made = pcall(function(): IdentityDisplay.Display?
				return IdentityDisplay.bundle(pieces, sample, {
					parent = o.viewports,
					position = position,
					size = size,
					zIndex = 22,
					reduced = o.reduced,
					colour = Identity.colour,
					paint = IdentityFace.paint,
					inset = l.focus.h / math.max(rect.h, 1),
					aspect = rect.w / math.max(rect.h, 1),
					packaging = false,
				})
			end)
			if ok and made then
				identityDisplay = made
			else
				warn("[ShopPassShelf] the identity stage failed (" .. tostring(made) .. ")")
				if passDisplay then
					passDisplay.viewport.Visible = true
				end
			end
			return
		end
		clearIdentity()
		if not passDisplay then
			local position, size = rectPosition()
			local options: PassShelfDisplay.Options = {
				parent = o.viewports,
				position = position,
				size = size,
				zIndex = 22,
				reduced = o.reduced,
				aspect = rect.w / math.max(rect.h, 1),
			}
			local ok, made = pcall(PassShelfDisplay.mount, options)
			if not ok or not made then
				warn("[ShopPassShelf] the plinth failed (" .. tostring(made) .. ")")
				displayFailed = true
				return
			end
			passDisplay = made :: PassShelfDisplay.Display
		end
		local display = passDisplay :: PassShelfDisplay.Display
		display.viewport.Visible = true
		display.setPass(entry.id, true)
	end

	redraw = function()
		if not alive then
			return
		end
		view = ShopPassShelfView.build(hubState(), waiting)
		local entry = ShopPassShelfView.selected(view, selectedId)
		local any = entry ~= nil
		emptyLabel.Visible = not any
		emptyLabel.Text = if view.loading
			then ShopPassShelfView.LOADING
			else ShopPassShelfView.EMPTY_TITLE .. ". " .. ShopPassShelfView.EMPTY_LINE
		slip.holder.Visible = any
		strip.Visible = any
		ticket.holder.Visible = any
		promise.holder.Visible = any
		passButton.holder.Visible = any
		benefitButton.holder.Visible = any
		if not entry then
			chipsPanel.holder.Visible = false
			if passDisplay then
				passDisplay.viewport.Visible = false
			end
			clearIdentity()
			drawnKey = nil
			return
		end
		selectedId = entry.id
		kicker.Text = Type.caseFor(Theme.type.kicker, entry.kicker)
		nameLabel.Text = entry.name
		if mode == "benefit" then
			local lines: { string } = {}
			for _, line in entry.benefits do
				table.insert(lines, "\u{2022} " .. line)
			end
			table.insert(lines, entry.benefit.caption)
			body.Text = table.concat(lines, "\n")
		else
			body.Text = entry.description .. "\n" .. entry.status
		end
		setStamp(entry.stamp)
		passButton.setStyle(if mode == "pass" then "candle" else "paper")
		benefitButton.setStyle(if mode == "benefit" then "candle" else "paper")
		local index = ShopPassShelfView.indexOf(view, selectedId)
		captionKicker.Text =
			Type.caseFor(Theme.type.kicker, ShopPassShelfView.countText(index, #view.entries))
		captionName.Text = entry.name
		prev.setEnabled(#view.entries > 1)
		nextButton.setEnabled(#view.entries > 1)
		local t = ShopPassShelfView.ticket(entry, waiting)
		ticket.setText(t.label)
		ticket.setEnabled(t.enabled)
		ticket.setStyle(if t.enabled then "candle" else "paper")
		local slots = mode == "benefit" and entry.benefit.kind == "slots"
		chipsPanel.holder.Visible = slots
		if slots then
			chipsTitle.Text = ShopPassShelfView.compare(entry.benefit)
			chipsCaption.Text = entry.benefit.caption
			drawChips(entry)
		end
		drawDisplay(entry)
		if not reported[entry.id] then
			reported[entry.id] = true
			-- Telemetry only (Handlers/UxReportHandlers allowlists the pass id).
			task.spawn(
				pcall,
				Session.request,
				"ux.report",
				{ event = "gamepass_view", value = entry.id }
			)
		end
	end

	setMode = function(which: ShopPassShelfView.Mode)
		if mode == which then
			return
		end
		mode = which
		redraw()
	end

	local disconnect = PassPurchase.onUpdated(function(passes: any)
		if not alive then
			return
		end
		fresh = passes
		waiting = false
		task.spawn(function()
			o.refresh()
		end)
		redraw()
	end)

	redraw()

	return {
		stepGroup = strip,
		firstHit = prev.button,
		ticketHit = ticket.button,
		step = stepBy,
		select = function(passId: string)
			selectedId = passId
			redraw()
		end,
		destroy = function()
			if not alive then
				return
			end
			alive = false
			disconnect()
			if passDisplay then
				passDisplay.destroy()
				passDisplay = nil
			end
			clearIdentity()
			root:Destroy()
		end,
	}
end

return ShopPassShelf
