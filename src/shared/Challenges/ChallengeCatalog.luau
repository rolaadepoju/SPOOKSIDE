--!strict
-- Challenge definitions (data). Every challenge counts one semantic event
-- (Challenges/ChallengeEvents), optionally filtered to a mode or monster, and belongs to one
-- difficulty class (Economy/ChallengeConfig) that sets its period and its modest,
-- non-competitive reward. No challenge can require spending Robux, owning a paid cosmetic,
-- losing on purpose or spamming attacks (AbilityUse counts only real, cooldown-gated server
-- fires of the equipped attack, any owned monster): the only inputs are semantic match events, and
-- `validate` rejects anything else.
--
-- WinMatch is deliberately absent from the pool: a single win in a 16-player lobby is out of
-- reach for many genuine players on a given day, so Top 3 stands in for "play to win".
--
-- Forced drops are Werewolf-only in Keep the Pumpkin (an uncarried Pounce is the only heavy hit a
-- carrier can receive; docs/reconciliation/CANONICAL_STATE.md §5, decision D-07), so the one
-- forced-drop challenge is Werewolf-tagged (easy slot, monster weight) and the universal slots use
-- steals, recoveries (snatching a loose pumpkin, which every monster can do) and possession.
-- Recovery targets keep each slot's expected match count (tools/balance: 0.7 recoveries per
-- match against 1.4 forced drops).

local Shared = script.Parent.Parent
local ChallengeConfig = require(Shared.Economy.ChallengeConfig)
local ModeCatalog = require(Shared.Modes.ModeCatalog)
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)
local RewardClaim = require(Shared.Entitlements.RewardClaim)
local RewardLedger = require(Shared.Profile.RewardLedger)
local ChallengeEvents = require(script.Parent.ChallengeEvents)

export type Period = "daily" | "weekly"

export type ChallengeDef = {
	id: string, -- stable; claim keys use it
	class: ChallengeConfig.ClassId,
	period: Period, -- from the class
	event: ChallengeEvents.EventName,
	target: number,
	rewards: RewardLedger.Rewards, -- from the class
	weight: number, -- selection weight within the class
	mode: string?, -- only this mode counts
	monster: string?, -- only matches played as this monster count
}

export type ChallengeEntry = {
	id: string,
	class: ChallengeConfig.ClassId,
	event: ChallengeEvents.EventName,
	target: number,
	mode: string?,
	monster: string?,
}

-- Targets are BASELINE_CANDIDATE (tools/balance completion rates per archetype).
local ENTRIES: { ChallengeEntry } = {
	-- Easy daily: one short session.
	{ id = "d_e_complete_2", class = "easyDaily", event = "CompleteMatch", target = 2 },
	{ id = "d_e_possess_20", class = "easyDaily", event = "PossessionSeconds", target = 20 },
	{ id = "d_e_recover_1", class = "easyDaily", event = "Recover", target = 1 },
	{ id = "d_e_steal_1", class = "easyDaily", event = "Steal", target = 1 },
	{ id = "d_e_grab_6", class = "easyDaily", event = "Grab", target = 6 },
	{ id = "d_e_throw_1", class = "easyDaily", event = "ChargedThrow", target = 1 },
	{
		id = "d_e_werewolf_drop_2",
		class = "easyDaily",
		event = "ForcedDrop",
		target = 2,
		monster = "werewolf",
	},
	{
		id = "d_e_werewolf_1",
		class = "easyDaily",
		event = "PlayMonster",
		target = 1,
		monster = "werewolf",
	},
	{
		id = "d_e_witch_1",
		class = "easyDaily",
		event = "PlayMonster",
		target = 1,
		monster = "witch",
	},
	{
		id = "d_e_ghost_1",
		class = "easyDaily",
		event = "PlayMonster",
		target = 1,
		monster = "ghost",
	},
	{
		id = "d_e_skeleton_1",
		class = "easyDaily",
		event = "PlayMonster",
		target = 1,
		monster = "skeleton",
	},
	-- Normal daily: a normal session.
	{ id = "d_n_complete_5", class = "normalDaily", event = "CompleteMatch", target = 5 },
	{ id = "d_n_top3_1", class = "normalDaily", event = "TopThree", target = 1 },
	{ id = "d_n_possess_60", class = "normalDaily", event = "PossessionSeconds", target = 60 },
	{ id = "d_n_recover_3", class = "normalDaily", event = "Recover", target = 3 },
	{ id = "d_n_steal_3", class = "normalDaily", event = "Steal", target = 3 },
	{ id = "d_n_grab_15", class = "normalDaily", event = "Grab", target = 15 },
	{ id = "d_n_throw_3", class = "normalDaily", event = "ChargedThrow", target = 3 },
	{ id = "d_n_ability_15", class = "normalDaily", event = "AbilityUse", target = 15 },
	-- Hard daily: a longer session or a strong one.
	{ id = "d_h_complete_10", class = "hardDaily", event = "CompleteMatch", target = 10 },
	{ id = "d_h_top3_3", class = "hardDaily", event = "TopThree", target = 3 },
	{ id = "d_h_possess_150", class = "hardDaily", event = "PossessionSeconds", target = 150 },
	{ id = "d_h_recover_5", class = "hardDaily", event = "Recover", target = 5 },
	{ id = "d_h_steal_6", class = "hardDaily", event = "Steal", target = 6 },
	{ id = "d_h_grab_30", class = "hardDaily", event = "Grab", target = 30 },
	{ id = "d_h_throw_5", class = "hardDaily", event = "ChargedThrow", target = 5 },
	-- Weekly.
	{ id = "w_complete_12", class = "weekly", event = "CompleteMatch", target = 12 },
	{ id = "w_top3_3", class = "weekly", event = "TopThree", target = 3 },
	{ id = "w_possess_200", class = "weekly", event = "PossessionSeconds", target = 200 },
	{ id = "w_recover_6", class = "weekly", event = "Recover", target = 6 },
	{ id = "w_steal_8", class = "weekly", event = "Steal", target = 8 },
	{ id = "w_grab_36", class = "weekly", event = "Grab", target = 36 },
	{ id = "w_throw_8", class = "weekly", event = "ChargedThrow", target = 8 },
	{ id = "w_ability_60", class = "weekly", event = "AbilityUse", target = 60 },
	-- Three different monsters the player owns (any three: never a specific or paid one).
	{ id = "w_variety_3", class = "weekly", event = "DistinctMonster", target = 3 },
	-- Team modes (selected only while the mode is playable).
	{
		id = "w_capture_5",
		class = "weekly",
		event = "Capture",
		target = 5,
		mode = "capture_the_pumpkin",
	},
	{
		id = "w_bank_50",
		class = "weekly",
		event = "BankPumpkin",
		target = 50,
		mode = "pumpkin_hoard",
	},
}

local function define(entry: ChallengeEntry): ChallengeDef
	local class = ChallengeConfig.CLASSES[entry.class]
	assert(class, "unknown challenge class " .. tostring(entry.class))
	return table.freeze({
		id = entry.id,
		class = entry.class,
		period = class.period :: Period,
		event = entry.event,
		target = entry.target,
		rewards = class.rewards,
		weight = if entry.monster then ChallengeConfig.MONSTER_WEIGHT else 1,
		mode = entry.mode,
		monster = entry.monster,
	})
end

local POOL: { ChallengeDef } = {}
for _, entry in ENTRIES do
	table.insert(POOL, define(entry))
end
table.freeze(POOL)

local ChallengeCatalog = {}

ChallengeCatalog.POOL = POOL
ChallengeCatalog.define = define

-- The monsters that can force a drop in Keep the Pumpkin today (Werewolf's uncarried Pounce).
-- A forced-drop challenge outside a team mode must name one of them.
ChallengeCatalog.FORCED_DROP_MONSTERS = table.freeze({ werewolf = true } :: { [string]: boolean })

function ChallengeCatalog.validate(pool: { ChallengeDef }): { string }
	local problems = {}
	local ids: { [string]: boolean } = {}
	for _, def in pool do
		if ids[def.id] or not string.match(def.id, "^[%w_]+$") then
			table.insert(problems, "bad or duplicate id " .. def.id)
		end
		ids[def.id] = true
		local class = ChallengeConfig.CLASSES[def.class]
		if not class or class.period ~= def.period then
			table.insert(problems, def.id .. ": bad class or period")
		end
		if typeof(def.weight) ~= "number" or not (def.weight > 0) then
			table.insert(problems, def.id .. ": weight must be positive")
		end
		if not ChallengeEvents.isEvent(def.event) then
			table.insert(problems, def.id .. ": unknown event " .. tostring(def.event))
		end
		if def.target <= 0 or math.floor(def.target) ~= def.target then
			table.insert(problems, def.id .. ": target must be a positive integer")
		end
		if def.mode and not ModeCatalog.get(def.mode) then
			table.insert(problems, def.id .. ": unknown mode")
		end
		if def.monster and not MonsterCatalog.get(def.monster) then
			table.insert(problems, def.id .. ": unknown monster")
		end
		if
			def.event == "ForcedDrop"
			and def.mode == nil
			and not (def.monster and ChallengeCatalog.FORCED_DROP_MONSTERS[def.monster])
		then
			table.insert(problems, def.id .. ": forced drops need a monster that can force one")
		end
		for _, problem in RewardClaim.problems(def.rewards, false) do
			table.insert(problems, def.id .. ": " .. problem)
		end
	end
	return problems
end

function ChallengeCatalog.get(pool: { ChallengeDef }, id: string): ChallengeDef?
	for _, def in pool do
		if def.id == id then
			return def
		end
	end
	return nil
end

return table.freeze(ChallengeCatalog)
