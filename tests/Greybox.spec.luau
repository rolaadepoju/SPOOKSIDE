--!strict
-- Parity between the greybox SimConfig (still the runtime config of the proven Sim) and the
-- production catalogs/config, so the two sources cannot drift while the migration is under way.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)

local AttackCatalog = require(Shared.Catalog.AttackCatalog)
local KeepThePumpkin = require(Shared.Modes.KeepThePumpkin)
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)
local SimConfig = require(ReplicatedStorage.Greybox.SimConfig) :: any

return {
	["every greybox monster key maps to a live catalog monster"] = function()
		for _, simKey in SimConfig.MONSTERS do
			local monster = MonsterCatalog.fromSimKey(simKey)
			Expect.truthy(monster and monster.status == "live", simKey)
		end
		-- The greybox harness carries the four starters only (the Coin monsters never had a greybox).
		local simKeyed = 0
		for _, def in MonsterCatalog.playable() do
			if def.simKey then
				simKeyed += 1
			end
		end
		Expect.equal(#SimConfig.MONSTERS, simKeyed)
	end,

	["greybox ability mirror equals the starter attack tunables"] = function()
		for simKey, values in SimConfig.ABILITIES do
			local monster = MonsterCatalog.fromSimKey(simKey) :: MonsterCatalog.MonsterDef
			local attack =
				AttackCatalog.get(monster.starterAttack :: string) :: AttackCatalog.AttackDef
			for key, value in values do
				local carrierKey = string.match(key, "^CARRIER_(.+)$")
				local expected = if carrierKey
					then (attack.carrierTunables :: AttackCatalog.Tunables)[carrierKey]
					else attack.tunables[key]
				Expect.equal(value, expected, simKey .. "." .. key)
			end
			for key, value in attack.tunables do
				Expect.equal(values[key], value, simKey .. " missing " .. key)
			end
		end
	end,

	["greybox movement and combat values equal the production gameplay config"] = function()
		local GameplayConfig = require(Shared.Gameplay.Config) :: any
		local shared = 0
		for key, value in GameplayConfig do
			if SimConfig[key] ~= nil and typeof(value) ~= "table" then
				shared += 1
				Expect.equal(SimConfig[key], value, key)
			end
		end
		Expect.truthy(shared >= 20, "expected the greybox to share the gameplay tunables")
	end,

	["greybox Keep the Pumpkin values equal the production mode config"] = function()
		local shared = 0
		for key, value in KeepThePumpkin do
			if SimConfig[key] ~= nil then
				shared += 1
				Expect.equal(SimConfig[key], value, key)
			end
		end
		Expect.truthy(shared >= 20, "expected the greybox to share the mode tunables")
	end,
}
