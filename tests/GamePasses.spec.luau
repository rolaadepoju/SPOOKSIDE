--!strict
-- The launch GAME PASSES (Catalog/GamePassCatalog, Platform/GamePassService, Meta/LoadoutPresets,
-- Meta/ProfileShowcase): a valid catalog with no gameplay field, ids per universe (all 0 = not for
-- sale), the server's ownership check behind a fake port, the slot limits by entitlement, the
-- earned-only identity items, and the views. No pay-to-win is also enforced statically by
-- tools/tests/ui-static-checks.mjs (nothing under Gameplay/Ranked/Match/... names a pass).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Platform = game:GetService("ServerScriptService").Server.Platform
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)

local AnalyticsEvents = require(Shared.Analytics.AnalyticsEvents)
local CosmeticLook = require(Shared.Meta.CosmeticLook)
local ErrorCodes = require(Shared.Platform.ErrorCodes)
local GamePassBookView = require(Shared.UX.GamePassBookView)
local GamePassCatalog = require(Shared.Catalog.GamePassCatalog)
local GamePassEntitlements = require(Shared.Entitlements.GamePassEntitlements)
local GamePassService = require(Platform.GamePassService)
local GamePassView = require(Shared.Entitlements.GamePassView)
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local LaunchStore = require(Shared.Meta.LaunchStore)
local LoadoutPresets = require(Shared.Meta.LoadoutPresets)
local ProductIds = require(Shared.Economy.ProductIds)
local ProfileMigrations = require(Shared.Profile.ProfileMigrations)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local ProfileShowcase = require(Shared.Meta.ProfileShowcase)
local RewardLedger = require(Shared.Profile.RewardLedger)

local PASS_IDS: { [string]: number } = {
	night_patron = 9001,
	wardrobe_plus = 9002,
	emote_wheel_plus = 9003,
	showcase_plus = 9004,
}
local function idOf(passId: string): number
	return PASS_IDS[passId] or 0
end

local EMOTES = {
	"pass_emote_a",
	"pass_emote_b",
	"pass_emote_c",
	"pass_emote_d",
	"pass_emote_e",
	"pass_emote_f",
}
local COMPAT = { "werewolf", "witch", "ghost", "skeleton", "vampire" }

-- The shipped catalog plus six universal emotes (the seed has one personality emote per monster).
local function catalogWithEmotes(): LaunchCatalog.Catalog
	local def = LaunchCatalog.seed()
	for _, id in EMOTES do
		table.insert(
			def.items,
			{
				id = id,
				kind = "emote",
				scope = "UNIVERSAL",
				compatibility = COMPAT,
				displayName = id,
				acquisition = { "EVENT" },
				crateEligible = false,
				art = "PLANNED",
			} :: LaunchCatalog.Item
		)
	end
	return LaunchCatalog.new(def)
end
local CATALOG = catalogWithEmotes()

local function profile(): any
	local p: any = ProfileSchema.default()
	p.Inventory.Monsters.werewolf = true
	p.Inventory.Monsters.witch = true
	p.Loadout.Monster = "werewolf"
	p.Loadout.Attack = "claw"
	p.Loadout.Skin = "werewolf_default"
	for _, id in EMOTES do
		p.Inventory.Cosmetics[id] = true
	end
	return p
end

local function problemsContain(problems: { string }, fragment: string): boolean
	for _, problem in problems do
		if string.find(problem, fragment, 1, true) then
			return true
		end
	end
	return false
end

-- A service whose passes cost Game Pass ids 9001-9004 and whose Roblox answers come from `owned`.
local function service(owned: { [number]: { [number]: boolean } }?): (any, any)
	local port: any = Fakes.gamePasses(owned)
	local svc = GamePassService.new(port, idOf, function()
		return 0
	end)
	return svc, port
end

local function copyPass(source: GamePassCatalog.Pass, change: (any) -> ()): GamePassCatalog.Pass
	local clone: any = table.clone(source)
	clone.effects = table.clone(source.effects)
	clone.benefits = table.clone(source.benefits)
	change(clone)
	return clone
end

return {
	-- ---- the catalog --------------------------------------------------------------------------

	["the shipped pass catalog validates: four passes, unique ids and keys, suggested prices"] = function()
		Expect.deepEqual(GamePassCatalog.validate(), {})
		Expect.equal(#GamePassCatalog.PASSES, 4)
		local prices = {}
		for _, pass in GamePassCatalog.PASSES do
			prices[pass.id] = pass.robux
			Expect.equal(pass.productKey, pass.id, "the product key is the pass id")
		end
		Expect.deepEqual(
			prices,
			{ night_patron = 249, wardrobe_plus = 99, emote_wheel_plus = 99, showcase_plus = 149 }
		)
	end,

	["a pass cannot carry a gameplay field, a gameplay promise, a bad price or a duplicate"] = function()
		local base = GamePassCatalog.get("wardrobe_plus") :: GamePassCatalog.Pass
		local function with(change: (any) -> ()): { string }
			return GamePassCatalog.validate({ copyPass(base, change) })
		end
		Expect.truthy(
			problemsContain(
				with(function(p)
					p.effects.damageBonus = 5
				end),
				"not allowed"
			),
			"a stat effect"
		)
		Expect.truthy(
			problemsContain(
				with(function(p)
					p.effects.cooldownScale = 0.8
				end),
				"not allowed"
			),
			"a cooldown effect"
		)
		for _, word in { "damage", "faster", "Ranked", "mastery", "crate odds" } do
			Expect.truthy(
				problemsContain(
					with(function(p)
						p.description = "Gives you " .. word .. " in every match."
					end),
					"promises power"
				),
				word
			)
		end
		Expect.truthy(problemsContain(
			with(function(p)
				p.robux = 0
			end),
			"price must be"
		))
		Expect.truthy(problemsContain(
			with(function(p)
				p.robux = 49.5
			end),
			"price must be"
		))
		Expect.truthy(problemsContain(
			with(function(p)
				p.effects = {}
			end),
			"must do something"
		))
		Expect.truthy(
			problemsContain(
				GamePassCatalog.validate({ base, copyPass(base, function() end) }),
				"duplicate id"
			)
		)
		Expect.truthy(problemsContain(
			GamePassCatalog.validate({
				base,
				copyPass(base, function(p)
					p.id = "wardrobe_two"
				end),
			}),
			"duplicate productKey"
		))
	end,

	["Night Patron's identity items are earned-only GAMEPASS pieces, on no other path"] = function()
		local patron = GamePassCatalog.get("night_patron") :: GamePassCatalog.Pass
		Expect.deepEqual(patron.effects.identityItems, {
			"title_night_patron",
			"nameplate_night_patron",
			"banner_night_patron",
			"badge_night_patron",
		})
		for _, id in patron.effects.identityItems or {} do
			local item = LaunchCatalog.DEFAULT.byId[id] :: LaunchCatalog.Item
			Expect.deepEqual(item.acquisition, { "GAMEPASS" }, id)
			Expect.equal(item.coins, nil, id .. ": never sold for Coins")
			Expect.equal(item.robux, nil, id .. ": no Developer Product")
			Expect.falsy(item.crateEligible, id .. ": never rolled")
			Expect.equal(item.scope, "UNIVERSAL", id)
			Expect.equal(LaunchStore.coinPrice(item), nil, id .. ": the store never prices it")
		end
		-- No bundle and no pass track lists them.
		local BundleCatalog = require(Shared.Catalog.BundleCatalog)
		Expect.deepEqual(BundleCatalog.validate(), {})
		for _, bundle in BundleCatalog.BUNDLES do
			for _, id in bundle.items do
				Expect.falsy(string.find(id, "night_patron", 1, true), "bundle lists " .. id)
			end
		end
	end,

	["the catalog refuses a GAMEPASS item with a price, a crate slot or a second source"] = function()
		local function tampered(change: (any) -> ()): { string }
			local def = LaunchCatalog.seed()
			for _, item in def.items do
				if item.id == "title_night_patron" then
					change(item)
				end
			end
			return LaunchCatalog.validate(def)
		end
		Expect.truthy(problemsContain(
			tampered(function(item)
				item.acquisition = { "GAMEPASS", "COINS" }
				item.coins = 200
			end),
			"earned GAMEPASS"
		))
		Expect.truthy(problemsContain(
			tampered(function(item)
				item.acquisition = { "GAMEPASS", "CRATE" }
				item.crateEligible = true
			end),
			"earned GAMEPASS"
		))
		Expect.truthy(problemsContain(
			tampered(function(item)
				item.coins = 200
			end),
			"cannot have a price"
		))
		-- A GAMEPASS item that no pass grants is refused by the pass catalog.
		local def = LaunchCatalog.seed()
		table.insert(
			def.items,
			{
				id = "title_orphan_patron",
				kind = "title",
				scope = "UNIVERSAL",
				displayName = "Orphan",
				acquisition = { "GAMEPASS" },
				crateEligible = false,
				art = "FINAL",
			} :: LaunchCatalog.Item
		)
		Expect.truthy(
			problemsContain(GamePassCatalog.validate(nil, LaunchCatalog.new(def)), "no pass grants")
		)
	end,

	-- ---- ids per universe ---------------------------------------------------------------------

	["every universe lists the same four passes with a real id of its own, and the table validates"] = function()
		Expect.deepEqual(ProductIds.validate(), {})
		local seen: { [number]: boolean } = {}
		for universe, entry in ProductIds.UNIVERSES do
			local passes = entry.gamePasses :: { [string]: number }
			for _, pass in GamePassCatalog.PASSES do
				local id = ProductIds.gamePass(universe, pass.productKey)
				Expect.truthy(id > 0, universe .. " " .. pass.id .. " has its Creator Hub id")
				Expect.equal(passes[pass.productKey], id)
				Expect.falsy(seen[id], "a pass id belongs to one pass in one universe")
				seen[id] = true
			end
		end
		Expect.equal(
			ProductIds.gamePass(ProductIds.STUDIO_FALLBACK, "night_patron"),
			ProductIds.gamePass(0, "night_patron"),
			"Studio resolves to the private dev passes"
		)
		Expect.equal(
			ProductIds.gamePass(999, "night_patron"),
			0,
			"an unknown universe sells nothing"
		)
	end,

	-- ---- limits by entitlement ----------------------------------------------------------------

	["base limits are 3 presets, 4 emote slots, 3 showcase slots; each pass raises only its own"] = function()
		Expect.deepEqual(
			GamePassEntitlements.limits({}),
			{ presets = 3, emoteSlots = 4, showcase = 3 }
		)
		Expect.deepEqual(
			GamePassEntitlements.limits({ wardrobe_plus = true }),
			{ presets = 8, emoteSlots = 4, showcase = 3 }
		)
		Expect.deepEqual(
			GamePassEntitlements.limits({ emote_wheel_plus = true }),
			{ presets = 3, emoteSlots = 6, showcase = 3 }
		)
		Expect.deepEqual(
			GamePassEntitlements.limits({ showcase_plus = true }),
			{ presets = 3, emoteSlots = 4, showcase = 6 }
		)
		Expect.deepEqual(
			GamePassEntitlements.limits({ night_patron = true }),
			{ presets = 3, emoteSlots = 4, showcase = 3 },
			"Night Patron changes no slot"
		)
		Expect.deepEqual(GamePassEntitlements.identityItems({ night_patron = true }), {
			"title_night_patron",
			"nameplate_night_patron",
			"banner_night_patron",
			"badge_night_patron",
		})
		Expect.deepEqual(GamePassEntitlements.identityItems({ wardrobe_plus = true }), {})
	end,

	-- ---- ownership: the server's check behind a port -------------------------------------------

	["ownership comes from the port and is cached for the session"] = function()
		local svc, port = service({ [1] = { [9002] = true } })
		Expect.truthy(GamePassService.has(svc, 1, "wardrobe_plus"))
		Expect.falsy(GamePassService.has(svc, 1, "night_patron"))
		local calls = port.calls
		Expect.equal(calls, 4, "one lookup per configured pass")
		GamePassService.owned(svc, 1)
		GamePassService.limits(svc, 1)
		Expect.equal(port.calls, calls, "answered from the cache")
		Expect.deepEqual(
			GamePassService.limits(svc, 1),
			{ presets = 8, emoteSlots = 4, showcase = 3 }
		)
	end,

	["a pass with no Game Pass id here is never asked about and never owned"] = function()
		local port: any = Fakes.gamePasses({ [1] = { [9002] = true } })
		local svc = GamePassService.new(port, function(passId: string): number
			return if passId == "wardrobe_plus" then 0 else idOf(passId)
		end, function()
			return 0
		end)
		Expect.falsy(GamePassService.has(svc, 1, "wardrobe_plus"))
		Expect.equal(port.calls, 3, "three configured passes asked, the id-0 pass was not")
		Expect.falsy(GamePassService.configured(svc, "wardrobe_plus"))
		Expect.truthy(GamePassService.configured(svc, "night_patron"))
		-- The default service reads Economy/ProductIds: every id is 0 today, so nothing is owned.
		local shipped = GamePassService.new(Fakes.gamePasses({ [1] = { [9002] = true } }))
		Expect.deepEqual(GamePassService.owned(shipped, 1), {})
	end,

	["a failed lookup fails closed, is not cached, and is retried after the delay"] = function()
		local clock = 0
		local port: any = Fakes.gamePasses({ [1] = { [9002] = true } })
		local svc = GamePassService.new(port, idOf, function()
			return clock
		end)
		port.down = true
		Expect.deepEqual(GamePassService.owned(svc, 1), {}, "unreadable: not owned")
		Expect.deepEqual(GamePassEntitlements.limits(GamePassService.owned(svc, 1)).presets, 3)
		port.down = false
		Expect.deepEqual(GamePassService.owned(svc, 1), {}, "still inside the retry delay")
		clock = GamePassService.RETRY_SECONDS + 1
		Expect.truthy(GamePassService.has(svc, 1, "wardrobe_plus"), "read again later")
	end,

	["refresh re-reads one player's pass; forget drops the session; peek never asks"] = function()
		local owners: any = { [1] = {} }
		local svc, port = service(owners)
		Expect.equal(next(GamePassService.peek(svc, 1)), nil)
		Expect.equal(port.calls, 0, "peek does not ask Roblox")
		Expect.falsy(GamePassService.has(svc, 1, "emote_wheel_plus"))
		owners[1][9003] = true -- bought just now
		Expect.falsy(GamePassService.has(svc, 1, "emote_wheel_plus"), "cached until refreshed")
		GamePassService.refresh(svc, 1, 9003)
		Expect.truthy(GamePassService.has(svc, 1, "emote_wheel_plus"))
		Expect.truthy(GamePassService.peek(svc, 1).emote_wheel_plus)
		GamePassService.forget(svc, 1)
		Expect.equal(next(GamePassService.peek(svc, 1)), nil)
	end,

	["onOwned fires once per player and pass; sync grants the identity marks once"] = function()
		local svc = service({ [1] = { [9001] = true } })
		local seen = {}
		svc.onOwned = function(userId: number, passId: string)
			table.insert(seen, userId .. ":" .. passId)
		end
		local ctx: any = Fakes.context()
		ctx.profiles.add(1)
		Expect.equal(GamePassService.sync(ctx, svc, 1), 4, "four patron pieces")
		GamePassService.refresh(svc, 1)
		Expect.deepEqual(seen, { "1:night_patron" }, "announced once")
		local p: any = ctx.profiles.loaded[1]
		for _, id in GamePassCatalog.NIGHT_PATRON_ITEMS do
			Expect.truthy(p.Inventory.Cosmetics[id], id)
			Expect.truthy(RewardLedger.has(p, "gamepass:night_patron:" .. id))
		end
		Expect.equal(p.Entitlements["gamepass:night_patron:title_night_patron"].Source, "gamepass")
		Expect.equal(GamePassService.sync(ctx, svc, 1), 0, "a second sync grants nothing")
		-- A player without the pass gets nothing.
		ctx.profiles.add(2)
		Expect.equal(GamePassService.sync(ctx, svc, 2), 0)
		Expect.equal(next((ctx.profiles.loaded[2] :: any).Inventory.Cosmetics), nil)
	end,

	-- ---- Emote Wheel+ --------------------------------------------------------------------------

	["emote5 and emote6 need Emote Wheel+: equip refuses beyond the limit, clearing is always fine"] = function()
		local p = profile()
		for index = 1, 4 do
			local slot = "emote" .. index
			Expect.truthy(LaunchStore.equip(p, CATALOG, slot, EMOTES[index], "werewolf").ok, slot)
		end
		local locked = LaunchStore.equip(p, CATALOG, "emote5", EMOTES[5], "werewolf")
		Expect.falsy(locked.ok)
		Expect.equal(locked.reason, "SLOT_LOCKED")
		Expect.equal(ErrorCodes.fromReason("store", "SLOT_LOCKED"), "PASS_REQUIRED")
		Expect.equal(
			LaunchStore.equip(p, CATALOG, "emote5", EMOTES[5], "werewolf", 4).reason,
			"SLOT_LOCKED"
		)
		Expect.truthy(LaunchStore.equip(p, CATALOG, "emote5", EMOTES[5], "werewolf", 6).ok)
		Expect.truthy(LaunchStore.equip(p, CATALOG, "emote6", EMOTES[6], "werewolf", 6).ok)
		Expect.truthy(
			LaunchStore.equip(p, CATALOG, "emote6", nil, "werewolf").ok,
			"clear at the base"
		)
		Expect.equal(p.Store.Equipped.werewolf.emote6, nil)
	end,

	["an emote in slot 5 plays only with the Emote Wheel limit; the Locker list follows it"] = function()
		local p = profile()
		p.Store.Equipped.werewolf = { emote1 = EMOTES[1], emote5 = EMOTES[5], emote6 = EMOTES[6] }
		Expect.truthy(CosmeticLook.checkEmote(p, EMOTES[1], CATALOG))
		local ok, reason = CosmeticLook.checkEmote(p, EMOTES[5], CATALOG)
		Expect.falsy(ok)
		Expect.equal(reason, "NOT_EQUIPPED", "beyond the base four it counts as not equipped")
		Expect.truthy(CosmeticLook.checkEmote(p, EMOTES[5], CATALOG, 6))
		Expect.equal(#CosmeticLook.emoteList(p, CATALOG), 1)
		Expect.equal(#CosmeticLook.emoteList(p, CATALOG, 6), 3)
		Expect.equal(CosmeticLook.emoteSlotOf(p, "werewolf", EMOTES[6], 6), "emote6")
		Expect.equal(CosmeticLook.emoteSlotOf(p, "werewolf", EMOTES[6]), nil)
	end,

	["store.equip and emote.play over the gateway use the SERVER's ownership, never the payload"] = function()
		local hub = Fakes.platform({
			role = "Hub",
			flags = { launchStore = true },
			launchCatalog = CATALOG,
		})
		local p: any = hub.join(1, function(live)
			for _, id in EMOTES do
				live.Inventory.Cosmetics[id] = true
			end
			live.Inventory.Monsters.werewolf = true
			live.Loadout.Monster = "werewolf"
		end)
		local equip5 = { slot = "emote5", itemId = EMOTES[5], monsterId = "werewolf" }
		local denied = hub.request(1, "store.equip", equip5)
		Expect.falsy(denied.ok)
		Expect.equal(denied.code, "PASS_REQUIRED")
		-- A forged payload field is an invalid request, not an entitlement.
		Expect.falsy(
			hub.request(
				1,
				"store.equip",
				{ slot = "emote5", itemId = EMOTES[5], monsterId = "werewolf", pass = true }
			).ok
		)
		-- The server learns of the pass from Roblox (the fake port) and then allows it.
		hub.server.passes = GamePassService.new(Fakes.gamePasses({ [1] = { [9003] = true } }), idOf)
		hub.ctx.clock.advance(30)
		Expect.truthy(hub.request(1, "store.equip", equip5).ok)
		Expect.equal(p.Store.Equipped.werewolf.emote5, EMOTES[5])
		hub.ctx.clock.advance(30)
		Expect.truthy(hub.request(1, "emote.play", { itemId = EMOTES[5] }).ok)
		-- Without the pass the same emote does not play (a lost lookup fails closed).
		local down: any = Fakes.gamePasses({ [1] = { [9003] = true } })
		down.down = true
		hub.server.passes = GamePassService.new(down, idOf)
		hub.ctx.clock.advance(30)
		local refused = hub.request(1, "emote.play", { itemId = EMOTES[5] })
		Expect.falsy(refused.ok)
		Expect.equal(refused.code, "COSMETIC_NOT_EQUIPPED")
	end,

	-- ---- Wardrobe+ presets ---------------------------------------------------------------------

	["a preset saves the worn monster's skin and emotes and the profile pieces; slots 4-8 need Wardrobe+"] = function()
		local p = profile()
		p.Inventory.Cosmetics.werewolf_skin_alt = true
		p.Inventory.Cosmetics.title_gravedigger = true
		p.Store.Equipped.werewolf = { skin = "werewolf_skin_alt", emote1 = EMOTES[1] }
		p.Store.ProfileEquipped = { title = "title_gravedigger" }
		local saved = LoadoutPresets.save(p, CATALOG, 1, 3, 100)
		Expect.truthy(saved.ok)
		local preset = p.Store.Presets["1"]
		Expect.equal(preset.Monster, "werewolf")
		Expect.equal(preset.Skin, "werewolf_skin_alt")
		Expect.deepEqual(preset.Emotes, { emote1 = EMOTES[1] })
		Expect.deepEqual(preset.Profile, { title = "title_gravedigger" })
		local locked = LoadoutPresets.save(p, CATALOG, 4, 3, 100)
		Expect.falsy(locked.ok)
		Expect.equal(locked.reason, "SLOT_LOCKED")
		Expect.equal(p.Store.Presets["4"], nil)
		Expect.truthy(LoadoutPresets.save(p, CATALOG, 8, 8, 100).ok)
		Expect.equal(LoadoutPresets.save(p, CATALOG, 9, 8, 100).reason, "INVALID")
		Expect.equal(LoadoutPresets.save(p, CATALOG, 0, 8, 100).reason, "INVALID")
		Expect.equal(LoadoutPresets.save(p, CATALOG, 1.5, 8, 100).reason, "INVALID")
		Expect.equal(ErrorCodes.fromReason("preset", "SLOT_LOCKED"), "PASS_REQUIRED")
	end,

	["applying a preset replaces the look through the equip rules and skips what is gone"] = function()
		local p = profile()
		p.Inventory.Cosmetics.werewolf_skin_alt = true
		p.Store.Equipped.werewolf =
			{ skin = "werewolf_skin_alt", emote1 = EMOTES[1], emote2 = EMOTES[2] }
		LoadoutPresets.save(p, CATALOG, 1, 3, 100)
		-- The look changes, then a piece goes missing.
		p.Store.Equipped.werewolf = { emote3 = EMOTES[3] }
		p.Inventory.Cosmetics[EMOTES[2]] = nil
		local applied = LoadoutPresets.apply(p, CATALOG, 1, 3, 4)
		Expect.truthy(applied.ok)
		Expect.equal(applied.applied, 2, "the skin and emote 1")
		Expect.equal(applied.skipped, 1, "emote 2 is no longer owned")
		Expect.equal(p.Store.Equipped.werewolf.skin, "werewolf_skin_alt")
		Expect.equal(p.Store.Equipped.werewolf.emote1, EMOTES[1])
		Expect.equal(p.Store.Equipped.werewolf.emote3, nil, "replaced, not merged")
		-- The worn monster, attack and base skin are never touched.
		Expect.equal(p.Loadout.Monster, "werewolf")
		Expect.equal(p.Loadout.Attack, "claw")
		Expect.equal(p.Loadout.Skin, "werewolf_default")
		Expect.equal(LoadoutPresets.apply(p, CATALOG, 2, 3, 4).reason, "EMPTY")
		Expect.equal(LoadoutPresets.apply(p, CATALOG, 5, 3, 4).reason, "SLOT_LOCKED")
	end,

	["a preset with Emote Wheel emotes applies them only within the emote limit"] = function()
		local p = profile()
		p.Store.Equipped.werewolf = { emote5 = EMOTES[5] }
		LoadoutPresets.save(p, CATALOG, 1, 3, 100)
		p.Store.Equipped.werewolf = {}
		local without = LoadoutPresets.apply(p, CATALOG, 1, 3, 4)
		Expect.equal(without.skipped, 1)
		Expect.equal(p.Store.Equipped.werewolf.emote5, nil)
		local with = LoadoutPresets.apply(p, CATALOG, 1, 3, 6)
		Expect.equal(with.applied, 1)
		Expect.equal(p.Store.Equipped.werewolf.emote5, EMOTES[5])
	end,

	["preset.save and preset.apply over the gateway: server-checked slots, saved profile"] = function()
		local hub = Fakes.platform({
			role = "Hub",
			flags = { launchStore = true },
			launchCatalog = CATALOG,
		})
		local p: any = hub.join(1, function(live)
			live.Inventory.Monsters.werewolf = true
			live.Loadout.Monster = "werewolf"
			live.Loadout.Attack = "claw"
			live.Loadout.Skin = "werewolf_default"
			live.Inventory.Cosmetics[EMOTES[1]] = true
			live.Store.Equipped.werewolf = { emote1 = EMOTES[1] }
		end)
		Expect.truthy(hub.request(1, "preset.save", { index = 3 }).ok)
		Expect.equal(p.Store.Presets["3"].Monster, "werewolf")
		local locked = hub.request(1, "preset.save", { index = 4 })
		Expect.falsy(locked.ok)
		Expect.equal(locked.code, "PASS_REQUIRED")
		Expect.equal(hub.request(1, "preset.apply", { index = 6 }).code, "PASS_REQUIRED")
		Expect.falsy(hub.request(1, "preset.save", { index = 9 }).ok, "outside the schema")
		Expect.falsy(
			hub.request(1, "preset.save", { index = 2, limit = 8 }).ok,
			"no limit in the payload"
		)
		hub.server.passes = GamePassService.new(Fakes.gamePasses({ [1] = { [9002] = true } }), idOf)
		Expect.truthy(hub.request(1, "preset.save", { index = 4 }).ok)
		Expect.truthy(p.Store.Presets["4"])
		local before = #hub.ctx.bodies.worn
		local applied = hub.request(1, "preset.apply", { index = 3 })
		Expect.truthy(applied.ok)
		Expect.equal(applied.data.applied, 1)
		Expect.equal(#hub.ctx.bodies.worn, before + 1, "the social body re-wears the look")
		Expect.equal(hub.request(1, "preset.apply", { index = 5 }).code, "PRESET_EMPTY")
		Expect.truthy(hub.ctx.profiles.commits > 0, "saved")
	end,

	-- ---- Showcase+ -----------------------------------------------------------------------------

	["the showcase holds 3 entries, 6 with Showcase+, and only what the player owns or mastered"] = function()
		local p = profile()
		p.Inventory.Cosmetics.badge_paper_moth = true
		p.Inventory.Cosmetics.title_gravedigger = true
		p.Inventory.Cosmetics.title_night_owl = true
		p.Inventory.Cosmetics.title_moth_collector = true
		p.MonsterMastery.werewolf = { XP = 999999, Level = 11, Claimed = {} }
		local three = { "c:badge_paper_moth", "c:title_gravedigger", "m:werewolf" }
		Expect.truthy(ProfileShowcase.set(p, CATALOG, three, 3).ok)
		Expect.deepEqual(p.Store.Showcase, three)
		local four =
			{ "c:badge_paper_moth", "c:title_gravedigger", "m:werewolf", "c:title_night_owl" }
		local over = ProfileShowcase.set(p, CATALOG, four, 3)
		Expect.falsy(over.ok)
		Expect.equal(over.reason, "TOO_MANY")
		Expect.equal(ErrorCodes.fromReason("showcase", "TOO_MANY"), "PASS_REQUIRED")
		Expect.deepEqual(p.Store.Showcase, three, "a refusal changes nothing")
		Expect.truthy(ProfileShowcase.set(p, CATALOG, four, 6).ok)
		Expect.equal(ProfileShowcase.set(p, CATALOG, { "c:nope" }, 6).reason, "UNKNOWN")
		Expect.equal(
			ProfileShowcase.set(p, CATALOG, { "c:badge_crooked_key" }, 6).reason,
			"NOT_OWNED"
		)
		Expect.equal(ProfileShowcase.set(p, CATALOG, { "m:witch" }, 6).reason, "NOT_MASTERED")
		Expect.equal(
			ProfileShowcase.set(p, CATALOG, { "c:badge_paper_moth", "c:badge_paper_moth" }, 6).reason,
			"DUPLICATE"
		)
		Expect.equal(ProfileShowcase.set(p, CATALOG, { "bad entry" }, 6).reason, "INVALID")
		Expect.equal(
			ProfileShowcase.set(p, CATALOG, { [2] = "c:badge_paper_moth" }, 6).reason,
			"INVALID"
		)
		Expect.equal(ProfileShowcase.set(p, CATALOG, "x" :: any, 6).reason, "INVALID")
		local seven = {}
		for index = 1, 7 do
			seven[index] = "c:" .. EMOTES[(index - 1) % #EMOTES + 1]
		end
		Expect.equal(ProfileShowcase.set(p, CATALOG, seven, 8).reason, "INVALID", "never above six")
	end,

	["the showcase view skips an entry the player no longer owns and stops at the limit"] = function()
		local p = profile()
		p.Inventory.Cosmetics.badge_paper_moth = true
		p.Store.Showcase = { "c:badge_paper_moth", "c:title_gravedigger", "m:witch" }
		local entries = ProfileShowcase.entries(p, CATALOG, 6)
		Expect.equal(#entries, 1)
		Expect.equal(entries[1].id, "badge_paper_moth")
		Expect.equal(entries[1].cosmeticKind, "badge")
		Expect.equal(entries[1].style, "paper_moth")
		Expect.equal(#ProfileShowcase.entries(p, CATALOG, 0), 0)
	end,

	["showcase.set over the gateway checks the server's limit; the card carries the shelf and the patron mark"] = function()
		local hub = Fakes.platform({ role = "Hub", flags = { launchStore = true } })
		local p: any = hub.join(1, function(live)
			for _, id in
				{ "badge_paper_moth", "badge_crooked_key", "title_gravedigger", "title_night_owl" }
			do
				live.Inventory.Cosmetics[id] = true
			end
		end)
		local function set(list: { string })
			return hub.request(1, "showcase.set", { slots = list })
		end
		Expect.truthy(
			set({ "c:badge_paper_moth", "c:badge_crooked_key", "c:title_gravedigger" }).ok
		)
		local over = set({
			"c:badge_paper_moth",
			"c:badge_crooked_key",
			"c:title_gravedigger",
			"c:title_night_owl",
		})
		Expect.falsy(over.ok)
		Expect.equal(over.code, "PASS_REQUIRED")
		hub.server.passes = GamePassService.new(Fakes.gamePasses({ [1] = { [9004] = true } }), idOf)
		Expect.truthy(set({
			"c:badge_paper_moth",
			"c:badge_crooked_key",
			"c:title_gravedigger",
			"c:title_night_owl",
		}).ok)
		local hubView = hub.request(1, "query.hub").data
		Expect.equal(#hubView.profile.card.showcase, 4)
		Expect.equal(hubView.profile.card.patron, false)
		Expect.equal(hubView.passes.showcase.slots, 6)
		p.Inventory.Cosmetics.badge_night_patron = true
		Expect.equal(hub.request(1, "query.hub").data.profile.card.patron, true)
	end,

	-- ---- views ---------------------------------------------------------------------------------

	["the passes view hides a pass with no id and sends a prompt id only when it can be bought"] = function()
		local p = profile()
		local view = GamePassView.build(p, { wardrobe_plus = true }, function(passId: string)
			return if passId == "showcase_plus" then 0 else idOf(passId)
		end, CATALOG)
		local byId = {}
		for _, entry in view.passes do
			byId[entry.id] = entry
		end
		Expect.equal(byId.night_patron.gamePassId, 9001)
		Expect.truthy(byId.night_patron.forSale)
		Expect.equal(byId.wardrobe_plus.gamePassId, 0, "owned: nothing to prompt")
		Expect.truthy(byId.wardrobe_plus.owned)
		Expect.equal(byId.showcase_plus.gamePassId, 0, "no id here: no prompt")
		Expect.falsy(byId.showcase_plus.forSale)
		Expect.equal(GamePassView.promptId(view, "night_patron"), 9001)
		Expect.equal(GamePassView.promptId(view, "wardrobe_plus"), nil)
		Expect.equal(GamePassView.promptId(view, "showcase_plus"), nil)
		Expect.equal(GamePassView.promptId(view, "nope"), nil)
		local shelf = GamePassView.shelf(view)
		Expect.equal(#shelf, 3, "showcase_plus is not shown")
		Expect.deepEqual(view.limits, { presets = 8, emoteSlots = 4, showcase = 3 })
		Expect.equal(#view.presets, 8)
		Expect.falsy(view.presets[3].locked)
		Expect.truthy(view.presets[4].locked == false, "unlocked by Wardrobe+")
	end,

	["the Hub view offers every configured pass with its own universe id"] = function()
		local hub = Fakes.platform({ role = "Hub", flags = { launchStore = true } })
		hub.join(1)
		local state = hub.request(1, "query.hub").data
		for _, entry in state.passes.passes do
			Expect.truthy(entry.forSale, entry.id)
			Expect.equal(
				entry.gamePassId,
				ProductIds.gamePass(0, (GamePassCatalog.get(entry.id) :: any).productKey),
				entry.id .. ": the prompt id is the universe's own"
			)
		end
		local book = GamePassBookView.build(state, false)
		Expect.equal(#book.rows, #GamePassCatalog.PASSES)
		Expect.falsy(book.loading)
		Expect.truthy(GamePassBookView.build({}, false).loading)
		Expect.equal(state.passes.limits.presets, 3)
		Expect.equal(state.locker.emotes ~= nil, true)
	end,

	["the Passes book lists passes for sale or owned, with GET only while a prompt may open"] = function()
		local p = profile()
		local view = GamePassView.build(p, { night_patron = true }, idOf, CATALOG)
		local book = GamePassBookView.build({ passes = view }, false)
		Expect.equal(#book.rows, 4)
		Expect.equal(book.rows[1].button, GamePassBookView.OWNED)
		Expect.falsy(book.rows[1].canGet)
		Expect.equal(book.rows[2].button, GamePassBookView.GET)
		Expect.truthy(book.rows[2].canGet)
		local waiting = GamePassBookView.build({ passes = view }, true)
		Expect.falsy(waiting.rows[2].canGet, "no second prompt while the server is confirming")
		Expect.equal(waiting.rows[2].button, GamePassBookView.WAITING)
		for _, row in book.rows do
			Expect.falsy(string.find(row.description, "$", 1, true), "no price text")
			Expect.truthy(#row.benefits > 0)
		end
		Expect.truthy(string.find(book.promise, "never change a match", 1, true))
		-- Presets: three chips and one line for the locked five; eight chips with Wardrobe+.
		local base = GamePassBookView.presets({ passes = view }, nil)
		Expect.equal(#base.chips, 3)
		Expect.equal(base.lockedLine, GamePassBookView.WARDROBE_LINE)
		local more = GamePassView.build(p, { wardrobe_plus = true }, idOf, CATALOG)
		local wide = GamePassBookView.presets({ passes = more }, nil)
		Expect.equal(#wide.chips, 8)
		Expect.equal(wide.lockedLine, nil)
		-- Showcase picker helper.
		Expect.deepEqual(GamePassBookView.toggled({ "c:a" }, "c:b", 3), { "c:a", "c:b" })
		Expect.deepEqual(GamePassBookView.toggled({ "c:a", "c:b" }, "c:a", 3), { "c:b" })
		Expect.equal(GamePassBookView.toggled({ "c:a", "c:b", "c:c" }, "c:d", 3), nil)
	end,

	-- ---- analytics -----------------------------------------------------------------------------

	["game pass analytics events carry the pass key only, and a client report is allowlisted"] = function()
		for _, name in { "gamepass_view", "gamepass_prompt", "gamepass_owned" } do
			Expect.deepEqual(
				AnalyticsEvents.validate(name, { userId = 1, kind = "night_patron" }),
				{}
			)
			Expect.truthy(
				#AnalyticsEvents.validate(name, { userId = 1 }) > 0,
				name .. " needs a kind"
			)
		end
		local hub = Fakes.platform({ role = "Hub" })
		hub.join(1)
		Expect.truthy(
			hub.request(1, "ux.report", { event = "gamepass_view", value = "night_patron" }).ok
		)
		hub.ctx.clock.advance(10)
		Expect.truthy(
			hub.request(1, "ux.report", { event = "gamepass_prompt", value = "wardrobe_plus" }).ok
		)
		Expect.equal(hub.ctx.analytics.count("gamepass_view"), 1)
		Expect.equal(hub.ctx.analytics.count("gamepass_prompt"), 1)
		-- Never an item id, a price or free text; a client cannot report ownership.
		Expect.falsy(
			hub.request(1, "ux.report", { event = "gamepass_view", value = "title_gravedigger" }).ok
		)
		Expect.falsy(
			hub.request(1, "ux.report", { event = "gamepass_owned", value = "night_patron" }).ok
		)
	end,

	-- ---- profile data ---------------------------------------------------------------------------

	["a profile saved before presets and the showcase loads additively, no version bump"] = function()
		Expect.equal(ProfileSchema.VERSION, ProfileMigrations.COUNT)
		local old: any = ProfileSchema.default()
		old.Store.Presets = nil
		old.Store.Showcase = nil
		old.Wallet.Coins = 321
		local loaded = ProfileMigrations.load(old)
		local reloaded: any = loaded.profile
		Expect.equal(loaded.migratedFrom, ProfileSchema.VERSION)
		Expect.equal(reloaded.Wallet.Coins, 321)
		Expect.deepEqual(reloaded.Store.Presets, {})
		Expect.deepEqual(reloaded.Store.Showcase, {})
		Expect.deepEqual(ProfileMigrations.shapeProblems(reloaded), {})
	end,

	["WEAR says where an outfit went when it belongs to another monster"] = function()
		local View = require(game:GetService("ReplicatedStorage").Shared.UX.GamePassBookView)
		local function name(id: string): string
			return string.upper(string.sub(id, 1, 1)) .. string.sub(id, 2)
		end
		local tone, text = View.appliedToast({ monster = "witch", skipped = 0 }, "ghost", name)
		Expect.equal(tone, "warning")
		Expect.equal(text, "Set on your Witch. Wear the Witch to show it.")
		Expect.deepEqual(
			{ View.appliedToast({ monster = "ghost", skipped = 0 }, "ghost", name) },
			{ "success", "Outfit worn" }
		)
		Expect.equal(
			select(2, View.appliedToast({ monster = "ghost", skipped = 2 }, "ghost", name)),
			"Worn, except pieces you no longer have"
		)
	end,

	["showcase names that clash say their kind; unique names stay as they are"] = function()
		local names = GamePassBookView.distinctNames({
			{ name = "Patron Mark", kind = "badge" },
			{ name = "Night Patron", kind = "title" },
			{ name = "Night Patron", kind = "nameplate" },
			{ name = "Night Patron Frame", kind = "banner" },
		})
		Expect.equal(names[1], "Patron Mark")
		Expect.equal(names[2], "Night Patron (title)")
		Expect.equal(names[3], "Night Patron (nameplate)")
		Expect.equal(names[4], "Night Patron Frame")
		Expect.equal(GamePassBookView.entryKind({ kind = "monster", id = "ghost" }), "monster")
		Expect.equal(
			GamePassBookView.entryKind({ kind = "cosmetic", id = "x", cosmeticKind = "title" }),
			"title"
		)
		Expect.equal(
			GamePassBookView.distinctNames({ { name = "Same" }, { name = "Same" } })[1],
			"Same"
		)
	end,
}
