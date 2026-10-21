--!strict
-- What's New (Screens/Hub/WhatsNewBook; offered by Onboarding/WhatsNew): the launch panel's words,
-- engine-free. One small versioned table per announcement (CONTENT[id]); a later update adds a
-- new id beside it, nothing else.
--
-- Two variants over the same content:
--   hub   the full launch: Season 1 with its countdown, Capture the Pumpkin, Last Train, the
--         Monster Trunk, monster style, Mastery and a short Ranked line. A card's button opens an
--         existing book only when the Hub view says that book is open to this player (the pass
--         only while it runs, the Shop only with the store flag); the book itself still applies
--         every rule. PLAY is the main button.
--   yard  THE YARD (levels 1-4): shorter, and nothing in it leads anywhere the Yard does not
--         already allow: no Shop, Ranked or Hub-only door, only "waiting in Spookside" lines and
--         PLAY.
--
-- Truthful copy only: no price but the real ones (399 Robux premium, 350 Coins for the Monster
-- Trunk), premium never sold as faster progress or power, Mastery earned only, and the season end
-- read from the server's own end time.

local PassBookView = require(script.Parent.PassBookView)

local WhatsNewView = {}

export type Target = "pass" | "store" | "mastery"

export type Card = {
	id: string,
	icon: string, -- an Ink/Icons name
	kicker: string,
	title: string,
	line: string,
	extra: string?, -- a short second line (the countdown, a price)
	hero: boolean?, -- the large first card
	button: { label: string, target: Target }?,
}

export type View = {
	id: string,
	kicker: string,
	title: string,
	cards: { Card },
	primary: string, -- the main button (PLAY)
}

WhatsNewView.SEASON_END_TEXT = "Ends December 1 at 10 AM CST"

local function passRunning(state: any): boolean
	return typeof(state) == "table"
		and typeof(state.battlePass) == "table"
		and typeof(state.battlePass.tiers) == "table"
end

local function storeOpen(state: any): boolean
	return typeof(state) == "table"
		and typeof(state.store) == "table"
		and state.store.preview == true
end

local function seasonCard(state: any, now: number, withButton: boolean): Card
	local countdown = if passRunning(state)
		then PassBookView.countdown(state.battlePass.endsAt, now)
		else nil
	return {
		id = "season",
		icon = "rewards",
		kicker = "Season 1 · Battle Pass",
		title = "Midnight Mail",
		line = "30 tiers on a Free and a Premium track. Play to earn Pass XP and claim as you go.",
		extra = if countdown
			then countdown .. " · " .. WhatsNewView.SEASON_END_TEXT
			else WhatsNewView.SEASON_END_TEXT,
		hero = true,
		button = if withButton and passRunning(state)
			then { label = "Open pass", target = "pass" }
			else nil,
	}
end

local PREMIUM_NOTE =
	"Premium (399 Robux) adds its own cosmetic rewards on the same tiers: never faster progress or power."

-- The view for `state` (query.hub), server time `now` and the variant.
function WhatsNewView.build(state: any, now: number, variant: "hub" | "yard"): View
	if variant == "yard" then
		return {
			id = "launch_s1_2026",
			kicker = "Spookside launch",
			title = "What's New",
			primary = "Play",
			cards = {
				seasonCard(state, now, false),
				{
					id = "ahead",
					icon = "pumpkin",
					kicker = "Waiting in Spookside",
					title = "Capture the Pumpkin · Last Train",
					line = "A new team mode and a new map wait for you after the Yard.",
				},
				{
					id = "mastery",
					icon = "candle",
					kicker = "Earned only",
					title = "Mastery",
					line = "Ten candles for every monster you play. Candle 10 lights MASTERED Night-Gold.",
				},
			},
		}
	end
	local season = seasonCard(state, now, true)
	season.line = season.line .. " " .. PREMIUM_NOTE
	return {
		id = "launch_s1_2026",
		kicker = "Spookside launch",
		title = "What's New",
		primary = "Play",
		cards = {
			season,
			{
				id = "capture",
				icon = "pumpkin",
				kicker = "New team mode",
				title = "Capture the Pumpkin",
				line = "Steal the other team's pumpkin and carry it home.",
			},
			{
				id = "lasttrain",
				icon = "flame",
				kicker = "New map",
				title = "Last Train",
				line = "A moonlit trainyard, now in the Casual rotation.",
			},
			{
				id = "trunk",
				icon = "locker",
				kicker = "350 Coins",
				title = "Monster Trunk",
				line = "Cosmetics for the monster you choose. The Shop shows the odds and the pool.",
				button = if storeOpen(state) then { label = "Shop", target = "store" } else nil,
			},
			{
				id = "style",
				icon = "profile",
				kicker = "Monster style",
				title = "Skins, emotes and poses",
				line = "New skins, emotes, READY animations and result poses for your monsters.",
			},
			{
				id = "mastery",
				icon = "candle",
				kicker = "Earned only",
				title = "Mastery",
				line = "Ten candles per monster. Candle 10 lights MASTERED Night-Gold. Never sold.",
				button = { label = "Mastery", target = "mastery" },
			},
			{
				id = "ranked",
				icon = "ranked",
				kicker = "From Level 10",
				title = "Ranked",
				line = "Five placement games set your first rank.",
			},
		},
	}
end

return table.freeze(WhatsNewView)
