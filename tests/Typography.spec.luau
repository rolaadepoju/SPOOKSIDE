--!strict
-- The one typeface definition (Shared/UX/Typography): the display face is TEMP_FONT until the
-- custom SPOOKSIDE Display typeface exists, and dense text has its own readable companion face.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)
local Typography = require(ReplicatedStorage.Shared.UX.Typography)

local WEIGHTS = {
	"Thin",
	"ExtraLight",
	"Light",
	"Regular",
	"Medium",
	"SemiBold",
	"Bold",
	"ExtraBold",
	"Heavy",
}

return {
	["the display face is marked TEMP_FONT, never presented as final branding"] = function()
		Expect.equal(Typography.DISPLAY.status, "TEMP_FONT")
		Expect.truthy(string.find(Typography.DISPLAY.note, "SPOOKSIDE Display", 1, true))
	end,

	["dense text uses a separate readable companion face"] = function()
		Expect.truthy(Typography.COMPANION.family ~= Typography.DISPLAY.family)
		Expect.truthy(Typography.COMPANION.status ~= "TEMP_FONT")
	end,

	["every weight is a real FontWeight name"] = function()
		local faces = { Typography.DISPLAY, Typography.COMPANION, Typography.NOTE }
		for _, entry in faces do
			Expect.truthy(table.find(WEIGHTS, entry.weight), entry.family)
		end
		for role, weight in Typography.COMPANION_WEIGHTS do
			Expect.truthy(table.find(WEIGHTS, weight), role)
		end
	end,
}
