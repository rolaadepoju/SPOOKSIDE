--!strict
-- Player-facing words and states of the slice screens (UX/SliceViews): never backend vocabulary;
-- the Keep HUD and reward lines read the published server data only. The Gate Ticket's copy lives
-- in UX/GateTicketView (tests/GateTicket.spec.luau).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)
local SliceViews = require(ReplicatedStorage.Shared.UX.SliceViews)

local BANNED = { "lease", "server", "datastore", "memorystore", "code", "userid", "request" }

local function clean(text: string): boolean
	local lower = string.lower(text)
	for _, word in BANNED do
		if string.find(lower, word, 1, true) then
			return false
		end
	end
	return string.match(text, "[A-Z]+_[A-Z_]+") == nil
end

return {
	["queued notice names why PLAY queued for the next game"] = function()
		Expect.equal(
			SliceViews.queuedText("ROUND_FULL"),
			"This game is full. You're in the next one."
		)
		Expect.equal(SliceViews.queuedText(nil), "You're in the next game.")
	end,

	["clock never shows raw or negative seconds"] = function()
		Expect.equal(SliceViews.clock(130), "2:10")
		Expect.equal(SliceViews.clock(9.2), "0:10")
		Expect.equal(SliceViews.clock(-4), "0:00")
	end,

	["error copy is plain words for every code, known or not"] = function()
		for _, code in
			{
				"PROFILE_NOT_READY",
				"MATCH_UNAVAILABLE",
				"MATCH_FULL",
				"TELEPORT_FAILED",
				"SERVICE_UNAVAILABLE",
				"RATE_LIMITED",
				"SOMETHING_NEW",
			}
		do
			Expect.truthy(clean(SliceViews.errorText(code)), code)
		end
		Expect.truthy(clean(SliceViews.errorText(nil)))
	end,

	["Keep HUD: my score and place, the leader, carrying"] = function()
		local rows = { { u = 7, s = 30.5 }, { u = 1, s = 12 }, { u = 9, s = 2 } }
		local hud = SliceViews.keepHud(rows, 1, 45, 1)
		Expect.equal(hud.myScore, 12)
		Expect.equal(hud.myPlace, 2)
		Expect.equal(hud.leaderScore, 30.5)
		Expect.falsy(hud.leaderIsMe)
		Expect.truthy(hud.carrying)
		local first = SliceViews.keepHud(rows, 7, 45, 0)
		Expect.truthy(first.leaderIsMe)
		Expect.falsy(first.carrying)
		local absent = SliceViews.keepHud({}, 3, 45, nil)
		Expect.equal(absent.myScore, 0)
		Expect.equal(absent.myPlace, nil)
	end,

	["reward lines: amounts, withheld reasons in plain words, honest waiting state"] = function()
		Expect.deepEqual(SliceViews.rewardLines(nil), { "Saving your rewards…" })
		Expect.deepEqual(
			SliceViews.rewardLines({
				official = true,
				lines = { { kind = "xp", amount = 132 }, { kind = "coins", amount = 47 } },
				withheld = {},
			}),
			{ "+132 XP", "+47 Coins" }
		)
		local withheld = SliceViews.rewardLines({
			official = true,
			lines = {},
			withheld = { "insufficient participation" },
		})
		Expect.deepEqual(withheld, { "Grab the pumpkin to earn from a match!" })
		-- Every reason Match/Eligibility can give has its own words (no generic fallback).
		for _, reason in { "match aborted", "abandoned", "insufficient participation" } do
			local said =
				SliceViews.rewardLines({ official = true, lines = {}, withheld = { reason } })
			Expect.truthy(said[1] ~= "Some rewards didn't count this time.", reason)
		end
		Expect.deepEqual(
			SliceViews.rewardLines({ official = true, lines = {}, withheld = {} }),
			{ "No progress this time." }
		)
	end,

	["tutorial prompts: every stage but the reveal has one line; the attack names the monster's"] = function()
		local TutorialFlow = require(ReplicatedStorage.Shared.Tutorial.TutorialFlow)
		for _, stage in TutorialFlow.STAGES do
			local line = SliceViews.tutorialPrompt(stage.id, "ghost")
			if stage.id == "intro" then
				Expect.equal(line, nil)
			else
				Expect.truthy(line and clean(line), stage.id)
			end
		end
		Expect.equal(SliceViews.tutorialPrompt("attack", "ghost"), "Phase Glide through them!")
		Expect.equal(SliceViews.tutorialPrompt("attack", nil), "Use your monster attack!")
	end,

	["Ranked shows the real checklist, or the honest not-in-this-test state"] = function()
		Expect.deepEqual(
			SliceViews.rankedChecklist({ eligible = false, failed = { "level", "tutorial" } }),
			{ "Reach Level 10", "Finish the First Haunt" }
		)
		Expect.deepEqual(
			SliceViews.rankedChecklist({ eligible = true, failed = {} }),
			{ "Ranked isn't open in this test yet." }
		)
	end,

	["every reason PLAY can fail with has its own player copy"] = function()
		local ErrorCodes = require(game:GetService("ReplicatedStorage").Shared.Platform.ErrorCodes)
		local fallback = SliceViews.errorText(nil)
		for _, reason in
			{
				"full",
				"noRoomForParty",
				"ending",
				"joinCutoff",
				"notJoinable",
				"stale",
				"notCasual",
				"contentDisabled",
				"modeMismatch",
				"noPlayableMap",
				"modeUnavailable",
			}
		do
			local code = ErrorCodes.fromReason("casual", reason)
			Expect.truthy(SliceViews.errorText(code) ~= fallback, reason .. " → " .. code)
		end
	end,
}
