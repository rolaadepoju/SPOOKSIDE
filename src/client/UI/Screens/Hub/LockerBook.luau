--!strict
-- The Locker book (Hub): OWN / EQUIP / CUSTOMIZE, not a storefront. All ten launch monsters sit in
-- ONE roster (Screens/Match/RosterStrip: a 5 + 5 grid, or one touch-scrolling strip on a short
-- canvas; never pages; continuous controller focus). The focused monster stands large in a live 3D
-- hero (Presentation/HeroPreview, the same figure and clips as Monster Select) beside its words:
-- state, name, epithet, personality, Mastery candles, the skin it wears, its one ability, and one
-- action. OWNED, FOCUSED, EQUIPPED and LOCKED are kept apart:
--
--   focused   hover, controller focus or a tap shows the monster in the hero; nothing is saved.
--             Opening the book with a monster (`Books.open("locker", id)`) focuses it; nothing is
--             equipped by opening.
--   equipped  EQUIP saves the focused monster (loadout.save: the server validates ownership, saves
--             the profile and shows it on your plaza body at once); the EQUIPPED stamp.
--   owned     every other monster you have unlocked.
--   locked    previewable (veiled, dim in the hero) with its price and a VIEW IN SHOP door that
--             opens the Shop at that monster. Nothing is bought, equipped or configured here.
--
-- Below the hero, for a monster you own, the wardrobe lists only what you really own and can wear
-- (UX/LockerBookView over the Hub's store.catalog): skin, social idle, select / ready animation and
-- result pose with the default look first, and the four emote slots (an empty slot says so). Every
-- change is the existing `store.equip` request; the server re-checks everything. READY and RESULT
-- pose buttons play the monster's own clips on the hero when its profile has them. During your own
-- round the Locker is read-only for the loadout (the server refuses an equip: no hot-swap). Each
-- monster has one attack (its starter attack); no paid power, ever.
--
-- Under the wardrobe sits the profile identity shelf (UX/LockerBookView.identity): the titles,
-- nameplates, banners and badges you own, each with a live preview drawn by UI/Ink/Identity and an
-- EQUIP / UNEQUIP button (the same `store.equip`, no monster: the profile slots are yours, not a
-- monster's). It is not part of a round's loadout. An empty shelf points at the Shop.
--
-- Books (Screens/Hub/Books) owns the sheet, the close seal and the one-book rule; it passes itself
-- in as `Host`.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MonsterCatalog = require(Shared:WaitForChild("Catalog"):WaitForChild("MonsterCatalog"))
local UX = Shared:WaitForChild("UX")
local LockerBookView = require(UX:WaitForChild("LockerBookView"))
local MonsterSelectView = require(UX:WaitForChild("MonsterSelectView"))
local RosterView = require(UX:WaitForChild("RosterView"))
local SliceViews = require(UX:WaitForChild("SliceViews"))
local StoreView = require(UX:WaitForChild("StoreView"))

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
local Focus = require(Ink.Focus)
local HeroPreviewPresenter = require(
	UI.Parent
		:WaitForChild("Presentation")
		:WaitForChild("HeroPreview")
		:WaitForChild("HeroPreviewPresenter")
)
local EmotePanel = require(script.Parent.EmotePanel) -- EMOTE HOOK
local MasteryPanel = require(script.Parent.MasteryPanel) -- MASTERY HOOK
local MasterySelectPips =
	require(UI.Screens:WaitForChild("Match"):WaitForChild("MasterySelectPips"))
local RosterStrip = require(UI.Screens:WaitForChild("Match"):WaitForChild("RosterStrip"))

local LockerBook = {}

-- What Books gives the Locker (Books holds the sheet and the open book; the Locker holds the rest).
export type Host = {
	sheet: (id: string) -> (ScrollingFrame, TextButton, Frame),
	focusMap: (close: TextButton, content: GuiObject?) -> (),
	root: Frame,
	state: () -> { [string]: any }?,
	refresh: () -> (),
	current: () -> string?, -- the open book's id
	open: (id: string, preview: string?) -> (), -- Books.open
	close: () -> (),
	reopen: (previewId: string?) -> (), -- the Locker again, focused on a monster
}

local SETTLE = 0.25 -- seconds a focus must rest before the heavy detail sections follow it
local MASTERY_SETTLE = 0.4

-- A horizontal wrapping row of chips.
local function chipRow(parent: Instance, order: number, name: string): Frame
	local row = Instance.new("Frame")
	row.Name = name
	row.BackgroundTransparency = 1
	row.AutomaticSize = Enum.AutomaticSize.Y
	row.Size = UDim2.fromScale(1, 0)
	row.LayoutOrder = order
	row.Parent = parent
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Wraps = true
	layout.Padding = UDim.new(0, 10)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.VerticalAlignment = Enum.VerticalAlignment.Top
	layout.Parent = row
	return row
end

function LockerBook.open(host: Host, previewId: string?)
	local body, close, holder = host.sheet("locker")
	local canvas = Kit.canvas(host.root)
	local compact = canvas.h < 760
	local state = host.state()
	local view = state and state.locker or {}
	local roster = view.roster
	local saved = view.loadout or {}
	local equipped: string? = (if typeof(roster) == "table" then roster.equipped else nil)
		or saved.Monster
	local owned = RosterView.owned(roster)
	local locks = RosterView.lockInfos(roster, true) -- the Locker lives on the Hub: the Shop is there
	local action = state and state.actions and state.actions["loadout.save"]
	local inRound = typeof(action) == "table" and action.enabled == false
	local playable = MonsterCatalog.playable()
	local alive = true
	local catalog: any = nil -- the Hub's store.catalog answer: owned items and what is equipped
	local catalogState: "loading" | "ready" | "unavailable" = "loading"
	local equipping = false

	-- The state machine is Monster Select's: the focused monster is the preview, the equipped one
	-- the "selected". Hovering never equips.
	local selection = MonsterSelectView.newSelection(owned, equipped)
	local focus: string = previewId or equipped or (playable[1] and playable[1].id) or ""
	MonsterSelectView.preview(selection, focus)

	local contentW = math.max(300, math.min(780, canvas.w - 64) - 48 - 16)

	-- Hero panel: the 3D monster on the left, its words and its action on the right ----------------
	local heroH = if compact then 300 else 340
	local hero = Instance.new("Frame")
	hero.Name = "Hero"
	hero.BackgroundTransparency = 1
	hero.Size = UDim2.new(1, -8, 0, heroH)
	hero.LayoutOrder = 1
	hero.Parent = body
	local stageW = math.clamp(math.floor(contentW * 0.42), 230, 310)
	local stage = Shapes.new({
		kind = "panel",
		material = "nightRaised",
		parent = hero,
		size = UDim2.fromOffset(stageW, heroH),
		name = "Stage",
		plate = "night",
		padding = 6,
	})
	local preview = HeroPreviewPresenter.new({
		parent = stage.content,
		zIndex = 5,
		name = "LockerMonster",
		reduced = Kit.reducedMotion(),
	})
	local pool = Instance.new("Frame")
	pool.Name = "CandlePool"
	pool.BorderSizePixel = 0
	pool.BackgroundColor3 = Theme.palette.candleDeep
	pool.AnchorPoint = Vector2.new(0.5, 0.5)
	pool.Position = UDim2.fromScale(0.5, 0.86)
	pool.Size = UDim2.fromScale(0.7, 0.07)
	pool:SetAttribute("TempArt", "heroStage")
	local poolRound = Instance.new("UICorner")
	poolRound.CornerRadius = UDim.new(1, 0)
	poolRound.Parent = pool
	local falloff = Instance.new("UIGradient")
	falloff.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, 0.7),
		NumberSequenceKeypoint.new(1, 1),
	})
	falloff.Parent = pool
	pool.Parent = stage.content
	local pips = MasterySelectPips.mount(stage.content)
	local function placePool()
		pool.Position = UDim2.fromScale(0.5, math.clamp(preview.feet() + 0.01, 0.6, 0.93))
	end
	preview.viewport:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		task.defer(placePool)
	end)

	local words = Instance.new("Frame")
	words.Name = "Words"
	words.BackgroundTransparency = 1
	words.Position = UDim2.fromOffset(stageW + 16, 0)
	words.Size = UDim2.new(1, -(stageW + 16) - 8, 1, 0)
	words.Parent = hero
	local wordsList = Pieces.list(words, 4, false)
	wordsList.VerticalAlignment = Enum.VerticalAlignment.Top
	local stateLine = Type.label({
		parent = words,
		text = "",
		role = Theme.type.kicker,
		color = Theme.text.onNightSecondary,
		box = UDim2.new(1, 0, 0, 18),
		order = 1,
		name = "State",
	})
	local nameLine = Type.label({
		parent = words,
		text = "",
		role = Theme.type.screen,
		size = 34,
		color = Theme.text.onNight,
		box = UDim2.new(1, 0, 0, 40),
		scaled = true,
		order = 2,
		name = "Monster",
	})
	local epithetLine = Type.label({
		parent = words,
		text = "",
		role = Theme.type.caption,
		size = 18,
		color = Theme.state.focus,
		box = UDim2.new(1, 0, 0, 22),
		order = 3,
		name = "Epithet",
	})
	local personalityLine = Type.label({
		parent = words,
		text = "",
		role = Theme.type.caption,
		size = 16,
		color = Theme.text.onNightSecondary,
		wrap = true,
		box = UDim2.new(1, 0, 0, 20),
		order = 4,
		name = "Personality",
	})
	local abilityLine = Type.label({
		parent = words,
		text = "",
		role = Theme.type.caption,
		size = 16,
		color = Theme.text.onNight,
		wrap = true,
		box = UDim2.new(1, 0, 0, 20),
		order = 5,
		name = "Ability",
	})
	local metaLine = Type.label({
		parent = words,
		text = "",
		role = Theme.type.caption,
		size = 16,
		color = Theme.text.onNightSecondary,
		wrap = true,
		box = UDim2.new(1, 0, 0, 20),
		order = 6,
		name = "Skin",
	})
	local actions = Instance.new("Frame")
	actions.Name = "Actions"
	actions.BackgroundTransparency = 1
	actions.Size = UDim2.new(1, 0, 0, 64)
	actions.LayoutOrder = 7
	actions.Parent = words
	local actionList = Pieces.list(actions, 10, true)
	actionList.VerticalAlignment = Enum.VerticalAlignment.Center
	local poses = Instance.new("Frame")
	poses.Name = "Poses"
	poses.BackgroundTransparency = 1
	poses.Size = UDim2.new(1, 0, 0, 48)
	poses.LayoutOrder = 8
	poses.Parent = words
	Pieces.list(poses, 10, true).VerticalAlignment = Enum.VerticalAlignment.Center

	local equip: Controls.Button
	local shopDoor: Controls.Button
	local readyPose: Controls.Button
	local resultPose: Controls.Button

	local function reopenOn(id: string)
		if host.current() == "locker" then
			host.reopen(id)
		end
	end
	equip = Controls.button({
		parent = actions,
		text = "Equip",
		style = "candle",
		size = UDim2.fromOffset(224, 56),
		glyph = "confirm",
		order = 1,
		name = "Equip",
		onClick = function()
			local def = MonsterCatalog.get(focus)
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
				Pieces.toast(host.root, "success", def.displayName .. " equipped")
				host.refresh()
				reopenOn(def.id)
			else
				Pieces.toast(host.root, "error", SliceViews.errorText(result.code))
				host.refresh()
			end
		end,
	})
	shopDoor = Controls.button({
		parent = actions,
		text = "View in Shop",
		style = "paper",
		size = UDim2.fromOffset(224, 56),
		order = 2,
		name = "ViewInShop",
		onClick = function()
			-- The Shop opens at this monster; the Locker steps aside (Books closes it).
			host.open("store", focus)
		end,
	})
	readyPose = Controls.button({
		parent = poses,
		text = "READY animation",
		style = "paper",
		small = true,
		size = UDim2.fromOffset(170, 44),
		order = 1,
		name = "ReadyPose",
		onClick = function()
			preview.play("ready")
		end,
	})
	resultPose = Controls.button({
		parent = poses,
		text = "Result pose",
		style = "paper",
		small = true,
		size = UDim2.fromOffset(170, 44),
		order = 2,
		name = "ResultPose",
		onClick = function()
			preview.play("result")
		end,
	})

	-- The roster -----------------------------------------------------------------------------------
	local geometry =
		MonsterSelectView.rosterLayout(contentW - 8, if compact then 150 else 400, #playable, {
			strip = compact,
			maxCardH = if compact then 140 else 152,
			gap = 10,
		})
	local rosterHolder = Instance.new("Frame")
	rosterHolder.Name = "Rail"
	rosterHolder.BackgroundTransparency = 1
	rosterHolder.Size = UDim2.new(1, -8, 0, geometry.height + 28)
	rosterHolder.LayoutOrder = 0 -- first: all ten monsters are on screen the moment the Locker opens
	rosterHolder.Parent = body
	local rosterBox = Instance.new("Frame")
	rosterBox.Name = "Box"
	rosterBox.BackgroundTransparency = 1
	rosterBox.Position = UDim2.fromOffset(0, 14)
	rosterBox.Size = UDim2.new(1, 0, 0, geometry.height)
	rosterBox.Parent = rosterHolder

	local function entries(): { MonsterSelectView.RailEntry }
		return MonsterSelectView.rail(selection, locks)
	end
	local strip: RosterStrip.Strip
	local setFocus: (string) -> ()
	strip = RosterStrip.mount({
		parent = rosterBox,
		name = "Roster",
		entries = entries(),
		layout = geometry,
		size = Vector2.new(contentW - 8, geometry.height),
		-- A tap or gamepad focus shows the monster in the hero; neither equips. Hover does not: the
		-- Locker's actions sit below the roster, and a mouse on its way to VIEW IN SHOP or EQUIP
		-- must not swap the monster under it (Monster Select keeps hover previews).
		onInput = function(kind: RosterStrip.Input, id: string)
			if kind == "focus" or kind == "click" then
				setFocus(id)
			end
		end,
		stamp = function(entry: MonsterSelectView.RailEntry): RosterStrip.StampSpec?
			if entry.selected then
				return { text = "Equipped", tone = "success", icon = "check" }
			end
			return nil
		end,
	})

	-- The wardrobe and the Mastery page follow the focused monster ---------------------------------
	local wardrobe = Instance.new("Frame")
	wardrobe.Name = "Wardrobe"
	wardrobe.BackgroundTransparency = 1
	wardrobe.AutomaticSize = Enum.AutomaticSize.Y
	wardrobe.Size = UDim2.new(1, -8, 0, 0)
	wardrobe.LayoutOrder = 3
	wardrobe.Parent = body
	local wardrobeList = Pieces.list(wardrobe, 8, false)
	wardrobeList.VerticalAlignment = Enum.VerticalAlignment.Top
	local masteryPage: Frame? = nil
	local renderWardrobe: () -> ()

	local function skinOf(id: string): (string?, string)
		if catalog ~= nil then
			return LockerBookView.look(catalog, id)
		end
		return nil, LockerBookView.DEFAULT_NAME
	end

	-- Catalog-driven equip (store.equip): skin, social idle, animations, result pose, emote slots.
	local function equipItem(slot: string, itemId: string?)
		if equipping then
			return
		end
		equipping = true
		local result =
			Session.request("store.equip", LockerBookView.equipRequest(focus, slot, itemId))
		if not alive then
			return
		end
		if result.ok then
			local fresh = Session.request("store.catalog", {})
			if not alive then
				return
			end
			if fresh.ok and typeof(fresh.data) == "table" then
				catalog = fresh.data
			end
			equipping = false
			renderWardrobe()
			if slot == "skin" then
				local skinItem = skinOf(focus)
				preview.show(focus, { skinItem = skinItem })
			end
		else
			equipping = false
			Pieces.toast(host.root, "error", SliceViews.errorText(result.code))
		end
	end

	local function sectionLabel(text: string, order: number)
		return Type.label({
			parent = wardrobe,
			text = text,
			role = Theme.type.kicker,
			color = Theme.text.onNightSecondary,
			box = UDim2.new(1, 0, 0, 18),
			order = order,
			name = "Kicker",
		})
	end

	function renderWardrobe()
		for _, child in wardrobe:GetChildren() do
			if not child:IsA("UIListLayout") then
				child:Destroy()
			end
		end
		local def = MonsterCatalog.get(focus)
		if not def then
			return
		end
		if not MonsterSelectView.isOwned(selection, focus) then
			-- Not yours yet: nothing to customize. The hero holds the price and the Shop door.
			Type.label({
				parent = wardrobe,
				text = "Own " .. def.displayName .. " to customize it.",
				role = Theme.type.caption,
				color = Theme.text.onNightSecondary,
				wrap = true,
				box = UDim2.new(1, 0, 0, 20),
				order = 1,
				name = "LockedNote",
			})
			return
		end
		-- The emote slots the server lets this player fill (Emote Wheel+ opens the last two).
		local hub = host.state()
		local passes = if hub and typeof(hub.passes) == "table" then hub.passes else nil
		local limits = if passes and typeof(passes.limits) == "table" then passes.limits else nil
		local wheelForSale = false
		for _, entry in
			(if passes and typeof(passes.passes) == "table" then passes.passes else {}) :: { any }
		do
			if
				typeof(entry) == "table"
				and entry.id == "emote_wheel_plus"
				and entry.forSale == true
			then
				wheelForSale = true
			end
		end
		local wardrobeView = LockerBookView.build(
			catalog,
			focus,
			if limits and typeof(limits.emoteSlots) == "number" then limits.emoteSlots else nil,
			wheelForSale
		)
		if not wardrobeView then
			Type.label({
				parent = wardrobe,
				text = if catalogState == "loading"
					then "Opening the wardrobe..."
					else "Your wardrobe is not available right now.",
				role = Theme.type.caption,
				color = Theme.text.onNightSecondary,
				box = UDim2.new(1, 0, 0, 20),
				order = 1,
				name = "WardrobeNote",
			})
			return
		end
		local order = 0
		sectionLabel("Wardrobe · " .. def.displayName, 0)
		for _, row in wardrobeView.rows do
			order += 1
			local head = Instance.new("Frame")
			head.Name = "Row_" .. row.slot
			head.BackgroundTransparency = 1
			head.AutomaticSize = Enum.AutomaticSize.Y
			head.Size = UDim2.fromScale(1, 0)
			head.LayoutOrder = order
			head.Parent = wardrobe
			local rowList = Pieces.list(head, 6, false)
			rowList.VerticalAlignment = Enum.VerticalAlignment.Top
			Type.label({
				parent = head,
				text = row.label .. " · " .. row.current .. (if row.note
					then "   (" .. row.note .. ")"
					else ""),
				role = Theme.type.caption,
				size = 16,
				color = Theme.text.onNight,
				box = UDim2.new(1, 0, 0, 20),
				order = 1,
				name = "Label",
			})
			local chips = chipRow(head, 2, "Choices")
			for index, choice in row.choices do
				local button = Controls.button({
					parent = chips,
					text = choice.name,
					style = if choice.active then "candle" else "paper",
					small = true,
					size = UDim2.fromOffset(math.clamp(#choice.name * 11 + 44, 110, 320), 44),
					order = index,
					name = "Choice_" .. (choice.id or "default"),
					onClick = function()
						if not choice.active then
							task.spawn(equipItem, row.slot, choice.id)
						end
					end,
				})
				-- Long names ("Patchwork Mastery Ready Animation") are measured once laid out, so the
				-- plate always holds its words; never wider than the row.
				local function fit()
					local words = button.label.TextBounds.X
					local room = chips.AbsoluteSize.X
					if words > 0 then
						local width = math.max(110, math.ceil(words) + 44)
						button.holder.Size =
							UDim2.fromOffset(if room > 0 then math.min(width, room) else width, 44)
					end
				end
				button.label:GetPropertyChangedSignal("TextBounds"):Connect(fit)
				fit()
				-- A skin you do not wear can be seen on the hero before you equip it.
				if row.slot == "skin" and not choice.active then
					button.button.MouseEnter:Connect(function()
						preview.show(focus, { skinItem = choice.id })
					end)
					button.button.MouseLeave:Connect(function()
						local worn = skinOf(focus)
						preview.show(focus, { skinItem = worn })
					end)
				end
			end
		end
		-- Emotes: four slots, the equipped emote or Empty; owned emotes not worn yet wait below.
		order += 1
		local emoteHead = Instance.new("Frame")
		emoteHead.Name = "Row_emotes"
		emoteHead.BackgroundTransparency = 1
		emoteHead.AutomaticSize = Enum.AutomaticSize.Y
		emoteHead.Size = UDim2.fromScale(1, 0)
		emoteHead.LayoutOrder = order
		emoteHead.Parent = wardrobe
		Pieces.list(emoteHead, 6, false).VerticalAlignment = Enum.VerticalAlignment.Top
		local emotes = wardrobeView.emotes
		Type.label({
			parent = emoteHead,
			text = "Emotes" .. (if emotes.note then "   (" .. emotes.note .. ")" else ""),
			role = Theme.type.caption,
			size = 16,
			color = Theme.text.onNight,
			box = UDim2.new(1, 0, 0, 20),
			order = 1,
			name = "Label",
		})
		local slotRow = chipRow(emoteHead, 2, "Slots")
		for index, slot in emotes.slots do
			local filled = slot.itemId ~= nil
			local chip = Controls.button({
				parent = slotRow,
				text = string.format("%d · %s", index, slot.name),
				style = if filled then "candle" else "quiet",
				small = true,
				size = UDim2.fromOffset(math.clamp(#slot.name * 11 + 70, 130, 250), 44),
				order = index,
				name = "Slot_" .. slot.slot,
				onClick = function()
					local itemId = slot.itemId
					if itemId and preview.canEmote(itemId) then
						preview.playEmote(itemId) -- see it on the hero
					elseif itemId then
						Pieces.toast(host.root, "warning", "No preview for this emote yet.")
					end
				end,
			})
			if not filled then
				chip.setEnabled(false)
			end
		end
		-- Locked slots are one calm line and a door to the Passes book, never greyed chips.
		if emotes.lockedLine then
			Controls.button({
				parent = slotRow,
				text = emotes.lockedLine,
				style = "quiet",
				small = true,
				size = UDim2.fromOffset(320, 44),
				order = 50,
				name = "EmoteWheelPlus",
				onClick = function()
					host.open("passes", nil)
				end,
			})
		end
		for index, spare in emotes.spare do
			Controls.button({
				parent = slotRow,
				text = "Wear " .. spare.name,
				style = "paper",
				small = true,
				size = UDim2.fromOffset(math.clamp(#spare.name * 11 + 90, 160, 280), 44),
				order = 10 + index,
				name = "Wear_" .. spare.id,
				onClick = function()
					task.spawn(equipItem, emotes.freeSlot or "emote1", spare.id)
				end,
			})
		end
		for index, slot in emotes.slots do
			if slot.itemId then
				Controls.button({
					parent = slotRow,
					text = "Clear " .. index,
					style = "quiet",
					small = true,
					size = UDim2.fromOffset(110, 44),
					order = 30 + index,
					name = "Clear_" .. slot.slot,
					onClick = function()
						task.spawn(equipItem, slot.slot, nil)
					end,
				})
			end
		end
	end

	-- The profile identity shelf: title, nameplate, banner, badge (independent of the monster) --------
	local identityBook = Instance.new("Frame")
	identityBook.Name = "IdentityShelf"
	identityBook.BackgroundTransparency = 1
	identityBook.AutomaticSize = Enum.AutomaticSize.Y
	identityBook.Size = UDim2.new(1, -8, 0, 0)
	identityBook.LayoutOrder = 4
	identityBook.Parent = body
	local identityList = Pieces.list(identityBook, 8, false)
	identityList.VerticalAlignment = Enum.VerticalAlignment.Top
	local renderIdentity: () -> ()

	local function equipIdentity(slot: string, itemId: string?, label: string)
		if equipping then
			return
		end
		equipping = true
		local result =
			Session.request("store.equip", LockerBookView.identityEquipRequest(slot, itemId))
		if not alive then
			return
		end
		if result.ok then
			local fresh = Session.request("store.catalog", {})
			if not alive then
				return
			end
			if fresh.ok and typeof(fresh.data) == "table" then
				catalog = fresh.data
			end
			equipping = false
			Pieces.toast(
				host.root,
				"success",
				if itemId then label .. " equipped" else label .. " removed"
			)
			renderIdentity()
		else
			equipping = false
			Pieces.toast(host.root, "error", SliceViews.errorText(result.code))
		end
	end

	function renderIdentity()
		for _, child in identityBook:GetChildren() do
			if not child:IsA("UIListLayout") then
				child:Destroy()
			end
		end
		local shelf = LockerBookView.identity(catalog)
		Type.label({
			parent = identityBook,
			text = "Profile · Title, nameplate, banner, badge",
			role = Theme.type.kicker,
			color = Theme.text.onNightSecondary,
			box = UDim2.new(1, 0, 0, 18),
			order = 0,
			name = "Kicker",
		})
		if not shelf then
			Type.label({
				parent = identityBook,
				text = if catalogState == "loading"
					then "Opening your profile shelf..."
					else "Your profile shelf is not available right now.",
				role = Theme.type.caption,
				color = Theme.text.onNightSecondary,
				box = UDim2.new(1, 0, 0, 20),
				order = 1,
				name = "ShelfNote",
			})
			return
		end
		if not shelf.any then
			Type.label({
				parent = identityBook,
				text = shelf.emptyLine or "",
				role = Theme.type.caption,
				color = Theme.text.onNightSecondary,
				wrap = true,
				box = UDim2.new(1, 0, 0, 20),
				order = 1,
				name = "ShelfEmpty",
			})
			Controls.button({
				parent = identityBook,
				text = "Open the Shop",
				style = "paper",
				small = true,
				size = UDim2.fromOffset(240, 48),
				order = 2,
				name = "ShelfShopDoor",
				onClick = function()
					host.open("store", nil)
				end,
			})
			return
		end
		local cardW = math.clamp(contentW - 8, 150, 212)
		for index, row in shelf.rows do
			local head = Instance.new("Frame")
			head.Name = "Identity_" .. row.slot
			head.BackgroundTransparency = 1
			head.AutomaticSize = Enum.AutomaticSize.Y
			head.Size = UDim2.fromScale(1, 0)
			head.LayoutOrder = index
			head.Parent = identityBook
			Pieces.list(head, 6, false).VerticalAlignment = Enum.VerticalAlignment.Top
			Type.label({
				parent = head,
				text = row.label .. " · " .. row.current .. (if row.note
					then "   (" .. row.note .. ")"
					else ""),
				role = Theme.type.caption,
				size = 16,
				color = Theme.text.onNight,
				box = UDim2.new(1, 0, 0, 20),
				order = 1,
				name = "Label",
			})
			local cards = chipRow(head, 2, "Items")
			for cardIndex, item in row.items do
				local card = Shapes.new({
					kind = "slip",
					material = "nightRaised",
					parent = cards,
					size = UDim2.fromOffset(cardW, 160),
					name = "Item_" .. item.id,
					plate = "night",
					padding = 8,
					order = cardIndex,
				})
				if item.active then
					card.setEdge(Theme.state.selected, 3)
				end
				local stack = Pieces.list(card.content, 4, false)
				stack.HorizontalAlignment = Enum.HorizontalAlignment.Center
				stack.VerticalAlignment = Enum.VerticalAlignment.Top
				local previewBox = Instance.new("Frame")
				previewBox.Name = "Preview"
				previewBox.BackgroundTransparency = 1
				previewBox.Size = UDim2.new(1, 0, 0, 62)
				previewBox.LayoutOrder = 1
				previewBox.Parent = card.content
				local center = Instance.new("UIListLayout")
				center.HorizontalAlignment = Enum.HorizontalAlignment.Center
				center.VerticalAlignment = Enum.VerticalAlignment.Center
				center.Parent = previewBox
				Identity.preview(
					previewBox,
					item.kind,
					{ id = item.id, name = item.name, style = item.style },
					"night",
					Players.LocalPlayer.DisplayName,
					nil,
					cardW - 20
				)
				Type.label({
					parent = card.content,
					text = item.name,
					role = Theme.type.caption,
					size = 15,
					color = if item.active then Theme.state.selected else Theme.text.onNight,
					align = Enum.TextXAlignment.Center,
					box = UDim2.new(1, 0, 0, 20),
					scaled = true,
					order = 2,
					name = "Name",
				})
				local choice = LockerBookView.identityAction(item)
				Controls.button({
					parent = card.content,
					text = choice.label,
					style = if item.active then "paper" else "candle",
					small = true,
					size = UDim2.new(1, 0, 0, 44),
					order = 3,
					name = "Action_" .. item.id,
					onClick = function()
						task.spawn(equipIdentity, row.slot, choice.itemId, item.name)
					end,
				})
			end
		end
		Type.label({
			parent = identityBook,
			text = shelf.shopLine,
			role = Theme.type.caption,
			size = 15,
			color = Theme.text.onNightSecondary,
			wrap = true,
			box = UDim2.new(1, 0, 0, 18),
			order = 99,
			name = "ShopLine",
		})
	end

	-- The hero ---------------------------------------------------------------------------------------
	local heroKey: string? = nil
	local function showHero()
		local def = MonsterCatalog.get(focus)
		local heroView = MonsterSelectView.hero(focus)
		if not def or not heroView then
			return
		end
		local isOwned = MonsterSelectView.isOwned(selection, focus)
		local lock = locks[focus] or RosterView.lockInfo(roster, focus, true)
		local info = LockerBookView.state(isOwned, focus == equipped, inRound, lock.line)
		stateLine.Text = string.upper(info.text)
		stateLine.TextColor3 = if info.tone == "locked"
			then Theme.state.warning
			elseif info.tone == "equipped" then Theme.state.success
			else Theme.text.onNightSecondary
		Type.set(nameLine, Theme.type.screen, heroView.name)
		epithetLine.Text = heroView.epithet
		personalityLine.Text = heroView.subtitle
		local attack = heroView.attack
		abilityLine.Text = if attack then attack.name .. " · " .. attack.short else ""
		local _, skinName = skinOf(focus)
		metaLine.Text = if isOwned
			then (if catalog ~= nil then "Skin · " .. skinName else "Owned")
			else (if lock.price then lock.line .. "  ·  " else "") .. "Not yours yet"
		-- The action: EQUIP for a monster you own; the price and VIEW IN SHOP for a locked Coin
		-- monster; a level-locked one has no action, only its line.
		equip.holder.Visible = isOwned
		equip.setText(if info.tone == "equipped" then "Equipped" else "Equip " .. def.displayName)
		equip.setEnabled(info.canEquip)
		shopDoor.holder.Visible = not isOwned and lock.shop
		local skinItem = skinOf(focus)
		local key = focus .. "|" .. (skinItem or "") .. "|" .. tostring(isOwned)
		if heroKey ~= key then
			heroKey = key
			pips.show(focus)
			preview.show(focus, {
				skinItem = skinItem,
				locked = not isOwned,
				select = true,
			})
			placePool()
		end
		readyPose.holder.Visible = isOwned and preview.canPlay("ready")
		resultPose.holder.Visible = isOwned and preview.canPlay("result")
	end

	-- Detail sections (the wardrobe, the Mastery page) settle after the focus rests.
	local settleToken = 0
	local function followFocus()
		settleToken += 1
		local mine = settleToken
		task.delay(SETTLE, function()
			if alive and mine == settleToken then
				renderWardrobe()
			end
		end)
		task.delay(MASTERY_SETTLE, function()
			if not (alive and mine == settleToken) then
				return
			end
			if masteryPage then
				masteryPage:Destroy()
				masteryPage = nil
			end
			if MonsterSelectView.isOwned(selection, focus) then
				masteryPage = MasteryPanel.mount(body, focus, host.state(), 6, host.root)
			end
		end)
	end

	function setFocus(id: string)
		if id == focus or not MonsterCatalog.isPlayable(id) then
			return
		end
		focus = id
		MonsterSelectView.preview(selection, id)
		strip.update(entries())
		showHero()
		followFocus()
	end

	showHero()
	renderWardrobe()
	renderIdentity()
	task.defer(function()
		if alive then
			strip.update(entries())
		end
	end)

	-- EMOTE HOOK: the emotes you wear on the plaza body (Screens/Hub/EmotePanel), only when you
	-- have one. A played emote closes the book so you see your monster perform.
	EmotePanel.mount(body, state, 5, host.root, host.close)
	-- MASTERY HOOK: the focused monster's Mastery page (Screens/Hub/MasteryPanel), after the
	-- wardrobe.
	if MonsterSelectView.isOwned(selection, focus) then
		masteryPage = MasteryPanel.mount(body, focus, state, 6, host.root)
	end
	-- STORE HOOK: the Curiosity Shop's door, only while the server's storePreview flag is on (OFF
	-- by default; Studio's DevStoreEnable turns it on with the Coin counter).
	if StoreView.build(state).open then
		Controls.button({
			parent = body,
			text = "The Curiosity Shop",
			style = "paper",
			small = true,
			size = UDim2.fromOffset(300, 52),
			order = 7,
			name = "CuriosityShopDoor",
			onClick = function()
				host.open("store", nil)
			end,
		})
	end
	-- OUTFITS HOOK: saved looks, the profile showcase and the Game Passes (Screens/Hub/PassesBook).
	-- Outfits and the showcase are for everyone (3 each); the passes only widen them.
	if state and typeof(state.passes) == "table" then
		Controls.button({
			parent = body,
			text = "Outfits and passes",
			style = "paper",
			small = true,
			size = UDim2.fromOffset(300, 52),
			order = 8,
			name = "OutfitsDoor",
			onClick = function()
				host.open("passes", nil)
			end,
		})
	end
	local listLayout = Pieces.list(body, 16, false)
	listLayout.VerticalAlignment = Enum.VerticalAlignment.Top

	-- Controller: the book's close seal and the roster; the roster hands over to EQUIP above it.
	host.focusMap(close, strip.container)
	strip.link(equip.button, nil)
	equip.button.NextSelectionDown = strip.hit(focus) or strip.hit(MonsterSelectView.order()[1])
	local start = strip.reveal(focus)
	if start then
		Focus.start(start)
	end

	-- The wardrobe needs the Hub's catalog (owned items, what is worn): one existing request.
	task.spawn(function()
		local result = Session.request("store.catalog", {})
		if not alive then
			return
		end
		if result.ok and typeof(result.data) == "table" then
			catalog = result.data
			catalogState = "ready"
		else
			catalogState = "unavailable"
		end
		heroKey = nil
		showHero()
		renderWardrobe()
		renderIdentity()
	end)

	holder.Destroying:Connect(function()
		alive = false
		preview.destroy()
	end)
end

return LockerBook
