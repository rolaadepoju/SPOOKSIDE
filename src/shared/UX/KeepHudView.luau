--!strict
-- The Keep the Pumpkin HUD (docs/ui/FINAL_PASS_V1_1.md §4, KEEP-HUD-final): one strip (YOU · timer
-- · LEADER), an objective plaque that says who has the pumpkin with the Lit Fuse pips, and a
-- compact action row. Built only from what the server publishes on ReplicatedStorage.MatchState
-- (Scores, ScoreTarget, Carrier, PhaseEndsAt) and the objective's "fuse" stage. Pure, so the
-- numbers are the runtime's own: no invented target, no demo scores.
--
-- Lit Fuse: three discrete stages (LIT, HOT, POP!), shown as pips plus a word. Never a number,
-- never a meter (art bible §6); the world pumpkin carries the heat.

local SliceViews = require(script.Parent.SliceViews)

local KeepHudView = {}

export type Row = { u: number, s: number }

export type Fuse = {
	stage: number, -- 0 cold, 1 LIT, 2 HOT, 3 POP!
	word: string?, -- nil when cold
	pips: { boolean }, -- three pips, lit up to the stage
	urgent: boolean, -- stage 3: the plaque edge turns warning, one ≤ 1 Hz pulse at most
}

export type Objective = {
	kind: "loose" | "you" | "other",
	carrierName: string?,
	text: string,
	fuse: Fuse,
}

export type Hud = {
	you: { score: string, value: number, target: string?, place: number? },
	leader: { name: string, score: string, isMe: boolean, label: string }?,
	timer: string,
	objective: Objective,
	carrying: boolean,
}

KeepHudView.FUSE_WORDS = table.freeze({ "LIT", "HOT", "POP!" })
KeepHudView.FUSE_STAGES = 3

-- Whole points: the HUD never shows a decimal that flickers while points accrue.
function KeepHudView.points(value: number): string
	local whole = math.max(0, math.floor(value))
	local text = tostring(whole)
	-- 1,240 style grouping for large values.
	while true do
		local grouped, n = string.gsub(text, "^(%d+)(%d%d%d)", "%1,%2")
		text = grouped
		if n == 0 then
			break
		end
	end
	return text
end

function KeepHudView.fuse(stage: number?): Fuse
	local s = math.clamp(math.floor(stage or 0), 0, KeepHudView.FUSE_STAGES)
	local pips = {}
	for index = 1, KeepHudView.FUSE_STAGES do
		pips[index] = index <= s
	end
	return {
		stage = s,
		word = if s > 0 then KeepHudView.FUSE_WORDS[s] else nil,
		pips = pips,
		urgent = s >= KeepHudView.FUSE_STAGES,
	}
end

-- `target` is the server's ScoreTarget when the mode has one; without it the YOU plaque shows
-- the score alone (no invented "/2,000").
function KeepHudView.build(
	rows: { Row },
	myId: number,
	target: number?,
	carrier: number?,
	fuseStage: number?,
	secondsLeft: number,
	nameOf: (number) -> string
): Hud
	local mine, place = 0, nil
	for index, row in rows do
		if row.u == myId then
			mine = row.s
			place = index
		end
	end
	local leaderRow = rows[1]
	local leader = nil
	if leaderRow and leaderRow.s > 0 then
		local isMe = leaderRow.u == myId
		local second = rows[2]
		leader = {
			name = if isMe then "You" else nameOf(leaderRow.u),
			score = if isMe and second
				then "by " .. KeepHudView.points(leaderRow.s - second.s)
				else KeepHudView.points(leaderRow.s),
			isMe = isMe,
			label = if isMe then "YOU LEAD" else "LEADER",
		}
	end
	local fuse = KeepHudView.fuse(if carrier and carrier ~= 0 then fuseStage else 0)
	local objective: Objective
	if carrier == myId then
		objective = { kind = "you", carrierName = nil, text = "You have it", fuse = fuse }
	elseif carrier and carrier ~= 0 then
		local name = nameOf(carrier)
		objective = { kind = "other", carrierName = name, text = name .. " has it", fuse = fuse }
	else
		objective = { kind = "loose", carrierName = nil, text = "Grab the pumpkin!", fuse = fuse }
	end
	return {
		you = {
			score = KeepHudView.points(mine),
			value = math.floor(mine),
			target = if typeof(target) == "number" and target > 0
				then "/" .. KeepHudView.points(target)
				else nil,
			place = place,
		},
		leader = leader,
		timer = SliceViews.clock(secondsLeft),
		objective = objective,
		carrying = carrier == myId,
	}
end

-- Contextual tips (FINAL_PASS_V1_1 §1): each shows on its first 3 triggers, for 3 s, then never
-- again. The count lives for the session (persisting it would need a profile field).
KeepHudView.TIP_LIMIT = 3
KeepHudView.TIP_SECONDS = 3

local TIPS: { [string]: string } = {
	carry = "Keep it! Holding it scores.",
	hot = "Too hot? Throw it!",
	loose = "Grab the pumpkin!",
}

-- The tip for an event, or nil once it has shown TIP_LIMIT times. Counts the showing.
function KeepHudView.tip(event: string, counts: { [string]: number }): string?
	local text = TIPS[event]
	if not text then
		return nil
	end
	local shown = counts[event] or 0
	if shown >= KeepHudView.TIP_LIMIT then
		return nil
	end
	counts[event] = shown + 1
	return text
end

-- The tip event for a change in the objective (who carries, fuse stage), or nil.
function KeepHudView.tipEvent(before: Objective?, after: Objective): string?
	if after.kind == "you" and (before == nil or before.kind ~= "you") then
		return "carry"
	elseif
		after.kind == "you"
		and after.fuse.stage >= 2
		and (before == nil or before.fuse.stage < 2)
	then
		return "hot"
	elseif after.kind == "loose" and before ~= nil and before.kind ~= "loose" then
		return "loose"
	end
	return nil
end

return table.freeze(KeepHudView)
