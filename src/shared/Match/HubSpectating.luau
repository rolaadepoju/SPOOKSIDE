--!strict
-- Watching the Hub's own Casual round from the plaza (docs/architecture/PLACE_AND_MATCH_ARCHITECTURE.md
-- 7.1, docs/architecture/HUB_HOSTED_CASUAL.md "Watching"). Pure rules; Casual/HubCasualHost carries
-- them out on the Hub server and the client follows with the same Watching bar and spectate camera
-- as a Match server spectator (Shared/Match/Spectating, Camera/SpectateTarget).
--
-- A Hub spectator is a SOCIAL player who is looking, nothing more: they hold no seat, are never
-- passed to the match runtime's roster, and so never reach a score, result, reward, progression or
-- the results screens. Their body stays in the plaza (not moved, not hidden). Watching ends when
-- the player leaves it, presses PLAY, or the round stops being live; it is never saved anywhere.

local HubSpectating = {}

-- The only phase a round can be watched in: the players are on the map and there is something to
-- follow. Before it the round is forming or choosing monsters; after it, the results.
HubSpectating.WATCHABLE_PHASE = "Live"

export type Set = { watching: { [number]: string } } -- userId -> the matchId being watched

export type Facts = {
	hasRound: boolean, -- a Casual round exists on this server
	phase: string?,
	matchId: string?,
	participants: number, -- players in the round (what there is to follow)
	state: string, -- the viewer's own Casual state (CurrentGame.State)
	queuedNext: boolean, -- the viewer is queued for the NEXT round (not in this one)
}

function HubSpectating.new(): Set
	return { watching = {} }
end

-- Whether this player may start watching now. Second value is the refusal code (ErrorCodes).
function HubSpectating.mayWatch(facts: Facts): (boolean, string?)
	local state = facts.state
	-- Anyone enrolled in THIS round (loadout, ready, playing, results) is a player, not a viewer; a
	-- player queued for the next round only waits, so they may look.
	if state ~= "social" and not (state == "queued" and facts.queuedNext) then
		return false, "CASUAL_IN_MATCH"
	end
	if not facts.hasRound or facts.phase ~= HubSpectating.WATCHABLE_PHASE then
		return false, "WATCH_UNAVAILABLE"
	end
	if facts.participants < 1 then
		return false, "WATCH_UNAVAILABLE"
	end
	return true, nil
end

-- Whether the Gate Ticket offers WATCH: a live round this player could watch and is not yet.
function HubSpectating.offered(set: Set, userId: number, facts: Facts): boolean
	if set.watching[userId] ~= nil then
		return false
	end
	local ok = HubSpectating.mayWatch(facts)
	return ok
end

function HubSpectating.isWatching(set: Set, userId: number): boolean
	return set.watching[userId] ~= nil
end

function HubSpectating.count(set: Set): number
	local total = 0
	for _ in set.watching do
		total += 1
	end
	return total
end

-- Starts watching. Returns the decision: ok, or the refusal code. Idempotent while watching.
function HubSpectating.watch(set: Set, userId: number, facts: Facts): { ok: boolean, code: string? }
	if set.watching[userId] ~= nil then
		return { ok = true }
	end
	local ok, code = HubSpectating.mayWatch(facts)
	if not ok then
		return { ok = false, code = code }
	end
	set.watching[userId] = facts.matchId or ""
	return { ok = true }
end

-- Stops watching. Returns whether they were watching (the host then undoes its side effects).
function HubSpectating.stop(set: Set, userId: number): boolean
	local was = set.watching[userId] ~= nil
	set.watching[userId] = nil
	return was
end

-- The watchers whose watch is over: there is no round, it is another round than the one they
-- watched, or it is no longer live. Does not change the set; the host stops each.
function HubSpectating.expired(set: Set, round: { matchId: string?, phase: string? }?): { number }
	local out = {}
	for userId, matchId in set.watching do
		local live = round ~= nil
			and round.phase == HubSpectating.WATCHABLE_PHASE
			and (matchId == "" or round.matchId == matchId)
		if not live then
			table.insert(out, userId)
		end
	end
	table.sort(out)
	return out
end

return table.freeze(HubSpectating)
