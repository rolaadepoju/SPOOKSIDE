--!strict
-- Leaderboard definitions (docs/architecture/PLAYER_DATA_AND_PROGRESSION.md §10). Three separate
-- ecosystems that never mix: Career (official Casual + Ranked), Casual, Ranked. Ranked boards are
-- season-scoped only, so current and historical seasons stay apart. Custom never contributes
-- (Leaderboards/LeaderboardPolicy). Friends is a query-time filter over the same board, not a
-- separate write.

export type Ecosystem = "Career" | "Casual" | "Ranked"

export type Window = "allTime" | "daily" | "weekly" | "season"

-- add: increment by the match's value; set: overwrite with the profile's current value.
export type Aggregate = "add" | "set"

export type Stat = "Wins" | "Top3" | "Score" | "PossessionSeconds" | "ModeWins" | "Level" | "Rating"

export type BoardDef = {
	id: string,
	ecosystem: Ecosystem,
	stat: Stat,
	windows: { Window },
	aggregate: Aggregate,
	perMode: boolean?, -- one board per mode id (e.g. Casual mode wins)
}

local BOARDS: { BoardDef } = {
	{
		id = "career_wins",
		ecosystem = "Career",
		stat = "Wins",
		windows = { "allTime", "weekly" },
		aggregate = "add",
	},
	{
		id = "career_pumpkin_time",
		ecosystem = "Career",
		stat = "PossessionSeconds",
		windows = { "allTime" },
		aggregate = "add",
	},
	{
		id = "career_score",
		ecosystem = "Career",
		stat = "Score",
		windows = { "allTime" },
		aggregate = "add",
	},
	{
		id = "account_level",
		ecosystem = "Career",
		stat = "Level",
		windows = { "allTime" },
		aggregate = "set",
	},
	{
		id = "casual_wins",
		ecosystem = "Casual",
		stat = "Wins",
		windows = { "allTime", "daily", "weekly" },
		aggregate = "add",
	},
	{
		id = "casual_top3",
		ecosystem = "Casual",
		stat = "Top3",
		windows = { "allTime", "weekly" },
		aggregate = "add",
	},
	{
		id = "casual_possession",
		ecosystem = "Casual",
		stat = "PossessionSeconds",
		windows = { "allTime", "daily", "weekly" },
		aggregate = "add",
	},
	{
		id = "casual_mode_wins",
		ecosystem = "Casual",
		stat = "ModeWins",
		windows = { "allTime", "weekly" },
		aggregate = "add",
		perMode = true,
	},
	{
		id = "ranked_rating",
		ecosystem = "Ranked",
		stat = "Rating", -- the Ranked rating once placements are done (RANKED_SYSTEM.md)
		windows = { "season" },
		aggregate = "set",
	},
	{
		id = "ranked_wins",
		ecosystem = "Ranked",
		stat = "Wins",
		windows = { "season" },
		aggregate = "add",
	},
	{
		id = "ranked_top3",
		ecosystem = "Ranked",
		stat = "Top3",
		windows = { "season" },
		aggregate = "add",
	},
}
for _, def in BOARDS do
	table.freeze(def.windows)
	table.freeze(def)
end
table.freeze(BOARDS)

local LeaderboardCatalog = {}

LeaderboardCatalog.BOARDS = BOARDS

function LeaderboardCatalog.get(id: string): BoardDef?
	for _, def in BOARDS do
		if def.id == id then
			return def
		end
	end
	return nil
end

function LeaderboardCatalog.supports(def: BoardDef, window: Window): boolean
	return table.find(def.windows, window) ~= nil
end

return table.freeze(LeaderboardCatalog)
