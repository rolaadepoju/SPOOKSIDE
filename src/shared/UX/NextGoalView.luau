--!strict
-- The "Next goal" line: ONE short sentence telling the player the most useful next thing, shown as
-- a strip on the Hub (Screens/HubScreen) and as the "NEXT:" note under the postmatch progress band
-- (Screens/Match/ProgressBand). Pure and read-only: it only reads numbers the server already sent
-- (query.hub on the Hub, the player's own saved result after a match) and never grants, claims or
-- changes anything. It also owns the claimable count behind the Rewards seal's dot, so the dot and
-- the line can never disagree about whether something waits.
--
-- Priority (lowest rank wins; ties go to the goal that is closest to done):
--   1  claim    something is ready to claim (daily, playtime, a finished challenge, a Pass tier)
--   2  quest    an open daily/weekly challenge that is at least half done
--   3  candle   the next Mastery candle, at least half the way there
--   4  level    the next account level, at least half the way there
--   5  pass     the next Battle Pass tier, at least half the way there
--   6  quest    any open challenge
--   7  candle   the next Mastery candle (any distance)
--   8  pass     the next Battle Pass tier (any distance)
--   9  level    the next account level (any distance)
-- Never shown here: the First Night window or any season/pass countdown. Those stay behind the
-- server's gates; this line prints distances ("120 XP"), never clocks.

local Shared = script.Parent.Parent
local ChallengeText = require(Shared.Challenges.ChallengeText)
local MasteryView = require(script.Parent.MasteryView)
local PassBookView = require(script.Parent.PassBookView)

local NextGoalView = {}

export type Kind = "claim" | "quest" | "candle" | "pass" | "level"

export type Goal = {
	kind: Kind,
	text: string, -- the whole line, no "NEXT" label (the screen adds it)
}

export type QuestFact = {
	period: string, -- "daily" | "weekly"
	label: string, -- "Win 3 Keeps"
	progress: number,
	target: number,
}

export type Facts = {
	ready: number?, -- claimable rewards waiting
	quests: { QuestFact }?, -- challenges still open
	candle: { name: string, toNext: number, progress: number }?, -- "Werewolf", Mastery XP left, 0..1
	level: { level: number, xpLeft: number, fraction: number }?, -- the level being worked toward
	pass: { tier: number, xpLeft: number, fraction: number }?, -- the tier reached and XP to the next
}

local function number(value: any): number
	return if typeof(value) == "number" and value == value then value else 0
end

local function count(value: any): number
	return math.max(0, math.floor(number(value)))
end

-- READY ---------------------------------------------------------------------------------------

local function challengesOn(state: { [string]: any }): boolean
	local retention = state.retention
	local info = if typeof(retention) == "table" then retention.challenges else nil
	return not (typeof(info) == "table" and info.enabled == false)
end

-- How many rewards wait to be claimed in query.hub: the daily reward, a playtime milestone, each
-- finished and unclaimed challenge, each Battle Pass cell that can be claimed. (Mastery pays no
-- claim: candles are pride, not a pickup.)
function NextGoalView.readyCount(state: { [string]: any }?): number
	if typeof(state) ~= "table" then
		return 0
	end
	local ready = 0
	local actions = if typeof(state.actions) == "table" then state.actions else {}
	for _, id in { "reward.daily", "reward.playtime" } do
		local action = actions[id]
		if typeof(action) == "table" and action.enabled then
			ready += 1
		end
	end
	local quests = state.quests
	for _, quest in (if typeof(quests) == "table" then quests else {}) do
		if typeof(quest) == "table" and quest.complete == true and quest.claimed ~= true then
			ready += 1
		end
	end
	local view = PassBookView.build(state, nil)
	if view.available then
		ready += #view.claims
	end
	return ready
end

-- THE PICK ------------------------------------------------------------------------------------

type Candidate = { rank: number, closeness: number, goal: Goal }

local function questText(quest: QuestFact, target: number): string
	local when = if quest.period == "weekly" then "This week's challenge" else "Today's challenge"
	return string.format(
		"%s: %s (%d/%d)",
		when,
		quest.label,
		math.clamp(math.floor(quest.progress), 0, target),
		target
	)
end

-- The most useful next goal from `facts`, or nil when there is nothing to point at.
function NextGoalView.pick(facts: Facts): Goal?
	local candidates: { Candidate } = {}
	local function add(rank: number, closeness: number, kind: Kind, text: string)
		table.insert(candidates, {
			rank = rank,
			closeness = closeness,
			goal = { kind = kind, text = text },
		})
	end

	local ready = count(facts.ready)
	if ready > 0 then
		add(
			1,
			1,
			"claim",
			if ready == 1
				then "A reward is ready to claim"
				else ready .. " rewards are ready to claim"
		)
	end
	for _, quest in (facts.quests or {} :: { QuestFact }) do
		local target = math.max(1, count(quest.target))
		local fraction = math.clamp(number(quest.progress) / target, 0, 1)
		if fraction < 1 then
			add(if fraction >= 0.5 then 2 else 6, fraction, "quest", questText(quest, target))
		end
	end
	local candle = facts.candle
	if candle and candle.toNext > 0 then
		add(
			if candle.progress >= 0.5 then 3 else 7,
			candle.progress,
			"candle",
			string.format(
				"Next %s candle: %s Mastery XP",
				candle.name,
				MasteryView.number(math.ceil(candle.toNext))
			)
		)
	end
	local level = facts.level
	if level and level.xpLeft > 0 then
		add(
			if level.fraction >= 0.5 then 4 else 9,
			level.fraction,
			"level",
			string.format(
				"%s XP to Level %d",
				MasteryView.number(math.ceil(level.xpLeft)),
				level.level + 1
			)
		)
	end
	local pass = facts.pass
	if pass and pass.xpLeft > 0 then
		add(
			if pass.fraction >= 0.5 then 5 else 8,
			pass.fraction,
			"pass",
			string.format(
				"Pass tier %d in %s XP",
				pass.tier + 1,
				MasteryView.number(math.ceil(pass.xpLeft))
			)
		)
	end

	table.sort(candidates, function(a, b)
		if a.rank ~= b.rank then
			return a.rank < b.rank
		end
		return a.closeness > b.closeness
	end)
	local best = candidates[1]
	return if best then best.goal else nil
end

-- FACTS ---------------------------------------------------------------------------------------

local function levelFact(account: any): { level: number, xpLeft: number, fraction: number }?
	if typeof(account) ~= "table" or number(account.xpToNext) <= 0 then
		return nil
	end
	local toNext = number(account.xpToNext)
	return {
		level = math.max(1, number(account.level)),
		xpLeft = math.max(0, toNext - number(account.xp)),
		fraction = math.clamp(number(account.xp) / toNext, 0, 1),
	}
end

-- The Hub's goal from query.hub (HubState). Challenges are listed only while the server has them on.
function NextGoalView.fromHub(state: { [string]: any }?): Goal?
	if typeof(state) ~= "table" then
		return nil
	end
	local facts: Facts = { ready = NextGoalView.readyCount(state) }

	if challengesOn(state) and typeof(state.quests) == "table" then
		local quests: { QuestFact } = {}
		for _, quest in state.quests do
			if
				typeof(quest) == "table"
				and quest.complete ~= true
				and quest.claimed ~= true
				and number(quest.target) > 0
			then
				table.insert(quests, {
					period = if quest.period == "weekly" then "weekly" else "daily",
					label = ChallengeText.label(tostring(quest.id)),
					progress = number(quest.progress),
					target = number(quest.target),
				})
			end
		end
		facts.quests = quests
	end

	facts.level = levelFact(
		if typeof(state.retention) == "table" and state.retention.level
			then state.retention
			else state.profile
	)

	-- The candle nearest to lighting, across the monsters played (a monster never played has none).
	local best: MasteryView.Track? = nil
	for _, entry in if typeof(state.mastery) == "table" then state.mastery else {} do
		if typeof(entry) == "table" and typeof(entry.monster) == "string" then
			local track = MasteryView.fromHub(state, entry.monster)
			if
				track.toNext
				and track.xp > 0
				and (best == nil or track.progress > (best :: MasteryView.Track).progress)
			then
				best = track
			end
		end
	end
	if best then
		facts.candle = { name = best.name, toNext = best.toNext or 0, progress = best.progress }
	end

	-- The Battle Pass tier, only while the server has a pass (PassBookView.available).
	local view = PassBookView.build(state, nil)
	local bp = state.battlePass
	if view.available and not view.complete and typeof(bp) == "table" then
		local nextXp = number(bp.nextTierXp)
		if nextXp > number(bp.xp) then
			facts.pass =
				{ tier = view.tier, xpLeft = nextXp - number(bp.xp), fraction = view.fraction }
		end
	end
	return NextGoalView.pick(facts)
end

-- The postmatch "NEXT:" note from THIS match's saved result (`matchId` must match), through the
-- same pick. Reads the settled account, the challenge ticks and the Mastery candle the match left.
-- (No Pass: the result does not carry it.) Nil when nothing was saved for this match.
function NextGoalView.fromResult(result: any, matchId: string?): Goal?
	if typeof(result) ~= "table" or matchId == nil or result.matchId ~= matchId then
		return nil
	end
	if result.state ~= "saved" then
		return nil
	end
	local facts: Facts = {}
	local ready = 0
	local quests: { QuestFact } = {}
	for _, tick in if typeof(result.challenges) == "table" then result.challenges else {} do
		if typeof(tick) ~= "table" or number(tick.target) <= 0 then
			continue
		end
		if tick.complete == true then
			if tick.claimed ~= true then
				ready += 1
			end
		else
			table.insert(quests, {
				period = if tick.period == "weekly" then "weekly" else "daily",
				label = if typeof(tick.label) == "string" then tick.label else "Challenge",
				progress = number(tick.progress),
				target = number(tick.target),
			})
		end
	end
	facts.ready = ready
	facts.quests = quests
	facts.level = levelFact(result.account)
	local moment = MasteryView.postmatch(result, matchId)
	if moment and moment.after.toNext then
		facts.candle = {
			name = moment.name,
			toNext = moment.after.toNext,
			progress = moment.after.progress,
		}
	end
	return NextGoalView.pick(facts)
end

return table.freeze(NextGoalView)
