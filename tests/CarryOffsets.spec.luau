--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)

local CarryOffsets = require(Shared.Catalog.CarryOffsets)
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)
local Actor = require(Shared.Gameplay.Actor)
local Config = require(Shared.Gameplay.Config)
local PumpkinVisual = require(Shared.Pumpkin.PumpkinVisual)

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

	["listed monsters carry straight down by their drop, within range"] = function()
		for id, drop in CarryOffsets.all() do
			Expect.truthy(drop > 0 and drop <= CarryOffsets.MAX_DROP, id)
			Expect.truthy(table.find(ORIGINAL, id) == nil, "original monster listed: " .. id)
			local offset = Actor.carryOffsetFor(id)
			Expect.near(offset.X, Config.CARRY_OFFSET.X, 1e-9, id .. " x")
			Expect.near(offset.Z, Config.CARRY_OFFSET.Z, 1e-9, id .. " z")
			Expect.near(offset.Y, Config.CARRY_OFFSET.Y - drop, 1e-9, id .. " y")
		end
	end,

	["the visible held pumpkin sits on the rig contract carry point"] = function()
		-- docs/art/rig-contract.md §7 and tools/blender/validate_skin.py CARRY_POINT_ROOT.
		local visible = Config.CARRY_OFFSET + Vector3.yAxis * PumpkinVisual.CARRY_LIFT
		Expect.near(visible.X, 0, 1e-6, "x")
		Expect.near(visible.Y, 5.5, 1e-6, "up")
		Expect.near(visible.Z, -1.5, 1e-6, "forward")
	end,

	["throw and burst keep their pre-reconcile release point"] = function()
		Expect.equal(Config.RELEASE_OFFSET, Vector3.new(0, 4.5, 0))
	end,

	["the drop table is read-only"] = function()
		Expect.errors(function()
			(CarryOffsets.all() :: any).werewolf = 1
		end)
	end,
}
