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

	["Jump sits in the safe area the TouchGui shares with the screens (Studio-measured)"] = function()
		local phone: UiLayout.Device? = nil
		for _, device in UiLayout.DEVICES do
			if device.name == "phone studio iPhone 17 Pro" then
				phone = device
			end
		end
		assert(phone, "the measured Studio phone is a validation device")
		local canvas = UiLayout.canvasFor(phone, 1)
		local jump = UiLayout.reserved(canvas).jump
		-- Measured in Studio: 654, 233, 70 × 70 in safe-area points (not 291 from the viewport).
		Expect.truthy(math.abs(jump.x * canvas.s - 654) < 0.5, "jump x")
		Expect.truthy(math.abs(jump.y * canvas.s - 233) < 0.5, "jump y")
		Expect.truthy(math.abs(jump.w * canvas.s - 70) < 0.5, "jump size")
		local hub = UiLayout.hub(canvas)
		Expect.falsy(UiLayout.overlaps(hub.ticket, jump), "the Gate Ticket never covers Jump")
		-- The runtime canvas (UI/Kit.canvas) reads the ScreenGui, whose AbsolutePosition is 0, 0
		-- inside CoreUISafeInsets; Jump must still land at safe y 233, not the viewport's 291.
		local live: UiLayout.Canvas = {
			w = 749 / canvas.s,
			h = 323 / canvas.s,
			s = canvas.s,
			touch = true,
			tv = false,
			originX = 0,
			originY = 0,
			deviceW = 749,
			deviceH = 381,
		}
		local liveJump = UiLayout.reserved(live).jump
		Expect.truthy(math.abs(liveJump.y * live.s - 233) < 0.5, "jump y on the runtime canvas")
		Expect.falsy(UiLayout.overlaps(UiLayout.hub(live).ticket, liveJump), "runtime ticket clear")
	end,

	["Hub: corner, Settings seal, Gate Ticket and tabs fit every device and UI size"] = function()
		each(function(canvas, label)
			local hub = UiLayout.hub(canvas)
			clean(UiLayout.problems(canvas, UiLayout.hubItems(hub, canvas)), label)
			Expect.equal(#hub.tabs, 4, label)
		end)
	end,

	["Hub: the Rewards seal sits beside Settings (or under it on a tight phone), clear of everything"] = function()
		each(function(canvas, label)
			local hub = UiLayout.hub(canvas)
			local beside = hub.rewards.y == hub.seal.y
				and hub.rewards.x >= hub.seal.x + hub.seal.w + 12
			-- On a phone whose lifted ticket would meet it, it stands under Settings' caption, and on
			-- the smallest at a large UI size under your corner.
			local underSettings = hub.rewards.x == hub.seal.x
				and hub.rewards.y >= hub.seal.y + hub.seal.h + 20
			local underCorner = hub.rewards.y >= hub.corner.y + hub.corner.h
			Expect.truthy(beside or underSettings or underCorner, label .. " placed")
			for _, tab in hub.tabs do
				Expect.falsy(UiLayout.overlaps(hub.rewards, tab), label .. " clear of the tabs")
			end
			Expect.falsy(UiLayout.overlaps(hub.rewards, hub.corner), label)
			Expect.falsy(UiLayout.overlaps(hub.rewards, hub.ticket), label)
		end)
	end,

	["Hub: four tabs (the Yard too) and even a fifth fit every device, phone included"] = function()
		each(function(canvas, label)
			for _, count in { 3, 4, 5 } do
				local hub = UiLayout.hub(canvas, count)
				Expect.equal(#hub.tabs, count, label)
				clean(
					UiLayout.problems(canvas, UiLayout.hubItems(hub, canvas)),
					label .. " x" .. count
				)
				-- The row stays inside the ticket's width and in order.
				local first, last = hub.tabs[1], hub.tabs[count]
				Expect.truthy(first.x >= hub.ticket.x, label)
				Expect.truthy(last.x + last.w <= hub.ticket.x + hub.ticket.w, label)
				for index = 2, count do
					Expect.truthy(
						hub.tabs[index].x > hub.tabs[index - 1].x + hub.tabs[index - 1].w - 0.01,
						label
					)
				end
				-- A tab is wide enough for its word on the narrowest phone (the label is 13 pt).
				Expect.truthy(first.w * canvas.s >= 44, label .. " tab width in points")
			end
		end)
	end,

	["Hub: PLAY's mode card opens on the Gate Ticket inside the canvas for 1 to 3 modes"] = function()
		each(function(canvas, label)
			local hub = UiLayout.hub(canvas)
			for modes = 1, 3 do
				local card = UiLayout.hubPicker(hub, canvas, modes)
				Expect.truthy(card.x >= 0 and card.y >= 0, label)
				Expect.truthy(card.x + card.w <= canvas.w + 0.01, label .. " right edge")
				Expect.truthy(card.y + card.h <= canvas.h + 0.01, label .. " bottom edge")
				Expect.truthy(card.h >= 100, label .. " room for its rows")
				Expect.truthy(
					UiLayout.overlaps(card, hub.ticket),
					label .. " stands where PLAY was"
				)
			end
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

	["Keep HUD: while carrying, the objective and tip slips sit right of centre and still fit"] = function()
		each(function(canvas, label)
			local hud = UiLayout.hud(canvas)
			local items = UiLayout.hudItems(hud)
			for _, item in items do
				if item.name == "objective" then
					item.rect = hud.carryObjective
				end
			end
			table.insert(items, { name = "carry tip", rect = hud.carryTip })
			clean(UiLayout.problems(canvas, items), label .. " carrying")
			for _, r in { hud.carryObjective, hud.carryTip } do
				Expect.truthy(r.x >= canvas.w / 2 + UiLayout.CARRY_SLIP_GAP - 0.01, label)
				Expect.truthy(r.w >= 200, label .. " wide enough")
			end
			Expect.equal(hud.carryObjective.y, hud.objective.y, label)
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
