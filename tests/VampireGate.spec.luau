--!strict
-- The Vampire is a DEV-ONLY pipeline-proof monster: complete data, invisible everywhere except an
-- unpublished Studio place that opts in (Flags/DevTestGate, production-test.project.json). These
-- specs run in the headless environment, where the gate is CLOSED, which is exactly the state of
-- every published place: the monster exists in the catalog but is in no roster, selection,
-- Locker, loadout or store.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)

local Shared = ReplicatedStorage.Shared
local Server = ServerScriptService.Server
local AttackCatalog = require(Shared.Catalog.AttackCatalog)
local CatalogValidation = require(Shared.Catalog.CatalogValidation)
local DevCommands = require(Server.Dev.DevCommands)
local DevTestGate = require(Shared.Flags.DevTestGate)
local DevVampireProfile = require(Server.Profile.DevVampireProfile)
local FeatureFlags = require(Shared.Flags.FeatureFlags)
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local LaunchCatalogPricing = require(Shared.Economy.LaunchCatalogPricing)
local Loadout = require(Shared.Catalog.Loadout)
local MonsterAudioCues = require(Shared.Audio.MonsterAudioCues)
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)
local MonsterRoster = require(Shared.Meta.MonsterRoster)
local MonsterStore = require(Shared.Meta.MonsterStore)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local SkinCatalog = require(Shared.Catalog.SkinCatalog)

local OPEN: DevTestGate.Request = { isStudio = true, gameId = 0, placeId = 0, attribute = true }

local function variant(change: { [string]: any }): DevTestGate.Request
	local request: { [string]: any } = table.clone(OPEN :: any)
	for key, value in change do
		request[key] = value
	end
	return request :: any
end

return {
	["the gate opens only in an unpublished Studio place that carries the opt-in"] = function()
		Expect.truthy(DevTestGate.allowed(OPEN))
		Expect.falsy(DevTestGate.allowed(variant({ isStudio = false })), "a live server")
		Expect.falsy(
			DevTestGate.allowed(variant({ gameId = 10770745836 })),
			"a published experience"
		)
		Expect.falsy(DevTestGate.allowed(variant({ placeId = 123456 })), "a published place")
		Expect.falsy(DevTestGate.allowed(variant({ attribute = false })), "no opt-in")
		Expect.falsy(
			DevTestGate.allowed(variant({ isStudio = false, gameId = 99, attribute = false }))
		)
	end,

	["gate matrix: live private-dev closed; Studio private-dev opens only with the attribute"] = function()
		local privateDev = "private-dev"
		local base: { [string]: any } = {
			isStudio = true,
			gameId = 10770745836,
			placeId = 79897567833540,
			attribute = true,
			environment = privateDev,
		}
		local function with(change: { [string]: any }): DevTestGate.Request
			local request = table.clone(base)
			for key, value in change do
				request[key] = value
			end
			return request :: any
		end
		Expect.truthy(DevTestGate.allowed(with({})), "Studio + private-dev + attribute")
		Expect.falsy(
			DevTestGate.allowed(with({ isStudio = false })),
			"live private-dev + attribute"
		)
		Expect.falsy(
			DevTestGate.allowed(with({ attribute = false })),
			"Studio private-dev, no opt-in"
		)
		Expect.falsy(
			DevTestGate.allowed(with({ environment = "production" })),
			"production environment"
		)
		Expect.falsy(
			DevTestGate.allowed(with({ environment = "other", gameId = 555, placeId = 7 })),
			"an unconfigured published place in Studio"
		)
		Expect.falsy(
			DevTestGate.allowed(with({ isStudio = false, environment = "production" })),
			"live production"
		)
		Expect.falsy(
			DevTestGate.allowed(with({ isStudio = false, attribute = false })),
			"live, nothing"
		)
		Expect.equal(DevTestGate.PRIVATE_DEV, "private-dev")
	end,

	["headless (and so every published place) the gate is closed"] = function()
		Expect.equal(DevTestGate.vampireTest(), false)
		Expect.equal(DevTestGate.open("vampireTest"), false)
		Expect.equal(DevTestGate.open("storePreview"), true, "other flags are not gated here")
		Expect.equal(DevTestGate.open(nil), true)
	end,

	["the feature flag defaults OFF and no override can turn it on"] = function()
		Expect.equal(FeatureFlags.DEFAULTS.vampireTest, false)
		Expect.equal(FeatureFlags.resolve({ vampireTest = true }).vampireTest, false, "a live doc")
		Expect.equal(FeatureFlags.resolve(nil).vampireTest, false)
		Expect.truthy(
			FeatureFlags.disabledSet(FeatureFlags.resolve({ vampireTest = true })).vampireTest
		)
	end,

	["the catalog has the Vampire as complete, consistent, gated data"] = function()
		local def = MonsterCatalog.get("vampire") :: MonsterCatalog.MonsterDef
		Expect.truthy(def ~= nil)
		Expect.equal(def.title, "The Velvet Flicker")
		Expect.equal(def.starterAttack, "bat_burst")
		Expect.equal(def.featureFlag, "vampireTest")
		Expect.equal(def.devOnly, true)
		Expect.equal(def.presentation.animationSet, "vampire")
		Expect.equal(def.presentation.skinBody, "SS_Vampire_Default_Body")
		Expect.truthy(def.presentation.carrierGlow ~= nil and def.presentation.carrierGlow < 1)
		local attack = AttackCatalog.get("bat_burst") :: AttackCatalog.AttackDef
		Expect.equal(attack.monster, "vampire")
		Expect.equal(attack.featureFlag, "vampireTest")
		local skin = SkinCatalog.get("vampire_default") :: SkinCatalog.SkinDef
		Expect.equal(skin.monster, "vampire")
		Expect.equal(skin.template, "SS_Vampire_Default_FBX")
		Expect.equal(skin.featureFlag, "vampireTest")
		local problems = CatalogValidation.problems()
		Expect.equal(#problems, 0, table.concat(problems, "; "))
	end,

	["with the gate closed the Vampire is in no roster, selection or loadout"] = function()
		for _, monster in MonsterCatalog.playable() do
			Expect.truthy(monster.id ~= "vampire")
		end
		Expect.equal(#MonsterCatalog.playable(), 4)
		Expect.falsy(MonsterCatalog.isPlayable("vampire"))
		Expect.equal(Loadout.defaultFor("vampire"), nil)
		Expect.equal(Loadout.monsterAvailable("vampire"), false)
		local request: Loadout.Loadout =
			{ monster = "vampire", attack = "bat_burst", skin = "vampire_default" }
		local ownsEverything: Loadout.Ownership = {
			attacks = {},
			skins = { vampire_default = true },
			monsters = { vampire = true },
		}
		Expect.equal(Loadout.check(request, ownsEverything), "monsterUnavailable")
		-- Even a player whose profile owns it falls back to a launch monster.
		local resolved = Loadout.resolve(request, nil, ownsEverything, nil)
		Expect.truthy(resolved ~= nil and resolved.monster ~= "vampire")
	end,

	["the teaser row and the launch four are untouched by the Vampire entry"] = function()
		local teasers = 0
		for _, monster in MonsterCatalog.all() do
			if monster.status == "comingSoon" then
				teasers += 1
			end
		end
		Expect.equal(teasers, 4)
		Expect.equal(MonsterCatalog.all()[1].id, "werewolf")
		Expect.equal(MonsterCatalog.all()[4].id, "skeleton")
	end,

	["the Vampire stays a 600-Coin Level-5 Coin monster, matching LaunchCatalog and the store rules"] = function()
		Expect.truthy(table.find(LaunchCatalogPricing.COIN_MONSTERS, "vampire") ~= nil)
		Expect.equal(LaunchCatalogPricing.MONSTER_COINS, 600)
		Expect.equal(LaunchCatalogPricing.STORE_MIN_LEVEL, 5)
		local entry = LaunchCatalog.DEFAULT.monsterById.vampire
		Expect.equal(entry.coins, 600)
		Expect.equal(entry.minLevel, 5)
		Expect.equal(entry.acquisition, "COINS")
		local function facts(level: number, coins: number)
			return { level = level, coins = coins, owned = {} :: { [string]: boolean } }
		end
		Expect.truthy(MonsterStore.canBuyMonster(facts(5, 600), "vampire"))
		local ok, why = MonsterStore.canBuyMonster(facts(4, 9999), "vampire")
		Expect.falsy(ok)
		Expect.equal(why, "LOCKED_UNTIL_GRADUATION")
		ok, why = MonsterStore.canBuyMonster(facts(5, 599), "vampire")
		Expect.equal(why, "INSUFFICIENT_COINS")
	end,

	["the store neither lists nor sells the Vampire while the gate is closed"] = function()
		local hub = Fakes.platform({ role = "Hub", flags = { launchStore = true } })
		local profile: any = hub.join(1, function(p)
			p.Wallet.Coins = 5000
			p.Progression.Level = 5
		end)
		local view = hub.request(1, "store.catalog", {}).data
		for _, monster in view.monsters do
			Expect.truthy(monster.id ~= "vampire", "monster list")
		end
		for _, item in view.items do
			Expect.truthy(item.monsterId ~= "vampire", item.id)
		end
		local buy =
			hub.request(1, "store.buyMonster", { requestId = "vamp-1", monsterId = "vampire" })
		Expect.falsy(buy.ok)
		Expect.equal(buy.code, "NOT_FOR_SALE")
		Expect.equal(profile.Wallet.Coins, 5000, "nothing was charged")
		Expect.falsy(profile.Inventory.Monsters.vampire)
	end,

	["the dev grant needs the open gate AND a Studio session-memory profile"] = function()
		local function deps(change: { [string]: any }): DevVampireProfile.Deps
			local profile: any = ProfileSchema.default()
			local d: { [string]: any } = {
				studio = true,
				gate = true,
				storeName = "memory",
				log = function() end,
				port = {
					get = function()
						return profile, false
					end,
					update = function(_userId: number, mutate: (any) -> any)
						mutate(profile)
						return true, nil
					end,
					commit = function()
						return true
					end,
				},
			}
			for key, value in change do
				d[key] = value
			end
			return d :: any
		end
		local open = deps({})
		Expect.equal(DevVampireProfile.refusal(open), nil)
		Expect.equal(DevVampireProfile.refusal(deps({ gate = false })), "gateClosed")
		Expect.equal(DevVampireProfile.refusal(deps({ studio = false })), "studioOnly")
		Expect.equal(
			DevVampireProfile.refusal(deps({ storeName = "datastore:Spookside/dev" })),
			"studioOnly"
		)

		local granted = DevVampireProfile.run(open, 7)
		Expect.truthy(granted.ok)
		Expect.equal(granted.code, "granted")
		local profile: any = open.port.get(7)
		Expect.truthy(profile.Inventory.Monsters.vampire)
		Expect.equal(profile.Roster.Unlocked.vampire, "dev")
		Expect.equal(DevVampireProfile.run(open, 7).code, "alreadyOwned")

		local closed = deps({ gate = false })
		local refused = DevVampireProfile.run(closed, 7)
		Expect.falsy(refused.ok)
		local untouched: any = closed.port.get(7)
		Expect.falsy(untouched.Inventory.Monsters.vampire, "a closed gate changes nothing")
	end,

	["/spk test-vampire-premium grants Curtain Call only through an open gate in memory"] = function()
		Expect.deepEqual(
			DevCommands.parse("/spk test-vampire-premium"),
			{ kind = "vampirePremium" }
		)
		local function deps(gate: boolean): DevVampireProfile.Deps
			local profile: any = ProfileSchema.default()
			return {
				studio = true,
				gate = gate,
				storeName = "memory",
				log = function() end,
				port = {
					get = function()
						return profile, false
					end,
					update = function(_userId: number, mutate: (any) -> any)
						mutate(profile)
						return true, nil
					end,
					commit = function()
						return true
					end,
				},
			} :: any
		end
		local open = deps(true)
		local granted = DevVampireProfile.runPremium(open, 9)
		Expect.truthy(granted.ok)
		local profile: any = open.port.get(9)
		Expect.truthy(profile.Inventory.Cosmetics.vampire_skin_premium)
		Expect.truthy(profile.Inventory.Monsters.vampire)
		local closed = deps(false)
		Expect.falsy(DevVampireProfile.runPremium(closed, 9).ok)
		local untouched: any = closed.port.get(9)
		Expect.falsy(
			untouched.Inventory.Cosmetics.vampire_skin_premium,
			"a closed gate changes nothing"
		)
	end,

	["/spk test-vampire parses; with arguments it is malformed"] = function()
		Expect.deepEqual(DevCommands.parse("/spk test-vampire"), { kind = "vampire" })
		Expect.equal(DevCommands.parse("/spk test-vampire 1400765970").kind, "help")
	end,

	["Bat Burst reuses an approved sound cue and the gap is documented, not silent"] = function()
		local beats = MonsterAudioCues.ability("vampire", function()
			return nil
		end)
		Expect.equal(#beats, 1)
		Expect.equal(beats[1].cue, "Ability_Werewolf")
		Expect.equal(beats[1].delay, 0)
	end,

	["an owned Vampire saved as the loadout is not shown equipped while the gate is closed"] = function()
		-- Studio found this: a dev profile that bought and equipped the Vampire, then played with
		-- the gate off, still showed it in the Locker detail and the Mastery shrine.
		local profile: any = ProfileSchema.default()
		profile.Roster.Unlocked.werewolf = "starter"
		profile.Inventory.Monsters.werewolf = true
		profile.Roster.Unlocked.vampire = "coins"
		profile.Inventory.Monsters.vampire = true
		profile.Loadout.Monster = "vampire"
		profile.Loadout.Attack = "bat_burst"
		profile.Loadout.Skin = "vampire_default"
		Expect.falsy(MonsterCatalog.isPlayable("vampire"))
		local view = MonsterRoster.view(profile)
		Expect.equal(view.equipped, nil)
		for _, entry in view.monsters do
			Expect.truthy(entry.id ~= "vampire", "the gated monster is not in the roster view")
		end
	end,
}
