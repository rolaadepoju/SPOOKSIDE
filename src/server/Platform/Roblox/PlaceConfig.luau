--!strict
-- Server-only place-role tables, one per Roblox universe, selected at runtime by `game.GameId`
-- (Platform/PlaceDirectory.environmentFor / rolesFor). A place id only gets a role inside the
-- universe it belongs to, so ids from one universe can never route players of another, and any
-- universe not listed here (Studio's unpublished places, harnesses, other experiences) is inert.
--
-- Never guess or invent an id: every entry is copied from Roblox after the places exist.
--
-- Rules (Platform/PlaceDirectory validates each role table at boot and logs a one-line diagnosis):
--   * each role gets its own place (one id in two slots refuses the whole table);
--   * any slot may stay 0: the flows that need it stay inert (arrival needs Router, Tutorial,
--     Beginner and Hub; Current Game, Ranked and Customs need Hub and Match);
--   * a place whose id is not listed runs no platform system at all.
--
-- Environments:
--
--   PRIVATE DEV: "SPOOKSIDE DEV - Platform Test", universe 10770745836, owned by the RolaWorks
--   group (446344096), private (only RolaWorks collaborators can join; nothing is public).
--   Created 2026-10-13 for persistence and cross-place verification
--   (docs/testing/PERSISTENCE_STUDIO_VERIFICATION.md). TEST INFRASTRUCTURE ONLY: these ids must
--   never be reused as production ids. Live servers there keep profiles under the DataStore scope
--   "dev"; Studio uses session memory unless a developer opts in to the "studio" scope.
--
--   PRODUCTION: "SPOOKSIDE", universe 10771775715, owned by the RolaWorks group (446344096).
--   Created 2026-10-18 from Studio (Publish As, Creator RolaWorks, Team Create off). PRIVATE until
--   the owner approves the public release. No dataScope (the default DataStore scope = live data),
--   no matchMaps (production map rules: live catalog maps only), no devMinPlayers, no
--   devRankedMinPlayers, no devStore.
--   Place names in Creator Hub: the start place is "SPOOKSIDE" (a start place shares the
--   experience name), then "SPOOKSIDE — First Knock", "SPOOKSIDE — The Yard", "SPOOKSIDE — Hub"
--   and "SPOOKSIDE — Ranked & Custom".

local PRIVATE_DEV_UNIVERSE = 10770745836
local PRODUCTION_UNIVERSE = 10771775715

return table.freeze({
	[PRIVATE_DEV_UNIVERSE] = table.freeze({
		name = "private-dev",
		dataScope = "dev",
		-- The maps the dev Match place builds (Maps/MapLoader; default.project.json carries the kit).
		-- Matchmaking/MatchMapRules lets Casual run exactly these here, so production stays strict.
		matchMaps = { "crooked_suburb", "last_train" },
		-- TEST OVERRIDE (private dev only, remove for closed tests with several accounts): managed
		-- Casual matches start with one player, so one developer can run Hub → Match → Hub alone.
		devMinPlayers = 1,
		-- TEST OVERRIDE (private dev only): a Ranked lobby of one forms after 10 s and its reserved
		-- Match server starts with one player, so one developer can live-test Hub → Ranked queue →
		-- Match → results → Hub alone. Under 4 players a Ranked match is UNRATED (no rating change,
		-- no placement). Remove for closed tests with several accounts.
		devRankedMinPlayers = 1,
		-- DEV STORE (Platform/DevStoreSwitch): OFF for players. The current Coins table is an
		-- INTERNAL purchase tester (owner rejected it as player-facing, 2026-10-16); it opens only
		-- when Workspace attribute DevStoreEnable is set in Studio. Set `devStore = true` here only
		-- once the redesigned player Shop replaces it.
		devStore = false,
		places = table.freeze({
			Router = 102083241386412, -- the universe's start place
			Beginner = 117252960645693,
			Hub = 79897567833540,
			Match = 131727241603398,
			-- The First Knock (one-time solo tutorial). Created 2026-10-15 in this universe, owned
			-- by RolaWorks; private like the rest (docs/tutorial/THE_FIRST_KNOCK.md).
			Tutorial = 78418564011821,
		}),
	}),
	[PRODUCTION_UNIVERSE] = table.freeze({
		name = "production",
		places = table.freeze({
			Router = 101237011794976, -- "SPOOKSIDE" (the start place)
			Tutorial = 104134382392644, -- "SPOOKSIDE — First Knock"
			Beginner = 128043530827058, -- "SPOOKSIDE — The Yard"
			Hub = 138850929679441, -- "SPOOKSIDE — Hub"
			Match = 88170098465064, -- "SPOOKSIDE — Ranked & Custom" (reserved servers only)
		}),
	}),
})
