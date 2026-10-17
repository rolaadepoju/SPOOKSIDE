--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)

local CarryOffsets = require(Shared.Catalog.CarryOffsets)
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)
local Actor = require(Shared.Gameplay.Actor)
local Config = require(Shared.Gameplay.Config)

local ORIGINAL = { "werewolf", "witch", "ghost", "skeleton", "vampire" }

return {
	["the original roster keeps the universal carry point exactly"] = function()
		for _, id in ORIGINAL do
			Expect.equal(CarryOffsets.dropFor(id), 0, id)
			Expect.equal(Actor.carryOffsetFor(id), Config.CARRY_OFFSET, id)
		end
		-- Greybox simKeys and unknown keys fall back to the universal point too.
		for _, def in MonsterCatalog.all() do
			if def.simKey then
				Expect.equal(Actor.carryOffsetFor(def.simKey), Config.CARRY_OFFSET, def.simKey)
			end
		end
		Expect.equal(Actor.carryOffsetFor("not_a_monster"), Config.CARRY_OFFSET)
	end,

	["squat monsters carry straight down by their drop, within range"] = function()
		local listed = 0
		for id, drop in CarryOffsets.all() do
			listed += 1
			Expect.truthy(drop > 0 and drop <= CarryOffsets.MAX_DROP, id)
			Expect.truthy(table.find(ORIGINAL, id) == nil, "original monster listed: " .. id)
			local offset = Actor.carryOffsetFor(id)
			Expect.near(offset.X, Config.CARRY_OFFSET.X, 1e-9, id .. " x")
			Expect.near(offset.Z, Config.CARRY_OFFSET.Z, 1e-9, id .. " z")
			Expect.near(offset.Y, Config.CARRY_OFFSET.Y - drop, 1e-9, id .. " y")
		end
		Expect.truthy(listed >= 2, "gargoyle and slime are listed")
		Expect.truthy(CarryOffsets.dropFor("gargoyle") > 0, "gargoyle")
		Expect.truthy(CarryOffsets.dropFor("slime") > 0, "slime")
	end,

	["the drop table is read-only"] = function()
		Expect.errors(function()
			(CarryOffsets.all() :: any).werewolf = 1
		end)
	end,
}
