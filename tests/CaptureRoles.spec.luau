--!strict
-- Capture role hints (UX/CaptureRoles): every launch monster has one, compact enough for a phone.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)

local Shared = ReplicatedStorage.Shared
local CaptureRoles = require(Shared.UX.CaptureRoles)
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)
local MonsterSelectView = require(Shared.UX.MonsterSelectView)

return {
	["every playable monster has a Capture hint"] = function()
		local count = 0
		for _, def in MonsterCatalog.playable() do
			count += 1
			local hint = CaptureRoles.hint(def.id)
			Expect.truthy(hint ~= nil and #hint > 0)
		end
		Expect.equal(count, 10)
	end,

	["no hint exceeds the phone length and none is for an unknown monster"] = function()
		for id, hint in CaptureRoles.HINTS do
			Expect.truthy(MonsterCatalog.get(id) ~= nil)
			Expect.truthy(#hint <= CaptureRoles.MAX_LENGTH)
		end
	end,

	["the mode blurb is one phone-length line"] = function()
		Expect.truthy(#CaptureRoles.MODE_BLURB <= CaptureRoles.MAX_LENGTH)
	end,

	["Monster Select exposes the hint"] = function()
		Expect.equal(MonsterSelectView.captureHint("vampire"), CaptureRoles.hint("vampire"))
		Expect.equal(MonsterSelectView.captureHint("nobody"), nil)
	end,
}
