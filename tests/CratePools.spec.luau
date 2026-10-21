--!strict
-- Crate pool sizes on the shipping catalog (docs/design/CRATE_FAMILY.md "Pool sizes"), per profile
-- shape: starter roster, each owned monster, all ten, partly and fully collected. Prints the table
-- the doc records and holds the invariants: exact odds sum to 10,000 bps, nothing earned-only
-- rolls, and the Monster Trunk opens only with at least MONSTER_MIN_POOL unowned items left.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)

local Shared = ReplicatedStorage.Shared
local CollectionArt = require(Shared.Catalog.CollectionArt)
local Crate = require(Shared.Meta.Crate)
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)

local CATALOG = LaunchCatalog.DEFAULT
local STARTERS = { "werewolf", "witch", "ghost", "skeleton" }

local function facts(monsters: { string }, owned: { string }?): Crate.Facts
	local m, items = {}, {}
	for _, id in monsters do
		m[id] = true
	end
	for _, id in owned or {} do
		items[id] = true
	end
	return { ownedMonsters = m, ownedItems = items }
end

local function poolOf(f: Crate.Facts, crateType: string, monsterId: string?): (number, any)
	local selection = { crateType = crateType, monsterId = monsterId }
	local unowned = Crate.pools(f, CATALOG, selection :: any)
	return #unowned, Crate.availability(f, CATALOG, selection :: any)
end

local function oddsSum(
	f: Crate.Facts,
	crateType: string,
	monsterId: string?,
	catalog: LaunchCatalog.Catalog?
): number
	local odds =
		Crate.odds(f, catalog or CATALOG, { crateType = crateType, monsterId = monsterId } :: any)
	local sum = 0
	for _, entry in (odds :: any).entries or {} do
		sum += entry.bps or 0
	end
	return sum
end

return {
	["pool sizes per profile shape, with exact odds and the Monster Trunk minimum"] = function()
		local all = LaunchCatalog.monsterIds()
		local lines = {}
		local function row(label: string, f: Crate.Facts, monsterId: string?)
			local curio = poolOf(f, "curio")
			local parcel = poolOf(f, "parcel")
			local trunk, trunkAvail =
				poolOf(f, "monster", monsterId or f.ownedMonsters.witch and "witch" or nil)
			table.insert(
				lines,
				string.format(
					"%-28s curio=%3d parcel=%3d monsterTrunk(%s)=%d %s",
					label,
					curio,
					parcel,
					tostring(monsterId or "witch"),
					trunk,
					if trunkAvail.available then "OPEN" else tostring(trunkAvail.reason)
				)
			)
			for _, crateType in { "curio", "parcel" } do
				local n = poolOf(f, crateType)
				if n > 0 then
					Expect.equal(oddsSum(f, crateType), 10000, label .. " " .. crateType .. " odds")
				end
			end
			-- The Monster Trunk opens exactly when enough unowned items remain.
			Expect.equal(trunkAvail.available == true, trunk >= Crate.MONSTER_MIN_POOL, label)
		end
		row("starter roster", facts(STARTERS))
		for _, monsterId in all do
			row("owns only " .. monsterId, facts({ monsterId }), monsterId)
		end
		row("all ten", facts(all))
		-- Partly collected: the Witch's Coin skin owned; then her skin and personality emote.
		row("all ten, witch skin owned", facts(all, { "witch_skin_alt" }), "witch")
		row(
			"all ten, witch skin + emote owned",
			facts(all, { "witch_skin_alt", "witch_emote_coin" }),
			"witch"
		)
		-- Everything a Curio Trunk can hold already owned.
		local everything = {}
		for _, item in CATALOG.items do
			table.insert(everything, item.id)
		end
		local done = facts(all, everything)
		Expect.equal(poolOf(done, "curio"), 0, "a complete collection has nothing to roll")
		Expect.falsy(select(2, poolOf(done, "curio")).available)
		row("complete collection", done)
		print("[CratePools]\n" .. table.concat(lines, "\n"))
		-- Earned-only sources never appear in any pool.
		for _, crateType in { "curio", "parcel", "monster" } do
			for _, monsterId in all do
				local unowned = Crate.pools(
					facts(all),
					CATALOG,
					{ crateType = crateType, monsterId = monsterId } :: any
				)
				for _, item in unowned do
					for _, source in
						{ "MASTERY", "PASS", "RANKED", "LEVEL", "FIRST_NIGHT", "GAMEPASS" }
					do
						Expect.falsy(
							LaunchCatalog.has(item, source :: any),
							item.id .. " (" .. source .. ") in " .. crateType
						)
					end
				end
			end
		end
	end,

	-- The shipped catalog once the thirty Monster Collection clips are uploaded (Catalog/CollectionArt registered): every monster's
	-- trunk holds its Coin skin, personality emote, social idle, READY animation and result pose. The PLANNED Moonlit stubs stay out.
	["Monster Trunk with the Collection content: five per monster, the minimum holds at every ownership step"] = function()
		local def = LaunchCatalog.seed()
		for _, item in def.items do
			for _, role in CollectionArt.ROLES do
				if item.monsterId and item.id == CollectionArt.itemId(item.monsterId, role) then
					Fakes.finish(item)
				end
			end
		end
		local catalog = LaunchCatalog.new(def)
		local all = LaunchCatalog.monsterIds()
		local lines = {}
		for _, monsterId in all do
			local selection = { crateType = "monster", monsterId = monsterId } :: any
			local pool = Crate.pools(facts(all), catalog, selection)
			Expect.equal(#pool, 5, monsterId)
			local kinds = {}
			for _, item in pool do
				kinds[item.kind] = true
				Expect.equal(item.monsterId, monsterId)
				Expect.truthy(
					LaunchCatalog.has(item, "COINS"),
					item.id .. " has a direct Coin price"
				)
			end
			for _, kind in { "skin", "emote", "socialIdle", "readyAnim", "resultPose" } do
				Expect.truthy(kinds[kind], monsterId .. " " .. kind)
			end
			-- none owned (5), one (4), several (3 = exactly the minimum: still opens), 2 and 1 (too few), all (nothing)
			local ids = {}
			for _, item in pool do
				table.insert(ids, item.id)
			end
			local steps = {}
			for owned = 0, 5 do
				local f = facts(all, table.move(ids, 1, owned, 1, {}))
				local available = Crate.availability(f, catalog, selection)
				local left = 5 - owned
				Expect.equal(
					available.available == true,
					left >= Crate.MONSTER_MIN_POOL,
					monsterId .. " " .. left
				)
				if left == 0 then
					Expect.equal(available.reason, "NOTHING_TO_ROLL")
				elseif left < Crate.MONSTER_MIN_POOL then
					Expect.equal(available.reason, "POOL_TOO_SMALL")
				end
				if left > 0 then
					Expect.equal(
						oddsSum(f, "monster", monsterId, catalog),
						10000,
						monsterId .. " odds"
					)
				end
				table.insert(
					steps,
					string.format(
						"%d:%s",
						left,
						if available.available then "OPEN" else tostring(available.reason)
					)
				)
			end
			table.insert(
				lines,
				string.format("%-10s pool=%d  %s", monsterId, #pool, table.concat(steps, " "))
			)
		end
		print("[MonsterTrunk]" .. string.char(10) .. table.concat(lines, string.char(10)))
	end,
}
