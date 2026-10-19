--!strict
-- Equipping a profile identity item through the real `store.equip` intent: the server validates
-- ownership and slot, saves, and republishes the overhead-plate flair (title and nameplate only).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)

local ProfileSchema = require(Shared.Profile.ProfileSchema)

local function hubWith(owned: { string }): (any, any)
	local hub = Fakes.platform({
		role = "Hub",
		flags = { launchStore = true },
		launchCatalog = Fakes.finishedLaunchCatalog(),
	})
	hub.ctx.players.join(1)
	local profile: any = ProfileSchema.default()
	for _, id in owned do
		profile.Inventory.Cosmetics[id] = true
	end
	hub.ctx.profiles.loaded[1] = profile
	return hub, profile
end

return {
	["equipping a title publishes it; clearing it clears the flair"] = function()
		local hub, profile = hubWith({ "title_gravedigger", "nameplate_moth_wing" })
		local equipped =
			hub.request(1, "store.equip", { slot = "title", itemId = "title_gravedigger" })
		Expect.truthy(equipped.ok, tostring(equipped.code))
		Expect.equal(profile.Store.ProfileEquipped.title, "title_gravedigger")
		local flair = hub.ctx.bodies.flair
		Expect.equal(#flair, 1)
		Expect.equal(flair[1].title, "Gravedigger")
		Expect.equal(flair[1].nameplate, nil)

		hub.ctx.clock.advance(60)
		Expect.truthy(
			hub.request(1, "store.equip", { slot = "nameplate", itemId = "nameplate_moth_wing" }).ok
		)
		Expect.equal(#flair, 2)
		Expect.equal(flair[2].title, "Gravedigger")
		Expect.equal(flair[2].nameplate, "moth_wing")

		hub.ctx.clock.advance(60)
		Expect.truthy(hub.request(1, "store.equip", { slot = "title" }).ok) -- UNEQUIP: no item
		Expect.equal(profile.Store.ProfileEquipped.title, nil)
		Expect.equal(flair[3].title, nil)
		Expect.equal(flair[3].nameplate, "moth_wing")
	end,

	["a refused equip publishes nothing and changes nothing"] = function()
		local hub, profile = hubWith({ "title_gravedigger" })
		local notOwned =
			hub.request(1, "store.equip", { slot = "title", itemId = "title_night_owl" })
		Expect.equal(notOwned.ok, false)
		Expect.equal(notOwned.code, "COSMETIC_NOT_OWNED")
		local wrongSlot =
			hub.request(1, "store.equip", { slot = "nameplate", itemId = "title_gravedigger" })
		Expect.equal(wrongSlot.ok, false)
		Expect.equal(profile.Store.ProfileEquipped.title, nil)
		Expect.equal(profile.Store.ProfileEquipped.nameplate, nil)
		Expect.equal(#hub.ctx.bodies.flair, 0)
	end,

	["a banner or badge equip does not touch the overhead plate"] = function()
		local hub, profile = hubWith({ "banner_lantern_row", "badge_paper_moth" })
		Expect.truthy(
			hub.request(1, "store.equip", { slot = "banner", itemId = "banner_lantern_row" }).ok
		)
		hub.ctx.clock.advance(60)
		Expect.truthy(
			hub.request(1, "store.equip", { slot = "badge", itemId = "badge_paper_moth" }).ok
		)
		Expect.equal(profile.Store.ProfileEquipped.banner, "banner_lantern_row")
		Expect.equal(profile.Store.ProfileEquipped.badge, "badge_paper_moth")
		Expect.equal(#hub.ctx.bodies.flair, 0)
	end,
}
