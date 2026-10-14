--!strict
-- Contested-grab resolution, extracted unchanged from greybox/shared/Sim.luau (pickGrabWinner),
-- plus the ordered denial rules from grabDeniedReason. Pure, so it is deterministic and tested
-- headless. Grab presses within one simulation step are resolved together, so the winner never
-- depends on the order players were iterated.

export type Candidate = { id: number, distance: number }

-- Facts the server gathered about one grab press. Distances are in studs, times in seconds.
export type Request = {
	now: number,
	hasObjective: boolean,
	held: boolean,
	-- The match is not Live (waiting, loadout, intro, countdown, results): nobody may grab. Read
	-- from the objective's replicated "locked" attribute, so client prediction agrees.
	closed: boolean?,
	noGrabUntil: number, -- right after a burst nobody may grab
	lockoutUntil: number, -- this player's re-grab lockout
	canAct: boolean, -- not stunned, ragdolled or in hit-stop
	distance: number,
	range: number,
}

export type Denial =
	"no objective"
	| "match not live"
	| "already held"
	| "pumpkin just burst"
	| "lockout"
	| "stunned/ragdolled"
	| "out of range"

local GrabArbiter = {}

-- Why a grab press is denied, in the proven priority order, or nil when it is eligible.
function GrabArbiter.denial(request: Request): Denial?
	if not request.hasObjective then
		return "no objective"
	elseif request.closed then
		return "match not live"
	elseif request.held then
		return "already held"
	elseif request.now < request.noGrabUntil then
		return "pumpkin just burst"
	elseif request.now < request.lockoutUntil then
		return "lockout"
	elseif not request.canAct then
		return "stunned/ragdolled"
	elseif request.distance > request.range then
		return "out of range"
	end
	return nil
end

-- The closest candidate wins, because reaching the objective first is the skill. Distances within
-- `tieEpsilon` are a tie, settled by a coin flip seeded from the simulation step and the tied ids.
-- The result is reproducible and independent of candidate order and of which id is lower.
function GrabArbiter.pickWinner(
	candidates: { Candidate },
	stepIndex: number,
	tieEpsilon: number
): number
	assert(#candidates > 0, "pickWinner needs at least one candidate")
	local best = math.huge
	for _, candidate in candidates do
		best = math.min(best, candidate.distance)
	end
	local tied: { number } = {}
	for _, candidate in candidates do
		if candidate.distance <= best + tieEpsilon then
			table.insert(tied, candidate.id)
		end
	end
	table.sort(tied)
	if #tied == 1 then
		return tied[1]
	end
	local seed = stepIndex
	for _, id in tied do
		seed = (seed * 31 + id) % 2147483647
	end
	return tied[Random.new(seed):NextInteger(1, #tied)]
end

return table.freeze(GrabArbiter)
