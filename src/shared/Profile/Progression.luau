--!strict
-- Player levels, Monster Mastery levels and the milestones they unlock
-- (PLAYER_DATA_AND_PROGRESSION.md §9). Curves are TUNABLE config; milestones are LOCKED:
-- level 5 graduates from the Beginner experience, level 10 is the Ranked level requirement.

local ProfileSchema = require(script.Parent.ProfileSchema)

local CONFIG = table.freeze({
	-- XP needed to go from level L to L+1: BASE + STEP * (L - 1), capped at CAP.
	LEVEL_BASE = 300,
	LEVEL_STEP = 75,
	LEVEL_CAP_XP = 2500,
	MAX_LEVEL = 200,
	MASTERY_BASE = 400,
	MASTERY_STEP = 100,
	MASTERY_MAX_LEVEL = 50,
	GRADUATION_LEVEL = 5, -- LOCKED
	RANKED_LEVEL = 10, -- LOCKED target; other Ranked requirements live in RankedAccess
})

export type LevelResult = { from: number, to: number, graduatedNow: boolean }

local Progression = {}

Progression.CONFIG = CONFIG

function Progression.xpToNext(level: number): number
	return math.min(CONFIG.LEVEL_BASE + CONFIG.LEVEL_STEP * (level - 1), CONFIG.LEVEL_CAP_XP)
end

function Progression.masteryXpToNext(level: number): number
	return CONFIG.MASTERY_BASE + CONFIG.MASTERY_STEP * (level - 1)
end

-- Converts banked XP into levels. Call after XP was granted (RewardLedger adds it to XP).
-- Reaching the graduation level marks the player as graduated; the move to the Hub happens after
-- the match's results and rewards (never mid-match, PLACE_AND_MATCH_ARCHITECTURE.md §2).
function Progression.applyLevels(profile: ProfileSchema.Profile, now: number): LevelResult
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
	local graduatedNow = false
	if not profile.Beginner.Graduated and progression.Level >= CONFIG.GRADUATION_LEVEL then
		profile.Beginner.Graduated = true
		profile.Beginner.GraduatedAt = now
		graduatedNow = true
	end
	return { from = from, to = progression.Level, graduatedNow = graduatedNow }
end

export type MasteryResult = { monster: string, from: number, to: number }

-- Adds Mastery XP for one monster and converts it into Mastery levels.
function Progression.addMastery(
	profile: ProfileSchema.Profile,
	monster: string,
	xp: number
): MasteryResult
	local track = profile.MonsterMastery[monster]
	if not track then
		track = { XP = 0, Level = 1, Claimed = {} }
		profile.MonsterMastery[monster] = track
	end
	local from = track.Level
	track.XP += math.max(0, xp)
	while track.Level < CONFIG.MASTERY_MAX_LEVEL do
		local needed = Progression.masteryXpToNext(track.Level)
		if track.XP < needed then
			break
		end
		track.XP -= needed
		track.Level += 1
	end
	return { monster = monster, from = from, to = track.Level }
end

return table.freeze(Progression)
