--!strict
-- The Outfits & Passes book (Books id "passes"): the Game Passes, the saved outfits they widen
-- and the profile showcase. Midnight Paper & Ink: a night sheet holding paper things. Top to bottom:
--   * the passes for sale here (or already owned): name, what it is, its benefits and GET / OWNED.
--     GET opens Roblox's own prompt (Screens/Hub/PassPurchase, the ONLY Game Pass prompt) with the id
--     the server gave; no Robux number is printed, so it can never disagree with Creator Hub. A
--     pass with no id in this universe is not shown at all;
--   * OUTFITS: saved looks (3, or 8 with Wardrobe+): SAVE keeps the worn monster's skin and emotes
--     plus your profile pieces, WEAR puts them back (`preset.save` / `preset.apply`, both
--     server-checked against the owned pass);
--   * SHOWCASE: the favourites on your profile card (3, or 6 with Showcase+), `showcase.set`.
-- Every word and state is UX/GamePassBookView over the server's `passes` section. Ownership is the
-- server's, re-read when the prompt closes (`pass.updated`); the book never trusts the prompt.
-- Built per open and redrawn after an action: no per-frame work.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UX = Shared:WaitForChild("UX")
local GamePassBookView = require(UX:WaitForChild("GamePassBookView"))
local MonsterCatalog = require(Shared:WaitForChild("Catalog"):WaitForChild("MonsterCatalog"))
local SliceViews = require(UX:WaitForChild("SliceViews"))

local UI = script.Parent.Parent.Parent
local Theme = require(UI.Theme)
local Session = require(UI.Session)
local Ink = UI:WaitForChild("Ink")
local Shapes = require(Ink.Shapes)
local Controls = require(Ink.Controls)
local Pieces = require(Ink.Pieces)
local Type = require(Ink.Type)
local PassPurchase = require(script.Parent.PassPurchase)

local PassesBook = {}

export type Hooks = {
	root: GuiObject, -- where toasts land
	state: () -> { [string]: any }?, -- the latest Hub view
	refresh: () -> (), -- re-reads the Hub view (yields)
}

-- Candidate kinds for the showcase picker, in the order they are offered.
local SHOWCASE_KINDS = { "badge", "title", "nameplate", "banner", "skin", "emote" }
local PICKER_MAX = 36

local function monsterName(id: string): string
	local def = MonsterCatalog.get(id)
	return if def then def.displayName else id
end

function PassesBook.fill(body: ScrollingFrame, close: TextButton, holder: Frame, hooks: Hooks)
	local alive = true
	-- Telemetry only (Handlers/UxReportHandlers): the book was looked at, one report per pass.
	local passView: any = nil
	local waiting = false
	local busy = false
	local candidates: { { key: string, name: string, kind: string } }? = nil
	local rebuild: () -> ()

	local disconnect = PassPurchase.onUpdated(function(view: any)
		if not alive then
			return
		end
		passView = view
		waiting = false
		hooks.refresh()
		rebuild()
	end)
	holder.Destroying:Connect(function()
		alive = false
		disconnect()
	end)

	local layout = Pieces.list(body, 12, false)
	layout.VerticalAlignment = Enum.VerticalAlignment.Top
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 8)
	pad.PaddingLeft = UDim.new(0, 4)
	pad.PaddingBottom = UDim.new(0, 12)
	pad.Parent = body

	local function state(): { [string]: any }?
		local hub = hooks.state()
		if passView ~= nil then
			local merged: { [string]: any } = table.clone(hub or {})
			merged.passes = passView
			return merged
		end
		return hub
	end

	local function toast(kind: Pieces.ToastKind, title: string)
		Pieces.toast(hooks.root, kind, title)
	end

	local function paper(height: number, order: number, name: string): Shapes.Shape
		return Shapes.new({
			kind = "panel",
			material = "paperRaised",
			parent = body,
			size = UDim2.new(1, -8, 0, height),
			name = name,
			plate = "s",
			padding = 12,
			order = order,
		})
	end

	local function kicker(text: string, order: number)
		Type.label({
			parent = body,
			text = text,
			role = Theme.type.kicker,
			color = Theme.text.onNightSecondary,
			box = UDim2.new(1, 0, 0, 18),
			order = order,
			name = "Kicker",
		})
	end

	local function chips(order: number, name: string): Frame
		local row = Instance.new("Frame")
		row.Name = name
		row.BackgroundTransparency = 1
		row.AutomaticSize = Enum.AutomaticSize.Y
		row.Size = UDim2.new(1, -8, 0, 0)
		row.LayoutOrder = order
		row.Parent = body
		local list = Instance.new("UIListLayout")
		list.FillDirection = Enum.FillDirection.Horizontal
		list.Wraps = true
		list.Padding = UDim.new(0, 8)
		list.SortOrder = Enum.SortOrder.LayoutOrder
		list.VerticalAlignment = Enum.VerticalAlignment.Top
		list.Parent = row
		return row
	end

	-- Passes -------------------------------------------------------------------------------------

	local function drawPass(row: GamePassBookView.Row, order: number)
		local lines = math.ceil(#row.description / 62)
		local height = 56 + lines * 18 + #row.benefits * 18 + 52
		local shape = paper(height, order, "Pass_" .. row.id)
		local column = Instance.new("Frame")
		column.Name = "Column"
		column.BackgroundTransparency = 1
		column.Size = UDim2.fromScale(1, 1)
		column.Parent = shape.content
		Pieces.list(column, 4, false).VerticalAlignment = Enum.VerticalAlignment.Top
		Type.label({
			parent = column,
			text = row.name,
			role = Theme.type.section,
			color = Theme.text.onPaper,
			scaled = true,
			box = UDim2.new(1, 0, 0, 26),
			order = 1,
		})
		Type.label({
			parent = column,
			text = row.description,
			role = Theme.type.caption,
			color = Theme.text.onPaperSecondary,
			wrap = true,
			box = UDim2.new(1, 0, 0, lines * 18),
			order = 2,
		})
		for index, benefit in row.benefits do
			Type.label({
				parent = column,
				text = "· " .. benefit,
				role = Theme.type.caption,
				color = Theme.text.onPaper,
				wrap = true,
				box = UDim2.new(1, 0, 0, 18),
				order = 2 + index,
			})
		end
		local order3 = 10
		if row.owned then
			Pieces.stamp({
				parent = column,
				text = GamePassBookView.OWNED,
				tone = "success",
				size = 15,
				icon = "check",
			}).LayoutOrder =
				order3
		else
			local button = Controls.button({
				parent = column,
				text = row.button,
				style = "candle",
				small = true,
				size = UDim2.fromOffset(180, 48),
				order = order3,
				name = "Get_" .. row.id,
				onClick = function()
					local view = state()
					local passes = if view then view.passes else nil
					if typeof(passes) ~= "table" or not row.canGet then
						return
					end
					if PassPurchase.prompt(passes :: any, row.id) then
						waiting = true
						rebuild()
					else
						toast("error", SliceViews.errorText("SERVICE_UNAVAILABLE"))
					end
				end,
			})
			button.setEnabled(row.canGet)
		end
		task.spawn(pcall, Session.request, "ux.report", { event = "gamepass_view", value = row.id })
	end

	-- Outfits ------------------------------------------------------------------------------------

	local function outfitRequest(intent: string, index: number)
		if busy then
			return
		end
		busy = true
		task.spawn(function()
			local result = Session.request(intent, { index = index })
			if not alive then
				return
			end
			local fresh = PassPurchase.refresh()
			if fresh then
				passView = fresh
			end
			hooks.refresh()
			busy = false
			if result.ok then
				if intent == "preset.apply" and typeof(result.data) == "table" then
					local hub = state()
					local locker = if typeof(hub) == "table" then hub.locker else nil
					local loadout = if typeof(locker) == "table" then locker.loadout else nil
					local worn = if typeof(loadout) == "table" then loadout.Monster else nil
					toast(GamePassBookView.appliedToast(result.data, worn, monsterName))
				else
					toast("success", "Outfit saved")
				end
			else
				toast("error", SliceViews.errorText(result.code))
			end
			rebuild()
		end)
	end

	local function drawOutfits(order: number)
		local presets = GamePassBookView.presets(state(), monsterName)
		kicker("Outfits", order)
		Type.label({
			parent = body,
			text = GamePassBookView.PRESETS_NOTE,
			role = Theme.type.caption,
			color = Theme.text.onNight,
			wrap = true,
			box = UDim2.new(1, -8, 0, 18),
			order = order + 1,
		})
		local row = chips(order + 2, "Outfits")
		for _, chip in presets.chips do
			local save = Controls.button({
				parent = row,
				text = string.format("Save %s · %s", chip.label, chip.detail),
				style = if chip.saved then "paper" else "quiet",
				small = true,
				size = UDim2.fromOffset(190, 44),
				order = chip.index * 2,
				name = "SaveOutfit_" .. chip.label,
				onClick = function()
					outfitRequest("preset.save", chip.index)
				end,
			})
			save.setEnabled(not busy)
			if chip.saved then
				local wear = Controls.button({
					parent = row,
					text = "Wear " .. chip.label,
					style = "candle",
					small = true,
					size = UDim2.fromOffset(120, 44),
					order = chip.index * 2 + 1,
					name = "WearOutfit_" .. chip.label,
					onClick = function()
						outfitRequest("preset.apply", chip.index)
					end,
				})
				wear.setEnabled(not busy)
			end
		end
		if presets.lockedLine then
			Type.label({
				parent = body,
				text = presets.lockedLine,
				role = Theme.type.caption,
				color = Theme.text.onNightSecondary,
				wrap = true,
				box = UDim2.new(1, -8, 0, 18),
				order = order + 3,
			})
		end
	end

	-- Showcase -----------------------------------------------------------------------------------

	local function saveShowcase(keys: { string })
		if busy then
			return
		end
		busy = true
		task.spawn(function()
			local result = Session.request("showcase.set", { slots = keys })
			if not alive then
				return
			end
			local fresh = PassPurchase.refresh()
			if fresh then
				passView = fresh
			end
			hooks.refresh()
			busy = false
			if not result.ok then
				toast("error", SliceViews.errorText(result.code))
			end
			rebuild()
		end)
	end

	-- Owned cosmetics and mastered monsters the player may put on the shelf, read once per open.
	local function loadCandidates()
		if candidates ~= nil then
			return
		end
		local out: { { key: string, name: string, kind: string } } = {}
		local hub = hooks.state()
		for _, entry in
			(if hub and typeof(hub.mastery) == "table" then hub.mastery else {}) :: { any }
		do
			if
				typeof(entry) == "table"
				and entry.candles == 10
				and typeof(entry.monster) == "string"
			then
				table.insert(out, {
					key = "m:" .. entry.monster,
					name = monsterName(entry.monster),
					kind = "monster",
				})
			end
		end
		local result = Session.request("store.catalog", {})
		if
			result.ok
			and typeof(result.data) == "table"
			and typeof(result.data.items) == "table"
		then
			for _, kind in SHOWCASE_KINDS do
				for _, item in result.data.items :: { any } do
					if #out >= PICKER_MAX then
						break
					end
					if
						typeof(item) == "table"
						and item.owned == true
						and item.finished == true
						and item.kind == kind
					then
						table.insert(
							out,
							{ key = "c:" .. item.id, name = item.displayName, kind = kind }
						)
					end
				end
			end
		end
		candidates = out
	end

	local function drawShowcase(order: number)
		local showcase = GamePassBookView.showcase(state())
		kicker("Showcase", order)
		Type.label({
			parent = body,
			text = GamePassBookView.SHOWCASE_LINE
				.. string.format("  (%d of %d)", #showcase.entries, showcase.slots),
			role = Theme.type.caption,
			color = Theme.text.onNight,
			wrap = true,
			box = UDim2.new(1, -8, 0, 18),
			order = order + 1,
		})
		local current: { string } = {}
		for _, entry in showcase.entries do
			table.insert(current, GamePassBookView.entryKey(entry))
		end
		local shelf = chips(order + 2, "Shelf")
		local shelfLabels: { { name: string, kind: string? } } = {}
		for _, entry in showcase.entries do
			table.insert(
				shelfLabels,
				{ name = tostring(entry.name), kind = GamePassBookView.entryKind(entry) }
			)
		end
		local shelfNames = GamePassBookView.distinctNames(shelfLabels)
		for index, entry in showcase.entries do
			local label = shelfNames[index]
			Controls.button({
				parent = shelf,
				text = label .. "  ×",
				style = "candle",
				small = true,
				size = UDim2.fromOffset(math.clamp(#label * 11 + 70, 120, 260), 44),
				order = index,
				name = "Shelf_" .. entry.id,
				onClick = function()
					local next = GamePassBookView.toggled(
						current,
						GamePassBookView.entryKey(entry),
						showcase.slots
					)
					if next then
						saveShowcase(next)
					end
				end,
			})
		end
		if showcase.free > 0 then
			loadCandidates()
			local pool = chips(order + 3, "Picker")
			local open: { any } = {}
			for _, candidate in candidates or {} do
				if table.find(current, candidate.key) == nil then
					table.insert(open, candidate)
				end
			end
			local openNames = GamePassBookView.distinctNames(open)
			for index, candidate in open do
				local label = openNames[index]
				Controls.button({
					parent = pool,
					text = "+ " .. label,
					style = "paper",
					small = true,
					size = UDim2.fromOffset(math.clamp(#label * 11 + 70, 120, 260), 44),
					order = index,
					name = "Add_" .. candidate.key,
					onClick = function()
						local next =
							GamePassBookView.toggled(current, candidate.key, showcase.slots)
						if next then
							saveShowcase(next)
						end
					end,
				})
			end
			if #open == 0 then
				Type.label({
					parent = pool,
					text = "Nothing else to show yet. Badges, titles and mastered monsters land here.",
					role = Theme.type.caption,
					color = Theme.text.onNightSecondary,
					wrap = true,
					box = UDim2.new(1, -8, 0, 18),
				})
			end
		end
		if showcase.lockedLine then
			Type.label({
				parent = body,
				text = showcase.lockedLine,
				role = Theme.type.caption,
				color = Theme.text.onNightSecondary,
				wrap = true,
				box = UDim2.new(1, -8, 0, 18),
				order = order + 4,
			})
		end
	end

	-- Drawing ------------------------------------------------------------------------------------

	function rebuild()
		if not alive then
			return
		end
		for _, child in body:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		local book = GamePassBookView.build(state(), waiting)
		if book.loading then
			Type.label({
				parent = body,
				text = GamePassBookView.LOADING,
				role = Theme.type.body,
				color = Theme.text.onNight,
				box = UDim2.new(1, 0, 0, 24),
				order = 1,
			})
			return
		end
		Type.label({
			parent = body,
			text = book.promise,
			role = Theme.type.caption,
			color = Theme.text.onNightSecondary,
			wrap = true,
			box = UDim2.new(1, -8, 0, 36),
			order = 1,
		})
		for index, row in book.rows do
			drawPass(row, 1 + index)
		end
		local after = 2 + #book.rows
		drawOutfits(after * 10)
		drawShowcase(after * 10 + 10)
	end

	-- The Hub view may predate the passes section on a slow open: read it once, then draw.
	rebuild()
	task.spawn(function()
		local fresh = PassPurchase.refresh()
		if fresh and alive then
			passView = fresh
			rebuild()
		end
	end)

	local first = body:FindFirstChildWhichIsA("GuiObject", true)
	return first or close
end

return PassesBook
