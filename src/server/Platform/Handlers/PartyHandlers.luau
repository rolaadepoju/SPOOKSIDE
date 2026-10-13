--!strict
-- party.* intents. The acting user is always the caller; targets must be players on this server
-- (cross-server invites are FUTURE). Membership, leadership and queue state live only in the
-- server's PartyRegistry.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local ErrorCodes = require(Shared.Platform.ErrorCodes)
local PartyRegistry = require(Shared.Parties.PartyRegistry)
local PlatformServer = require(script.Parent.Parent.PlatformServer)
local RankedStore = require(script.Parent.Parent.RankedStore)

type Server = PlatformServer.Server

local HUB = { "Hub" }

local PartyHandlers = {}

-- The party as members see it (no invite internals).
function PartyHandlers.view(party: PartyRegistry.Party?): { [string]: any }?
	if not party then
		return nil
	end
	return {
		partyId = party.partyId,
		leaderUserId = party.leaderUserId,
		members = table.clone(party.members),
		queueState = party.queueState,
	}
end

local function broadcast(server: Server, party: PartyRegistry.Party?, extra: { number }?)
	local view = PartyHandlers.view(party)
	local targets: { number } = if party then table.clone(party.members) else {}
	local more: { number } = extra or {}
	for _, userId in more do
		table.insert(targets, userId)
	end
	for _, userId in targets do
		server.ctx.push.send(userId, "party", { party = view })
	end
end

-- A membership change invalidates a party's queue ticket: cancel it in the shared store, not
-- just locally, so the old roster can never be matched.
function PartyHandlers.cancelQueue(server: Server, party: PartyRegistry.Party?)
	if not party or party.queueState ~= "queued" then
		return
	end
	local leader = party.leaderUserId
	RankedStore.cancel(server.ctx, leader)
	for _, member in party.members do
		server.queued[member] = nil
		server.ctx.push.send(member, "queue", { state = "idle" })
	end
end

local function result(server: Server, userId: number, why: string?): ErrorCodes.Result
	if why then
		return ErrorCodes.failReason("party", why)
	end
	return ErrorCodes.ok({
		party = PartyHandlers.view(PartyRegistry.partyOf(server.parties, userId)),
	})
end

function PartyHandlers.routes(): { [string]: any }
	return {
		["party.invite"] = {
			bucket = "partyInvite",
			roles = HUB,
			flag = "parties",
			handler = function(server: Server, userId: number, payload)
				local target = payload.targetUserId
				if not server.ctx.players.isHere(target) then
					return ErrorCodes.fail("PARTY_TARGET_UNAVAILABLE")
				end
				local invitation, why = PartyRegistry.invite(
					server.parties,
					userId,
					target,
					server.live,
					server.ctx.clock.now()
				)
				if invitation then
					server.ctx.push.send(target, "partyInvite", {
						partyId = invitation.partyId,
						fromUserId = userId,
						expiresAt = invitation.expiresAt,
					})
				end
				return result(server, userId, why)
			end,
		},
		["party.accept"] = {
			bucket = "party",
			roles = HUB,
			flag = "parties",
			handler = function(server: Server, userId: number, payload)
				local party, why = PartyRegistry.accept(
					server.parties,
					userId,
					payload.partyId,
					server.live,
					server.ctx.clock.now()
				)
				if party then
					broadcast(server, party)
				end
				return result(server, userId, why)
			end,
		},
		["party.decline"] = {
			bucket = "party",
			roles = HUB,
			handler = function(server: Server, userId: number, payload)
				return result(
					server,
					userId,
					PartyRegistry.decline(server.parties, userId, payload.partyId)
				)
			end,
		},
		["party.leave"] = {
			bucket = "party",
			handler = function(server: Server, userId: number)
				local before = PartyRegistry.partyOf(server.parties, userId)
				local others = if before then table.clone(before.members) else {}
				PartyHandlers.cancelQueue(server, before)
				local after, why = PartyRegistry.leave(server.parties, userId)
				if not why then
					broadcast(server, after, if after then nil else others)
				end
				return result(server, userId, why)
			end,
		},
		["party.kick"] = {
			bucket = "party",
			roles = HUB,
			handler = function(server: Server, userId: number, payload)
				local current = PartyRegistry.partyOf(server.parties, userId)
				if
					current
					and current.leaderUserId == userId
					and table.find(current.members, payload.targetUserId)
				then
					PartyHandlers.cancelQueue(server, current)
				end
				local after, why = PartyRegistry.kick(server.parties, userId, payload.targetUserId)
				if not why then
					broadcast(server, after, { payload.targetUserId })
				end
				return result(server, userId, why)
			end,
		},
		["party.transfer"] = {
			bucket = "party",
			roles = HUB,
			handler = function(server: Server, userId: number, payload)
				local why = PartyRegistry.transfer(server.parties, userId, payload.targetUserId)
				if not why then
					broadcast(server, PartyRegistry.partyOf(server.parties, userId))
				end
				return result(server, userId, why)
			end,
		},
	}
end

return table.freeze(PartyHandlers)
