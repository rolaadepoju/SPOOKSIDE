--!strict
-- Capture the Pumpkin and Pumpkin Hoard contracts: teams, map declarations, objective states.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)

local CaptureObjective = require(Shared.Modes.CaptureObjective)
local CaptureThePumpkin = require(Shared.Modes.CaptureThePumpkin)
local HoardLedger = require(Shared.Modes.HoardLedger)
local MapObjectives = require(Shared.Modes.MapObjectives)
local ModeCatalog = require(Shared.Modes.ModeCatalog)
local PumpkinHoard = require(Shared.Modes.PumpkinHoard)
local TeamAssignment = require(Shared.Modes.TeamAssignment)

local function solos(from: number, to: number)
	local groups = {}
	for id = from, to do
		table.insert(groups, { members = { id } })
	end
	return groups
end

return {
	["mode contracts: 8v8 Capture and 4x4 Hoard fill 16"] = function()
		local capture = ModeCatalog.get("capture_the_pumpkin") :: ModeCatalog.ModeDef
		Expect.equal(capture.teamCount * capture.teamSize, 16)
		Expect.equal(capture.tunables, CaptureThePumpkin)
		Expect.equal(PumpkinHoard.FORMAT.teamCount * PumpkinHoard.FORMAT.teamSize, 16)
	end,

	["16 solo players split 8v8 and 4x4x4x4, deterministically"] = function()
		local two = TeamAssignment.assign(solos(1, 16), 2, 8)
		Expect.equal(#two.teams[1], 8)
		Expect.equal(#two.teams[2], 8)
		Expect.deepEqual(TeamAssignment.assign(solos(1, 16), 2, 8), two)
		local four = TeamAssignment.assign(solos(1, 16), 4, 4)
		for team = 1, 4 do
			Expect.equal(#four.teams[team], 4)
		end
	end,

	["parties stay together when they fit and are split only when they cannot"] = function()
		local groups = solos(10, 15)
		table.insert(groups, { members = { 1, 2, 3 } })
		table.insert(groups, { members = { 4, 5 } })
		local result = TeamAssignment.assign(groups, 2, 8)
		Expect.equal(result.byUser[1], result.byUser[2])
		Expect.equal(result.byUser[2], result.byUser[3])
		Expect.equal(result.byUser[4], result.byUser[5])
		Expect.equal(result.splitParties, 0)
		local crowded = TeamAssignment.assign({ { members = { 1, 2, 3, 4, 5 } } }, 4, 4)
		Expect.equal(crowded.splitParties, 1)
		Expect.equal(
			TeamAssignment.forJoiner(result.teams, 8),
			if #result.teams[1] <= #result.teams[2] then 1 else 2
		)
	end,

	["maps must declare team spawns, bases and home pumpkins (Capture) or banks and sources (Hoard)"] = function()
		local markers = {}
		for team = 1, 2 do
			for index = 1, 8 do
				table.insert(
					markers,
					{ kind = "spawn", team = team, id = string.format("s%d_%d", team, index) }
				)
			end
			table.insert(markers, { kind = "base", team = team, id = "base" .. team })
			table.insert(markers, { kind = "homePumpkin", team = team, id = "home" .. team })
		end
		Expect.deepEqual(MapObjectives.validate("capture_the_pumpkin", markers :: any), {})
		table.remove(markers) -- team 2 home pumpkin
		Expect.deepEqual(
			MapObjectives.validate("capture_the_pumpkin", markers :: any),
			{ "team 2 needs 1 homePumpkin (has 0)" }
		)
		Expect.equal(#MapObjectives.validate("pumpkin_hoard", {}), 9) -- 4 teams × (spawns + bank) + sources
		Expect.deepEqual(MapObjectives.validate("keep_the_pumpkin", {}), {})
	end,

	["capture: steal, carrier stop, touch return, capture needs own pumpkin home"] = function()
		local state = CaptureObjective.new(2)
		Expect.truthy(CaptureObjective.grab(state, 2, 1, 1, CaptureThePumpkin)) -- team 1 steals team 2's
		Expect.truthy(CaptureObjective.grab(state, 1, 9, 2, CaptureThePumpkin)) -- team 2 steals team 1's
		local ok, why = CaptureObjective.reachBase(state, 2, CaptureThePumpkin)
		Expect.falsy(ok)
		Expect.equal(why, "ownPumpkinAway")
		CaptureObjective.drop(state, 1, 10, 3) -- player 3 stops team 2's carrier
		local _, returned = CaptureObjective.grab(state, 1, 4, 1, CaptureThePumpkin)
		Expect.equal(returned, "returned")
		local _, captured = CaptureObjective.reachBase(state, 2, CaptureThePumpkin)
		Expect.equal(captured, "captured")
		Expect.equal(state.scores[1], 1)
		Expect.equal(state.stats[1].steals, 1)
		Expect.equal(state.stats[1].captures, 1)
		Expect.equal(state.stats[3].carrierStops, 1)
		Expect.equal(state.stats[4].returns, 1)
		Expect.equal(CaptureObjective.leader(state), 1)
	end,

	["capture: dropped pumpkins auto-return and the target wins"] = function()
		local state = CaptureObjective.new(2)
		CaptureObjective.grab(state, 2, 1, 1, CaptureThePumpkin)
		CaptureObjective.drop(state, 2, 0)
		Expect.deepEqual(CaptureObjective.autoReturn(state, 5, CaptureThePumpkin), {})
		Expect.deepEqual(CaptureObjective.autoReturn(state, 20, CaptureThePumpkin), { 2 })
		for _ = 1, CaptureThePumpkin.CAPTURES_TO_WIN do
			CaptureObjective.grab(state, 2, 1, 1, CaptureThePumpkin)
			CaptureObjective.reachBase(state, 2, CaptureThePumpkin)
		end
		Expect.equal(state.winner, 1)
		Expect.falsy((CaptureObjective.grab(state, 1, 9, 2, CaptureThePumpkin)))
	end,

	["hoard: collect, deposit only at your bank, raid enemies, recover drops"] = function()
		local state = HoardLedger.new(4, { "src1", "src2" })
		Expect.truthy(HoardLedger.collect(state, "src1", 1, 0, PumpkinHoard))
		Expect.falsy(HoardLedger.collect(state, "src1", 2, 0, PumpkinHoard)) -- empty until refill
		Expect.falsy(HoardLedger.deposit(state, 1, 1, 2, PumpkinHoard)) -- not your bank
		Expect.truthy(HoardLedger.deposit(state, 1, 1, 1, PumpkinHoard))
		Expect.truthy(HoardLedger.raid(state, 5, 2, 1, PumpkinHoard))
		Expect.equal(state.banks[1], 0)
		Expect.falsy(HoardLedger.raid(state, 6, 3, 1, PumpkinHoard)) -- nothing left to steal
		HoardLedger.drop(state, 5)
		Expect.truthy(HoardLedger.recover(state, 7, PumpkinHoard))
		HoardLedger.refill(state, PumpkinHoard.RESPAWN_TIME)
		Expect.truthy(state.sources.src1.available)
		Expect.equal(state.stats[1].banked, 1)
		Expect.equal(state.stats[5].stolen, 1)
		Expect.equal(state.stats[7].recoveries, 1)
		Expect.equal(HoardLedger.winner(state, PumpkinHoard), nil)
	end,
}
