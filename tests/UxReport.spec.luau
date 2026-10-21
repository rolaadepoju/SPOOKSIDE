--!strict
-- Client UX reports (Handlers/UxReportHandlers, Analytics/UxReport): allowlisted events and
-- values only, deduplicated, telemetry only, never an item id.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)
local UxReport = require(ReplicatedStorage.Shared.Analytics.UxReport)

return {
	["an allowlisted visit is recorded once per window"] = function()
		local hub = Fakes.platform()
		hub.join(1)
		local first = hub.request(1, "ux.report", { event = "store_visit", value = "skins" })
		Expect.truthy(first.ok and first.data.counted)
		local again = hub.request(1, "ux.report", { event = "store_visit", value = "skins" })
		Expect.truthy(again.ok)
		Expect.falsy(again.data.counted, "deduplicated")
		Expect.equal(hub.ctx.analytics.count("store_visit"), 1)
	end,

	["anything outside the allowlist is refused and records nothing"] = function()
		local hub = Fakes.platform()
		hub.join(1)
		Expect.falsy(
			hub.request(1, "ux.report", { event = "store_visit", value = "vampire_skin_alt" }).ok
		)
		Expect.falsy(hub.request(1, "ux.report", { event = "purchase_granted", value = "skin" }).ok)
		Expect.equal(hub.ctx.analytics.count("store_visit"), 0)
		Expect.equal(hub.ctx.analytics.count("purchase_granted"), 0)
	end,

	["previews report a kind, never the item id"] = function()
		Expect.equal(UxReport.previewValue("vampire_skin_alt"), "skin")
		Expect.equal(UxReport.previewValue("title_night_owl"), "title")
		Expect.equal(UxReport.previewValue("vampire"), "monster")
		Expect.equal(UxReport.previewValue("candlelight_patron"), "bundle")
		Expect.equal(UxReport.previewValue("not_a_thing"), nil)
	end,

	["every catalog item the shop can preview reports an allowlisted kind"] = function()
		local LaunchCatalog =
			require(game:GetService("ReplicatedStorage").Shared.Catalog.LaunchCatalog)
		local UxReportHandlers = require(
			game:GetService("ServerScriptService").Server.Platform.Handlers.UxReportHandlers
		)
		local allowed = {}
		for _, value in UxReportHandlers.EVENTS.store_preview do
			allowed[value] = true
		end
		local seen = {}
		for id, item in LaunchCatalog.DEFAULT.byId do
			local value = UxReport.previewValue(id)
			Expect.truthy(value ~= nil, id .. " (" .. item.kind .. ") reports no preview kind")
			Expect.truthy(allowed[value :: string], id .. " reports " .. tostring(value))
			seen[item.kind] = true
		end
		Expect.truthy(seen.pumpkinSkin, "pumpkin skins are in the catalog")
		Expect.equal(UxReport.previewValue("pumpkin_skin_tallow"), "pumpkin")
	end,

	["crate views and Monster Trunk picks are counted with allowlisted values only"] = function()
		local hub = Fakes.platform({ role = "Hub" })
		hub.join(1)
		for _, crateType in { "curio", "monster", "parcel" } do
			Expect.truthy(
				hub.request(1, "ux.report", { event = "crate_view", value = crateType }).ok
			)
		end
		Expect.truthy(hub.request(1, "ux.report", { event = "crate_pick", value = "werewolf" }).ok)
		Expect.equal(hub.ctx.analytics.count("crate_view"), 3)
		Expect.equal(hub.ctx.analytics.count("crate_pick"), 1)
		-- never an arbitrary id
		Expect.falsy(hub.request(1, "ux.report", { event = "crate_view", value = "wardrobe_x" }).ok)
		Expect.falsy(hub.request(1, "ux.report", { event = "crate_pick", value = "pumpkin" }).ok)
		Expect.equal(hub.ctx.analytics.count("crate_pick"), 1)
	end,
}
