--!strict
-- Who actually played (RANKED_SYSTEM.md §3.5, PLAYER_DATA_AND_PROGRESSION.md §7). One rule for
-- rewards, stats and Ranked: a player who is merely present (AFK, idling, carried by the lobby)
-- never earns rewards or positive RP.
--
--   absent   played less than MIN_PLAY_FRACTION of the match (late join, early leave, idle)
--   passive  present, but no objective or impact event at all
--   active   present and did something that matters (grabbed, held, stole, forced a drop,
--            landed an impactful hit, threw)

export type Level = "active" | "passive" | "absent"

export type Activity = {
	playedSeconds: number,
	grabs: number,
	possession: number,
	steals: number,
	forcedDrops: number,
	throws: number,
	impacts: number,
}

local Participation = {}

Participation.MIN_PLAY_FRACTION = 0.35 -- TUNABLE
Participation.MIN_PLAY_SECONDS = 30 -- TUNABLE floor for short matches

-- Seconds a player must have played in a match of `matchSeconds` to count at all.
function Participation.thresholdSeconds(matchSeconds: number): number
	local needed = math.min(Participation.MIN_PLAY_SECONDS, matchSeconds)
	return math.max(needed, Participation.MIN_PLAY_FRACTION * matchSeconds)
end

function Participation.evaluate(activity: Activity, matchSeconds: number): Level
	if activity.playedSeconds < Participation.thresholdSeconds(matchSeconds) then
		return "absent"
	end
	local did = activity.grabs
		+ activity.steals
		+ activity.forcedDrops
		+ activity.throws
		+ activity.impacts
	if did == 0 and activity.possession <= 0 then
		return "passive"
	end
	return "active"
end

return table.freeze(Participation)
