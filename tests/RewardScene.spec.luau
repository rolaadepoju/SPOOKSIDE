--!strict
-- The results prize scene (UX/RewardSceneView): the authored order, each prize's motion, the
-- beats' timing (each step ≤ 0.8 s, the whole scene ≤ 4 s, Reduced Motion all at once) and the
-- prize board's rectangle around the row on desktop and phone layouts.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)

local RewardSceneView = require(ReplicatedStorage.Shared.UX.RewardSceneView)

local function stepsOf(plan: RewardSceneView.Plan): { string }
	local out = {}
	for _, beat in plan.beats do
		table.insert(out, beat.step .. (if beat.kind then ":" .. beat.kind else ""))
	end
	return out
end

return {
	["prizes take the authored order: XP, Coins, Mastery, then the rest in their own order"] = function()
		local tiles = {
			{ kind = "mastery", amount = 3 },
			{ kind = "badge", amount = 1 },
			{ kind = "coins", amount = 40 },
			{ kind = "trinket", amount = 1 },
			{ kind = "xp", amount = 120 },
		}
		local ordered = RewardSceneView.order(tiles)
		local kinds = {}
		for _, tile in ordered do
			table.insert(kinds, tile.kind)
		end
		Expect.deepEqual(kinds, { "xp", "coins", "mastery", "badge", "trinket" })
		Expect.equal(#tiles, 5, "the view's own list is untouched")
		Expect.equal(tiles[1].kind, "mastery")
	end,

	["each kind has its own motion"] = function()
		Expect.equal(RewardSceneView.motionFor("xp"), "land")
		Expect.equal(RewardSceneView.motionFor("coins"), "stamp")
		Expect.equal(RewardSceneView.motionFor("mastery"), "appear")
		Expect.equal(RewardSceneView.motionFor("somethingNew"), "land")
	end,

	["the scene: board, XP, Level, Coins, Mastery, then the choice, in time order"] = function()
		local plan = RewardSceneView.sequence({ "xp", "coins", "mastery" }, false, true)
		Expect.deepEqual(stepsOf(plan), {
			"board",
			"prize:xp",
			"level",
			"prize:coins",
			"prize:mastery",
			"choice",
		})
		local last = -1
		for _, beat in plan.beats do
			Expect.truthy(beat.at >= last, beat.step .. " starts after the one before it")
			Expect.truthy(beat.seconds <= 0.8, beat.step .. " is a short step")
			last = beat.at
		end
		Expect.truthy(plan.beats[2].at > 0, "the XP tag drops once the board is settling")
		Expect.equal(plan.beats[#plan.beats].at, plan.total)
		-- The choice comes once the last prize has landed and counted.
		local mastery = plan.beats[5]
		Expect.truthy(
			plan.total >= mastery.at + RewardSceneView.PRIZE_SECONDS + RewardSceneView.COUNT_SECONDS
		)
	end,

	["however many prizes land, the whole scene stays within 4 seconds"] = function()
		for count = 0, 9 do
			local kinds = {}
			for index = 1, count do
				table.insert(kinds, if index == 1 then "xp" else "coins")
			end
			local plan = RewardSceneView.sequence(kinds, false, count > 0)
			Expect.truthy(plan.total <= RewardSceneView.MAX_TOTAL, count .. " prizes")
			Expect.truthy(plan.total > 0, count .. " prizes still play")
		end
	end,

	["Reduced Motion: every beat at once, nothing held back"] = function()
		local plan = RewardSceneView.sequence({ "xp", "coins", "mastery" }, true, true)
		Expect.equal(plan.total, 0)
		for _, beat in plan.beats do
			Expect.equal(beat.at, 0, beat.step)
			Expect.equal(beat.seconds, 0, beat.step)
		end
		Expect.equal(#stepsOf(plan), 6, "the same beats, only instant")
	end,

	["the board wraps the row it carries, desktop and phone"] = function()
		local pad = RewardSceneView.BOARD_PAD
		-- Desktop: three prizes centred in a 1004 px row at full scale.
		local desk = RewardSceneView.board(0, 124, 1004, 280, 3, 1, true)
		local used = 3 * RewardSceneView.SLOT_W + 2 * RewardSceneView.SLOT_GAP
		Expect.equal(desk.w, used + pad.left + pad.right)
		Expect.equal(desk.x, math.floor((1004 - used) / 2 - pad.left))
		Expect.equal(desk.y, 124 - pad.top, "the candles stand above the row")
		Expect.equal(desk.h, 280 + pad.top + pad.bottom)
		-- Phone (side by side with the band): the row at its natural width, scaled to 0.5.
		local phone = RewardSceneView.board(0, 124, 708, 280, 2, 0.5, true)
		local half = (2 * RewardSceneView.SLOT_W + RewardSceneView.SLOT_GAP) * 0.5
		Expect.truthy(phone.w <= 708 * 0.5 + (pad.left + pad.right) * 0.5 + 1, "inside its column")
		Expect.equal(phone.w, math.ceil(half + (pad.left + pad.right) * 0.5))
		Expect.truthy(phone.x >= -pad.left, "never far off the sheet's left edge")
		-- One prize: a small board, still centred on it.
		local one = RewardSceneView.board(0, 124, 1004, 280, 1, 1, true)
		Expect.equal(one.x + one.w / 2, 1004 / 2)
	end,
}
