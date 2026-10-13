--!strict
-- Challenge definitions (data, TUNABLE). Every challenge counts one semantic event
-- (Challenges/ChallengeEvents), optionally filtered to a mode or monster, and pays a modest,
-- non-competitive reward. No challenge can require spending Robux: the only inputs are match
-- events, and `validate` rejects anything else.

local Shared = script.Parent.Parent
local ModeCatalog = require(Shared.Modes.ModeCatalog)
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)
local RewardClaim = require(Shared.Entitlements.RewardClaim)
local RewardLedger = require(Shared.Profile.RewardLedger)
local ChallengeEvents = require(script.Parent.ChallengeEvents)

export type Period = "daily" | "weekly"

export type ChallengeDef = {
	id: string, -- stable; claim keys use it
	period: Period,
	event: ChallengeEvents.EventName,
	target: number,
	rewards: RewardLedger.Rewards,
	mode: string?, -- only this mode counts
	monster: string?, -- only matches played as this monster count
}

local POOL: { ChallengeDef } = {
	{
		id = "d_complete_3",
		period = "daily",
		event = "CompleteMatch",
		target = 3,
		rewards = { coins = 60 },
	},
	{ id = "d_top3_2", period = "daily", event = "TopThree", target = 2, rewards = { coins = 80 } },
	{
		id = "d_possess_120",
		period = "daily",
		event = "PossessionSeconds",
		target = 120,
		rewards = { coins = 80 },
	},
	{ id = "d_steal_5", period = "daily", event = "Steal", target = 5, rewards = { coins = 70 } },
	{
		id = "d_drop_8",
		period = "daily",
		event = "ForcedDrop",
		target = 8,
		rewards = { coins = 70 },
	},
	{
		id = "d_werewolf_2",
		period = "daily",
		event = "PlayMonster",
		target = 2,
		rewards = { xp = 120 },
		monster = "werewolf",
	},
	{
		id = "d_witch_2",
		period = "daily",
		event = "PlayMonster",
		target = 2,
		rewards = { xp = 120 },
		monster = "witch",
	},
	{
		id = "d_ghost_2",
		period = "daily",
		event = "PlayMonster",
		target = 2,
		rewards = { xp = 120 },
		monster = "ghost",
	},
	{
		id = "d_skeleton_2",
		period = "daily",
		event = "PlayMonster",
		target = 2,
		rewards = { xp = 120 },
		monster = "skeleton",
	},
	{ id = "w_win_5", period = "weekly", event = "WinMatch", target = 5, rewards = { xp = 400 } },
	{
		id = "w_complete_20",
		period = "weekly",
		event = "CompleteMatch",
		target = 20,
		rewards = { coins = 300 },
	},
	{
		id = "w_possess_900",
		period = "weekly",
		event = "PossessionSeconds",
		target = 900,
		rewards = { coins = 300 },
	},
	{
		id = "w_drop_40",
		period = "weekly",
		event = "ForcedDrop",
		target = 40,
		rewards = { xp = 300 },
	},
	-- Team modes (selected only while the mode is playable).
	{
		id = "w_capture_5",
		period = "weekly",
		event = "Capture",
		target = 5,
		rewards = { coins = 300 },
		mode = "capture_the_pumpkin",
	},
	{
		id = "w_bank_50",
		period = "weekly",
		event = "BankPumpkin",
		target = 50,
		rewards = { coins = 300 },
		mode = "pumpkin_hoard",
	},
}
for _, def in POOL do
	table.freeze(def.rewards)
	table.freeze(def)
end
table.freeze(POOL)

local ChallengeCatalog = {}

ChallengeCatalog.POOL = POOL
ChallengeCatalog.ACTIVE_COUNT = table.freeze({ daily = 3, weekly = 3 })

function ChallengeCatalog.validate(pool: { ChallengeDef }): { string }
	local problems = {}
	local ids: { [string]: boolean } = {}
	for _, def in pool do
		if ids[def.id] or not string.match(def.id, "^[%w_]+$") then
			table.insert(problems, "bad or duplicate id " .. def.id)
		end
		ids[def.id] = true
		if def.period ~= "daily" and def.period ~= "weekly" then
			table.insert(problems, def.id .. ": bad period")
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
