--!strict
-- The Hub's chrome and books from query.hub (Platform/HubState): your corner, the Gate Ticket's
-- navigation and what each book shows. Five destinations, in this order: PLAY (the Gate Ticket
-- itself) · LOCKER · SHOP · MASTERY · PROFILE. The four after PLAY are paper index tabs on the
-- ticket's top edge. Rewards (dailies, weeklies, first of the day, level) is a seal beside Settings
-- with the claimable dot; Ranked and Custom are choices on PLAY's mode card (HubViews.modes).
-- Pure and read-only: every number is the server's (no demo stats), every claim is an intent the
-- server validates, and Ranked's lock is the server's eligibility verdict (the client can never
-- unlock it, and there is no Robux shortcut).

local Shared = script.Parent.Parent
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)
local MasteryView = require(script.Parent.MasteryView)
local NextGoalView = require(script.Parent.NextGoalView)
local SliceViews = require(script.Parent.SliceViews)
local StoreView = require(script.Parent.StoreView)

local HubViews = {}

export type Corner = { level: number, xpFraction: number, coins: number }

function HubViews.corner(state: { [string]: any }?): Corner?
	local profile = state and state.profile
	if typeof(profile) ~= "table" then
		return nil
	end
	local toNext = profile.xpToNext or 0
	return {
		level = profile.level or 1,
		xpFraction = if toNext > 0 then math.clamp((profile.xp or 0) / toNext, 0, 1) else 1,
		coins = profile.coins or 0,
	}
end

export type TabId = "locker" | "shop" | "mastery" | "profile"

export type Tab = {
	id: TabId,
	label: string,
	icon: string,
	locked: boolean,
	flag: string?, -- the short word on a locked tab ("Shut")
	note: string?, -- the plain reason a locked tab gives when it is pressed (never a dead click)
	dot: boolean, -- something new to claim
}

-- The Hub's five destinations (PLAY is the Gate Ticket itself, not a tab) and the four index tabs
-- on its top edge. A sixth destination would become a MORE tab, never a fifth tab squeezed in:
-- the phone's ticket (about 250 px of tab row) holds four readable tabs.
HubViews.NAV = table.freeze({ "play", "locker", "shop", "mastery", "profile" })
HubViews.MAX_TABS = 4
HubViews.TAB_ORDER = table.freeze({ "locker", "shop", "mastery", "profile" } :: { TabId })
-- The Shop tab's book id (Screens/Hub/Books calls the Curiosity Shop "store").
HubViews.TAB_BOOK = table.freeze({ shop = "store" } :: { [string]: string })

function HubViews.bookFor(tab: string): string
	return HubViews.TAB_BOOK[tab] or tab
end

-- The claimable dot on the Rewards seal: a daily or playtime reward is ready, a daily/weekly
-- challenge is finished and unclaimed, or a Battle Pass cell can be claimed
-- (NextGoalView.readyCount: the same count the "Next goal" strip leads with).
function HubViews.rewardsDot(state: { [string]: any }?): boolean
	return NextGoalView.readyCount(state) > 0
end

-- The Hub's "Next goal" line (UX/NextGoalView.fromHub), or nil when there is nothing to point at.
function HubViews.nextGoal(state: { [string]: any }?): string?
	local goal = NextGoalView.fromHub(state)
	return if goal then goal.text else nil
end

-- The book where the next goal is done, opened by a tap on the strip: a claim, a challenge or the
-- next level live in Rewards, a candle in Mastery, a pass tier in the Pass Book. Nil without a goal.
local GOAL_BOOK: { [string]: string } = {
	claim = "rewards",
	quest = "rewards",
	level = "rewards",
	candle = "mastery",
	pass = "pass",
}

function HubViews.nextGoalBook(state: { [string]: any }?): string?
	local goal = NextGoalView.fromHub(state)
	return if goal then GOAL_BOOK[goal.kind] else nil
end

-- THE YARD (the Beginner place, internal name) has the same four tabs; Shop shows whatever the
-- server's store flag allows at that level (a locked tab says why). Ranked and Custom do not exist
-- there (HubViews.modes).
HubViews.YARD_TAB_ORDER = table.freeze({ "locker", "shop", "mastery", "profile" } :: { TabId })

function HubViews.tabOrder(yard: boolean?): { TabId }
	return if yard then HubViews.YARD_TAB_ORDER else HubViews.TAB_ORDER
end

-- The Curiosity Shop tab: open when the server's store flag is on, locked with a short reason
-- while it is off. Before the first Hub view arrives it is not locked (the answer is on its way).
local function shopTab(state: { [string]: any }?): Tab
	local shut = state ~= nil and not StoreView.build(state).open
	return {
		id = "shop",
		label = "Shop",
		icon = "coin",
		locked = shut,
		flag = if shut then "Shut" else nil,
		note = if shut then StoreView.CLOSED_NOTE else nil,
		dot = false,
	}
end

-- `yard`: the Yard variant has the same tabs (its modes differ, not its tabs).
function HubViews.tabs(state: { [string]: any }?, _yard: boolean?): { Tab }
	local all: { Tab } = {
		{
			id = "locker",
			label = "Locker",
			icon = "locker",
			locked = false,
			flag = nil,
			note = nil,
			dot = false,
		},
		shopTab(state),
		{
			id = "mastery",
			label = "Mastery",
			icon = "candle",
			locked = false,
			flag = nil,
			note = nil,
			dot = false,
		},
		{
			id = "profile",
			label = "Profile",
			icon = "profile",
			locked = false,
			flag = nil,
			note = nil,
			dot = false,
		},
	}
	return all
end

export type ModeId = "casual" | "ranked" | "custom"

export type Mode = {
	id: ModeId,
	label: string,
	locked: boolean, -- Ranked before the server opens it; still pressable (it shows why)
	reason: string?, -- the line under a locked mode
}

-- PLAY's mode card: CASUAL (this Hub's round) always; RANKED (shows its lock and why while the
-- server has not opened it) and CUSTOM (only while Custom Matches are on) outside the Yard.
function HubViews.modes(state: { [string]: any }?, yard: boolean?): { Mode }
	local modes: { Mode } = { { id = "casual", label = "Casual", locked = false, reason = nil } }
	if yard then
		return modes
	end
	local ranked = HubViews.ranked(state)
	table.insert(modes, {
		id = "ranked",
		label = "Ranked",
		locked = ranked.locked,
		reason = if ranked.locked
			then (if ranked.flag then "Opens at " .. ranked.flag else ranked.note)
			else nil,
	})
	local customs = state and state.customs
	if typeof(customs) == "table" and customs.enabled == true then
		table.insert(modes, { id = "custom", label = "Custom", locked = false, reason = nil })
	end
	return modes
end

export type RankedLine = { text: string, done: boolean }

export type Ranked = {
	locked: boolean,
	flag: string?,
	lines: { RankedLine },
	note: string,
}

local REQUIREMENTS: { { id: string, text: string } } = {
	{ id = "level", text = "Reach Level 10" },
	{ id = "tutorial", text = "Finish the First Knock" },
	{ id = "casualMatches", text = "Play 10 Spookside matches" },
}

-- Ranked from the server's eligibility (`ranked.eligible`, `ranked.failed`). Without data it is
-- locked: nothing here can open it.
function HubViews.ranked(state: { [string]: any }?): Ranked
	local ranked = state and state.ranked
	if typeof(ranked) ~= "table" then
		return { locked = true, flag = "Lv 10", lines = {}, note = "Loading…" }
	end
	local failed: { [string]: boolean } = {}
	for _, id in ranked.failed or {} do
		failed[id] = true
	end
	-- The server sends RankedEligibility progress ({current, target}); a bare number is the current
	-- value. Either way the line shows where the player is.
	-- The target comes from live config (RankedEligibility); 10 is the default when it is absent.
	local function current(value: any): number?
		if typeof(value) == "number" then
			return value
		elseif typeof(value) == "table" and typeof(value.current) == "number" then
			return value.current
		end
		return nil
	end
	local function target(value: any): number
		return if typeof(value) == "table" and typeof(value.target) == "number"
			then value.target
			else 10
	end
	local level, levelTarget = current(ranked.level), target(ranked.level)
	local matches, matchesTarget = current(ranked.casualMatches), target(ranked.casualMatches)
	local lines = {}
	local allTicked = true
	for _, requirement in REQUIREMENTS do
		local text = requirement.text
		if requirement.id == "level" then
			text = if level
				then string.format("Reach Level %d · you're Level %d", levelTarget, level)
				else string.format("Reach Level %d", levelTarget)
		elseif requirement.id == "casualMatches" then
			text = if matches
				then string.format(
					"Play %d Spookside matches · %d/%d",
					matchesTarget,
					math.min(matches, matchesTarget),
					matchesTarget
				)
				else string.format("Play %d Spookside matches", matchesTarget)
		end
		local done = not failed[requirement.id]
		allTicked = allTicked and done
		table.insert(lines, { text = text, done = done })
	end
	local eligible = ranked.eligible == true
	return {
		locked = not eligible,
		flag = if failed.level then string.format("Lv %d", levelTarget) else nil,
		lines = lines,
		-- Every line ticked but still locked: Ranked itself is switched off (or the profile is
		-- read-only), so the note must not ask for more ticks.
		note = if eligible
			then SliceViews.rankedChecklist(ranked)[1]
			elseif allTicked then "Ranked isn't open in this test yet."
			else "Ranked opens when every line is ticked.",
	}
end

export type RewardTile = {
	id: string,
	title: string,
	amount: string, -- "+50 Coins"
	state: "claim" | "claimed" | "later",
	intent: string?,
	payload: { [string]: any }?,
	note: string?,
}

local function amountText(rewards: { [string]: any }?): string
	if typeof(rewards) ~= "table" then
		return ""
	end
	local parts = {}
	if typeof(rewards.coins) == "number" and rewards.coins > 0 then
		table.insert(parts, string.format("+%d Coins", rewards.coins))
	end
	if typeof(rewards.xp) == "number" and rewards.xp > 0 then
		table.insert(parts, string.format("+%d XP", rewards.xp))
	end
	return table.concat(parts, " · ")
end

-- The Rewards book: the daily reward and today's playtime milestones, each a taped paper tile.
-- Only systems that are on appear; `note` says so plainly when none is.
function HubViews.rewards(state: { [string]: any }?): { tiles: { RewardTile }, note: string? }
	local rewards = state and state.rewards
	local actions = state and state.actions or {}
	local tiles: { RewardTile } = {}
	local daily = rewards and rewards.daily
	if typeof(daily) == "table" and daily.enabled then
		table.insert(tiles, {
			id = "daily",
			title = "Daily reward",
			amount = amountText(daily.nextReward),
			state = if daily.claimable then "claim" else "later",
			intent = if daily.claimable then "reward.daily" else nil,
			payload = {},
			note = if daily.claimable then nil else "Back tomorrow",
		})
	end
	local playtime = rewards and rewards.playtime
	local playtimeOn = typeof(actions["reward.playtime"]) == "table"
		and actions["reward.playtime"].code ~= "FEATURE_DISABLED"
	if typeof(playtime) == "table" and playtimeOn then
		for _, milestone in playtime.milestones or {} do
			local minutes = math.floor((milestone.seconds or 0) / 60)
			local tileState: "claim" | "claimed" | "later" = if milestone.claimed
				then "claimed"
				elseif milestone.reached then "claim"
				else "later"
			table.insert(tiles, {
				id = "playtime:" .. tostring(milestone.id),
				title = string.format("Play %d min today", minutes),
				amount = amountText(milestone.rewards),
				state = tileState,
				intent = if tileState == "claim" then "reward.playtime" else nil,
				payload = { milestoneId = milestone.id },
				note = if tileState == "later"
					then SliceViews.clock(
						math.max(0, (milestone.seconds or 0) - (playtime.secondsToday or 0))
					) .. " to go"
					else nil,
			})
		end
	end
	return {
		tiles = tiles,
		note = if #tiles == 0 then "Rewards aren't on in this test yet." else nil,
	}
end

export type Stat = { label: string, value: string }

-- Time with the pumpkin, in the unit a player reads: "45 s", "25 min", then "3.4 h" (the server
-- keeps hours; most players hold it for minutes, and "0.03 h" read as nothing).
function HubViews.heldTime(hours: number): string
	local seconds = math.floor(math.max(hours, 0) * 3600 + 0.5)
	if seconds < 60 then
		return string.format("%d s", seconds)
	elseif seconds < 3600 then
		return string.format("%d min", seconds // 60)
	end
	return string.format("%.1f h", seconds / 3600)
end

-- The Profile book: level, XP, Coins, the career numbers the server keeps, Mastery. Real data
-- only; a stat the server does not track is not shown.
function HubViews.profile(state: { [string]: any }?): { stats: { Stat }, mastery: { Stat } }
	local profile = state and state.profile
	local card = profile and profile.card
	local stats: { Stat } = {}
	if typeof(profile) == "table" then
		table.insert(stats, { label = "Level", value = tostring(profile.level or 1) })
		table.insert(stats, {
			label = "XP",
			value = string.format("%d / %d", profile.xp or 0, profile.xpToNext or 0),
		})
		table.insert(stats, { label = "Coins", value = tostring(profile.coins or 0) })
	end
	local career = typeof(card) == "table" and card.career or nil
	if typeof(career) == "table" then
		table.insert(stats, { label = "Matches", value = tostring(career.matches or 0) })
		table.insert(stats, { label = "Wins", value = tostring(career.wins or 0) })
		table.insert(stats, { label = "Top 3", value = tostring(career.top3 or 0) })
		table.insert(stats, {
			label = "Pumpkin held",
			value = HubViews.heldTime(career.possessionHours or 0),
		})
	end
	-- Mastery as candles (ten per monster), never a level number; then the total across monsters.
	local mastery: { Stat } = {}
	for _, entry in (state and state.mastery) or {} do
		local def = if typeof(entry) == "table" then MonsterCatalog.get(entry.monster) else nil
		if def then
			local track = MasteryView.fromHub(state, def.id)
			table.insert(mastery, {
				label = def.displayName,
				value = if track.mastered
					then "Mastered · 10 / 10"
					else string.format("%d / %d candles", track.lit, track.total),
			})
		end
	end
	if #mastery > 0 then
		local summary = MasteryView.summary(state)
		table.insert(mastery, {
			label = "Candles lit",
			value = string.format("%d / %d", summary.lit, summary.total),
		})
	end
	return { stats = stats, mastery = mastery }
end

return table.freeze(HubViews)
