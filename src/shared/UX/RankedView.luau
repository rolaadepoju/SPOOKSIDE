--!strict
-- View models for Ranked (docs/architecture/RANKED_SYSTEM.md §6): the Hub's Ranked tab and the rank
-- slip on the results sheet. Pure and read-only. Every number is the server's (query.hub `ranked`,
-- SpkData.Rewards `ranked`); the client never computes a rank, a rating or eligibility, and
-- QUEUE / CANCEL are intents the server validates.
--
-- Badges: ONE mapping table, badge key -> uploaded image id. The key is RankedMath.Rung.key
-- ("rank_gold_3", "rank_master"; the digit is the division numeral, so 3 is the entry division).
-- 0 = not uploaded yet: the runtime draws the ink/text badge (the rank's initials on a stamp).
-- TEMP: fill the ids in here when the art is uploaded. Source files:
-- art/launch/ranked/v2/badges/128/<key>_128.png (one 128 px image per rung; the panel and the
-- results slip scale it).

local Shared = script.Parent.Parent
local RankedMath = require(Shared.Ranked.RankedMath)
local HubViews = require(script.Parent.HubViews)
local SliceViews = require(script.Parent.SliceViews)

local RankedView = {}

RankedView.BADGES = table.freeze({
	rank_unranked = 0, -- no Unranked art in the v2 set: the ink "?" stamp stays
	rank_bronze_3 = 135932061112600,
	rank_bronze_2 = 124627526367127,
	rank_bronze_1 = 72740678234888,
	rank_silver_3 = 114912146250979,
	rank_silver_2 = 78019889767085,
	rank_silver_1 = 78237278971557,
	rank_gold_3 = 75121020313685,
	rank_gold_2 = 124475669381775,
	rank_gold_1 = 111259704216109,
	rank_platinum_3 = 82618624701338,
	rank_platinum_2 = 124165979908672,
	rank_platinum_1 = 140510940741773,
	rank_diamond_3 = 73848504969560,
	rank_diamond_2 = 84616826495492,
	rank_diamond_1 = 109951247139633,
	rank_master = 73843044259619,
	rank_nightmare = 125050939687570,
	rank_spookside_legend = 81319575433298,
} :: { [string]: number })

export type Badge = {
	rank: string, -- display name ("Gold II", "Unranked")
	key: string, -- the badge art key ("rank_gold_2", "rank_unranked")
	label: string, -- UPPERCASE for stamps and titles ("GOLD II")
	short: string, -- the ink badge's mark ("G2", "M", "?")
	tier: string, -- "Gold", "Master", "Unranked"
	image: string?, -- the uploaded badge, nil while its id is 0 (text fallback)
}

local SHORT_TIER: { [string]: string } = {
	Bronze = "B",
	Silver = "S",
	Gold = "G",
	Platinum = "P",
	Diamond = "D",
	Master = "M",
	Nightmare = "N",
	["Spookside Legend"] = "L",
}

-- `ids`: the badge id table (default BADGES; a test passes its own).
function RankedView.badge(rank: string?, ids: { [string]: number }?): Badge
	local name = if typeof(rank) == "string" and RankedMath.isRank(rank)
		then rank
		else RankedMath.CONFIG.UNRANKED
	local tier = RankedMath.tierOf(name)
	local division = string.match(name, " (I+)$")
	local key = RankedMath.keyOf(name) or "rank_unranked"
	local id = (ids or RankedView.BADGES)[key] or 0
	return {
		rank = name,
		key = key,
		label = string.upper(name),
		short = if SHORT_TIER[tier]
			then SHORT_TIER[tier] .. (if division then tostring(#division) else "")
			else "?",
		tier = tier,
		image = if id > 0 then "rbxassetid://" .. id else nil,
	}
end

export type QueueAction = {
	intent: "ranked.queue" | "ranked.cancel",
	label: string,
	enabled: boolean,
	reason: string?, -- why it is disabled, in plain words
}

export type Hub = {
	locked: boolean,
	checklist: { HubViews.RankedLine }, -- while locked: the server's eligibility, with progress
	note: string, -- one plain line under the badge
	badge: Badge,
	placed: boolean,
	placements: string?, -- "Placements 2 / 5" while unranked
	progress: number?, -- 0..1 through the current division (placed only)
	progressText: string?, -- "12 / 50 to GOLD III"
	season: string?, -- "Season: Haunted Harvest"
	record: string?, -- "12 matches · 2 wins · 5 top 3"
	searching: boolean,
	matched: boolean, -- a match was found: the trip follows (Screens/TravelCard)
	since: number?, -- server time the ticket was queued (for the elapsed clock)
	modeId: string?,
	action: QueueAction,
}

local function action(state: { [string]: any }?, id: string): { enabled: boolean, code: string? }
	local actions = state and state.actions
	local entry = actions and actions[id]
	if typeof(entry) == "table" then
		return { enabled = entry.enabled == true, code = entry.code }
	end
	return { enabled = false, code = nil }
end

-- The Hub's Ranked tab from query.hub. `queue` is the latest queue push ({ state, since }) when
-- it is newer than the hub snapshot (searching starts and stops between refreshes).
function RankedView.hub(state: { [string]: any }?, queue: { [string]: any }?): Hub
	local eligibility = HubViews.ranked(state)
	local ranked = state and state.ranked
	local standing = typeof(ranked) == "table" and ranked.standing or nil
	local rank = if typeof(standing) == "table" then standing.rank else nil
	local placed = typeof(standing) == "table" and standing.placed == true
	local badge = RankedView.badge(rank)
	local hubQueue = typeof(ranked) == "table" and ranked.queue or nil
	local current = if typeof(queue) == "table" then queue else hubQueue
	local searching = typeof(current) == "table" and current.state == "searching"
	local since = if searching and typeof(current.since) == "number" then current.since else nil

	local placements: string? = nil
	local progress: number? = nil
	local progressText: string? = nil
	local season: string? = nil
	local record: string? = nil
	if typeof(standing) == "table" then
		if not placed then
			placements = string.format(
				"Placements %d / %d",
				standing.placementsPlayed or 0,
				standing.placementsTotal or RankedMath.CONFIG.PLACEMENTS
			)
		elseif typeof(standing.progress) == "table" then
			local p = standing.progress
			progress = math.clamp(p.fraction or 0, 0, 1)
			progressText = if standing.nextRank and (p.span or 0) > 0
				then string.format(
					"%d / %d to %s",
					p.into or 0,
					p.span,
					string.upper(standing.nextRank)
				)
				else "Top of the ladder"
		end
		if typeof(standing.seasonName) == "string" then
			season = "Season: " .. standing.seasonName
		end
		if (standing.matches or 0) > 0 then
			record = string.format(
				"%d %s · %d %s · %d top 3",
				standing.matches,
				if standing.matches == 1 then "match" else "matches",
				standing.wins or 0,
				if standing.wins == 1 then "win" else "wins",
				standing.topFinishes or 0
			)
		end
	end

	local queueAction = action(state, "ranked.queue")
	local matched = typeof(current) == "table" and current.state == "matchFound"
	local act: QueueAction
	if matched then
		act =
			{ intent = "ranked.cancel", label = "Cancel", enabled = false, reason = "Match found" }
	elseif searching then
		act = { intent = "ranked.cancel", label = "Cancel", enabled = true, reason = nil }
	else
		act = {
			intent = "ranked.queue",
			label = "Queue",
			enabled = queueAction.enabled and not eligibility.locked,
			reason = if queueAction.enabled
				then nil
				else SliceViews.errorText(queueAction.code or "QUEUE_NOT_ELIGIBLE"),
		}
	end

	local note = if eligibility.locked
		then eligibility.note
		elseif matched then "Match found! Get ready."
		elseif searching then "Looking for rivals near your rank. Solo queue."
		elseif not placed then "Play 5 placement matches to earn your rank."
		else "Finish higher than your rivals to climb. Solo queue."
	return {
		locked = eligibility.locked,
		checklist = if eligibility.locked then eligibility.lines else {},
		note = note,
		badge = badge,
		placed = placed,
		placements = placements,
		progress = progress,
		progressText = progressText,
		season = season,
		record = record,
		searching = searching,
		matched = matched,
		since = since,
		modeId = if typeof(current) == "table" then current.modeId else nil,
		action = act,
	}
end

-- "In queue 1:07" for the searching state, from server times.
function RankedView.elapsed(since: number?, now: number): string
	return "In queue " .. SliceViews.clock(if since then math.max(0, now - since) else 0)
end

export type Result = {
	badge: Badge,
	delta: string, -- "+16", "−7", "±0"
	placement: string?, -- "3rd of 8"
	stamp: string?, -- "Promoted" | "Demoted" | "Ranked!" (first rank)
	tone: "candle" | "ink" | "success",
	line: string, -- one plain line: placements, unrated, left early
}

local function ordinal(n: number): string
	local tens = n % 100
	local suffix = "th"
	if tens < 11 or tens > 13 then
		local last = n % 10
		suffix = if last == 1
			then "st"
			elseif last == 2 then "nd"
			elseif last == 3 then "rd"
			else "th"
	end
	return tostring(n) .. suffix
end

-- The results sheet's rank slip from this player's own published result (ResultsViews.forPlayer,
-- SpkData.Rewards). Nil when the match was not Ranked or nothing was settled here.
function RankedView.result(rewards: { [string]: any }?): Result?
	local line = typeof(rewards) == "table" and rewards.ranked or nil
	if typeof(line) ~= "table" then
		return nil
	end
	local delta = tonumber(line.delta) or 0
	local deltaText = if delta > 0
		then "+" .. delta
		elseif delta < 0 then "−" .. math.abs(delta)
		else "±0"
	local change = line.change or (rewards :: { [string]: any }).rankChanged
	local stamp: string? = nil
	local tone: "candle" | "ink" | "success" = "ink"
	if change == "promoted" then
		stamp, tone = "Promoted", "success"
	elseif change == "demoted" then
		stamp, tone = "Demoted", "ink"
	elseif change == "placed" then
		stamp, tone = "Ranked!", "candle"
	end
	local text: string
	if line.rated == false then
		text = string.format(
			"Not rated: fewer than %d players. Rank unchanged.",
			RankedMath.CONFIG.MIN_LOBBY
		)
		stamp, tone = "Not rated", "ink"
	elseif line.abandoned then
		text = "Left early: counted as last place."
	elseif line.inPlacements and line.newRank == RankedMath.CONFIG.UNRANKED then
		text = string.format(
			"Placement %d / %d",
			line.placementsPlayed or 0,
			line.placementsTotal or RankedMath.CONFIG.PLACEMENTS
		)
	elseif change == "placed" then
		text = "Placements done. Your rank: " .. string.upper(line.newRank or "")
	elseif change == "demoted" then
		text = "Down a step. You'll climb back."
	else
		text = "Rating " .. deltaText
	end
	return {
		badge = RankedView.badge(line.newRank),
		delta = deltaText,
		placement = if typeof(line.placement) == "number"
				and typeof(line.lobbySize) == "number"
			then string.format("%s of %d", ordinal(line.placement), line.lobbySize)
			else nil,
		stamp = stamp,
		tone = tone,
		line = text,
	}
end

export type ProfileRank = {
	badge: Badge,
	placed: boolean,
	label: string, -- "UNRANKED — Placements 2/5" or "GOLD II"
	season: string?, -- "Season: Haunted Harvest"
	peak: string?, -- "Season peak: GOLD I" (placed, when the peak is above the current rank)
	record: string?, -- "12 matches · 2 wins · 5 top 3"
	history: { string }, -- finished seasons, newest first: "Haunted Harvest · peak GOLD II"
	empty: string?, -- said when no season has finished yet
}

-- "UNRANKED — Placements 2/5" before the fifth qualifying placement, else the rank ("GOLD II").
function RankedView.rankLabel(
	rank: string?,
	placementsPlayed: number?,
	placementsTotal: number?
): string
	local total = placementsTotal or RankedMath.CONFIG.PLACEMENTS
	local played = math.clamp(placementsPlayed or 0, 0, total)
	local name = if typeof(rank) == "string" and RankedMath.isRank(rank)
		then rank
		else RankedMath.CONFIG.UNRANKED
	if played < total or name == RankedMath.CONFIG.UNRANKED then
		return string.format("UNRANKED — Placements %d/%d", played, total)
	end
	return string.upper(name)
end

-- The Profile book's Ranked line from the server's standing (Ranked/RankedSummary in query.hub,
-- never a rank the client works out) and the card's finished seasons (Meta/ProfileCard
-- `rankedHistory`: season and peak rank only, never a rating). `seasonName` resolves a season id.
function RankedView.profile(
	standing: { [string]: any }?,
	history: { any }?,
	seasonName: ((string) -> string?)?
): ProfileRank
	local s: { [string]: any } = if typeof(standing) == "table" then standing else {}
	local placed = s.placed == true
	local rank = if placed then s.rank else nil
	local label = RankedView.rankLabel(rank, s.placementsPlayed, s.placementsTotal)
	local peak: string? = nil
	if
		placed
		and typeof(s.peakRank) == "string"
		and RankedMath.isRank(s.peakRank)
		and s.peakRank ~= s.rank
		and RankedMath.rankOrder(s.peakRank) > RankedMath.rankOrder(s.rank)
	then
		peak = "Season peak: " .. string.upper(s.peakRank)
	end
	local record: string? = nil
	if (tonumber(s.matches) or 0) > 0 then
		record = string.format(
			"%d %s · %d %s · %d top 3",
			s.matches,
			if s.matches == 1 then "match" else "matches",
			s.wins or 0,
			if s.wins == 1 then "win" else "wins",
			s.topFinishes or 0
		)
	end
	local lines: { string } = {}
	local seasons: { any } = if typeof(history) == "table" then history else {}
	for _, entry in seasons do
		if typeof(entry) ~= "table" or typeof(entry.seasonId) ~= "string" then
			continue
		end
		local named = if seasonName then seasonName(entry.seasonId) else nil
		local name: string = named or entry.seasonId
		local best = if typeof(entry.peakRank) == "string"
				and RankedMath.isRank(entry.peakRank)
			then entry.peakRank
			else RankedMath.CONFIG.UNRANKED
		table.insert(
			lines,
			if best == RankedMath.CONFIG.UNRANKED
				then name .. " · unranked"
				else name .. " · peak " .. string.upper(best)
		)
	end
	return {
		badge = RankedView.badge(rank),
		placed = placed,
		label = label,
		season = if typeof(s.seasonName) == "string" then "Season: " .. s.seasonName else nil,
		peak = peak,
		record = record,
		history = lines,
		empty = if #lines == 0 then "No finished seasons yet." else nil,
	}
end

return table.freeze(RankedView)
