--!strict
-- The cosmetic crates (Meta/Crate core, LaunchStore.openCrate, store.openCrate): the LINEUP (Curio
-- Trunk, Monster Trunk, Paper & Ink Parcel, the unsold Seasonal Parcel, the retired Wardrobe Trunk),
-- each with its own pool filter, price, manifest version and snapshot; eligibility, owned-monster
-- filtering, duplicate protection, exact disclosed odds, the paid-random policy (fail closed,
-- direct-purchase fallback), exactly-once opening per crate and the flag.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)

local Crate = require(Shared.Meta.Crate)
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local LaunchCatalogPricing = require(Shared.Economy.LaunchCatalogPricing)
local LaunchStore = require(Shared.Meta.LaunchStore)
local ProfileMigrations = require(Shared.Profile.ProfileMigrations)
local ProfileSchema = require(Shared.Profile.ProfileSchema)

-- The lineup block of one crate in `store.catalog`'s answer.
local function lineupBlock(hub: any, crateType: string, userId: number?): any
	local answer = hub.request(userId or 1, "store.catalog", {})
	if not answer.ok then
		return nil
	end
	for _, block in answer.data.crates.lineup do
		if block.id == crateType then
			return block
		end
	end
	return nil
end

-- The odds snapshot the shop would show right now for a crate (and, for the Monster Trunk, a monster):
-- the server refuses OPEN without it.
local function crateOdds(hub: any, crateType: string?, monsterId: string?, userId: number?): string?
	local block = lineupBlock(hub, crateType or "curio", userId)
	if block == nil then
		return nil
	end
	if block.targeted then
		for _, monster in block.monsters do
			if monster.id == monsterId and monster.odds then
				return monster.odds.snapshot
			end
		end
		return nil
	end
	return if block.odds then block.odds.snapshot else nil
end

-- store.openCrate the way the shop sends it.
local function open(
	hub: any,
	requestId: string,
	crateType: string?,
	monsterId: string?,
	userId: number?
): any
	return hub.request(userId or 1, "store.openCrate", {
		requestId = requestId,
		oddsSnapshot = crateOdds(hub, crateType, monsterId, userId),
		crateType = crateType,
		monsterId = monsterId,
	})
end

-- The crate's mechanics roll from finished art (Fakes.finishedLaunchCatalog); the shipped catalog's
-- own crate content is pinned by "only finished art can come out of a crate" below.
local CATALOG = Fakes.finishedLaunchCatalog()
local FOUR = { "werewolf", "witch", "ghost", "skeleton" }
local CURIO: Crate.Selection = { crateType = "curio" }
local PARCEL: Crate.Selection = { crateType = "parcel" }

-- The Werewolf's three Monster Collection clips: owning them leaves its trunk two items (skin, emote), under the minimum.
local WEREWOLF_COLLECTION = { "werewolf_idle_coin", "werewolf_ready_coin", "werewolf_pose_coin" }

local function monsterTrunk(monsterId: string): Crate.Selection
	return { crateType = "monster", monsterId = monsterId }
end

local function facts(monsters: { string }, items: { string }?): Crate.Facts
	local ownedMonsters, ownedItems = {}, {}
	for _, id in monsters do
		ownedMonsters[id] = true
	end
	for _, id in items or {} do
		ownedItems[id] = true
	end
	return { ownedMonsters = ownedMonsters, ownedItems = ownedItems }
end

-- A scripted random source: returns the queued indices, then 1.
local function scripted(indices: { number }): Crate.Rng
	local at = 0
	return {
		NextInteger = function(_self: any, low: number, high: number): number
			at += 1
			return math.clamp(indices[at] or 1, low, high)
		end,
	}
end

local function profile(coins: number, monsters: { string }?): any
	local p: any = ProfileSchema.default()
	for _, id in monsters or FOUR do
		p.Inventory.Monsters[id] = true
	end
	p.Wallet.Coins = coins
	p.Progression.Level = 5
	return p
end

local function ids(items: { LaunchCatalog.Item }): { string }
	local out = {}
	for _, item in items do
		table.insert(out, item.id)
	end
	return out
end

local function platform(coins: number, opts: { [string]: any }?)
	local options = opts or {}
	local hub = Fakes.platform({
		launchCatalog = options.catalog or CATALOG,
		role = "Hub",
		flags = { launchStore = options.flagOn ~= false },
		policy = options.policy,
	})
	local p: any = hub.join(1, function(prof)
		prof.Wallet.Coins = coins
		prof.Progression.Level = 5
		for _, id in options.extraMonsters or {} do
			prof.Inventory.Monsters[id] = true
		end
	end)
	-- A real player opens a crate every few seconds, not several in one instant: pace the fake
	-- clock so the store bucket (burst 6) never hides what a spec is about.
	local request = hub.request
	hub.request = function(userId: number, name: string, payload: any)
		if name == "store.openCrate" then
			hub.ctx.clock.advance(20)
		end
		return request(userId, name, payload)
	end
	return hub, p
end

local IDENTITY_KINDS = { title = true, nameplate = true, banner = true, badge = true, stamp = true }
local MONSTER_KINDS = {
	skin = true,
	inkwork = true,
	emote = true,
	socialIdle = true,
	selectAnim = true,
	readyAnim = true,
	resultPose = true,
	abilityVfx = true,
}

return {
	-- ---- the lineup ---------------------------------------------------------------------------

	["the lineup: Curio 300, Monster 350, Parcel 200; the Seasonal Parcel is not for sale; the Wardrobe Trunk is retired"] = function()
		Expect.deepEqual(Crate.LINEUP, { "curio", "monster", "parcel", "seasonal" })
		Expect.equal(Crate.priceOf("curio"), 300)
		Expect.equal(Crate.priceOf("monster"), 350)
		Expect.equal(Crate.priceOf("parcel"), 200)
		Expect.equal(Crate.priceOf("seasonal"), 0)
		Expect.equal(Crate.priceOf("wardrobe"), 0)
		Expect.equal(LaunchCatalogPricing.CRATE_PRICES.curio, LaunchCatalogPricing.CRATE_COINS)
		Expect.equal((Crate.get("seasonal") :: Crate.Def).status, "COMING_SOON")
		Expect.equal((Crate.get("wardrobe") :: Crate.Def).status, "RETIRED")
		Expect.equal(Crate.get("bogus"), nil)
		Expect.equal(Crate.get(nil), nil)
		Expect.equal(LaunchCatalogPricing.STATUS.CRATE_PRICES, "LOCKED")
		Expect.equal(LaunchCatalogPricing.STATUS.CRATE_MONSTER_MIN_POOL, "TUNABLE")
		Expect.equal(Crate.MONSTER_MIN_POOL, 3)
		-- each crate has its own manifest version
		Expect.equal((Crate.get("curio") :: Crate.Def).manifestVersion, 2)
		Expect.equal((Crate.get("monster") :: Crate.Def).manifestVersion, 1)
		Expect.equal((Crate.get("parcel") :: Crate.Def).manifestVersion, 1)
	end,

	["the Seasonal Parcel and the retired Wardrobe Trunk have an empty pool and cannot open"] = function()
		local f = facts(FOUR)
		for _, crateType in { "seasonal", "wardrobe", "bogus" } do
			Expect.equal(#Crate.pools(f, CATALOG, { crateType = crateType }), 0, crateType)
			Expect.falsy(Crate.canOpen(f, CATALOG, { crateType = crateType }), crateType)
		end
		Expect.equal(
			Crate.availability(f, CATALOG, { crateType = "seasonal" }).reason,
			"COMING_SOON"
		)
		Expect.equal(Crate.availability(f, CATALOG, { crateType = "wardrobe" }).reason, "RETIRED")
	end,

	-- ---- pools per crate ----------------------------------------------------------------------

	["Curio Trunk: broad cosmetics for OWNED monsters, no monster, no Mastery, no identity-only kinds"] = function()
		local unowned = Crate.pools(facts(FOUR), CATALOG, CURIO)
		for _, item in unowned do
			Expect.truthy(item.crateEligible, item.id)
			Expect.falsy(LaunchCatalog.has(item, "MASTERY"), item.id)
			Expect.falsy(item.kind == "nameplate" or item.kind == "banner", item.id)
			Expect.falsy(item.kind == "abilityVfx" or item.kind == "stamp", item.id)
			if item.monsterId then
				Expect.truthy(
					table.find(FOUR, item.monsterId),
					item.id .. " needs an owned monster"
				)
			end
		end
		-- 4 monsters x 5 Coin cosmetics (skin, emote, social idle, READY, result pose) + 8 titles + 4
		-- badges + the MOONLIT FORMAL pieces that fit an owned monster in a curio kind (the Witch skin
		-- and the Skeleton pose).
		Expect.equal(#unowned, 4 * 5 + 8 + 4 + 2)
		local listed = ids(unowned)
		Expect.falsy(
			table.find(listed, "vampire_emote_coin"),
			"no Vampire items without the Vampire"
		)
		Expect.falsy(table.find(listed, "nameplate_harvest_event"), "event items are not in crates")
		Expect.falsy(table.find(listed, "werewolf_skin_premium"), "premium items are not in crates")
	end,

	["Paper & Ink Parcel: identity items only (titles, nameplates, banners, badges)"] = function()
		local unowned = Crate.pools(facts(FOUR), CATALOG, PARCEL)
		for _, item in unowned do
			Expect.truthy(IDENTITY_KINDS[item.kind], item.id .. " is not an identity item")
			Expect.equal(item.monsterId, nil, item.id)
			Expect.falsy(LaunchCatalog.has(item, "MASTERY"), item.id)
		end
		-- 8 titles + 4 badges + 5 banners + 4 nameplates + the MOONLIT FORMAL nameplate and frame.
		Expect.equal(#unowned, 8 + 4 + 5 + 4 + 2)
	end,

	["Monster Trunk: only the chosen OWNED monster's cosmetics, never another monster's, never identity items"] = function()
		local f = facts(FOUR)
		for _, monsterId in FOUR do
			for _, item in Crate.pools(f, CATALOG, monsterTrunk(monsterId)) do
				Expect.truthy(MONSTER_KINDS[item.kind], item.id)
				Expect.equal(item.monsterId, monsterId, item.id .. " is not made for " .. monsterId)
			end
		end
		-- skin, emote, social idle, READY, result pose (+ the MOONLIT piece for the Witch and the Skeleton)
		Expect.equal(#Crate.pools(f, CATALOG, monsterTrunk("witch")), 6)
		Expect.equal(#Crate.pools(f, CATALOG, monsterTrunk("skeleton")), 6)
		Expect.equal(#Crate.pools(f, CATALOG, monsterTrunk("werewolf")), 5)
		-- A monster the player does not own: nothing can come out, whatever the catalog holds.
		Expect.equal(#Crate.pools(f, CATALOG, monsterTrunk("vampire")), 0)
		Expect.equal(
			Crate.availability(f, CATALOG, monsterTrunk("vampire")).reason,
			"MONSTER_NOT_OWNED"
		)
		-- No monster chosen: no pool.
		Expect.equal(#Crate.pools(f, CATALOG, { crateType = "monster" }), 0)
		Expect.equal(
			Crate.availability(f, CATALOG, { crateType = "monster" }).reason,
			"NEEDS_MONSTER"
		)
		-- A monster named for a crate that is not aimed is a malformed selection.
		Expect.equal(
			Crate.availability(f, CATALOG, { crateType = "curio", monsterId = "witch" }).reason,
			"NEEDS_MONSTER"
		)
	end,

	["Monster Trunk: a universal item only counts when its compatibility NAMES the monster"] = function()
		local f = facts(FOUR)
		local universalEmote: any = {
			id = "wave_x",
			kind = "emote",
			scope = "UNIVERSAL",
			compatibility = { "witch", "ghost" },
			acquisition = { "CRATE", "COINS" },
			crateEligible = true,
			art = "FINAL",
		}
		local open_: any = table.clone(universalEmote)
		open_.compatibility = nil
		Fakes.finish(universalEmote)
		Fakes.finish(open_)
		Expect.truthy(Crate.isEligible(f, universalEmote, monsterTrunk("witch")))
		Expect.falsy(Crate.isEligible(f, universalEmote, monsterTrunk("werewolf")))
		Expect.falsy(
			Crate.isEligible(f, open_, monsterTrunk("witch")),
			"an item for every monster is not made for one"
		)
	end,

	["Monster Trunk: disabled below the minimum pool, with the reason; enabled at the minimum"] = function()
		-- The Werewolf's full collection (5) opens; every owned piece shrinks the pool; at 3 unowned it
		-- still opens, at 2 or 1 it is too small, at 0 there is nothing to roll.
		local ladder = {
			{ owned = {}, pool = 5, open = true },
			{ owned = { "werewolf_skin_alt" }, pool = 4, open = true },
			{ owned = { "werewolf_skin_alt", "werewolf_emote_coin" }, pool = 3, open = true },
			{ owned = WEREWOLF_COLLECTION, pool = 2, open = false },
			{
				owned = {
					"werewolf_skin_alt",
					"werewolf_emote_coin",
					"werewolf_idle_coin",
					"werewolf_ready_coin",
				},
				pool = 1,
				open = false,
			},
		}
		for _, step in ladder do
			local state =
				Crate.availability(facts(FOUR, step.owned), CATALOG, monsterTrunk("werewolf"))
			Expect.equal(state.available == true, step.open, tostring(step.pool))
			Expect.equal(state.pool, step.pool)
			if not step.open then
				Expect.equal(state.reason, "POOL_TOO_SMALL", tostring(step.pool))
			end
		end
		local f = facts(FOUR, WEREWOLF_COLLECTION)
		local witch = Crate.availability(f, CATALOG, monsterTrunk("witch"))
		Expect.truthy(witch.available)
		Expect.equal(witch.pool, 6)
		-- Everything owned: the plain reason.
		local all = facts(FOUR, {
			"witch_skin_alt",
			"witch_emote_coin",
			"moonlit_witch_skin",
			"witch_idle_coin",
			"witch_ready_coin",
			"witch_pose_coin",
		})
		Expect.equal(
			Crate.availability(all, CATALOG, monsterTrunk("witch")).reason,
			"NOTHING_TO_ROLL"
		)
		-- The lineup view tells the shop, per monster, whether it can open and why not.
		local view = Crate.lineupView(f, CATALOG, false)
		local block: any = view[2]
		Expect.equal(block.id, "monster")
		Expect.equal(block.minPool, 3)
		local byMonster: { [string]: any } = {}
		for _, monster in block.monsters do
			byMonster[monster.id] = monster
		end
		Expect.equal(#block.monsters, 4)
		Expect.truthy(byMonster.witch.canOpen)
		Expect.falsy(byMonster.werewolf.canOpen)
		Expect.equal(byMonster.werewolf.reason, "POOL_TOO_SMALL")
		Expect.equal(byMonster.vampire, nil, "only OWNED monsters are listed")
	end,

	["a Mastery, Ranked, Level, First Night, Game Pass or Battle Pass reward is never in ANY crate"] = function()
		local f = facts(FOUR, nil)
		local base: any = {
			id = "x",
			kind = "title",
			scope = "UNIVERSAL",
			acquisition = { "CRATE", "COINS" },
			crateEligible = true,
			art = "FINAL",
		}
		Fakes.finish(base)
		Expect.truthy(Crate.isEligible(f, base, CURIO), "the baseline is eligible")
		for _, source in { "MASTERY", "PASS", "RANKED", "LEVEL", "FIRST_NIGHT", "GAMEPASS" } do
			local fake: any = table.clone(base)
			fake.acquisition = { "CRATE", "COINS", source }
			for _, crateType in { "curio", "parcel" } do
				Expect.falsy(
					Crate.isEligible(f, fake, { crateType = crateType }),
					source .. " in " .. crateType
				)
			end
		end
		local mastery: any = {
			id = "m",
			kind = "emote",
			monsterId = "witch",
			scope = "MONSTER_SPECIFIC",
			acquisition = { "CRATE", "COINS" },
			crateEligible = true,
			candle = 3,
			art = "FINAL",
		}
		Fakes.finish(mastery)
		Expect.falsy(
			Crate.isEligible(f, mastery, monsterTrunk("witch")),
			"a candle is a Mastery reward"
		)
		-- The whole shipped catalog: no PASS item can roll in any crate, for any owner.
		local everyone = facts({
			"werewolf",
			"witch",
			"ghost",
			"skeleton",
			"vampire",
			"mummy",
			"patchwork",
			"scarecrow",
			"gargoyle",
			"slime",
		})
		for _, source in { CATALOG, LaunchCatalog.DEFAULT } do
			for _, item in source.items do
				if LaunchCatalog.has(item, "PASS") then
					for _, crateType in Crate.LINEUP do
						local pick: Crate.Selection =
							{ crateType = crateType, monsterId = item.monsterId }
						Expect.falsy(Crate.isEligible(everyone, item, pick), item.id)
					end
					Expect.falsy(item.crateEligible, item.id)
				end
			end
		end
	end,

	-- ---- odds, snapshots and the roll ---------------------------------------------------------

	["odds are exact, sum to 1, and are generated from the same pool the roll uses (every crate)"] = function()
		local owners = {
			FOUR,
			{ "werewolf" },
			{ "werewolf", "witch", "ghost", "skeleton", "vampire", "mummy", "slime" },
		}
		local picks: { Crate.Selection } =
			{ CURIO, PARCEL, monsterTrunk("witch"), monsterTrunk("werewolf") }
		for _, owned in owners do
			local f = facts(owned)
			for _, pick in picks do
				if pick.monsterId and not table.find(owned, pick.monsterId) then
					continue
				end
				local odds = Crate.odds(f, CATALOG, pick)
				local def = Crate.get(pick.crateType) :: Crate.Def
				Expect.equal(odds.crateType, pick.crateType)
				Expect.equal(odds.monsterId, pick.monsterId)
				Expect.equal(odds.manifestVersion, def.manifestVersion)
				Expect.equal(odds.priceCoins, def.priceCoins)
				Expect.equal(odds.duplicatePolicy, "preferUnowned")
				local pool = Crate.pools(f, CATALOG, pick)
				Expect.equal(#odds.entries, #pool)
				if #pool == 0 then
					continue
				end
				local sum, bps = 0, 0
				for index, entry in odds.entries do
					Expect.equal(entry.id, pool[index].id)
					sum += entry.probability
					bps += entry.bps
				end
				Expect.near(sum, 1, 1e-9, "probabilities sum to 1")
				Expect.equal(bps, 10000, "basis points sum to exactly 10000")
			end
		end
	end,

	["each crate has its own snapshot: the crate type and the chosen monster are inside it"] = function()
		local entries = {
			{ id = "a", probability = 0.5, bps = 5000 },
			{ id = "b", probability = 0.5, bps = 5000 },
		}
		local function snap(selection: Crate.Selection, version: number?, price: number?): string
			return Crate.snapshotOf(selection, version or 1, price or 300, "preferUnowned", entries)
		end
		local curio = snap({ crateType = "curio" })
		Expect.truthy(curio ~= snap({ crateType = "parcel" }), "same items, another crate")
		Expect.truthy(
			snap({ crateType = "monster", monsterId = "witch" })
				~= snap({ crateType = "monster", monsterId = "ghost" }),
			"same items, another monster"
		)
		Expect.truthy(
			snap({ crateType = "monster", monsterId = "witch" }) ~= snap({ crateType = "monster" }),
			"a monster chosen or not"
		)
		Expect.truthy(curio ~= snap({ crateType = "curio" }, 2), "manifest")
		Expect.truthy(curio ~= snap({ crateType = "curio" }, 1, 301), "price")
		Expect.equal(
			curio,
			Crate.snapshotOf(
				{ crateType = "curio" },
				1,
				300,
				"preferUnowned",
				{ entries[2], entries[1] }
			),
			"order of the entries does not matter"
		)
		-- It names the crate (readable in a log) and can never equal the retired single trunk's.
		Expect.truthy(string.sub(curio, 1, 6) == "curio-")
		Expect.falsy(string.match(curio, "^v%d+%-%d+%-%x+$") ~= nil, "not the v1 shape")
		-- The real odds of two crates differ, and so do two monsters'.
		local f = facts(FOUR)
		Expect.truthy(
			Crate.odds(f, CATALOG, CURIO).snapshot ~= Crate.odds(f, CATALOG, PARCEL).snapshot
		)
		Expect.truthy(
			Crate.odds(f, CATALOG, monsterTrunk("witch")).snapshot
				~= Crate.odds(f, CATALOG, monsterTrunk("skeleton")).snapshot
		)
	end,

	["an equal-size pool with different items changes the snapshot"] = function()
		local entriesA = {
			{ id = "a", probability = 0.5, bps = 5000 },
			{ id = "b", probability = 0.5, bps = 5000 },
		}
		local entriesB = {
			{ id = "a", probability = 0.5, bps = 5000 },
			{ id = "c", probability = 0.5, bps = 5000 },
		}
		local snapA = Crate.snapshotOf(CURIO, 1, 300, "preferUnowned", entriesA)
		local snapB = Crate.snapshotOf(CURIO, 1, 300, "preferUnowned", entriesB)
		Expect.truthy(snapA ~= snapB, "same size, different items")
		Expect.equal(
			snapA,
			Crate.snapshotOf(CURIO, 1, 300, "preferUnowned", { entriesA[2], entriesA[1] })
		)
	end,

	["duplicate protection: owned items never roll while any unowned remains (every crate)"] = function()
		for _, pick in { CURIO, PARCEL, monsterTrunk("witch") } do
			local f0 = facts(FOUR)
			local all = Crate.pools(f0, CATALOG, pick)
			local ownedAllButOne = {}
			for index = 2, #all do
				table.insert(ownedAllButOne, all[index].id)
			end
			local f = facts(FOUR, ownedAllButOne)
			for roll = 1, 20 do
				Expect.equal((Crate.roll(f, CATALOG, scripted({ roll }), pick)), all[1].id)
			end
			local odds = Crate.odds(f, CATALOG, pick)
			Expect.equal(odds.pool, 1)
			Expect.equal(odds.entries[1].id, all[1].id)
			Expect.equal(odds.entries[1].bps, 10000)
			Expect.equal(odds.skippedOwned, #all - 1)
		end
	end,

	["the roll is deterministic with an injected rng and uses every pool position"] = function()
		local f = facts(FOUR)
		local pool = Crate.pools(f, CATALOG, CURIO)
		for index = 1, #pool do
			Expect.equal((Crate.roll(f, CATALOG, scripted({ index }), CURIO)), pool[index].id)
		end
		local a = Crate.roll(f, CATALOG, Random.new(99), CURIO)
		local b = Crate.roll(f, CATALOG, Random.new(99), CURIO)
		Expect.equal(a, b)
	end,

	["odds with every eligible item owned are empty and the crate cannot open"] = function()
		for _, pick in { CURIO, PARCEL } do
			local pool = Crate.pools(facts(FOUR), CATALOG, pick)
			local f = facts(FOUR, ids(pool))
			Expect.equal(#Crate.odds(f, CATALOG, pick).entries, 0)
			Expect.falsy(Crate.canOpen(f, CATALOG, pick))
			local item, why = Crate.roll(f, CATALOG, scripted({ 1 }), pick)
			Expect.equal(item, nil)
			Expect.equal(why, "NOTHING_TO_ROLL")
		end
	end,

	["every crate item has a direct-purchase alternative"] = function()
		for _, item in CATALOG.items do
			if item.crateEligible then
				Expect.truthy(
					LaunchCatalog.has(item, "COINS") or LaunchCatalog.has(item, "ROBUX"),
					item.id
				)
				Expect.truthy(item.coins ~= nil or item.robux ~= nil, item.id)
			end
		end
	end,

	["policy decision fails closed on any doubt"] = function()
		Expect.falsy(Crate.restrictedFromPolicy(true, { ArePaidRandomItemsRestricted = false }))
		Expect.truthy(Crate.restrictedFromPolicy(true, { ArePaidRandomItemsRestricted = true }))
		Expect.truthy(Crate.restrictedFromPolicy(false, nil), "the call failed")
		Expect.truthy(Crate.restrictedFromPolicy(false, { ArePaidRandomItemsRestricted = false }))
		Expect.truthy(Crate.restrictedFromPolicy(true, {}), "field missing")
		Expect.truthy(Crate.restrictedFromPolicy(true, nil))
		Expect.truthy(Crate.restrictedFromPolicy(true, "oops"))
	end,

	-- ---- opening: the core --------------------------------------------------------------------

	["opening: 300 Coins, a cosmetic for an owned monster, history recorded (the default Curio Trunk)"] = function()
		local p = profile(1000)
		local result = LaunchStore.openCrate(p, CATALOG, "o1", scripted({ 1 }), 50)
		Expect.truthy(result.ok)
		Expect.equal(result.spent, 300)
		Expect.equal(result.crateType, "curio")
		Expect.equal(p.Wallet.Coins, 700)
		local item = CATALOG.byId[result.ref :: string]
		Expect.truthy(item and item.crateEligible)
		Expect.truthy(p.Inventory.Cosmetics[result.ref :: string])
		Expect.equal(p.Store.Crate.Opened, 1)
		Expect.equal(p.Store.Crate.LastAt, 50)
		Expect.deepEqual(p.Store.Crate.Recent, { result.ref })
		-- The crate gave no monster and no Coins back.
		for _, id in { "vampire", "mummy", "patchwork", "scarecrow", "gargoyle", "slime" } do
			Expect.falsy(p.Inventory.Monsters[id])
		end
	end,

	["each crate debits its OWN price exactly once and grants from its own pool"] = function()
		local cases: { { pick: Crate.Selection, price: number, monsters: { string } } } = {
			{ pick = CURIO, price = 300, monsters = FOUR },
			{ pick = PARCEL, price = 200, monsters = FOUR },
			{ pick = monsterTrunk("witch"), price = 350, monsters = FOUR },
		}
		for index, case in cases do
			local p = profile(1000, case.monsters)
			local before = table.clone(p.Inventory.Monsters)
			local snapshot = Crate.odds(Crate.factsFrom(p), CATALOG, case.pick).snapshot
			local result = LaunchStore.openCrate(
				p,
				CATALOG,
				"x" .. index,
				Random.new(index),
				10,
				snapshot,
				case.pick
			)
			Expect.truthy(result.ok, tostring(result.reason))
			Expect.equal(result.spent, case.price)
			Expect.equal(result.crateType, case.pick.crateType)
			Expect.equal(p.Wallet.Coins, 1000 - case.price)
			local granted = CATALOG.byId[result.ref :: string]
			Expect.truthy(
				Crate.isEligible(facts(case.monsters), granted, case.pick),
				granted.id .. " is in the pool of its crate"
			)
			-- No crate ever unlocks a monster.
			Expect.deepEqual(p.Inventory.Monsters, before)
		end
	end,

	["Monster Trunk: over many seeds only the chosen monster's cosmetics, never a monster"] = function()
		for seed = 1, 120 do
			local p = profile(350)
			local before = table.clone(p.Inventory.Monsters)
			local result = LaunchStore.openCrate(
				p,
				CATALOG,
				"m" .. seed,
				Random.new(seed),
				seed,
				nil,
				monsterTrunk("skeleton")
			)
			Expect.truthy(result.ok, tostring(result.reason))
			local item = CATALOG.byId[result.ref :: string]
			Expect.equal(item.monsterId, "skeleton", item.id)
			Expect.truthy(MONSTER_KINDS[item.kind], item.id)
			Expect.deepEqual(p.Inventory.Monsters, before)
		end
	end,

	["LaunchStore.openCrate refuses an unknown crate, a retired one, the unsold Seasonal Parcel, a missing or unowned monster"] = function()
		local p = profile(1000)
		for _, id in WEREWOLF_COLLECTION do
			p.Inventory.Cosmetics[id] = true -- the Werewolf's trunk: two left, under the minimum
		end
		local function refuse(selection: Crate.Selection, reason: string, label: string)
			local result =
				LaunchStore.openCrate(p, CATALOG, "r-" .. label, scripted({ 1 }), 1, nil, selection)
			Expect.falsy(result.ok, label)
			Expect.equal(result.reason, reason, label)
			Expect.equal(p.Wallet.Coins, 1000, label .. " charged nothing")
			Expect.equal(p.Store.Receipts["req:r-" .. label], nil, label)
		end
		refuse({ crateType = "bogus" }, "INVALID", "unknown")
		refuse({ crateType = "wardrobe" }, "NOT_FOR_SALE", "wardrobe")
		refuse({ crateType = "seasonal" }, "NOT_FOR_SALE", "seasonal")
		refuse({ crateType = "monster" }, "INVALID", "nomonster")
		refuse({ crateType = "monster", monsterId = "vampire" }, "MONSTER_NOT_OWNED", "unowned")
		refuse({ crateType = "monster", monsterId = "werewolf" }, "CRATE_UNAVAILABLE", "small")
		refuse({ crateType = "curio", monsterId = "witch" }, "INVALID", "curiowithmonster")
		Expect.equal(p.Store.Crate.Opened, 0)
	end,

	["exactly once: a replayed request id returns the same item and never charges again"] = function()
		local p = profile(1000)
		local first = LaunchStore.openCrate(p, CATALOG, "o1", scripted({ 3 }), 1)
		local again = LaunchStore.openCrate(p, CATALOG, "o1", scripted({ 7 }), 2)
		Expect.truthy(again.ok)
		Expect.truthy(again.replay)
		Expect.equal(again.ref, first.ref, "same item")
		Expect.equal(again.crateType, "curio")
		Expect.equal(p.Wallet.Coins, 700)
		Expect.equal(p.Store.Crate.Opened, 1)
		-- Same id for a different kind of purchase is refused.
		Expect.equal(
			LaunchStore.buyCosmetic(p, CATALOG, "o1", "title_gravedigger", 3).reason,
			"REQUEST_REUSED"
		)
	end,

	["no double grant per crate: the receipt remembers its crate; another crate cannot reuse the id"] = function()
		local p = profile(2000)
		local witch = monsterTrunk("witch")
		local first = LaunchStore.openCrate(p, CATALOG, "k1", scripted({ 2 }), 1, nil, witch)
		Expect.truthy(first.ok)
		Expect.equal(p.Wallet.Coins, 2000 - 350)
		local replay = LaunchStore.openCrate(p, CATALOG, "k1", scripted({ 1 }), 2, nil, witch)
		Expect.truthy(replay.replay)
		Expect.equal(replay.ref, first.ref)
		Expect.equal(replay.crateType, "monster")
		Expect.equal(p.Wallet.Coins, 2000 - 350, "debited exactly once")
		-- The same id for the Curio or the Parcel is a different purchase.
		for _, other in { CURIO, PARCEL } do
			local reused = LaunchStore.openCrate(p, CATALOG, "k1", scripted({ 1 }), 3, nil, other)
			Expect.falsy(reused.ok)
			Expect.equal(reused.reason, "REQUEST_REUSED")
		end
		Expect.equal(p.Wallet.Coins, 2000 - 350)
		Expect.equal(p.Store.Crate.Opened, 1)
	end,

	["a pre-lineup receipt (Kind 'crate') still replays without a second grant"] = function()
		local p = profile(1000)
		local first = LaunchStore.openCrate(p, CATALOG, "legacy", scripted({ 1 }), 1)
		local receipt: any = p.Store.Receipts["req:legacy"]
		receipt.Kind = "crate"
		local replay = LaunchStore.openCrate(p, CATALOG, "legacy", scripted({ 4 }), 2)
		Expect.truthy(replay.replay)
		Expect.equal(replay.ref, first.ref)
		Expect.equal(p.Wallet.Coins, 700)
	end,

	["repeated openings never duplicate while unowned items remain"] = function()
		local pool = #Crate.pools(facts(FOUR), CATALOG, CURIO)
		local p = profile(300 * pool)
		local seen: { [string]: boolean } = {}
		for index = 1, pool do
			local result = LaunchStore.openCrate(p, CATALOG, "o" .. index, Random.new(index), index)
			Expect.truthy(result.ok, tostring(result.reason) .. " at " .. index)
			Expect.falsy(seen[result.ref :: string], "duplicate " .. tostring(result.ref))
			seen[result.ref :: string] = true
		end
		Expect.equal(p.Wallet.Coins, 0)
		-- Everything is now owned: refused BEFORE charging (the wallet is also empty, so the
		-- refusal must be NOTHING_TO_ROLL, not INSUFFICIENT_COINS).
		local refused = LaunchStore.openCrate(p, CATALOG, "o99", Random.new(1), 20)
		Expect.equal(refused.reason, "NOTHING_TO_ROLL")
		p.Wallet.Coins = 900
		Expect.equal(
			LaunchStore.openCrate(p, CATALOG, "o100", Random.new(1), 21).reason,
			"NOTHING_TO_ROLL"
		)
		Expect.equal(p.Wallet.Coins, 900, "all-owned fallback charges nothing")
	end,

	["insufficient Coins is refused without charging or rolling (each crate's own price)"] = function()
		for _, case in
			{
				{ pick = CURIO, price = 300 },
				{ pick = PARCEL, price = 200 },
				{ pick = monsterTrunk("witch"), price = 350 },
			}
		do
			local p = profile(case.price - 1)
			local calls = 0
			local rng: Crate.Rng = {
				NextInteger = function(_self: any, low: number, _high: number): number
					calls += 1
					return low
				end,
			}
			Expect.equal(
				LaunchStore.openCrate(p, CATALOG, "o1", rng, 1, nil, case.pick).reason,
				"INSUFFICIENT_COINS"
			)
			Expect.equal(calls, 0, "no roll before the balance check")
			Expect.equal(p.Wallet.Coins, case.price - 1)
			Expect.equal(p.Store.Crate.Opened, 0)
		end
	end,

	["the crate opening persists across a reload"] = function()
		local p = profile(600)
		local result = LaunchStore.openCrate(p, CATALOG, "o1", Random.new(5), 1)
		local reloaded: any = ProfileMigrations.load(p).profile
		Expect.truthy(reloaded.Inventory.Cosmetics[result.ref :: string])
		Expect.equal(reloaded.Wallet.Coins, 300)
		Expect.equal(reloaded.Store.Crate.Opened, 1)
		local replay = LaunchStore.openCrate(reloaded, CATALOG, "o1", Random.new(6), 2)
		Expect.truthy(replay.replay)
		Expect.equal(replay.ref, result.ref)
	end,

	-- ---- the server handler -------------------------------------------------------------------

	["store.openCrate: flag OFF refuses, flag ON opens each crate and acknowledges after the save"] = function()
		local off = platform(1000, { flagOn = false })
		Expect.equal(open(off, "o1", "curio").code, "FEATURE_DISABLED")
		local hub, p = platform(2000)
		local result = open(hub, "o1", "curio")
		Expect.truthy(result.ok, tostring(result.code))
		Expect.equal(result.data.spent, 300)
		Expect.equal(result.data.crateType, "curio")
		Expect.equal(p.Wallet.Coins, 1700)
		Expect.truthy(hub.ctx.profiles.commits >= 1)
		Expect.equal(hub.ctx.analytics.count("store_purchase"), 1)
		local replay = open(hub, "o1", "curio")
		Expect.truthy(replay.ok)
		Expect.equal(replay.data.replay, true)
		Expect.equal(p.Wallet.Coins, 1700)
		Expect.equal(
			hub.ctx.analytics.count("store_purchase"),
			1,
			"a replay is not a second purchase"
		)
		-- The Parcel and the Monster Trunk charge their own prices.
		local parcel = open(hub, "p1", "parcel")
		Expect.truthy(parcel.ok, tostring(parcel.code))
		Expect.equal(parcel.data.spent, 200)
		Expect.equal(p.Wallet.Coins, 1500)
		local trunk = open(hub, "t1", "monster", "witch")
		Expect.truthy(trunk.ok, tostring(trunk.code))
		Expect.equal(trunk.data.spent, 350)
		Expect.equal(trunk.data.crateType, "monster")
		Expect.equal(CATALOG.byId[trunk.data.ref].monsterId, "witch")
		Expect.equal(p.Wallet.Coins, 1150)
		-- The same request id cannot open another crate.
		local reused = open(hub, "t1", "parcel")
		Expect.falsy(reused.ok)
		Expect.equal(p.Wallet.Coins, 1150)
	end,

	["the server validates the crate type and the monster: nothing is charged for a bad request"] = function()
		local hub, p = platform(1000)
		for _, id in WEREWOLF_COLLECTION do
			p.Inventory.Cosmetics[id] = true -- the Werewolf's trunk: two left, under the minimum
		end
		local function snapshot(): string
			return crateOdds(hub, "curio") :: string
		end
		-- unknown crate type
		local bogus = hub.request(
			1,
			"store.openCrate",
			{ requestId = "b1", oddsSnapshot = snapshot(), crateType = "bogus" }
		)
		Expect.falsy(bogus.ok)
		Expect.equal(bogus.code, "REQUEST_INVALID")
		-- retired Wardrobe Trunk and the unsold Seasonal Parcel
		for _, crateType in { "wardrobe", "seasonal" } do
			local refused = hub.request(
				1,
				"store.openCrate",
				{ requestId = "b-" .. crateType, oddsSnapshot = snapshot(), crateType = crateType }
			)
			Expect.falsy(refused.ok, crateType)
			Expect.equal(refused.code, "NOT_FOR_SALE", crateType)
		end
		-- a Monster Trunk with no monster, an unowned one, one below the minimum pool
		local noMonster = hub.request(
			1,
			"store.openCrate",
			{ requestId = "b3", oddsSnapshot = snapshot(), crateType = "monster" }
		)
		Expect.equal(noMonster.code, "REQUEST_INVALID")
		local unowned = hub.request(1, "store.openCrate", {
			requestId = "b4",
			oddsSnapshot = snapshot(),
			crateType = "monster",
			monsterId = "vampire",
		})
		Expect.equal(unowned.code, "MONSTER_NOT_OWNED")
		local small = hub.request(1, "store.openCrate", {
			requestId = "b5",
			oddsSnapshot = crateOdds(hub, "monster", "werewolf") or snapshot(),
			crateType = "monster",
			monsterId = "werewolf",
		})
		Expect.equal(small.code, "CRATE_UNAVAILABLE")
		-- a client from before the lineup (no crate type) is treated as a stale slip
		local old =
			hub.request(1, "store.openCrate", { requestId = "b6", oddsSnapshot = snapshot() })
		Expect.equal(old.code, "CRATE_ODDS_CHANGED")
		Expect.equal(p.Wallet.Coins, 1000, "nothing charged")
		Expect.equal(p.Store.Crate.Opened, 0)
		for _, id in { "b1", "b3", "b4", "b5", "b6", "b-wardrobe", "b-seasonal" } do
			Expect.equal(p.Store.Receipts["req:" .. id], nil, id)
		end
	end,

	["a slip for one crate can never open another (the snapshot names the crate and the monster)"] = function()
		local hub, p = platform(2000)
		local curioSlip = crateOdds(hub, "curio") :: string
		local parcelSlip = crateOdds(hub, "parcel") :: string
		local witchSlip = crateOdds(hub, "monster", "witch") :: string
		local skeletonSlip = crateOdds(hub, "monster", "skeleton") :: string
		Expect.truthy(curioSlip ~= parcelSlip and witchSlip ~= skeletonSlip)
		local function try(requestId: string, slip: string, crateType: string, monsterId: string?)
			return hub.request(1, "store.openCrate", {
				requestId = requestId,
				oddsSnapshot = slip,
				crateType = crateType,
				monsterId = monsterId,
			})
		end
		Expect.equal(try("c1", curioSlip, "parcel").code, "CRATE_ODDS_CHANGED")
		Expect.equal(try("c2", parcelSlip, "curio").code, "CRATE_ODDS_CHANGED")
		Expect.equal(try("c3", curioSlip, "monster", "witch").code, "CRATE_ODDS_CHANGED")
		Expect.equal(try("c4", witchSlip, "monster", "skeleton").code, "CRATE_ODDS_CHANGED")
		Expect.equal(try("c5", skeletonSlip, "monster", "witch").code, "CRATE_ODDS_CHANGED")
		-- the retired single trunk's slip shape ("v1-<n>-<hash>") fails safe on every crate
		for _, crateType in { "curio", "parcel" } do
			Expect.equal(
				try("old-" .. crateType, "v1-22-0a1b2c3d", crateType).code,
				"CRATE_ODDS_CHANGED"
			)
		end
		Expect.equal(p.Wallet.Coins, 2000, "nothing charged by any mismatch")
		Expect.equal(p.Store.Crate.Opened, 0)
		-- the matching slips open
		local c6 = try("c6", curioSlip, "curio")
		Expect.truthy(c6.ok, tostring(c6.code))
		-- each open can change the other pools (a Curio roll may be a Witch piece): re-read, as the shop does
		local c7 = try("c7", crateOdds(hub, "parcel") :: string, "parcel")
		Expect.truthy(c7.ok, tostring(c7.code))
		local c8 = try("c8", crateOdds(hub, "monster", "witch") :: string, "monster", "witch")
		Expect.truthy(c8.ok, tostring(c8.code))
		Expect.equal(p.Wallet.Coins, 2000 - 300 - 200 - 350)
	end,

	["a restricted player gets RANDOM_ITEMS_RESTRICTED for every crate, is charged nothing and is pointed to direct purchase"] = function()
		local policy = Fakes.policy({ [1] = true })
		local hub, p = platform(1000, { policy = policy })
		for index, case in
			{
				{ crateType = "curio" },
				{ crateType = "parcel" },
				{ crateType = "monster", monsterId = "witch" },
			}
		do
			local result = hub.request(1, "store.openCrate", {
				requestId = "o" .. index,
				oddsSnapshot = "curio-v2-5-0a1b2c3d",
				crateType = case.crateType,
				monsterId = case.monsterId,
			})
			Expect.falsy(result.ok)
			Expect.equal(result.code, "RANDOM_ITEMS_RESTRICTED")
			Expect.truthy(result.data.useDirectPurchase)
			Expect.equal(p.Store.Receipts["req:o" .. index], nil)
		end
		Expect.equal(p.Wallet.Coins, 1000)
		Expect.equal(p.Store.Crate.Opened, 0)
		-- They still buy any crate item directly.
		local direct = hub.request(
			1,
			"store.buyCosmetic",
			{ requestId = "d1", itemId = "werewolf_emote_coin" }
		)
		Expect.truthy(direct.ok, tostring(direct.code))
		-- The catalog hides odds and the crates for them.
		local view = hub.request(1, "store.catalog", {}).data
		Expect.truthy(view.crates.restricted)
		for _, block in view.crates.lineup do
			Expect.equal(block.odds, nil, block.id)
			Expect.falsy(block.canOpen, block.id)
			for _, monster in block.monsters or {} do
				Expect.equal(monster.odds, nil)
				Expect.falsy(monster.canOpen)
			end
		end
	end,

	["PolicyService is checked BEFORE charging: a failing call is treated as restricted (fail closed)"] = function()
		local policy = Fakes.policy()
		policy.down = true
		local hub, p = platform(1000, { policy = policy })
		local result = open(hub, "o1", "parcel")
		Expect.equal(result.code, "RANDOM_ITEMS_RESTRICTED")
		Expect.equal(p.Wallet.Coins, 1000)
	end,

	["store.catalog discloses each crate's price, pool description and numerical odds to an unrestricted player"] = function()
		local hub = platform(1000)
		local view = hub.request(1, "store.catalog", {}).data
		Expect.falsy(view.crates.restricted)
		Expect.equal(#view.crates.lineup, 4)
		local order = {}
		for _, block in view.crates.lineup do
			table.insert(order, block.id)
			Expect.truthy(#block.poolLine > 0, block.id .. " describes its pool")
			Expect.truthy(#block.name > 0)
		end
		Expect.deepEqual(order, { "curio", "monster", "parcel", "seasonal" })
		local f = facts(FOUR)
		local curio = lineupBlock(hub, "curio")
		Expect.equal(curio.priceCoins, 300)
		Expect.equal(curio.manifestVersion, 2)
		Expect.equal(#curio.odds.entries, #Crate.pools(f, CATALOG, CURIO))
		local parcel = lineupBlock(hub, "parcel")
		Expect.equal(parcel.priceCoins, 200)
		Expect.equal(#parcel.odds.entries, #Crate.pools(f, CATALOG, PARCEL))
		for _, odds in { curio.odds, parcel.odds } do
			local bps = 0
			for _, entry in odds.entries do
				bps += entry.bps
			end
			Expect.equal(bps, 10000)
		end
		local monster = lineupBlock(hub, "monster")
		Expect.equal(monster.priceCoins, 350)
		Expect.equal(monster.minPool, 3)
		Expect.equal(#monster.monsters, 4, "the owned monsters are offered")
		-- the Seasonal Parcel is COMING SOON: no price, no odds
		local seasonal = lineupBlock(hub, "seasonal")
		Expect.equal(seasonal.status, "COMING_SOON")
		Expect.equal(seasonal.priceCoins, 0)
		Expect.falsy(seasonal.canOpen)
		Expect.equal(seasonal.odds, nil)
	end,

	["an all-owned crate through the intent charges nothing"] = function()
		local hub, p = platform(1000)
		for _, item in Crate.pools(Crate.factsFrom(p), CATALOG, CURIO) do
			p.Inventory.Cosmetics[item.id] = true
		end
		local snapshot = crateOdds(hub, "curio")
		local result = hub.request(1, "store.openCrate", {
			requestId = "o1",
			oddsSnapshot = snapshot or "curio-v2-0-00000000",
			crateType = "curio",
		})
		Expect.equal(result.code, "CRATE_NOTHING_TO_ROLL")
		Expect.equal(p.Wallet.Coins, 1000)
	end,

	["a roll never uses odds the player was not shown: a stale snapshot is refused, nothing charged"] = function()
		local hub, p = platform(1000)
		local shown = crateOdds(hub, "curio") :: string
		Expect.truthy(shown ~= nil)
		-- An item leaves the pool after the odds were shown (bought directly, say).
		local first = Crate.pools(Crate.factsFrom(p), CATALOG, CURIO)[1]
		p.Inventory.Cosmetics[first.id] = true
		local stale = hub.request(
			1,
			"store.openCrate",
			{ requestId = "s1", oddsSnapshot = shown, crateType = "curio" }
		)
		Expect.equal(stale.code, "CRATE_ODDS_CHANGED")
		Expect.equal(p.Wallet.Coins, 1000, "nothing charged")
		-- No snapshot at all is refused too.
		local blind = hub.request(1, "store.openCrate", { requestId = "s0", crateType = "curio" })
		Expect.equal(blind.code, "CRATE_ODDS_CHANGED")
		Expect.equal(p.Wallet.Coins, 1000, "nothing charged")
		-- The re-shown odds open normally.
		local fresh = crateOdds(hub, "curio") :: string
		Expect.truthy(fresh ~= shown)
		local ok = open(hub, "s2", "curio")
		Expect.truthy(ok.ok, tostring(ok.code))
		Expect.equal(p.Wallet.Coins, 1000 - Crate.PRICE_COINS)
		-- A malformed snapshot is refused by the intent schema.
		local bad = hub.request(
			1,
			"store.openCrate",
			{ requestId = "s3", oddsSnapshot = "no spaces!", crateType = "curio" }
		)
		Expect.falsy(bad.ok)
		Expect.equal(p.Wallet.Coins, 1000 - Crate.PRICE_COINS)
	end,

	-- ---- the shipped catalog ------------------------------------------------------------------

	["only finished art can come out of a crate (the shipped catalog)"] = function()
		-- Studio review 2026-10-16: the odds slip listed 15 placeholder (PLANNED) items.
		local shipped = LaunchCatalog.DEFAULT
		local everyone: any = {
			ownedMonsters = {
				werewolf = true,
				witch = true,
				ghost = true,
				skeleton = true,
				vampire = true,
			},
			ownedItems = {},
		}
		for _, item in shipped.items do
			for _, crateType in { "curio", "parcel" } do
				local pick: Crate.Selection = { crateType = crateType }
				if Crate.isEligible(everyone, item, pick) then
					Expect.equal(
						item.art,
						"FINAL",
						item.id .. " can roll, so its art must be final"
					)
				end
				if item.art ~= "FINAL" then
					Expect.falsy(Crate.isEligible(everyone, item, pick), item.id)
				end
			end
			if item.monsterId then
				local pick: Crate.Selection = { crateType = "monster", monsterId = item.monsterId }
				if Crate.isEligible(everyone, item, pick) then
					Expect.equal(item.art, "FINAL", item.id)
				end
			end
		end
		-- A launch-four player rolls the finished universal identity collection: at least eight
		-- useful unowned possibilities before depletion (launch directive), none of them Vampire.
		local four: any = {
			ownedMonsters = { werewolf = true, witch = true, ghost = true, skeleton = true },
			ownedItems = {},
		}
		Expect.truthy(Crate.canOpen(four, shipped, CURIO))
		local starter = Crate.pools(four, shipped, CURIO)
		Expect.truthy(#starter >= 8, "a fresh starter owner has at least eight possibilities")
		for _, item in starter do
			Expect.truthy(item.monsterId ~= "vampire", item.id)
		end
	end,

	["shipped pool sizes (FINISHED items only): Curio 20 / 22 with the Vampire, Parcel 21, Monster Trunk disabled for everyone"] = function()
		local shipped = LaunchCatalog.DEFAULT
		local four = facts(FOUR)
		-- 8 titles + 4 badges + the four starters' Coin finish skins and personality emotes
		Expect.equal(#Crate.pools(four, shipped, CURIO), 20)
		Expect.equal(#Crate.pools(four, shipped, PARCEL), 21) -- 8 titles, 4 badges, 5 banners, 4 nameplates
		local five = facts({ "werewolf", "witch", "ghost", "skeleton", "vampire" })
		Expect.equal(#Crate.pools(five, shipped, CURIO), 22) -- + the finished Vampire skin and emote
		Expect.equal(#Crate.pools(five, shipped, monsterTrunk("vampire")), 2)
		-- Every launch monster has under the minimum finished cosmetics today: the Monster Trunk is
		-- disabled, honestly, until more art ships.
		for _, monsterId in LaunchCatalog.monsterIds() do
			local all = facts(LaunchCatalog.monsterIds())
			local avail = Crate.availability(all, shipped, monsterTrunk(monsterId))
			Expect.falsy(avail.available, monsterId)
			Expect.truthy(avail.pool < Crate.MONSTER_MIN_POOL, monsterId)
		end
	end,
}
