--!strict
-- The First Knock (docs/tutorial/THE_FIRST_KNOCK.md): routing, the grandfather migration, the
-- one-time completion and its exactly-once reward, the first monster choice, the lessons against
-- the real gameplay rules (Pumpkin/LitFuse, Pumpkin/GrabArbiter, Modes/KeepThePumpkin), server
-- authority, transfer failure, softlock fallbacks, input prompts and the Router regression. The
-- numbered cases are the brief's required coverage, in its order.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Server = game:GetService("ServerScriptService").Server
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)
local Fixtures = require(script.Parent.Fixtures)
local RecordStore = require(script.Parent.Fakes.RecordStore)

local Shared = ReplicatedStorage.Shared
local AttackCatalog = require(Shared.Catalog.AttackCatalog)
local Loadout = require(Shared.Catalog.Loadout)
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)
local AttackUnlocks = require(Shared.Meta.AttackUnlocks)
local MonsterRoster = require(Shared.Meta.MonsterRoster)
local TutorialRewardConfig = require(Shared.Economy.TutorialRewardConfig)
local KeepThePumpkin = require(Shared.Modes.KeepThePumpkin)
local Onboarding = require(Shared.Onboarding.Onboarding)
local Intents = require(Shared.Platform.Intents)
local ProfileMigrations = require(Shared.Profile.ProfileMigrations)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local RewardLedger = require(Shared.Profile.RewardLedger)
local GrabArbiter = require(Shared.Pumpkin.GrabArbiter)
local LitFuse = require(Shared.Pumpkin.LitFuse)
local PlayerRouting = require(Shared.Routing.PlayerRouting)
local DashGate = require(Shared.Tutorial.DashGate)
local FirstKnockFlow = require(Shared.Tutorial.FirstKnockFlow)
local Layout = require(Shared.Tutorial.FirstKnockLayout)
local Observer = require(Shared.Tutorial.FirstKnockObserver)
local FirstKnockAudio = require(Shared.Tutorial.FirstKnockAudio)
local FirstKnockView = require(Shared.UX.FirstKnockView)
local InputGlyphs = require(Shared.UX.InputGlyphs)
local MotionPolicy = require(Shared.UX.MotionPolicy)
local UiLayout = require(Shared.UX.UiLayout)
local ArrivalRouter = require(Server.Platform.ArrivalRouter)
local PlatformRuntime = require(Server.Platform.PlatformRuntime)
local TeleportCoordinator = require(Server.Platform.TeleportCoordinator)
local DevCommands = require(Server.Dev.DevCommands)
local DevTutorialProfile = require(Server.Profile.DevTutorialProfile)
local ProfileService = require(Server.Profile.ProfileService)
local TutorialSessions = require(Server.Tutorial.TutorialSessions)

local TUTORIAL_PLACE = 104
local WELCOME = TutorialRewardConfig.WELCOME

local function router()
	return Fakes.platform({ role = "Router", placeId = 100, jobId = "job-router-1" })
end

local function tutorialPlace(options: { [string]: any }?)
	local opts = options or {}
	opts.role = "Tutorial"
	opts.placeId = TUTORIAL_PLACE
	opts.jobId = opts.jobId or "job-tutorial-1"
	return Fakes.platform(opts)
end

-- The server-observed lesson events up to (not including) `stop`, with `monster` picked.
local LESSONS: { { stage: string, event: string? } } = {
	{ stage = "ARRIVAL", event = "Arrived" },
	{ stage = "KNOCK", event = "Knocked" },
	{ stage = "DASH", event = "DashedThrough" },
	{ stage = "GRAB", event = "Grabbed" },
	{ stage = "THROW_QUICK", event = "QuickThrow" },
	{ stage = "THROW_HEAVY", event = "HeavyThrow" },
	{ stage = "LIT_FUSE", event = "FuseBurst" },
	{ stage = "MONSTER_CHOICE", event = nil }, -- the pick
	{ stage = "MONSTER_ATTACK", event = "AttackUsed" },
	{ stage = "FINAL_TEST", event = "BellRang" },
}

local function playTo(p: any, userId: number, stop: string, monster: string?)
	local session = TutorialSessions.get(p.server, userId)
		or (TutorialSessions.start(p.server, userId))
	assert(session, "a session starts for a first-timer")
	for _, lesson in LESSONS do
		if session.flow.stage == stop or lesson.stage == stop then
			break
		end
		if lesson.event then
			local data = if lesson.event == "BellRang" then { score = 14.2 } else nil
			local result = TutorialSessions.record(p.server, userId, lesson.event :: any, data)
			assert(result.accepted, lesson.event .. " accepted at " .. lesson.stage)
		else
			local reply = TutorialSessions.pick(p.server, userId, monster or "werewolf")
			assert(reply.ok, "the pick is accepted")
		end
	end
	return session
end

local function newcomer(p: any, userId: number, mutate: ((any) -> ())?)
	return p.joinNew(userId, mutate)
end

-- A profile as a v1 server saved it (before Onboarding existed).
local function legacyRecord(): { [string]: any }
	local raw: { [string]: any } = ProfileSchema.default() :: any
	raw.Onboarding = nil
	raw.Version = 1
	raw.Wallet.Coins = 345
	raw.Progression.Level = 3
	return raw
end

local function walletOf(profile: any): (number, number)
	return profile.Wallet.Coins, profile.Progression.LifetimeXP
end

return {
	-- Routing -------------------------------------------------------------------------------------

	["01 a new profile routes to the Tutorial, on a reserved server of its own"] = function()
		local p = router()
		newcomer(p, 1)
		local decision = ArrivalRouter.decide(p.ctx, 1, "Router")
		Expect.equal(decision.action, "teleport")
		Expect.equal(decision.purpose, "toTutorial")
		Expect.equal(decision.reason, "tutorialIncomplete")
		local target = decision.target :: any
		Expect.equal(target.placeId, TUTORIAL_PLACE)
		Expect.truthy(typeof(target.accessCode) == "string", "solo: a reserved server")
		local routed = PlatformRuntime.route(p.server, 1)
		Expect.equal(routed.action, "teleport")
		local call = p.ctx.teleport.calls[1]
		Expect.equal(call.target.placeId, TUTORIAL_PLACE)
		Expect.equal(call.data.purpose, "toTutorial")
	end,

	["02 a legacy existing profile is grandfathered complete"] = function()
		local loaded = ProfileMigrations.load(legacyRecord())
		local profile = loaded.profile
		Expect.equal(loaded.migratedFrom, 1)
		Expect.equal(profile.Version, ProfileSchema.VERSION)
		Expect.equal(profile.Onboarding.TutorialVersionCompleted, 1)
		Expect.truthy(profile.Onboarding.Grandfathered)
		Expect.truthy(Onboarding.isComplete(profile))
		local facts = PlayerRouting.factsFromProfile(profile, false, nil)
		Expect.equal(PlayerRouting.onJoin(facts).destination, "Beginner", "Level 3: Beginner")
	end,

	["03 the grandfather migration grants no tutorial reward"] = function()
		local profile = ProfileMigrations.load(legacyRecord()).profile
		Expect.equal(profile.Wallet.Coins, 345, "coins untouched")
		Expect.falsy(RewardLedger.has(profile, Onboarding.REWARD_KEY), "no ledger entry")
		Expect.truthy(Onboarding.rewardClaimed(profile), "marked claimed, so it never pays later")
		local coins, xp = walletOf(profile)
		local outcome = Onboarding.completeAndReward(profile, WELCOME, 50)
		Expect.falsy(outcome.rewardPaid)
		Expect.falsy(outcome.newlyCompleted)
		Expect.deepEqual({ walletOf(profile) }, { coins, xp })
	end,

	["04 completed Level 1-4 players route to Beginner"] = function()
		local p = router()
		p.join(1, function(profile)
			profile.Progression.Level = 1
		end)
		p.join(4, function(profile)
			profile.Progression.Level = 4
		end)
		for _, userId in { 1, 4 } do
			local decision = ArrivalRouter.decide(p.ctx, userId, "Router")
			Expect.equal(decision.purpose, "toBeginner", "Level " .. userId)
			Expect.equal((decision.target :: any).accessCode, nil, "Beginner is a public place")
		end
	end,

	["05 completed Level 5+ players route to the Hub"] = function()
		local p = router()
		p.join(5, function(profile)
			profile.Progression.Level = 5
		end)
		p.join(9, function(profile)
			profile.Progression.Level = 9
			profile.Beginner.Graduated = true
		end)
		Expect.equal(ArrivalRouter.decide(p.ctx, 5, "Router").purpose, "graduation")
		Expect.equal(ArrivalRouter.decide(p.ctx, 9, "Router").purpose, "toHub")
	end,

	["06 a completed player joining the Tutorial directly is routed away"] = function()
		local p = tutorialPlace()
		p.join(2, function(profile)
			profile.Progression.Level = 2
		end)
		p.join(7, function(profile)
			profile.Progression.Level = 7
			profile.Beginner.Graduated = true
		end)
		local beginner = ArrivalRouter.decide(p.ctx, 2, "Tutorial")
		Expect.equal(beginner.action, "teleport")
		Expect.equal(beginner.purpose, "toBeginner")
		Expect.equal(beginner.reason, "tutorialComplete")
		Expect.equal(ArrivalRouter.decide(p.ctx, 7, "Tutorial").purpose, "toHub")
		local session, why = TutorialSessions.start(p.server, 2)
		Expect.equal(session, nil)
		Expect.equal(why, "TUTORIAL_NOT_NEEDED")
		-- A first-timer on the same server stays to play it.
		newcomer(p, 3)
		local stay = ArrivalRouter.decide(p.ctx, 3, "Tutorial")
		Expect.equal(stay.action, "stay")
		Expect.equal(stay.reason, "tutorialIncomplete")
	end,

	-- One-time and no partial reward ---------------------------------------------------------------

	["07 The First Knock is one-time"] = function()
		local p = tutorialPlace()
		newcomer(p, 1)
		playTo(p, 1, "REWARD")
		Expect.equal(TutorialSessions.complete(p.server, 1), "committed")
		local profile = p.ctx.profiles.get(1)
		Expect.truthy(Onboarding.isComplete(profile))
		Expect.truthy(profile.Tutorial.Completed, "the Beginner basics are not taught again")
		TutorialSessions.forget(p.server, 1)
		local again, why = TutorialSessions.start(p.server, 1)
		Expect.equal(again, nil)
		Expect.equal(why, "TUTORIAL_NOT_NEEDED")
		Expect.equal(Onboarding.chooseFirstMonster(profile, "ghost").reason, "alreadyComplete")
		local facts = PlayerRouting.factsFromProfile(profile, false, nil)
		Expect.equal(PlayerRouting.onJoin(facts).destination, "Beginner")
	end,

	["08 quitting before completion means The First Knock again on the next login"] = function()
		local p = tutorialPlace()
		newcomer(p, 1)
		playTo(p, 1, "FINAL_TEST", "witch")
		p.ctx.players.leave(1)
		TutorialSessions.tick(p.server)
		Expect.equal(TutorialSessions.get(p.server, 1), nil, "the session ends with the player")
		local profile = p.ctx.profiles.get(1)
		Expect.equal(profile.Onboarding.TutorialVersionCompleted, 0)
		local facts = PlayerRouting.factsFromProfile(profile, false, nil)
		Expect.equal(PlayerRouting.onJoin(facts).destination, "Tutorial")
		p.ctx.players.join(1)
		local restarted = TutorialSessions.start(p.server, 1) :: any
		Expect.equal(restarted.flow.stage, "ARRIVAL", "a restart, not a resume")
	end,

	["09 no partial reward before completion"] = function()
		local p = tutorialPlace()
		local profile = newcomer(p, 1)
		local coins, xp = walletOf(profile)
		playTo(p, 1, "FINAL_TEST")
		Expect.equal(TutorialSessions.complete(p.server, 1), "none", "not before the final test")
		Expect.deepEqual({ walletOf(profile) }, { coins, xp })
		Expect.falsy(RewardLedger.has(profile, Onboarding.REWARD_KEY))
		Expect.equal(profile.Onboarding.TutorialRewardVersionClaimed, 0)
		Expect.equal(#p.ctx.push.sent, 0, "nothing shown")
	end,

	-- The first monster -----------------------------------------------------------------------------

	["10 the first monster choice validates against the live launch roster"] = function()
		local p = tutorialPlace()
		newcomer(p, 1)
		playTo(p, 1, "MONSTER_CHOICE")
		for _, bad in { "dragon", "coming_soon_5", "", string.rep("w", 65), 7, {} } :: { any } do
			local reply = TutorialSessions.pick(p.server, 1, bad)
			Expect.falsy(reply.ok, "refused: " .. tostring(bad))
		end
		Expect.equal(TutorialSessions.get(p.server, 1).flow.stage, "MONSTER_CHOICE")
		local profile = p.ctx.profiles.get(1)
		Expect.equal(
			Onboarding.chooseFirstMonster(profile, "coming_soon_5").reason,
			"monsterUnavailable"
		)
		Expect.truthy(TutorialSessions.pick(p.server, 1, "skeleton").ok)
	end,

	["11 the first monster becomes equipped"] = function()
		local p = tutorialPlace()
		newcomer(p, 1)
		playTo(p, 1, "MONSTER_ATTACK", "witch")
		local profile = p.ctx.profiles.get(1)
		local witch = MonsterCatalog.get("witch") :: any
		Expect.equal(profile.Loadout.Monster, "witch")
		Expect.equal(profile.Loadout.Attack, witch.starterAttack)
		Expect.equal(profile.Loadout.Skin, witch.defaultSkin)
		Expect.equal(profile.Onboarding.FirstMonsterChoice, "witch")
		Expect.equal(TutorialSessions.get(p.server, 1).flow.monster, "witch")
		Expect.equal(p.ctx.analytics.count("loadout_saved"), 1)
	end,

	["12 the first choice is the starter: the only launch monster owned after the tutorial"] = function()
		local p = tutorialPlace()
		newcomer(p, 1)
		playTo(p, 1, "MONSTER_ATTACK", "ghost")
		local profile = p.ctx.profiles.get(1)
		local ownership = AttackUnlocks.ownership(profile)
		for _, def in MonsterCatalog.playable() do
			local loadout = Loadout.defaultFor(def.id) :: any
			Expect.truthy(loadout, def.id)
			Expect.equal(
				Loadout.check(loadout, ownership),
				if def.id == "ghost" then nil else "monsterNotOwned",
				def.id
			)
		end
		Expect.equal(profile.Roster.Unlocked.ghost, "starter")
		-- The others unlock by level (Meta/MonsterRoster), never through the tutorial.
		Expect.equal(MonsterRoster.unlockLevel(profile, "witch"), 2)
	end,

	-- The attack lesson, per monster (abAt: activation, never a hit) ------------------------------

	["13 Werewolf attack use progresses"] = function()
		for _, monster in { "werewolf" } do
			local p = tutorialPlace()
			newcomer(p, 1)
			playTo(p, 1, "MONSTER_ATTACK", monster)
			Expect.equal(Observer.attack("MONSTER_ATTACK", 20, 20), nil, "no new activation")
			local event = Observer.attack("MONSTER_ATTACK", 31.5, 20) :: any
			Expect.equal(event, "AttackUsed")
			Expect.truthy(TutorialSessions.record(p.server, 1, event).advanced)
			Expect.equal(TutorialSessions.get(p.server, 1).flow.stage, "FINAL_TEST")
		end
	end,

	["14 Witch attack use progresses"] = function()
		local p = tutorialPlace()
		newcomer(p, 1)
		playTo(p, 1, "MONSTER_ATTACK", "witch")
		local event = Observer.attack("MONSTER_ATTACK", 8, 0) :: any
		Expect.truthy(TutorialSessions.record(p.server, 1, event).advanced)
	end,

	["15 Ghost Phase Glide progresses without any AttackHit"] = function()
		local p = tutorialPlace()
		newcomer(p, 1)
		playTo(p, 1, "MONSTER_ATTACK", "ghost")
		Expect.equal(FirstKnockFlow.COMPLETES.MONSTER_ATTACK, "AttackUsed", "activation, not a hit")
		-- Only the activation time is read; no hit, target or victim exists anywhere in the event.
		local event = Observer.attack("MONSTER_ATTACK", 12, 0) :: any
		local result = TutorialSessions.record(p.server, 1, event, nil)
		Expect.truthy(result.advanced)
		local ghost = MonsterCatalog.get("ghost") :: any
		Expect.equal(ghost.starterAttack, "phase_glide")
		Expect.truthy(AttackCatalog.get("phase_glide"))
	end,

	["16 Skeleton attack use progresses"] = function()
		local p = tutorialPlace()
		newcomer(p, 1)
		playTo(p, 1, "MONSTER_ATTACK", "skeleton")
		local event = Observer.attack("MONSTER_ATTACK", 3, 1) :: any
		Expect.truthy(TutorialSessions.record(p.server, 1, event).advanced)
		Expect.equal(Observer.attack("FINAL_TEST", 99, 1), nil, "only in the lesson")
	end,

	-- The pumpkin lessons against the real gameplay rules -------------------------------------------

	["17 Grab uses the real interaction (GrabArbiter and the locked pumpkin)"] = function()
		local request = {
			now = 10,
			hasObjective = true,
			held = false,
			closed = true, -- the tutorial keeps the pumpkin locked outside its lessons
			noGrabUntil = 0,
			lockoutUntil = 0,
			canAct = true,
			distance = 3,
			range = KeepThePumpkin.GRAB_RANGE,
		}
		Expect.truthy(GrabArbiter.denial(request), "a locked pumpkin cannot be grabbed")
		request.closed = false
		Expect.equal(GrabArbiter.denial(request), nil, "unlocked in the lesson: the real grab")
		request.distance = KeepThePumpkin.GRAB_RANGE + 1
		Expect.equal(GrabArbiter.denial(request), "out of range")
		Expect.equal(Observer.grab("GRAB", 1, 1), "Grabbed")
		Expect.equal(
			Observer.grab("GRAB", -9101, 1),
			nil,
			"a display monster's hold is not the runner's"
		)
		Expect.equal(Observer.grab("DASH", 1, 1), nil)
	end,

	["18 throws use the real throw system's charge"] = function()
		-- The simulation's charge: clamp(held / THROW_CHARGE_TIME, 0, 1) (Gameplay/Objective).
		local function charge(held: number): number
			return math.clamp(held / KeepThePumpkin.THROW_CHARGE_TIME, 0, 1)
		end
		Expect.equal(Observer.throw(1, 1, charge(0.1)), "QuickThrow")
		Expect.equal(Observer.throw(1, 1, charge(KeepThePumpkin.THROW_CHARGE_TIME)), "HeavyThrow")
		Expect.equal(Observer.throw(1, 1, KeepThePumpkin.CHARGED_THROW), "HeavyThrow")
		Expect.equal(Observer.throw(2, 1, 1), nil, "someone else's throw")
		-- A heavy throw in the quick lesson is a near miss; three of them are accepted.
		local p = tutorialPlace()
		newcomer(p, 1)
		local session = playTo(p, 1, "THROW_QUICK")
		for attempt = 1, FirstKnockFlow.MISSES_TO_ACCEPT do
			TutorialSessions.record(p.server, 1, "HeavyThrow")
			local expected = if attempt < FirstKnockFlow.MISSES_TO_ACCEPT
				then "THROW_QUICK"
				else "THROW_HEAVY"
			Expect.equal(session.flow.stage, expected, "attempt " .. attempt)
		end
	end,

	["19 the Lit Fuse lesson uses the actual Lit Fuse"] = function()
		local fuse = LitFuse.new()
		local config = KeepThePumpkin :: any
		LitFuse.setHolder(fuse, 1, 0, config)
		local stages = {}
		local burst = false
		local held = 0
		while not burst and held < config.FUSE_TIME + 1 do
			burst = LitFuse.advance(fuse, 0.1, 1, config)
			held += 0.1
			local stage = LitFuse.stage(LitFuse.fraction(fuse, config))
			if stage > 0 and stages[#stages] ~= stage then
				table.insert(stages, stage)
			end
		end
		Expect.truthy(burst, "the real fuse bursts")
		Expect.near(held, config.FUSE_TIME, 0.15, "after FUSE_TIME held")
		Expect.deepEqual(stages, { 1, 2, 3 }, "LIT, HOT, about to pop: stages, never a number")
		Expect.equal(Observer.burst("LIT_FUSE"), "FuseBurst")
		Expect.equal(Observer.burst("FINAL_TEST"), nil)
		local p = tutorialPlace()
		newcomer(p, 1)
		playTo(p, 1, "LIT_FUSE")
		Expect.truthy(FirstKnockFlow.rulesActive(TutorialSessions.get(p.server, 1).flow))
		Expect.truthy(TutorialSessions.record(p.server, 1, "FuseBurst").advanced)
	end,

	["20 the final test is timer-based Keep with no score cap"] = function()
		Expect.equal((KeepThePumpkin :: any).SCORE_TARGET, nil, "Keep has no score target")
		Expect.truthy(Observer.FINAL_SECONDS >= 30 and Observer.FINAL_SECONDS <= 45)
		Expect.falsy(Observer.finalEnds(40, 0), "no clock: not over")
		Expect.falsy(Observer.finalEnds(40, 60), "a huge score never ends it early: only time does")
		Expect.truthy(Observer.finalEnds(60, 60))
		Expect.equal(Observer.finalScore({ [1] = 9999 }, 1), 9999, "no cap on the real score")
		local p = tutorialPlace()
		newcomer(p, 1)
		local session = playTo(p, 1, "FINAL_TEST")
		local noScore = TutorialSessions.record(p.server, 1, "BellRang", { score = 0 })
		Expect.equal(noScore.reason, "noScore", "nothing held: it runs again")
		Expect.equal(session.flow.stage, "FINAL_TEST")
		Expect.truthy(Observer.finalStarts(false, 10, 9), "the rerun starts after its delay")
		Expect.truthy(TutorialSessions.record(p.server, 1, "BellRang", { score = 0.4 }).advanced)
		Expect.equal(session.flow.stage, "REWARD")
	end,

	-- Authority and the exactly-once reward ---------------------------------------------------------

	["21 completion is server-authoritative"] = function()
		local p = tutorialPlace()
		newcomer(p, 1)
		local session = playTo(p, 1, "MONSTER_CHOICE")
		for _, event in { "MonsterChosen", "RewardCommitted", "GateOpened" } do
			local result = TutorialSessions.record(p.server, 1, event :: any)
			Expect.equal(result.reason, "notObservable", event .. " is the server's own")
		end
		Expect.equal(session.flow.stage, "MONSTER_CHOICE")
		Expect.equal(Intents.parse("tutorial.complete", {}), nil, "no completion intent exists")
		local leave = p.request(1, "tutorial.leave", {})
		Expect.equal(leave.code, "NOT_AVAILABLE_HERE", "cannot leave before completion")
		Expect.equal(TutorialSessions.complete(p.server, 1), "none")
	end,

	["22 the welcome reward is paid exactly once"] = function()
		local p = tutorialPlace()
		local profile = newcomer(p, 1)
		local coins, xp = walletOf(profile)
		playTo(p, 1, "REWARD")
		Expect.equal(TutorialSessions.complete(p.server, 1), "committed")
		Expect.equal(profile.Wallet.Coins, coins + (WELCOME.coins :: number))
		Expect.equal(profile.Progression.LifetimeXP, xp + (WELCOME.xp :: number))
		Expect.truthy(RewardLedger.has(profile, "tutorial:v1"))
		Expect.equal(profile.Onboarding.TutorialRewardVersionClaimed, 1)
		local push = p.ctx.push.last(1, "tutorialReward")
		Expect.truthy(push and push.paid, "shown after the commit")
		for _ = 1, 3 do
			TutorialSessions.complete(p.server, 1)
			TutorialSessions.tick(p.server)
		end
		Expect.equal(profile.Wallet.Coins, coins + (WELCOME.coins :: number), "once")
		Expect.equal(p.ctx.analytics.count("tutorial_complete"), 1)
		Expect.equal(TutorialSessions.get(p.server, 1).flow.stage, "GATE_OPEN")
	end,

	["23 repeated completion requests cannot duplicate the reward"] = function()
		local p = tutorialPlace()
		local profile = newcomer(p, 1)
		playTo(p, 1, "REWARD")
		TutorialSessions.complete(p.server, 1)
		local paid = profile.Wallet.Coins
		for _ = 1, 6 do
			p.ctx.clock.advance(5)
			p.request(1, "tutorial.pickMonster", { monster = "witch" })
			p.request(1, "tutorial.leave", {})
			TutorialSessions.complete(p.server, 1)
		end
		Expect.equal(profile.Wallet.Coins, paid)
		Expect.equal(profile.Loadout.Monster, "werewolf", "no re-pick after completion")
	end,

	["24 a reconnect after the reward, before the teleport, never pays again"] = function()
		local p = tutorialPlace()
		local profile = newcomer(p, 1)
		playTo(p, 1, "REWARD")
		TutorialSessions.complete(p.server, 1)
		local paid = profile.Wallet.Coins
		p.ctx.players.leave(1)
		TutorialSessions.tick(p.server)
		p.ctx.players.join(1)
		local decision = ArrivalRouter.decide(p.ctx, 1, "Tutorial")
		Expect.equal(decision.purpose, "toBeginner", "routed on, not replayed")
		Expect.equal(TutorialSessions.start(p.server, 1), nil)
		Expect.falsy(Onboarding.completeAndReward(profile, WELCOME, 99).rewardPaid)
		Expect.equal(profile.Wallet.Coins, paid)
	end,

	["25 a teleport failure keeps the completion"] = function()
		local p = tutorialPlace()
		local profile = newcomer(p, 1)
		playTo(p, 1, "REWARD")
		TutorialSessions.complete(p.server, 1)
		p.ctx.teleport.fail = true
		local decision = TutorialSessions.openGate(p.server, 1)
		Expect.equal(decision.action, "stay")
		local session = TutorialSessions.get(p.server, 1) :: any
		Expect.equal(session.transfer, "failed")
		Expect.equal(session.flow.stage, "COMPLETE")
		Expect.truthy(Onboarding.isComplete(profile))
		Expect.equal(TutorialSessions.view(p.server, 1).transfer, "failed", "Try again shows")
		p.ctx.teleport.fail = false
		p.ctx.clock.advance(5)
		local retry = p.request(1, "tutorial.leave", {})
		Expect.truthy(retry.ok, "Try again")
		Expect.equal(session.transfer, "sending")
		Expect.equal(profile.Wallet.Coins, WELCOME.coins :: number, "still paid once")
	end,

	["26 the next join after a transfer failure routes to Beginner"] = function()
		local p = tutorialPlace()
		newcomer(p, 1)
		playTo(p, 1, "REWARD")
		TutorialSessions.complete(p.server, 1)
		p.ctx.teleport.fail = true
		TutorialSessions.openGate(p.server, 1)
		local r = router()
		r.ctx.profiles.loaded[1] = p.ctx.profiles.get(1)
		r.ctx.players.join(1)
		Expect.equal(ArrivalRouter.decide(r.ctx, 1, "Router").purpose, "toBeginner")
	end,

	["27 the reward version is durable"] = function()
		ProfileService.resetForTests()
		local clock = Fakes.clock(10_000)
		local store = RecordStore.new()
		local harness = RecordStore.environment(store, clock)
		ProfileService.configure(harness.env)
		harness.present[31] = true
		local profile = ProfileService.load(31)
		local outcome = Onboarding.completeAndReward(profile, WELCOME, 10_000)
		Expect.truthy(outcome.rewardPaid)
		Expect.truthy(ProfileService.commit(31))
		local saved = store.record(31).Data
		Expect.equal(saved.Onboarding.TutorialRewardVersionClaimed, 1)
		Expect.truthy(saved.Entitlements["tutorial:v1"], "the ledger key is saved")
		ProfileService.release(31)
		local again = ProfileService.load(31)
		Expect.equal(again.Onboarding.TutorialRewardVersionClaimed, 1)
		Expect.falsy(Onboarding.completeAndReward(again, WELCOME, 10_001).rewardPaid)
		ProfileService.release(31)
		ProfileService.resetForTests()
	end,

	["28 the Tutorial version is durable"] = function()
		ProfileService.resetForTests()
		local clock = Fakes.clock(10_000)
		local store = RecordStore.new()
		local harness = RecordStore.environment(store, clock)
		ProfileService.configure(harness.env)
		harness.present[32] = true
		local profile = ProfileService.load(32)
		Expect.equal(profile.Onboarding.TutorialVersionCompleted, 0, "a new player")
		Onboarding.completeAndReward(profile, WELCOME, 10_000)
		ProfileService.release(32)
		Expect.equal(store.record(32).Data.Onboarding.TutorialVersionCompleted, 1)
		local again = ProfileService.load(32)
		Expect.truthy(Onboarding.isComplete(again))
		ProfileService.release(32)
		ProfileService.resetForTests()
	end,

	["29 a malformed client request cannot skip a stage"] = function()
		local p = tutorialPlace()
		newcomer(p, 1)
		local session = playTo(p, 1, "KNOCK")
		for _, payload in
			{
				{ monster = 5 },
				{},
				{ monster = string.rep("x", 200) },
				{ monster = "witch", stage = "COMPLETE" },
			} :: { any }
		do
			Expect.equal(p.request(1, "tutorial.pickMonster", payload).code, "REQUEST_INVALID")
		end
		for _, intent in { "tutorial.complete", "tutorial.record", "tutorial.reward" } do
			Expect.equal(p.request(1, intent, {}).code, "REQUEST_INVALID", intent)
		end
		-- The Beginner tutorial's own requests do nothing here.
		for _, intent in { "tutorial.skip", "tutorial.introSeen" } do
			p.ctx.clock.advance(5)
			Expect.equal(p.request(1, intent, {}).code, "NOT_AVAILABLE_HERE", intent)
		end
		p.ctx.clock.advance(5)
		local early = p.request(1, "tutorial.pickMonster", { monster = "witch" })
		Expect.equal(early.code, "NOT_AVAILABLE_HERE", "a valid pick, but not at this stage")
		Expect.equal(session.flow.stage, "KNOCK", "nothing moved")
		-- The tutorial's intents work only on a Tutorial place.
		local hub = Fakes.platform()
		hub.joinNew(1)
		Expect.equal(
			hub.request(1, "tutorial.pickMonster", { monster = "witch" }).code,
			"NOT_AVAILABLE_HERE"
		)
	end,

	["30 Reset Character cannot duplicate the reward"] = function()
		for _, stage in { "REWARD", "GATE_OPEN", "COMPLETE" } do
			local flow = FirstKnockFlow.new(0)
			flow.stage = stage :: any
			Expect.truthy(FirstKnockFlow.resetLocked(flow), stage .. ": Reset is off")
			local checkpoint = Layout.checkpoint(stage)
			Expect.equal(checkpoint.z, Layout.EXIT_CHECKPOINT.z, "and a respawn lands at the gate")
		end
		local p = tutorialPlace()
		local profile = newcomer(p, 1)
		playTo(p, 1, "REWARD")
		TutorialSessions.complete(p.server, 1)
		local paid = profile.Wallet.Coins
		-- A respawn changes nothing in the session; the completion only replays as a no-op.
		TutorialSessions.complete(p.server, 1)
		TutorialSessions.tick(p.server)
		Expect.equal(profile.Wallet.Coins, paid)
	end,

	-- Fail-safes ------------------------------------------------------------------------------------

	["31 an out-of-reach pumpkin recovers"] = function()
		Expect.truthy(Layout.OUT_OF_BOUNDS_DEPTH > 0, "a fallen pumpkin goes home (Objective)")
		Expect.truthy(KeepThePumpkin.LOOSE_RESPAWN_TIME > 0, "a stranded one too")
		-- The leash reaches past every station the pumpkin plays in, never across the world.
		local yard = Layout.YARD.radius
		local arena = Layout.ARENA.radius
		Expect.truthy(Layout.PUMPKIN_LEASH > yard + 4 and Layout.PUMPKIN_LEASH > arena + 4)
		Expect.truthy(Layout.PUMPKIN_LEASH < 60)
		Expect.equal(Layout.pumpkinHome("FINAL_TEST").z, Layout.ARENA.center.z)
		Expect.equal(Layout.pumpkinHome("GRAB").z, Layout.PUMPKIN_HOME.z)
	end,

	["a runner thrown out of the stage's play area goes back to its checkpoint"] = function()
		local function at(x: number, z: number): Layout.Point
			return { x = x, y = 0, z = z }
		end
		-- Every checkpoint lies inside its stage's play area, and so does the pumpkin's home
		-- wherever the pumpkin is played with.
		for _, stage in FirstKnockFlow.STAGES do
			Expect.truthy(
				Layout.inPlayArea(stage, Layout.checkpoint(stage)),
				stage .. " checkpoint"
			)
			if Layout.pumpkinLesson(stage) or stage == "FINAL_TEST" then
				Expect.truthy(
					Layout.inPlayArea(stage, Layout.pumpkinHome(stage)),
					stage .. " pumpkin"
				)
			end
		end
		-- The yard lessons: the yard, the alley and the lane behind are fine; over the fence is not.
		local yard = Layout.YARD.center
		Expect.truthy(Layout.inPlayArea("LIT_FUSE", at(yard.x + Layout.YARD.radius, yard.z)))
		Expect.truthy(Layout.inPlayArea("LIT_FUSE", at(0, Layout.DASH_GATE.z)))
		Expect.falsy(Layout.inPlayArea("LIT_FUSE", at(yard.x + Layout.YARD.radius + 8, yard.z)))
		Expect.falsy(Layout.inPlayArea("LIT_FUSE", at(14, -60)), "behind the alley's houses")
		Expect.falsy(Layout.inPlayArea("LIT_FUSE", at(0, -125)), "the hall before its gate opens")
		Expect.truthy(Layout.inPlayArea("MONSTER_CHOICE", at(0, -125)))
		Expect.falsy(Layout.inPlayArea("KNOCK", at(0, Layout.DASH_GATE.z)), "the door is shut")
		Expect.truthy(Layout.inPlayArea("DASH", at(0, Layout.DASH_GATE.z)))
		-- The ring during the final test, the town gate only after the reward.
		local ring = Layout.ARENA.center
		Expect.truthy(Layout.inPlayArea("FINAL_TEST", at(ring.x - Layout.ARENA.radius, ring.z)))
		Expect.falsy(Layout.inPlayArea("FINAL_TEST", at(ring.x - Layout.ARENA.radius - 8, ring.z)))
		Expect.falsy(Layout.inPlayArea("FINAL_TEST", at(0, Layout.EXIT_GATE.z - 4)))
		Expect.truthy(Layout.inPlayArea("GATE_OPEN", at(0, Layout.EXIT_GATE.z - 4)))
		-- A short grace, then the return; coming back in clears it.
		local out = at(yard.x + Layout.YARD.radius + 10, yard.z)
		local since, now = Observer.leftArea("LIT_FUSE", out, nil, 10)
		Expect.equal(since, 10)
		Expect.falsy(now)
		since, now = Observer.leftArea("LIT_FUSE", out, since, 10 + Layout.OUT_OF_AREA_GRACE / 2)
		Expect.equal(since, 10)
		Expect.falsy(now)
		since, now = Observer.leftArea("LIT_FUSE", out, since, 10.01 + Layout.OUT_OF_AREA_GRACE)
		Expect.equal(since, nil)
		Expect.truthy(now, "returned to the checkpoint")
		since, now = Observer.leftArea("LIT_FUSE", Layout.PUMPKIN_HOME, 10, 50)
		Expect.equal(since, nil)
		Expect.falsy(now, "inside again: nothing happens")
		-- The bounds outgrow a burst launch (HEAVY_VERTICAL 40 at Roblox gravity rises ~4 studs).
		Expect.truthy(Layout.WALL_HEIGHT >= 40)
		Expect.truthy(Layout.RING_WALL_THICKNESS >= 2)
	end,

	["the yard lessons outline the loose pumpkin; the arrival waits for the street"] = function()
		for _, stage in { "GRAB", "THROW_QUICK", "THROW_HEAVY", "LIT_FUSE" } do
			Expect.truthy(Layout.pumpkinLesson(stage), stage)
		end
		for _, stage in { "ARRIVAL", "KNOCK", "DASH", "MONSTER_CHOICE", "FINAL_TEST", "REWARD" } do
			Expect.falsy(Layout.pumpkinLesson(stage), stage)
		end
		Expect.falsy(Layout.pumpkinLesson(nil))
		-- The arrival veil: held until the map and every anchor are here, never past the cap.
		Expect.falsy(Layout.arrivalReady(0, nil, 0), "no map yet")
		Expect.falsy(Layout.arrivalReady(3, 8, 1), "the street is still streaming")
		Expect.truthy(Layout.arrivalReady(8, 8, 1))
		Expect.truthy(Layout.arrivalReady(0, 0, 0), "a map without kits has no anchors")
		Expect.truthy(Layout.arrivalReady(0, nil, Layout.ARRIVAL_VEIL_MAX), "capped")
		Expect.truthy(Layout.arrivalReady(2, 8, Layout.ARRIVAL_VEIL_MAX), "capped")
		Expect.truthy(Layout.ARRIVAL_VEIL_MAX <= 8, "a veil, never a loading screen")
	end,

	["32 every stage has a softlock recovery"] = function()
		-- Dash: the gate slows after each failed try, then gives up and stays open.
		local gate = DashGate.new(0)
		local t = 0
		local shuts = 0
		while gate.phase ~= "held" and t < 60 do
			local event =
				DashGate.step(gate, t, if gate.phase == "open" and gate.armed then 5 else 20)
			if event == "shut" then
				shuts += 1
			end
			t += 0.05
		end
		Expect.equal(gate.phase, "held")
		Expect.equal(shuts, DashGate.GIVE_UP_AFTER)
		Expect.truthy(DashGate.closeTime(1) > DashGate.closeTime(0), "each try is slower")
		Expect.equal(DashGate.step(gate, t, -1), "passed")
		-- A failed commit is retried every tick until it is durable.
		local p = tutorialPlace()
		local profile = newcomer(p, 1)
		playTo(p, 1, "REWARD")
		p.ctx.profiles.commitFails = true
		Expect.equal(TutorialSessions.complete(p.server, 1), "saving")
		TutorialSessions.tick(p.server)
		Expect.equal(TutorialSessions.get(p.server, 1).completion, "saving")
		p.ctx.profiles.commitFails = false
		TutorialSessions.tick(p.server)
		Expect.equal(TutorialSessions.get(p.server, 1).completion, "committed")
		Expect.equal(profile.Wallet.Coins, WELCOME.coins :: number, "the retry paid nothing extra")
		-- Arrival never waits on a camera metric.
		Expect.truthy(Observer.arrived(0, Layout.ARRIVED_SECONDS))
	end,

	-- Presentation contracts ------------------------------------------------------------------------

	["33 input prompts use the actual input mode"] = function()
		local near = FirstKnockView.prompt({
			stage = "KNOCK",
			carrying = false,
			fuse = 0,
			nearDoor = true,
			knocked = false,
		}) :: any
		Expect.equal(near.action, "GrabThrow")
		Expect.equal(InputGlyphs.forAction("GrabThrow", "keyboard").label, "E")
		Expect.equal(InputGlyphs.forAction("GrabThrow", "gamepad").keyCode, "ButtonX")
		Expect.falsy(InputGlyphs.forAction("GrabThrow", "touch").show, "touch: the button itself")
		local dash = FirstKnockView.prompt({
			stage = "DASH",
			carrying = false,
			fuse = 0,
			nearDoor = false,
			knocked = false,
		}) :: any
		Expect.equal(dash.action, "Dash")
		Expect.equal(InputGlyphs.forAction("Dash", "gamepad").keyCode, "ButtonB")
		local attack = FirstKnockView.prompt({
			stage = "MONSTER_ATTACK",
			carrying = false,
			fuse = 0,
			nearDoor = false,
			knocked = false,
			attackName = "Phase Glide",
		}) :: any
		Expect.equal(attack.action, "MonsterAttack")
		Expect.equal(attack.aside, "PHASE GLIDE")
		Expect.equal(InputGlyphs.forAction("MonsterAttack", "keyboard").label, "Q")
		-- Fuse prompts are words, never numbers.
		for stage = 1, 3 do
			local line = (FirstKnockView.prompt({
				stage = "LIT_FUSE",
				carrying = true,
				fuse = stage,
				nearDoor = false,
				knocked = false,
			}) :: any).line
			Expect.falsy(string.find(line, "%d"), line)
		end
	end,

	["34 the flow stays functional under Reduced Motion"] = function()
		for _, kind in { "stamp", "panel", "count", "reveal", "modal" } :: { MotionPolicy.Kind } do
			local plan = MotionPolicy.plan(kind, true, true)
			Expect.truthy(plan.mode ~= "full", kind .. " is reduced")
			Expect.truthy(plan.seconds <= 0.3, kind .. " never holds the player up")
		end
		-- The stage machine needs no presentation: every stage completes on server events alone.
		local p = tutorialPlace()
		newcomer(p, 1)
		playTo(p, 1, "REWARD")
		Expect.equal(TutorialSessions.complete(p.server, 1), "committed")
		-- Prompts read the same with motion on or off (they are pure words).
		Expect.equal(
			FirstKnockView.prompt({
				stage = "GRAB",
				carrying = false,
				fuse = 0,
				nearDoor = false,
				knocked = false,
			}).line,
			"GRAB THE PUMPKIN"
		)
	end,

	["35 Router, Beginner and Hub behaviour is unchanged behind the tutorial gate"] = function()
		local p = router()
		p.join(1)
		p.join(5, function(profile)
			profile.Progression.Level = 5
		end)
		newcomer(p, 6, function(profile)
			profile.Progression.Level = 6 -- a high level never skips the one-time tutorial
		end)
		Expect.equal(ArrivalRouter.decide(p.ctx, 1, "Router").purpose, "toBeginner")
		Expect.equal(ArrivalRouter.decide(p.ctx, 5, "Router").purpose, "graduation")
		Expect.equal(ArrivalRouter.decide(p.ctx, 6, "Router").purpose, "toTutorial")
		-- A read-only profile is never sent to the tutorial (it could not save the completion).
		local readOnly = PlayerRouting.factsFromProfile(ProfileSchema.default(), true, nil)
		Expect.equal(PlayerRouting.onJoin(readOnly).destination, "Hub")
		-- A live reconnect still wins.
		local reconnecting =
			PlayerRouting.factsFromProfile(ProfileSchema.default(), false, "match-0001")
		Expect.equal(PlayerRouting.onJoin(reconnecting).destination, "RankedReconnect")
		-- Beginner keeps its returning players and sends a first-timer to the tutorial.
		local beginner = Fakes.platform({ role = "Beginner", placeId = 101, jobId = "job-b-1" })
		beginner.join(2, function(profile)
			profile.Progression.Level = 2
		end)
		newcomer(beginner, 3)
		Expect.equal(ArrivalRouter.decide(beginner.ctx, 2, "Beginner").action, "stay")
		Expect.equal(ArrivalRouter.decide(beginner.ctx, 3, "Beginner").purpose, "toTutorial")
		-- A failed reservation is a failed teleport: the Router retries, nobody is stranded.
		p.ctx.reservations.fail = true
		local failed = ArrivalRouter.decide(p.ctx, 6, "Router")
		Expect.equal(failed.action, "stay")
		Expect.equal(failed.reason, "teleportFailed")
	end,

	-- Beyond the required list ----------------------------------------------------------------------

	["a second first-timer on a busy Tutorial server gets their own reserved one"] = function()
		local p = tutorialPlace()
		newcomer(p, 1)
		newcomer(p, 2)
		TutorialSessions.start(p.server, 1)
		Expect.truthy(TutorialSessions.relocate(p.server, 2))
		local call = p.ctx.teleport.calls[#p.ctx.teleport.calls]
		Expect.equal(call.target.placeId, TUTORIAL_PLACE)
		Expect.truthy(call.target.accessCode)
		Expect.equal(call.data.purpose, "toTutorial")
		-- The coordinator refuses a Tutorial teleport without a reserved server.
		local refused = TeleportCoordinator.send(p.server.coordinator, {
			purpose = "toTutorial",
			userIds = { 1 },
			target = { placeId = TUTORIAL_PLACE },
		})
		Expect.falsy(refused.ok)
	end,

	["the dash gate shuts faster than a walk and slower than a dash"] = function()
		local walk = DashGate.TRIGGER / 16 -- WALK_SPEED
		local dash = DashGate.TRIGGER / 70 -- DASH_SPEED
		Expect.truthy(DashGate.closeTime(0) < walk, "walking in gets shut out")
		Expect.truthy(DashGate.closeTime(0) > dash + 0.25, "a dash makes it with time to react")
		local gate = DashGate.new(0)
		Expect.equal(DashGate.step(gate, 0, DashGate.TRIGGER + 5), nil)
		Expect.equal(DashGate.step(gate, 0.1, DashGate.TRIGGER - 1), "closing")
		Expect.falsy(DashGate.solid(gate))
		Expect.equal(DashGate.step(gate, 0.2, -0.5), "passed", "through before it shuts")
	end,

	["the layout's stations line up and stay apart"] = function()
		Expect.truthy(Layout.SPAWN.z > Layout.DOOR.center.z)
		Expect.truthy(Layout.DOOR.center.z > Layout.DASH_GATE.z)
		Expect.truthy(Layout.DASH_GATE.z > Layout.YARD.center.z)
		Expect.truthy(Layout.YARD.center.z > Layout.HALL_GATE.z)
		Expect.truthy(Layout.HALL_GATE.z > Layout.ARENA_GATE.z)
		Expect.truthy(Layout.ARENA_GATE.z > Layout.ARENA.center.z)
		Expect.truthy(Layout.ARENA.center.z > Layout.EXIT_GATE.z)
		Expect.truthy(Layout.EXIT_GATE.z > Layout.EXIT_CROSS_Z)
		local seen: { [string]: boolean } = {}
		for _, display in Layout.DISPLAYS do
			Expect.truthy(MonsterCatalog.get(display.monster), display.monster)
			seen[display.monster] = true
			Expect.equal(Layout.displayAt(display.mat), display, display.monster .. " mat")
		end
		-- The hall shows the four starters (the First Knock pick); Coin monsters are bought later.
		for _, id in { "werewolf", "witch", "ghost", "skeleton" } do
			Expect.truthy(seen[id], id .. " has a door in the hall")
		end
		for _, stage in FirstKnockFlow.STAGES do
			Expect.truthy(Layout.CHECKPOINTS[stage], stage .. " has a checkpoint")
		end
		Expect.truthy(Layout.atDoor({ x = 0, y = 0, z = Layout.DOOR.center.z + 4 }))
		Expect.falsy(Layout.atDoor({ x = 0, y = 0, z = Layout.DOOR.center.z - 4 }), "not behind it")
	end,

	["the tutorial screens fit every device; the objective line is readable"] = function()
		for _, device in UiLayout.DEVICES do
			for _, setting in { UiLayout.SCALE_MIN, 1, UiLayout.SCALE_MAX } do
				local canvas = UiLayout.canvasFor(device, setting)
				local label = device.name .. " @" .. setting
				local hud = UiLayout.hud(canvas)
				local fk = UiLayout.firstKnock(canvas)
				Expect.deepEqual(
					UiLayout.problems(canvas, UiLayout.firstKnockItems(fk, hud)),
					{},
					label
				)
				-- The top-band slot (no strip or plaque on screen) clears the seal and the thumbs.
				Expect.deepEqual(
					UiLayout.problems(canvas, UiLayout.firstKnockItems(fk, hud, true)),
					{},
					label .. " (top band)"
				)
				Expect.truthy(fk.slipHigh.y < fk.slip.y, label .. ": the top band is higher")
				Expect.truthy(
					fk.lineSize * canvas.s >= UiLayout.FIRST_KNOCK_LINE_MIN_POINTS - 0.01,
					label .. ": the line is never microscopic"
				)
				Expect.deepEqual(
					UiLayout.problems(canvas, {
						{ name = "notice", rect = fk.notice },
						{ name = "sheet", rect = fk.sheet },
					}, true),
					{ "notice overlaps sheet" },
					label .. ": both modal, never shown together"
				)
				if canvas.touch then
					Expect.truthy(
						fk.choose.h * canvas.s >= 48 - 0.01,
						label .. ": CHOOSE is tappable"
					)
					Expect.truthy(
						fk.noticeButton.h * canvas.s >= 48 - 0.01,
						label .. ": Try again too"
					)
				end
			end
		end
	end,

	["every audio hook is named and grouped, none carries a sound id"] = function()
		local names = {}
		for name in FirstKnockAudio.HOOKS do
			table.insert(names, name)
			Expect.truthy(FirstKnockAudio.GROUPS[name], name)
		end
		table.sort(names)
		Expect.deepEqual(names, {
			"Tutorial_Arrival",
			"Tutorial_Bell",
			"Tutorial_DashGate",
			"Tutorial_DoorOpen",
			"Tutorial_FinalBell",
			"Tutorial_GateOpen",
			"Tutorial_Knock",
			"Tutorial_LitFuseLesson",
			"Tutorial_MonsterPreview",
			"Tutorial_PumpkinReveal",
			"Tutorial_Reward",
		})
	end,

	["dev commands: tutorial status, reset and complete are guarded and logged"] = function()
		Expect.deepEqual(
			DevCommands.parse("/spk tutorial-reset"),
			{ kind = "tutorial", action = "reset" }
		)
		Expect.equal(DevCommands.parse("/spk tutorial-reset 123").kind, "help", "no arguments")
		local logs = {}
		local profiles = Fakes.profiles(ProfileSchema)
		profiles.add(1400765970)
		local function deps(studio: boolean, storeName: string, gameId: number?)
			return {
				studio = studio,
				gameId = gameId or 10770745836,
				storeName = storeName,
				port = profiles,
				log = function(line: string)
					table.insert(logs, line)
				end,
				now = 500,
			}
		end
		local devStore = "datastore:SpooksideProfiles_v1/dev"
		Expect.equal(
			DevTutorialProfile.run(deps(true, devStore), 1400765970, "reset").code,
			"studioDurable"
		)
		Expect.equal(
			DevTutorialProfile.run(deps(false, devStore, 1), 1400765970, "reset").code,
			"wrongUniverse"
		)
		Expect.equal(
			DevTutorialProfile.run(deps(false, "memory"), 1400765970, "reset").code,
			"wrongStore"
		)
		profiles.add(77)
		Expect.equal(DevTutorialProfile.run(deps(true, "memory"), 77, "status").code, "shown")
		local reset = DevTutorialProfile.run(deps(true, "memory"), 1400765970, "reset")
		Expect.equal(reset.code, "reset")
		Expect.truthy(
			string.find(reset.message, "TutorialVersionCompleted", 1, true),
			"logs what changed"
		)
		local profile = profiles.get(1400765970)
		Expect.truthy(Onboarding.needsTutorial(profile))
		local complete = DevTutorialProfile.run(deps(true, "memory"), 1400765970, "complete")
		Expect.equal(complete.code, "completed")
		Expect.truthy(Onboarding.isComplete(profile))
		Expect.equal(profile.Onboarding.TutorialRewardVersionClaimed, 0, "complete pays nothing")
		Expect.truthy(#logs >= 5)
		local _ = DevCommands.HELP
		Expect.truthy(string.find(DevCommands.HELP, "tutorial-reset", 1, true))
	end,

	["fixtures: new, legacy, incomplete, completed Level 1 and Level 5 profiles"] = function()
		local new = ProfileSchema.default()
		Expect.truthy(Onboarding.needsTutorial(new))
		local legacy = ProfileMigrations.load(legacyRecord()).profile
		Expect.falsy(Onboarding.needsTutorial(legacy))
		local level1 = Fixtures.onboarded(ProfileSchema.default())
		local level5 = Fixtures.onboarded(ProfileSchema.default())
		level5.Progression.Level = 5
		local function destination(profile: any): string
			return PlayerRouting.onJoin(PlayerRouting.factsFromProfile(profile, false, nil)).destination
		end
		Expect.equal(destination(new), "Tutorial")
		Expect.equal(destination(legacy), "Beginner")
		Expect.equal(destination(level1), "Beginner")
		Expect.equal(destination(level5), "Hub")
		Expect.deepEqual(ProfileMigrations.shapeProblems(new :: any), {})
		Expect.deepEqual(ProfileMigrations.shapeProblems(legacy :: any), {})
	end,
}
