--!strict
-- Player-facing copy for challenges (the Rewards book's Daily / Weekly lists and the postmatch
-- ticks). Pure and data-driven: one line per semantic event (Challenges/ChallengeEvents), with
-- the target and, for monster- or mode-tagged challenges, the monster or mode named. Copy only:
-- nothing here decides progress or rewards.

local Shared = script.Parent.Parent
local ModeCatalog = require(Shared.Modes.ModeCatalog)
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)
local ChallengeCatalog = require(script.Parent.ChallengeCatalog)

local ChallengeText = {}

-- { one, many }: the line for a target of 1, and the pattern for more (%d is the target).
local LINES: { [string]: { string } } = {
	CompleteMatch = { "Finish a Keep", "Finish %d Keeps" },
	WinMatch = { "Win a Keep", "Win %d Keeps" },
	TopThree = { "Finish in the top 3", "Finish in the top 3, %d times" },
	PossessionSeconds = { "Hold the pumpkin for 1 s", "Hold the pumpkin for %d s" },
	ForcedDrop = { "Knock the pumpkin loose", "Knock the pumpkin loose %d times" },
	Steal = { "Steal the pumpkin", "Steal the pumpkin %d times" },
	Recover = { "Snatch a loose pumpkin", "Snatch a loose pumpkin %d times" },
	Capture = { "Capture a pumpkin", "Capture %d pumpkins" },
	Return = { "Return a pumpkin", "Return %d pumpkins" },
	BankPumpkin = { "Bank a pumpkin", "Bank %d pumpkins" },
	PlayMonster = { "Finish a Keep", "Finish %d Keeps" },
	Grab = { "Grab the pumpkin", "Grab the pumpkin %d times" },
	ChargedThrow = { "Make a charged throw", "Make %d charged throws" },
	AbilityUse = { "Use your monster's ability", "Use your monster's ability %d times" },
	DistinctMonster = { "Finish a Keep", "Finish Keeps as %d different monsters" },
}

local function monsterName(id: string): string
	local def = MonsterCatalog.get(id)
	return if def then def.displayName else id
end

-- The line for a challenge: "Grab the pumpkin 6 times", "Finish a Keep as the Witch".
function ChallengeText.label(challengeId: string, pool: { ChallengeCatalog.ChallengeDef }?): string
	local def = ChallengeCatalog.get(pool or ChallengeCatalog.POOL, challengeId)
	if not def then
		return "Challenge"
	end
	local pair = LINES[def.event] or { "Challenge", "Challenge (%d)" }
	local line = if def.target == 1 then pair[1] else string.format(pair[2], def.target)
	if def.monster then
		line ..= " as the " .. monsterName(def.monster)
	end
	if def.mode then
		local mode = ModeCatalog.get(def.mode)
		if mode then
			line ..= " in " .. mode.displayName
		end
	end
	return line
end

-- "4/6" (progress is clamped by the service; clamp again for display safety).
function ChallengeText.progress(progress: number, target: number): string
	return string.format("%d/%d", math.clamp(math.floor(progress), 0, target), target)
end

return table.freeze(ChallengeText)
