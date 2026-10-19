--!strict
-- Retention reward values (docs/architecture/ECONOMY.md §9.7): the account-level milestones and the
-- first-of-the-day match bonuses. Read by Meta/Milestones (LEVEL_MILESTONES) and Meta/FirstOfDay
-- (FIRST_OF_DAY). Every reward is non-competitive: Coins, XP and text-only titles from
-- Catalog/LaunchCatalog (acquisition LEVEL), never power, RP or a multiplier.
--
-- Levels 2-5 are the Yard (Levels 1-4 and graduation): small Coins only, so the ~600-Coin
-- graduation beat stays a property of normal play (docs/balance/LAUNCH_ECONOMY_PROPOSAL.md §3.3).
-- After Level 50 milestones stop: the level keeps counting (AccountProgression.MAX_LEVEL) and
-- Coins come from normal play. New milestones are content, appended here.

local RewardLedger = require(script.Parent.Parent.Profile.RewardLedger)
local Tuning = require(script.Parent.Tuning)

type Rewards = RewardLedger.Rewards

export type LevelMilestone = {
	level: number,
	coins: number,
	title: string?, -- a LaunchCatalog title id (kind "title", acquisition LEVEL); text only
}

local LEVEL_MILESTONES: { LevelMilestone } = {
	{ level = 2, coins = 10 },
	{ level = 3, coins = 10 },
	{ level = 4, coins = 15 },
	{ level = 5, coins = 20, title = "title_level_yard_graduate" },
	{ level = 7, coins = 50 },
	{ level = 10, coins = 100, title = "title_level_lamplighter" },
	{ level = 15, coins = 125 },
	{ level = 20, coins = 150, title = "title_level_night_warden" },
	{ level = 25, coins = 175 },
	{ level = 30, coins = 200, title = "title_level_pumpkin_keeper" },
	{ level = 40, coins = 250, title = "title_level_hollow_lantern" },
	{ level = 50, coins = 300, title = "title_level_midnight_legend" },
}

-- Once per UTC day each, from an official match the player finished as an active participant
-- (Match/Eligibility). `keep`: the first such match of the day. `top`: the first top finish of the
-- day (TOP_PLACES, or the top half of a smaller lobby).
local FIRST_OF_DAY: { keep: Rewards, top: Rewards } = {
	keep = { coins = 15, xp = 50 },
	top = { coins = 10, xp = 30 },
}

-- FIRST NIGHT: the founder identity reward (Meta/FirstNight). NOT FOR SALE and not on any
-- store, crate or promo: it is earned by reaching `level` at any time before `launchAt` plus
-- `windowDays`. Pre-launch private testers count (the window has no start). It is a permanent
-- identity entitlement (no power, no Coins), shown as a title and badge.
local FIRST_NIGHT = {
	-- OWNER: the public-launch moment (UTC epoch seconds). 0 = NOT SET: the window stays open, so
	-- a placeholder date can never silently expire eligibility (launch directive 2026-10-19). The
	-- live value comes from live config `firstNight.launchAt` (Meta/FirstNight.configureLaunch).
	launchAt = 0,
	windowDays = 60,
	level = 2,
	key = "founder:first_night", -- the profile Entitlements key; never reused
	title = "First Night", -- display name of the title and badge
}

return Tuning.deepFreeze({
	LEVEL_MILESTONES = LEVEL_MILESTONES,
	FIRST_NIGHT = FIRST_NIGHT,
	FIRST_OF_DAY = FIRST_OF_DAY,
	TOP_PLACES = 3,

	STATUS = {
		LEVEL_MILESTONES = "PROPOSED",
		FIRST_NIGHT = "PLACEHOLDER", -- launchAt waits for the owner's public-launch moment
		FIRST_OF_DAY = "PROPOSED",
		TOP_PLACES = "TUNABLE",
	},
})
