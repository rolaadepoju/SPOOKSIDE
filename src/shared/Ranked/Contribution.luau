--!strict
-- Ranked contribution for Keep the Pumpkin (RANKED_SYSTEM.md §3.2–3.3). Pure and server-side.
--
-- Each metric is compared with the lobby average (1.0 = an average contributor), capped so one
-- stat cannot dominate, then turned into a small signed RP adjustment. Counted: score produced,
-- possession, steals, recoveries, forced drops, hits on the carrier, charged throws. Never
-- counted: raw attack uses, pickups (grabs), distance, presence. The coefficients stay here and
-- are never shown to players; results show only "Objective" and "Impact".

local MatchResult = require(script.Parent.Parent.Match.MatchResult)

type Entry = MatchResult.Entry

local CONFIG = table.freeze({
	SHARE_CAP = 3, -- a metric counts at most 3x the lobby average
	OBJECTIVE = table.freeze({
		{ key = "score", weight = 3 },
		{ key = "possession", weight = 1 },
		{ key = "steals", weight = 1.5 },
		{ key = "recoveries", weight = 0.5 },
		{ key = "chargedThrows", weight = 0.5 },
	}),
	IMPACT = table.freeze({
		{ key = "forcedDrops", weight = 1.5 },
		{ key = "impacts", weight = 1 },
	}),
	OBJECTIVE_SCALE = 8,
	OBJECTIVE_CAP = 10,
	IMPACT_SCALE = 5,
	IMPACT_CAP = 5,
	-- Lobby adjustment (Elo-style expected placement)
	LOBBY_K = 20,
	LOBBY_CAP = 10,
	MMR_K = 32,
})

export type Breakdown = { objective: number, impact: number }

local Contribution = {}

Contribution.CONFIG = CONFIG

local function metric(entry: Entry, key: string): number
	local value = (entry :: any)[key]
	if typeof(value) == "number" then
		return value
	end
	local extra = entry.modeStats[key]
	return if typeof(extra) == "number" then extra else 0
end

local function index(
	entry: Entry,
	lobby: { Entry },
	metrics: { { key: string, weight: number } }
): number
	local total, weights = 0, 0
	for _, m in metrics do
		local sum = 0
		for _, other in lobby do
			sum += metric(other, m.key)
		end
		local mean = sum / math.max(1, #lobby)
		local value = metric(entry, m.key)
		-- When nobody did it, everyone is average for that metric.
		local share = if mean > 0 then math.min(value / mean, CONFIG.SHARE_CAP) else 1
		total += share * m.weight
		weights += m.weight
	end
	return if weights > 0 then total / weights else 1
end

local function round(x: number): number
	return if x >= 0 then math.floor(x + 0.5) else -math.floor(-x + 0.5)
end

-- Objective and impact RP for one entry against its lobby (all entries of the match).
function Contribution.compute(entry: Entry, lobby: { Entry }): Breakdown
	local objective = (index(entry, lobby, CONFIG.OBJECTIVE) - 1) * CONFIG.OBJECTIVE_SCALE
	local impact = (index(entry, lobby, CONFIG.IMPACT) - 1) * CONFIG.IMPACT_SCALE
	return {
		objective = round(math.clamp(objective, -CONFIG.OBJECTIVE_CAP, CONFIG.OBJECTIVE_CAP)),
		impact = round(math.clamp(impact, -CONFIG.IMPACT_CAP, CONFIG.IMPACT_CAP)),
	}
end

-- Fraction of opponents beaten (1 = first, 0 = last).
local function actualScore(placement: number, lobbySize: number): number
	return if lobbySize > 1 then (lobbySize - placement) / (lobbySize - 1) else 1
end

-- Expected fraction of opponents beaten, from hidden MMR.
local function expectedScore(mmr: number, opponents: { number }): number
	if #opponents == 0 then
		return 1
	end
	local sum = 0
	for _, other in opponents do
		sum += 1 / (1 + 10 ^ ((other - mmr) / 400))
	end
	return sum / #opponents
end

-- RP adjustment for lobby strength: beating a stronger lobby than expected earns a little more.
function Contribution.lobbyAdjustment(mmr: number, opponents: { number }, placement: number): number
	local lobbySize = #opponents + 1
	local delta = actualScore(placement, lobbySize) - expectedScore(mmr, opponents)
	return round(math.clamp(delta * CONFIG.LOBBY_K, -CONFIG.LOBBY_CAP, CONFIG.LOBBY_CAP))
end

-- Hidden MMR change (separate from RP).
function Contribution.mmrDelta(mmr: number, opponents: { number }, placement: number): number
	local lobbySize = #opponents + 1
	return round(CONFIG.MMR_K * (actualScore(placement, lobbySize) - expectedScore(mmr, opponents)))
end

return table.freeze(Contribution)
