--!strict
-- The Lit Fuse (docs/architecture/MODES_AND_MATCH_FLOW.md §3), extracted from the proven greybox
-- rules in greybox/shared/Sim.luau (serverModeRules / burst). Pure server-side state machine:
--
--   * heat rises while someone holds the pumpkin (rate can be multiplied, e.g. a phased Ghost);
--   * at FUSE_TIME the pumpkin bursts; the carrier's earned score is untouched (scoring is separate);
--   * a released carrier's heat is saved; the same player re-grabbing within FUSE_PERSIST gets it
--     back; anyone else starts fresh;
--   * a burst clears the burster's saved heat, so it can never be restored.
--
-- Holder keys are opaque numbers (greybox actor ids, production UserIds). 0 means nobody.

export type Config = {
	FUSE_TIME: number,
	FUSE_PERSIST: number,
}

export type Record = { heat: number, releasedAt: number }

export type State = {
	holder: number,
	heat: number,
	records: { [number]: Record },
}

export type HolderChange = "none" | "fresh" | "restored" | "released"

local LitFuse = {}

function LitFuse.new(): State
	return { holder = 0, heat = 0, records = {} }
end

-- Reports who holds the pumpkin now. Saves the previous holder's heat on release and restores a
-- quick self re-grab. Returns what happened for logging and presentation.
function LitFuse.setHolder(state: State, holder: number, now: number, config: Config): HolderChange
	if holder == state.holder then
		return "none"
	end
	local previous = state.holder
	if previous ~= 0 then
		state.records[previous] = { heat = state.heat, releasedAt = now }
	end
	state.heat = 0
	state.holder = holder
	if holder == 0 then
		return "released"
	end
	local record = state.records[holder]
	state.records[holder] = nil
	if record and now - record.releasedAt <= config.FUSE_PERSIST then
		state.heat = record.heat
		return "restored"
	end
	return "fresh"
end

-- Advances the fuse by one step while held. Returns true when the pumpkin must burst now; the
-- caller then performs the burst and calls LitFuse.burst.
function LitFuse.advance(state: State, deltaTime: number, rate: number, config: Config): boolean
	if state.holder == 0 then
		return false
	end
	state.heat += deltaTime * rate
	return state.heat >= config.FUSE_TIME
end

-- Clears the fuse after a burst. The burster's saved heat is dropped, never restorable.
function LitFuse.burst(state: State)
	if state.holder ~= 0 then
		state.records[state.holder] = nil
	end
	state.holder = 0
	state.heat = 0
end

-- 0..1 heat for presentation (pitch, glow, crackle). Never shown as a number to players.
function LitFuse.fraction(state: State, config: Config): number
	return math.clamp(state.heat / config.FUSE_TIME, 0, 1)
end

-- The presentation stage of a heat fraction (0..1): 0 cold, 1 warming, 2 hot, 3 about to burst.
-- The only fuse state the server replicates (on the objective, "fuse"): enough for the carried
-- pumpkin to show its heat building, never the raw heat or a number (art bible §6).
LitFuse.STAGE_THRESHOLDS = table.freeze({ 0.02, 0.5, 0.8 })

function LitFuse.stage(fraction: number): number
	local stage = 0
	for index, threshold in LitFuse.STAGE_THRESHOLDS do
		if fraction >= threshold then
			stage = index
		end
	end
	return stage
end

-- Forgets saved records that can no longer be restored, so long matches don't accumulate them.
function LitFuse.prune(state: State, now: number, config: Config)
	for key, record in state.records do
		if now - record.releasedAt > config.FUSE_PERSIST then
			state.records[key] = nil
		end
	end
end

function LitFuse.reset(state: State)
	state.holder = 0
	state.heat = 0
	table.clear(state.records)
end

return table.freeze(LitFuse)
