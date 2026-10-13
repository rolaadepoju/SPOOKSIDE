--!strict
-- Seasons are the calendar; the Battle Pass and the Ranked season are separate things a season
-- points at (a season may run without a pass, and a Ranked season id is its own key so Ranked
-- history stays separate). Season data is server config. The list is empty until real dates are
-- scheduled (the launch slice is UNRESOLVED, PRODUCT_BLUEPRINT.md §16).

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

SeasonCatalog.SEASONS = table.freeze({} :: { Season })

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

function SeasonCatalog.get(seasons: { Season }, id: string): Season?
	for _, season in seasons do
		if season.id == id then
			return season
		end
	end
	return nil
end

return table.freeze(SeasonCatalog)
