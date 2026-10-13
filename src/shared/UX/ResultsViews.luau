--!strict
-- View models for the results pillar (PRESENTATION_ARCHITECTURE, SCREEN_STATE_CONTRACTS): Top 3,
-- full scoreboard, reward breakdown and Ranked RP lines, built from the FROZEN match result and
-- the settlement summary. Pure and presentation-only: nothing here grants or decides anything,
-- and gameplay never waits on these screens. Missing data degrades to a simpler view instead of
-- failing (no cosmetics → default pose; no rewards → "no progress" panel).

local Shared = script.Parent.Parent
local MatchResult = require(Shared.Match.MatchResult)
local MatchSettlement = require(Shared.Profile.MatchSettlement)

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
	team: number,
	left: boolean, -- abandoned before the end
}

export type RewardLine = { kind: string, amount: number }

export type RewardSequence = {
	official: boolean, -- false: show the "Customs don't award progress" panel
	lines: { RewardLine },
	ranked: MatchSettlement.RankedLine?,
	rankChanged: "promoted" | "demoted" | nil,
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
			team = entry.team,
			left = not entry.finished,
		})
	end
	return rows
end

function ResultsViews.rewards(summary: MatchSettlement.Summary): RewardSequence
	local lines: { RewardLine } = {}
	local rewards = summary.rewards
	if rewards then
		if summary.grants.xp then
			table.insert(lines, { kind = "xp", amount = rewards.xp })
		end
		if summary.grants.coins then
			table.insert(lines, { kind = "coins", amount = rewards.coins })
		end
		if summary.grants.mastery then
			table.insert(lines, { kind = "mastery", amount = rewards.masteryXp })
		end
		if summary.grants.battlePassXp then
			table.insert(lines, { kind = "passXp", amount = rewards.passXp })
		end
	end
	local ranked = summary.ranked
	local changed: "promoted" | "demoted" | nil = nil
	if ranked and ranked.oldRank ~= ranked.newRank then
		changed = if ranked.total > 0 then "promoted" else "demoted"
	end
	return {
		official = summary.grants.official,
		lines = lines,
		ranked = ranked,
		rankChanged = changed,
		withheld = table.clone(summary.grants.reasons),
	}
end

return table.freeze(ResultsViews)
