--!strict
-- The launch achievement BADGES (docs/architecture/BADGES.md): eight, because Roblox gives only a
-- few free badge creations per experience per day. Pure data: the name and description are what
-- Creator Hub gets (name <= 50 chars, description <= 1000), `trigger` says which server moment
-- re-checks the rule, and Meta/BadgeRules decides who has earned it. Ids live in Economy/BadgeIds.
--
-- First Ranked placement and First Night are good LATER additions (kept out to stay inside the
-- free quota).

export type Trigger =
	"hubArrival" -- the first time a profile is on a Hub (after the tutorial / the Yard)
	| "settlement" -- a settled official public round (never Custom, never solo practice)
	| "graduation" -- THE YARD graduation
	| "level" -- Account Level reached (settlement)
	| "mastery" -- a Mastery track completed (settlement)
	| "ownership" -- a monster bought or unlocked

export type Badge = {
	key: string,
	name: string,
	description: string,
	trigger: Trigger,
	rule: string, -- the rule in words (Meta/BadgeRules is the code)
	art: string, -- the 512 px image under art/launch/badges/
}

local LIST: { Badge } = {
	{
		key = "welcome",
		name = "Welcome to Spookside",
		description = "You walked through the gate and into the town. The night is only beginning.",
		trigger = "hubArrival",
		rule = "first Hub arrival after the tutorial / THE YARD",
		art = "welcome_512.png",
	},
	{
		key = "first_keep",
		name = "First Keep",
		description = "Played a Keep the Pumpkin round to the end and kept the glow in the fight.",
		trigger = "settlement",
		rule = "first official public Keep the Pumpkin round participated in",
		art = "first_keep_512.png",
	},
	{
		key = "first_win",
		name = "Top of the Night",
		description = "Won your first public round. The town will remember it until morning.",
		trigger = "settlement",
		rule = "first public-round win (Keep first place, or the winning Capture team)",
		art = "first_win_512.png",
	},
	{
		key = "first_capture",
		name = "Stolen Glow",
		description = "Carried a pumpkin all the way home in Capture the Pumpkin.",
		trigger = "settlement",
		rule = "first credited capture in Capture the Pumpkin",
		art = "first_capture_512.png",
	},
	{
		key = "yard_graduate",
		name = "Yard Graduate",
		description = "Rang the bell, passed the Graduation Gate and left THE YARD behind.",
		trigger = "graduation",
		rule = "graduated THE YARD",
		art = "yard_graduate_512.png",
	},
	{
		key = "level_ten",
		name = "Night Regular",
		description = "Reached Account Level 10, where Ranked opens its doors.",
		trigger = "level",
		rule = "Account Level 10 (the Ranked unlock level)",
		art = "level_ten_512.png",
	},
	{
		key = "first_mastery",
		name = "First Mastered",
		description = "Lit every candle on a monster's Mastery track.",
		trigger = "mastery",
		rule = "first monster with a completed Mastery track",
		art = "first_mastery_512.png",
	},
	{
		key = "all_ten",
		name = "Whole Crooked Crew",
		description = "Own all ten monsters. The whole crew is finally on the bench.",
		trigger = "ownership",
		rule = "own all ten launch monsters",
		art = "all_ten_512.png",
	},
}

local BY_KEY: { [string]: Badge } = {}
for _, badge in LIST do
	BY_KEY[badge.key] = badge
end

local BadgeCatalog = {}

-- Roblox badge limits (Creator Hub).
BadgeCatalog.MAX_NAME = 50
BadgeCatalog.MAX_DESCRIPTION = 1000
-- Account Level of the level_ten badge. tests/Badges.spec checks it equals the Ranked unlock level.
BadgeCatalog.LEVEL_TEN = 10

BadgeCatalog.LIST = table.freeze(LIST)

function BadgeCatalog.get(key: string): Badge?
	return BY_KEY[key]
end

function BadgeCatalog.keys(): { string }
	local keys = {}
	for _, badge in LIST do
		table.insert(keys, badge.key)
	end
	return keys
end

return table.freeze(BadgeCatalog)
