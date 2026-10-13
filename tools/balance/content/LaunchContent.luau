--!strict
-- Launch content PLANNING model (not a catalog, not a launch decision). The Early Access slice is
-- UNRESOLVED (PRODUCT_BLUEPRINT.md §16); this table only states, per content category, the
-- smallest breadth at which the progression systems the economy pays into have something to
-- show, so a scope decision can see what each system needs. Counts are compared with the real
-- catalogs by the `content` scenario.
--
-- Tags: REQUIRED_FOR_EA (the progression loop feels empty without it), POST_EA (planned soon
-- after), FUTURE (architected, later).

export type Row = {
	category: string,
	tag: "REQUIRED_FOR_EA" | "POST_EA" | "FUTURE",
	target: number, -- minimum count for the tag's milestone
	why: string,
}

return table.freeze({
	{
		category = "Monsters (live)",
		tag = "REQUIRED_FOR_EA",
		target = 4,
		why = "the four launch monsters; the roster is not capped at four",
	},
	{
		category = "Starter attacks",
		tag = "REQUIRED_FOR_EA",
		target = 4,
		why = "one per launch monster, free, always viable",
	},
	{
		category = "Alternative attacks (earned)",
		tag = "POST_EA",
		target = 4,
		why = "one early-band alternative per launch monster gives Mastery 4 a real payoff",
	},
	{
		category = "Modes (live)",
		tag = "REQUIRED_FOR_EA",
		target = 1,
		why = "Keep the Pumpkin (flagship); Capture and Hoard are planned",
	},
	{
		category = "Production maps (live)",
		tag = "REQUIRED_FOR_EA",
		target = 1,
		why = "the Crooked Suburb; greybox maps are dev-only and never offered",
	},
	{
		category = "Monster skins beyond defaults",
		tag = "POST_EA",
		target = 4,
		why = "Mastery 6 and 10 and the pass need skins to point at",
	},
	{
		category = "Titles",
		tag = "REQUIRED_FOR_EA",
		target = 8,
		why = "cheap to make; Mastery, milestones and Coins need early rewards to show",
	},
	{
		category = "Banners",
		tag = "REQUIRED_FOR_EA",
		target = 6,
		why = "Mastery 2/7 and the pass free track",
	},
	{
		category = "Profile badges",
		tag = "POST_EA",
		target = 6,
		why = "Mastery 4/10, milestones, Ranked seasons",
	},
	{
		category = "Emotes",
		tag = "POST_EA",
		target = 4,
		why = "Mastery 5, the pass, the Coin shop",
	},
	{
		category = "Victory poses / podium effects",
		tag = "POST_EA",
		target = 4,
		why = "Top 3 presentation, Mastery 8-9",
	},
	{
		category = "Pumpkin skins",
		tag = "FUTURE",
		target = 3,
		why = "Coin shop and events",
	},
	{
		category = "Battle Pass season (tiers with content)",
		tag = "POST_EA",
		target = 50,
		why = "PassConfig.TIERS; Free track Coins come from config, cosmetics per season",
	},
	{
		category = "Challenge pool (daily + weekly)",
		tag = "REQUIRED_FOR_EA",
		target = 15,
		why = "enough per class that a week rarely repeats",
	},
})
