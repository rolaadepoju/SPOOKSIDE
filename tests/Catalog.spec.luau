--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Catalog = ReplicatedStorage.Shared.Catalog
local Expect = require(script.Parent.Expect)

local AttackCatalog = require(Catalog.AttackCatalog)
local CatalogValidation = require(Catalog.CatalogValidation)
local Loadout = require(Catalog.Loadout)
local MonsterCatalog = require(Catalog.MonsterCatalog)

local OWN_NOTHING: Loadout.Ownership = { attacks = {}, skins = {} }

return {
	["catalogs are mutually consistent"] = function()
		local problems = CatalogValidation.problems()
		Expect.equal(#problems, 0, table.concat(problems, "; "))
	end,

	["ten live launch monsters with their signature starters"] = function()
		local expected = {
			werewolf = "pounce",
			witch = "hex_gust",
			ghost = "phase_glide",
			skeleton = "rattle_apart",
			vampire = "bat_burst",
			mummy = "tangle_wrap",
			patchwork = "static_slam",
			slime = "sludge_slide",
			scarecrow = "crow_scatter",
			gargoyle = "stone_drop",
		}
		local live = MonsterCatalog.playable()
		Expect.equal(#live, 10)
		for _, monster in live do
			Expect.equal(monster.starterAttack, expected[monster.id], monster.id)
		end
	end,

	["teaser slots are listed but never playable"] = function()
		local teasers = 0
		for _, monster in MonsterCatalog.all() do
			if monster.status == "comingSoon" then
				teasers += 1
				Expect.falsy(MonsterCatalog.isPlayable(monster.id))
				Expect.equal(#monster.attacks, 0)
				Expect.equal(Loadout.defaultFor(monster.id), nil)
			end
		end
		Expect.truthy(teasers > 0, "expected teaser slots")
	end,

	["selection order is stable and starts with the launch four"] = function()
		local all = MonsterCatalog.all()
		Expect.equal(all[1].id, "werewolf")
		Expect.equal(all[2].id, "witch")
		Expect.equal(all[3].id, "ghost")
		Expect.equal(all[4].id, "skeleton")
	end,

	["greybox sim keys map to catalog monsters"] = function()
		Expect.equal((MonsterCatalog.fromSimKey("wolf") :: any).id, "werewolf")
		Expect.equal((MonsterCatalog.fromSimKey("skel") :: any).id, "skeleton")
		Expect.equal(MonsterCatalog.fromSimKey("pumpkin"), nil)
	end,

	["starter tunables match the proven greybox values"] = function()
		local pounce = AttackCatalog.get("pounce") :: AttackCatalog.AttackDef
		Expect.equal(AttackCatalog.number(pounce, "COOLDOWN"), 7)
		Expect.equal(AttackCatalog.number(pounce, "SPEED"), 75)
		Expect.equal(AttackCatalog.number(pounce, "SPEED", true), 40)
		Expect.equal(AttackCatalog.tunablesFor(pounce, true).HEAVY, false)
		Expect.equal(AttackCatalog.tunablesFor(pounce, false).HEAVY, true)
		local gust = AttackCatalog.get("hex_gust") :: AttackCatalog.AttackDef
		Expect.equal(AttackCatalog.number(gust, "HALF_ANGLE"), 30)
		-- normal carrier rule: carrying changes nothing
		Expect.equal(AttackCatalog.tunablesFor(gust, true), gust.tunables)
		local rattle = AttackCatalog.get("rattle_apart") :: AttackCatalog.AttackDef
		Expect.equal(rattle.carrier, "dropsPumpkin")
	end,

	["catalog data is frozen"] = function()
		local werewolf = MonsterCatalog.get("werewolf") :: any
		Expect.errors(function()
			werewolf.status = "disabled"
		end)
		local pounce = AttackCatalog.get("pounce") :: any
		Expect.errors(function()
			pounce.tunables.COOLDOWN = 0
		end)
	end,

	["every live monster resolves a default loadout with no ownership"] = function()
		for _, monster in MonsterCatalog.playable() do
			local loadout = Loadout.defaultFor(monster.id)
			Expect.truthy(loadout, monster.id)
			Expect.equal(Loadout.check(loadout :: any, OWN_NOTHING), nil, monster.id)
		end
	end,
}
