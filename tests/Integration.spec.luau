--!strict
-- Invariants of the merged runtime + platform: one attendance answer feeding results and Ranked,
-- one settlement → post-match pipeline that never pays twice, Custom granting nothing anywhere,
-- and the client unable to reach results, phases or rewards.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Platform = game:GetService("ServerScriptService").Server.Platform
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)

local Attendance = require(Shared.Match.Attendance)
local KeepThePumpkinResult = require(Shared.Match.KeepThePumpkinResult)
local MapCatalog = require(Shared.Catalog.MapCatalog)
local MatchResult = require(Shared.Match.MatchResult)
local MatchSettlement = require(Shared.Profile.MatchSettlement)
local PossessionTracker = require(Shared.Pumpkin.PossessionTracker)
local PostMatch = require(Platform.PostMatch)
local ProgressionPolicy = require(Shared.Meta.ProgressionPolicy)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local RankedRoster = require(Shared.Matchmaking.RankedRoster)
local RewardLedger = require(Shared.Profile.RewardLedger)

local PLAYER = { level = 12, graduated = true }

local function roster(expected: { number }, now: number): RankedRoster.Roster
	return RankedRoster.new({
		matchId = "m-int-ranked",
		matchType = "Ranked",
		modeId = "keep_the_pumpkin",
		mapId = "crooked_suburb",
		seasonId = "S1",
		expectedPlayers = expected,
		capacity = #expected,
		joinPolicy = "closed",
		loadTimeoutSeconds = 45,
		countdownSeconds = 5,
		reconnectWindowSeconds = 90,
		minPlayersToStart = 2,
	}, now)
end

-- An active player in the tracker (held the pumpkin and grabbed it).
local function active(tracker: PossessionTracker.State, id: number, score: number)
	local stats = PossessionTracker.stats(tracker, id)
	stats.grabs = 2
	stats.possession = score
	stats.score = score
end

local function member(userId: number, stint: Attendance.Stint): KeepThePumpkinResult.RosterEntry
	return {
		userId = userId,
		actorId = userId,
		monster = "werewolf",
		attack = "pounce",
		joinedAt = stint.joinedAt,
		leftAt = stint.leftAt,
		priorSeconds = stint.priorSeconds,
	}
end

-- What MatchService.settle does with its roster: attendance → result entries (no-shows added).
local function build(
	matchType: string,
	members: { KeepThePumpkinResult.RosterEntry },
	ranked: RankedRoster.Roster?,
	tracker: PossessionTracker.State,
	now: number
): MatchResult.Result
	local entries = {}
	local present = {}
	for _, m in members do
		present[m.userId] = true
		local status = Attendance.status(m.userId, m, ranked, now)
		if status and status ~= "excused" then
			m.status = status
			table.insert(entries, m)
		end
	end
	for _, userId in Attendance.missingRanked(ranked, present, now) do
		table.insert(entries, {
			userId = userId,
			actorId = userId,
			monster = "ghost",
			attack = "phase_glide",
			joinedAt = 340,
			leftAt = 340,
			status = "noShow",
		})
	end
	return KeepThePumpkinResult.build({
		matchId = "m-int-" .. matchType,
		matchType = matchType :: any,
		beginner = false,
		map = "crooked_suburb",
		seasonId = if matchType == "Ranked" then "S1" else nil,
		startedAt = 100,
		endedAt = 340,
		completion = "timer",
		roster = entries,
		tracker = tracker,
	})
end

return {
	["a reconnect keeps earlier play time and the same stint"] = function()
		local stint, again = Attendance.arrive(nil, 50)
		Expect.falsy(again)
		Attendance.goLive(stint, 100)
		Expect.falsy(select(2, Attendance.arrive(stint, 120)), "already present: no-op")
		Attendance.leave(stint, 160) -- 60 s played
		local back, reconnect = Attendance.arrive(stint, 200)
		Expect.truthy(reconnect)
		Expect.equal(back, stint)
		Expect.equal(Attendance.playedSeconds(stint, 100, 340), 60 + 140)
		Expect.equal(Attendance.status(1, stint, nil, 340), "finished")
		Attendance.leave(stint, 300)
		Expect.equal(Attendance.status(1, stint, nil, 340), "abandoned")
	end,

	["Ranked: failed teleport is excused, a no-show pays the abandon, a slow loader is fine"] = function()
		local r = roster({ 1, 2, 3, 4, 5 }, 0)
		for _, userId in { 1, 2, 3 } do
			Expect.truthy((RankedRoster.arrive(r, userId, 1)))
		end
		Expect.truthy(RankedRoster.excuse(r, 4), "4's teleport failed before arriving")
		Expect.equal(RankedRoster.startDecision(r, 50), "start")
		Expect.deepEqual(RankedRoster.lock(r, 50), { 5 }, "5 still loading: slot held")
		-- Random joiners and slot thieves never get in.
		Expect.equal(select(2, RankedRoster.arrive(r, 999, 60)), "notExpected")
		Expect.equal(select(2, RankedRoster.arrive(r, 4, 60)), "abandoned")
		-- A slow loader arriving inside the window takes their own slot back.
		local slow = roster({ 1, 2, 6 }, 0)
		RankedRoster.arrive(slow, 1, 1)
		RankedRoster.arrive(slow, 2, 1)
		RankedRoster.lock(slow, 50)
		Expect.truthy((RankedRoster.arrive(slow, 6, 80)))
		Expect.equal(Attendance.status(6, { joinedAt = 80 }, slow, 340), "finished")

		local tracker = PossessionTracker.new()
		active(tracker, 1, 40)
		active(tracker, 2, 20)
		active(tracker, 3, 10)
		local members = {
			member(1, { joinedAt = 100 }),
			member(2, { joinedAt = 100 }),
			member(3, { joinedAt = 100, leftAt = 200 }),
		}
		local result = build("Ranked", members, r, tracker, 340)
		Expect.equal(MatchResult.entryFor(result, 4), nil, "excused: no result, no penalty")
		local noShow = MatchResult.entryFor(result, 5) :: MatchResult.Entry
		Expect.falsy(noShow.finished)
		Expect.equal(noShow.participation, "absent")
		Expect.falsy((MatchResult.entryFor(result, 3) :: MatchResult.Entry).finished)
		Expect.truthy((MatchResult.entryFor(result, 1) :: MatchResult.Entry).finished)

		local context = { mmrByUser = {} }
		local function ratingAfter(userId: number): number
			local profile = ProfileSchema.default()
			profile.Ranked.MMR = 1000
			MatchSettlement.settle(profile, result, userId, PLAYER, context, 400)
			return profile.Ranked.MMR - 1000
		end
		Expect.truthy(ratingAfter(5) < 0, "no-show charged the abandon")
		Expect.truthy(ratingAfter(3) < 0, "leaver charged the abandon")
		Expect.truthy(ratingAfter(1) > 0, "winner gains")
	end,

	["post-match never pays or counts twice, including leaderboards"] = function()
		local hub = Fakes.platform()
		local profile = hub.join(1)
		hub.join(2)
		local tracker = PossessionTracker.new()
		active(tracker, 1, 40)
		active(tracker, 2, 5)
		local result = build("Casual", {
			member(1, { joinedAt = 100 }),
			member(2, { joinedAt = 100 }),
		}, nil, tracker, 340)
		local summary = MatchSettlement.settle(profile, result, 1, PLAYER, nil, 400)
		local first = PostMatch.apply(hub.server, result, 1, summary.grants)
		Expect.truthy(first.leaderboardWrites > 0)
		Expect.truthy(RewardLedger.has(profile, PostMatch.boardsKey(result.matchId)))
		local coins, xp = profile.Wallet.Coins, profile.Progression.LifetimeXP
		-- Retried settlement and post-match (e.g. a retry after a failed save).
		local again = MatchSettlement.settle(profile, result, 1, PLAYER, nil, 401)
		Expect.truthy(again.alreadySettled)
		local second = PostMatch.apply(hub.server, result, 1, again.grants)
		Expect.equal(second.leaderboardWrites, 0, "add-boards would double-count")
		Expect.deepEqual(second.challengesCompleted, {})
		Expect.equal(profile.Wallet.Coins, coins)
		Expect.equal(profile.Progression.LifetimeXP, xp)
	end,

	["Custom grants nothing through settlement or post-match, end to end"] = function()
		local hub = Fakes.platform()
		local profile = hub.join(1)
		hub.join(2)
		local before = table.clone(profile)
		local snapshot = {
			coins = profile.Wallet.Coins,
			xp = profile.Progression.LifetimeXP,
			level = profile.Progression.Level,
			career = profile.CareerStats.Matches,
			casual = profile.CasualStats.Matches,
			ranked = profile.RankedStats and profile.RankedStats.Matches or 0,
			rating = profile.Ranked.MMR,
			pass = profile.BattlePass.XP,
			history = #profile.MatchHistory,
		}
		local tracker = PossessionTracker.new()
		active(tracker, 1, 90)
		active(tracker, 2, 5)
		local result = build("Custom", {
			member(1, { joinedAt = 100 }),
			member(2, { joinedAt = 100 }),
		}, nil, tracker, 340)
		local pass = { id = "bp_S1", seasonId = "S1", tiers = { { tier = 1, xp = 0 } } }
		local summary = MatchSettlement.settle(
			profile,
			result,
			1,
			PLAYER,
			{ mmrByUser = {} },
			400,
			{
				pass = pass,
			}
		)
		Expect.falsy(summary.grants.official)
		local outcome = PostMatch.apply(hub.server, result, 1, summary.grants)
		Expect.equal(outcome.leaderboardWrites, 0)
		Expect.deepEqual(outcome.challengesCompleted, {})
		Expect.equal(profile.Wallet.Coins, snapshot.coins)
		Expect.equal(profile.Progression.LifetimeXP, snapshot.xp)
		Expect.equal(profile.Progression.Level, snapshot.level)
		Expect.equal(profile.CareerStats.Matches, snapshot.career)
		Expect.equal(profile.CasualStats.Matches, snapshot.casual)
		Expect.equal(profile.Ranked.MMR, snapshot.rating)
		Expect.equal(profile.BattlePass.XP, snapshot.pass)
		Expect.equal(#profile.MatchHistory, snapshot.history)
		Expect.equal(next(profile.MonsterMastery), nil, "no Mastery")
		Expect.equal(next(profile.Entitlements), next(before.Entitlements), "no ledger entries")
	end,

	["playtime: official matches count; Hub presence, Customs and unknown matches do not"] = function()
		local allows = ProgressionPolicy.allows
		Expect.falsy(allows({ matchType = nil, place = "Hub" }, "PlaytimeRewards"))
		Expect.truthy(allows({ matchType = "Casual", place = "Match" }, "PlaytimeRewards"))
		Expect.falsy(allows({ matchType = "Custom", place = "Match" }, "PlaytimeRewards"))
		Expect.falsy(allows({ matchType = nil, place = "Match" }, "PlaytimeRewards"))
		for _, channel in ProgressionPolicy.CHANNELS do
			Expect.falsy(ProgressionPolicy.allowsMatch("Custom", channel), channel)
		end
	end,

	["clients cannot reach results, phases or direct grants through the gateway"] = function()
		local hub = Fakes.platform({ role = "Match" })
		hub.join(1)
		for _, intent in
			{
				"match.result",
				"match.setPhase",
				"match.settle",
				"reward.grant",
				"profile.update",
				"ranked.claimSlot",
			}
		do
			Expect.equal(hub.request(1, intent, {}).code, "REQUEST_INVALID", intent)
		end
		-- Known intents with forged fields are cut down to their schema.
		local forged = hub.request(1, "ranked.cancel", { rp = 999, placement = 1 })
		Expect.truthy(forged.code ~= "INTERNAL")
	end,

	["only registered, compatible maps host matches; dev maps stay off"] = function()
		Expect.truthy(MapCatalog.isPlayable("crooked_suburb", "keep_the_pumpkin", nil, false))
		Expect.falsy(
			MapCatalog.isPlayable(
				"crooked_suburb",
				"keep_the_pumpkin",
				{ map_crooked_suburb = true }
			)
		)
		Expect.falsy(MapCatalog.isPlayable("dev_greybox_yard", "keep_the_pumpkin", nil, false))
		Expect.truthy(MapCatalog.isPlayable("dev_greybox_yard", "keep_the_pumpkin", nil, true))
		Expect.falsy(MapCatalog.isPlayable("dev_greybox_yard", "capture_the_pumpkin", nil, true))
		Expect.equal(MapCatalog.get("unknown_map"), nil)
		for _, def in MapCatalog.all() do
			Expect.truthy(def.maxPlayers <= 16)
		end
	end,
}
