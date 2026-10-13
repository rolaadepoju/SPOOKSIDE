--!strict
-- Parties across servers. Proportionate design: a party is OWNED by the one server its members
-- are on (an in-process PartyRegistry, single writer, no cross-server mutation). It only crosses
-- servers when it teleports together:
--
--   leaving server  depart()  → MemoryStore `parties` p:<PartyId> = snapshot + owner "travel"
--   arriving server adopt()   → atomically claims ownership (only one server can), rebuilds the
--                               party from members who actually arrived
--
-- Teleport data is NOT trusted for membership (clients can alter it): the snapshot comes from
-- the store, and the arriving server only accepts members physically on it. Cross-server
-- invitations (inviting a friend on another Hub) are FUTURE work over MessagingService; today an
-- invite needs both players on the same server.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PartyRegistry = require(ReplicatedStorage.Shared.Parties.PartyRegistry)
local Ports = require(script.Parent.Ports)

local PartyTravel = {}

PartyTravel.TTL = 180 -- a travelling party must be adopted within this window

local function key(partyId: string): string
	return "p:" .. partyId
end

function PartyTravel.depart(ctx: Ports.Context, party: PartyRegistry.Party): boolean
	return ctx.stores.parties.set(
		key(party.partyId),
		{ snapshot = PartyRegistry.snapshot(party), owner = "travel", from = ctx.jobId },
		PartyTravel.TTL
	)
end

-- Called when a player arrives whose server-side assignment names a party. Exactly one server
-- wins the claim; the rest get nil and the player stays solo there.
function PartyTravel.adopt(
	ctx: Ports.Context,
	registry: PartyRegistry.Registry,
	partyId: string,
	arrivingUserId: number
): PartyRegistry.Party?
	local snapshot: PartyRegistry.Snapshot? = nil
	ctx.stores.parties.update(key(partyId), function(old)
		snapshot = nil -- UpdateAsync may run this more than once
		if typeof(old) ~= "table" or (old.owner ~= "travel" and old.owner ~= ctx.jobId) then
			return nil
		end
		-- Only a member of the travelling party can make this server claim it: a forged party id
		-- in someone else's teleport data must not hijack the snapshot.
		if
			typeof(old.snapshot) ~= "table" or not table.find(old.snapshot.members, arrivingUserId)
		then
			return nil
		end
		snapshot = old.snapshot
		return { snapshot = old.snapshot, owner = ctx.jobId, from = old.from }
	end, PartyTravel.TTL)
	if not snapshot then
		return nil
	end
	return PartyRegistry.adopt(registry, snapshot, ctx.players.isHere, ctx.clock.now())
end

return table.freeze(PartyTravel)
