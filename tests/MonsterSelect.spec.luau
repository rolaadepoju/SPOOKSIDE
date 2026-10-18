--!strict
-- Monster Select's selection semantics (UX/MonsterSelectView): HOVER IS NOT SELECTION, FOCUS IS
-- NOT SELECTION. Hover and controller focus only preview; a click, A or a tap selects; previewing
-- another monster afterwards never changes the selection; READY commits the selected monster;
-- unowned monsters can be previewed, never selected (and the server refuses them too).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)

local Shared = ReplicatedStorage.Shared
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)
local MonsterSelectView = require(Shared.UX.MonsterSelectView)
local RosterView = require(Shared.UX.RosterView)
local UiLayout = require(Shared.UX.UiLayout)

local ALL = { werewolf = true, witch = true, ghost = true, skeleton = true }
local TEN = {
	"werewolf",
	"witch",
	"ghost",
	"skeleton",
	"vampire",
	"mummy",
	"patchwork",
	"slime",
	"scarecrow",
	"gargoyle",
}
local COIN_MONSTERS = { "vampire", "mummy", "patchwork", "scarecrow", "gargoyle", "slime" }

local function ownedSet(ids: { string }): { [string]: boolean }
	local set = {}
	for _, id in ids do
		set[id] = true
	end
	return set
end

-- The input layer the client wires (Screens/Match/MonsterSelect): each input is one call.
local function hover(selection: MonsterSelectView.Selection, id: string)
	MonsterSelectView.preview(selection, id) -- MouseEnter
end
local function leave(selection: MonsterSelectView.Selection, id: string)
	MonsterSelectView.endPreview(selection, id) -- MouseLeave
end
local function focus(selection: MonsterSelectView.Selection, id: string)
	MonsterSelectView.preview(selection, id) -- SelectionGained
end
local function click(selection: MonsterSelectView.Selection, id: string): boolean
	return (MonsterSelectView.select(selection, id)) -- Activated: click, A, tap
end

return {
	["the rapid check: hover Werewolf, Witch, Ghost, CLICK Skeleton, hover Witch, READY → Skeleton"] = function()
		local selection = MonsterSelectView.newSelection(ALL, "werewolf")
		hover(selection, "werewolf")
		leave(selection, "werewolf")
		hover(selection, "witch")
		leave(selection, "witch")
		hover(selection, "ghost")
		leave(selection, "ghost")
		Expect.truthy(click(selection, "skeleton"))
		hover(selection, "witch")
		Expect.equal(MonsterSelectView.shown(selection), "witch", "the hero previews Witch")
		Expect.equal(selection.selected, "skeleton", "the selection stays Skeleton")
		Expect.equal(MonsterSelectView.ready(selection), "skeleton", "READY commits Skeleton")
		MonsterSelectView.confirm(selection, "skeleton")
		Expect.equal(selection.committed, "skeleton")
	end,

	["hover does not commit (mouse): only the hero changes"] = function()
		local selection = MonsterSelectView.newSelection(ALL, "ghost")
		for _, id in { "werewolf", "witch", "skeleton" } do
			hover(selection, id)
			Expect.equal(MonsterSelectView.shown(selection), id)
			Expect.equal(selection.selected, "ghost", "hover " .. id)
			Expect.equal(selection.committed, nil)
		end
		leave(selection, "skeleton")
		Expect.equal(
			MonsterSelectView.shown(selection),
			"ghost",
			"the hero returns to the selection"
		)
		Expect.equal(MonsterSelectView.ready(selection), "ghost")
		local tag = MonsterSelectView.heroTag(selection) :: MonsterSelectView.HeroTag
		Expect.equal(tag.tone, "selected")
		hover(selection, "witch")
		Expect.equal((MonsterSelectView.heroTag(selection) :: any).tone, "preview")
	end,

	["focus does not commit (controller): moving focus keeps the selection; A selects"] = function()
		local selection = MonsterSelectView.newSelection(ALL, "werewolf")
		focus(selection, "witch")
		Expect.equal(selection.selected, "werewolf", "focus previews only")
		Expect.truthy(click(selection, "witch"), "A selects the focused card")
		for _, id in { "ghost", "skeleton", "werewolf" } do
			focus(selection, id) -- focus moves on along the rail (LB / RB browse the same way)
			Expect.equal(selection.selected, "witch", "focus on " .. id)
		end
		MonsterSelectView.endPreview(selection, "werewolf") -- focus moved to READY
		Expect.equal(MonsterSelectView.shown(selection), "witch")
		Expect.equal(MonsterSelectView.ready(selection), "witch")
		-- LB / RB step along the rail: the preview, never the selection.
		Expect.equal(MonsterSelectView.step("werewolf", 1), "witch")
	end,

	["touch: a tap selects (there is no hover); READY commits it"] = function()
		local selection = MonsterSelectView.newSelection(ALL, "werewolf")
		Expect.truthy(click(selection, "ghost"))
		Expect.equal(selection.selected, "ghost")
		Expect.equal(MonsterSelectView.shown(selection), "ghost")
		Expect.equal(MonsterSelectView.readyCaption(selection), "Ghost selected")
		Expect.equal(MonsterSelectView.ready(selection), "ghost")
	end,

	["READY commits the selected one and then the selection is fixed"] = function()
		local selection = MonsterSelectView.newSelection(ALL, "witch")
		click(selection, "skeleton")
		MonsterSelectView.confirm(selection, MonsterSelectView.ready(selection))
		Expect.truthy(selection.readied)
		Expect.equal(selection.committed, "skeleton")
		local changed, why = MonsterSelectView.select(selection, "ghost")
		Expect.falsy(changed)
		Expect.equal(why, "readied")
		Expect.equal(MonsterSelectView.ready(selection), "skeleton", "a second READY is the same")
		hover(selection, "ghost")
		Expect.equal(selection.committed, "skeleton", "browsing after READY changes nothing")
		local committed = 0
		for _, entry in MonsterSelectView.rail(selection) do
			committed += if entry.committed then 1 else 0
		end
		Expect.equal(committed, 1)
		Expect.equal(MonsterSelectView.readyCaption(selection), "Waiting for the others")
	end,

	["unowned monsters are previewable but never selectable"] = function()
		local selection = MonsterSelectView.newSelection({ ghost = true, witch = true }, "skeleton")
		Expect.equal(selection.selected, "witch", "an unowned current monster is never selected")
		hover(selection, "skeleton")
		local tag = MonsterSelectView.heroTag(selection, "Unlocks at Level 3")
		Expect.deepEqual(tag, { text = "Unlocks at Level 3", tone = "locked" })
		local changed, why = MonsterSelectView.select(selection, "skeleton")
		Expect.falsy(changed)
		Expect.equal(why, "locked")
		Expect.equal(selection.selected, "witch")
		Expect.equal(
			MonsterSelectView.ready(selection),
			"witch",
			"READY never commits a locked one"
		)
		local view = {
			level = 1,
			monsters = {
				{ id = "werewolf", owned = false, launch = true, unlockLevel = 2 },
				{ id = "skeleton", owned = false, launch = true, unlockLevel = 3 },
			},
		}
		local locks = RosterView.lockInfos(view, true)
		for _, entry in MonsterSelectView.rail(selection, locks) do
			local owned = entry.id == "ghost" or entry.id == "witch"
			Expect.equal(entry.owned, owned, entry.id)
			if owned then
				Expect.equal(entry.lockLine, nil, entry.id)
			elseif table.find(COIN_MONSTERS, entry.id) then
				Expect.equal(entry.lockLine, "600 Coins", entry.id)
			elseif entry.id == "werewolf" then
				Expect.equal(entry.lockLine, "Unlocks at Level 2")
			else
				Expect.equal(entry.lockLine, "Unlocks at Level 3")
			end
		end
		Expect.equal(MonsterSelectView.select(selection, "coming_soon_5"), false)
		-- A monster unlocking while the select is open becomes selectable at once.
		MonsterSelectView.setOwned(selection, { ghost = true, witch = true, skeleton = true })
		Expect.truthy(click(selection, "skeleton"))
		-- A roster that no longer has the selection falls back to an owned monster.
		MonsterSelectView.setOwned(selection, { ghost = true })
		Expect.equal(selection.selected, "ghost")
	end,

	["the roster never pages: all ten launch monsters in one list, in catalog order"] = function()
		local selection = MonsterSelectView.newSelection(nil, "werewolf")
		local entries = MonsterSelectView.rail(selection)
		Expect.equal(#entries, 10)
		for index, entry in entries do
			Expect.equal(entry.index, index)
			Expect.equal((entry :: any).page, nil, "no page field")
		end
		Expect.deepEqual(MonsterSelectView.order(), TEN)
		Expect.equal((MonsterSelectView :: any).pages, nil, "paging is gone")
		Expect.equal((MonsterSelectView :: any).PER_PAGE, nil)
		Expect.equal(#MonsterCatalog.playable(), 10)
	end,

	["every monster has a personality line and a short ability line"] = function()
		for _, id in TEN do
			local hero = MonsterSelectView.hero(id) :: MonsterSelectView.Hero
			Expect.truthy(hero ~= nil, id)
			Expect.truthy(#hero.subtitle > 8, id .. " subtitle")
			local attack = hero.attack :: MonsterSelectView.AttackCard
			Expect.truthy(attack ~= nil and #attack.short > 8, id .. " ability line")
			Expect.truthy(#attack.short <= 64, id .. " ability line stays one line")
			Expect.truthy(#attack.name > 0)
		end
	end,

	["controller focus covers all ten continuously: no dead ends, wrapping row to row"] = function()
		-- A 5 + 5 grid: right walks 1..10 and wraps, left walks back, down/up move a row.
		local at: string? = TEN[1]
		local seen = {}
		for _ = 1, 10 do
			table.insert(seen, at :: string)
			at = MonsterSelectView.neighbor(at, "right", 5)
		end
		Expect.deepEqual(seen, TEN, "right visits all ten in order")
		Expect.equal(at, TEN[1], "the tenth wraps to the first")
		Expect.equal(MonsterSelectView.neighbor(TEN[1], "left", 5), TEN[10], "left wraps")
		Expect.equal(MonsterSelectView.neighbor(TEN[5], "right", 5), TEN[6], "row one to row two")
		Expect.equal(MonsterSelectView.neighbor(TEN[6], "left", 5), TEN[5], "row two to row one")
		for column = 1, 5 do
			Expect.equal(MonsterSelectView.neighbor(TEN[column], "down", 5), TEN[column + 5])
			Expect.equal(MonsterSelectView.neighbor(TEN[column + 5], "up", 5), TEN[column])
			Expect.equal(MonsterSelectView.neighbor(TEN[column], "up", 5), nil, "top edge")
			Expect.equal(MonsterSelectView.neighbor(TEN[column + 5], "down", 5), nil, "bottom edge")
		end
		-- A single strip: up and down hand focus to the screen's neighbours; sideways never ends.
		Expect.equal(MonsterSelectView.neighbor(TEN[3], "down", 10), nil)
		Expect.equal(MonsterSelectView.neighbor(TEN[10], "right", 10), TEN[1])
		-- A short last row is reachable from any card above it.
		Expect.equal(MonsterSelectView.neighbor(TEN[4], "down", 4), TEN[8])
		Expect.equal(MonsterSelectView.neighbor(TEN[8], "down", 4), TEN[10], "short last row")
		Expect.equal(MonsterSelectView.neighbor(TEN[9], "down", 4), nil, "bottom edge")
		-- Every card is reachable from every other by pressing right.
		for _, from in TEN do
			local reached = 0
			local cursor: string? = from
			local visited: { [string]: boolean } = {}
			for _ = 1, 10 do
				cursor = MonsterSelectView.neighbor(cursor, "right", 5)
				if cursor and not visited[cursor] then
					visited[cursor] = true
					reached += 1
				end
			end
			Expect.equal(reached, 10, "from " .. from)
		end
	end,

	["a locked Coin monster carries its 600 Coin price and the Shop action on the Hub"] = function()
		local selection = MonsterSelectView.newSelection(ownedSet({ "werewolf", "witch" }), "witch")
		local view = { level = 5, monsters = {} }
		local hubLocks = RosterView.lockInfos(view, true)
		local matchLocks = RosterView.lockInfos(view, false)
		for _, entry in MonsterSelectView.rail(selection, hubLocks) do
			if table.find(COIN_MONSTERS, entry.id) then
				local lock = entry.lock :: RosterView.LockInfo
				Expect.equal(lock.price, 600, entry.id)
				Expect.equal(lock.priceText, "600 Coins")
				Expect.equal(entry.lockLine, "600 Coins")
				Expect.truthy(lock.shop, entry.id .. " offers the Shop on the Hub")
				Expect.equal(lock.shopText, "Unlock in Shop")
				Expect.equal(lock.hint, nil)
			end
		end
		for _, entry in MonsterSelectView.rail(selection, matchLocks) do
			if table.find(COIN_MONSTERS, entry.id) then
				local lock = entry.lock :: RosterView.LockInfo
				Expect.equal(lock.price, 600, entry.id)
				Expect.falsy(lock.shop, entry.id .. " is not a storefront in a Match")
				Expect.equal(lock.hint, "Unlock in the Shop at the Hub")
			end
		end
		-- The hero's detail row says the same.
		local detail = MonsterSelectView.detail(selection, "vampire", hubLocks.vampire, nil)
		Expect.equal(detail.kind, "locked")
		Expect.equal(detail.priceText, "600 Coins")
		Expect.truthy(detail.shop)
		local away = MonsterSelectView.detail(selection, "vampire", matchLocks.vampire, nil)
		Expect.falsy(away.shop)
		Expect.equal(away.hint, "Unlock in the Shop at the Hub")
		-- A level-locked launch monster has no price and no Shop action.
		local earned = MonsterSelectView.detail(selection, "ghost", hubLocks.ghost, nil)
		Expect.equal(earned.priceText, nil)
		Expect.falsy(earned.shop)
		-- An owned monster shows its skin and ownership instead.
		local mine = MonsterSelectView.detail(selection, "witch", nil, "Cinder Hat")
		Expect.equal(mine.kind, "owned")
		Expect.equal(mine.skinLine, "Skin · Cinder Hat")
		Expect.equal(mine.ownedLine, "Owned")
	end,

	["preview, select and ready are three separate steps; only select and ready ask the server"] = function()
		local selection = MonsterSelectView.newSelection(ownedSet(TEN), "werewolf")
		-- Hover and focus: the hero only. No intent, nothing selected, nothing committed.
		for _, input in { "hover", "focus" } do
			local effect = MonsterSelectView.dispatch(selection, input :: any, "slime")
			Expect.equal(effect.intent, nil, input)
			Expect.equal(selection.selected, "werewolf", input)
			Expect.equal(MonsterSelectView.shown(selection), "slime", input)
			Expect.equal(selection.committed, nil)
			Expect.falsy(selection.readied)
		end
		Expect.equal(MonsterSelectView.dispatch(selection, "blur", "slime").intent, nil)
		Expect.equal(MonsterSelectView.shown(selection), "werewolf", "blur returns to the pick")
		-- Click: the pick intent for that monster. Nothing is committed.
		local picked = MonsterSelectView.dispatch(selection, "click", "slime")
		Expect.equal(picked.intent, "pick")
		Expect.equal(picked.monster, "slime")
		Expect.equal(selection.selected, "slime")
		Expect.falsy(selection.readied, "selecting never readies")
		Expect.equal(selection.committed, nil)
		-- Clicking the same card again asks for nothing.
		Expect.equal(MonsterSelectView.dispatch(selection, "click", "slime").intent, nil)
		-- Hovering elsewhere afterwards still sends nothing, and READY commits the pick.
		MonsterSelectView.dispatch(selection, "hover", "witch")
		local ready = MonsterSelectView.dispatch(selection, "ready")
		Expect.equal(ready.intent, "ready")
		Expect.equal(ready.monster, "slime", "READY commits the selection, not the preview")
		MonsterSelectView.confirm(selection, ready.monster)
		Expect.truthy(selection.readied)
		Expect.equal(MonsterSelectView.dispatch(selection, "click", "witch").refusal, "readied")
		Expect.equal(selection.committed, "slime")
	end,

	["a click on a locked monster previews it and asks for nothing"] = function()
		local selection = MonsterSelectView.newSelection(ownedSet({ "witch" }), "witch")
		local effect = MonsterSelectView.dispatch(selection, "click", "vampire")
		Expect.equal(effect.intent, nil)
		Expect.equal(effect.refusal, "locked")
		Expect.equal(selection.selected, "witch")
		Expect.equal(MonsterSelectView.shown(selection), "vampire", "a tap shows its price")
		Expect.equal(MonsterSelectView.dispatch(selection, "ready").monster, "witch")
	end,

	["hero clips: select and ready only when the profile has them; the result pose prefers victory"] = function()
		local full = { idle = "a", select = "b", ready = "c", topKeepers = "d" }
		Expect.equal(MonsterSelectView.clipFor(full, "idle"), "a")
		Expect.equal(MonsterSelectView.clipFor(full, "select"), "b")
		Expect.equal(MonsterSelectView.clipFor(full, "ready"), "c")
		Expect.equal(MonsterSelectView.clipFor(full, "result"), "d")
		Expect.equal(MonsterSelectView.clipFor({ victory = "v", topKeepers = "d" }, "result"), "v")
		local plain = { idle = "a" } -- Werewolf, Witch, Ghost, Skeleton today
		Expect.equal(MonsterSelectView.clipFor(plain, "select"), nil)
		Expect.equal(MonsterSelectView.clipFor(plain, "ready"), nil)
		Expect.equal(MonsterSelectView.clipFor({ select = "" }, "select"), nil, "no empty ids")
		Expect.equal(MonsterSelectView.clipFor(nil, "idle"), nil)
	end,

	["the roster layout gives every monster a rect: 5 + 5 grid, or one scrolling strip"] = function()
		local grid = MonsterSelectView.rosterLayout(900, 360, 10)
		Expect.equal(grid.mode, "grid")
		Expect.equal(grid.columns, 5)
		Expect.equal(grid.rows, 2)
		Expect.equal(#grid.rects, 10)
		Expect.falsy(grid.scroll)
		for index, r in grid.rects do
			Expect.truthy(r.x >= 0 and r.y >= 0, "card " .. index)
			Expect.truthy(r.x + r.w <= grid.width + 0.01, "card " .. index .. " inside the width")
			Expect.truthy(r.y + r.h <= grid.height + 0.01, "card " .. index .. " inside the height")
			for other = index + 1, 10 do
				local o = grid.rects[other]
				Expect.falsy(UiLayout.overlaps(r, o), index .. " overlaps " .. other)
			end
		end
		Expect.truthy(grid.width <= 900 and grid.height <= 360)
		-- A short canvas: one continuous strip that scrolls (no pages).
		local strip = MonsterSelectView.rosterLayout(500, 150, 10, { strip = true })
		Expect.equal(strip.mode, "strip")
		Expect.equal(strip.rows, 1)
		Expect.equal(#strip.rects, 10)
		Expect.truthy(strip.scroll, "ten cards do not fit 500 wide: the strip scrolls")
		Expect.truthy(strip.width > 500)
		for index = 2, 10 do
			Expect.truthy(strip.rects[index].x > strip.rects[index - 1].x, "left to right")
		end
		-- Too narrow for readable grid cards: it becomes the strip, still all ten.
		local narrow = MonsterSelectView.rosterLayout(300, 360, 10)
		Expect.equal(narrow.mode, "strip")
		Expect.equal(#narrow.rects, 10)
		-- The roster never loses a card, whatever the count.
		for count = 1, 20 do
			Expect.equal(#MonsterSelectView.rosterLayout(700, 300, count).rects, count)
		end
	end,

	["the screen layout fits every validation device: ten cards, no overlaps, targets big enough"] = function()
		for _, device in UiLayout.DEVICES do
			for _, scale in { 0.8, 1, 1.2, 1.4 } do
				local canvas = UiLayout.canvasFor(device, scale)
				local label = string.format("%s @%.1f", device.name, scale)
				local layout = MonsterSelectView.layout(canvas, 10)
				Expect.equal(#layout.roster.rects, 10, label)
				local items = MonsterSelectView.layoutItems(layout, 10)
				local problems = UiLayout.problems(canvas, items, true)
				if #problems > 0 then
					error(label .. ": " .. table.concat(problems, "; "))
				end
			end
		end
	end,

	["the selection starts on the player's current monster when they own it"] = function()
		Expect.equal(MonsterSelectView.newSelection(ALL, "skeleton").selected, "skeleton")
		Expect.equal(MonsterSelectView.newSelection({ ghost = true }, nil).selected, "ghost")
		Expect.equal(MonsterSelectView.newSelection({}, "ghost").selected, nil, "owns nothing yet")
		-- The roster has not arrived yet: nothing is locked on a guess (the server validates).
		Expect.equal(MonsterSelectView.newSelection(nil, "witch").selected, "witch")
	end,
}
