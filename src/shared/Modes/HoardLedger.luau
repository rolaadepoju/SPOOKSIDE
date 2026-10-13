--!strict
-- Pumpkin Hoard accounting (abstract, pure): spawn sources, carried pumpkins, team banks,
-- deposits, raids (steals from an enemy bank) and recoveries of dropped pumpkins. Gameplay
-- reports the semantic events; physics, carry and hits stay in the shared runtime. Any number of
-- teams (4×4 is the working format, not a requirement).
--
-- Per-player counters use MatchResult `modeStats` keys (banked, stolen, recoveries).

local PumpkinHoard = require(script.Parent.PumpkinHoard)

export type TeamId = number

export type Source = { available: boolean, refillAt: number? }

export type HoardState = {
	banks: { [TeamId]: number }, -- BankId = owning TeamId
	carried: { [number]: boolean }, -- userId carrying one pumpkin
	loose: number, -- dropped pumpkins on the ground (recoverable)
	sources: { [string]: Source }, -- PumpkinSpawnSource ids
	playerScore: { [number]: number },
	stats: { [number]: { [string]: number } },
}

export type Rules = typeof(PumpkinHoard)

local HoardLedger = {}

function HoardLedger.new(teamCount: number, sourceIds: { string }): HoardState
	local banks: { [TeamId]: number } = {}
	for team = 1, teamCount do
		banks[team] = 0
	end
	local sources: { [string]: Source } = {}
	for _, id in sourceIds do
		sources[id] = { available = true }
	end
	return {
		banks = banks,
		carried = {},
		loose = 0,
		sources = sources,
		playerScore = {},
		stats = {},
	}
end

local function credit(state: HoardState, userId: number, key: string, score: number)
	local stats = state.stats[userId]
	if not stats then
		stats = {}
		state.stats[userId] = stats
	end
	stats[key] = (stats[key] or 0) + 1
	state.playerScore[userId] = (state.playerScore[userId] or 0) + score
end

-- Pick up from a spawn source.
function HoardLedger.collect(
	state: HoardState,
	sourceId: string,
	userId: number,
	now: number,
	rules: Rules
): boolean
	local source = state.sources[sourceId]
	if not source or not source.available or state.carried[userId] then
		return false
	end
	source.available = false
	source.refillAt = now + rules.RESPAWN_TIME
	state.carried[userId] = true
	return true
end

function HoardLedger.refill(state: HoardState, now: number)
	for _, source in state.sources do
		local at = source.refillAt
		if not source.available and at and now >= at then
			source.available = true
			source.refillAt = nil
		end
	end
end

-- Bank the carried pumpkin. Only at your own team's bank.
function HoardLedger.deposit(
	state: HoardState,
	userId: number,
	team: TeamId,
	bank: TeamId,
	rules: Rules
): boolean
	if not state.carried[userId] or team ~= bank or state.banks[bank] == nil then
		return false
	end
	state.carried[userId] = nil
	state.banks[bank] += 1
	credit(state, userId, "banked", rules.DEPOSIT_PLAYER_SCORE)
	return true
end

-- Raid an enemy bank: take one banked pumpkin and carry it.
function HoardLedger.raid(
	state: HoardState,
	userId: number,
	team: TeamId,
	bank: TeamId,
	rules: Rules
): boolean
	local stock = state.banks[bank]
	if team == bank or stock == nil or stock < rules.STEAL_PER_RAID or state.carried[userId] then
		return false
	end
	state.banks[bank] = stock - rules.STEAL_PER_RAID
	state.carried[userId] = true
	credit(state, userId, "stolen", rules.STEAL_PLAYER_SCORE)
	return true
end

-- The carrier lost their pumpkin; it lies loose until recovered.
function HoardLedger.drop(state: HoardState, userId: number): boolean
	if not state.carried[userId] then
		return false
	end
	state.carried[userId] = nil
	state.loose += 1
	return true
end

function HoardLedger.recover(state: HoardState, userId: number, rules: Rules): boolean
	if state.loose <= 0 or state.carried[userId] then
		return false
	end
	state.loose -= 1
	state.carried[userId] = true
	credit(state, userId, "recoveries", rules.RECOVERY_PLAYER_SCORE)
	return true
end

-- The team that reached the score target first wins early, else nil.
function HoardLedger.winner(state: HoardState, rules: Rules): TeamId?
	for team, banked in state.banks do
		if banked >= rules.SCORE_TARGET then
			return team
		end
	end
	return nil
end

return table.freeze(HoardLedger)
