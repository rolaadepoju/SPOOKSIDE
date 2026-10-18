--!strict
-- Monster Select's selection semantics (UX/MonsterSelectView): HOVER IS NOT SELECTION, FOCUS IS
-- NOT SELECTION. Hover and controller focus only preview; a click, A or a tap selects; previewing
-- another monster afterwards never changes the selection; READY commits the selected monster;
-- unowned monsters can be previewed, never selected (and the server refuses them too).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)

local Shared = ReplicatedStorage.Shared
local MonsterSelectView = require(Shared.UX.MonsterSelectView)

local ALL = { werewolf = true, witch = true, ghost = true, skeleton = true }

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
		local lines = { werewolf = "Unlocks at Level 2", skeleton = "Unlocks at Level 3" }
		for _, entry in MonsterSelectView.rail(selection, nil, lines) do
			local owned = entry.id == "ghost" or entry.id == "witch"
			Expect.equal(entry.owned, owned, entry.id)
			-- A locked monster without a roster line (a Coin monster) reads plain "Locked".
			local expected = if owned then nil else lines[entry.id] or "Locked"
			Expect.equal(entry.lockLine, expected, entry.id)
		end
		Expect.equal(MonsterSelectView.select(selection, "coming_soon_5"), false)
		-- A monster unlocking while the select is open becomes selectable at once.
		MonsterSelectView.setOwned(selection, { ghost = true, witch = true, skeleton = true })
		Expect.truthy(click(selection, "skeleton"))
		-- A roster that no longer has the selection falls back to an owned monster.
		MonsterSelectView.setOwned(selection, { ghost = true })
		Expect.equal(selection.selected, "ghost")
	end,

	["the selection starts on the player's current monster when they own it"] = function()
		Expect.equal(MonsterSelectView.newSelection(ALL, "skeleton").selected, "skeleton")
		Expect.equal(MonsterSelectView.newSelection({ ghost = true }, nil).selected, "ghost")
		Expect.equal(MonsterSelectView.newSelection({}, "ghost").selected, nil, "owns nothing yet")
		-- The roster has not arrived yet: nothing is locked on a guess (the server validates).
		Expect.equal(MonsterSelectView.newSelection(nil, "witch").selected, "witch")
	end,
}
