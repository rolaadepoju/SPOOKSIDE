--!strict
-- Settles one entry of a frozen match result wherever that player's profile lives
-- (docs/architecture/PERSISTENCE.md §6). The Match server runs it for every entry:
--
--   this server owns the profile ("active")   → MatchSettlement → post-match step → durable
--                                               commit (→ release if the player already left)
--   another server owns it ("detached"), it is → SettlementRelay into the player's inbox; the
--   read-only (newer schema), unavailable,       owning server (or the next one to load it)
--   lost, or the local commit was not            applies it exactly once
--   confirmed
--
-- A relay that cannot be delivered right now (store errors, a full inbox) waits in this
-- settler's retry queue with backoff for RELAY_RETRY_WINDOW_SECONDS: `retry` runs the ones due,
-- `flush` (shutdown) tries all of them once more.
--
-- Exactly once: local settlement and the relayed one share the same ledger keys, and a relay is
-- keyed `settle:<MatchId>` per player, so falling back from a failed local commit to the relay,
-- retrying a relay, or delivering one twice never pays, charges or counts twice.
--
-- Engine-free. ProfileService is configured by the caller (ProfileSystem in Roblox, fake stores
-- in specs). Nothing here is reachable from a client: the only input is a frozen result the
-- server built from its own state.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Eligibility = require(Shared.Match.Eligibility)
local MatchResult = require(Shared.Match.MatchResult)
local ProgressionPolicy = require(Shared.Meta.ProgressionPolicy)
local MatchSettlement = require(Shared.Profile.MatchSettlement)
local MembershipBonus = require(Shared.Entitlements.MembershipBonus)
local BattlePass = require(Shared.Seasons.BattlePass)
local Profile = script.Parent.Parent.Profile
local ProfileService = require(Profile.ProfileService)
local SettlementRelay = require(Profile.SettlementRelay)

-- local     settled and committed here
-- relayed   in the owner's inbox (or applied and committed by this server on a re-send)
-- pending   not deliverable yet; in the retry queue
-- skipped   nothing official to settle (Custom, aborted)
-- failed    can never be delivered (corrupt record) or the retry window ran out
export type Route = "local" | "relayed" | "pending" | "skipped" | "failed"

export type Outcome = {
	userId: number,
	route: Route,
	durable: boolean, -- the effects, or the message carrying them, are in durable storage
	summary: MatchSettlement.Summary?, -- the local settlement, when this server ran it
	detail: string,
}

export type Request = {
	result: MatchResult.Result,
	userId: number,
	ranked: MatchSettlement.RankedContext?,
	pass: BattlePass.Pass?,
	modifiers: MatchSettlement.Modifiers?,
	firstOfDay: boolean?, -- pay the first-of-the-day bonuses (flag `firstOfDayBonus`)
	-- Group/Premium facts verified fresh by the match server before settling (nil: no bonus).
	membership: MembershipBonus.Membership?,
}

export type After = (
	result: MatchResult.Result,
	userId: number,
	grants: Eligibility.Grants,
	summary: MatchSettlement.Summary
) -> ()

export type Deps = {
	now: () -> number, -- wall clock (ledgers, relay timestamps, retry schedule)
	isPresent: (userId: number) -> boolean, -- the player is on this server
	after: After?, -- the post-match step for local settlements (Platform/PostMatch)
	log: ((message: string) -> ())?,
}

type Pending = {
	result: MatchResult.Result,
	userId: number,
	player: Eligibility.PlayerContext,
	ranked: MatchSettlement.RankedContext?,
	modifiers: MatchSettlement.Modifiers?,
	membership: MembershipBonus.Membership?,
	since: number,
	attempts: number,
	nextAt: number,
}

export type Settler = {
	deps: Deps,
	pending: { [string]: Pending },
}

local PlayerSettlement = {}

PlayerSettlement.RELAY_RETRY_SECONDS = { 5, 15, 30, 60 } -- TUNABLE backoff; the last repeats
PlayerSettlement.RELAY_RETRY_WINDOW_SECONDS = 900 -- TUNABLE: then the relay is given up (logged)

function PlayerSettlement.new(deps: Deps): Settler
	return { deps = deps, pending = {} }
end

local function log(settler: Settler, message: string)
	local sink = settler.deps.log
	if sink then
		sink(message)
	else
		warn("[Settlement] " .. message)
	end
end

local function outcome(
	userId: number,
	route: Route,
	durable: boolean,
	summary: MatchSettlement.Summary?,
	detail: string
): Outcome
	return { userId = userId, route = route, durable = durable, summary = summary, detail = detail }
end

local function pendingKey(matchId: string, userId: number): string
	return SettlementRelay.messageId(matchId) .. "#" .. tostring(userId)
end

local function backoff(attempts: number): number
	local steps = PlayerSettlement.RELAY_RETRY_SECONDS
	return steps[math.clamp(attempts, 1, #steps)]
end

-- One delivery attempt. ProfileService.sendMessage applies the message at once (and commits) when
-- this server owns the profile by now, and otherwise drops it in the stored inbox.
local function deliver(settler: Settler, pending: Pending): (boolean, string)
	local ok, sent, kind = pcall(
		SettlementRelay.relay,
		ProfileService.sendMessage,
		pending.result,
		pending.userId,
		pending.player,
		pending.ranked,
		settler.deps.now(),
		pending.modifiers,
		pending.membership
	)
	if not ok then
		return false, "error: " .. tostring(sent)
	end
	return sent, kind
end

-- Settles through the inbox; queues a retry when the store cannot take the message right now.
local function relay(settler: Settler, pending: Pending): Outcome
	local sent, kind = deliver(settler, pending)
	if sent then
		return outcome(pending.userId, "relayed", true, nil, kind)
	end
	if kind == "corrupt" then
		log(settler, string.format("relay for %d impossible: corrupt record", pending.userId))
		return outcome(pending.userId, "failed", false, nil, kind)
	end
	pending.attempts = 1
	pending.nextAt = settler.deps.now() + backoff(1)
	settler.pending[pendingKey(pending.result.matchId, pending.userId)] = pending
	log(settler, string.format("relay for %d not delivered (%s); retrying", pending.userId, kind))
	return outcome(pending.userId, "pending", false, nil, kind)
end

-- Settles `request.userId`'s entry. Errors only on a programming mistake (unfrozen result, player
-- not in it); store and ownership problems are outcomes.
function PlayerSettlement.settle(settler: Settler, request: Request): Outcome
	local result, userId = request.result, request.userId
	assert(table.isfrozen(result), "settle only frozen match results")
	assert(MatchResult.entryFor(result, userId), "player not in this match")
	-- The single progression choke point for match results (Meta/ProgressionPolicy): a Custom never
	-- reaches MatchSettlement, the post-match step or a relay, so it grants no XP, Coins, RP,
	-- Mastery, challenge progress, stats or any bonus hooked in after this line.
	if
		not ProgressionPolicy.isProgressionEligible(result.matchType)
		or result.completion == "aborted"
	then
		return outcome(userId, "skipped", true, nil, "noOfficialProgression")
	end
	local deps = settler.deps
	local profile = ProfileService.load(userId)
	local state = ProfileService.status(userId)
	-- Eligibility facts from the profile as loaded. For a relay the owner settles with the most
	-- advanced of these and its own (SettlementRelay.handler), so a placeholder never helps.
	local player: Eligibility.PlayerContext =
		{ level = profile.Progression.Level, graduated = profile.Beginner.Graduated }
	local pending: Pending = {
		result = result,
		userId = userId,
		player = player,
		ranked = request.ranked,
		modifiers = request.modifiers,
		membership = request.membership,
		since = deps.now(),
		attempts = 0,
		nextAt = 0,
	}
	if state ~= "active" then
		-- Not writable here: owned elsewhere, newer schema, unavailable, lost or released.
		if not deps.isPresent(userId) then
			ProfileService.release(userId) -- drop the never-saved copy
		end
		local routed = relay(settler, pending)
		routed.detail = tostring(state) .. ":" .. routed.detail
		return routed
	end
	local summary =
		MatchSettlement.settle(profile, result, userId, player, request.ranked, deps.now(), {
			pass = request.pass,
			modifiers = request.modifiers,
			firstOfDay = request.firstOfDay,
			membership = request.membership,
		})
	local after = deps.after
	if after then
		local ok, err = pcall(function(): any
			after(result, userId, summary.grants, summary)
			return nil
		end)
		if not ok then
			log(settler, string.format("post-match step for %d failed: %s", userId, tostring(err)))
		end
	end
	-- Present: a durable commit (they keep playing here). Settled after leaving: the release is
	-- itself a durable write that stores the effects and lets the session go, so one request
	-- instead of a commit plus a release on the same key (DataStore writes to one key queue when
	-- they come faster than one per few seconds).
	local present = deps.isPresent(userId)
	local durable = if present
		then ProfileService.commit(userId)
		else ProfileService.release(userId)
	if durable then
		return outcome(userId, "local", true, summary, if present then "committed" else "released")
	end
	-- The write was not confirmed (store errors, or the session moved mid-settlement). The relay
	-- is idempotent: it lands the effects for whoever owns the profile next, or is a no-op where
	-- they already landed.
	local routed = relay(settler, pending)
	routed.summary = summary
	routed.detail = "uncommitted:" .. routed.detail
	return routed
end

-- Retries the queued relays that are due (all of them when `force`). Returns their outcomes.
function PlayerSettlement.retry(settler: Settler, force: boolean?): { Outcome }
	local out = {}
	local now = settler.deps.now()
	for key, pending in table.clone(settler.pending) do
		if settler.pending[key] ~= pending or (not force and now < pending.nextAt) then
			continue
		end
		local sent, kind = deliver(settler, pending)
		if sent then
			settler.pending[key] = nil
			table.insert(out, outcome(pending.userId, "relayed", true, nil, kind))
		elseif
			kind == "corrupt"
			or now - pending.since >= PlayerSettlement.RELAY_RETRY_WINDOW_SECONDS
		then
			settler.pending[key] = nil
			log(
				settler,
				string.format(
					"relay for %d of %s given up (%s)",
					pending.userId,
					pending.result.matchId,
					kind
				)
			)
			table.insert(out, outcome(pending.userId, "failed", false, nil, kind))
		else
			pending.attempts += 1
			pending.nextAt = now + backoff(pending.attempts)
			table.insert(out, outcome(pending.userId, "pending", false, nil, kind))
		end
	end
	return out
end

-- Shutdown: one last attempt for every queued relay.
function PlayerSettlement.flush(settler: Settler): { Outcome }
	return PlayerSettlement.retry(settler, true)
end

function PlayerSettlement.pendingCount(settler: Settler): number
	local count = 0
	for _ in settler.pending do
		count += 1
	end
	return count
end

-- Ranked analytics for a rated settlement (the Match server for local settlements, the owning
-- server for relayed ones). Each settlement reports once: a replay has no Ranked line.
function PlayerSettlement.rankedEvents(
	result: MatchResult.Result,
	userId: number,
	summary: MatchSettlement.Summary
): { { name: string, payload: { [string]: any } } }
	local events = {}
	local line = summary.ranked
	local seasonId = result.seasonId
	if not line or not line.rated or not seasonId then
		return events
	end
	table.insert(events, {
		name = "ranked_rating_change",
		payload = {
			userId = userId,
			seasonId = seasonId,
			ratingDelta = line.delta,
			rank = line.newRank,
			placements = line.placementsPlayed,
		},
	})
	if line.oldRank ~= line.newRank then
		table.insert(events, {
			name = "rank_changed",
			payload = {
				userId = userId,
				seasonId = seasonId,
				oldRank = line.oldRank,
				newRank = line.newRank,
			},
		})
	end
	return events
end

return table.freeze(PlayerSettlement)
