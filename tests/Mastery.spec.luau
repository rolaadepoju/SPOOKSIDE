--!strict
-- Monster Mastery's ten candles (docs/architecture/ECONOMY.md §6): the threshold model and its
-- coherence with the attack bands, server authority and anti-farming in settlement (the monster
-- actually played, once per round, never for idlers, leavers, observers or Customs), persistence
-- across a reconnect, the separation from account XP, the postmatch payload, the pure view model
-- (UX/MasteryView) and the `/spk test-mastery` dev tools.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Server = game:GetService("ServerScriptService").Server
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)
local Fixtures = require(script.Parent.Fixtures)
local RecordStore = require(script.Parent.Fakes.RecordStore)

local Shared = ReplicatedStorage.Shared
local AttackEconomy = require(Shared.Economy.AttackEconomy)
local EconomyConfig = require(Shared.Economy.EconomyConfig)
local MasteryConfig = require(Shared.Economy.MasteryConfig)
local KeepThePumpkinResult = require(Shared.Match.KeepThePumpkinResult)
local MatchResult = require(Shared.Match.MatchResult)
local MatchRewards = require(Shared.Match.MatchRewards)
local ResultRoster = require(Shared.Match.ResultRoster)
local MonsterMastery = require(Shared.Meta.MonsterMastery)
local MatchSettlement = require(Shared.Profile.MatchSettlement)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local Progression = require(Shared.Profile.Progression)
local RewardLedger = require(Shared.Profile.RewardLedger)
local PossessionTracker = require(Shared.Pumpkin.PossessionTracker)
local HubViews = require(Shared.UX.HubViews)
local MasteryView = require(Shared.UX.MasteryView)
local PostmatchView = require(Shared.UX.PostmatchView)
local ResultsViews = require(Shared.UX.ResultsViews)
local UiLayout = require(Shared.UX.UiLayout)
local DevCommands = require(Server.Dev.DevCommands)
local DevMasteryProfile = require(Server.Profile.DevMasteryProfile)
local DevTestProfile = require(Server.Profile.DevTestProfile)
local ProfileService = require(Server.Profile.ProfileService)
local ProfileSession = require(Server.Profile.ProfileSession)

local PLAYER = { level = 8, graduated = true }
local PASS = { id = "bp_S1", seasonId = "S1", tiers = { { tier = 1, xp = 0 } } }
local LEVEL_XP = MasteryConfig.LEVEL_XP
local DEVELOPER = 1400765970

-- A finished, active Casual entry for `userId` playing `monster`, against one other player.
local function round(matchId: string, userId: number, monster: string, overrides: any?)
	local entry = Fixtures.entry(userId, { monster = monster, score = 40, possession = 40 })
	for key, value in overrides or {} do
		(entry :: any)[key] = value
	end
	return MatchResult.freeze(Fixtures.result("Casual", {
		entry,
		Fixtures.entry(userId + 1, { score = 10, possession = 10 }),
	}, { matchId = matchId }))
end

local function masteryXpOf(result: MatchResult.Result, userId: number): number
	local entry = MatchResult.entryFor(result, userId) :: MatchResult.Entry
	return MatchRewards.compute(result, entry, nil).masteryXp
end

local function xpOf(profile: ProfileSchema.Profile, monster: string): number?
	local track = profile.MonsterMastery[monster]
	return if track then track.XP else nil
end

local function withoutMastery(profile: any): any
	local clone = ProfileSession.copy(profile)
	clone.MonsterMastery = nil
	return clone
end

local function devDeps(lines: { string }, overrides: { [string]: any }?): DevMasteryProfile.Deps
	local value: any = {
		studio = false,
		gameId = DevTestProfile.UNIVERSE_ID,
		storeName = DevTestProfile.STORE_NAME,
		port = ProfileService.port(),
		log = function(line: string)
			table.insert(lines, line)
		end,
	}
	for key, override in overrides or {} do
		value[key] = override
	end
	return value
end

local function devSetup(monster: string?)
	ProfileService.resetForTests()
	local clock = Fakes.clock(10_000)
	local store = RecordStore.new()
	local harness = RecordStore.environment(store, clock)
	ProfileService.configure(harness.env)
	local seeded = Fixtures.onboarded(ProfileSchema.default())
	seeded.Loadout.Monster = monster or "witch"
	seeded.Progression = { Level = 6, XP = 40, LifetimeXP = 2400 }
	seeded.Wallet.Coins = 77
	seeded.MonsterMastery.ghost = { XP = 3600, Level = 5, Claimed = {} }
	store.seed(DEVELOPER, seeded)
	ProfileService.load(DEVELOPER)
	return store
end

return {
	-- The ten-candle model ------------------------------------------------------------------------
	["ten candles: one threshold each; candles lit = thresholds passed; level = candles + 1"] = function()
		Expect.equal(MasteryConfig.CANDLES, 10)
		Expect.equal(#LEVEL_XP, 10, "one cumulative threshold per candle")
		Expect.equal(MonsterMastery.CANDLES, 10)
		Expect.equal(MonsterMastery.MAX_LEVEL, 11, "levels 1..11 = candles 0..10")
		Expect.equal(MasteryConfig.STATUS.CANDLES, "LOCKED")
		Expect.equal(MasteryConfig.STATUS.LEVEL_XP, "BASELINE_CANDIDATE")
		Expect.equal(MonsterMastery.candlesFor(0), 0)
		Expect.equal(MonsterMastery.levelFor(0), 1)
		for candle = 1, 10 do
			local threshold = LEVEL_XP[candle]
			Expect.equal(MonsterMastery.thresholdFor(candle), threshold)
			Expect.equal(MonsterMastery.candlesFor(threshold - 1), candle - 1, "just short")
			Expect.equal(MonsterMastery.candlesFor(threshold), candle, "lit at its threshold")
			Expect.equal(MonsterMastery.levelFor(threshold), candle + 1)
			Expect.equal(MonsterMastery.candleForLevel(candle + 1), candle)
			Expect.equal(MonsterMastery.levelForCandles(candle), candle + 1)
			if candle > 1 then
				Expect.truthy(threshold > LEVEL_XP[candle - 1], "every candle costs more")
			end
		end
		Expect.equal(MonsterMastery.thresholdFor(0), 0)
		Expect.equal(MonsterMastery.thresholdFor(11), nil)
		Expect.equal(MonsterMastery.candlesFor(10 ^ 9), 10, "ten is the end of the track")
	end,

	["the economy keeps exactly ten candles and attack eligibility on lit candles"] = function()
		Expect.deepEqual(EconomyConfig.validate(), {})
		local function withMastery(overrides: { [string]: any }): { string }
			local mastery = table.clone(MasteryConfig) :: any
			for key, value in overrides do
				mastery[key] = value
			end
			local domains = table.clone(EconomyConfig.DOMAINS) :: any
			domains.MasteryConfig = mastery
			return EconomyConfig.validate(domains)
		end
		local nine =
			withMastery({ LEVEL_XP = { 500, 1250, 2250, 3500, 5000, 7500, 10500, 14500, 20000 } })
		Expect.truthy(
			table.find(nine, "MasteryConfig: LEVEL_XP needs exactly one threshold per candle")
		)
		local twelve = withMastery({ CANDLES = 12 })
		Expect.truthy(
			table.find(twelve, "MasteryConfig: every monster has 10 Mastery candles (LOCKED)")
		)
		local flat = withMastery({
			LEVEL_XP = { 500, 500, 2250, 3500, 5000, 7500, 10500, 14500, 20000, 28000 },
		})
		Expect.truthy(table.find(flat, "MasteryConfig: LEVEL_XP must increase"))
		local free = withMastery({
			LEVEL_XP = { 0, 1250, 2250, 3500, 5000, 7500, 10500, 14500, 20000, 28000 },
		})
		Expect.truthy(table.find(free, "MasteryConfig: the first candle must cost Mastery XP"))
		-- The future attack hook: which candle makes a sidegrade of each band eligible.
		Expect.equal(MonsterMastery.eligibilityCandle("early"), 3)
		Expect.equal(MonsterMastery.eligibilityCandle("mid"), 5)
		Expect.equal(MonsterMastery.eligibilityCandle("specialist"), 7)
		Expect.equal(MonsterMastery.eligibilityCandle("legendary"), nil)
		for name, band in AttackEconomy.BANDS do
			local candle = MonsterMastery.eligibilityCandle(name) :: number
			Expect.truthy(candle >= 1 and candle <= 10, name .. " sits on a real candle")
			local threshold = MonsterMastery.thresholdFor(candle) :: number
			Expect.truthy(MonsterMastery.levelFor(threshold) >= band.mastery, name .. " gate met")
			Expect.truthy(
				MonsterMastery.levelFor(threshold - 1) < band.mastery,
				name .. " not before"
			)
		end
		Expect.truthy(
			MonsterMastery.candleForLevel(AttackEconomy.MIN_MASTERY) >= 1,
			"never candle 0"
		)
	end,

	-- Server authority and anti-farming -------------------------------------------------------------
	["Mastery goes to the monster actually played that round, whatever the saved pick"] = function()
		local profile = ProfileSchema.default()
		profile.Loadout.Monster = "werewolf" -- the saved pick is not what was played
		local first = round("m-mastery-01", 7, "witch")
		local summary = MatchSettlement.settle(profile, first, 7, PLAYER, nil, 1)
		local mastery = summary.mastery :: MonsterMastery.MasteryResult
		Expect.equal(mastery.monster, "witch")
		Expect.equal(xpOf(profile, "witch"), masteryXpOf(first, 7))
		Expect.equal(mastery.xpBefore, 0)
		Expect.equal(mastery.xpAfter, masteryXpOf(first, 7))
		Expect.equal(xpOf(profile, "werewolf"), nil, "the saved pick earns nothing")
		Expect.equal(xpOf(profile, "ghost"), nil)
	end,

	["switching monsters between rounds never mixes Mastery XP"] = function()
		local profile = ProfileSchema.default()
		local plan = {
			{ "m-switch-01", "witch" },
			{ "m-switch-02", "ghost" },
			{ "m-switch-03", "witch" },
			{ "m-switch-04", "skeleton" },
		}
		local expected: { [string]: number } = {}
		for index, step in plan do
			local result = round(step[1], 7, step[2])
			MatchSettlement.settle(profile, result, 7, PLAYER, nil, index)
			expected[step[2]] = (expected[step[2]] or 0) + masteryXpOf(result, 7)
		end
		for monster, xp in expected do
			Expect.equal(xpOf(profile, monster), xp, monster .. " has only its own rounds")
		end
		Expect.equal(xpOf(profile, "werewolf"), nil, "never played: no track")
	end,

	["a round awards Mastery once: a replayed or retried settlement adds nothing"] = function()
		local profile = ProfileSchema.default()
		local result = round("m-once-01", 7, "ghost")
		local first = MatchSettlement.settle(profile, result, 7, PLAYER, nil, 1)
		local xp = xpOf(profile, "ghost")
		Expect.truthy(RewardLedger.has(profile, MatchSettlement.keys("m-once-01").progress))
		for attempt = 2, 4 do
			local again = MatchSettlement.settle(profile, result, 7, PLAYER, nil, attempt)
			Expect.truthy(again.alreadySettled)
			Expect.equal(again.mastery, nil, "no second grant")
			Expect.equal(xpOf(profile, "ghost"), xp)
			local view = ResultsViews.forPlayer(result, 7, "local", again)
			Expect.equal(view.mastery, nil, "a replay never shows a second candle moment")
		end
		Expect.truthy(first.mastery ~= nil)
	end,

	["no Mastery for AFK idlers, late joiners, leavers, Customs, aborted or graduated-Beginner rounds"] = function()
		-- Built the way the server builds it: roster + the gameplay tracker. Actor 1 plays; actor
		-- 2 is present the whole round and does nothing (AFK); 3 leaves early; 4 joins at the end;
		-- 5 also plays, so the round is contested (Match/Eligibility: two active finishers).
		local tracker = PossessionTracker.new()
		local config = { STEAL_WINDOW = 3, RECOVERY_IDLE = 4, CHARGED_THROW = 0.6 }
		PossessionTracker.gain(tracker, 1, 10, config)
		PossessionTracker.tick(tracker, 1)
		PossessionTracker.release(tracker, 60, "forcedDrop", 3, nil, config)
		PossessionTracker.gain(tracker, 5, 100, config)
		PossessionTracker.tick(tracker, 1)
		PossessionTracker.release(tracker, 150, "forcedDrop", 1, nil, config)
		local roster = {}
		for actor = 1, 5 do
			table.insert(roster, {
				userId = 900 + actor,
				actorId = actor,
				monster = "skeleton",
				attack = "rattle_apart",
				joinedAt = if actor == 4 then 230 else 0,
				leftAt = if actor == 3 then 70 else nil,
			})
		end
		local result = KeepThePumpkinResult.build({
			matchId = "m-afk-0001",
			matchType = "Casual",
			beginner = false,
			map = "crooked_suburb",
			startedAt = 0,
			endedAt = 240,
			completion = "timer",
			roster = roster,
			tracker = tracker,
		})
		local afk = MatchResult.entryFor(result, 902) :: MatchResult.Entry
		Expect.equal(afk.participation, "passive", "present all round, did nothing")
		local late = MatchResult.entryFor(result, 904) :: MatchResult.Entry
		Expect.equal(late.participation, "absent")
		for userId, earns in
			{ [901] = true, [902] = false, [903] = false, [904] = false, [905] = true }
		do
			local profile = ProfileSchema.default()
			local summary = MatchSettlement.settle(profile, result, userId, PLAYER, nil, 1)
			Expect.equal(summary.grants.mastery, earns, "user " .. userId)
			Expect.equal(xpOf(profile, "skeleton") ~= nil, earns, "user " .. userId)
		end
		-- Custom, aborted, and a graduated player in a Beginner round: nothing.
		local cases: { { any } } = {
			{ MatchResult.freeze(Fixtures.result("Custom", { Fixtures.entry(7) })), PLAYER },
			{
				MatchResult.freeze(
					Fixtures.result("Casual", { Fixtures.entry(7) }, { completion = "aborted" })
				),
				PLAYER,
			},
			{
				MatchResult.freeze(
					Fixtures.result("Casual", { Fixtures.entry(7) }, { beginner = true })
				),
				{ level = 6, graduated = true },
			},
		}
		for index, case in cases do
			local profile = ProfileSchema.default()
			local summary = MatchSettlement.settle(profile, case[1], 7, case[2], nil, 1)
			Expect.falsy(summary.grants.mastery, "case " .. index)
			Expect.equal(next(profile.MonsterMastery), nil, "case " .. index)
		end
	end,

	["observers and social players are never in a result, so they can never earn Mastery"] = function()
		-- A Hub plaza player who never enrolled is not on the roster at all; one who enrolled but
		-- never locked a monster in (monster "") is left out of the result.
		local members: { [number]: any } = {
			[31] = {
				userId = 31,
				actorId = 31,
				monster = "witch",
				attack = "hex_gust",
				joinedAt = 0,
			},
			[40] = { userId = 40, actorId = 40, monster = "", attack = "", joinedAt = 0 },
		}
		local entries = ResultRoster.collect(members, nil, 240, 240, function()
			return { monster = "witch", attack = "hex_gust" }
		end)
		Expect.equal(#entries, 1)
		Expect.equal(entries[1].userId, 31)
		local result = round("m-observer-01", 31, "witch")
		Expect.equal(MatchResult.entryFor(result, 40), nil)
		local view = ResultsViews.forPlayer(result, 40, "local", nil)
		Expect.equal(view.state, "notInMatch")
		Expect.equal(view.mastery, nil)
		Expect.errors(function()
			MatchSettlement.settle(ProfileSchema.default(), result, 40, PLAYER, nil, 1)
		end, "settlement refuses anyone not in the result")
	end,

	["a malformed result naming no catalog monster creates no stray Mastery track"] = function()
		local profile = ProfileSchema.default()
		for _, monster in { "not_a_monster", "coming_soon_5" } do
			local summary = MatchSettlement.settle(
				profile,
				round("m-stray-" .. monster, 7, monster),
				7,
				PLAYER,
				nil,
				1
			)
			Expect.falsy(summary.grants.mastery)
			Expect.equal(summary.mastery, nil)
			Expect.equal(profile.MonsterMastery[monster], nil)
		end
		Expect.truthy(profile.Progression.LifetimeXP > 0, "the rest of the round still settles")
	end,

	["Mastery persists across a reconnect (release, then a fresh load)"] = function()
		ProfileService.resetForTests()
		local clock = Fakes.clock(10_000)
		local store = RecordStore.new()
		local harness = RecordStore.environment(store, clock)
		ProfileService.configure(harness.env)
		harness.present[41] = true
		ProfileService.load(41)
		local result = round("m-reconnect-01", 41, "werewolf")
		local ok = ProfileService.port().update(41, function(profile)
			MatchSettlement.settle(profile, result, 41, PLAYER, nil, clock.now())
			return nil
		end)
		Expect.truthy(ok)
		local before = (ProfileService.get(41) :: ProfileSchema.Profile).MonsterMastery.werewolf.XP
		Expect.truthy(before > 0)
		ProfileService.release(41) -- leaves (saved and released)
		Expect.equal(ProfileService.status(41), nil)
		local again = ProfileService.load(41) -- rejoins
		Expect.equal(again.MonsterMastery.werewolf.XP, before)
		Expect.equal(again.MonsterMastery.werewolf.Level, MonsterMastery.levelFor(before))
		Expect.equal(MonsterMastery.snapshot(again).werewolf, before)
		-- The rejoined server replaying the same match still pays nothing more.
		MatchSettlement.settle(again, result, 41, PLAYER, nil, clock.now())
		Expect.equal(again.MonsterMastery.werewolf.XP, before)
		ProfileService.resetForTests()
	end,

	["Mastery XP is separate from account XP"] = function()
		local profile = ProfileSchema.default()
		local result = round("m-separate-01", 7, "ghost")
		local summary = MatchSettlement.settle(profile, result, 7, PLAYER, nil, 1)
		local rewards = summary.rewards :: MatchRewards.Breakdown
		Expect.equal(profile.Progression.LifetimeXP, rewards.xp, "account XP is the match XP")
		Expect.equal(xpOf(profile, "ghost"), rewards.masteryXp, "Mastery is its own pool")
		-- Lighting candles never moves the account, and levelling the account never moves Mastery.
		local progression = table.clone(profile.Progression)
		MonsterMastery.addXp(profile, "ghost", LEVEL_XP[10])
		Expect.deepEqual(profile.Progression, progression)
		local mastery = ProfileSession.copy(profile.MonsterMastery)
		profile.Progression.XP += 5000
		Progression.applyLevels(profile)
		Expect.deepEqual(profile.MonsterMastery, mastery)
	end,

	["the postmatch payload carries the monster played's Mastery before and after, from settlement"] = function()
		local profile = ProfileSchema.default()
		profile.MonsterMastery.witch = { XP = LEVEL_XP[3] - 5, Level = 3, Claimed = {} }
		local result = round("m-payload-01", 7, "witch")
		local summary = MatchSettlement.settle(profile, result, 7, PLAYER, nil, 1)
		local view = ResultsViews.forPlayer(result, 7, "local", summary)
		local added = masteryXpOf(result, 7)
		Expect.deepEqual(view.mastery, {
			monster = "witch",
			xpBefore = LEVEL_XP[3] - 5,
			xpAfter = LEVEL_XP[3] - 5 + added,
			added = added,
			candlesBefore = 2,
			candlesAfter = 3,
		})
		local account = view.account :: ResultsViews.AccountProgress
		Expect.equal(account.level, profile.Progression.Level)
		Expect.equal(account.xp, profile.Progression.XP)
		Expect.equal(account.xpToNext, Progression.xpToNext(profile.Progression.Level))
		Expect.equal(account.added, (summary.rewards :: any).xp)
		-- The Mastery line is what was added; no Pass XP line while no pass banks any.
		local kinds = {}
		for _, line in view.lines do
			kinds[line.kind] = line.amount
		end
		Expect.equal(kinds.mastery, added)
		Expect.equal(kinds.passXp, nil, "no Battle Pass running: no Pass XP shown")
		-- With a running pass the banked amount is shown (and only then).
		local passProfile = ProfileSchema.default()
		local passResult = round("m-payload-02", 7, "witch")
		local withPass =
			MatchSettlement.settle(passProfile, passResult, 7, PLAYER, nil, 1, { pass = PASS })
		local passLines = ResultsViews.forPlayer(passResult, 7, "local", withPass).lines
		Expect.equal(passLines[#passLines].kind, "passXp")
		Expect.equal(passLines[#passLines].amount, withPass.passXp)
		-- The moment the client plays comes only from that payload and this match id.
		local moment = MasteryView.postmatch(view, "m-payload-01") :: MasteryView.Moment
		Expect.deepEqual(moment.newlyLit, { 3 })
		Expect.equal(moment.line, "Candle 3 lit")
		Expect.falsy(moment.masteredNow)
		Expect.equal(moment.heading, "Witch Mastery")
		Expect.equal(moment.before.lit, 2)
		Expect.equal(moment.after.lit, 3)
		Expect.equal(MasteryView.postmatch(view, "m-other"), nil, "another match shows nothing")
		Expect.equal(
			MasteryView.postmatch(ResultsViews.forPlayer(result, 7, "relayed", nil), "m-payload-01"),
			nil
		)
		local accountView = PostmatchView.account(view, "m-payload-01") :: PostmatchView.Account
		Expect.equal(accountView.level, account.level)
		Expect.near(accountView.fraction, account.xp / account.xpToNext, 1e-9)
		Expect.equal(PostmatchView.account(view, "m-other"), nil)
	end,

	-- The pure view model ------------------------------------------------------------------------------
	["MasteryView: candles lit, the glowing candle's progress, total, milestones, mastered"] = function()
		local track = MasteryView.track("werewolf", 2570)
		Expect.equal(track.lit, 3)
		Expect.equal(track.current, 4)
		Expect.near(track.progress, (2570 - 2250) / (3500 - 2250), 1e-9)
		Expect.equal(track.toNext, 930)
		Expect.equal(track.litText, "3 of 10 candles lit")
		Expect.equal(track.nextText, "930 Mastery XP to candle 4")
		Expect.equal(track.totalText, "2,570 Mastery XP in all")
		Expect.equal(#track.candles, 10)
		Expect.equal(track.candles[3].state, "lit")
		Expect.equal(track.candles[4].state, "glow")
		Expect.near(track.candles[4].progress, track.progress, 1e-9)
		Expect.equal(track.candles[5].state, "unlit")
		Expect.truthy(track.candles[5].milestone and track.candles[10].milestone)
		Expect.falsy(track.candles[4].milestone)
		Expect.equal(track.milestoneLit, nil)
		Expect.falsy(track.mastered)
		local fresh = MasteryView.track("witch", 0)
		Expect.equal(fresh.litText, "No candles lit yet")
		Expect.equal(fresh.candles[1].state, "glow")
		Expect.equal(MasteryView.track("ghost", LEVEL_XP[5]).milestoneLit, 5)
		local done = MasteryView.track("skeleton", LEVEL_XP[10] + 999)
		Expect.truthy(done.mastered)
		Expect.equal(done.lit, 10)
		Expect.equal(done.current, nil)
		Expect.equal(done.progress, 1)
		Expect.equal(done.nextText, nil)
		Expect.equal(done.milestoneLit, 10)
		Expect.equal(done.litText, "All ten candles lit")
		-- Garbage in degrades to nothing lit, never an error or a negative.
		Expect.equal(MasteryView.track("ghost", -40).lit, 0)
		Expect.equal(MasteryView.track("ghost", 0 / 0).lit, 0)
	end,

	["the next candle names its real catalog reward; a mastered monster promises nothing"] = function()
		for candle = 0, 9 do
			local xp = MonsterMastery.thresholdFor(candle) or 0
			local track = MasteryView.track("werewolf", xp)
			Expect.equal(track.nextReward, MasteryView.rewardName("werewolf", candle + 1))
			Expect.truthy(track.nextReward, "candle " .. candle + 1 .. " has a reward")
		end
		Expect.equal(
			MasteryView.track("werewolf", MonsterMastery.thresholdFor(10) :: number).nextReward,
			nil
		)
		Expect.equal(MasteryView.rewardName("ghost", 9), "Ghost Mastery Ready Animation")
		Expect.truthy(string.find(MasteryView.rewardName("ghost", 10) :: string, " + ", 1, true))
		Expect.equal(MasteryView.rewardName("ghost", 11), nil)
	end,

	["the tenth candle in a match is the mastered moment"] = function()
		local moment = MasteryView.postmatch({
			matchId = "m-ten",
			state = "saved",
			official = true,
			mastery = {
				monster = "ghost",
				xpBefore = LEVEL_XP[10] - 40,
				xpAfter = LEVEL_XP[10] + 60,
				added = 100,
				candlesBefore = 9,
				candlesAfter = 10,
			},
		}, "m-ten") :: MasteryView.Moment
		Expect.truthy(moment.masteredNow)
		Expect.deepEqual(moment.newlyLit, { 10 })
		Expect.equal(moment.line, "Candle 10 lit")
		Expect.equal(moment.addedText, "+100 Mastery XP")
		Expect.equal(
			moment.unlockedText,
			"Unlocked: " .. (MasteryView.rewardName("ghost", 10) :: string)
		)
		local quiet = MasteryView.postmatch({
			matchId = "m-quiet",
			state = "saved",
			mastery = {
				monster = "ghost",
				xpBefore = 600,
				xpAfter = 700,
				added = 100,
				candlesBefore = 1,
				candlesAfter = 1,
			},
		}, "m-quiet") :: MasteryView.Moment
		Expect.deepEqual(quiet.newlyLit, {})
		Expect.equal(quiet.line, nil, "progress without a new candle: no line")
		Expect.equal(quiet.unlockedText, nil, "no new candle: nothing unlocked")
	end,

	["the candle-lit moment: full beats, and restrained under Reduced Motion and Reduced Flash"] = function()
		local function moment(before: number, after: number, from: number, to: number)
			return MasteryView.postmatch({
				matchId = "m-beats",
				state = "saved",
				mastery = {
					monster = "werewolf",
					xpBefore = before,
					xpAfter = after,
					added = after - before,
					candlesBefore = from,
					candlesAfter = to,
				},
			}, "m-beats") :: MasteryView.Moment
		end
		local function kinds(beats: { MasteryView.Beat }): { string }
			local out = {}
			for _, beat in beats do
				table.insert(out, beat.kind)
			end
			return out
		end
		local crossing = moment(LEVEL_XP[4] - 20, LEVEL_XP[4] + 80, 3, 4)
		local full = MasteryView.beats(crossing, false, true)
		Expect.deepEqual(kinds(full), { "warm", "spark", "flame", "halo", "react", "glow", "line" })
		for index = 2, #full do
			Expect.truthy(full[index].at >= full[index - 1].at, "in time order")
		end
		Expect.equal(full[1].candle, 4, "the glowing candle warms to its end")
		Expect.equal(full[#full - 1].candle, 5, "then the next candle starts to glow")
		local reduced = MasteryView.beats(crossing, true, true)
		Expect.deepEqual(kinds(reduced), { "warm", "flame", "halo", "glow", "line" })
		for _, beat in reduced do
			Expect.equal(beat.at, 0, "Reduced Motion: the final state and the line at once")
		end
		local noFlash = MasteryView.beats(crossing, false, false)
		Expect.deepEqual(kinds(noFlash), { "warm", "flame", "halo", "react", "glow", "line" })
		-- Candle 10: the ripple and the seal; restrained forms keep only the seal and the line.
		local tenth = moment(LEVEL_XP[10] - 10, LEVEL_XP[10] + 50, 9, 10)
		Expect.deepEqual(
			kinds(MasteryView.beats(tenth, false, true)),
			{ "warm", "spark", "flame", "halo", "react", "ripple", "line", "seal" }
		)
		Expect.deepEqual(
			kinds(MasteryView.beats(tenth, true, false)),
			{ "warm", "flame", "halo", "seal", "line" }
		)
		-- Progress without a new candle: only the warmth moves; no line, nothing lights.
		Expect.deepEqual(kinds(MasteryView.beats(moment(600, 700, 1, 1), false, true)), { "warm" })
	end,

	["account progress starts where the match started inside the level"] = function()
		local function account(xp: number, added: number, levelTo: number?)
			return PostmatchView.account({
				matchId = "m-acct",
				state = "saved",
				levelTo = levelTo,
				account = { level = 7, xp = xp, xpToNext = 1000, added = added },
			}, "m-acct") :: PostmatchView.Account
		end
		local steady = account(600, 200)
		Expect.near(steady.startFraction, 0.4, 1e-9)
		Expect.near(steady.fraction, 0.6, 1e-9)
		Expect.falsy(steady.levelUp)
		local up = account(50, 200, 7)
		Expect.truthy(up.levelUp)
		Expect.equal(up.startFraction, 0, "a level-up starts the new level empty")
		Expect.equal(up.levelText, "Level 7")
		Expect.equal(up.addedText, "+200 XP")
	end,

	["Monster Select pips and the Profile summary read only server data"] = function()
		Expect.equal(MasteryView.pips(nil, "witch"), nil, "nothing published yet: hidden")
		local data = { witch = LEVEL_XP[4], ghost = 0 }
		local pips = MasteryView.pips(data, "witch") :: MasteryView.Pips
		Expect.equal(pips.lit, 4)
		Expect.equal(pips.total, 10)
		Expect.equal((MasteryView.pips(data, "skeleton") :: MasteryView.Pips).lit, 0)
		local state = {
			mastery = {
				{ monster = "werewolf", xp = LEVEL_XP[10] },
				{ monster = "witch", xp = LEVEL_XP[2] },
				{ monster = "ghost", level = 4 }, -- an older view without XP: 3 candles
			},
		}
		local summary = MasteryView.summary(state)
		Expect.equal(summary.lit, 10 + 2 + 3)
		Expect.equal(summary.total, 100, "ten monsters x ten candles")
		local profile = HubViews.profile(state)
		local values = {}
		for _, stat in profile.mastery do
			values[stat.label] = stat.value
		end
		Expect.equal(values.Werewolf, "Mastered · 10 / 10")
		Expect.equal(values.Witch, "2 / 10 candles")
		Expect.equal(values.Ghost, "3 / 10 candles")
		Expect.equal(values["Candles lit"], "15 / 100")
		Expect.equal(MonsterMastery.snapshot(ProfileSchema.default()).werewolf, 0)
	end,

	["meaningful text keeps 13 pt on a phone's canvas fit"] = function()
		Expect.equal(UiLayout.readablePx(14, 1), 14, "desktop keeps the role size")
		Expect.equal(UiLayout.readablePx(14, 0.6), 22, "a phone raises it to 13 pt")
		Expect.truthy(UiLayout.readablePx(14, 0.6) * 0.6 >= UiLayout.MIN_TEXT_POINTS)
		Expect.equal(UiLayout.readablePx(40, 0.6), 40, "already large: unchanged")
	end,

	-- `/spk test-mastery` -----------------------------------------------------------------------
	["/spk test-mastery parses like the other dev commands: one word, no arguments"] = function()
		local advance = DevCommands.parse("/spk test-mastery") :: any
		Expect.equal(advance.kind, "mastery")
		Expect.equal(advance.action, "advance")
		Expect.equal((DevCommands.parse("/spk test-mastery-near") :: any).action, "near")
		Expect.equal((DevCommands.parse("/SPK TEST-MASTERY-RESET") :: any).action, "reset")
		Expect.equal((DevCommands.parse("/spk test-mastery 10") :: any).problem, "malformed")
		Expect.truthy(string.find(DevCommands.HELP, "/spk test-mastery", 1, true) ~= nil)
	end,

	["test-mastery is refused outside the dev universe, its dev store and the allow-list"] = function()
		local cases = {
			{
				overrides = { studio = true, storeName = "datastore:SpooksideProfiles/studio" },
				userId = DEVELOPER,
				code = "studioDurable",
			},
			{ overrides = { gameId = 0 }, userId = DEVELOPER, code = "wrongUniverse" },
			{
				overrides = { storeName = "datastore:SpooksideProfiles" },
				userId = DEVELOPER,
				code = "wrongStore",
			},
			{ overrides = {}, userId = 1, code = "notAllowListed" },
		}
		for _, case in cases do
			local calls, lines = {}, {}
			local overrides: any = table.clone(case.overrides)
			overrides.port = {
				get = function()
					table.insert(calls, "get")
					return ProfileSchema.default(), false
				end,
				update = function()
					table.insert(calls, "update")
					return true
				end,
				commit = function()
					table.insert(calls, "commit")
					return true
				end,
			}
			local result = DevMasteryProfile.run(devDeps(lines, overrides), case.userId, "advance")
			Expect.falsy(result.ok)
			Expect.equal(result.code, case.code)
			Expect.deepEqual(calls, {}, case.code .. ": the profile is never read or written")
		end
		Expect.equal(
			DevMasteryProfile.refusal(devDeps({}, { studio = true, storeName = "memory" }), 1),
			nil
		)
	end,

	["test-mastery lights exactly the next candle of the saved monster, Mastery only, saved"] = function()
		local store = devSetup("witch")
		local baseline = withoutMastery(ProfileService.get(DEVELOPER))
		local lines = {}
		for candle = 1, 10 do
			local result = DevMasteryProfile.run(devDeps(lines), DEVELOPER, "advance")
			Expect.truthy(result.ok)
			Expect.equal(result.code, "changed")
			Expect.equal(result.xpAfter, LEVEL_XP[candle])
			local stored = store.record(DEVELOPER).Data
			Expect.equal(stored.MonsterMastery.witch.XP, LEVEL_XP[candle], "durable")
			Expect.equal(stored.MonsterMastery.witch.Level, candle + 1)
		end
		local stored = store.record(DEVELOPER).Data
		Expect.deepEqual(withoutMastery(stored), baseline, "account, Coins and the rest untouched")
		Expect.equal(stored.MonsterMastery.ghost.XP, 3600, "another monster untouched")
		local mastered = DevMasteryProfile.run(devDeps(lines), DEVELOPER, "advance")
		Expect.truthy(mastered.ok)
		Expect.equal(mastered.code, "unchanged")
		Expect.equal(store.record(DEVELOPER).Data.MonsterMastery.witch.XP, LEVEL_XP[10])
		ProfileService.resetForTests()
	end,

	["test-mastery-near primes the next candle so one real match lights it; reset clears it"] = function()
		devSetup("skeleton")
		local lines = {}
		local near = DevMasteryProfile.run(devDeps(lines), DEVELOPER, "near")
		Expect.truthy(near.ok)
		Expect.equal(near.xpAfter, LEVEL_XP[1] - 1)
		local again = DevMasteryProfile.run(devDeps(lines), DEVELOPER, "near")
		Expect.equal(again.code, "unchanged", "already one short")
		local profile = ProfileService.get(DEVELOPER) :: ProfileSchema.Profile
		local result = round("m-near-01", DEVELOPER, "skeleton")
		local summary = MatchSettlement.settle(profile, result, DEVELOPER, PLAYER, nil, 1)
		local moment = MasteryView.postmatch(
			ResultsViews.forPlayer(result, DEVELOPER, "local", summary),
			"m-near-01"
		) :: MasteryView.Moment
		Expect.deepEqual(moment.newlyLit, { 1 }, "the next match lights exactly one candle")
		local reset = DevMasteryProfile.run(devDeps(lines), DEVELOPER, "reset")
		Expect.truthy(reset.ok)
		Expect.equal(reset.xpAfter, 0)
		Expect.equal(profile.MonsterMastery.skeleton.Level, 1)
		Expect.equal(profile.MonsterMastery.ghost.XP, 3600)
		ProfileService.resetForTests()
	end,

	["test-mastery needs a saved monster"] = function()
		devSetup("")
		local result = DevMasteryProfile.run(devDeps({}), DEVELOPER, "advance")
		Expect.falsy(result.ok)
		Expect.equal(result.code, "noMonster")
		ProfileService.resetForTests()
	end,

	["the Hub's mastery rows read the XP the server sends (Platform/HubState)"] = function()
		local third = MonsterMastery.thresholdFor(3) :: number
		-- HubState sends { monster, xp, level }: the XP decides, exactly as the snapshot would.
		local hub = { mastery = { { monster = "witch", xp = third + 5, level = 4 } } }
		local track = MasteryView.fromHub(hub, "witch")
		Expect.equal(track.xp, third + 5)
		Expect.equal(track.lit, 3)
		Expect.equal(track.lit, (MasteryView.fromData({ witch = third + 5 }, "witch") :: any).lit)
		-- An older view with only a level falls back to that level's threshold.
		Expect.equal(
			MasteryView.fromHub({ mastery = { { monster = "witch", level = 4 } } }, "witch").lit,
			3
		)
		-- A monster with no row, or no state, is a cold track.
		Expect.equal(MasteryView.fromHub(hub, "ghost").lit, 0)
		Expect.equal(MasteryView.fromHub(nil, "witch").lit, 0)
	end,
}
