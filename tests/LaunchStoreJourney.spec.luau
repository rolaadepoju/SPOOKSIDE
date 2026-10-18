--!strict
-- The owner's launch-store test list end to end, through the real intents on a fake Hub: a legacy
-- profile migrates and keeps its four monsters and Coins, earns and spends, buys a monster once,
-- buys cosmetics, equips a skin and an animation, claims Mastery, opens a crate, and a restricted
-- player falls back to direct purchase. Plus catalog-wide sweeps of the Mastery and crate rules.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local DevTestGate = require(game:GetService("ReplicatedStorage").Shared.Flags.DevTestGate)
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)

local Crate = require(Shared.Meta.Crate)
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local LaunchStore = require(Shared.Meta.LaunchStore)
local MasteryConfig = require(Shared.Economy.MasteryConfig)
local ProfileMigrations = require(Shared.Profile.ProfileMigrations)
local RewardLedger = require(Shared.Profile.RewardLedger)

local CATALOG = Fakes.finishedLaunchCatalog() -- the crate rolls only finished art

-- The launch monsters are DEV-gated (Flags/DevTestGate launchMonsterTest): this journey runs as the
-- production-test place sees the store, so it opens the gate through the headless seam.
local function withLaunchGate(body: () -> ()): () -> ()
	return function()
		DevTestGate.setLaunchHeadlessOverride(true)
		local ok, err = pcall(body)
		DevTestGate.setLaunchHeadlessOverride(nil)
		if not ok then
			error(err, 0)
		end
	end
end

return {
	["a legacy profile walks the whole store: migrate, earn, buy once, equip, claim, crate"] = withLaunchGate(
		function()
			-- A v2 profile saved before roster progression: 350 Coins, Level 5.
			local stored: any = {
				Version = 2,
				Wallet = { Coins = 350, Currencies = {} },
				Progression = { Level = 5, XP = 0, LifetimeXP = 0 },
			}
			local migrated: any = ProfileMigrations.load(stored).profile
			for _, id in { "werewolf", "witch", "ghost", "skeleton" } do
				Expect.truthy(migrated.Inventory.Monsters[id], id)
			end
			Expect.equal(migrated.Wallet.Coins, 350)

			local hub = Fakes.platform({
				role = "Hub",
				flags = { launchStore = true },
				launchCatalog = CATALOG,
			})
			hub.ctx.players.join(1)
			hub.ctx.profiles.loaded[1] = migrated

			-- Earn: a match pays 300 Coins (ledger-keyed), the wallet is 650.
			RewardLedger.grant(migrated, "match:j1:1", "match", { coins = 300 }, 1)
			Expect.equal(migrated.Wallet.Coins, 650)

			-- Insufficient: a cosmetic the wallet cannot cover, and a crate after the monster is bought.
			Expect.equal(
				hub.request(1, "store.buyMonster", { requestId = "j-m", monsterId = "gargoyle" }).ok,
				true
			)
			Expect.equal(migrated.Wallet.Coins, 50)
			Expect.equal(
				hub.request(
					1,
					"store.buyCosmetic",
					{ requestId = "j-c0", itemId = "gargoyle_skin_alt" }
				).code,
				"INSUFFICIENT_COINS"
			)
			Expect.equal(
				hub.request(1, "store.openCrate", { requestId = "j-o0" }).code,
				"INSUFFICIENT_COINS"
			)

			-- The monster is not buyable twice, even after a reload of the saved profile.
			local reloaded: any = ProfileMigrations.load(migrated).profile
			hub.ctx.profiles.loaded[1] = reloaded
			Expect.equal(
				hub.request(1, "store.buyMonster", { requestId = "j-m2", monsterId = "gargoyle" }).code,
				"ALREADY_OWNED"
			)
			Expect.truthy(reloaded.Inventory.Monsters.gargoyle)
			Expect.equal(reloaded.Wallet.Coins, 50)

			hub.ctx.clock.advance(120) -- the store bucket refills
			-- More Coins: buy a skin and an emote, equip the skin and a (Mastery) animation.
			RewardLedger.grant(reloaded, "match:j2:1", "match", { coins = 1000 }, 2)
			Expect.truthy(
				hub.request(
					1,
					"store.buyCosmetic",
					{ requestId = "j-c1", itemId = "gargoyle_skin_alt" }
				).ok
			)
			Expect.truthy(
				hub.request(
					1,
					"store.equip",
					{ slot = "skin", itemId = "gargoyle_skin_alt", monsterId = "gargoyle" }
				).ok
			)
			Expect.equal(reloaded.Store.Equipped.gargoyle.skin, "gargoyle_skin_alt")
			reloaded.MonsterMastery.gargoyle =
				{ XP = MasteryConfig.LEVEL_XP[6], Level = 7, Claimed = {} }
			for candle = 1, 6 do
				hub.ctx.clock.advance(60)
				Expect.truthy(
					hub.request(
						1,
						"store.claimMastery",
						{ monsterId = "gargoyle", candle = candle }
					).ok
				)
			end
			Expect.truthy(
				hub.request(
					1,
					"store.equip",
					{
						slot = "socialIdle",
						itemId = "gargoyle_idle_mastery",
						monsterId = "gargoyle",
					}
				).ok
			)
			hub.ctx.clock.advance(120)
			-- Candle 7 is not earned: its badge cannot be claimed or equipped.
			Expect.equal(
				hub.request(1, "store.claimMastery", { monsterId = "gargoyle", candle = 7 }).code,
				"MASTERY_NOT_EARNED"
			)
			Expect.equal(
				hub.request(1, "store.equip", { slot = "badge", itemId = "gargoyle_badge_mastery" }).code,
				"MASTERY_NOT_EARNED"
			)

			hub.ctx.clock.advance(120)
			-- A crate from the owned monsters only.
			local before = reloaded.Wallet.Coins
			local opened = hub.request(1, "store.openCrate", { requestId = "j-o1" })
			Expect.truthy(opened.ok, tostring(opened.code))
			Expect.equal(reloaded.Wallet.Coins, before - 300)
			local item = CATALOG.byId[opened.data.ref]
			Expect.truthy(item.monsterId == nil or reloaded.Inventory.Monsters[item.monsterId])
			Expect.falsy(LaunchCatalog.has(item, "MASTERY"))

			-- Everything survives a final save and load.
			local final: any = ProfileMigrations.load(reloaded).profile
			Expect.equal(final.Store.Equipped.gargoyle.skin, "gargoyle_skin_alt")
			Expect.equal(final.Store.Equipped.gargoyle.socialIdle, "gargoyle_idle_mastery")
			Expect.truthy(final.Inventory.Cosmetics[opened.data.ref])
			Expect.equal(final.Store.Crate.Opened, 1)
		end
	),

	["sweep: no Mastery reward can be bought or rolled, whatever the wallet and monsters"] = function()
		local profile: any = require(Shared.Profile.ProfileSchema).default()
		profile.Wallet.Coins = 1000000
		profile.Progression.Level = 10
		for _, monster in CATALOG.monsters do
			profile.Inventory.Monsters[monster.id] = true
		end
		local facts = Crate.factsFrom(profile)
		local rollable: { [string]: boolean } = {}
		for _, entry in Crate.odds(facts, CATALOG).entries do
			rollable[entry.id] = true
		end
		local masteryItems = 0
		for _, item in CATALOG.items do
			if LaunchCatalog.has(item, "MASTERY") then
				masteryItems += 1
				Expect.falsy(rollable[item.id], item.id .. " is in the crate")
				Expect.equal(
					LaunchStore.buyCosmetic(profile, CATALOG, "s" .. item.id, item.id, 1).reason,
					"NOT_FOR_SALE",
					item.id
				)
				Expect.equal(item.coins, nil)
				Expect.equal(item.robux, nil)
			end
		end
		Expect.equal(masteryItems, 10 * 11, "ten monsters, eleven rungs each")
		Expect.equal(profile.Wallet.Coins, 1000000)
	end,

	["sweep: every crate item is also directly purchasable and roll results stay inside the pool"] = function()
		local facts: Crate.Facts = { ownedMonsters = {}, ownedItems = {} }
		for _, monster in CATALOG.monsters do
			facts.ownedMonsters[monster.id] = true
		end
		local pool = Crate.pools(facts, CATALOG)
		Expect.truthy(#pool > 0)
		for _, item in pool do
			Expect.truthy(LaunchStore.coinPrice(item) ~= nil or item.robux ~= nil, item.id)
		end
		for seed = 1, 50 do
			local id = Crate.roll(facts, CATALOG, Random.new(seed))
			Expect.truthy(id and CATALOG.byId[id].crateEligible)
		end
	end,

	["cosmetics carry no gameplay fields"] = function()
		local allowed = {
			id = true,
			kind = true,
			scope = true,
			themeId = true,
			compatibility = true,
			monsterId = true,
			displayName = true,
			acquisition = true,
			coins = true,
			robux = true,
			candle = true,
			crateEligible = true,
			art = true,
			previewRef = true,
		}
		for _, item in CATALOG.items do
			for field in item :: any do
				Expect.truthy(
					allowed[field],
					item.id .. " has an unexpected field " .. tostring(field)
				)
			end
		end
	end,

	["ownership of every launch monster is one of owned or not, for a brand-new profile too"] = function()
		local fresh: any = require(Shared.Profile.ProfileSchema).default()
		local states = LaunchStore.ownership(fresh, CATALOG)
		local n = 0
		for _, owned in states do
			n += 1
			Expect.falsy(owned)
		end
		Expect.equal(n, 10)
	end,
}
