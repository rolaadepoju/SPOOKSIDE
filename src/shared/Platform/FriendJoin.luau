--!strict
-- Join Friend: the pure decision (owner launch directive 2026-10-19). A player may join a friend's
-- HUB server when:
--   * the server's own routing says the requester belongs in the Hub (Routing/PlayerRouting: the
--     tutorial is complete and the account graduated; nobody skips First Knock or THE YARD);
--   * the two are friends (checked by the server, never the client);
--   * the friend's location comes from the platform's own presence registry (a Hub server wrote
--     it recently), never from client-sent ids: a JobId is a public Hub instance, never a reserved
--     access code, and Ranked/Custom servers are never joinable this way;
--   * the requester is not already there, not mid-teleport and not in a round.
-- The destination Hub routes every arrival again (Platform/ArrivalRouter), so a stale decision can
-- never land an ineligible player in the Hub.

export type Presence = { jobId: string, placeId: number, role: string, at: number }

export type Facts = {
	belongsInHub: boolean, -- PlayerRouting for the requester's loaded profile
	areFriends: boolean,
	presence: Presence?, -- the friend's registry entry (nil: not in any Hub)
	hubPlaceId: number?, -- this universe's Hub place (PlaceDirectory)
	thisJobId: string,
	now: number,
	busy: boolean, -- teleport pending, queued, or in a round
}

export type Code =
	"FRIEND_JOIN_LOCKED"
	| "FRIEND_NOT_FRIENDS"
	| "FRIEND_NOT_IN_HUB"
	| "FRIEND_SAME_SERVER"
	| "FRIEND_JOIN_BUSY"

local FriendJoin = {}

-- A presence entry older than this is not trusted (the friend may have left).
FriendJoin.PRESENCE_MAX_AGE = 90
FriendJoin.PRESENCE_TTL = 120
FriendJoin.PRESENCE_REFRESH = 30

local function validJobId(id: any): boolean
	return typeof(id) == "string"
		and #id >= 8
		and #id <= 64
		and string.match(id, "^[%w%-]+$") ~= nil
end

-- Whether a stored presence entry is well formed and fresh.
function FriendJoin.fresh(presence: any, now: number): boolean
	return typeof(presence) == "table"
		and validJobId(presence.jobId)
		and typeof(presence.placeId) == "number"
		and typeof(presence.role) == "string"
		and typeof(presence.at) == "number"
		and now - presence.at <= FriendJoin.PRESENCE_MAX_AGE
		and presence.at <= now + 5
end

-- nil when the join may go ahead, else the refusal code.
function FriendJoin.decide(facts: Facts): Code?
	if not facts.belongsInHub then
		return "FRIEND_JOIN_LOCKED"
	end
	if not facts.areFriends then
		return "FRIEND_NOT_FRIENDS"
	end
	local presence = facts.presence
	if
		presence == nil
		or not FriendJoin.fresh(presence, facts.now)
		or presence.role ~= "Hub"
		or facts.hubPlaceId == nil
		or presence.placeId ~= facts.hubPlaceId
	then
		return "FRIEND_NOT_IN_HUB"
	end
	if presence.jobId == facts.thisJobId then
		return "FRIEND_SAME_SERVER"
	end
	if facts.busy then
		return "FRIEND_JOIN_BUSY"
	end
	return nil
end

return table.freeze(FriendJoin)
