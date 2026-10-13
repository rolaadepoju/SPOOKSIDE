--!strict
-- The Hub's Current Game portal: what pressing Current Game would do right now, shown to every
-- player in the Hub without each of them reading the shared store. One server-wide snapshot of
-- the Casual listings is read every REFRESH_SECONDS (one MemoryStore list call per Hub, not per
-- player); each player's view re-runs the pure selection against that cached snapshot with their
-- own party size. The join itself (casual.join) always re-reads and re-checks with a seat hold, so
-- a stale portal can only ever look wrong, never let anyone in wrongly.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local CasualMatchRegistry = require(Shared.Matchmaking.CasualMatchRegistry)
local MatchTypes = require(Shared.Match.MatchTypes)
local CasualStore = require(script.Parent.CasualStore)
local PlatformServer = require(script.Parent.PlatformServer)

type Server = PlatformServer.Server

local HubPortal = {}

HubPortal.REFRESH_SECONDS = 10 -- TUNABLE (MemoryStore budget: 6 list calls/min per Hub)

-- What the Current Game panel shows. `kind`:
--   lobby       an existing match that has not started: fresh-match flow (loadout, ready, timer)
--   inProgress  an existing match mid-game: join-in-progress flow (quick loadout, safe spawn)
--   newGame     nothing suitable is open: pressing reserves a new match
--   unavailable nothing can be joined or created (no playable map, maintenance, store outage)
export type View = {
	kind: "lobby" | "inProgress" | "newGame" | "unavailable",
	modeId: string?,
	mapId: string?,
	phase: MatchTypes.Phase?,
	players: number?,
	capacity: number?,
	liveEndsAt: number?, -- server time; the client renders the countdown
	reason: string?, -- why unavailable (domain reason, shown via ErrorCodes on join)
	refreshedAt: number,
	stale: boolean, -- the last refresh failed; showing the previous snapshot
}

function HubPortal.refresh(server: Server, force: boolean?): boolean
	local ctx = server.ctx
	local now = ctx.clock.now()
	local portal = server.portal
	if not force and now - portal.refreshedAt < HubPortal.REFRESH_SECONDS then
		return false
	end
	portal.refreshedAt = now
	local ok, listings = CasualStore.snapshot(ctx)
	portal.ok = ok
	if ok then
		portal.listings = listings
	end
	return true
end

-- The portal for one player (party size decides whether a nearly full match still fits).
function HubPortal.view(server: Server, partySize: number): View
	local portal = server.portal
	local now = server.ctx.clock.now()
	local decision = CasualMatchRegistry.select(
		portal.listings,
		{ partySize = math.max(1, partySize), modeId = nil },
		server.live,
		now
	)
	local view: View = {
		kind = "unavailable",
		reason = decision.reason,
		modeId = decision.modeId,
		mapId = decision.mapId,
		refreshedAt = portal.refreshedAt,
		stale = not portal.ok,
	}
	if server.live.flags.maintenance == true then
		view.reason = "maintenance"
		return view
	end
	if decision.kind == "create" then
		view.kind = "newGame"
	elseif decision.kind == "join" then
		for _, listing in portal.listings do
			local record = listing.record
			if record.matchId == decision.matchId then
				view.kind = if decision.inProgress then "inProgress" else "lobby"
				view.modeId = record.mode
				view.mapId = record.map
				view.phase = record.phase
				view.players = record.players
				view.capacity = record.capacity
				view.liveEndsAt = listing.liveEndsAt
				view.reason = nil
				break
			end
		end
	end
	return view
end

return table.freeze(HubPortal)
