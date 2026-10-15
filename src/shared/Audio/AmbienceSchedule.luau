--!strict
-- Sparse, randomized ambience one-shots per place (Presentation/Audio/HubAmbience plays them in
-- the Ambience group, 2D). Each entry waits a random time inside its range before every play, so
-- they never fall into a rhythm; ranges are wide on purpose (a bell every minute or two, a chime
-- now and then). Pure: callers pass the random roll.

export type Entry = { cue: string, min: number, max: number }

local AmbienceSchedule = {}

AmbienceSchedule.HUB = table.freeze({
	table.freeze({ cue = "Hub_DistantBell", min = 60, max = 120 }),
	table.freeze({ cue = "Hub_WindChime", min = 20, max = 45 }),
} :: { Entry })

-- Seconds until the next play of `entry` for a roll in [0, 1).
function AmbienceSchedule.delay(entry: Entry, roll: number): number
	return entry.min + (entry.max - entry.min) * math.clamp(roll, 0, 1)
end

return table.freeze(AmbienceSchedule)
