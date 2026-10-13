--!strict
-- Regression: hit presentation keys on the attacker and the confirmed hit, never on the victim's
-- monster (the Werewolf Ink Snap used to fire only on Werewolf victims).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)
local HitEvents = require(ReplicatedStorage.Shared.Gameplay.HitEvents)

local WOLF_ID = 1
local wolf, witch, ghost, skeleton = "wolfModel", "witchModel", "ghostModel", "skeletonModel"

local function frame(stamps: { [string]: { number } }): { HitEvents.Observation }
	local list = {}
	for _, victim in { wolf, witch, ghost, skeleton } do
		local entry = stamps[victim] or { 0, 0 }
		table.insert(list, { victim = victim, stamp = entry[1], attacker = entry[2] })
	end
	return list
end

return {
	["a werewolf's confirmed hit is seen on a victim of any monster"] = function()
		for _, victim in { witch, ghost, skeleton, wolf } do
			local tracker = HitEvents.new()
			HitEvents.update(tracker, frame({}))
			local events = HitEvents.update(tracker, frame({ [victim] = { 12.5, WOLF_ID } }))
			local hit = HitEvents.firstBy(events, WOLF_ID, "otherWolfModel")
			Expect.truthy(hit, "victim " .. victim)
			Expect.equal((hit :: HitEvents.Event).victim, victim)
		end
	end,

	["hits by someone else, or old hits, are not the werewolf's contact"] = function()
		local tracker = HitEvents.new()
		HitEvents.update(tracker, frame({ [witch] = { 5, WOLF_ID } })) -- before tracking: ignored
		local events =
			HitEvents.update(tracker, frame({ [witch] = { 5, WOLF_ID }, [ghost] = { 9, 7 } }))
		Expect.equal(HitEvents.firstBy(events, WOLF_ID, wolf), nil)
		Expect.truthy(HitEvents.firstBy(events, 7, wolf), "the other attacker's hit")
	end,

	["environment and burst hits (attacker 0) never trigger hit presentation"] = function()
		local tracker = HitEvents.new()
		HitEvents.update(tracker, frame({}))
		Expect.equal(#HitEvents.update(tracker, frame({ [witch] = { 3, 0 } })), 0)
	end,

	["an attacker never contacts itself, and departed actors are pruned"] = function()
		local tracker = HitEvents.new()
		HitEvents.update(tracker, frame({}))
		local events = HitEvents.update(tracker, frame({ [wolf] = { 4, WOLF_ID } }))
		Expect.equal(HitEvents.firstBy(events, WOLF_ID, wolf), nil)
		HitEvents.prune(tracker, { [witch] = true })
		Expect.equal(tracker.last[ghost], nil)
		Expect.truthy(tracker.last[witch] ~= nil)
	end,
}
