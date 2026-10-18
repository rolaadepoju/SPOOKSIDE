--!strict
-- Seasons are the calendar; the Battle Pass and the Ranked season are separate things a season
-- points at (a season may run without a pass, and a Ranked season id is its own key so Ranked
-- history stays separate). Season data is server config (replicated, so never secret).
--
-- S1 "Haunted Harvest" is the launch season (owner-locked 2026-10-18): it opens the first Ranked
-- season "S1". 56 days (Economy/PassConfig.SEASON_DAYS). No Battle Pass is attached here.

export type Season = {
	id: string, -- SeasonId, e.g. "S1"; saved in profiles and ledger keys, never reused
	displayName: string,
	startsAt: number, -- server time (UTC seconds)
	endsAt: number,
	battlePassId: string?,
	rankedSeasonId: string?,
	eventIds: { string }, -- live events that belong to this season (content hooks)
}

local SeasonCatalog = {}

local DAY = 86400
local S1_START = 1792281600 -- 2026-10-18T00:00:00Z

SeasonCatalog.SEASONS = table.freeze({
	table.freeze({
		id = "S1",
		displayName = "Haunted Harvest",
		startsAt = S1_START,
		endsAt = S1_START + 56 * DAY, -- 2026-12-13T00:00:00Z
		battlePassId = nil,
		rankedSeasonId = "S1",
		eventIds = table.freeze({}),
	}),
} :: { Season })

-- Problems with a season list: bad ids, inverted dates, overlaps, reused ids.
function SeasonCatalog.validate(seasons: { Season }): { string }
	local problems = {}
	local ids: { [string]: boolean } = {}
	local ranked: { [string]: boolean } = {}
	local sorted = table.clone(seasons)
	table.sort(sorted, function(a, b)
		return a.startsAt < b.startsAt
	end)
	for index, season in sorted do
		if not string.match(season.id, "^[%w_]+$") or #season.id > 16 or ids[season.id] then
			table.insert(problems, "bad or duplicate season id " .. season.id)
		end
		ids[season.id] = true
		if season.endsAt <= season.startsAt then
			table.insert(problems, season.id .. " ends before it starts")
		end
		local previous = sorted[index - 1]
		if previous and season.startsAt < previous.endsAt then
			table.insert(problems, season.id .. " overlaps " .. previous.id)
		end
		local rankedId = season.rankedSeasonId
		if rankedId then
			if ranked[rankedId] then
				table.insert(problems, "ranked season reused: " .. rankedId)
			end
			ranked[rankedId] = true
		end
	end
	return problems
end

function SeasonCatalog.current(seasons: { Season }, now: number): Season?
	for _, season in seasons do
		if now >= season.startsAt and now < season.endsAt then
			return season
		end
	end
	return nil
end

-- The Ranked season id running at `now` (nil between seasons): what a server queues and settles
-- Ranked matches under (PlatformServer.Environment.seasonId).
function SeasonCatalog.rankedSeasonAt(seasons: { Season }, now: number): string?
	local season = SeasonCatalog.current(seasons, now)
	return season and season.rankedSeasonId
end

function SeasonCatalog.get(seasons: { Season }, id: string): Season?
	for _, season in seasons do
		if season.id == id then
			return season
		end
	end
	return nil
end

return table.freeze(SeasonCatalog)
