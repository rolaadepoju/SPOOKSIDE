--!strict
-- What happens when a teleport fails, per purpose. Pure and table-driven so the rules are
-- reviewable and tested. "Giving up" never strands a player: they stay on the server they are on,
-- which is always a valid place (a Hub, a Beginner server, or the Match they are finishing).
--
--   casual / custom  seats held for the player are released; the player stays and may retry
--   ranked           the player is EXCUSED (never charged an abandon for a Roblox failure), their
--                    queue state is released so they can requeue, and the match starts without
--                    them if enough players arrive
--   reconnect        the reconnect pointer and its deadline are left untouched: they can retry
--                    until the original deadline, never longer
--   graduation/toHub nothing in the profile changes; graduation is derived from the profile, so
--                    the next routing attempt (or rejoin) still reaches the Hub with the sequence
--   results          the player stays on the Match server, which keeps offering Return to Hub

export type Purpose =
	"toHub"
	| "toBeginner"
	| "toTutorial"
	| "casual"
	| "ranked"
	| "custom"
	| "reconnect"
	| "graduation"
	| "results"

export type Outcome = {
	maxAttempts: number,
	releaseSeats: boolean,
	excuseRanked: boolean,
	releaseQueue: boolean,
	keepReconnect: boolean,
	reservedDestination: boolean, -- target must carry an access code
}

local OUTCOMES: { [string]: Outcome } = {
	toHub = {
		maxAttempts = 3,
		releaseSeats = false,
		excuseRanked = false,
		releaseQueue = false,
		keepReconnect = false,
		reservedDestination = false,
	},
	toBeginner = {
		maxAttempts = 2,
		releaseSeats = false,
		excuseRanked = false,
		releaseQueue = false,
		keepReconnect = false,
		reservedDestination = false,
	},
	-- The First Knock: a reserved Tutorial server per player (it is solo). Nothing in the profile
	-- changes on failure (completion is derived from the profile), so the Router simply routes
	-- there again on its next attempt or the next join.
	toTutorial = {
		maxAttempts = 2,
		releaseSeats = false,
		excuseRanked = false,
		releaseQueue = false,
		keepReconnect = false,
		reservedDestination = true,
	},
	graduation = {
		maxAttempts = 3,
		releaseSeats = false,
		excuseRanked = false,
		releaseQueue = false,
		keepReconnect = false,
		reservedDestination = false,
	},
	results = {
		maxAttempts = 3,
		releaseSeats = false,
		excuseRanked = false,
		releaseQueue = false,
		keepReconnect = false,
		reservedDestination = false,
	},
	casual = {
		maxAttempts = 2,
		releaseSeats = true,
		excuseRanked = false,
		releaseQueue = false,
		keepReconnect = false,
		reservedDestination = true,
	},
	custom = {
		maxAttempts = 2,
		releaseSeats = true,
		excuseRanked = false,
		releaseQueue = false,
		keepReconnect = false,
		reservedDestination = true,
	},
	ranked = {
		maxAttempts = 2,
		releaseSeats = false,
		excuseRanked = true,
		releaseQueue = true,
		keepReconnect = false,
		reservedDestination = true,
	},
	reconnect = {
		maxAttempts = 2,
		releaseSeats = false,
		excuseRanked = false,
		releaseQueue = false,
		keepReconnect = true,
		reservedDestination = true,
	},
}
for _, outcome in OUTCOMES do
	table.freeze(outcome)
end

local TeleportPolicy = {}

TeleportPolicy.TIMEOUT = 30 -- seconds after which a player still here counts as failed

function TeleportPolicy.outcome(purpose: Purpose): Outcome
	local outcome = OUTCOMES[purpose]
	assert(outcome, "unknown teleport purpose " .. tostring(purpose))
	return outcome
end

function TeleportPolicy.isPurpose(value: unknown): boolean
	return typeof(value) == "string" and OUTCOMES[value] ~= nil
end

-- After `attempts` failed tries: retry while attempts remain and the destination is still valid
-- (e.g. a reconnect deadline has not passed, a Ranked match has not started without them).
function TeleportPolicy.decide(
	purpose: Purpose,
	attempts: number,
	stillValid: boolean
): "retry" | "giveUp"
	if stillValid and attempts < TeleportPolicy.outcome(purpose).maxAttempts then
		return "retry"
	end
	return "giveUp"
end

return table.freeze(TeleportPolicy)
