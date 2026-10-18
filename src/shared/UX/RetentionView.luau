--!strict
-- The retention surface (docs/architecture/ECONOMY.md §9.7): the Rewards book's compact list
-- (Screens/Hub/RetentionPanel) and the postmatch retention lines. Pure and built only from the
-- server's query.hub (`retention`, `quests`, `rewards`, `actions`) or the player's own settled
-- result: every number is the server's, every CLAIM is an intent the server re-checks.
--
--   account   Level, XP into it, the next level milestone
--   today     first Keep / first top finish of the day, the daily login reward, playtime
--   daily     the three daily challenges (UTC day), progress and CLAIM
--   weekly    the three weekly challenges (UTC Monday), progress and CLAIM

local Shared = script.Parent.Parent
local ChallengeText = require(Shared.Challenges.ChallengeText)
local SliceViews = require(script.Parent.SliceViews)

local RetentionView = {}

-- The progression art (art/launch/progression, cloud renders): NOT uploaded to Roblox. Every
-- imageId stays 0 and the panel draws the fallback Ink icon. The ONE place to wire them: once the
-- lead uploads a file, register it in assets/ui/ui_art.json + Ink/Art (the UI art registry) and
-- point `art` here at that Ink/Art name.
export type ArtEntry = { file: string, imageId: number, art: string?, fallback: string }
RetentionView.ART = table.freeze({
	account_xp = table.freeze({
		file = "art/launch/progression/256/account_xp_256.png",
		imageId = 0,
		fallback = "xp",
	}),
	level_up = table.freeze({
		file = "art/launch/progression/256/level_up_256.png",
		imageId = 0,
		fallback = "candle",
	}),
	daily_challenge = table.freeze({
		file = "art/launch/progression/256/daily_challenge_256.png",
		imageId = 0,
		fallback = "bell",
	}),
	weekly_challenge = table.freeze({
		file = "art/launch/progression/256/weekly_challenge_256.png",
		imageId = 0,
		fallback = "flame",
	}),
	first_keep = table.freeze({
		file = "art/launch/progression/256/first_keep_256.png",
		imageId = 0,
		fallback = "pumpkin",
	}),
	first_win = table.freeze({
		file = "art/launch/progression/256/first_win_256.png",
		imageId = 0,
		fallback = "ranked",
	}),
} :: { [string]: ArtEntry })

export type RowState = "claim" | "claimed" | "done" | "progress" | "later"

export type Row = {
	id: string,
	art: string, -- a RetentionView.ART key
	title: string,
	detail: string?, -- "+40 Coins · +60 XP"
	progressText: string?, -- "4/6"
	fraction: number?, -- 0..1, for the progress tube
	state: RowState,
	intent: string?,
	payload: { [string]: any }?,
	note: string?, -- "12:30 to go", "Done today"
}

export type Section = { id: string, title: string, note: string?, rows: { Row } }

export type Account = {
	level: number,
	levelText: string, -- "Level 7"
	xpText: string, -- "320 / 900 XP"
	fraction: number,
	next: string?, -- "Level 10: +100 Coins · Lamplighter title"
}

export type View = { account: Account?, sections: { Section }, empty: string? }

local function number(value: any): number
	return if typeof(value) == "number" then value else 0
end

-- "+40 Coins · +60 XP" (only the parts that pay).
function RetentionView.rewardText(rewards: any): string?
	if typeof(rewards) ~= "table" then
		return nil
	end
	local parts = {}
	if number(rewards.coins) > 0 then
		table.insert(parts, string.format("+%d Coins", rewards.coins))
	end
	if number(rewards.xp) > 0 then
		table.insert(parts, string.format("+%d XP", rewards.xp))
	end
	return if #parts > 0 then table.concat(parts, " · ") else nil
end

-- A reset countdown in the largest two units: "3 d 4 h", "5 h 12 min", "12 min".
function RetentionView.untilText(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	local days, hours, minutes = s // 86400, (s % 86400) // 3600, (s % 3600) // 60
	if days > 0 then
		return string.format("%d d %d h", days, hours)
	elseif hours > 0 then
		return string.format("%d h %d min", hours, minutes)
	end
	return string.format("%d min", math.max(1, minutes))
end

local function account(retention: any): Account?
	if typeof(retention) ~= "table" or typeof(retention.level) ~= "number" then
		return nil
	end
	local toNext = number(retention.xpToNext)
	local xp = number(retention.xp)
	local nextLine: string? = nil
	local milestone = retention.nextMilestone
	if typeof(milestone) == "table" and typeof(milestone.level) == "number" then
		local parts = {}
		if number(milestone.coins) > 0 then
			table.insert(parts, string.format("+%d Coins", milestone.coins))
		end
		if typeof(milestone.title) == "string" then
			table.insert(parts, string.format("%s title", milestone.title))
		end
		nextLine = string.format("Level %d: %s", milestone.level, table.concat(parts, " · "))
	end
	return {
		level = retention.level,
		levelText = string.format("Level %d", retention.level),
		xpText = string.format("%d / %d XP", math.floor(xp), toNext),
		fraction = if toNext > 0 then math.clamp(xp / toNext, 0, 1) else 1,
		next = nextLine,
	}
end

local function todaySection(state: { [string]: any }, now: number): Section?
	local rows: { Row } = {}
	local retention = state.retention
	local first = typeof(retention) == "table" and retention.firstOfDay or nil
	if typeof(first) == "table" and first.enabled == true then
		for _, kind in { "keep", "top" } do
			local part = first[kind]
			if typeof(part) == "table" then
				table.insert(rows, {
					id = "first:" .. kind,
					art = if kind == "keep" then "first_keep" else "first_win",
					title = if kind == "keep"
						then "First Keep of the day"
						else "First top-3 finish of the day",
					detail = RetentionView.rewardText(part),
					state = if part.earned == true then "done" else "later",
					note = if part.earned == true then "Done today" else nil,
				})
			end
		end
	end
	local rewards = state.rewards
	local actions = state.actions or {}
	local daily = typeof(rewards) == "table" and rewards.daily or nil
	if typeof(daily) == "table" and daily.enabled == true then
		table.insert(rows, {
			id = "daily",
			art = "level_up",
			title = "Daily reward",
			detail = RetentionView.rewardText(daily.nextReward),
			state = if daily.claimable == true then "claim" else "done",
			intent = if daily.claimable == true then "reward.daily" else nil,
			payload = {},
			note = if daily.claimable == true then nil else "Back tomorrow",
		})
	end
	local playtime = typeof(rewards) == "table" and rewards.playtime or nil
	local playtimeAction = actions["reward.playtime"]
	local playtimeOn = typeof(playtimeAction) == "table"
		and playtimeAction.code ~= "FEATURE_DISABLED"
	if typeof(playtime) == "table" and playtimeOn then
		-- Claimable milestones, then only the next one to reach (never the whole ladder).
		local shownNext = false
		for _, milestone in playtime.milestones or {} do
			local minutes = math.floor(number(milestone.seconds) / 60)
			local title = string.format("Play %d min today", minutes)
			if milestone.claimed == true then
				continue
			elseif milestone.reached == true then
				table.insert(rows, {
					id = "playtime:" .. tostring(milestone.id),
					art = "account_xp",
					title = title,
					detail = RetentionView.rewardText(milestone.rewards),
					state = "claim",
					intent = "reward.playtime",
					payload = { milestoneId = milestone.id },
				})
			elseif not shownNext then
				shownNext = true
				local left = math.max(0, number(milestone.seconds) - number(playtime.secondsToday))
				table.insert(rows, {
					id = "playtime:" .. tostring(milestone.id),
					art = "account_xp",
					title = title,
					detail = RetentionView.rewardText(milestone.rewards),
					fraction = if number(milestone.seconds) > 0
						then math.clamp(number(playtime.secondsToday) / milestone.seconds, 0, 1)
						else 0,
					state = "progress",
					note = SliceViews.clock(left) .. " to go",
				})
			end
		end
	end
	if #rows == 0 then
		return nil
	end
	local resetsAt = if typeof(first) == "table" then number(first.resetsAt) else 0
	return {
		id = "today",
		title = "Today",
		note = if resetsAt > 0
			then "New day in " .. RetentionView.untilText(resetsAt - now)
			else nil,
		rows = rows,
	}
end

local function challengeSection(state: { [string]: any }, period: string, now: number): Section?
	local retention = state.retention
	local info = typeof(retention) == "table" and retention.challenges or nil
	if typeof(info) ~= "table" or info.enabled ~= true then
		return nil
	end
	local rows: { Row } = {}
	for _, quest in (if typeof(state.quests) == "table" then state.quests else {}) do
		if typeof(quest) ~= "table" or quest.period ~= period or typeof(quest.id) ~= "string" then
			continue
		end
		local target = math.max(1, number(quest.target))
		local progress = math.clamp(number(quest.progress), 0, target)
		local rowState: RowState = if quest.claimed == true
			then "claimed"
			elseif quest.complete == true then "claim"
			else "progress"
		table.insert(rows, {
			id = quest.id,
			art = if period == "daily" then "daily_challenge" else "weekly_challenge",
			title = ChallengeText.label(quest.id),
			detail = RetentionView.rewardText(quest.rewards),
			progressText = ChallengeText.progress(progress, target),
			fraction = progress / target,
			state = rowState,
			intent = if rowState == "claim" then "reward.challenge" else nil,
			payload = { challengeId = quest.id },
		})
	end
	if #rows == 0 then
		return nil
	end
	local resetsAt = number(if period == "daily" then info.dailyResetsAt else info.weeklyResetsAt)
	return {
		id = period,
		title = if period == "daily" then "Daily challenges" else "Weekly challenges",
		note = if resetsAt > 0 then "New in " .. RetentionView.untilText(resetsAt - now) else nil,
		rows = rows,
	}
end

-- The Rewards book's retention list. `state` is query.hub (nil while it loads).
function RetentionView.build(state: { [string]: any }?): View
	if typeof(state) ~= "table" then
		return { account = nil, sections = {}, empty = "Loading your rewards…" }
	end
	local now = number(state.serverTime)
	local sections: { Section } = {}
	local function add(section: Section?)
		if section then
			table.insert(sections, section)
		end
	end
	add(todaySection(state, now))
	add(challengeSection(state, "daily", now))
	add(challengeSection(state, "weekly", now))
	local view: View = { account = account(state.retention), sections = sections, empty = nil }
	if view.account == nil and #sections == 0 then
		view.empty = "Rewards aren't on in this test yet."
	end
	return view
end

-- True when the server sent the retention block (newer servers): the book shows this list.
function RetentionView.available(state: { [string]: any }?): boolean
	return typeof(state) == "table" and typeof(state.retention) == "table"
end

local BONUS_NAMES: { [string]: string } = {
	keep = "First Keep today",
	top = "First top finish today",
}

RetentionView.POSTMATCH_TICKS = 2 -- challenge lines under the haul (the notes band is short)

-- The postmatch retention lines from the player's own settled result: the first-of-the-day
-- bonuses it paid, then up to POSTMATCH_TICKS challenges it moved (finished ones first).
function RetentionView.postmatchLines(result: any): { string }
	local lines = {}
	if typeof(result) ~= "table" or result.state ~= "saved" then
		return lines
	end
	for _, bonus in (if typeof(result.firstOfDay) == "table" then result.firstOfDay else {}) do
		local name = typeof(bonus) == "table" and BONUS_NAMES[bonus.kind] or nil
		local text = name and RetentionView.rewardText(bonus)
		if name and text then
			table.insert(lines, string.format("%s: %s", name, text))
		end
	end
	local ticks = {}
	for _, tick in (if typeof(result.challenges) == "table" then result.challenges else {}) do
		if typeof(tick) == "table" and typeof(tick.label) == "string" then
			table.insert(ticks, tick)
		end
	end
	table.sort(ticks, function(a, b)
		if (a.complete == true) ~= (b.complete == true) then
			return a.complete == true
		end
		return tostring(a.id) < tostring(b.id)
	end)
	for index = 1, math.min(RetentionView.POSTMATCH_TICKS, #ticks) do
		local tick = ticks[index]
		local period = if tick.period == "weekly" then "Weekly" else "Daily"
		if tick.complete == true and tick.claimed ~= true then
			table.insert(
				lines,
				string.format("%s done: %s. Claim it in Rewards.", period, tick.label)
			)
		else
			table.insert(
				lines,
				string.format(
					"%s: %s %s",
					period,
					tick.label,
					ChallengeText.progress(number(tick.progress), math.max(1, number(tick.target)))
				)
			)
		end
	end
	return lines
end

return table.freeze(RetentionView)
