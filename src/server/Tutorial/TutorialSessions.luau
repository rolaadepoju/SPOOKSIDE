--!strict
-- The First Knock on a Tutorial server: one session per present player (docs/tutorial/
-- THE_FIRST_KNOCK.md). Engine-free (platform ports only), so the authority rules are tested
-- headless; Tutorial/FirstKnockService is the engine side that builds the world, observes the real
-- gameplay simulation and turns what it sees into events here.
--
-- Authority:
--   * stages advance only on server-observed events (FirstKnockFlow); the client can ask for two
--     things only, both checked here against the current stage: the Monster Hall pick and "try
--     again" after a failed transfer;
--   * completion runs in this exact order, never teleporting first:
--       1. the final test passed (stage REWARD)
--       2. one profile mutation: completion + the welcome reward (Onboarding.completeAndReward,
--          ledger key tutorial:v1, exactly once)
--       3. commit: the reward presentation and the gate wait until the save is durable; a failed
--          commit is retried every tick (the mutation is idempotent, retrying pays nothing)
--       4. the reward is shown (push "tutorialReward"), the gate opens (GATE_OPEN)
--       5. the transfer to Beginner (or the Hub) goes through the normal routing, which now sees
--          a completed profile; a failure keeps the player here with "Try again", completed
--   * a reconnect after completion never replays anything: the Tutorial server's admission
--     (PlayerRouting.admitToTutorial) sends a completed profile straight on.
--
-- V1 keeps no checkpoint: a player who leaves before completion restarts the short tutorial on
-- their next join (nothing partial is saved and nothing is paid).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local ErrorCodes = require(Shared.Platform.ErrorCodes)
local FeatureFlags = require(Shared.Flags.FeatureFlags)
local FirstKnockFlow = require(Shared.Tutorial.FirstKnockFlow)
local MonsterRoster = require(Shared.Meta.MonsterRoster)
local Onboarding = require(Shared.Onboarding.Onboarding)
local RewardLedger = require(Shared.Profile.RewardLedger)
local TutorialRewardConfig = require(Shared.Economy.TutorialRewardConfig)
local Platform = script.Parent.Parent.Platform
local PlatformRuntime = require(Platform.PlatformRuntime)
local PlatformServer = require(Platform.PlatformServer)
local TeleportCoordinator = require(Platform.TeleportCoordinator)

type Server = PlatformServer.Server

export type Completion = "none" | "saving" | "committed"

-- The transfer after the gate: "sending" while a teleport is in flight, "failed" when it did not
-- take the player (they stay, completed, with "Try again").
export type Transfer = "none" | "sending" | "failed"

export type Session = {
	userId: number,
	flow: FirstKnockFlow.State,
	startedAt: number,
	completion: Completion,
	rewardPaid: boolean, -- this session's completion paid the reward (false on a replay)
	rewards: { [string]: number }?, -- what was paid, for the reward presentation
	transfers: number, -- transfer attempts after the gate opened
	transfer: Transfer,
}

local TutorialSessions = {}

-- Events the engine side may report. REWARD and GATE_OPEN are produced here only.
local OBSERVED: { [string]: boolean } = {
	Arrived = true,
	Knocked = true,
	DashedThrough = true,
	Grabbed = true,
	QuickThrow = true,
	HeavyThrow = true,
	FuseBurst = true,
	AttackUsed = true,
	BellRang = true,
}

function TutorialSessions.get(server: Server, userId: number): Session?
	return server.tutorial.sessions[userId]
end

-- Starts (or restarts) the First Knock for a player whose profile needs it. Refuses when the
-- profile is not ready, read-only or already complete (those players are routed on instead).
function TutorialSessions.start(server: Server, userId: number): (Session?, string?)
	local profile, readOnly = server.ctx.profiles.get(userId)
	if not profile then
		return nil, "PROFILE_NOT_READY"
	end
	if readOnly or Onboarding.isComplete(profile) then
		return nil, "TUTORIAL_NOT_NEEDED"
	end
	local now = server.ctx.clock.now()
	local session: Session = {
		userId = userId,
		flow = FirstKnockFlow.new(now),
		startedAt = now,
		completion = "none",
		rewardPaid = false,
		rewards = nil,
		transfers = 0,
		transfer = "none",
	}
	server.tutorial.sessions[userId] = session
	server.ctx.analytics.emit("tutorial_started", { userId = userId })
	return session, nil
end

function TutorialSessions.forget(server: Server, userId: number)
	server.tutorial.sessions[userId] = nil
end

local function stepped(server: Server, userId: number, stage: string)
	server.ctx.analytics.emit("tutorial_step", { userId = userId, step = "firstKnock:" .. stage })
end

-- A server-observed event from the engine side (never from a client).
function TutorialSessions.record(
	server: Server,
	userId: number,
	event: FirstKnockFlow.Event,
	data: FirstKnockFlow.EventData?
): FirstKnockFlow.Result
	local session = TutorialSessions.get(server, userId)
	if not session then
		return { accepted = false, reason = "noSession", stage = "ARRIVAL", advanced = false }
	end
	if not OBSERVED[event] then
		return {
			accepted = false,
			reason = "notObservable",
			stage = session.flow.stage,
			advanced = false,
		}
	end
	local before = session.flow.stage
	local result = FirstKnockFlow.record(session.flow, event, server.ctx.clock.now(), data)
	if result.advanced then
		stepped(server, userId, before)
	end
	return result
end

-- tutorial.pickMonster: the Monster Hall choice. Only while the stage is MONSTER_CHOICE; the
-- monster must be live (Onboarding.chooseFirstMonster). Saves the loadout (equips it) and records
-- FirstMonsterChoice; nothing else changes, so every other launch monster stays available.
function TutorialSessions.pick(server: Server, userId: number, monster: unknown): any
	local session = TutorialSessions.get(server, userId)
	if not session or session.flow.stage ~= "MONSTER_CHOICE" then
		return ErrorCodes.fail("NOT_AVAILABLE_HERE")
	end
	local disabled = FeatureFlags.disabledSet(server.live.flags)
	local chosen: Onboarding.FirstPick? = nil
	local ok = server.ctx.profiles.update(userId, function(profile)
		chosen = Onboarding.chooseFirstMonster(profile, monster, disabled)
		return nil
	end)
	local pick = chosen :: Onboarding.FirstPick?
	if not ok or not pick then
		return ErrorCodes.fail("PROFILE_NOT_READY")
	end
	if not pick.ok or not pick.loadout then
		return { ok = false, code = "REQUEST_INVALID", data = { reason = pick.reason } }
	end
	local loadout = pick.loadout
	FirstKnockFlow.record(
		session.flow,
		"MonsterChosen",
		server.ctx.clock.now(),
		{ monster = loadout.monster }
	)
	stepped(server, userId, "MONSTER_CHOICE")
	server.ctx.analytics.emit("loadout_saved", {
		userId = userId,
		monster = loadout.monster,
		attack = loadout.attack,
	})
	return ErrorCodes.ok({ loadout = loadout })
end

-- Completion (stage REWARD): the one mutation, then the durable commit. Returns the session's
-- completion state: "committed" once saved (and only then RewardCommitted is recorded and the
-- reward pushed), "saving" when the commit has to be retried. Safe to call again at any time.
function TutorialSessions.complete(server: Server, userId: number): Completion
	local session = TutorialSessions.get(server, userId)
	if not session or not FirstKnockFlow.reached(session.flow, "REWARD") then
		return "none"
	end
	if session.completion == "committed" then
		return "committed"
	end
	local ctx = server.ctx
	if session.completion == "none" then
		local now = ctx.clock.now()
		local outcome: Onboarding.Completion? = nil
		local welcome: RewardLedger.Rewards = {
			coins = TutorialRewardConfig.WELCOME.coins,
			xp = TutorialRewardConfig.WELCOME.xp,
		}
		local ok = ctx.profiles.update(userId, function(profile)
			outcome = Onboarding.completeAndReward(profile, welcome, now)
			return nil
		end)
		local result = outcome :: Onboarding.Completion?
		if not ok or not result or not result.ok then
			return "none" -- profile not writable or reward config refused; retried next tick
		end
		session.rewardPaid = result.rewardPaid
		session.rewards = if result.rewardPaid then result.rewards :: any else nil
		session.completion = "saving"
	end
	if not ctx.profiles.commit(userId) then
		return "saving"
	end
	session.completion = "committed"
	FirstKnockFlow.record(session.flow, "RewardCommitted", ctx.clock.now())
	stepped(server, userId, "REWARD")
	ctx.analytics.emit("tutorial_complete", {
		userId = userId,
		seconds = math.max(0, ctx.clock.now() - session.startedAt),
	})
	-- StarterChosen: announced once the starter is durable (a pick from an unfinished run is
	-- replaced, and nothing partial is saved), and only when it is owned as the starter.
	local starter = session.flow.monster
	local profile = ctx.profiles.get(userId)
	if starter and profile and profile.Roster.Unlocked[starter] == MonsterRoster.STARTER then
		ctx.analytics.emit("monster_unlocked", {
			userId = userId,
			monster = starter,
			source = MonsterRoster.STARTER,
			level = profile.Progression.Level,
		})
	end
	ctx.push.send(userId, "tutorialReward", {
		rewards = session.rewards or {},
		paid = session.rewardPaid,
		monster = session.flow.monster,
	})
	return "committed"
end

-- The gate presentation finished: record GateOpened and transfer through the normal routing.
-- Returns the routing decision (nil before the completion is committed).
function TutorialSessions.openGate(server: Server, userId: number): any
	local session = TutorialSessions.get(server, userId)
	if not session or session.completion ~= "committed" then
		return nil
	end
	if session.flow.stage == "GATE_OPEN" then
		FirstKnockFlow.record(session.flow, "GateOpened", server.ctx.clock.now())
		stepped(server, userId, "GATE_OPEN")
	end
	session.transfers += 1
	local decision = PlatformRuntime.route(server, userId)
	session.transfer = if decision.action == "teleport" then "sending" else "failed"
	return decision
end

-- tutorial.leave ("Try again" after a failed transfer). Only once the completion is committed in
-- the profile; anything earlier is refused, so it can never skip the tutorial.
function TutorialSessions.leave(server: Server, userId: number): any
	local profile = server.ctx.profiles.get(userId)
	if not profile then
		return ErrorCodes.fail("PROFILE_NOT_READY")
	end
	if not Onboarding.isComplete(profile) then
		return ErrorCodes.fail("NOT_AVAILABLE_HERE")
	end
	local session = TutorialSessions.get(server, userId)
	if session and session.completion ~= "committed" then
		return ErrorCodes.fail("NOT_AVAILABLE_HERE")
	end
	if session then
		session.transfers += 1
	end
	local decision = PlatformRuntime.route(server, userId)
	local leaving = decision.action == "teleport"
	if session then
		session.transfer = if leaving then "sending" else "failed"
	end
	if leaving then
		return ErrorCodes.ok({ leaving = true })
	end
	return ErrorCodes.fail("TELEPORT_FAILED")
end

-- A second player who still needs the tutorial arrived on a Tutorial server that already runs one
-- (a direct join to a public Tutorial server): the First Knock is solo, so they get their own
-- reserved Tutorial server. Returns whether the teleport started.
function TutorialSessions.relocate(server: Server, userId: number): boolean
	local placeId = server.ctx.places.placeFor("Tutorial")
	if not placeId then
		return false
	end
	local reserved, accessCode = server.ctx.reservations.reserve(placeId)
	if not reserved or typeof(accessCode) ~= "string" then
		return false
	end
	local sent = TeleportCoordinator.send(server.coordinator, {
		purpose = "toTutorial",
		userIds = { userId },
		target = { placeId = placeId, accessCode = accessCode },
	})
	return sent.ok
end

-- Retries a completion that has not been committed yet (Tutorial/FirstKnockService ticks it).
function TutorialSessions.tick(server: Server)
	for userId, session in server.tutorial.sessions do
		if not server.ctx.players.isHere(userId) then
			server.tutorial.sessions[userId] = nil
		elseif
			session.completion ~= "committed" and FirstKnockFlow.reached(session.flow, "REWARD")
		then
			TutorialSessions.complete(server, userId)
		elseif
			session.transfer == "sending"
			and not TeleportCoordinator.isPending(server.coordinator, userId)
		then
			-- The coordinator gave up (or the teleport timed out) and the player is still here.
			session.transfer = "failed"
		end
	end
end

-- The player's own published view (no secrets): stage and the completion state.
function TutorialSessions.view(server: Server, userId: number): { [string]: any }?
	local session = TutorialSessions.get(server, userId)
	if not session then
		return nil
	end
	local view: { [string]: any } = FirstKnockFlow.view(session.flow) :: any
	view.completion = session.completion
	view.transfer = session.transfer
	return view
end

return table.freeze(TutorialSessions)
