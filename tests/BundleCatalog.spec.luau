--!strict
-- Real bundles (Catalog/BundleCatalog) and their receipts (Platform/PurchaseEntitlements): versioned
-- manifests, finished-only sale, earned identity excluded, the partial-ownership rule, honest
-- savings, and a receipt that grants exactly its own version.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Platform = game:GetService("ServerScriptService").Server.Platform
local Expect = require(script.Parent.Expect)

local BundleCatalog = require(Shared.Catalog.BundleCatalog)
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local PurchaseEntitlements = require(Platform.PurchaseEntitlements)

local function owns(set: { [string]: boolean }): (string) -> boolean
	return function(id: string): boolean
		return set[id] == true
	end
end

return {
	["every launch bundle is valid: real items, nothing earned-only, unique product keys"] = function()
		Expect.deepEqual(BundleCatalog.validate(), {})
	end,

	["Candlelight Patron is finished and sells once a product exists"] = function()
		local bundle = BundleCatalog.get("candlelight_patron") :: BundleCatalog.Bundle
		Expect.deepEqual(BundleCatalog.unfinished(bundle), {})
		local none = BundleCatalog.offer(bundle, owns({}), 0)
		Expect.falsy(none.canBuy)
		Expect.equal(none.reason, "NO_PRODUCT")
		local live = BundleCatalog.offer(bundle, owns({}), 4242)
		Expect.truthy(live.canBuy)
		Expect.equal(live.productId, 4242)
		Expect.equal(live.separateTotal, nil, "bundle-only pieces: no saving claimed")
	end,

	["a bundle with any owned piece cannot be bought; owned pieces are listed"] = function()
		local bundle = BundleCatalog.get("candlelight_patron") :: BundleCatalog.Bundle
		local partly = BundleCatalog.offer(bundle, owns({ title_candlelight_patron = true }), 4242)
		Expect.falsy(partly.canBuy)
		Expect.equal(partly.reason, "PARTLY_OWNED")
		Expect.truthy(partly.partiallyOwned)
		Expect.equal(partly.items[1].owned, true)
		local all = {}
		for _, id in bundle.items do
			all[id] = true
		end
		Expect.equal(BundleCatalog.offer(bundle, owns(all), 4242).reason, "OWNED")
	end,

	["the Vampire Spotlight claims no saving (Cape Flourish is a Coin item)"] = function()
		local bundle = BundleCatalog.get("vampire_spotlight") :: BundleCatalog.Bundle
		Expect.equal(BundleCatalog.separateTotal(bundle), nil)
		Expect.equal(BundleCatalog.offer(bundle, owns({}), 4242).separateTotal, nil)
	end,

	["no earned-only item can ever join a bundle"] = function()
		for _, bundle in BundleCatalog.BUNDLES do
			for _, id in bundle.items do
				local item = LaunchCatalog.DEFAULT.byId[id] :: any
				for _, how in { "MASTERY", "LEVEL", "RANKED", "FIRST_NIGHT", "PASS" } do
					Expect.falsy(LaunchCatalog.has(item, how :: any), id .. " is " .. how)
				end
			end
		end
	end,

	["a bundle receipt grants exactly its version's pieces, once, even if one is owned"] = function()
		local profile = ProfileSchema.default()
		profile.Inventory.Cosmetics["title_candlelight_patron"] = true -- owned since the prompt
		local committed = 0
		local ctx: any = {
			profiles = {
				get = function()
					return profile, false
				end,
				update = function(_userId: number, fn: (any) -> any)
					fn(profile)
					return true
				end,
				commit = function()
					committed += 1
					return true
				end,
			},
			clock = {
				now = function()
					return 100
				end,
			},
			analytics = { emit = function() end },
		}
		local env: any = {
			products = {
				[777] = { kind = "bundle", bundleId = "candlelight_patron", bundleVersion = 1 },
			},
			currentPass = nil,
			isCosmetic = function()
				return true
			end,
		}
		local receipt = { PlayerId = 1, ProductId = 777, PurchaseId = "bundle-receipt-1" }
		local decision = PurchaseEntitlements.process(ctx, env, receipt)
		Expect.equal(decision, "granted")
		for _, id in (BundleCatalog.get("candlelight_patron", 1) :: any).items do
			Expect.truthy(profile.Inventory.Cosmetics[id], id)
		end
		Expect.equal(PurchaseEntitlements.process(ctx, env, receipt), "granted", "re-delivery")
		Expect.truthy(profile.Entitlements["purchase:bundle-receipt-1"] ~= nil)
	end,

	["a pass receipt grants its own pass, not the current one"] = function()
		local profile = ProfileSchema.default()
		local ctx: any = {
			profiles = {
				get = function()
					return profile, false
				end,
				update = function(_userId: number, fn: (any) -> any)
					fn(profile)
					return true
				end,
				commit = function()
					return true
				end,
			},
			clock = {
				now = function()
					return 100
				end,
			},
			analytics = { emit = function() end },
		}
		local env: any = {
			products = { [888] = { kind = "battlePassPremium", passId = "midnight_mail" } },
			currentPass = nil, -- the pass already ended
			isCosmetic = function()
				return true
			end,
		}
		local decision = PurchaseEntitlements.process(
			ctx,
			env,
			{ PlayerId = 1, ProductId = 888, PurchaseId = "pass-receipt-1" }
		)
		Expect.equal(decision, "granted", "a delayed receipt never strands")
		Expect.truthy(profile.Entitlements["bp:pass_mm1:premium"] ~= nil)
	end,
}
