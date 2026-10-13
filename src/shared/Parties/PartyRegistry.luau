--!strict
-- Server-owned parties (docs/architecture/PLACE_AND_MATCH_ARCHITECTURE.md §8). A Hub server keeps
-- one registry; every operation names the acting user by their server-verified UserId, and the
-- registry decides membership, leadership, invitations and queue state. A client can only ask.
--
-- Rules:
--   * only the leader invites, transfers leadership, disbands, queues and sets a follow target;
--   * invitations expire; a second pending invite to the same user is a duplicate;
--   * the leader leaving hands leadership to the longest-standing member; a party left with one
--     member dissolves;
--   * any membership change cancels the party's queue (the ticket no longer matches the party);
--   * members not seen for `party.staleSeconds` are removed by `cleanup`.
--
-- Cross-server invites (MessagingService) and the Hub's own UI are adapters around this module.

local Shared = script.Parent.Parent
local LiveConfig = require(Shared.Flags.LiveConfig)
local FeatureFlags = require(Shared.Flags.FeatureFlags)
local ModeCatalog = require(Shared.Modes.ModeCatalog)

export type PartyQueueState = "idle" | "queued" | "teleporting"

export type Invitation = {
	partyId: string,
	fromUserId: number,
	toUserId: number,
	expiresAt: number,
}

export type Party = {
	partyId: string,
	leaderUserId: number,
	members: { number }, -- join order; the leader is always a member
	lastSeen: { [number]: number },
	queueState: PartyQueueState,
	queueKind: string?, -- "casual" | "ranked" | "custom" while queued
	followTarget: string?, -- server-side destination id members may follow (a Custom match id)
	createdAt: number,
}

export type Rejection =
	"partiesDisabled"
	| "self"
	| "notLeader"
	| "notMember"
	| "alreadyMember"
	| "alreadyInParty"
	| "duplicateInvite"
	| "noInvite"
	| "inviteExpired"
	| "partyFull"
	| "partyBusy"
	| "noParty"

export type Registry = {
	parties: { [string]: Party },
	byUser: { [number]: string },
	invites: { [number]: { [string]: Invitation } }, -- by invitee, then party
	idPrefix: string,
	nextId: number,
}

local PartyRegistry = {}

-- `idPrefix` should be unique per server (e.g. the JobId) so party ids never collide across Hubs.
function PartyRegistry.new(idPrefix: string): Registry
	return { parties = {}, byUser = {}, invites = {}, idPrefix = idPrefix, nextId = 1 }
end

function PartyRegistry.partyOf(registry: Registry, userId: number): Party?
	local id = registry.byUser[userId]
	return if id then registry.parties[id] else nil
end

local function create(registry: Registry, leader: number, now: number): Party
	local partyId = string.format("%s-p%d", registry.idPrefix, registry.nextId)
	registry.nextId += 1
	local party: Party = {
		partyId = partyId,
		leaderUserId = leader,
		members = { leader },
		lastSeen = { [leader] = now },
		queueState = "idle",
		queueKind = nil,
		followTarget = nil,
		createdAt = now,
	}
	registry.parties[partyId] = party
	registry.byUser[leader] = partyId
	return party
end

local function dropInvitesFor(registry: Registry, partyId: string)
	for invitee, byParty in registry.invites do
		byParty[partyId] = nil
		if next(byParty) == nil then
			registry.invites[invitee] = nil
		end
	end
end

local function dissolve(registry: Registry, party: Party)
	for _, member in party.members do
		registry.byUser[member] = nil
	end
	registry.parties[party.partyId] = nil
	dropInvitesFor(registry, party.partyId)
end

local function resetQueue(party: Party)
	party.queueState = "idle"
	party.queueKind = nil
end

-- `from` invites `to`. Creates a party for `from` if they have none.
function PartyRegistry.invite(
	registry: Registry,
	from: number,
	to: number,
	config: LiveConfig.Config,
	now: number
): (Invitation?, Rejection?)
	if not FeatureFlags.enabled(config.flags, "parties") then
		return nil, "partiesDisabled"
	end
	if from == to then
		return nil, "self"
	end
	local party = PartyRegistry.partyOf(registry, from)
	if party and party.leaderUserId ~= from then
		return nil, "notLeader"
	end
	if party and table.find(party.members, to) then
		return nil, "alreadyMember"
	end
	if party and party.queueState ~= "idle" then
		return nil, "partyBusy"
	end
	if party and #party.members >= config.settings.party.maxSize then
		return nil, "partyFull"
	end
	if party then
		local pending = registry.invites[to]
		local existing = pending and pending[party.partyId]
		if existing and existing.expiresAt >= now then
			return nil, "duplicateInvite"
		end
	end
	local target = party or create(registry, from, now)
	target.lastSeen[from] = now
	local invitation: Invitation = {
		partyId = target.partyId,
		fromUserId = from,
		toUserId = to,
		expiresAt = now + config.settings.party.inviteTtlSeconds,
	}
	local pending = registry.invites[to] or {}
	pending[target.partyId] = invitation
	registry.invites[to] = pending
	return invitation, nil
end

local function takeInvite(registry: Registry, to: number, partyId: string): Invitation?
	local pending = registry.invites[to]
	local invitation = pending and pending[partyId]
	if pending and invitation then
		pending[partyId] = nil
		if next(pending) == nil then
			registry.invites[to] = nil
		end
	end
	return invitation
end

function PartyRegistry.accept(
	registry: Registry,
	to: number,
	partyId: string,
	config: LiveConfig.Config,
	now: number
): (Party?, Rejection?)
	local invitation = takeInvite(registry, to, partyId)
	if not invitation then
		return nil, "noInvite"
	end
	if invitation.expiresAt < now then
		return nil, "inviteExpired"
	end
	local party = registry.parties[partyId]
	if not party then
		return nil, "noParty"
	end
	if registry.byUser[to] then
		return nil, "alreadyInParty"
	end
	if #party.members >= config.settings.party.maxSize then
		return nil, "partyFull"
	end
	if party.queueState ~= "idle" then
		return nil, "partyBusy"
	end
	table.insert(party.members, to)
	party.lastSeen[to] = now
	registry.byUser[to] = partyId
	return party, nil
end

function PartyRegistry.decline(registry: Registry, to: number, partyId: string): Rejection?
	return if takeInvite(registry, to, partyId) then nil else "noInvite"
end

-- Removes `userId`. Returns the party afterwards (nil if it dissolved).
function PartyRegistry.leave(registry: Registry, userId: number): (Party?, Rejection?)
	local party = PartyRegistry.partyOf(registry, userId)
	if not party then
		return nil, "notMember"
	end
	local index = table.find(party.members, userId)
	if index then
		table.remove(party.members, index)
	end
	party.lastSeen[userId] = nil
	registry.byUser[userId] = nil
	resetQueue(party)
	if #party.members <= 1 then
		dissolve(registry, party)
		return nil, nil
	end
	if party.leaderUserId == userId then
		party.leaderUserId = party.members[1]
	end
	return party, nil
end

-- The leader removes a member. A party left with one member dissolves.
function PartyRegistry.kick(
	registry: Registry,
	leader: number,
	target: number
): (Party?, Rejection?)
	local party = PartyRegistry.partyOf(registry, leader)
	if not party then
		return nil, "notMember"
	end
	if party.leaderUserId ~= leader then
		return nil, "notLeader"
	end
	if target == leader then
		return nil, "self"
	end
	if not table.find(party.members, target) then
		return nil, "notMember"
	end
	return PartyRegistry.leave(registry, target)
end

-- What travels with a party between servers (MemoryStore snapshot, see the platform PartyTravel
-- adapter). Invitations and queue state do not travel.
export type Snapshot = { partyId: string, leaderUserId: number, members: { number } }

function PartyRegistry.snapshot(party: Party): Snapshot
	return {
		partyId = party.partyId,
		leaderUserId = party.leaderUserId,
		members = table.clone(party.members),
	}
end

-- Re-creates a travelled party on this server with only the members actually present (`here`).
-- Members who did not arrive are dropped; a leader who did not arrive is replaced. Returns nil
-- when fewer than two members made it or one of them is already in another party here.
function PartyRegistry.adopt(
	registry: Registry,
	snapshot: Snapshot,
	here: (number) -> boolean,
	now: number
): Party?
	local existing = registry.parties[snapshot.partyId]
	if existing then
		-- Later arrivals join the party already rebuilt here.
		for _, member in snapshot.members do
			if here(member) and registry.byUser[member] == nil then
				table.insert(existing.members, member)
				existing.lastSeen[member] = now
				registry.byUser[member] = snapshot.partyId
			end
		end
		return existing
	end
	local members = {}
	for _, member in snapshot.members do
		if here(member) and registry.byUser[member] == nil and not table.find(members, member) then
			table.insert(members, member)
		end
	end
	if #members < 2 then
		return nil
	end
	local leader = if table.find(members, snapshot.leaderUserId)
		then snapshot.leaderUserId
		else members[1]
	local lastSeen = {}
	for _, member in members do
		lastSeen[member] = now
		registry.byUser[member] = snapshot.partyId
	end
	local party: Party = {
		partyId = snapshot.partyId,
		leaderUserId = leader,
		members = members,
		lastSeen = lastSeen,
		queueState = "idle",
		queueKind = nil,
		followTarget = nil,
		createdAt = now,
	}
	registry.parties[snapshot.partyId] = party
	return party
end

function PartyRegistry.transfer(registry: Registry, leader: number, newLeader: number): Rejection?
	local party = PartyRegistry.partyOf(registry, leader)
	if not party then
		return "notMember"
	end
	if party.leaderUserId ~= leader then
		return "notLeader"
	end
	if not table.find(party.members, newLeader) then
		return "notMember"
	end
	party.leaderUserId = newLeader
	return nil
end

function PartyRegistry.disband(registry: Registry, leader: number): Rejection?
	local party = PartyRegistry.partyOf(registry, leader)
	if not party then
		return "notMember"
	end
	if party.leaderUserId ~= leader then
		return "notLeader"
	end
	dissolve(registry, party)
	return nil
end

-- The server saw this member (heartbeat from presence, not from a client claim).
function PartyRegistry.touch(registry: Registry, userId: number, now: number)
	local party = PartyRegistry.partyOf(registry, userId)
	if party then
		party.lastSeen[userId] = now
	end
end

-- Removes stale members and expired invitations. Returns the removed user ids.
function PartyRegistry.cleanup(
	registry: Registry,
	config: LiveConfig.Config,
	now: number
): { number }
	local removed = {}
	local stale = config.settings.party.staleSeconds
	for _, party in registry.parties do
		for _, member in table.clone(party.members) do
			local seen = party.lastSeen[member] or party.createdAt
			if now - seen > stale then
				table.insert(removed, member)
			end
		end
	end
	for _, member in removed do
		PartyRegistry.leave(registry, member)
	end
	for invitee, byParty in registry.invites do
		for partyId, invitation in byParty do
			if invitation.expiresAt < now then
				byParty[partyId] = nil
			end
		end
		if next(byParty) == nil then
			registry.invites[invitee] = nil
		end
	end
	table.sort(removed)
	return removed
end

export type QueueKind = "casual" | "ranked" | "custom"

-- Whether this party may queue together for `kind` in `modeId`. Ranked FFA is solo queue;
-- team Ranked takes parties up to one team. Casual and Custom take parties that fit the room.
function PartyRegistry.queueEligibility(
	party: Party,
	kind: QueueKind,
	modeId: string,
	roomLeft: number?
): string?
	local mode = ModeCatalog.get(modeId)
	if not mode then
		return "unknownMode"
	end
	local size = #party.members
	if kind == "ranked" then
		if not mode.rankedEligible then
			return "modeNotRanked"
		end
		if size > 1 and not mode.rankedParties then
			return "partyNotAllowed"
		end
		if size > mode.teamSize then
			return "partyTooLarge"
		end
	end
	if size > mode.maxPlayers or (roomLeft ~= nil and size > roomLeft) then
		return "noRoom"
	end
	return nil
end

function PartyRegistry.setQueue(
	registry: Registry,
	leader: number,
	state: PartyQueueState,
	kind: QueueKind?
): Rejection?
	local party = PartyRegistry.partyOf(registry, leader)
	if not party then
		return "noParty"
	end
	if party.leaderUserId ~= leader then
		return "notLeader"
	end
	party.queueState = state
	party.queueKind = if state == "idle" then nil else kind
	return nil
end

-- Everyone who travels in one TeleportAsync call, leader first.
function PartyRegistry.teleportGroup(party: Party): { number }
	local group = { party.leaderUserId }
	for _, member in party.members do
		if member ~= party.leaderUserId then
			table.insert(group, member)
		end
	end
	return group
end

-- The leader entered a Custom match; members may follow to the same server-side destination.
function PartyRegistry.setFollow(registry: Registry, leader: number, target: string?): Rejection?
	local party = PartyRegistry.partyOf(registry, leader)
	if not party then
		return "noParty"
	end
	if party.leaderUserId ~= leader then
		return "notLeader"
	end
	party.followTarget = target
	return nil
end

function PartyRegistry.followTargetFor(registry: Registry, userId: number): string?
	local party = PartyRegistry.partyOf(registry, userId)
	return if party then party.followTarget else nil
end

return table.freeze(PartyRegistry)
