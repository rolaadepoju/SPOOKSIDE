--!strict
-- The Hub's Casual rotation scheduler (Matchmaking/CasualRotation).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)
local CasualRotation = require(ReplicatedStorage.Shared.Matchmaking.CasualRotation)

local KEEP_CS = { modeId = "keep_the_pumpkin", mapId = "crooked_suburb" }
local KEEP_LT = { modeId = "keep_the_pumpkin", mapId = "last_train" }
local CAP_LT = { modeId = "capture_the_pumpkin", mapId = "last_train" }
local ROTATION = { KEEP_CS, KEEP_LT, CAP_LT }

local function mins(modeId: string): number
	return if modeId == "capture_the_pumpkin" then 4 else 1
end

local function allReady(): boolean
	return true
end

return {
	["avoids repeating the last map and mode when another pair allows it"] = function()
		local choice = CasualRotation.next(ROTATION, KEEP_CS, 8, mins, allReady) :: any
		Expect.equal(choice.entry, CAP_LT, "a different map AND a different mode")
		local after = CasualRotation.next(ROTATION, CAP_LT, 8, mins, allReady) :: any
		Expect.equal(after.entry, KEEP_CS)
	end,

	["below Capture's minimum the round plays Keep, with the reason"] = function()
		local choice = CasualRotation.next(ROTATION, KEEP_CS, 3, mins, allReady) :: any
		Expect.equal(choice.entry, KEEP_LT, "a different map at least")
		Expect.equal(choice.reason, "population")
	end,

	["only verified-ready pairs are chosen"] = function()
		local onlySuburb = function(entry: any): boolean
			return entry.mapId == "crooked_suburb"
		end
		local choice = CasualRotation.next(ROTATION, KEEP_CS, 8, mins, onlySuburb) :: any
		Expect.equal(choice.entry, KEEP_CS)
		Expect.equal(choice.reason, "onlyChoice")
	end,

	["nothing ready and nothing fitting falls back to a ready Keep pair, else nil"] = function()
		local keepOnly = function(entry: any): boolean
			return entry.modeId == "keep_the_pumpkin" and entry.mapId == "crooked_suburb"
		end
		local choice = CasualRotation.next({ CAP_LT, KEEP_CS }, nil, 0, function()
			return 99
		end, keepOnly) :: any
		Expect.equal(choice.entry, KEEP_CS)
		Expect.equal(choice.reason, "fallback")
		Expect.equal(
			CasualRotation.next({ CAP_LT }, nil, 8, mins, function()
				return false
			end),
			nil
		)
	end,

	["deterministic for the same inputs"] = function()
		local a = CasualRotation.next(ROTATION, KEEP_LT, 8, mins, allReady) :: any
		local b = CasualRotation.next(ROTATION, KEEP_LT, 8, mins, allReady) :: any
		Expect.equal(a.entry, b.entry)
	end,

	["preview names the pair the rotation will pick after the running round"] = function()
		local preview = CasualRotation.preview(ROTATION, KEEP_CS, KEEP_CS, 8, mins, allReady)
		local chosen = CasualRotation.next(ROTATION, KEEP_CS, 8, mins, allReady) :: any
		Expect.equal(preview, chosen.entry, "the same inputs give the same answer")
	end,

	["preview skips Capture below its minimum population"] = function()
		local preview = CasualRotation.preview(ROTATION, KEEP_CS, KEEP_CS, 2, mins, allReady)
		Expect.equal(preview, KEEP_LT)
	end,

	["preview returns the pair the host already prepared"] = function()
		-- playing already names the prepared next pair while the old round shows its results.
		local preview = CasualRotation.preview(ROTATION, CAP_LT, KEEP_CS, 2, mins, allReady)
		Expect.equal(preview, CAP_LT, "the prepared pair, whatever the population says now")
	end,

	["preview is nil when nothing is ready"] = function()
		local none = function(): boolean
			return false
		end
		Expect.equal(CasualRotation.preview(ROTATION, KEEP_CS, KEEP_CS, 8, mins, none), nil)
	end,
}
