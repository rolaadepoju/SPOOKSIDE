--!strict
-- Player levels and the milestones they unlock (PLAYER_DATA_AND_PROGRESSION.md §9). The curve is
-- TUNABLE config; the milestones are LOCKED: Level 5 graduates from the Beginner experience,
-- Level 10 is the Ranked level target.
--
-- One owner per concept:
--   player level and XP       this module (settlement converts banked XP after the base grant)
--   Monster Mastery           Meta/MonsterMastery (cumulative XP per monster, levels, claims)
--   graduation flag           Routing/PlayerRouting.completeGraduation, after the match closes;
--                             here a player only *reaches* Level 5 ("graduation pending")
--   Ranked level requirement  Routing/RankedEligibility via LiveConfig `ranked.minLevel`,
--                             whose default is RANKED_LEVEL below

local AccountProgression = require(script.Parent.Parent.Economy.AccountProgression)
local ProfileSchema = require(script.Parent.ProfileSchema)

-- The curve's numbers live in Economy/AccountProgression (with their tuning status).
local CONFIG = AccountProgression

-- `reachedGraduation`: this call took the player from below Level 5 to Level 5 or more. The
-- profile is then "graduation pending" until the Hub runs the sequence.
export type LevelResult = { from: number, to: number, reachedGraduation: boolean }

local Progression = {}

Progression.CONFIG = CONFIG

function Progression.xpToNext(level: number): number
	local listed = CONFIG.LEVEL_TABLE[level]
	if listed then
		return listed
	end
	return math.min(CONFIG.TAIL_BASE + CONFIG.TAIL_STEP * (level - 1), CONFIG.TAIL_CAP)
end

-- Total XP from level 1 to reach `level`.
function Progression.totalXpFor(level: number): number
	local total = 0
	for at = 1, math.min(level, CONFIG.MAX_LEVEL) - 1 do
		total += Progression.xpToNext(at)
	end
	return total
end

-- Converts banked XP into levels. Call after XP was granted (RewardLedger adds it to XP).
-- Idempotent: with no new XP it changes nothing. Never touches `Beginner.Graduated`.
function Progression.applyLevels(profile: ProfileSchema.Profile): LevelResult
	local progression = profile.Progression
	local from = progression.Level
	while progression.Level < CONFIG.MAX_LEVEL do
		local needed = Progression.xpToNext(progression.Level)
		if progression.XP < needed then
			break
		end
		progression.XP -= needed
		progression.Level += 1
	end
	return {
		from = from,
		to = progression.Level,
		reachedGraduation = from < CONFIG.GRADUATION_LEVEL
			and progression.Level >= CONFIG.GRADUATION_LEVEL,
	}
end

-- Level 5+ and the graduation sequence has not run yet.
function Progression.graduationPending(profile: ProfileSchema.Profile): boolean
	return not profile.Beginner.Graduated and profile.Progression.Level >= CONFIG.GRADUATION_LEVEL
end

return table.freeze(Progression)
