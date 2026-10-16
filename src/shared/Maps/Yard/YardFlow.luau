--!strict
-- THE YARD's player flow (docs/architecture/THE_YARD.md §2): the Yard is a variant of the Hub's
-- same-server social runtime (Casual/HubCasualHost over Platform/HubCasualSession), so its states
-- are the Hub's (SOCIAL, QUEUED, LOADOUT, READY, PLAYING, POSTMATCH) and PLAY is always the
-- player's own choice. Pure; what the Yard adds on top of the shared flow lives here:
--
--   milestone   the progression moment a round earned (account level crossed a roster milestone):
--               "door" (Level 2 or 3: another monster's choice opens), "lastDoor" (Level 4: the
--               last launch monster joins), "graduation" (Level 5: the town is waiting)
--   holdNext    a round that earned a moment ends back in the SOCIAL Yard (never straight into
--               another round): the results offer only BACK TO THE YARD
--   playBlock   a graduate (Level 5 pending) is on their way to the town: PLAY waits
--   moment      the client's progression moment from the published roster (before → after)
--
-- "Beginner" is internal terminology only: none of the lines here may name it.

local Shared = script.Parent.Parent.Parent
local RosterUnlockConfig = require(Shared.Economy.RosterUnlockConfig)

local YardFlow = {}

export type Milestone = "door" | "lastDoor" | "graduation"

-- The progression moment's line (player-facing; the graduation line is YardGraduation.LINE).
YardFlow.MOMENTS = table.freeze({
	door = "ANOTHER DOOR OPENED",
	lastDoor = "THE LAST DOOR OPENS",
	graduation = "THE TOWN IS WAITING.",
} :: { [string]: string })

local RANK: { [string]: number } = { door = 1, lastDoor = 2, graduation = 3 }

local function milestoneAt(level: number): Milestone?
	if level >= RosterUnlockConfig.COMPLETE_LEVEL then
		return if level == RosterUnlockConfig.COMPLETE_LEVEL then "graduation" else nil
	elseif level == RosterUnlockConfig.FINAL_LEVEL then
		return "lastDoor"
	end
	for _, at in RosterUnlockConfig.CHOICE_LEVELS do
		if level == at then
			return "door"
		end
	end
	return nil
end

-- The biggest moment crossed going from `before` to `after` (nil when none, or no level change).
function YardFlow.milestone(before: number?, after: number?): Milestone?
	if typeof(before) ~= "number" or typeof(after) ~= "number" or after <= before then
		return nil
	end
	local best: Milestone? = nil
	for level = math.floor(before) + 1, math.floor(after) do
		local found: Milestone? = milestoneAt(level)
		if found ~= nil then
			local current: Milestone? = best
			if current == nil or RANK[found :: string] > RANK[current :: string] then
				best = found
			end
		end
	end
	return best
end

-- Whether the results of a round that took the player from `before` to `after` must lead back
-- to the SOCIAL Yard (only BACK TO THE YARD; Play Next is not offered).
function YardFlow.holdNext(before: number?, after: number?): boolean
	return YardFlow.milestone(before, after) ~= nil
end

-- Why PLAY waits for this player (an ErrorCodes value), or nil. A graduate leaves for the town.
function YardFlow.playBlock(graduationStatus: string?): string?
	return if graduationStatus == "pending" then "GRADUATION_IN_PROGRESS" else nil
end

-- The client's progression moment from two published roster views (MonsterRoster.View): a new
-- level choice opened ("door"), or the Level 4 monster joined by itself ("lastDoor"). Graduation
-- has its own beat in the world (Maps/Yard/YardGraduation).
function YardFlow.moment(before: any, after: any): Milestone?
	if typeof(after) ~= "table" or typeof(before) ~= "table" then
		return nil -- the first view of a session is a snapshot, never a moment
	end
	local finalKey = "level" .. tostring(RosterUnlockConfig.FINAL_LEVEL)
	local wasOwned: { [string]: boolean } = {}
	for _, id in if typeof(before.owned) == "table" then before.owned else {} do
		wasOwned[id] = true
	end
	for _, entry in if typeof(after.monsters) == "table" then after.monsters else {} do
		if
			typeof(entry) == "table"
			and entry.owned == true
			and entry.source == finalKey
			and not wasOwned[entry.id]
		then
			return "lastDoor"
		end
	end
	local was = if typeof(before.pending) == "table" then before.pending.key else nil
	local now = if typeof(after.pending) == "table" then after.pending.key else nil
	if typeof(now) == "string" and now ~= "starter" and now ~= was then
		return "door"
	end
	return nil
end

return table.freeze(YardFlow)
