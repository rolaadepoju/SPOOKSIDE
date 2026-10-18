--!strict
-- The launch monsters wired for the production-test place (Patchwork first; Slime, Scarecrow,
-- Gargoyle join the same table). One shared DEV gate, `launchMonsterTest` (Flags/DevTestGate):
-- CLOSED (every published place and these headless specs) they are in no roster, selection, Locker,
-- loadout or store; OPEN (headless seam only) they are playable with their own skin and clip set.
-- Their abilities are PROPOSED, NOT implemented: the starter attack is a DEV / ANIMATION PREVIEW
-- row with no gameplay.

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
local FeatureFlags = require(Shared.Flags.FeatureFlags)
local Loadout = require(Shared.Catalog.Loadout)
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)
local MonsterRoster = require(Shared.Meta.MonsterRoster)
local MonsterSelectView = require(Shared.UX.MonsterSelectView)
local PresentationRegistry = require(Presentation.PresentationRegistry)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local SkinCatalog = require(Shared.Catalog.SkinCatalog)

local LAUNCH = DevTestGate.LAUNCH_FLAG

-- Runs `body` with the launch-monster gate open (headless seam), always closing it again.
local function gateOpen(body: () -> ())
	DevTestGate.setLaunchHeadlessOverride(true)
	local ok, err = pcall(body)
	DevTestGate.setLaunchHeadlessOverride(nil)
	if not ok then
		error(err, 0)
	end
end

local function hubWith(coins: number, level: number): (any, any)
	local hub = Fakes.platform({ role = "Hub", flags = { launchStore = true } })
	local profile: any = hub.join(1, function(p)
		p.Wallet.Coins = coins
		p.Progression.Level = level
	end)
	return hub, profile
end

-- The monsters on the launch gate; the cases below hold for every one that exists.
local function wired(): { MonsterCatalog.MonsterDef }
	local list = {}
	for _, def in MonsterCatalog.all() do
		if def.featureFlag == LAUNCH then
			table.insert(list, def)
		end
	end
	return list
end

return {
	["the launch gate is closed headless and by every flag route"] = function()
		Expect.equal(DevTestGate.launchMonsterTest(), false)
		Expect.equal(DevTestGate.open(LAUNCH), false)
		Expect.equal(FeatureFlags.DEFAULTS.launchMonsterTest, false)
		Expect.equal(FeatureFlags.resolve({ launchMonsterTest = true }).launchMonsterTest, false)
		Expect.equal(FeatureFlags.resolve(nil).launchMonsterTest, false)
		Expect.truthy(
			FeatureFlags.disabledSet(FeatureFlags.resolve({ launchMonsterTest = true })).launchMonsterTest
		)
		-- Its own opt-in attribute: neither the Vampire's nor the Mummy's opens it.
		Expect.equal(DevTestGate.LAUNCH_ATTRIBUTE, "SS_LaunchMonsterTest")
		Expect.truthy(DevTestGate.LAUNCH_ATTRIBUTE ~= DevTestGate.VAMPIRE_ATTRIBUTE)
		Expect.truthy(DevTestGate.LAUNCH_ATTRIBUTE ~= DevTestGate.MUMMY_ATTRIBUTE)
		-- The open rule is the Vampire's: Studio + unpublished (or private-dev) + the attribute.
		Expect.truthy(
			DevTestGate.allowed({ isStudio = true, gameId = 0, placeId = 0, attribute = true })
		)
		Expect.falsy(
			DevTestGate.allowed({ isStudio = false, gameId = 0, placeId = 0, attribute = true })
		)
		Expect.falsy(
			DevTestGate.allowed({ isStudio = true, gameId = 0, placeId = 0, attribute = false })
		)
	end,

	["the seam opens the gate only while a spec holds it and cannot leak"] = function()
		gateOpen(function()
			Expect.equal(DevTestGate.launchMonsterTest(), true)
			Expect.equal(DevTestGate.open(LAUNCH), true)
			Expect.equal(FeatureFlags.resolve({}).launchMonsterTest, true)
			Expect.equal(DevTestGate.vampireTest(), false, "the Vampire gate is separate")
			Expect.equal(DevTestGate.mummyTest(), false, "the Mummy gate is separate")
		end)
		Expect.equal(DevTestGate.launchMonsterTest(), false, "closed again")
	end,

	["Patchwork is complete, consistent, gated catalog data"] = function()
		local def = MonsterCatalog.get("patchwork") :: MonsterCatalog.MonsterDef
		Expect.truthy(def ~= nil)
		Expect.equal(def.title, "Old Stitch")
		Expect.equal(def.featureFlag, LAUNCH)
		Expect.equal(def.devOnly, true)
		Expect.equal(def.status, "live")
		Expect.equal(def.starterAttack, "static_slam_preview")
		Expect.equal(def.defaultSkin, "patchwork_default")
		Expect.equal(def.presentation.animationSet, "patchwork")
		Expect.equal(def.presentation.skinBody, "SS_Patchwork_Default_Body")
		Expect.truthy(def.presentation.carrierGlow ~= nil and def.presentation.carrierGlow <= 1)
		local skin = SkinCatalog.get("patchwork_default") :: SkinCatalog.SkinDef
		Expect.equal(skin.monster, "patchwork")
		Expect.equal(skin.template, "SS_Patchwork_Default_FBX")
		Expect.equal(skin.featureFlag, LAUNCH)
		local attack = AttackCatalog.get("static_slam_preview") :: AttackCatalog.AttackDef
		Expect.equal(attack.monster, "patchwork")
		Expect.equal(attack.featureFlag, LAUNCH)
		local problems = CatalogValidation.problems()
		Expect.equal(#problems, 0, table.concat(problems, "; "))
		Expect.equal(#Attacks.missingBehaviors(), 0)
	end,

	["every launch-gated entry is devOnly and flagged on all three catalogs"] = function()
		Expect.truthy(#wired() >= 1)
		for _, def in wired() do
			Expect.equal(def.devOnly, true, def.id)
			local skin = SkinCatalog.get(def.defaultSkin :: string) :: SkinCatalog.SkinDef
			Expect.equal(skin.featureFlag, LAUNCH, def.id .. " skin")
			local attack = AttackCatalog.get(def.starterAttack :: string) :: AttackCatalog.AttackDef
			Expect.equal(attack.featureFlag, LAUNCH, def.id .. " attack")
			Expect.truthy(def.presentation.animationSet ~= nil, def.id)
		end
	end,

	["gate CLOSED: the launch monsters are in no roster, selection or loadout"] = function()
		for _, monster in MonsterCatalog.playable() do
			Expect.truthy(monster.featureFlag ~= LAUNCH, monster.id)
		end
		Expect.equal(#MonsterCatalog.playable(), 4)
		for _, def in wired() do
			Expect.falsy(MonsterCatalog.isPlayable(def.id), def.id)
			Expect.equal(Loadout.defaultFor(def.id), nil, def.id)
			Expect.equal(Loadout.monsterAvailable(def.id), false, def.id)
			local request: Loadout.Loadout = {
				monster = def.id,
				attack = def.starterAttack :: string,
				skin = def.defaultSkin :: string,
			}
			local ownsEverything: Loadout.Ownership = {
				attacks = {},
				skins = { [def.defaultSkin :: string] = true },
				monsters = { [def.id] = true },
			}
			Expect.equal(Loadout.check(request, ownsEverything), "monsterUnavailable", def.id)
			local resolved = Loadout.resolve(request, nil, ownsEverything, nil)
			Expect.truthy(resolved ~= nil and resolved.monster ~= def.id, def.id)
		end
		local selection = MonsterSelectView.newSelection({ werewolf = true, patchwork = true }, nil)
		local changed, why = MonsterSelectView.select(selection, "patchwork")
		Expect.falsy(changed)
		Expect.equal(why, "unknown")
		-- The original four live monsters keep their places.
		Expect.equal(MonsterCatalog.all()[1].id, "werewolf")
		Expect.equal(MonsterCatalog.all()[4].id, "skeleton")
	end,

	["gate CLOSED: the store neither lists nor sells a launch monster"] = function()
		local hub, profile = hubWith(5000, 5)
		local view = hub.request(1, "store.catalog", {}).data
		for _, monster in view.monsters do
			Expect.truthy(monster.id ~= "patchwork", "monster list")
		end
		local buy =
			hub.request(1, "store.buyMonster", { requestId = "pw-closed", monsterId = "patchwork" })
		Expect.falsy(buy.ok)
		Expect.equal(buy.code, "NOT_FOR_SALE")
		Expect.equal(profile.Wallet.Coins, 5000, "nothing was charged")
		Expect.falsy(profile.Inventory.Monsters.patchwork)
	end,

	["gate OPEN: Patchwork is playable with its own attack and skin"] = function()
		gateOpen(function()
			Expect.truthy(MonsterCatalog.isPlayable("patchwork"))
			local listed = false
			for _, monster in MonsterCatalog.playable() do
				listed = listed or monster.id == "patchwork"
			end
			Expect.truthy(listed, "in the playable roster")
			Expect.equal(Loadout.monsterAvailable("patchwork"), true)
			local default = Loadout.defaultFor("patchwork") :: Loadout.Loadout
			Expect.truthy(default ~= nil)
			Expect.equal(default.monster, "patchwork")
			Expect.equal(default.attack, "static_slam_preview")
			Expect.equal(default.skin, "patchwork_default")
			local owned: Loadout.Ownership = {
				attacks = {},
				skins = { patchwork_default = true },
				monsters = { patchwork = true },
			}
			Expect.equal(Loadout.check(default, owned), nil)
			-- Monster Select: a deliberate pick of the owned monster.
			local selection =
				MonsterSelectView.newSelection({ werewolf = true, patchwork = true }, "werewolf")
			MonsterSelectView.preview(selection, "patchwork")
			Expect.equal(selection.selected, "werewolf", "a preview never selects")
			Expect.truthy(MonsterSelectView.select(selection, "patchwork"))
			Expect.equal(MonsterSelectView.ready(selection), "patchwork")
		end)
	end,

	["gate OPEN: the existing 600-Coin Level-5 launch price sells it and the Locker equips it"] = function()
		gateOpen(function()
			local hub, profile = hubWith(600, 5)
			local entry: any = nil
			for _, monster in hub.request(1, "store.catalog", {}).data.monsters do
				if monster.id == "patchwork" then
					entry = monster
				end
			end
			Expect.truthy(entry ~= nil, "listed")
			Expect.equal(entry.coins, 600)
			Expect.equal(entry.minLevel, 5)
			local bought = hub.request(
				1,
				"store.buyMonster",
				{ requestId = "pw-open", monsterId = "patchwork" }
			)
			Expect.truthy(bought.ok, tostring(bought.code))
			Expect.equal(profile.Wallet.Coins, 0)
			Expect.equal(profile.Inventory.Monsters.patchwork, true)
			local saved = hub.request(1, "loadout.save", {
				monster = "patchwork",
				attack = "static_slam_preview",
				skin = "patchwork_default",
			})
			Expect.truthy(saved.ok, tostring(saved.code))
			Expect.equal(profile.Loadout.Monster, "patchwork")
			Expect.deepEqual(
				hub.ctx.bodies.worn,
				{ { userId = 1, monster = "patchwork", skin = "patchwork_default" } }
			)
		end)
	end,

	["presentation: the catalog dispatches Patchwork to its key and mounted template"] = function()
		local key, reason = PresentationRegistry.keyFor("patchwork")
		Expect.equal(key, "patchwork")
		Expect.equal(reason, nil)
		Expect.equal(
			PresentationRegistry.templateFor("patchwork", nil, nil),
			"SS_Patchwork_Default_FBX"
		)
		Expect.equal(
			PresentationRegistry.templateFor("patchwork", "patchwork_default", nil),
			"SS_Patchwork_Default_FBX"
		)
	end,

	["DEV ANIMATION PREVIEW: the Static Slam row has no gameplay value and no behavior pass"] = function()
		local attack = AttackCatalog.get("static_slam_preview") :: AttackCatalog.AttackDef
		Expect.equal(attack.behavior, "AnimationPreview")
		-- The only tunable is the technical zero cooldown: nothing of the proposed ability
		-- (windup, radius, force, stun, cooldown) is written into src/.
		local count = 0
		for name, value in attack.tunables do
			count += 1
			Expect.equal(name, "COOLDOWN")
			Expect.equal(value, 0)
		end
		Expect.equal(count, 1)
		Expect.equal(attack.carrierTunables, nil)
		Expect.equal(attack.carrier, "normal")
		Expect.truthy(string.find(attack.displayName, "preview", 1, true) ~= nil)
		Expect.truthy(string.find(attack.description, "PREVIEW", 1, true) ~= nil)
		local behavior = Attacks.behavior("AnimationPreview") :: any
		Expect.truthy(behavior ~= nil)
		Expect.equal(behavior.apply, nil)
		Expect.equal(behavior.serverStep, nil)
		Expect.equal(behavior.followUp, nil)
		Expect.equal(behavior.reassembled, nil)
		Expect.equal(behavior.cooldownLead, nil)
	end,

	["DEV ANIMATION PREVIEW: activating it touches nothing on the actor"] = function()
		local behavior = Attacks.behavior("AnimationPreview") :: any
		local def = AttackCatalog.get("static_slam_preview") :: AttackCatalog.AttackDef
		local trap = setmetatable({}, {
			__index = function(_, key)
				error("AnimationPreview read the actor field " .. tostring(key))
			end,
			__newindex = function(_, key)
				error("AnimationPreview wrote the actor field " .. tostring(key))
			end,
		})
		behavior.activate(trap, 12, def, false)
		behavior.activate(trap, 12, def, true) -- carrying: still nothing, no pumpkin drop
	end,

	["/spk test-launch-monsters needs the open gate AND a Studio session-memory profile"] = function()
		local function deps(change: { [string]: any }): DevLaunchMonsterProfile.Deps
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
		Expect.deepEqual(
			DevCommands.parse("/spk test-launch-monsters"),
			{ kind = "launchMonsters" }
		)
		Expect.equal(DevCommands.parse("/spk test-launch-monsters 1").kind, "help")
		Expect.equal(DevLaunchMonsterProfile.gate(), false, "headless gate is closed")
		Expect.truthy(table.find(DevLaunchMonsterProfile.monsters(), "patchwork") ~= nil)
		Expect.falsy(table.find(DevLaunchMonsterProfile.monsters(), "vampire") ~= nil)

		local open = deps({})
		Expect.equal(DevLaunchMonsterProfile.refusal(open), nil)
		Expect.equal(DevLaunchMonsterProfile.refusal(deps({ gate = false })), "gateClosed")
		Expect.equal(DevLaunchMonsterProfile.refusal(deps({ studio = false })), "studioOnly")
		Expect.equal(
			DevLaunchMonsterProfile.refusal(deps({ storeName = "datastore:Spookside/dev" })),
			"studioOnly"
		)
		local granted = DevLaunchMonsterProfile.run(open, 7)
		Expect.truthy(granted.ok)
		Expect.equal(granted.code, "granted")
		local profile: any = open.port.get(7)
		Expect.truthy(profile.Inventory.Monsters.patchwork)
		Expect.equal(profile.Roster.Unlocked.patchwork, "dev")
		Expect.falsy(profile.Inventory.Monsters.vampire, "only the launch gate monsters")
		Expect.equal(DevLaunchMonsterProfile.run(open, 7).code, "alreadyOwned")

		local closed = deps({ gate = false })
		Expect.falsy(DevLaunchMonsterProfile.run(closed, 7).ok)
		local untouched: any = closed.port.get(7)
		Expect.falsy(untouched.Inventory.Monsters.patchwork, "a closed gate changes nothing")
	end,

	["an owned launch monster saved as the loadout is not shown while the gate is closed"] = function()
		local profile: any = ProfileSchema.default()
		profile.Roster.Unlocked.werewolf = "starter"
		profile.Inventory.Monsters.werewolf = true
		profile.Roster.Unlocked.patchwork = "coins"
		profile.Inventory.Monsters.patchwork = true
		profile.Loadout.Monster = "patchwork"
		profile.Loadout.Attack = "static_slam_preview"
		profile.Loadout.Skin = "patchwork_default"
		Expect.falsy(MonsterCatalog.isPlayable("patchwork"))
		local view = MonsterRoster.view(profile)
		Expect.equal(view.equipped, nil)
		for _, entry in view.monsters do
			Expect.truthy(entry.id ~= "patchwork", "the gated monster is not in the roster view")
		end
	end,

	["Slime is gated catalog data with a no-gameplay preview ability"] = function()
		local def = MonsterCatalog.get("slime") :: MonsterCatalog.MonsterDef
		Expect.equal(def.title, "The Drippy Menace")
		Expect.equal(def.featureFlag, LAUNCH)
		Expect.equal(def.devOnly, true)
		Expect.equal(def.starterAttack, "sludge_slide_preview")
		Expect.equal(def.presentation.animationSet, "slime")
		Expect.equal(def.presentation.skinBody, "SS_Slime_Default_Body")
		local skin = SkinCatalog.get("slime_default") :: SkinCatalog.SkinDef
		Expect.equal(skin.template, "SS_Slime_Default_FBX")
		Expect.equal(skin.featureFlag, LAUNCH)
		local attack = AttackCatalog.get("sludge_slide_preview") :: AttackCatalog.AttackDef
		Expect.equal(attack.behavior, "AnimationPreview")
		Expect.equal(attack.featureFlag, LAUNCH)
		local count = 0
		for name, value in attack.tunables do
			count += 1
			Expect.equal(name, "COOLDOWN")
			Expect.equal(value, 0)
		end
		Expect.equal(count, 1)
		Expect.equal(#CatalogValidation.problems(), 0)
		Expect.falsy(MonsterCatalog.isPlayable("slime"), "closed")
		Expect.equal(Loadout.defaultFor("slime"), nil, "closed")
		gateOpen(function()
			Expect.truthy(MonsterCatalog.isPlayable("slime"))
			local default = Loadout.defaultFor("slime") :: Loadout.Loadout
			Expect.equal(default.attack, "sludge_slide_preview")
			Expect.equal(default.skin, "slime_default")
			Expect.equal(PresentationRegistry.keyFor("slime"), "slime")
			Expect.equal(
				PresentationRegistry.templateFor("slime", nil, nil),
				"SS_Slime_Default_FBX"
			)
			Expect.truthy(table.find(DevLaunchMonsterProfile.monsters(), "slime") ~= nil)
		end)
	end,

	["Scarecrow is gated catalog data with a no-gameplay preview ability"] = function()
		local def = MonsterCatalog.get("scarecrow") :: MonsterCatalog.MonsterDef
		Expect.equal(def.title, "The Straw Stalker")
		Expect.equal(def.featureFlag, LAUNCH)
		Expect.equal(def.devOnly, true)
		Expect.equal(def.starterAttack, "crow_scatter_preview")
		Expect.equal(def.presentation.animationSet, "scarecrow")
		Expect.equal(def.presentation.skinBody, "SS_Scarecrow_Default_Body")
		local skin = SkinCatalog.get("scarecrow_default") :: SkinCatalog.SkinDef
		Expect.equal(skin.template, "SS_Scarecrow_Default_FBX")
		Expect.equal(skin.featureFlag, LAUNCH)
		local attack = AttackCatalog.get("crow_scatter_preview") :: AttackCatalog.AttackDef
		Expect.equal(attack.behavior, "AnimationPreview")
		Expect.equal(attack.featureFlag, LAUNCH)
		local count = 0
		for name, value in attack.tunables do
			count += 1
			Expect.equal(name, "COOLDOWN")
			Expect.equal(value, 0)
		end
		Expect.equal(count, 1)
		Expect.equal(#CatalogValidation.problems(), 0)
		Expect.falsy(MonsterCatalog.isPlayable("scarecrow"), "closed")
		Expect.equal(Loadout.defaultFor("scarecrow"), nil, "closed")
		gateOpen(function()
			Expect.truthy(MonsterCatalog.isPlayable("scarecrow"))
			local default = Loadout.defaultFor("scarecrow") :: Loadout.Loadout
			Expect.equal(default.attack, "crow_scatter_preview")
			Expect.equal(default.skin, "scarecrow_default")
			Expect.equal(PresentationRegistry.keyFor("scarecrow"), "scarecrow")
			Expect.equal(
				PresentationRegistry.templateFor("scarecrow", nil, nil),
				"SS_Scarecrow_Default_FBX"
			)
			Expect.truthy(table.find(DevLaunchMonsterProfile.monsters(), "scarecrow") ~= nil)
		end)
	end,

	["Gargoyle is gated catalog data with a no-gameplay preview ability"] = function()
		local def = MonsterCatalog.get("gargoyle") :: MonsterCatalog.MonsterDef
		Expect.equal(def.title, "The Rooftop Grump")
		Expect.equal(def.featureFlag, LAUNCH)
		Expect.equal(def.devOnly, true)
		Expect.equal(def.starterAttack, "stone_drop_preview")
		Expect.equal(def.presentation.animationSet, "gargoyle")
		Expect.equal(def.presentation.skinBody, "SS_Gargoyle_Default_Body")
		local skin = SkinCatalog.get("gargoyle_default") :: SkinCatalog.SkinDef
		Expect.equal(skin.template, "SS_Gargoyle_Default_FBX")
		Expect.equal(skin.featureFlag, LAUNCH)
		local attack = AttackCatalog.get("stone_drop_preview") :: AttackCatalog.AttackDef
		Expect.equal(attack.behavior, "AnimationPreview")
		Expect.equal(attack.featureFlag, LAUNCH)
		local count = 0
		for name, value in attack.tunables do
			count += 1
			Expect.equal(name, "COOLDOWN")
			Expect.equal(value, 0)
		end
		Expect.equal(count, 1)
		Expect.equal(#CatalogValidation.problems(), 0)
		Expect.falsy(MonsterCatalog.isPlayable("gargoyle"), "closed")
		Expect.equal(Loadout.defaultFor("gargoyle"), nil, "closed")
		gateOpen(function()
			Expect.truthy(MonsterCatalog.isPlayable("gargoyle"))
			local default = Loadout.defaultFor("gargoyle") :: Loadout.Loadout
			Expect.equal(default.attack, "stone_drop_preview")
			Expect.equal(default.skin, "gargoyle_default")
			Expect.equal(PresentationRegistry.keyFor("gargoyle"), "gargoyle")
			Expect.equal(
				PresentationRegistry.templateFor("gargoyle", nil, nil),
				"SS_Gargoyle_Default_FBX"
			)
			Expect.truthy(table.find(DevLaunchMonsterProfile.monsters(), "gargoyle") ~= nil)
		end)
	end,

	["Mummy is live-but-gated with its real Tangle Wrap, invisible with its gate closed"] = function()
		local def = MonsterCatalog.get("mummy") :: MonsterCatalog.MonsterDef
		Expect.equal(def.status, "live")
		Expect.equal(def.devOnly, true)
		Expect.equal(def.featureFlag, "mummyTest")
		Expect.equal(def.starterAttack, "tangle_wrap")
		Expect.equal(def.defaultSkin, "mummy_default")
		Expect.equal(def.presentation.animationSet, "mummy")
		Expect.equal(def.presentation.skinBody, "SS_Mummy_Default_Body")
		local skin = SkinCatalog.get("mummy_default") :: SkinCatalog.SkinDef
		Expect.equal(skin.template, "SS_Mummy_Default_FBX")
		Expect.equal(skin.featureFlag, "mummyTest")
		-- The ability is the implemented one, not a preview: its behavior and numbers are untouched.
		local attack = AttackCatalog.get("tangle_wrap") :: AttackCatalog.AttackDef
		Expect.equal(attack.behavior, "TangleWrap")
		Expect.equal(attack.tunables.WINDUP, 0.25)
		Expect.equal(attack.tunables.COOLDOWN, 8)
		Expect.equal(#CatalogValidation.problems(), 0)
		Expect.falsy(MonsterCatalog.isPlayable("mummy"), "closed")
		Expect.equal(Loadout.defaultFor("mummy"), nil, "closed")
		Expect.equal(#MonsterCatalog.playable(), 4)
		DevTestGate.setMummyHeadlessOverride(true)
		local ok, err = pcall(function()
			Expect.truthy(MonsterCatalog.isPlayable("mummy"))
			local default = Loadout.defaultFor("mummy") :: Loadout.Loadout
			Expect.equal(default.attack, "tangle_wrap")
			Expect.equal(default.skin, "mummy_default")
			Expect.equal(PresentationRegistry.keyFor("mummy"), "mummy")
			Expect.equal(
				PresentationRegistry.templateFor("mummy", nil, nil),
				"SS_Mummy_Default_FBX"
			)
			Expect.equal(DevTestGate.launchMonsterTest(), false, "separate gates")
		end)
		DevTestGate.setMummyHeadlessOverride(nil)
		if not ok then
			error(err, 0)
		end
		Expect.falsy(MonsterCatalog.isPlayable("mummy"), "closed again")
		Expect.truthy(table.find(DevLaunchMonsterProfile.monsters(), "mummy") ~= nil)
	end,
}
