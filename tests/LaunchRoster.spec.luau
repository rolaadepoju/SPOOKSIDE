--!strict
-- The ten-monster launch roster in the DEFAULT production build (2026-10-18). The four starters
-- unlock by level in the Yard (unchanged); the six Coin monsters (Vampire, Mummy, Patchwork,
-- Scarecrow, Gargoyle, Slime) are live everywhere, sold for 600 Coins each from Level 5 in the
-- Hub, and every surface keys off the catalog: roster, Monster Select, Locker, loadout, store,
-- presentation, Mastery and saved ids. These specs run with every DEV test gate CLOSED (the state
-- of every published place), so nothing here leans on a gate. The gates now guard only the Studio
-- /spk grant shortcuts, which are covered last.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Presentation = game:GetService("StarterPlayer").StarterPlayerScripts.Client.Presentation
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)

local Shared = ReplicatedStorage.Shared
local Server = ServerScriptService.Server
local AttackCatalog = require(Shared.Catalog.AttackCatalog)
local Attacks = require(Shared.Gameplay.Attacks)
local CatalogValidation = require(Shared.Catalog.CatalogValidation)
local DevCommands = require(Server.Dev.DevCommands)
local DevLaunchMonsterProfile = require(Server.Profile.DevLaunchMonsterProfile)
local DevTestGate = require(Shared.Flags.DevTestGate)
local DevVampireProfile = require(Server.Profile.DevVampireProfile)
local FeatureFlags = require(Shared.Flags.FeatureFlags)
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local LaunchCatalogPricing = require(Shared.Economy.LaunchCatalogPricing)
local Loadout = require(Shared.Catalog.Loadout)
local MonsterAudioCues = require(Shared.Audio.MonsterAudioCues)
local SoundRegistry = require(Shared.Audio.SoundRegistry)
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)
local MonsterMastery = require(Shared.Meta.MonsterMastery)
local MonsterRoster = require(Shared.Meta.MonsterRoster)
local MonsterSelectView = require(Shared.UX.MonsterSelectView)
local MonsterStore = require(Shared.Meta.MonsterStore)
local PresentationRegistry = require(Presentation.PresentationRegistry)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local RosterUnlockConfig = require(Shared.Economy.RosterUnlockConfig)
local SkinCatalog = require(Shared.Catalog.SkinCatalog)

local STARTERS = { "werewolf", "witch", "ghost", "skeleton" }
local COIN = { "vampire", "mummy", "patchwork", "slime", "scarecrow", "gargoyle" }
local ABILITY: { [string]: { id: string, behavior: string } } = {
	vampire = { id = "bat_burst", behavior = "BatBurst" },
	mummy = { id = "tangle_wrap", behavior = "TangleWrap" },
	patchwork = { id = "static_slam", behavior = "StaticSlam" },
	slime = { id = "sludge_slide", behavior = "SludgeSlide" },
	scarecrow = { id = "crow_scatter", behavior = "CrowScatter" },
	gargoyle = { id = "stone_drop", behavior = "StoneDrop" },
}
local GATE_FLAGS = { "vampireTest", "mummyTest", "launchMonsterTest" }

local function hubWith(coins: number, level: number): (any, any)
	local hub = Fakes.platform({ role = "Hub", flags = { launchStore = true } })
	local profile: any = hub.join(1, function(p)
		p.Wallet.Coins = coins
		p.Progression.Level = level
	end)
	return hub, profile
end

local function storeEntry(hub: any, id: string): any
	for _, monster in hub.request(1, "store.catalog", {}).data.monsters do
		if monster.id == id then
			return monster
		end
	end
	return nil
end

local function memoryDeps(gate: boolean): any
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
	}
end

return {
	["every DEV test gate is closed here, and still no launch monster is hidden"] = function()
		Expect.equal(DevTestGate.vampireTest(), false)
		Expect.equal(DevTestGate.mummyTest(), false)
		Expect.equal(DevTestGate.launchMonsterTest(), false)
		local playable = MonsterCatalog.playable()
		Expect.equal(#playable, 10)
		for index, id in STARTERS do
			Expect.equal(playable[index].id, id, "the starters keep their places")
		end
		for _, id in COIN do
			Expect.truthy(MonsterCatalog.isPlayable(id), id)
		end
	end,

	["no catalog entry carries a DEV gate or devOnly any more"] = function()
		for _, def in MonsterCatalog.all() do
			Expect.falsy(def.devOnly, def.id)
			Expect.falsy(table.find(GATE_FLAGS, def.featureFlag or ""), def.id)
		end
		for _, def in AttackCatalog.all() do
			Expect.falsy(table.find(GATE_FLAGS, def.featureFlag or ""), def.id)
			Expect.equal(def.status, "live", def.id)
		end
		for _, def in SkinCatalog.all() do
			Expect.falsy(table.find(GATE_FLAGS, def.featureFlag or ""), def.id)
		end
		local problems = CatalogValidation.problems()
		Expect.equal(#problems, 0, table.concat(problems, "; "))
		Expect.equal(#Attacks.missingBehaviors(), 0)
	end,

	["each Coin monster is complete data: real ability, default skin, presentation, Mastery"] = function()
		for _, id in COIN do
			local def = MonsterCatalog.get(id) :: MonsterCatalog.MonsterDef
			Expect.equal(def.status, "live", id)
			local ability = ABILITY[id]
			Expect.equal(def.starterAttack, ability.id, id)
			Expect.deepEqual(def.attacks, { ability.id }, id)
			local attack = AttackCatalog.get(ability.id) :: AttackCatalog.AttackDef
			Expect.equal(attack.behavior, ability.behavior, id)
			Expect.equal(attack.monster, id, id)
			Expect.truthy(Attacks.behavior(ability.behavior) ~= nil, id)
			Expect.truthy(AttackCatalog.number(attack, "COOLDOWN") >= 6, id .. " has a cooldown")
			local skin = SkinCatalog.get(def.defaultSkin :: string) :: SkinCatalog.SkinDef
			Expect.equal(skin.monster, id, id)
			local template = "SS_" .. def.displayName .. "_Default_FBX"
			Expect.equal(skin.template, template, id)
			Expect.equal(def.presentation.animationSet, id, id)
			Expect.equal(PresentationRegistry.keyFor(id), id, id)
			Expect.equal(PresentationRegistry.templateFor(id, nil, nil), template, id)
			Expect.equal(def.masteryTrack, id, id)
			Expect.truthy(MonsterMastery.hasTrack(id), id)
		end
	end,

	["the starters and the Yard unlock path are untouched: they are never sold"] = function()
		Expect.deepEqual(RosterUnlockConfig.LAUNCH, STARTERS)
		Expect.deepEqual(MonsterRoster.launch(), STARTERS)
		for _, id in COIN do
			Expect.falsy(MonsterRoster.isLaunch(id), id .. " is not a Yard unlock")
		end
		for _, id in STARTERS do
			Expect.falsy(table.find(LaunchCatalogPricing.COIN_MONSTERS, id), id)
		end
	end,

	["the six Coin monsters cost the canonical 600 Coins from Level 5"] = function()
		Expect.equal(LaunchCatalogPricing.MONSTER_COINS, 600)
		Expect.equal(LaunchCatalogPricing.STATUS.MONSTER_COINS, "LOCKED")
		Expect.equal(LaunchCatalogPricing.STORE_MIN_LEVEL, 5)
		local sold = table.clone(LaunchCatalogPricing.COIN_MONSTERS)
		table.sort(sold)
		local expected = table.clone(COIN)
		table.sort(expected)
		Expect.deepEqual(sold, expected)
		for _, id in COIN do
			local entry = LaunchCatalog.DEFAULT.monsterById[id]
			Expect.equal(entry.coins, 600, id)
			Expect.equal(entry.minLevel, 5, id)
			Expect.equal(entry.acquisition, "COINS", id)
			local facts = { level = 5, coins = 600, owned = {} :: { [string]: boolean } }
			Expect.truthy(MonsterStore.canBuyMonster(facts, id), id)
			local ok, why = MonsterStore.canBuyMonster(
				{ level = 4, coins = 9999, owned = {} :: { [string]: boolean } },
				id
			)
			Expect.falsy(ok)
			Expect.equal(why, "LOCKED_UNTIL_GRADUATION", id)
		end
	end,

	["the Hub store lists all six at 600 / Level 5 and sells each exactly once"] = function()
		local hub, profile = hubWith(600 * #COIN, 5)
		for _, id in COIN do
			local entry = storeEntry(hub, id)
			Expect.truthy(entry ~= nil, id .. " listed")
			Expect.equal(entry.coins, 600, id)
			Expect.equal(entry.minLevel, 5, id)
			Expect.truthy(entry.canBuy, id)
		end
		for _, id in STARTERS do
			local entry = storeEntry(hub, id)
			Expect.truthy(entry == nil or entry.coins == nil, id .. " is never priced")
		end
		for _, id in COIN do
			local bought =
				hub.request(1, "store.buyMonster", { requestId = "buy-" .. id, monsterId = id })
			Expect.truthy(bought.ok, id .. " " .. tostring(bought.code))
			Expect.equal(profile.Inventory.Monsters[id], true, id)
		end
		Expect.equal(profile.Wallet.Coins, 0, "6 x 600 exactly")
		local again =
			hub.request(1, "store.buyMonster", { requestId = "buy-again", monsterId = "slime" })
		Expect.falsy(again.ok)
		Expect.equal(profile.Wallet.Coins, 0, "never charged twice")
	end,

	["a bought Coin monster equips in the Locker, the Hub body wears it, and the roster shows it"] = function()
		for _, id in COIN do
			local hub, profile = hubWith(600, 5)
			local request = { monster = id, attack = ABILITY[id].id, skin = id .. "_default" }
			local early = hub.request(1, "loadout.save", request)
			Expect.falsy(early.ok, id)
			Expect.equal(early.code, "MONSTER_NOT_OWNED", id)
			Expect.truthy(
				hub.request(1, "store.buyMonster", { requestId = "eq-" .. id, monsterId = id }).ok,
				id
			)
			local saved = hub.request(1, "loadout.save", request)
			Expect.truthy(saved.ok, id .. " " .. tostring(saved.code))
			Expect.equal(profile.Loadout.Monster, id)
			Expect.equal(profile.Loadout.Attack, ABILITY[id].id)
			Expect.deepEqual(
				hub.ctx.bodies.worn,
				{ { userId = 1, monster = id, skin = id .. "_default" } },
				id
			)
			local state = hub.request(1, "query.hub").data
			Expect.equal(state.locker.roster.equipped, id, id)
		end
	end,

	["Monster Select: a deliberate pick of an owned Coin monster; unowned ones stay locked"] = function()
		for _, id in COIN do
			local selection =
				MonsterSelectView.newSelection({ werewolf = true, [id] = true }, "werewolf")
			MonsterSelectView.preview(selection, id)
			Expect.equal(selection.selected, "werewolf", "a preview never selects")
			Expect.truthy(MonsterSelectView.select(selection, id), id)
			Expect.equal(MonsterSelectView.ready(selection), id)
			local locked = MonsterSelectView.newSelection({ werewolf = true }, "werewolf")
			local changed, why = MonsterSelectView.select(locked, id)
			Expect.falsy(changed)
			Expect.equal(why, "locked", id .. " unowned")
		end
	end,

	["persistence: a saved Coin-monster loadout is valid and resolves to itself"] = function()
		for _, id in COIN do
			local request: Loadout.Loadout =
				{ monster = id, attack = ABILITY[id].id, skin = id .. "_default" }
			local owned: Loadout.Ownership = {
				attacks = {},
				skins = { [id .. "_default"] = true },
				monsters = { [id] = true },
			}
			Expect.equal(Loadout.check(request, owned), nil, id)
			local resolved = Loadout.resolve(request, nil, owned, nil) :: Loadout.Loadout
			Expect.equal(resolved.monster, id, id)
			Expect.deepEqual(Loadout.defaultFor(id), request, id)
			local profile: any = ProfileSchema.default()
			profile.Inventory.Monsters[id] = true
			profile.Roster.Unlocked[id] = "coins"
			profile.Loadout.Monster = id
			Expect.equal(MonsterRoster.view(profile).equipped, id, id)
		end
	end,

	["Bat Burst plays its own cue once uploaded and the approved air rush until then, never silent"] = function()
		local beats = MonsterAudioCues.ability("vampire", function()
			return nil
		end)
		Expect.equal(#beats, 1)
		Expect.equal(
			beats[1].cue,
			if SoundRegistry.silent("Ability_Vampire")
				then "Ability_Werewolf"
				else "Ability_Vampire"
		)
		Expect.falsy(SoundRegistry.silent(beats[1].cue))
	end,

	["the DEV gate rule still guards the /spk shortcuts: Studio + unpublished/private-dev + opt-in"] = function()
		local open: DevTestGate.Request =
			{ isStudio = true, gameId = 0, placeId = 0, attribute = true }
		Expect.truthy(DevTestGate.allowed(open))
		local function variant(change: { [string]: any }): DevTestGate.Request
			local request: { [string]: any } = table.clone(open :: any)
			for key, value in change do
				request[key] = value
			end
			return request :: any
		end
		Expect.falsy(DevTestGate.allowed(variant({ isStudio = false })), "a live server")
		Expect.falsy(DevTestGate.allowed(variant({ gameId = 10770745836 })), "published")
		Expect.falsy(DevTestGate.allowed(variant({ attribute = false })), "no opt-in")
		Expect.truthy(
			DevTestGate.allowed(variant({ gameId = 5, placeId = 6, environment = "private-dev" })),
			"Studio private-dev"
		)
		for _, flag in GATE_FLAGS do
			Expect.equal(FeatureFlags.DEFAULTS[flag], false, flag)
			Expect.equal(FeatureFlags.resolve({ [flag] = true })[flag], false, flag .. " live doc")
		end
	end,

	["/spk test-vampire and test-vampire-premium need the open gate and a memory profile"] = function()
		Expect.deepEqual(DevCommands.parse("/spk test-vampire"), { kind = "vampire" })
		Expect.equal(DevCommands.parse("/spk test-vampire 1").kind, "help")
		Expect.equal(DevVampireProfile.refusal(memoryDeps(false)), "gateClosed")
		local studioOnly = memoryDeps(true)
		studioOnly.storeName = "datastore:Spookside/dev"
		Expect.equal(DevVampireProfile.refusal(studioOnly), "studioOnly")
		local open = memoryDeps(true)
		Expect.equal(DevVampireProfile.run(open, 7).code, "granted")
		local profile: any = open.port.get(7)
		Expect.truthy(profile.Inventory.Monsters.vampire)
		Expect.equal(profile.Roster.Unlocked.vampire, "dev")
		Expect.equal(DevVampireProfile.run(open, 7).code, "alreadyOwned")
		local closed = memoryDeps(false)
		Expect.falsy(DevVampireProfile.run(closed, 7).ok)
		Expect.falsy((closed.port.get(7) :: any).Inventory.Monsters.vampire, "nothing changed")
		local premium = memoryDeps(true)
		Expect.truthy(DevVampireProfile.runPremium(premium, 9).ok)
		Expect.truthy((premium.port.get(9) :: any).Inventory.Cosmetics.vampire_skin_premium)
		Expect.falsy(DevVampireProfile.runPremium(memoryDeps(false), 9).ok)
	end,

	["/spk test-launch-monsters grants the five other Coin monsters behind the same refusals"] = function()
		Expect.deepEqual(
			DevCommands.parse("/spk test-launch-monsters"),
			{ kind = "launchMonsters" }
		)
		Expect.equal(DevCommands.parse("/spk test-launch-monsters 1").kind, "help")
		Expect.equal(DevLaunchMonsterProfile.gate(), false, "headless gate is closed")
		local granted = DevLaunchMonsterProfile.monsters()
		Expect.equal(#granted, 5)
		for _, id in COIN do
			Expect.equal(table.find(granted, id) ~= nil, id ~= "vampire", id)
		end
		Expect.equal(DevLaunchMonsterProfile.refusal(memoryDeps(false)), "gateClosed")
		local open = memoryDeps(true)
		local result = DevLaunchMonsterProfile.run(open, 7)
		Expect.truthy(result.ok)
		Expect.equal(result.code, "granted")
		local profile: any = open.port.get(7)
		for _, id in granted do
			Expect.truthy(profile.Inventory.Monsters[id], id)
			Expect.equal(profile.Roster.Unlocked[id], "dev", id)
		end
		Expect.falsy(profile.Inventory.Monsters.vampire, "the Vampire keeps its own command")
		Expect.equal(DevLaunchMonsterProfile.run(open, 7).code, "alreadyOwned")
		local closed = memoryDeps(false)
		Expect.falsy(DevLaunchMonsterProfile.run(closed, 7).ok)
		Expect.falsy((closed.port.get(7) :: any).Inventory.Monsters.patchwork, "nothing changed")
	end,
}
