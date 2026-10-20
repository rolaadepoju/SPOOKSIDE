--!strict
-- The finished Mastery rungs of candle 4 (Inkwork, kind "inkwork") and candle 8 (Ability VFX, kind
-- "abilityVfx"): every launch monster has both, each is its own named work, both are Mastery
-- rewards that are EARNED ONLY (no price, no crate, no bundle, no pass), and the equipped ability
-- VFX reaches the client only through the server's re-verification (Meta/CosmeticLook.vfxFor).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)

local AttackCatalog = require(Shared.Catalog.AttackCatalog)
local BundleCatalog = require(Shared.Catalog.BundleCatalog)
local CosmeticLook = require(Shared.Meta.CosmeticLook)
local CosmeticReadiness = require(Shared.Catalog.CosmeticReadiness)
local Crate = require(Shared.Meta.Crate)
local IdentityStyles = require(Shared.Catalog.IdentityStyles)
local IdentityView = require(Shared.UX.IdentityView)
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local LaunchStore = require(Shared.Meta.LaunchStore)
local MasteryVfx = require(Shared.Catalog.MasteryVfx)
local ProfileBookView = require(Shared.UX.ProfileBookView)
local ProfileCard = require(Shared.Meta.ProfileCard)
local ProfileSchema = require(Shared.Profile.ProfileSchema)

local CATALOG = LaunchCatalog.DEFAULT
local MONSTERS = LaunchCatalog.monsterIds()

local function inkworkOf(monsterId: string): any
	return CATALOG.byId[monsterId .. "_inkwork_mastery"]
end

local function vfxOf(monsterId: string): any
	return CATALOG.byId[monsterId .. "_vfx_mastery"]
end

-- A profile that owns every launch monster at full Mastery and has claimed every candle.
local function mastered(): any
	local p: any = ProfileSchema.default()
	for _, id in MONSTERS do
		p.Inventory.Monsters[id] = true
		p.MonsterMastery[id] = { XP = 100000, Level = 10, Claimed = {} }
		for candle = 1, 10 do
			Expect.truthy(LaunchStore.claimMastery(p, CATALOG, id, candle, 100).ok, id)
		end
	end
	return p
end

local function earnedOnly(item: any)
	Expect.deepEqual(item.acquisition, { "MASTERY" }, item.id)
	Expect.equal(item.coins, nil, item.id)
	Expect.equal(item.robux, nil, item.id)
	Expect.falsy(item.crateEligible, item.id)
	Expect.equal(item.scope, "MONSTER_SPECIFIC", item.id)
	Expect.equal(item.monsterId ~= nil, true, item.id)
end

return {
	["every monster has both rungs finished and FINAL"] = function()
		Expect.equal(#MONSTERS, 10)
		for _, monsterId in MONSTERS do
			for _, item in { inkworkOf(monsterId), vfxOf(monsterId) } do
				Expect.truthy(item ~= nil, monsterId)
				Expect.equal(item.art, "FINAL", item.id)
				Expect.truthy(CosmeticReadiness.isFinished(item), item.id)
				Expect.equal(item.monsterId, monsterId)
			end
			Expect.equal(inkworkOf(monsterId).candle, 4)
			Expect.equal(vfxOf(monsterId).candle, 8)
			Expect.equal(inkworkOf(monsterId).kind, "inkwork")
			Expect.equal(vfxOf(monsterId).kind, "abilityVfx")
		end
	end,

	["the twenty rung names are real, distinct and not the placeholder"] = function()
		local seen: { [string]: string } = {}
		for _, monsterId in MONSTERS do
			for _, item in { inkworkOf(monsterId), vfxOf(monsterId) } do
				local name: string = item.displayName
				Expect.truthy(#name >= 6, item.id)
				Expect.falsy(string.find(name, "Mastery Inkwork", 1, true), item.id)
				Expect.falsy(string.find(name, "Mastery Ability VFX", 1, true), item.id)
				Expect.equal(seen[name], nil, name .. " is used twice")
				seen[name] = item.id
			end
		end
	end,

	["an unresolvable reference is never finished"] = function()
		local ink = table.clone(inkworkOf("witch"))
		ink.previewRef = "style:no_such_inkwork"
		Expect.falsy(CosmeticReadiness.isFinished(ink))
		local vfx = table.clone(vfxOf("witch"))
		vfx.previewRef = MasteryVfx.ref("ghost") -- another monster's recolour
		Expect.falsy(CosmeticReadiness.isFinished(vfx))
		vfx.previewRef = nil
		Expect.falsy(CosmeticReadiness.isFinished(vfx))
	end,

	["Mastery inkwork and ability VFX are earned only"] = function()
		for _, monsterId in MONSTERS do
			earnedOnly(inkworkOf(monsterId))
			earnedOnly(vfxOf(monsterId))
		end
	end,

	["no shop, crate, bundle or pass can contain them"] = function()
		local mastery: { [string]: boolean } = {}
		for _, monsterId in MONSTERS do
			mastery[inkworkOf(monsterId).id] = true
			mastery[vfxOf(monsterId).id] = true
		end
		-- not rollable: every crate type, aimed at every monster, owning everything or nothing
		for _, monsterId in MONSTERS do
			local owned: { [string]: boolean } = {}
			for _, item in CATALOG.items do
				owned[item.id] = false
			end
			local facts = { ownedMonsters = { [monsterId] = true }, ownedItems = owned }
			for _, selection in
				{
					{ crateType = "curio" },
					{ crateType = "monster", monsterId = monsterId },
					{ crateType = "parcel" },
				}
			do
				local unowned, ownedPool = Crate.pools(facts, CATALOG, selection)
				for _, pool in { unowned, ownedPool } do
					for _, item in pool do
						Expect.falsy(
							mastery[item.id],
							item.id .. " rolled in " .. selection.crateType
						)
					end
				end
			end
		end
		-- not in a bundle
		for _, bundle in BundleCatalog.BUNDLES do
			for _, id in bundle.items do
				Expect.falsy(mastery[id], id .. " is in bundle " .. bundle.id)
			end
		end
		Expect.deepEqual(BundleCatalog.validate(), {})
		-- not for sale: no Coin or Robux acquisition, and the catalog itself would refuse one
		for id in mastery do
			local item = CATALOG.byId[id] :: any
			Expect.falsy(LaunchCatalog.has(item, "COINS") or LaunchCatalog.has(item, "ROBUX"), id)
			Expect.falsy(LaunchCatalog.has(item, "PASS") or LaunchCatalog.has(item, "BUNDLE"), id)
		end
	end,

	["they are owned and equipped only after the candle is lit and claimed"] = function()
		local p: any = ProfileSchema.default()
		p.Inventory.Monsters.witch = true
		-- candle 4 not lit: refused
		local early = LaunchStore.equip(p, CATALOG, "inkwork", "witch_inkwork_mastery", "witch")
		Expect.falsy(early.ok)
		p.MonsterMastery.witch = { XP = 100000, Level = 10, Claimed = {} }
		-- lit but not claimed: still not owned
		Expect.falsy(LaunchStore.equip(p, CATALOG, "abilityVfx", "witch_vfx_mastery", "witch").ok)
		Expect.truthy(LaunchStore.claimMastery(p, CATALOG, "witch", 8, 10).ok)
		Expect.truthy(LaunchStore.equip(p, CATALOG, "abilityVfx", "witch_vfx_mastery", "witch").ok)
		-- another monster's rung never fits
		p.Inventory.Monsters.ghost = true
		Expect.falsy(LaunchStore.equip(p, CATALOG, "abilityVfx", "witch_vfx_mastery", "ghost").ok)
	end,

	["every inkwork recipe is distinct, candle-finished and resolves on paper and night"] = function()
		local seen: { [string]: string } = {}
		local count = 0
		for key, style in IdentityStyles.INKWORKS do
			count += 1
			local signature = table.concat(
				{ style.ground, style.line, style.accent, style.motif, style.hatch },
				"|"
			)
			Expect.equal(seen[signature], nil, key .. " repeats " .. tostring(seen[signature]))
			seen[signature] = key
			Expect.truthy(
				style.accent == "candle" or style.accent == "candleBright",
				key .. " carries a candle tone"
			)
			for _, surface in { "paper", "night" } :: { IdentityView.Surface } do
				local view = IdentityView.inkwork(key, surface)
				Expect.truthy(view.known, key)
				Expect.truthy(
					view.edge ~= IdentityView.GROUND[surface],
					key .. " keeps an outline on " .. surface
				)
			end
		end
		Expect.equal(count, #MONSTERS)
		for _, monsterId in MONSTERS do
			Expect.truthy(
				IdentityStyles.get("inkwork", "mastery_inkwork_" .. monsterId) ~= nil,
				monsterId
			)
		end
		-- the monster devices are distinct per monster except where the roster shares a motif
		local motifs: { [string]: number } = {}
		for _, style in IdentityStyles.INKWORKS do
			motifs[style.motif] = (motifs[style.motif] or 0) + 1
		end
		for motif, n in motifs do
			Expect.equal(n, 1, motif .. " device is used by two inkworks")
		end
		-- an unknown style is a plain ink frame, never an error
		Expect.falsy(IdentityView.inkwork("no_such", "night").known)
		Expect.equal(IdentityView.inkwork(nil, "paper").motif, "none")
	end,

	["each inkwork names its own recipe"] = function()
		for _, monsterId in MONSTERS do
			Expect.equal(inkworkOf(monsterId).previewRef, "style:mastery_inkwork_" .. monsterId)
		end
	end,

	["the equipped inkwork reaches the profile card for the worn monster only"] = function()
		local p = mastered()
		p.Loadout.Monster = "witch"
		p.Store.Equipped.witch = { inkwork = "witch_inkwork_mastery" }
		p.Store.Equipped.ghost = { inkwork = "ghost_inkwork_mastery" }
		local identity = ProfileCard.identity(p, nil)
		Expect.equal((identity.inkwork :: any).id, "witch_inkwork_mastery")
		Expect.equal((identity.inkwork :: any).name, "Grimoire Margin Plate")
		Expect.equal((identity.inkwork :: any).style, "mastery_inkwork_witch")
		-- the book view carries it through
		local view = ProfileBookView.identity({ identity = identity })
		Expect.equal((view.inkwork :: any).style, "mastery_inkwork_witch")
		-- another monster's inkwork in the witch's slot, or one not owned, shows nothing
		p.Store.Equipped.witch = { inkwork = "ghost_inkwork_mastery" }
		Expect.equal(ProfileCard.identity(p, nil).inkwork, nil)
		p.Store.Equipped.witch = { inkwork = "witch_inkwork_mastery" }
		p.Inventory.Cosmetics.witch_inkwork_mastery = nil
		Expect.equal(ProfileCard.identity(p, nil).inkwork, nil)
		-- nothing equipped, no card art
		p.Store.Equipped.witch = {}
		Expect.equal(ProfileCard.identity(p, nil).inkwork, nil)
	end,

	["every monster's attack has its mastered variant data"] = function()
		local edges: { [string]: string } = {}
		for _, monsterId in MONSTERS do
			local variant = MasteryVfx.get(monsterId)
			Expect.truthy(variant ~= nil, monsterId)
			local v = variant :: MasteryVfx.Variant
			Expect.equal(v.monsterId, monsterId)
			local attack = AttackCatalog.get(v.attackId)
			Expect.truthy(attack ~= nil, v.attackId)
			Expect.equal((attack :: any).monster, monsterId)
			Expect.equal(#AttackCatalog.forMonster(monsterId), 1, "one attack per monster")
			for _, rgb in { v.edge, v.deep } do
				Expect.equal(#rgb, 3)
				for _, channel in rgb do
					Expect.truthy(
						channel >= 0 and channel <= 255 and channel == math.floor(channel)
					)
				end
			end
			local key = table.concat(v.edge, ",")
			Expect.equal(
				edges[key],
				nil,
				monsterId .. " repeats the accent of " .. tostring(edges[key])
			)
			edges[key] = monsterId
			Expect.equal(MasteryVfx.fromRef(MasteryVfx.ref(monsterId)), v)
			Expect.equal(vfxOf(monsterId).displayName, v.name)
			Expect.equal(vfxOf(monsterId).previewRef, MasteryVfx.ref(monsterId))
			Expect.truthy(#v.effect > 10, "each variant says which authored effect it recolours")
		end
		-- a recolour only: warm candle tones (red channel dominant), never the reserved signals
		for _, v in MasteryVfx.VARIANTS do
			Expect.truthy(v.edge[1] >= v.edge[2] and v.edge[2] >= v.edge[3], v.monsterId .. " warm")
		end
	end,

	["the server publishes the ability VFX only for an owned, equipped, own-monster item"] = function()
		local p = mastered()
		-- nothing equipped: the standard effect
		Expect.equal(CosmeticLook.vfxFor(p, "vampire"), nil)
		p.Store.Equipped.vampire = { abilityVfx = "vampire_vfx_mastery" }
		Expect.equal(CosmeticLook.vfxFor(p, "vampire"), "vampire_vfx_mastery")
		-- not owned any more: nothing
		p.Inventory.Cosmetics.vampire_vfx_mastery = nil
		Expect.equal(CosmeticLook.vfxFor(p, "vampire"), nil)
		p.Inventory.Cosmetics.vampire_vfx_mastery = true
		-- another monster's item in the slot, a non-VFX item, or junk: nothing
		p.Store.Equipped.vampire = { abilityVfx = "witch_vfx_mastery" }
		Expect.equal(CosmeticLook.vfxFor(p, "vampire"), nil)
		p.Store.Equipped.vampire = { abilityVfx = "vampire_skin_alt" }
		Expect.equal(CosmeticLook.vfxFor(p, "vampire"), nil)
		p.Store.Equipped.vampire = { abilityVfx = 7 }
		Expect.equal(CosmeticLook.vfxFor(p, "vampire"), nil)
		-- the client derives the look only for the body's own monster
		Expect.truthy(MasteryVfx.forItem("vampire_vfx_mastery", "vampire") ~= nil)
		Expect.equal(MasteryVfx.forItem("vampire_vfx_mastery", "witch"), nil)
		Expect.equal(MasteryVfx.forItem("witch_vfx_mastery", "vampire"), nil)
		Expect.equal(MasteryVfx.forItem(nil, "vampire"), nil)
		Expect.equal(MasteryVfx.forItem("vampire_vfx_mastery", nil), nil)
	end,

	["every monster's equipped ability VFX publishes for its own body"] = function()
		local p = mastered()
		for _, monsterId in MONSTERS do
			p.Store.Equipped[monsterId] = { abilityVfx = monsterId .. "_vfx_mastery" }
			Expect.equal(CosmeticLook.vfxFor(p, monsterId), monsterId .. "_vfx_mastery", monsterId)
		end
	end,

	["the Locker lists the inkwork and attack effect rows"] = function()
		local rows: { [string]: boolean } = {}
		for _, row in require(Shared.UX.LockerBookView).ROWS do
			rows[row.slot] = true
		end
		Expect.truthy(rows.inkwork and rows.abilityVfx)
	end,
}
