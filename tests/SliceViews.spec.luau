--!strict
-- Player-facing words and states of the slice screens (UX/SliceViews): never backend vocabulary,
-- PLAY reflects the server's action and portal, the Keep HUD and reward lines read the published
-- server data only.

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
	["the Current Game button reads THIS Hub server's round and never talks about travel"] = function()
		local function view(action: string, extra: { [string]: any }?): { [string]: any }
			local value: { [string]: any } = {
				action = action,
				phase = "Waiting",
				participants = 1,
				minPlayers = 2,
				queuedNext = false,
			}
			for key, override in extra or {} do
				value[key] = override
			end
			return value
		end
		local forming = SliceViews.currentGame(view("play"), { enabled = true }, 100)
		Expect.truthy(forming.enabled)
		Expect.equal(forming.label, "PLAY")
		Expect.equal(forming.detail, "Starting soon · 1 here")
		local picking =
			SliceViews.currentGame(view("play", { phase = "Loadout", endsAt = 112 }), nil, 100)
		Expect.equal(picking.detail, "Picking monsters · 0:12")
		local live =
			SliceViews.currentGame(view("joinNow", { phase = "Live", endsAt = 230 }), nil, 100)
		Expect.equal(live.label, "JOIN NOW")
		Expect.equal(live.detail, "Match in progress · 2:10 left")
		local closing =
			SliceViews.currentGame(view("closing", { reason = "ROUND_CLOSING" }), nil, 0)
		Expect.equal(closing.detail, "This game is nearly over. PLAY for the next one.")
		local inIt = SliceViews.currentGame(view("youreIn"), nil, 0)
		Expect.falsy(inIt.enabled)
		Expect.equal(inIt.label, "YOU'RE IN")
		Expect.equal(inIt.detail, "Waiting for players · 1/2")
		Expect.equal(
			SliceViews.currentGame(view("youreIn", { queuedNext = true }), nil, 0).detail,
			"You're in the next game."
		)
		Expect.equal(SliceViews.currentGame(view("live"), nil, 0).label, "LIVE")
		Expect.falsy(SliceViews.currentGame(view("unavailable"), nil, 0).enabled)
		Expect.equal(
			SliceViews.currentGame(view("play"), { enabled = false, code = "PROFILE_NOT_READY" }, 0).detail,
			"Loading your stuff…"
		)
		Expect.equal(
			SliceViews.queuedText("ROUND_FULL"),
			"This game is full. You're in the next one."
		)
		-- Same server: no copy here ever mentions finding, travelling or teleporting.
		for _, kind in
			{ "play", "joinNow", "closing", "nextGame", "youreIn", "live", "unavailable" }
		do
			local detail = string.lower(SliceViews.currentGame(view(kind), nil, 0).detail)
			for _, word in { "finding", "teleport", "travel", "server", "heading" } do
				Expect.falsy(string.find(detail, word, 1, true), kind .. ": " .. word)
			end
		end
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

	["PLAY follows the server's action and the portal"] = function()
		local blocked = SliceViews.playStatus(
			{ kind = "newGame" },
			{ enabled = false, code = "PROFILE_NOT_READY" }
		)
		Expect.falsy(blocked.enabled)
		Expect.equal(blocked.detail, "Loading your stuff…")
		local fresh = SliceViews.playStatus({ kind = "newGame" }, { enabled = true })
		Expect.truthy(fresh.enabled)
		Expect.equal(fresh.detail, "Start a new match")
		local live = SliceViews.playStatus(
			{ kind = "inProgress", liveEndsAt = 1130 },
			{ enabled = true },
			1000
		)
		Expect.equal(live.detail, "Match in progress · 2:10 left")
		local lobby = SliceViews.playStatus(
			{ kind = "lobby", players = 3, capacity = 16 },
			{ enabled = true }
		)
		Expect.equal(lobby.detail, "Match starting · 3/16")
		local none = SliceViews.playStatus({ kind = "unavailable" }, { enabled = true })
		Expect.falsy(none.enabled)
		Expect.truthy(clean(none.detail))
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
