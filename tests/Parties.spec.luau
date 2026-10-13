--!strict
-- Server-owned party domain.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)

local LiveConfig = require(Shared.Flags.LiveConfig)
local PartyRegistry = require(Shared.Parties.PartyRegistry)

local CONFIG = LiveConfig.default() -- max 4, invites live 60 s, stale after 120 s

local function partyOf(members: { number })
	local registry = PartyRegistry.new("hub1")
	for index = 2, #members do
		local invitation = PartyRegistry.invite(registry, members[1], members[index], CONFIG, 0)
		assert(invitation, "invite failed")
		assert(
			PartyRegistry.accept(registry, members[index], invitation.partyId, CONFIG, 1),
			"accept failed"
		)
	end
	return registry, PartyRegistry.partyOf(registry, members[1]) :: PartyRegistry.Party
end

return {
	["invite creates a party and accept joins it"] = function()
		local registry, party = partyOf({ 1, 2 })
		Expect.equal(party.leaderUserId, 1)
		Expect.deepEqual(party.members, { 1, 2 })
		Expect.equal(PartyRegistry.partyOf(registry, 2), party)
	end,

	["duplicate invites and self invites are rejected"] = function()
		local registry = PartyRegistry.new("hub1")
		Expect.truthy(PartyRegistry.invite(registry, 1, 2, CONFIG, 0))
		local _, dup = PartyRegistry.invite(registry, 1, 2, CONFIG, 5)
		Expect.equal(dup, "duplicateInvite")
		local _, me = PartyRegistry.invite(registry, 1, 1, CONFIG, 5)
		Expect.equal(me, "self")
		-- After expiry a fresh invite is allowed.
		Expect.truthy(PartyRegistry.invite(registry, 1, 2, CONFIG, 100))
	end,

	["invalid accepts: no invite, expired, already in a party, wrong party"] = function()
		local registry = PartyRegistry.new("hub1")
		local invitation =
			PartyRegistry.invite(registry, 1, 2, CONFIG, 0) :: PartyRegistry.Invitation
		local _, noInvite = PartyRegistry.accept(registry, 3, invitation.partyId, CONFIG, 1)
		Expect.equal(noInvite, "noInvite")
		local _, expired = PartyRegistry.accept(registry, 2, invitation.partyId, CONFIG, 61)
		Expect.equal(expired, "inviteExpired")

		local other = PartyRegistry.invite(registry, 5, 6, CONFIG, 0) :: PartyRegistry.Invitation
		PartyRegistry.accept(registry, 6, other.partyId, CONFIG, 1)
		local again = PartyRegistry.invite(registry, 1, 6, CONFIG, 2) :: PartyRegistry.Invitation
		local _, busy = PartyRegistry.accept(registry, 6, again.partyId, CONFIG, 3)
		Expect.equal(busy, "alreadyInParty")
		Expect.equal(PartyRegistry.decline(registry, 2, "nope"), "noInvite")
	end,

	["only the leader invites; max size is enforced"] = function()
		local registry, party = partyOf({ 1, 2, 3, 4 })
		local _, notLeader = PartyRegistry.invite(registry, 2, 9, CONFIG, 5)
		Expect.equal(notLeader, "notLeader")
		local _, full = PartyRegistry.invite(registry, 1, 9, CONFIG, 5)
		Expect.equal(full, "partyFull")
		Expect.equal(#party.members, 4)
	end,

	["a member leaving keeps the party; leader leaving hands over to the longest member"] = function()
		local registry, party = partyOf({ 1, 2, 3 })
		PartyRegistry.leave(registry, 2)
		Expect.deepEqual(party.members, { 1, 3 })
		local after = PartyRegistry.leave(registry, 1)
		Expect.equal(after, nil) -- one member left: the party dissolves
		Expect.equal(PartyRegistry.partyOf(registry, 3), nil)

		local registry2, party2 = partyOf({ 1, 2, 3 })
		PartyRegistry.leave(registry2, 1)
		Expect.equal(party2.leaderUserId, 2)
	end,

	["leader transfer and disband are leader-only"] = function()
		local registry, party = partyOf({ 1, 2, 3 })
		Expect.equal(PartyRegistry.transfer(registry, 2, 3), "notLeader")
		Expect.equal(PartyRegistry.transfer(registry, 1, 99), "notMember")
		Expect.equal(PartyRegistry.transfer(registry, 1, 3), nil)
		Expect.equal(party.leaderUserId, 3)
		Expect.equal(PartyRegistry.disband(registry, 1), "notLeader")
		Expect.equal(PartyRegistry.disband(registry, 3), nil)
		Expect.equal(PartyRegistry.partyOf(registry, 1), nil)
	end,

	["stale members and expired invites are cleaned up"] = function()
		local registry, party = partyOf({ 1, 2, 3 })
		PartyRegistry.invite(registry, 1, 7, CONFIG, 1)
		PartyRegistry.touch(registry, 1, 100)
		PartyRegistry.touch(registry, 3, 100)
		Expect.deepEqual(PartyRegistry.cleanup(registry, CONFIG, 130), { 2 })
		Expect.deepEqual(party.members, { 1, 3 })
		Expect.equal(registry.invites[7], nil)
	end,

	["membership changes cancel the party's queue"] = function()
		local registry, party = partyOf({ 1, 2, 3 })
		Expect.equal(PartyRegistry.setQueue(registry, 2, "queued", "casual"), "notLeader")
		PartyRegistry.setQueue(registry, 1, "queued", "casual")
		local _, busy = PartyRegistry.invite(registry, 1, 9, CONFIG, 5)
		Expect.equal(busy, "partyBusy")
		PartyRegistry.leave(registry, 3)
		Expect.equal(party.queueState, "idle")
	end,

	["queue eligibility: FFA Ranked rejects parties, team Ranked and Casual accept"] = function()
		local _, party = partyOf({ 1, 2 })
		Expect.equal(
			PartyRegistry.queueEligibility(party, "ranked", "keep_the_pumpkin"),
			"partyNotAllowed"
		)
		Expect.equal(PartyRegistry.queueEligibility(party, "ranked", "capture_the_pumpkin"), nil)
		Expect.equal(PartyRegistry.queueEligibility(party, "casual", "keep_the_pumpkin", 5), nil)
		Expect.equal(
			PartyRegistry.queueEligibility(party, "casual", "keep_the_pumpkin", 1),
			"noRoom"
		)
		Expect.equal(
			PartyRegistry.queueEligibility(party, "ranked", "pumpkin_hoard"),
			"modeNotRanked"
		)
	end,

	["teleport group and Custom follow"] = function()
		local registry, party = partyOf({ 1, 2, 3 })
		PartyRegistry.transfer(registry, 1, 3)
		Expect.deepEqual(PartyRegistry.teleportGroup(party), { 3, 1, 2 })
		Expect.equal(PartyRegistry.setFollow(registry, 1, "custom-match-1"), "notLeader")
		PartyRegistry.setFollow(registry, 3, "custom-match-1")
		Expect.equal(PartyRegistry.followTargetFor(registry, 2), "custom-match-1")
	end,

	["parties can be switched off live"] = function()
		local off = LiveConfig.resolve({ parties = false }, nil, nil)
		local _, why = PartyRegistry.invite(PartyRegistry.new("hub1"), 1, 2, off, 0)
		Expect.equal(why, "partiesDisabled")
	end,
}
