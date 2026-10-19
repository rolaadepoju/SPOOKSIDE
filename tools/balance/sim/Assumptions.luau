--!strict
-- Every modelling assumption the balance simulations make that is NOT production config. These
-- are guesses about how real players and matches behave; they are reported with every run and
-- must be replaced by telemetry (NEEDS TELEMETRY) once Early Access data exists.
--
-- Match timing reads the real lifecycle and mode config, so a change there moves the sims too.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local KeepThePumpkin = require(Shared.Modes.KeepThePumpkin)
local MatchLifecycle = require(Shared.Match.MatchLifecycle)

local phases = MatchLifecycle.DEFAULT_DURATIONS

return table.freeze({
	-- Match length (real config)
	LIVE_SECONDS = KeepThePumpkin.MATCH_DURATION,
	PRE_SECONDS = phases.Loadout + phases.Locked + phases.Loading + phases.Intro + phases.Countdown,
	POST_SECONDS = phases.Ending
		+ phases.Outro
		+ phases.Podium
		+ phases.Scoreboard
		+ phases.Rewards,
	-- Time between matches (queue, teleport, Hub). NEEDS TELEMETRY.
	BETWEEN_SECONDS = table.freeze({ Beginner = 20, Casual = 45, Ranked = 75 }),
	-- Hub time per session outside matches (claims, Locker, social). NEEDS TELEMETRY.
	HUB_SECONDS_PER_SESSION = 180,

	-- Lobby sizes (inclusive ranges). NEEDS TELEMETRY.
	LOBBY = table.freeze({
		Beginner = table.freeze({ 6, 12 }),
		Casual = table.freeze({ 10, 16 }),
		Ranked = table.freeze({ 12, 16 }),
	}),
	-- Opponent skill (latent z, population N(0, 1)). Beginner lobbies hold other new players;
	-- Casual has no skill matching (PLATFORM_AND_META_SERVICES.md §17).
	BEGINNER_LOBBY_MEAN = -0.8,
	BEGINNER_LOBBY_SD = 0.7,
	-- One match's performance = skill z + noise with this sd (higher = more random results).
	PERFORMANCE_NOISE = 0.9,

	-- Pumpkin possession: share of live time someone holds it, and how strongly performance
	-- concentrates it (shares ~ exp(SHARPNESS * performance)).
	HELD_SHARE = 0.75,
	SHARPNESS = 1.0,

	-- Objective/impact event rates per match for an average player (activity 1.0); a player's
	-- activity is 16x their possession share. NEEDS TELEMETRY: these drive participation and
	-- objective rewards for low-skill players.
	RATES = table.freeze({
		grabs = 3.0,
		steals = 1.4,
		forcedDrops = 1.4,
		chargedThrows = 0.8,
		recoveries = 0.7,
		impacts = 3.0,
		bursts = 0.25,
		abilityUses = 8, -- cooldowns are 6-9 s; a ~200 s Keep caps near 25
	}),
	-- Floor on activity, so a low-skill but genuine player still grabs, hits and throws.
	ACTIVITY_FLOOR = 0.35,
})
