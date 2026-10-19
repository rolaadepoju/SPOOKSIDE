--!strict
-- UX/IdentityView: the pure half of the identity renderers (UI/Ink/Identity). Every recipe in
-- Catalog/IdentityStyles resolves on both surfaces, a missing or unknown style is a calm default
-- (never an error), the silhouette never vanishes into its surface, badge labels stay short, and
-- the overhead plate lines carry only a name and a title. That every palette key exists in
-- Theme.palette is proven by tools/tests/ui-static-checks.mjs (Theme needs the engine).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)

local Shared = ReplicatedStorage.Shared
local IdentityStyles = require(Shared.Catalog.IdentityStyles)
local IdentityView = require(Shared.UX.IdentityView)

local SURFACES: { IdentityView.Surface } = { "paper", "night" }

return {
	["every nameplate, banner, badge and title recipe resolves on paper and night"] = function()
		for _, surface in SURFACES do
			for key in IdentityStyles.NAMEPLATES do
				local view = IdentityView.nameplate(key, surface)
				Expect.truthy(view.known, "nameplate " .. key)
				Expect.truthy(
					view.edge ~= IdentityView.GROUND[surface],
					key .. " keeps an outline on " .. surface
				)
			end
			for key in IdentityStyles.BANNERS do
				local view = IdentityView.banner(key, surface)
				Expect.truthy(view.known, "banner " .. key)
				Expect.truthy(
					view.edge ~= IdentityView.GROUND[surface],
					key .. " keeps an outline on " .. surface
				)
			end
			for key in IdentityStyles.BADGES do
				local view = IdentityView.badge(key, surface)
				Expect.truthy(view.known, "badge " .. key)
				Expect.truthy(
					view.edge ~= IdentityView.GROUND[surface],
					key .. " keeps an outline on " .. surface
				)
			end
			for key in IdentityStyles.TITLES do
				local view = IdentityView.title({ name = "Gravedigger", style = key }, surface)
				Expect.truthy(view ~= nil, "title style " .. key)
			end
		end
	end,

	["a missing or unknown style is a calm default, never an error"] = function()
		for _, surface in SURFACES do
			for _, key in { "", "no_such_style", "../x" } do
				local plate = IdentityView.nameplate(key, surface)
				Expect.falsy(plate.known)
				Expect.equal(plate.flourish, "none")
				Expect.equal(plate.shape, "slip")
				Expect.falsy(IdentityView.banner(key, surface).known)
				Expect.equal(IdentityView.banner(key, surface).pattern, "plain")
				Expect.falsy(IdentityView.badge(key, surface).known)
			end
			Expect.falsy(IdentityView.nameplate(nil, surface).known)
			Expect.falsy(IdentityView.banner(nil, surface).known)
			Expect.falsy(IdentityView.badge(nil, surface).known)
		end
		-- A style key from the wrong kind is not a recipe of this one.
		Expect.falsy(IdentityView.nameplate("lantern_row", "night").known)
		Expect.falsy(IdentityView.badge("candlelit", "paper").known)
	end,

	["a title is its text; empty or missing is no title"] = function()
		Expect.equal(IdentityView.title(nil, "night"), nil)
		Expect.equal(IdentityView.title({ name = "" }, "night"), nil)
		Expect.equal(IdentityView.title({ id = "x" }, "night"), nil)
		local plain =
			IdentityView.title({ name = "Gravedigger" }, "paper") :: IdentityView.TitleView
		Expect.equal(plain.text, "Gravedigger")
		Expect.falsy(plain.italic)
		Expect.equal(plain.ink, IdentityView.TEXT.paper)
		local whisper = IdentityView.title(
			{ name = "Pumpkin Whisperer", style = "whisper" },
			"night"
		) :: IdentityView.TitleView
		Expect.truthy(whisper.italic)
		Expect.equal(whisper.ink, IdentityView.TEXT.night)
		local quiet =
			IdentityView.title({ name = "Night Owl" }, "night", true) :: IdentityView.TitleView
		Expect.equal(quiet.ink, IdentityView.TEXT_SECONDARY.night)
		-- An unknown title style falls back to plain text.
		local odd = IdentityView.title({ name = "Night Owl", style = "zzz" }, "night") :: any
		Expect.falsy(odd.italic)
	end,

	["badge labels are at most three characters and upper case"] = function()
		Expect.equal(IdentityView.badgeLabel("ww"), "WW")
		Expect.equal(IdentityView.badgeLabel("abcdef"), "ABC")
		Expect.equal(IdentityView.badgeLabel(nil), "")
		Expect.equal(IdentityView.badgeLabel(12), "")
		for key in IdentityStyles.BADGES do
			Expect.truthy(#IdentityView.badge(key, "paper").label <= 3, key)
		end
		-- Mastery badges keep their initials; purchasable ones carry none.
		Expect.equal(IdentityView.badge("mastery_stamp_werewolf", "paper").label, "WW")
		Expect.equal(IdentityView.badge("mastery_seal_slime", "night").label, "SL")
		Expect.equal(IdentityView.badge("crooked_key", "night").label, "")
	end,

	["purchasable looks never borrow the Mastery candle device"] = function()
		for key, style in IdentityStyles.BADGES do
			if string.sub(key, 1, 8) ~= "mastery_" then
				Expect.truthy(style.mark ~= "candle", key .. " is a shop badge")
			end
		end
	end,

	["the overhead plate carries a name and a title, nothing tactical"] = function()
		local lines = IdentityView.overhead("Rola", "Gravedigger", "moth_wing")
		Expect.deepEqual(lines, { name = "Rola", title = "Gravedigger", nameplate = "moth_wing" })
		local bare = IdentityView.overhead("Rola", "", nil)
		Expect.equal(bare.title, nil)
		Expect.equal(bare.nameplate, nil)
		Expect.equal(IdentityView.overhead("Rola", 5, {}).title, nil)
		Expect.truthy(IdentityView.OVERHEAD_MAX <= 16)
		Expect.truthy(IdentityView.OVERHEAD_DISTANCE > 0)
		Expect.deepEqual(
			IdentityView.ATTR,
			{ title = "SS_Title", titleStyle = "SS_TitleStyle", nameplate = "SS_Nameplate" }
		)
	end,

	["the palette keys the recipes ask for are collected, sorted and unique"] = function()
		local keys = IdentityView.paletteKeys()
		Expect.truthy(#keys > 10)
		for index = 2, #keys do
			Expect.truthy(keys[index - 1] < keys[index], "sorted and unique")
		end
		for _, key in keys do
			Expect.truthy(string.match(key, "^%a+$") ~= nil, key .. " is a plain key")
		end
	end,
}
