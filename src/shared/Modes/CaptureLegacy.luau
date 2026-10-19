--!strict
-- LEGACY Capture objective sketch (pre state-machine rewrite). Kept verbatim only so the callers
-- in tests/SeasonsTeams.spec.luau and tests/TeamModes.spec.luau keep passing through the
-- CaptureLegacy.new(teamCount) shim. New code must use the CaptureLegacy state machine.
-- Delete this file with the shim once those specs move to the new API.

export type TeamId = number

export type PumpkinState = "home" | "carried" | "dropped"

export type HomePumpkin = {
	state: PumpkinState,
	carrier: number?,
	carrierTeam: TeamId?,
	droppedAt: number?,
}

export type ObjectiveState = {
	legacy: boolean,
	pumpkins: { [TeamId]: HomePumpkin }, -- the pumpkin each team defends
	scores: { [TeamId]: number },
	stats: { [number]: { [string]: number } },
	winner: TeamId?,
	overtime: boolean, -- sudden death: the next capture wins
}

export type Rules = typeof(require(script.Parent.CaptureThePumpkin))

local CaptureLegacy = {}

function CaptureLegacy.new(teamCount: number): ObjectiveState
	local pumpkins: { [TeamId]: HomePumpkin } = {}
	local scores: { [TeamId]: number } = {}
	for team = 1, teamCount do
		pumpkins[team] = { state = "home" }
		scores[team] = 0
	end
	return {
		legacy = true,
		pumpkins = pumpkins,
		scores = scores,
		stats = {},
		winner = nil,
		overtime = false,
	}
end

local function count(state: ObjectiveState, userId: number, key: string)
	local stats = state.stats[userId]
	if not stats then
		stats = {}
		state.stats[userId] = stats
	end
	stats[key] = (stats[key] or 0) + 1
end

-- `userId` (on `team`) takes hold of `owner`'s pumpkin. Enemy pumpkin at home = steal; enemy
-- pumpkin on the ground = pickup; own pumpkin on the ground = return (touch rule) or pickup to
-- carry home (carry rule). Returns false when the grab means nothing.
function CaptureLegacy.grab(
	state: ObjectiveState,
	owner: TeamId,
	userId: number,
	team: TeamId,
	rules: Rules
): (boolean, string?)
	local pumpkin = state.pumpkins[owner]
	if not pumpkin or state.winner then
		return false, "inactive"
	end
	if pumpkin.state == "carried" then
		return false, "alreadyCarried"
	end
	if owner == team then
		if pumpkin.state == "home" then
			return false, "alreadyHome"
		end
		if rules.RETURN_RULE == "touch" then
			state.pumpkins[owner] = { state = "home" }
			count(state, userId, "returns")
			return true, "returned"
		end
	elseif pumpkin.state == "home" then
		count(state, userId, "steals")
	end
	state.pumpkins[owner] = { state = "carried", carrier = userId, carrierTeam = team }
	return true, if owner == team then "carryingHome" else "carrying"
end

-- The carrier lost the pumpkin (hit, burst, out of bounds). `stoppedBy` credits a carrier stop.
function CaptureLegacy.drop(
	state: ObjectiveState,
	owner: TeamId,
	now: number,
	stoppedBy: number?
): boolean
	local pumpkin = state.pumpkins[owner]
	if not pumpkin or pumpkin.state ~= "carried" then
		return false
	end
	state.pumpkins[owner] = { state = "dropped", droppedAt = now }
	if stoppedBy then
		count(state, stoppedBy, "carrierStops")
	end
	return true
end

-- The carrier of `owner`'s pumpkin reached their own base.
function CaptureLegacy.reachBase(
	state: ObjectiveState,
	owner: TeamId,
	rules: Rules
): (boolean, string?)
	local pumpkin = state.pumpkins[owner]
	if not pumpkin or pumpkin.state ~= "carried" or state.winner then
		return false, "notCarried"
	end
	local team = pumpkin.carrierTeam :: TeamId
	local carrier = pumpkin.carrier :: number
	if owner == team then
		-- Carry-rule return.
		state.pumpkins[owner] = { state = "home" }
		count(state, carrier, "returns")
		return true, "returned"
	end
	if rules.REQUIRE_HOME_TO_CAPTURE and state.pumpkins[team].state ~= "home" then
		return false, "ownPumpkinAway"
	end
	state.pumpkins[owner] = { state = "home" }
	state.scores[team] += 1
	count(state, carrier, "captures")
	if state.overtime or state.scores[team] >= rules.CAPTURES_TO_WIN then
		state.winner = team
	end
	return true, "captured"
end

-- Dropped pumpkins left alone return home. Returns the teams whose pumpkin returned.
function CaptureLegacy.autoReturn(state: ObjectiveState, now: number, rules: Rules): { TeamId }
	local returned = {}
	for team, pumpkin in state.pumpkins do
		local at = pumpkin.droppedAt
		if pumpkin.state == "dropped" and at and now - at >= rules.DROPPED_AUTO_RETURN then
			state.pumpkins[team] = { state = "home" }
			table.insert(returned, team)
		end
	end
	table.sort(returned)
	return returned
end

-- The match timer ran out. Returns the outcome: a winner, or "overtime" (sudden death: the next
-- capture wins) when tied and overtime is on, or "draw".
function CaptureLegacy.timeUp(
	state: ObjectiveState,
	rules: Rules
): ("winner" | "overtime" | "draw", TeamId?)
	if state.winner then
		return "winner", state.winner
	end
	local leader = CaptureLegacy.leader(state)
	if leader then
		state.winner = leader
		return "winner", leader
	end
	if rules.OVERTIME.enabled and not state.overtime then
		state.overtime = true
		return "overtime", nil
	end
	return "draw", nil
end

-- Leading team, or nil when tied (overtime decides).
function CaptureLegacy.leader(state: ObjectiveState): TeamId?
	local best: TeamId? = nil
	local tied = false
	for team, score in state.scores do
		if best == nil or score > state.scores[best] then
			best = team
			tied = false
		elseif score == state.scores[best] then
			tied = true
		end
	end
	return if tied then nil else best
end

return table.freeze(CaptureLegacy)
