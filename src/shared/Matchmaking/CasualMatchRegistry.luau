--!strict
-- The Main Hub "Current Game" policy (docs/architecture/PLACE_AND_MATCH_ARCHITECTURE.md §4–5).
-- Casual Match servers publish a listing (their MatchRecord plus server metadata) with a
-- heartbeat; a Hub asks `select` for a suitable joinable match for a player or party, or gets a
-- request to reserve a new one.
--
-- This module is matching POLICY plus an in-memory registry with the same shape the MemoryStore
-- adapter will have (`match/<MatchId>` with a TTL). It never talks to Roblox services. Listings
-- come only from Match servers through the server-side store; a client never supplies registry
-- state, and records read back from storage are shape-checked with `parseListing`.

local Shared = script.Parent.Parent
local FeatureFlags = require(Shared.Flags.FeatureFlags)
local LiveConfig = require(Shared.Flags.LiveConfig)
local MapCatalog = require(Shared.Catalog.MapCatalog)
local MatchLifecycle = require(Shared.Match.MatchLifecycle)
local MatchTypes = require(Shared.Match.MatchTypes)
local Participation = require(Shared.Match.Participation)
local ModeCatalog = require(Shared.Modes.ModeCatalog)
local MatchMapRules = require(script.Parent.MatchMapRules)

export type JoinInProgressPolicy = MatchTypes.JoinPolicy

-- A Match server's published state. `liveEndsAt` is the server time the Live phase ends (from
-- the match timer) so the Hub can respect the join-in-progress cut-off.
export type Listing = {
	record: MatchTypes.MatchRecord,
	region: string?,
	liveEndsAt: number?,
}

export type Rejection =
	"notCasual"
	| "stale"
	| "full"
	| "noRoomForParty"
	| "ending"
	| "notJoinable"
	| "joinCutoff"
	| "modeMismatch"
	| "contentDisabled"

export type Request = {
	partySize: number,
	modeId: string?, -- nil: any playable mode
	region: string?, -- preferred, not required
}

export type Decision = {
	kind: "join" | "create" | "unavailable",
	matchId: string?,
	inProgress: boolean, -- join-in-progress flow instead of the fresh-match flow
	modeId: string?,
	mapId: string?,
	reason: string?,
}

local CasualMatchRegistry = {}

CasualMatchRegistry.DEFAULT_MODE = "keep_the_pumpkin"

local ENDING_PHASES: { [string]: boolean } = {
	Ending = true,
	Outro = true,
	Podium = true,
	Scoreboard = true,
	Rewards = true,
	Closed = true,
}

-- Seconds of travel and loading between the Hub's choice and the joiner playing (TUNABLE).
CasualMatchRegistry.JOIN_TRAVEL_MARGIN_SECONDS = 15

-- No join-in-progress once less Live time remains than a joiner needs to count as a participant
-- (Match/Participation: 0.35 of the Live length, 84 s of a 240 s match) plus the travel margin:
-- "if we let you in, you can earn" (C-59). LiveConfig's `casual.joinCutoffSeconds` stays a floor;
-- no reward or participation number changes.
function CasualMatchRegistry.joinCutoffSeconds(config: LiveConfig.Config): number
	local liveSeconds = MatchLifecycle.DEFAULT_DURATIONS.Live
	local earnable = Participation.thresholdSeconds(liveSeconds)
		+ CasualMatchRegistry.JOIN_TRAVEL_MARGIN_SECONDS
	return math.max(config.settings.casual.joinCutoffSeconds, earnable)
end

-- Why `listing` cannot take this request right now, or nil when it can.
function CasualMatchRegistry.evaluate(
	listing: Listing,
	request: Request,
	config: LiveConfig.Config,
	now: number
): Rejection?
	local record = listing.record
	local disabled = FeatureFlags.disabledSet(config.flags)
	-- Seats asked for. The adapter counts the party server-side; a bogus size still takes a seat.
	local seats = math.max(1, math.floor(request.partySize))
	if record.matchType ~= "Casual" then
		return "notCasual"
	end
	if now - record.heartbeatAt > config.settings.casual.heartbeatTtlSeconds then
		return "stale"
	end
	if request.modeId and record.mode ~= request.modeId then
		return "modeMismatch"
	end
	if
		not ModeCatalog.isPlayable(record.mode, disabled)
		or MatchMapRules.refusal(record.map, record.mode, "Casual", config) ~= nil
	then
		return "contentDisabled"
	end
	if ENDING_PHASES[record.phase] then
		return "ending"
	end
	if record.players >= record.capacity then
		return "full"
	end
	if record.players + seats > record.capacity then
		return "noRoomForParty"
	end
	if record.phase == "Live" then
		if not FeatureFlags.enabled(config.flags, "joinInProgress") then
			return "notJoinable"
		end
		local endsAt = listing.liveEndsAt
		if endsAt and endsAt - now < CasualMatchRegistry.joinCutoffSeconds(config) then
			return "joinCutoff"
		end
	end
	-- MatchTypes owns the phase/policy/capacity rule (Ranked and closed policies never accept);
	-- asking for the party's last seat covers every seat before it.
	if
		not MatchTypes.acceptsJoiner(
			record.matchType,
			record.phase,
			record.joinPolicy,
			record.players + seats - 1,
			record.capacity
		)
	then
		return "notJoinable"
	end
	return nil
end

-- Lower sorts first: same region, then fresh lobbies before matches in progress, then the fuller
-- match (fill servers instead of spreading players thin), then matchId for determinism.
local function better(a: Listing, b: Listing, region: string?): boolean
	local aRegion = region ~= nil and a.region == region
	local bRegion = region ~= nil and b.region == region
	if aRegion ~= bRegion then
		return aRegion
	end
	local aLive = a.record.phase == "Live"
	local bLive = b.record.phase == "Live"
	if aLive ~= bLive then
		return not aLive
	end
	if a.record.players ~= b.record.players then
		return a.record.players > b.record.players
	end
	return a.record.matchId < b.record.matchId
end

-- The mode and map a new Casual match should use, or nil when nothing is playable.
function CasualMatchRegistry.creationTarget(
	request: Request,
	config: LiveConfig.Config
): (string?, string?)
	local disabled = FeatureFlags.disabledSet(config.flags)
	local modeId = request.modeId or CasualMatchRegistry.DEFAULT_MODE
	if not ModeCatalog.isPlayable(modeId, disabled) then
		return nil, nil
	end
	local maps = MatchMapRules.casualMaps(modeId, config) -- the same rule the Match server applies
	return modeId, maps[1]
end

-- Picks the match a player or party should join, or asks for a new one.
function CasualMatchRegistry.select(
	listings: { Listing },
	request: Request,
	config: LiveConfig.Config,
	now: number
): (Decision, { [string]: Rejection })
	local rejected: { [string]: Rejection } = {}
	local best: Listing? = nil
	for _, listing in listings do
		local why = CasualMatchRegistry.evaluate(listing, request, config, now)
		if why then
			rejected[listing.record.matchId] = why :: Rejection
		elseif best == nil or better(listing, best, request.region) then
			best = listing
		end
	end
	if best then
		return {
			kind = "join",
			matchId = best.record.matchId,
			inProgress = best.record.phase == "Live",
			modeId = best.record.mode,
			mapId = best.record.map,
		},
			rejected
	end
	local modeId, mapId = CasualMatchRegistry.creationTarget(request, config)
	if not modeId or not mapId then
		return {
			kind = "unavailable",
			inProgress = false,
			reason = if modeId then "noPlayableMap" else "modeUnavailable",
		},
			rejected
	end
	return { kind = "create", inProgress = false, modeId = modeId, mapId = mapId }, rejected
end

-- Shape check for listings read back from cross-server storage.
function CasualMatchRegistry.parseListing(raw: unknown): Listing?
	if typeof(raw) ~= "table" then
		return nil
	end
	local t = raw :: { [any]: any }
	local r = t.record
	if typeof(r) ~= "table" then
		return nil
	end
	if
		not MatchTypes.isMatchId(r.matchId)
		or not MatchTypes.isMatchType(r.matchType)
		or typeof(r.mode) ~= "string"
		or typeof(r.map) ~= "string"
		or not table.find(MatchTypes.PHASES, r.phase)
		or typeof(r.players) ~= "number"
		or typeof(r.capacity) ~= "number"
		or r.capacity > ModeCatalog.MAX_PLAYERS
		or r.players < 0
		or (r.joinPolicy ~= "open" and r.joinPolicy ~= "freshOnly" and r.joinPolicy ~= "closed")
		or typeof(r.heartbeatAt) ~= "number"
	then
		return nil
	end
	if t.region ~= nil and typeof(t.region) ~= "string" then
		return nil
	end
	if t.liveEndsAt ~= nil and typeof(t.liveEndsAt) ~= "number" then
		return nil
	end
	return {
		record = {
			matchId = r.matchId,
			matchType = r.matchType,
			mode = r.mode,
			map = r.map,
			seasonId = if typeof(r.seasonId) == "string" then r.seasonId else nil,
			phase = r.phase,
			players = r.players,
			capacity = r.capacity,
			joinPolicy = r.joinPolicy,
			heartbeatAt = r.heartbeatAt,
		},
		region = t.region,
		liveEndsAt = t.liveEndsAt,
	}
end

-- In-memory registry with the storage adapter's shape. A Hub server keeps one per process for
-- tests and single-server Studio runs; production swaps the storage, not the policy.
export type Registry = {
	listings: { [string]: Listing },
}

function CasualMatchRegistry.new(): Registry
	return { listings = {} }
end

-- Publish or refresh a listing (the Match server's heartbeat).
function CasualMatchRegistry.heartbeat(registry: Registry, listing: Listing, now: number)
	local record = table.clone(listing.record)
	record.heartbeatAt = now
	registry.listings[record.matchId] =
		{ record = record, region = listing.region, liveEndsAt = listing.liveEndsAt }
end

function CasualMatchRegistry.remove(registry: Registry, matchId: string)
	registry.listings[matchId] = nil
end

-- Drops listings whose heartbeat expired (the TTL in MemoryStore does this on its own).
function CasualMatchRegistry.prune(
	registry: Registry,
	config: LiveConfig.Config,
	now: number
): number
	local removed = 0
	for matchId, listing in registry.listings do
		if now - listing.record.heartbeatAt > config.settings.casual.heartbeatTtlSeconds then
			registry.listings[matchId] = nil
			removed += 1
		end
	end
	return removed
end

function CasualMatchRegistry.list(registry: Registry): { Listing }
	local list = {}
	for _, listing in registry.listings do
		table.insert(list, listing)
	end
	table.sort(list, function(a, b)
		return a.record.matchId < b.record.matchId
	end)
	return list
end

return table.freeze(CasualMatchRegistry)
