--!strict
-- Server-only place-role table: which PlaceId plays Router, Beginner, Hub and Match. Every slot is
-- 0 ("not set") on purpose: the developer types in the real ids of the private dev experience by
-- hand. Never guess or invent an id here.
--
-- Rules (Platform/PlaceDirectory validates them at boot and logs a one-line diagnosis):
--   * each role gets its own place (one id in two slots refuses the whole table);
--   * any slot may stay 0: the flows that need it stay inert (arrival needs Router, Beginner and
--     Hub; Current Game, Ranked and Customs need Hub and Match);
--   * a place whose id is not listed runs no platform system at all (Studio, harnesses).

return table.freeze({
	Router = 0,
	Beginner = 0,
	Hub = 0,
	Match = 0,
})
