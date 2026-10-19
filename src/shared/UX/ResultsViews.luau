--!strict
-- View models for the results pillar (PRESENTATION_ARCHITECTURE, SCREEN_STATE_CONTRACTS): Top 3,
-- full scoreboard, reward breakdown and the Ranked rating line, built from the FROZEN match result and
-- the settlement summary. Pure and presentation-only: nothing here grants or decides anything,
-- and gameplay never waits on these screens. Missing data degrades to a simpler view instead of
-- failing (no cosmetics → default pose; no rewards → "no progress" panel).

local Shared = script.Parent.Parent
local MatchResult = require(Shared.Match.MatchResult)
local MatchSettlement = require(Shared.Profile.MatchSettlement)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local Progression = require(Shared.Profile.Progression)
local ChallengeService = require(Shared.Challenges.ChallengeService)
local ChallengeText = require(Shared.Challenges.ChallengeText)
local FirstOfDay = require(Shared.Meta.FirstOfDay)
local RankedMath = require(Shared.Ranked.RankedMath)

export type PodiumSlot = {
	placement: number,
	userId: number,
	monster: string,
	score: number,
	cosmetics: { [string]: string }, -- equipped victory pose, title, banner, podium effect
}

export type ScoreRow = {
	placement: number,
	userId: number,
	monster: string,
	attack: string,
	score: number,
	possession: number,
	steals: number, -- times they took the pumpkin from a carrier
	team: number,
	left: boolean, -- abandoned before the end
	-- Team modes (Capture): the entry's own counters, nil when the mode does not count them.
	captures: number?,
	returns: number?, -- pumpkins sent home (returns and interceptions)
	carrierStops: number?,
}

-- The team result a team-mode round publishes beside the board (MatchResult.teamOutcome): a win
-- names the team, a draw names nobody. Scores are keyed by team id as strings ("1", "2") so the JSON
-- round trip keeps them an object.
export type TeamOutcomeView = {
	kind: string, -- win | draw
	team: number?,
	scores: { [string]: number },
}

export type RewardLine = { kind: string, amount: number }

export type RewardSequence = {
	official: boolean, -- false: show the "Customs don't award progress" panel
	lines: { RewardLine },
	ranked: MatchSettlement.RankedLine?,
	rankChanged: RankedMath.Change?,
	withheld: { string }, -- plain reasons (abandoned, insufficient participation)
}

local ResultsViews = {}

ResultsViews.PODIUM_SLOTS = 3

function ResultsViews.topThree(
	result: MatchResult.Result,
	cosmeticsByUser: { [number]: { [string]: string } }?
): { PodiumSlot }
	local slots = {}
	for _, entry in MatchResult.topThree(result) do
		table.insert(slots, {
			placement = entry.placement,
			userId = entry.userId,
			monster = entry.monster,
			score = entry.score,
			cosmetics = (cosmeticsByUser and cosmeticsByUser[entry.userId]) or {},
		})
	end
	return slots
end

function ResultsViews.scoreboard(result: MatchResult.Result): { ScoreRow }
	local rows = {}
	for _, entry in result.entries do
		table.insert(rows, {
			placement = entry.placement,
			userId = entry.userId,
			monster = entry.monster,
			attack = entry.attack,
			score = entry.score,
			possession = math.floor(entry.possession),
			steals = entry.steals,
			team = entry.team,
			left = not entry.finished,
			captures = entry.modeStats.captures,
			returns = if entry.modeStats.returns ~= nil
				then entry.modeStats.returns + (entry.modeStats.interceptions or 0)
				else nil,
			carrierStops = entry.modeStats.carrierStops,
		})
	end
	return rows
end

-- The published team outcome of a team-mode result, or nil for a free-for-all result (Keep). The
-- server publishes it beside `board` in MatchState.Results so a draw is always shown as a draw.
function ResultsViews.teamOutcome(result: MatchResult.Result): TeamOutcomeView?
	local outcome = result.teamOutcome
	if not outcome then
		return nil
	end
	local scores: { [string]: number } = {}
	for team, score in outcome.scores do
		scores[tostring(team)] = score
	end
	return {
		kind = outcome.kind :: string,
		team = if outcome.kind == "win" then outcome.team else nil,
		scores = scores,
	}
end

function ResultsViews.rewards(summary: MatchSettlement.Summary): RewardSequence
	local lines: { RewardLine } = {}
	local rewards = summary.rewards
	if rewards then
		-- XP and Coins are everything this match banked: the match formula plus any
		-- first-of-the-day bonus (named separately in the player's `firstOfDay`).
		local bonusXp, bonusCoins = FirstOfDay.totals(summary.firstOfDay)
		if summary.grants.xp then
			table.insert(lines, { kind = "xp", amount = rewards.xp + bonusXp })
		end
		if summary.grants.coins then
			table.insert(lines, { kind = "coins", amount = rewards.coins + bonusCoins })
		end
		-- Only what was actually banked: the Mastery XP added to the monster played, and Pass XP
		-- only while a pass is running (no pass: nothing was banked, so nothing is shown).
		local mastery = summary.mastery
		if summary.grants.mastery and mastery then
			table.insert(lines, { kind = "mastery", amount = mastery.xpAfter - mastery.xpBefore })
		end
		if summary.grants.battlePassXp and summary.passXp then
			table.insert(lines, { kind = "passXp", amount = summary.passXp })
		end
	end
	local ranked = summary.ranked
	-- The ladder decides the moment (RankedMath.change), never the sign of the delta alone.
	local changed: RankedMath.Change? = nil
	if ranked then
		changed = ranked.change
	end
	return {
		official = summary.grants.official,
		lines = lines,
		ranked = ranked,
		rankChanged = changed,
		withheld = table.clone(summary.grants.reasons),
	}
end

-- One player's own post-match summary (review P0-5), built from the frozen result and THEIR
-- settlement outcome only: where they placed, their score, what was saved, a level crossing. The
-- server publishes it to that player alone (Server/PlayerData, PlayerGui); building it never
-- settles anything, so reading or re-publishing it can never pay twice.
--   saved      settled on this server: the reward lines and level change are final
--   relayed    their profile lives on another server: rewards are added there
--   pending    still being saved (a relay retrying)
--   failed     could not be saved
--   notInMatch they are not in this result (joined after Live, or a stranger)
-- The monster played's Mastery around this match's grant (saved settlements only): cumulative
-- Mastery XP and candles lit before and after, as settlement wrote them. The postmatch candles
-- animate from these; the client never adds anything up itself.
export type MasteryProgress = {
	monster: string,
	xpBefore: number,
	xpAfter: number,
	added: number,
	candlesBefore: number,
	candlesAfter: number,
}

-- Account progress after this match's XP (saved settlements that paid XP): level, XP into it and
-- the XP that level needs. Separate from Mastery.
export type AccountProgress = { level: number, xp: number, xpToNext: number, added: number }

export type PlayerResult = {
	matchId: string,
	state: "saved" | "relayed" | "pending" | "failed" | "notInMatch",
	placement: number?,
	score: number?,
	possession: number?,
	players: number,
	official: boolean?,
	-- An uncontested Casual round (Match/Eligibility): practice. `onboarding`: Yard practice that
	-- still moved the player toward graduation (Account XP only).
	practice: boolean?,
	onboarding: boolean?,
	lines: { RewardLine },
	withheld: { string },
	ranked: MatchSettlement.RankedLine?,
	rankChanged: RankedMath.Change?,
	levelFrom: number?,
	levelTo: number?,
	graduationReached: boolean?,
	mastery: MasteryProgress?,
	account: AccountProgress?,
	-- Retention (saved settlements only): the first-of-the-day bonuses this match paid, and the
	-- daily / weekly challenges it moved with their progress now.
	firstOfDay: { FirstOfDay.Bonus }?,
	challenges: { ChallengeTick }?,
}

export type ChallengeTick = {
	id: string,
	period: "daily" | "weekly",
	label: string, -- "Grab the pumpkin 6 times"
	progress: number,
	target: number,
	complete: boolean,
	claimed: boolean,
}

-- `challengesProfile`: the settled profile, passed only while challenges are on, for the ticks.
function ResultsViews.forPlayer(
	result: MatchResult.Result,
	userId: number,
	route: string,
	summary: MatchSettlement.Summary?,
	challengesProfile: ProfileSchema.Profile?
): PlayerResult
	local entry = MatchResult.entryFor(result, userId)
	local view: PlayerResult = {
		matchId = result.matchId,
		state = "notInMatch",
		placement = nil,
		score = nil,
		possession = nil,
		players = #result.entries,
		official = nil,
		lines = {},
		withheld = {},
		ranked = nil,
		rankChanged = nil,
		levelFrom = nil,
		levelTo = nil,
		graduationReached = nil,
		mastery = nil,
		account = nil,
	}
	if not entry then
		return view
	end
	view.placement = entry.placement
	view.score = entry.score
	view.possession = entry.possession
	if result.matchType == "Custom" then
		-- Customs never settle (Meta/ProgressionPolicy skips them before settlement), so there is
		-- no route to wait for: the result is final and unofficial at once (live check
		-- 2026-10-18: the slip sat on "Saving your rewards…").
		view.state = "saved"
		view.official = false
		return view
	end
	if route == "local" and summary then
		local rewards = ResultsViews.rewards(summary)
		view.state = "saved"
		view.official = rewards.official
		if summary.grants.practice then
			view.practice = true
			view.onboarding = summary.grants.onboarding
		end
		view.lines = rewards.lines
		view.withheld = rewards.withheld
		view.ranked = rewards.ranked
		view.rankChanged = rewards.rankChanged
		local levels = summary.levels
		if levels and levels.to > levels.from then
			view.levelFrom = levels.from
			view.levelTo = levels.to
			view.graduationReached = levels.reachedGraduation
		end
		local mastery = summary.mastery
		if mastery and summary.grants.mastery then
			view.mastery = {
				monster = mastery.monster,
				xpBefore = mastery.xpBefore,
				xpAfter = mastery.xpAfter,
				added = mastery.xpAfter - mastery.xpBefore,
				candlesBefore = mastery.candlesBefore,
				candlesAfter = mastery.candlesAfter,
			}
		end
		local account = summary.account
		if account and summary.rewards and summary.grants.xp then
			view.account = {
				level = account.level,
				xp = account.xp,
				xpToNext = Progression.xpToNext(account.level),
				added = summary.rewards.xp + (FirstOfDay.totals(summary.firstOfDay)),
			}
		end
		if summary.firstOfDay then
			view.firstOfDay = table.clone(summary.firstOfDay)
		end
		-- The challenges this match moved, with their progress now (only when the caller passes
		-- the settled profile: the server does while challenges are on).
		if challengesProfile and summary.grants.challenges then
			local ticks: { ChallengeTick } = {}
			for _, challenge in ChallengeService.touched(challengesProfile, userId, result) do
				table.insert(ticks, {
					id = challenge.id,
					period = challenge.period,
					label = ChallengeText.label(challenge.id),
					progress = challenge.progress,
					target = challenge.target,
					complete = challenge.complete,
					claimed = challenge.claimed,
				})
			end
			if #ticks > 0 then
				view.challenges = ticks
			end
		end
	elseif route == "relayed" then
		view.state = "relayed"
	elseif route == "failed" then
		view.state = "failed"
	else
		view.state = "pending"
	end
	return view
end

return table.freeze(ResultsViews)
