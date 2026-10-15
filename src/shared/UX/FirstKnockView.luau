--!strict
-- The First Knock's words (docs/tutorial/THE_FIRST_KNOCK.md): the one objective line the player
-- sees for each beat, the gameplay action whose real glyph sits next to it, and the fixed titles.
-- Pure: built from the server's published stage and cues plus facts the client already has (its
-- position against Tutorial/FirstKnockLayout, the pumpkin's holder and fuse). Presentation only;
-- the server decides every stage. Short inked lines, no numbers on the fuse, no backend words.

local FirstKnockView = {}

FirstKnockView.TITLE = "THE FIRST KNOCK"
FirstKnockView.SIGN = "NEW MONSTER? KNOCK."
FirstKnockView.REWARD_TITLE = "WELCOME TO SPOOKSIDE"
FirstKnockView.REWARD_KICKER = "THE TOWN REMEMBERS YOU"
FirstKnockView.GATE_LINE = "THE TOWN LETS YOU IN"
FirstKnockView.GATE_FAILED = "THE GATE COULDN'T OPEN. TRY AGAIN."
FirstKnockView.TRY_AGAIN = "Try again"
FirstKnockView.SAVING = "SEALING YOUR NAME IN THE BOOK…"
FirstKnockView.LEAVING = "THROUGH THE GATE…"

-- The starter confirmation after CHOOSE at a door (a permanent choice: the starter is the only
-- launch monster owned after the tutorial; Meta/MonsterRoster). Only YES sends the pick.
FirstKnockView.CONFIRM_LINE = "You'll unlock the others as you grow."
FirstKnockView.CONFIRM_YES = "Yes — this one"
FirstKnockView.CONFIRM_NO = "Look again"

function FirstKnockView.confirmTitle(displayName: string): string
	return "START WITH " .. string.upper(displayName) .. "?"
end

-- The welcome sheet's closing line (paid: a first-time completion; else a replay).
function FirstKnockView.rewardNote(paid: boolean): string
	return if paid
		then "Your other monsters unlock as you level up. Change any time in the Locker."
		else "Welcome back. Your monsters wait for you in town."
end

export type Facts = {
	stage: string,
	carrying: boolean, -- this player holds the pumpkin
	fuse: number, -- the carried pumpkin's Lit Fuse stage, 0..3 (never shown as a number)
	nearDoor: boolean,
	knocked: boolean, -- the door is answering
	gate: string?, -- DashGate phase
	display: string?, -- the Monster Hall display this player stands at (MonsterCatalog id)
	displayName: string?, -- its monster's name
	attackName: string?, -- this player's equipped attack name
	cue: string?, -- the server's latest cue for this stage
	running: boolean, -- the final test's clock is running
	transfer: string?, -- "none" | "sending" | "failed"
	completion: string?, -- "none" | "saving" | "committed"
}

export type Prompt = {
	line: string,
	action: string?, -- InputBindings id whose glyph goes beside the line
	aside: string?, -- a smaller second line
}

local function prompt(line: string, action: string?, aside: string?): Prompt
	return { line = line, action = action, aside = aside }
end

local function upper(text: string?): string
	return string.upper(text or "")
end

function FirstKnockView.prompt(facts: Facts): Prompt?
	local stage = facts.stage
	local cue = facts.cue
	if stage == "ARRIVAL" then
		return prompt("FOLLOW THE LANTERNS")
	elseif stage == "KNOCK" then
		if facts.knocked then
			return prompt("SOMETHING STIRS…")
		elseif facts.nearDoor then
			return prompt("KNOCK", "GrabThrow")
		end
		return prompt("KNOCK ON THE DOOR")
	elseif stage == "DASH" then
		if facts.knocked then
			return prompt("SOMETHING STIRS…") -- the door is still answering the knock
		elseif facts.gate == "shut" or cue == "shut" then
			return prompt("TOO SLOW. BACK UP, THEN DASH", "Dash")
		elseif facts.gate == "held" then
			return prompt("THE GATE GAVE UP. GO ON THROUGH")
		end
		return prompt("DASH THROUGH BEFORE IT SHUTS", "Dash")
	elseif stage == "GRAB" then
		return prompt("GRAB THE PUMPKIN", "GrabThrow")
	elseif stage == "THROW_QUICK" then
		if not facts.carrying then
			return prompt("GRAB IT AGAIN", "GrabThrow")
		elseif cue == "heavyInstead" then
			return prompt("LIGHTER. JUST A TAP", "GrabThrow")
		end
		return prompt("TAP TO TOSS IT", "GrabThrow")
	elseif stage == "THROW_HEAVY" then
		if not facts.carrying then
			return prompt("GRAB IT AGAIN", "GrabThrow")
		elseif cue == "quickInstead" then
			return prompt("HOLD IT LONGER, THEN LET GO", "GrabThrow")
		end
		return prompt("HOLD, THEN LET GO TO HURL IT", "GrabThrow")
	elseif stage == "LIT_FUSE" then
		if not facts.carrying then
			return prompt("GRAB IT AND HOLD ON", "GrabThrow")
		elseif facts.fuse >= 3 then
			return prompt("IT'S ABOUT TO POP!")
		elseif facts.fuse >= 2 then
			return prompt("IT'S HOT. HOLD ON…")
		end
		return prompt("THE FUSE IS LIT. HOLD ON…")
	elseif stage == "MONSTER_CHOICE" then
		if facts.display then
			return prompt("CHOOSE " .. upper(facts.displayName or facts.display), "GrabThrow")
		end
		return prompt("CHOOSE YOUR MONSTER", nil, "Stand at a door to meet who's inside")
	elseif stage == "MONSTER_ATTACK" then
		return prompt(
			"USE YOUR MONSTER ATTACK",
			"MonsterAttack",
			if facts.attackName then upper(facts.attackName) else nil
		)
	elseif stage == "FINAL_TEST" then
		if cue == "noScore" and not facts.running then
			return prompt("AGAIN. GRAB IT AND HOLD ON")
		elseif not facts.running then
			return prompt("KEEP IT UNTIL THE BELL", nil, "Step into the ring")
		elseif not facts.carrying then
			return prompt("KEEP IT UNTIL THE BELL", "GrabThrow")
		end
		return prompt("KEEP IT UNTIL THE BELL")
	elseif stage == "REWARD" then
		return if facts.completion ~= "committed" then prompt(FirstKnockView.SAVING) else nil
	elseif stage == "GATE_OPEN" or stage == "COMPLETE" then
		if facts.transfer == "failed" then
			return prompt(FirstKnockView.GATE_FAILED)
		elseif facts.transfer == "sending" then
			return prompt(FirstKnockView.LEAVING)
		end
		return prompt(FirstKnockView.GATE_LINE)
	end
	return nil
end

-- A short stamp for a beat the player just finished (the server's stage advanced past it).
local DONE: { [string]: string } = {
	KNOCK = "KNOCK KNOCK",
	DASH = "THROUGH!",
	GRAB = "GOT IT",
	THROW_QUICK = "TOSS!",
	THROW_HEAVY = "HURL!",
	LIT_FUSE = "POP!",
	MONSTER_ATTACK = "THAT'S YOUR ATTACK",
	FINAL_TEST = "THE BELL!",
}

function FirstKnockView.stamp(finishedStage: string): string?
	return DONE[finishedStage]
end

-- Lessons the player has seen so far, as a short trail of beats (no checklist, no counts shown).
FirstKnockView.BEATS = table.freeze({
	"KNOCK",
	"DASH",
	"GRAB",
	"THROW_QUICK",
	"THROW_HEAVY",
	"LIT_FUSE",
	"MONSTER_CHOICE",
	"MONSTER_ATTACK",
	"FINAL_TEST",
})

return table.freeze(FirstKnockView)
