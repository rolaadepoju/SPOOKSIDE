--!strict
-- Synthetic Keep the Pumpkin results for the balance simulations. Builds a full lobby of entries
-- (the focal player plus generated opponents) and freezes it with the real MatchResult rules,
-- so production settlement, Eligibility, Participation, challenges and Ranked math run on it
-- exactly as they would on a real server.
--
-- The model is deliberately simple and every rate is in sim/Assumptions: performance = skill +
-- noise; possession shares follow performance; event counts are Poisson around an activity
-- level. Behaviours (AFK, farmers) change only the focal player's own entry.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local MatchResult = require(Shared.Match.MatchResult)
local Participation = require(Shared.Match.Participation)
local Assumptions = require(script.Parent.Assumptions)
local Rng = require(script.Parent.Rng)

export type Behaviour =
	"normal"
	| "afk"
	| "minMotion"
	| "objectiveAvoider"
	| "joinSniper"
	| "reconnect"

export type Seat = {
	userId: number,
	z: number, -- latent skill
	monster: string,
	attack: string,
	behaviour: Behaviour?,
}

export type Spec = {
	matchId: string,
	matchType: "Casual" | "Ranked" | "Custom",
	beginner: boolean,
	startedAt: number,
	seats: { Seat }, -- every player in the lobby (focal included)
	seasonId: string?,
}

local MatchModel = {}

local RATES = Assumptions.RATES

local function stats(rng: Rng.Rng, activity: number, fraction: number)
	local function count(rate: number, power: number): number
		return Rng.poisson(rng, rate * (activity ^ power) * fraction)
	end
	return {
		grabs = count(RATES.grabs, 0.7),
		steals = count(RATES.steals, 0.9),
		forcedDrops = count(RATES.forcedDrops, 0.6),
		chargedThrows = count(RATES.chargedThrows, 0.6),
		recoveries = count(RATES.recoveries, 0.6),
		impacts = count(RATES.impacts, 0.5),
		bursts = count(RATES.bursts, 1),
	}
end

-- Builds and freezes one result. Returns the result and the live seconds it lasted.
function MatchModel.generate(rng: Rng.Rng, spec: Spec): (MatchResult.Result, number)
	local seats = spec.seats
	local n = #seats
	local perf: { number } = {}
	local weights: { number } = {}
	local total = 0
	for index, seat in seats do
		local behaviour = seat.behaviour or "normal"
		local p = seat.z + Rng.normal(rng, 0, Assumptions.PERFORMANCE_NOISE)
		if behaviour == "afk" or behaviour == "minMotion" or behaviour == "objectiveAvoider" then
			p = -6 -- never holds the pumpkin on purpose
		end
		perf[index] = p
		local w = math.exp(Assumptions.SHARPNESS * p)
		weights[index] = w
		total += w
	end

	-- The match ends at the score target or the timer, whichever comes first.
	local held = Assumptions.HELD_SHARE
	local topShare = 0
	for index = 1, n do
		topShare = math.max(topShare, weights[index] / total)
	end
	local toTarget = Assumptions.SCORE_TARGET / (held * topShare)
	local live = math.min(Assumptions.LIVE_SECONDS, toTarget)
	local completion = if toTarget < Assumptions.LIVE_SECONDS then "scoreTarget" else "timer"
	live = math.floor(live + 0.5)

	local entries = {}
	for index, seat in seats do
		local behaviour = seat.behaviour or "normal"
		local share = weights[index] / total
		local fraction = 1
		if behaviour == "joinSniper" then
			fraction = Rng.range(rng, 0.36, 0.5)
		elseif behaviour == "reconnect" then
			fraction = math.max(0.4, 1 - Rng.range(rng, 20, 60) / math.max(live, 1))
		end
		local played = math.floor(live * fraction)
		local possession = math.floor(live * held * share * fraction * 10) / 10
		local activity = math.max(Assumptions.ACTIVITY_FLOOR, share * n)
		local s = stats(rng, activity, fraction)
		if behaviour == "afk" then
			s = {
				grabs = 0,
				steals = 0,
				forcedDrops = 0,
				chargedThrows = 0,
				recoveries = 0,
				impacts = 0,
				bursts = 0,
			}
			possession = 0
		elseif behaviour == "minMotion" then
			-- One token action to dodge the passive rule, nothing else.
			s = {
				grabs = 1,
				steals = 0,
				forcedDrops = 0,
				chargedThrows = 0,
				recoveries = 0,
				impacts = 0,
				bursts = 0,
			}
			possession = math.min(possession, 1)
		elseif behaviour == "objectiveAvoider" then
			-- Fights, never touches the pumpkin.
			s.grabs = 0
			s.steals = 0
			s.recoveries = 0
			s.chargedThrows = 0
			s.impacts += Rng.poisson(rng, 6)
			possession = 0
		end
		local throws = s.chargedThrows + math.floor(s.grabs * 0.5)
		local participation = Participation.evaluate({
			playedSeconds = played,
			grabs = s.grabs,
			possession = possession,
			steals = s.steals,
			forcedDrops = s.forcedDrops,
			throws = throws,
			impacts = s.impacts,
		}, live)
		table.insert(entries, {
			userId = seat.userId,
			placement = 0,
			score = possession,
			team = 0,
			monster = seat.monster,
			attack = seat.attack,
			playedSeconds = played,
			possession = possession,
			longestPossession = math.floor(possession * 0.45 * 10) / 10,
			grabs = s.grabs,
			steals = s.steals,
			recoveries = s.recoveries,
			forcedDrops = s.forcedDrops,
			chargedThrows = s.chargedThrows,
			bursts = s.bursts,
			modeStats = { impacts = s.impacts },
			participation = participation,
			participated = participation == "active",
			finished = true,
		})
	end
	local result = MatchResult.freeze({
		matchId = spec.matchId,
		matchType = spec.matchType,
		beginner = spec.beginner,
		mode = "keep_the_pumpkin",
		map = "crooked_suburb",
		seasonId = spec.seasonId,
		startedAt = spec.startedAt,
		endedAt = spec.startedAt + live,
		completion = completion,
		entries = MatchResult.place(entries :: any),
	} :: any)
	return result, live
end

-- Fills a lobby around the focal seat. Opponent skills come from `opponentZ`.
function MatchModel.lobby(
	rng: Rng.Rng,
	focal: Seat,
	size: number,
	opponentZ: (Rng.Rng) -> number,
	monsters: { string },
	attacks: { [string]: string }
): { Seat }
	local seats = { focal }
	for index = 2, size do
		local monster = Rng.pick(rng, monsters)
		table.insert(seats, {
			userId = focal.userId * 100 + index,
			z = opponentZ(rng),
			monster = monster,
			attack = attacks[monster],
		})
	end
	return seats
end

return table.freeze(MatchModel)
