--!strict
-- The map-intro title language (UX/MapTitleView): a readable hold, the drawn sign or the banner
-- fallback, and a layout that keeps the world visible on every validation device (upper band
-- only, inside the safe area, never a centre slab).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)

local Lettering = require(ReplicatedStorage.Shared.UX.Lettering)
local MapTitleView = require(ReplicatedStorage.Shared.UX.MapTitleView)
local UiLayout = require(ReplicatedStorage.Shared.UX.UiLayout)

return {
	["a title stays readable for a beat, never lingers"] = function()
		Expect.equal(MapTitleView.hold(0.3), MapTitleView.MIN_HOLD)
		Expect.equal(MapTitleView.hold(1.6), 1.6)
		Expect.equal(MapTitleView.hold(9), MapTitleView.MAX_HOLD)
		Expect.equal(MapTitleView.hold(nil), MapTitleView.MIN_HOLD)
	end,

	["the drawn sign when uploaded, else the banner with the title"] = function()
		local entry = Lettering.forMap("crooked_suburb") :: Lettering.Entry
		local sign = MapTitleView.sign("crooked_suburb", "The Crooked Suburb")
		if entry.id == 0 then
			Expect.equal(sign.image, nil)
			Expect.equal(sign.text, "THE CROOKED SUBURB")
			Expect.equal(sign.aspect, MapTitleView.FALLBACK_ASPECT)
		else
			Expect.equal(sign.image, Lettering.image(entry.name))
			Expect.equal(sign.aspect, entry.w / entry.h)
		end
		local plain = MapTitleView.sign("greybox_arena", "Greybox Arena")
		Expect.equal(plain.image, nil)
		Expect.equal(plain.text, "GREYBOX ARENA")
		Expect.equal(MapTitleView.sign(nil, "x").text, "X")
	end,

	["the title sits in the upper band of every device, world visible around it"] = function()
		for _, device in UiLayout.DEVICES do
			local w = device.w - device.insets.left - device.insets.right
			local h = device.h - device.insets.top - device.insets.bottom
			for _, aspect in { MapTitleView.FALLBACK_ASPECT, 971 / 246 } do
				local layout = MapTitleView.layout(w, h, aspect)
				for name, r in { sign = layout.sign, lines = layout.lines, count = layout.count } do
					local where = device.name .. " " .. name
					Expect.truthy(r.x >= 0 and r.y >= 0, where .. " inside")
					Expect.truthy(r.x + r.w <= w + 0.5, where .. " inside right")
					Expect.truthy(r.y + r.h <= h * 0.6, where .. " stays in the upper band")
				end
				Expect.truthy(layout.sign.w <= w * 0.62 + 0.01, device.name .. " sign leaves world")
				Expect.truthy(layout.sign.y >= h * 0.12 - 0.01, device.name .. " under the HUD row")
				Expect.truthy(layout.lines.y >= layout.sign.y + layout.sign.h, device.name)
				-- Readable on a phone: the sign is never a sliver.
				Expect.truthy(layout.sign.h >= 40, device.name .. " sign tall enough")
			end
		end
	end,
}
