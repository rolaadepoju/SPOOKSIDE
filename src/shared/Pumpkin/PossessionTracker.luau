--!strict
-- Server-side possession scoring and objective stats for pumpkin modes. Pure state fed by the
-- authoritative simulation's events; it never observes the world itself.
--
-- Score is possession time, as in the greybox (score accrues while carrying). The per-player
-- counters feed the frozen MatchResult, stats and Ranked contribution
-- (docs/architecture/PLAYER_DATA_AND_PROGRESSION.md §6, RANKED_SYSTEM.md §3.2).
--
-- Definitions (TUNABLE, recorded in MODES_AND_MATCH_FLOW.md):
--   steal     gaining possession within STEAL_WINDOW after a *different* player lost it to a
--             forced drop (a heavy hit). Picking up a thrown pumpkin is not a steal.
--   recovery  gaining possession of a pumpkin nobody has held for at least RECOVERY_IDLE
--             (after a burst, an out-of-bounds reset or a long loose spell).

export type ReleaseReason = "throw" | "forcedDrop" | "burst" | "selfDrop" | "reset"

export type Config = {
	STEAL_WINDOW: number,
	RECOVERY_IDLE: number,
	CHARGED_THROW: number, -- charge (0..1) at which a throw counts as charged
}

export type PlayerStats = {
	score: number,
	possession: number,
	longestPossession: number,
	grabs: number,
	steals: number,
	recoveries: number,
	forcedDrops: number, -- drops this player forced on a carrier
	timesDropped: number,
	throws: number,
	chargedThrows: number,
	bursts: number,
	abilityUses: number, -- real server-side ability fires (Gameplay/Attacks.activate)
	impacts: number, -- hits landed on the carrier (meaningful contests, not raw attack spam)
	lastEventAt: number, -- last objective or impact event, for participation checks
}

export type State = {
	holder: number,
	heldSince: number,
	lastRelease: { by: number, reason: ReleaseReason, at: number }?,
	players: { [number]: PlayerStats },
}

local PossessionTracker = {}

local function blank(): PlayerStats
	return {
		score = 0,
		possession = 0,
		longestPossession = 0,
		grabs = 0,
		steals = 0,
		recoveries = 0,
		forcedDrops = 0,
		timesDropped = 0,
		throws = 0,
		chargedThrows = 0,
		bursts = 0,
		abilityUses = 0,
		impacts = 0,
		lastEventAt = -math.huge,
	}
end

function PossessionTracker.new(): State
	return { holder = 0, heldSince = 0, lastRelease = nil, players = {} }
end

function PossessionTracker.stats(state: State, id: number): PlayerStats
	local stats = state.players[id]
	if not stats then
		stats = blank()
		state.players[id] = stats
	end
	return stats
end

-- A player gained the pumpkin. Returns "steal", "recovery" or "grab".
function PossessionTracker.gain(state: State, id: number, now: number, config: Config): string
	assert(state.holder == 0, "gain while the pumpkin is already held")
	local stats = PossessionTracker.stats(state, id)
	stats.grabs += 1
	stats.lastEventAt = now
	state.holder = id
	state.heldSince = now
	local last = state.lastRelease
	if
		last
		and last.reason == "forcedDrop"
		and last.by ~= id
		and now - last.at <= config.STEAL_WINDOW
	then
		stats.steals += 1
		return "steal"
	end
	if last == nil or now - last.at >= config.RECOVERY_IDLE or last.reason == "reset" then
		stats.recoveries += 1
		return "recovery"
	end
	return "grab"
end

-- The holder lost the pumpkin. `cause` is the player who forced a drop, if any.
function PossessionTracker.release(
	state: State,
	now: number,
	reason: ReleaseReason,
	cause: number?,
	charge: number?,
	config: Config
)
	local id = state.holder
	if id == 0 then
		return
	end
	local stats = PossessionTracker.stats(state, id)
	stats.longestPossession = math.max(stats.longestPossession, now - state.heldSince)
	stats.lastEventAt = now
	if reason == "throw" then
		stats.throws += 1
		if (charge or 0) >= config.CHARGED_THROW then
			stats.chargedThrows += 1
		end
	elseif reason == "forcedDrop" then
		stats.timesDropped += 1
		if cause and cause ~= id then
			local attacker = PossessionTracker.stats(state, cause)
			attacker.forcedDrops += 1
			attacker.lastEventAt = now
		end
	elseif reason == "burst" then
		stats.bursts += 1
	end
	state.holder = 0
	state.lastRelease = { by = id, reason = reason, at = now }
end

-- Accrues score and possession for the current holder.
function PossessionTracker.tick(state: State, deltaTime: number)
	if state.holder == 0 then
		return
	end
	local stats = PossessionTracker.stats(state, state.holder)
	stats.score += deltaTime
	stats.possession += deltaTime
end

-- Closes an open possession at match end so the longest-possession stat counts it.
function PossessionTracker.finish(state: State, now: number)
	if state.holder ~= 0 then
		local stats = PossessionTracker.stats(state, state.holder)
		stats.longestPossession = math.max(stats.longestPossession, now - state.heldSince)
	end
end

-- Records an impactful hit (one that landed on the carrier) for contribution and participation.
function PossessionTracker.noteImpact(state: State, id: number, now: number)
	local stats = PossessionTracker.stats(state, id)
	stats.impacts += 1
	stats.lastEventAt = now
end

-- Counts one real ability fire. Deliberately not an activity signal: it does not touch
-- lastEventAt, so spamming the ability can never keep an AFK player "participating".
function PossessionTracker.noteAbility(state: State, id: number)
	local stats = PossessionTracker.stats(state, id)
	stats.abilityUses += 1
end

return table.freeze(PossessionTracker)
