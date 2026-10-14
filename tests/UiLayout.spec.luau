--!strict
-- The runtime UI's major rects (UX/UiLayout) on every validation device at every UI size: no
-- overlaps, nothing outside the safe area, touch targets at their minimum, nothing on the Roblox
-- thumbstick zone or Jump button. These are the rects the client screens place their frames from.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)
local UiLayout = require(ReplicatedStorage.Shared.UX.UiLayout)

local SCALES = { 0.8, 1, 1.2, 1.4 }

local function each(check: (UiLayout.Canvas, string) -> ())
	for _, device in UiLayout.DEVICES do
		for _, scale in SCALES do
			check(UiLayout.canvasFor(device, scale), string.format("%s @%.1f", device.name, scale))
		end
	end
end

local function clean(problems: { string }, label: string)
	if #problems > 0 then
		error(label .. ": " .. table.concat(problems, "; "), 2)
	end
end

return {
	["UI scale is respected: the setting multiplies the viewport fit, clamped to 0.8–1.4"] = function()
		Expect.equal(UiLayout.scale(1080, 1), 1)
		Expect.equal(UiLayout.scale(1080, 1.4), 1.4)
		Expect.equal(UiLayout.scale(1080, 2), 1.4)
		Expect.equal(UiLayout.scale(1080, 0.5), 0.8)
		Expect.equal(UiLayout.scale(390, 1), 0.6) -- phones never shrink below the readable floor
		local small = UiLayout.canvasFor(UiLayout.DEVICES[1], 0.8)
		local large = UiLayout.canvasFor(UiLayout.DEVICES[1], 1.4)
		Expect.truthy(large.h < small.h, "a larger UI size leaves a smaller canvas")
		Expect.truthy(math.abs(large.h * large.s - small.h * small.s) < 0.01, "same safe area")
	end,

	["Hub: corner, Settings seal, Gate Ticket and tabs fit every device and UI size"] = function()
		each(function(canvas, label)
			local hub = UiLayout.hub(canvas)
			clean(UiLayout.problems(canvas, UiLayout.hubItems(hub, canvas)), label)
			Expect.equal(#hub.tabs, 4, label)
		end)
	end,

	["Keep HUD: strip, objective and actions fit; touch gets right-thumb buttons, no key row"] = function()
		each(function(canvas, label)
			local hud = UiLayout.hud(canvas)
			clean(UiLayout.problems(canvas, UiLayout.hudItems(hud)), label)
			if canvas.touch then
				Expect.equal(hud.actionRow, nil, label)
				local touch = hud.touch :: { [string]: UiLayout.Rect }
				for _, id in { "GrabThrow", "MonsterAttack", "Dash" } do
					Expect.truthy(touch[id], label .. " " .. id)
				end
				-- The phone's buttons stay on the right half: the left thumb never leaves the stick.
				for id, r in touch do
					Expect.truthy(r.x > canvas.w / 2, label .. " " .. id .. " on the right")
				end
				-- Grab is the biggest target.
				Expect.truthy(touch.GrabThrow.w > touch.MonsterAttack.w, label)
				Expect.truthy(touch.MonsterAttack.w > touch.Dash.w, label)
			else
				Expect.equal(hud.touch, nil, label)
				Expect.equal(#(hud.actionRow :: { UiLayout.Rect }), 3, label)
			end
		end)
	end,

	["touch buttons keep 14 pt between each other and Jump"] = function()
		each(function(canvas, label)
			if not canvas.touch then
				return
			end
			for _, size in { 0.85, 1, 1.2 } do
				local sized = UiLayout.hud(canvas, size)
				clean(
					UiLayout.problems(canvas, UiLayout.hudItems(sized)),
					label .. " buttons " .. size
				)
			end
			local hud = UiLayout.hud(canvas)
			local list = {}
			for _, r in hud.touch :: { [string]: UiLayout.Rect } do
				table.insert(list, r)
			end
			table.insert(list, UiLayout.reserved(canvas).jump)
			local gap = (UiLayout.TOUCH_GAP - 0.01) / canvas.s
			for i, a in list do
				for j = i + 1, #list do
					local b = list[j]
					local grown =
						{ x = a.x - gap, y = a.y - gap, w = a.w + 2 * gap, h = a.h + 2 * gap }
					Expect.falsy(UiLayout.overlaps(grown, b), label .. ": touch buttons too close")
				end
			end
		end)
	end,

	["Monster select: hero, one attack card, rail and READY fit; the rail pages beyond its room"] = function()
		for _, count in { 4, 8, 12, 20 } do
			each(function(canvas, label)
				local select = UiLayout.monsterSelect(canvas, count)
				-- A blocking menu: the Roblox touch controls are hidden while it is open.
				clean(UiLayout.problems(canvas, UiLayout.selectItems(select), true), label)
				Expect.truthy(select.perPage >= 1 and select.perPage <= math.min(count, 8), label)
				Expect.truthy(select.attack.h >= 56, label .. ": attack card too short to read")
				-- The four launch monsters fit one page on every device at the default UI size.
				if count == 4 and canvas.s <= UiLayout.scale(canvas.deviceH, 1) + 1e-6 then
					Expect.equal(select.perPage, 4, label .. ": launch roster on one page")
				end
			end)
		end
	end,
}
