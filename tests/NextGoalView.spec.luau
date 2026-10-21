--!strict
-- The "Next goal" line (UX/NextGoalView): the priority order, the strings, the Hub facts and the
-- postmatch facts, and that nothing timed (First Night, a season clock) can appear in it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)

local HubViews = require(Shared.UX.HubViews)
local MonsterMastery = require(Shared.Meta.MonsterMastery)
local NextGoalView = require(Shared.UX.NextGoalView)

local function text(facts: NextGoalView.Facts): string?
	local goal = NextGoalView.pick(facts)
	return if goal then goal.text else nil
end

local QUEST_HALF = { period = "daily", label = "Win 3 Keeps", progress = 2, target = 3 }
local QUEST_FAR = { period = "weekly", label = "Finish 10 Keeps", progress = 1, target = 10 }
local CANDLE_NEAR = { name = "Werewolf", toNext = 40, progress = 0.8 }
local CANDLE_FAR = { name = "Werewolf", toNext = 900, progress = 0.1 }
local LEVEL_NEAR = { level = 6, xpLeft = 120, fraction = 0.8 }
local LEVEL_FAR = { level = 6, xpLeft = 900, fraction = 0.1 }
local PASS_NEAR = { tier = 5, xpLeft = 120, fraction = 0.9 }
local PASS_FAR = { tier = 5, xpLeft = 2000, fraction = 0.1 }

-- A hand-written query.hub view with nothing waiting.
local function hub(over: { [string]: any }?): { [string]: any }
	local base: { [string]: any } = {
		profile = { level = 6, xp = 300, xpToNext = 400, coins = 10 },
		actions = {
			["reward.daily"] = { enabled = false },
			["reward.playtime"] = { enabled = false },
		},
	}
	for key, value in over or {} do
		base[key] = value
	end
	return base
end

return {
	["Nothing to point at gives no line"] = function()
		Expect.equal(NextGoalView.pick({}), nil)
		Expect.equal(NextGoalView.fromHub(nil), nil)
		Expect.equal(NextGoalView.fromResult(nil, "m1"), nil)
	end,

	["A claim leads every other goal"] = function()
		Expect.equal(
			text({
				ready = 1,
				quests = { QUEST_HALF },
				candle = CANDLE_NEAR,
				level = LEVEL_NEAR,
				pass = PASS_NEAR,
			}),
			"A reward is ready to claim"
		)
		Expect.equal(text({ ready = 3 }), "3 rewards are ready to claim")
	end,

	["Order: half-done quest, near candle, near level, near pass, then the far ones"] = function()
		Expect.equal(
			text({ quests = { QUEST_HALF }, candle = CANDLE_NEAR, level = LEVEL_NEAR }),
			"Today's challenge: Win 3 Keeps (2/3)"
		)
		Expect.equal(
			text({ quests = { QUEST_FAR }, candle = CANDLE_NEAR, level = LEVEL_NEAR }),
			"Next Werewolf candle: 40 Mastery XP"
		)
		Expect.equal(
			text({
				quests = { QUEST_FAR },
				candle = CANDLE_FAR,
				level = LEVEL_NEAR,
				pass = PASS_NEAR,
			}),
			"120 XP to Level 7"
		)
		Expect.equal(
			text({
				quests = { QUEST_FAR },
				candle = CANDLE_FAR,
				level = LEVEL_FAR,
				pass = PASS_NEAR,
			}),
			"Pass tier 6 in 120 XP"
		)
		-- Everything far: quest, then candle, then pass, then level.
		Expect.equal(
			text({ quests = { QUEST_FAR }, candle = CANDLE_FAR, level = LEVEL_FAR, pass = PASS_FAR }),
			"This week's challenge: Finish 10 Keeps (1/10)"
		)
		Expect.equal(
			text({ candle = CANDLE_FAR, level = LEVEL_FAR, pass = PASS_FAR }),
			"Next Werewolf candle: 900 Mastery XP"
		)
		Expect.equal(text({ level = LEVEL_FAR, pass = PASS_FAR }), "Pass tier 6 in 2,000 XP")
		Expect.equal(text({ level = LEVEL_FAR }), "900 XP to Level 7")
	end,

	["Of two near quests the one closer to done wins; finished quests are skipped"] = function()
		local nearly =
			{ period = "daily", label = "Grab the pumpkin 6 times", progress = 5, target = 6 }
		Expect.equal(
			text({ quests = { QUEST_HALF, nearly } }),
			"Today's challenge: Grab the pumpkin 6 times (5/6)"
		)
		local done = { period = "daily", label = "Done", progress = 3, target = 3 }
		Expect.equal(NextGoalView.pick({ quests = { done } }), nil)
	end,

	["The line is a distance, never a clock"] = function()
		for _, facts in
			{
				{ ready = 2 },
				{ quests = { QUEST_HALF, QUEST_FAR } },
				{ candle = CANDLE_NEAR },
				{ level = LEVEL_NEAR },
				{ pass = PASS_NEAR },
			} :: { NextGoalView.Facts }
		do
			local line = text(facts) :: string
			Expect.falsy(string.find(line, ":%d%d"), line .. " has a clock")
			Expect.falsy(string.find(string.lower(line), "first night"), line)
			Expect.falsy(string.find(string.lower(line), "season"), line)
			Expect.falsy(string.find(string.lower(line), "ends"), line)
		end
	end,

	["Hub: nothing waiting points at the next level"] = function()
		local goal = NextGoalView.fromHub(hub()) :: NextGoalView.Goal
		Expect.equal(goal.kind, "level")
		Expect.equal(goal.text, "100 XP to Level 7")
		Expect.equal(HubViews.nextGoal(hub()), "100 XP to Level 7")
		Expect.equal(HubViews.nextGoalBook(hub()), "rewards", "a tap opens Rewards")
		Expect.equal(HubViews.nextGoalBook(nil), nil)
		Expect.equal(NextGoalView.readyCount(hub()), 0)
		Expect.falsy(HubViews.rewardsDot(hub()))
	end,

	["Hub: a ready daily reward or a finished challenge is a claim and wakes the dot"] = function()
		local daily = hub({ actions = { ["reward.daily"] = { enabled = true } } })
		Expect.equal(NextGoalView.readyCount(daily), 1)
		Expect.truthy(HubViews.rewardsDot(daily))
		Expect.equal(HubViews.nextGoal(daily), "A reward is ready to claim")
		local quests = hub({
			quests = {
				{ id = "d_e_complete_2", period = "daily", complete = true, claimed = false },
				{ id = "d_e_steal_1", period = "daily", complete = true, claimed = true },
			},
		})
		Expect.equal(NextGoalView.readyCount(quests), 1)
		Expect.truthy(HubViews.rewardsDot(quests))
	end,

	["Hub: an open challenge is named with its progress; challenges switched off hide it"] = function()
		local open = hub({
			quests = {
				{ id = "d_e_complete_2", period = "daily", progress = 1, target = 2 },
			},
		})
		Expect.equal(HubViews.nextGoal(open), "Today's challenge: Finish 2 Keeps (1/2)")
		local off = hub({
			quests = open.quests,
			retention = { level = 6, xp = 300, xpToNext = 400, challenges = { enabled = false } },
		})
		Expect.equal(HubViews.nextGoal(off), "100 XP to Level 7")
	end,

	["Hub: the nearest Mastery candle of the monsters played"] = function()
		local xp = (MonsterMastery.thresholdFor(1) :: number) - 40
		local state = hub({
			profile = { level = 6, xp = 10, xpToNext = 400, coins = 0 },
			mastery = { { monster = "werewolf", xp = xp }, { monster = "vampire", xp = 0 } },
		})
		local goal = NextGoalView.fromHub(state) :: NextGoalView.Goal
		Expect.equal(goal.kind, "candle")
		Expect.equal(goal.text, "Next Werewolf candle: 40 Mastery XP")
		Expect.equal(HubViews.nextGoalBook(state), "mastery", "a tap opens the Mastery book")
	end,

	["Result: the postmatch NEXT note reads this match's saved result only"] = function()
		local result = {
			matchId = "m1",
			state = "saved",
			account = { level = 3, xp = 150, xpToNext = 200, added = 60 },
			challenges = {
				{
					id = "d_e_complete_2",
					period = "daily",
					label = "Finish 2 Keeps",
					progress = 1,
					target = 2,
					complete = false,
					claimed = false,
				},
			},
		}
		Expect.equal(
			(NextGoalView.fromResult(result, "m1") :: NextGoalView.Goal).text,
			"Today's challenge: Finish 2 Keeps (1/2)"
		)
		Expect.equal(NextGoalView.fromResult(result, "other"), nil, "another match's result")
		Expect.equal(NextGoalView.fromResult(result, nil), nil)
		result.challenges = {}
		Expect.equal(
			(NextGoalView.fromResult(result, "m1") :: NextGoalView.Goal).text,
			"50 XP to Level 4"
		)
		result.state = "pending"
		Expect.equal(NextGoalView.fromResult(result, "m1"), nil, "not saved yet")
	end,

	["Result: a challenge this match finished is a reward to claim"] = function()
		local result = {
			matchId = "m2",
			state = "saved",
			challenges = {
				{
					id = "d_e_steal_1",
					period = "daily",
					label = "Steal the pumpkin",
					progress = 1,
					target = 1,
					complete = true,
					claimed = false,
				},
			},
		}
		Expect.equal(
			(NextGoalView.fromResult(result, "m2") :: NextGoalView.Goal).text,
			"A reward is ready to claim"
		)
	end,
}
