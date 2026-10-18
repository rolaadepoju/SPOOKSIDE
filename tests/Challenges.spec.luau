--!strict
-- Challenges and leaderboard boundaries.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)
local Fixtures = require(script.Parent.Fixtures)

local ChallengeCatalog = require(Shared.Challenges.ChallengeCatalog)
local ChallengeService = require(Shared.Challenges.ChallengeService)
local Eligibility = require(Shared.Match.Eligibility)
local LeaderboardPolicy = require(Shared.Leaderboards.LeaderboardPolicy)
local LiveConfig = require(Shared.Flags.LiveConfig)
local MatchResult = require(Shared.Match.MatchResult)
local MatchSettlement = require(Shared.Profile.MatchSettlement)
local ProfileSchema = require(Shared.Profile.ProfileSchema)

local CONFIG = LiveConfig.resolve({ challenges = true }, nil, nil)
local NOW = 20000 * 86400 + 3600
local PLAYER = { level = 12, graduated = true }

-- A pool where everything is active (one challenge per daily class, a single weekly one), so the
-- specs do not depend on selection.
local POOL: { ChallengeCatalog.ChallengeDef } = {
	ChallengeCatalog.define({
		id = "d_complete_2",
		class = "easyDaily",
		event = "CompleteMatch",
		target = 2,
	}),
	ChallengeCatalog.define({
		id = "d_possess_60",
		class = "normalDaily",
		event = "PossessionSeconds",
		target = 60,
	}),
	ChallengeCatalog.define({
		id = "d_ghost_1",
		class = "hardDaily",
		event = "PlayMonster",
		target = 1,
		monster = "ghost",
	}),
	ChallengeCatalog.define({ id = "w_win_1", class = "weekly", event = "WinMatch", target = 1 }),
}

local function match(matchType: string, id: string, overrides: { [string]: any }?)
	return MatchResult.freeze(Fixtures.result(matchType, {
		Fixtures.entry(1, overrides or { score = 45, possession = 45 }),
		Fixtures.entry(2, { score = 5 }),
	}, { matchId = id }))
end

-- A Ranked player past their placements (the rating board shows placed players only).
local function placedProfile()
	local profile = ProfileSchema.default()
	profile.Ranked.PlacementsPlayed = 5
	return profile
end

local function grantsFor(result: MatchResult.Result)
	return Eligibility.evaluate(
		result,
		MatchResult.entryFor(result, 1) :: MatchResult.Entry,
		PLAYER
	)
end

return {
	["the default pool is valid and needs no Robux"] = function()
		Expect.deepEqual(ChallengeCatalog.validate(ChallengeCatalog.POOL), {})
		local bogus = ChallengeCatalog.validate(
			{ { id = "x", period = "daily", event = "BuyRobux", target = 1, rewards = {} } } :: any
		)
		Expect.truthy(table.find(bogus, "x: unknown event BuyRobux") ~= nil)
		local daily = ChallengeService.active("daily", "d1", 7)
		Expect.equal(#daily, 3)
		-- One challenge of each daily difficulty class, easiest first.
		Expect.deepEqual(
			{ daily[1].class, daily[2].class, daily[3].class },
			{ "easyDaily", "normalDaily", "hardDaily" }
		)
		-- Deterministic per user and period; planned-mode challenges are never selected.
		Expect.deepEqual(ChallengeService.active("daily", "d1", 7), daily)
		for _, def in ChallengeService.active("weekly", "w1", 7) do
			Expect.equal(def.mode, nil)
		end
	end,

	["official matches progress challenges once per match"] = function()
		local profile = ProfileSchema.default()
		local result = match("Casual", "m-casual-01")
		local completed =
			ChallengeService.applyMatch(profile, 1, result, grantsFor(result), NOW, POOL)
		Expect.deepEqual(completed, { "w_win_1" })
		Expect.equal(profile.Challenges.Daily.Progress.d_complete_2, 1)
		-- A duplicated settlement or replayed event changes nothing.
		Expect.deepEqual(
			ChallengeService.applyMatch(profile, 1, result, grantsFor(result), NOW, POOL),
			{}
		)
		Expect.equal(profile.Challenges.Daily.Progress.d_complete_2, 1)
		local second = match("Ranked", "m-ranked-01")
		Expect.deepEqual(
			ChallengeService.applyMatch(profile, 1, second, grantsFor(second), NOW, POOL),
			{ "d_complete_2", "d_possess_60" }
		)
		Expect.equal(profile.Challenges.Weekly.Progress.w_win_1, 1) -- clamped: completes once
	end,

	["Custom, abandoned and passive matches never progress challenges"] = function()
		local profile = ProfileSchema.default()
		local custom = match("Custom", "m-custom-01")
		Expect.deepEqual(
			ChallengeService.applyMatch(profile, 1, custom, grantsFor(custom), NOW, POOL),
			{}
		)
		local abandon =
			match("Casual", "m-casual-02", { score = 45, possession = 45, finished = false })
		Expect.deepEqual(
			ChallengeService.applyMatch(profile, 1, abandon, grantsFor(abandon), NOW, POOL),
			{}
		)
		Expect.equal(next(profile.Challenges.Daily.Progress), nil)
	end,

	["claims pay once, need completion and expire with the period"] = function()
		local profile = ProfileSchema.default()
		Expect.equal(
			ChallengeService.claim(profile, 1, "w_win_1", CONFIG, NOW, POOL).reason,
			"incomplete"
		)
		local result = match("Casual", "m-casual-03")
		ChallengeService.applyMatch(profile, 1, result, grantsFor(result), NOW, POOL)
		local claim = ChallengeService.claim(profile, 1, "w_win_1", CONFIG, NOW, POOL)
		Expect.truthy(claim.ok)
		Expect.equal(profile.Entitlements[claim.key].Source, "challenge")
		Expect.equal(
			ChallengeService.claim(profile, 1, "w_win_1", CONFIG, NOW, POOL).reason,
			"alreadyClaimed"
		)
		Expect.equal(
			ChallengeService.claim(profile, 1, "nope", CONFIG, NOW, POOL).reason,
			"unknownChallenge"
		)
		Expect.equal(
			ChallengeService.claim(
				profile,
				1,
				"w_win_1",
				(LiveConfig.resolve({ challenges = false }, nil, nil)),
				NOW,
				POOL
			).reason,
			"disabled"
		)
		-- Two weeks later the period rolled: fresh progress, the old claim stays in the ledger.
		Expect.equal(
			ChallengeService.claim(profile, 1, "w_win_1", CONFIG, NOW + 14 * 86400, POOL).reason,
			"incomplete"
		)
		Expect.truthy(profile.Entitlements[claim.key])
		local view = ChallengeService.view(profile, 1, NOW + 14 * 86400, POOL)
		Expect.equal(#view, 4)
		Expect.truthy(view[1].expiresAt > NOW + 14 * 86400)
	end,

	["leaderboards: Custom never contributes"] = function()
		local custom = match("Custom", "m-custom-02")
		local profile = ProfileSchema.default()
		Expect.deepEqual(
			LeaderboardPolicy.contributions(custom, 1, grantsFor(custom), profile, NOW),
			{}
		)
	end,

	["leaderboards: Career, Casual and Ranked stay separate"] = function()
		local function boards(result: MatchResult.Result)
			local set: { [string]: boolean } = {}
			for _, write in
				LeaderboardPolicy.contributions(result, 1, grantsFor(result), placedProfile(), NOW)
			do
				set[write.boardId] = true
			end
			return set
		end
		local casual = boards(match("Casual", "m-casual-04"))
		Expect.truthy(casual.career_wins)
		Expect.truthy(casual.casual_wins)
		Expect.truthy(casual.casual_mode_wins)
		Expect.falsy(casual.ranked_wins)
		Expect.falsy(casual.ranked_rating)
		local ranked = boards(match("Ranked", "m-ranked-02"))
		Expect.truthy(ranked.career_wins)
		Expect.truthy(ranked.ranked_wins)
		Expect.truthy(ranked.ranked_rating)
		Expect.falsy(ranked.casual_wins)
	end,

	["leaderboards: Ranked boards are season-scoped and seasons never blend"] = function()
		local s1 = match("Ranked", "m-ranked-03")
		local s2 = MatchResult.freeze(
			Fixtures.result("Ranked", { Fixtures.entry(1, { score = 45 }), Fixtures.entry(2) }, {
				matchId = "m-ranked-04",
				seasonId = "S2",
			})
		)
		local function keysFor(result: MatchResult.Result, board: string): { string }
			local keys = {}
			for _, write in
				LeaderboardPolicy.contributions(
					result,
					1,
					grantsFor(result),
					ProfileSchema.default(),
					NOW
				)
			do
				if write.boardId == board then
					table.insert(keys, write.key)
				end
			end
			return keys
		end
		Expect.deepEqual(keysFor(s1, "ranked_wins"), { "lb:ranked_wins:season:S1" })
		Expect.deepEqual(keysFor(s2, "ranked_wins"), { "lb:ranked_wins:season:S2" })
		Expect.equal(
			LeaderboardPolicy.queryKey(
				{ boardId = "ranked_rating", window = "allTime", scope = "global" },
				NOW
			),
			nil
		)
		Expect.equal(
			LeaderboardPolicy.queryKey(
				{ boardId = "ranked_rating", window = "season", scope = "friends", seasonId = "S1" },
				NOW
			),
			"lb:ranked_rating:season:S1"
		)
		Expect.equal(
			LeaderboardPolicy.queryKey({
				boardId = "casual_mode_wins",
				window = "weekly",
				scope = "global",
				modeId = "keep_the_pumpkin",
			}, NOW),
			"lb:casual_mode_wins:keep_the_pumpkin:weekly:w" .. math.floor((20000 + 3) / 7)
		)
	end,

	["leaderboards: an abandon still updates the current rating but earns no other credit"] = function()
		local result = match("Ranked", "m-ranked-05", { score = 45, finished = false })
		local profile = placedProfile()
		MatchSettlement.settle(profile, result, 1, PLAYER, { mmrByUser = {} }, NOW)
		local writes = LeaderboardPolicy.contributions(result, 1, grantsFor(result), profile, NOW)
		Expect.equal(#writes, 1)
		Expect.equal(writes[1].boardId, "ranked_rating")
		Expect.equal(writes[1].aggregate, "set")
		Expect.equal(writes[1].value, profile.Ranked.MMR)
		-- Unranked (placements not done): the rating board is not written at all.
		local unplaced = ProfileSchema.default()
		Expect.equal(
			#LeaderboardPolicy.contributions(result, 1, grantsFor(result), unplaced, NOW),
			0
		)
	end,

	["forced drops are Werewolf-only; recoveries count for every monster (D-07)"] = function()
		local forcedDrop = 0
		for _, def in ChallengeCatalog.POOL do
			if def.event == "ForcedDrop" then
				forcedDrop += 1
				Expect.equal(def.monster, "werewolf", def.id)
				Expect.equal(def.class, "easyDaily", def.id)
			end
		end
		Expect.equal(forcedDrop, 1)
		local universal = ChallengeCatalog.define({
			id = "d_any_drop_2",
			class = "easyDaily",
			event = "ForcedDrop",
			target = 2,
		})
		Expect.truthy(
			table.find(
				ChallengeCatalog.validate({ universal }),
				"d_any_drop_2: forced drops need a monster that can force one"
			) ~= nil
		)

		local pool = {
			ChallengeCatalog.define({
				id = "d_werewolf_drop_2",
				class = "easyDaily",
				event = "ForcedDrop",
				target = 2,
				monster = "werewolf",
			}),
			ChallengeCatalog.define({
				id = "d_recover_1",
				class = "normalDaily",
				event = "Recover",
				target = 1,
			}),
		}
		local profile = ProfileSchema.default()
		local witch = match("Casual", "m-witch-01", {
			score = 45,
			possession = 45,
			monster = "witch",
			attack = "hex_gust",
			forcedDrops = 3,
			recoveries = 1,
		})
		Expect.deepEqual(
			ChallengeService.applyMatch(profile, 1, witch, grantsFor(witch), NOW, pool),
			{ "d_recover_1" },
			"a Witch's recovery counts; its forced drops do not"
		)
		Expect.equal(profile.Challenges.Daily.Progress.d_werewolf_drop_2, nil)
		local werewolf = match("Casual", "m-werewolf-01", {
			score = 45,
			possession = 45,
			forcedDrops = 2,
		})
		Expect.deepEqual(
			ChallengeService.applyMatch(profile, 1, werewolf, grantsFor(werewolf), NOW, pool),
			{ "d_werewolf_drop_2" }
		)
	end,
}
