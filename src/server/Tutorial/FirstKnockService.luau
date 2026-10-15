--!strict
-- The First Knock on a Tutorial server: the engine side (docs/tutorial/THE_FIRST_KNOCK.md). It
-- builds the world (Tutorial/FirstKnockWorld), mounts the real gameplay simulation without a match
-- (Match/MatchRuntime.mountWorld: the real grab, throws, Lit Fuse, Dash and monster attacks), and
-- turns what the server itself observes into stage events for Tutorial/TutorialSessions, which owns
-- the stage machine, the completion and the reward. Nothing a client sends completes a lesson.
--
-- What is observed (all server-side, all from the authoritative simulation):
--   Arrived        the runner walked ARRIVED_DISTANCE from the spawn, or ARRIVED_SECONDS passed
--   Knocked        Grab pressed (the actor's gHeld rising edge) in front of the door
--   DashedThrough  crossing the dash gate line while it is not shut (Shared/Tutorial/DashGate)
--   Grabbed        the pumpkin's holder became the runner
--   Quick/Heavy    a throw by the runner (the simulation's release hook), split by its charge
--   FuseBurst      the pumpkin's burstAt changed (the real Lit Fuse burst)
--   (offer)        Grab pressed on a display's mat: the client asks "START WITH GHOST?"; only its
--                  YES sends tutorial.pickMonster (TutorialSessions.pick validates and equips)
--   AttackUsed     the runner's abAt changed after the lesson began (no hit needed: Ghost)
--   BellRang       the final test's clock ran out; the real Keep score is passed in
--
-- Solo: one runner per server. The Router sends each first-timer to their own reserved Tutorial
-- server; anyone else who still needs the tutorial and lands here (a direct join) is sent to a
-- reserved one (TutorialSessions.relocate) and waits as a social body meanwhile. Completed players
-- who join directly are routed on by the platform (PlayerRouting.admitToTutorial).
--
-- Fail-safes: per-stage checkpoints for every respawn (Reset Character, out of bounds); the
-- pumpkin goes home when its holder's body is removed or it rests out of reach; the dash gate gives
-- up after a few tries; a final test with no score simply runs again; the completion commit is
-- retried; a failed transfer leaves the player completed with "Try again".

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local Shared = ReplicatedStorage.Shared
local Gameplay = Shared.Gameplay
local Actor = require(Gameplay.Actor)
local Context = require(Gameplay.Context)
local KeepThePumpkinRules = require(Gameplay.KeepThePumpkinRules)
local Objective = require(Gameplay.Objective)
local Simulation = require(Gameplay.Simulation)
local FeatureFlags = require(Shared.Flags.FeatureFlags)
local Loadout = require(Shared.Catalog.Loadout)
local DashGate = require(Shared.Tutorial.DashGate)
local FirstKnockFlow = require(Shared.Tutorial.FirstKnockFlow)
local Observer = require(Shared.Tutorial.FirstKnockObserver)
local Layout = require(Shared.Tutorial.FirstKnockLayout)
local Server = script.Parent.Parent
local CharacterService = require(Server.Characters.CharacterService)
local MatchRuntime = require(Server.Match.MatchRuntime)
local PlayerData = require(Server.PlayerData)
local ProfileService = require(Server.Profile.ProfileService)
local PlatformSystem = require(Server.Systems.PlatformSystem)
local FirstKnockWorld = require(script.Parent.FirstKnockWorld)
local TutorialSessions = require(script.Parent.TutorialSessions)

local FirstKnockService = {}

FirstKnockService.STEP_SECONDS = 0.05
FirstKnockService.FINAL_SECONDS = Observer.FINAL_SECONDS
FirstKnockService.FINAL_RETRY_DELAY = Observer.FINAL_RETRY_DELAY
FirstKnockService.REWARD_SECONDS = 6 -- the reward presentation before the town gate opens
FirstKnockService.GATE_AUTO_SECONDS = 20 -- the transfer starts by itself if nobody walks through
FirstKnockService.RELOCATE_RETRY = 10
FirstKnockService.PREVIEW_HOME_SECONDS = 2.8 -- a display monster goes back on its plinth after
FirstKnockService.DATA_NAME = "FirstKnock" -- PlayerGui.SpkData.FirstKnock (the player's own view)

-- A gate shuts behind the runner only when they are this far past its line (never on them).
-- Far enough that the follow camera (about 12 studs behind) is through as well, so nobody watches
-- their own monster through the bars.
local SEAL_CLEARANCE = 16

-- Display monsters are simulation actors with ids no player can have (Studio test players are
-- -1..-8, real players positive).
local DISPLAY_ID_BASE = -9100

type Run = {
	userId: number,
	cue: string?,
	cueAt: number,
	arrivedAt: number,
	spawnPosition: Vector3?,
	stageSeen: string,
	attackBaseline: number, -- abAt when MONSTER_ATTACK began
	dash: DashGate.State,
	door: string, -- closed | answering | open
	doorAnsweredAt: number,
	finalRunning: boolean,
	finalEndsAt: number,
	finalRestartAt: number,
	rewardShownAt: number,
	exitOpenedAt: number,
	gateSent: boolean,
	dashSealed: boolean, -- the dash gate shut behind the runner (the yard holds a burst)
	arenaSealed: boolean, -- the arena gate shut while the final clock runs
	outSince: number?, -- when the runner left the stage's play area (Layout.inPlayArea)
	-- The Monster Hall: the display the runner last pressed CHOOSE at, and a counter so the client
	-- opens its confirmation once per press (the pick itself is only ever tutorial.pickMonster).
	offer: string?,
	offerSeq: number,
	connections: { RBXScriptConnection },
}

local world: FirstKnockWorld.World
local runner: Run? = nil
local waiting: { [number]: number } = {} -- userId -> next relocation attempt (second first-timers)
local visitors: { [number]: string } = {} -- userId -> the reason they are being routed on
local displayIds: { [string]: number } = {}
local displayHome: { [number]: CFrame } = {}
local previewAt: { [string]: number } = {}
local published: { [number]: string } = {}

local function now(): number
	return time()
end

local function platform(): any
	return PlatformSystem.server()
end

local function session(): TutorialSessions.Session?
	local server = platform()
	local run = runner
	return if server and run then TutorialSessions.get(server, run.userId) else nil
end

local function stageOf(): string
	local current = session()
	return if current then current.flow.stage else "ARRIVAL"
end

local function v(point: Layout.Point, lift: number?): Vector3
	return Vector3.new(point.x, point.y + (lift or 0), point.z)
end

local function point(position: Vector3): Layout.Point
	return { x = position.X, y = position.Y, z = position.Z }
end

local function actorOf(userId: number): any
	return Context.actors[userId]
end

local function cue(run: Run, name: string?)
	run.cue = name
	run.cueAt = now()
end

-- World state ------------------------------------------------------------------------------------

local function setState(name: string, value: any)
	world.state:SetAttribute(name, value)
end

local function openGate(id: string, open: boolean)
	FirstKnockWorld.setGate(world, id, open)
	setState(id, if open then "open" else "closed")
end

local function lockPumpkin(locked: boolean)
	local obj = Simulation.getObjective()
	if obj then
		obj.part:SetAttribute("locked", locked)
	end
end

-- Moves the pumpkin's home (and the pumpkin) for the stage: the yard, or the ring for the final.
local function homePumpkin(stage: string)
	local obj = Simulation.getObjective()
	if not obj then
		return
	end
	local home = CFrame.new(v(Layout.pumpkinHome(stage), 2))
	obj.home = home
	if (obj.part.Position - home.Position).Magnitude > 2 or Objective.holderId() ~= 0 then
		Objective.reset(now())
	end
end

-- Stage entry: what the world does when the runner reaches each stage ---------------------------

-- The confirmed starter, worn as the attack lesson begins (the presentation reskins from these
-- attributes). The pick came through tutorial.pickMonster and is already saved and owned.
local function wear(run: Run)
	local current = session()
	local monster = current and current.flow.monster
	local loadout = if monster then Loadout.defaultFor(monster) else nil
	local player = Players:GetPlayerByUserId(run.userId)
	local body = player and player.Character
	if loadout and body then
		body:SetAttribute("mon", loadout.monster)
		body:SetAttribute("atk", loadout.attack)
		body:SetAttribute("skn", loadout.skin)
		body:SetAttribute("abCd", 0)
		cue(run, "chosen")
	end
end

local function enter(run: Run, stage: string)
	run.stageSeen = stage
	setState("Stage", stage)
	cue(run, nil)
	local rulesOn = stage == "LIT_FUSE"
	if stage == "GRAB" then
		lockPumpkin(false)
	elseif stage == "LIT_FUSE" then
		lockPumpkin(false)
		KeepThePumpkinRules.reset()
	elseif stage == "MONSTER_CHOICE" then
		lockPumpkin(true)
		homePumpkin("GRAB")
		openGate("Hall", true)
	elseif stage == "MONSTER_ATTACK" then
		run.offer = nil
		wear(run)
		local actor = actorOf(run.userId)
		local at = actor and actor.model:GetAttribute("abAt")
		run.attackBaseline = if typeof(at) == "number" then at else 0
	elseif stage == "FINAL_TEST" then
		openGate("Arena", true)
		lockPumpkin(true)
		homePumpkin("FINAL_TEST")
		KeepThePumpkinRules.reset()
		run.finalRunning = false
		run.finalEndsAt = 0
		run.finalRestartAt = 0
	elseif stage == "REWARD" or stage == "GATE_OPEN" or stage == "COMPLETE" then
		lockPumpkin(true)
		homePumpkin("FINAL_TEST")
	end
	KeepThePumpkinRules.setActive(rulesOn or (stage == "FINAL_TEST" and run.finalRunning))
end

-- Events -----------------------------------------------------------------------------------------

local function record(run: Run, event: FirstKnockFlow.Event, data: FirstKnockFlow.EventData?)
	local server = platform()
	if not server then
		return nil
	end
	local result = TutorialSessions.record(server, run.userId, event, data)
	if not result.accepted then
		if result.reason == "wrongStage" then
			if event == "HeavyThrow" and stageOf() == "THROW_QUICK" then
				cue(run, "heavyInstead")
			elseif event == "QuickThrow" and stageOf() == "THROW_HEAVY" then
				cue(run, "quickInstead")
			end
		elseif result.reason == "noScore" then
			cue(run, "noScore")
		end
	end
	return result
end

local function knock(run: Run)
	if run.door ~= "closed" then
		return
	end
	local result = record(run, "Knocked")
	if not result or not result.accepted then
		return
	end
	run.door = "answering"
	run.doorAnsweredAt = now()
	setState("Door", "answering")
	setState("DoorAnsweredAt", workspace:GetServerTimeNow())
	task.delay(Layout.DOOR.openDelay, function()
		if runner == run then
			run.door = "open"
			openGate("Door", true)
		end
	end)
end

-- CHOOSE at a display: the client asks "START WITH GHOST?" (TutorialScreens); nothing is picked
-- here. A permanent choice is only ever the confirmation's YES (tutorial.pickMonster).
local function offer(run: Run, monster: string)
	run.offer = monster
	run.offerSeq += 1
end

-- The runner's body: Grab presses (knock, choose), attack activations ---------------------------

local function bindBody(run: Run, character: Model)
	for _, connection in run.connections do
		connection:Disconnect()
	end
	table.clear(run.connections)
	table.insert(
		run.connections,
		character:GetAttributeChangedSignal("gHeld"):Connect(function()
			if character:GetAttribute("gHeld") ~= true or runner ~= run then
				return
			end
			local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not root then
				return
			end
			local press = Observer.press(stageOf(), point(root.Position))
			if press and press.kind == "knock" then
				knock(run)
			elseif press and press.kind == "pick" then
				offer(run, press.monster)
			end
		end)
	)
	table.insert(
		run.connections,
		character:GetAttributeChangedSignal("abAt"):Connect(function()
			local event =
				Observer.attack(stageOf(), character:GetAttribute("abAt"), run.attackBaseline)
			if runner == run and event then
				record(run, event)
			end
		end)
	)
end

-- The simulation's release hook (runs inside the step: only Lua bookkeeping here, no instances).
local throwsQueued: { { holder: number, charge: number } } = {}

local function installHooks()
	local original = Context.hooks.released
	Context.hooks.released = function(holderId, at, reason, causeId, charge)
		original(holderId, at, reason, causeId, charge)
		if reason == "throw" then
			table.insert(throwsQueued, { holder = holderId, charge = charge or 0 })
		end
	end
	local obj = Simulation.getObjective()
	local part = obj and obj.part
	if part then
		part:GetAttributeChangedSignal("holder"):Connect(function()
			local run = runner
			local holder = part:GetAttribute("holder")
			local event = run
				and Observer.grab(
					stageOf(),
					if typeof(holder) == "number" then holder else 0,
					run.userId
				)
			if run and event then
				record(run, event)
			end
		end)
		part:GetAttributeChangedSignal("burstAt"):Connect(function()
			local run = runner
			local event = Observer.burst(stageOf())
			if run and event then
				cue(run, "burst")
				record(run, event)
			end
		end)
	end
end

local function drainThrows(run: Run)
	for _, throw in throwsQueued do
		local event = Observer.throw(throw.holder, run.userId, throw.charge)
		if event then
			record(run, event)
		end
	end
	table.clear(throwsQueued)
end

-- Display monsters ------------------------------------------------------------------------------

local function spawnDisplays()
	for index, display in Layout.DISPLAYS do
		local loadout = Loadout.defaultFor(display.monster)
		if loadout then
			local id = DISPLAY_ID_BASE - index
			displayIds[display.monster] = id
			displayHome[id] = world.plinths[display.monster]
			local dummy = CharacterService.spawnDummy(
				id,
				loadout.monster,
				loadout.attack,
				world.plinths[display.monster] + Vector3.new(0, 3, 0)
			)
			dummy:SetAttribute("skn", loadout.skin)
			local humanoid = dummy:FindFirstChildOfClass("Humanoid")
			if humanoid then
				-- The name board says who this is; no engine nameplate over it.
				humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			end
			dummy:SetAttribute("FirstKnockDisplay", display.monster)
		end
	end
end

local function rehome(id: number)
	local actor = Context.actors[id]
	local home = displayHome[id]
	if not actor or not home then
		return
	end
	if (actor.root.Position - home.Position).Magnitude > 2.5 and not Actor.isRagdolled(actor) then
		actor.model:PivotTo(home + Vector3.new(0, 3, 0))
		actor.root.AssemblyLinearVelocity = Vector3.zero
	end
end

local function previews(run: Run, position: Vector3)
	if stageOf() ~= "MONSTER_CHOICE" and stageOf() ~= "MONSTER_ATTACK" then
		return
	end
	local t = now()
	for _, display in Layout.DISPLAYS do
		local id = displayIds[display.monster]
		local actor = id and Context.actors[id]
		if actor then
			local near = Layout.flatDistance(point(position), display.plinth)
				<= Layout.PREVIEW_RADIUS
			if near and t >= (previewAt[display.monster] or 0) + Layout.PREVIEW_COOLDOWN then
				previewAt[display.monster] = t
				actor.model:SetAttribute("tAbility", 1) -- the real attack (ActorRules test hook)
				task.delay(FirstKnockService.PREVIEW_HOME_SECONDS, rehome, id)
			end
		end
	end
	local _ = run
end

-- Spawns and bodies -----------------------------------------------------------------------------

local function spawnFor(id: number): CFrame
	local home = displayHome[id]
	if home then
		return home + Vector3.new(0, 3, 0)
	end
	local stage = if runner and runner.userId == id then stageOf() else "ARRIVAL"
	local at = v(Layout.checkpoint(stage), 3)
	return CFrame.lookAt(at, at + Vector3.new(0, 0, -1))
end

local function loadoutFor(userId: number): { monster: string, attack: string, skin: string }
	local server = platform()
	local disabled = if server then FeatureFlags.disabledSet(server.live.flags) else nil
	local profile = ProfileService.get(userId)
	local saved = profile and profile.Loadout
	local last = if saved
			and saved.Monster
			and saved.Attack
			and saved.Skin
		then { monster = saved.Monster, attack = saved.Attack, skin = saved.Skin }
		else nil
	local ownership = if profile
		then { attacks = profile.Inventory.Attacks, skins = profile.Inventory.Skins }
		else { attacks = {}, skins = {} }
	local resolved = Loadout.resolve(nil, last, ownership, disabled)
	assert(resolved, "no playable monster is enabled")
	return resolved
end

local function bodyFor(userId: number): MatchRuntime.Body
	return if runner and runner.userId == userId then "actor" else "social"
end

local function respawn(userId: number)
	local player = Players:GetPlayerByUserId(userId)
	if player then
		player:LoadCharacter()
	end
end

-- The safety net: a runner thrown out of the stage's play area (a Lit Fuse burst over a wall)
-- stands at the stage checkpoint again, the lesson state untouched. A pumpkin they carried out
-- goes home first.
local function returnToCheckpoint(run: Run, actor: any, stage: string)
	if Objective.holderId() == run.userId then
		Objective.reset(now())
	end
	local model = actor.model :: Model
	model:PivotTo(spawnFor(run.userId))
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.AssemblyLinearVelocity = Vector3.zero
			part.AssemblyAngularVelocity = Vector3.zero
		end
	end
	print(
		string.format("[FirstKnock] %d left the %s area: back at its checkpoint", run.userId, stage)
	)
end

-- Arrival streaming: the spawn's street is streamed to the player before their arrival body
-- spawns, so the arrival never opens on an empty void (StreamingEnabled). Yields; gives up after
-- the timeout and spawns anyway.
local ARRIVAL_STREAM_TIMEOUT = 6

local function streamArrival(player: Player)
	local spawnAt = v(Layout.SPAWN, 3)
	local ok, problem = pcall(function()
		player:RequestStreamAroundAsync(spawnAt, ARRIVAL_STREAM_TIMEOUT)
	end)
	if not ok then
		warn("[FirstKnock] arrival streaming failed: " .. tostring(problem))
	end
end

-- The runner -------------------------------------------------------------------------------------

local function newRun(userId: number): Run
	return {
		userId = userId,
		cue = nil,
		cueAt = 0,
		arrivedAt = now(),
		spawnPosition = nil,
		stageSeen = "",
		attackBaseline = 0,
		dash = DashGate.new(now()),
		door = "closed",
		doorAnsweredAt = 0,
		finalRunning = false,
		finalEndsAt = 0,
		finalRestartAt = 0,
		rewardShownAt = 0,
		exitOpenedAt = 0,
		gateSent = false,
		dashSealed = false,
		arenaSealed = false,
		outSince = nil,
		offer = nil,
		offerSeq = 0,
		connections = {},
	}
end

local function resetWorld()
	openGate("Door", false)
	openGate("Hall", false)
	openGate("Arena", false)
	openGate("Exit", false)
	FirstKnockWorld.setGate(world, "Dash", true)
	setState("Dash", "open")
	setState("Door", "closed")
	setState("Stage", "ARRIVAL")
	setState("FinalEndsAt", 0)
	lockPumpkin(true)
	KeepThePumpkinRules.setActive(false)
	KeepThePumpkinRules.reset()
	homePumpkin("GRAB")
end

local function startRun(userId: number)
	local server = platform()
	if not server then
		return
	end
	local started, problem = TutorialSessions.start(server, userId)
	if not started then
		warn("[FirstKnock] could not start for " .. userId .. ": " .. tostring(problem))
		return
	end
	resetWorld()
	local run = newRun(userId)
	runner = run
	waiting[userId] = nil
	visitors[userId] = nil
	print(string.format("[FirstKnock] %d starts The First Knock", userId))
	-- As the runner's actor, at the arrival, once the street around it has streamed in. The arrival
	-- clock starts with that body, not with the wait.
	task.spawn(function()
		local player = Players:GetPlayerByUserId(userId)
		if player then
			streamArrival(player)
		end
		if runner == run then
			run.arrivedAt = now()
			run.spawnPosition = nil
			respawn(userId)
		end
	end)
end

local function endRun(userId: number)
	local run = runner
	if not run or run.userId ~= userId then
		return
	end
	for _, connection in run.connections do
		connection:Disconnect()
	end
	runner = nil
	resetWorld()
	-- Someone waiting for their own server takes this one instead.
	for other in waiting do
		task.defer(startRun, other)
		break
	end
end

-- Per-step observation of the runner -------------------------------------------------------------

local function observe(run: Run)
	local current = session()
	if not current then
		return
	end
	local stage = current.flow.stage
	if stage ~= run.stageSeen then
		enter(run, stage)
	end
	drainThrows(run)
	local actor = actorOf(run.userId)
	local t = now()
	if not actor then
		return
	end
	local position = actor.root.Position
	local outSince, returnNow = Observer.leftArea(stage, point(position), run.outSince, t)
	run.outSince = outSince
	if returnNow then
		returnToCheckpoint(run, actor, stage)
		return
	end
	if stage == "ARRIVAL" then
		run.spawnPosition = run.spawnPosition or position
		local moved = (position - (run.spawnPosition :: Vector3)).Magnitude
		if Observer.arrived(moved, t - run.arrivedAt) then
			record(run, "Arrived")
		end
	elseif stage == "DASH" then
		if run.door == "open" then
			local event = DashGate.step(run.dash, t, Layout.beforeDashGate(point(position)))
			if event then
				FirstKnockWorld.setGate(world, "Dash", not DashGate.solid(run.dash))
				setState("Dash", run.dash.phase)
				setState("DashChangedAt", workspace:GetServerTimeNow())
				setState(
					"DashClosesAt",
					workspace:GetServerTimeNow() + math.max(0, run.dash.closesAt - t)
				)
				if event == "shut" then
					cue(run, "shut")
				elseif event == "passed" then
					record(run, "DashedThrough")
				end
			end
		end
	elseif stage == "MONSTER_CHOICE" or stage == "MONSTER_ATTACK" then
		previews(run, position)
	end
	-- Past the dash gate it clangs shut behind the runner once they are clear of it, so the yard
	-- keeps a Lit Fuse burst (and the pumpkin) inside; it never closes on anyone.
	if
		not run.dashSealed
		and FirstKnockFlow.reached(current.flow, "GRAB")
		and Layout.beforeDashGate(point(position)) < -SEAL_CLEARANCE
	then
		run.dashSealed = true
		FirstKnockWorld.setGate(world, "Dash", false)
		setState("Dash", "shut")
		setState("DashChangedAt", workspace:GetServerTimeNow())
	end
	if stage == "FINAL_TEST" then
		local arena = Layout.ARENA
		local inRing = Layout.flatDistance(point(position), arena.center) <= arena.radius - 1
		if not run.finalRunning then
			if Observer.finalStarts(inRing, t, run.finalRestartAt) then
				run.finalRunning = true
				run.finalEndsAt = t + FirstKnockService.FINAL_SECONDS
				run.finalRestartAt = 0
				KeepThePumpkinRules.reset()
				KeepThePumpkinRules.setActive(true)
				lockPumpkin(false)
				setState(
					"FinalEndsAt",
					workspace:GetServerTimeNow() + FirstKnockService.FINAL_SECONDS
				)
				cue(run, "go")
			end
		elseif not Observer.finalEnds(t, run.finalEndsAt) then
			-- The ring closes while the clock runs (a burst cannot throw anyone out of the test),
			-- once the runner and the camera are clear of the gate.
			if not run.arenaSealed and position.Z < Layout.ARENA_GATE.z - SEAL_CLEARANCE then
				run.arenaSealed = true
				openGate("Arena", false)
			end
		else
			run.finalRunning = false
			KeepThePumpkinRules.setActive(false)
			lockPumpkin(true)
			local score = Observer.finalScore(KeepThePumpkinRules.state.scores, run.userId)
			if run.arenaSealed then
				run.arenaSealed = false
				openGate("Arena", true)
			end
			setState("FinalEndsAt", 0)
			setState("BellAt", workspace:GetServerTimeNow())
			local result = record(run, "BellRang", { score = score })
			if result and not result.accepted then
				-- No score: the ring resets and the test runs again shortly (no fail state).
				run.finalRestartAt = t + FirstKnockService.FINAL_RETRY_DELAY
				homePumpkin("FINAL_TEST")
			end
		end
	end

	-- The pumpkin never strands: out of reach and at rest, it goes home at once.
	local obj = Simulation.getObjective()
	if obj and Objective.holderId() == 0 then
		local away = (obj.part.Position - obj.home.Position).Magnitude
		if away > Layout.PUMPKIN_LEASH and obj.part.AssemblyLinearVelocity.Magnitude < 2 then
			Objective.reset(t)
		end
	end

	-- Completion, the reward, the town gate, the transfer.
	local server = platform()
	if not server then
		return
	end
	if stage == "REWARD" and current.completion ~= "committed" then
		TutorialSessions.complete(server, run.userId)
	elseif stage == "GATE_OPEN" then
		if run.rewardShownAt == 0 then
			run.rewardShownAt = t
		elseif
			run.exitOpenedAt == 0 and t - run.rewardShownAt >= FirstKnockService.REWARD_SECONDS
		then
			run.exitOpenedAt = t
			openGate("Exit", true)
			cue(run, "gate")
		elseif run.exitOpenedAt > 0 and not run.gateSent then
			local through = position.Z <= Layout.EXIT_CROSS_Z
			if through or t - run.exitOpenedAt >= FirstKnockService.GATE_AUTO_SECONDS then
				run.gateSent = true
				TutorialSessions.openGate(server, run.userId)
			end
		end
	end
end

-- Publishing the player's own view ---------------------------------------------------------------

local function viewFor(userId: number): { [string]: any }?
	local server = platform()
	if not server then
		return nil
	end
	local run = runner
	if run and run.userId == userId then
		local view = TutorialSessions.view(server, userId)
		if not view then
			return nil
		end
		local current = session()
		view.mode = "run"
		view.cue = run.cue
		view.cueAt = run.cueAt
		view.door = run.door
		view.running = run.finalRunning
		view.offer = run.offer
		view.offerSeq = run.offerSeq
		view.resetLocked = current ~= nil and FirstKnockFlow.resetLocked(current.flow)
		if current and current.completion == "committed" then
			view.rewards = current.rewards or {}
			view.paid = current.rewardPaid
		end
		if run.finalRunning then
			local score = KeepThePumpkinRules.state.scores[userId] or 0
			view.score = math.floor(score)
		end
		return view
	end
	if waiting[userId] then
		return { mode = "waiting" }
	end
	local reason = visitors[userId]
	if reason then
		return { mode = "leaving", reason = reason }
	end
	return nil
end

local function publish()
	for _, player in Players:GetPlayers() do
		local view = viewFor(player.UserId)
		if view then
			local encoded = game:GetService("HttpService"):JSONEncode(view)
			if published[player.UserId] ~= encoded then
				published[player.UserId] = encoded
				PlayerData.set(player, FirstKnockService.DATA_NAME, view)
			end
		end
	end
end

-- Arrival: the platform decided where this player belongs ---------------------------------------

local function onArrival(userId: number, decision: any)
	if decision.action == "stay" and decision.reason == "tutorialIncomplete" then
		if runner == nil or (runner :: Run).userId == userId then
			startRun(userId)
		else
			waiting[userId] = 0 -- relocated on the next tick
		end
	else
		visitors[userId] = tostring(decision.reason)
	end
end

local function tick()
	local server = platform()
	if not server then
		return
	end
	TutorialSessions.tick(server)
	local t = now()
	for userId, nextAt in waiting do
		if t >= nextAt then
			waiting[userId] = t + FirstKnockService.RELOCATE_RETRY
			task.spawn(function()
				if TutorialSessions.relocate(server, userId) then
					print(
						string.format("[FirstKnock] %d sent to their own Tutorial server", userId)
					)
				end
			end)
		end
	end
end

function FirstKnockService.start()
	world = FirstKnockWorld.build()
	MatchRuntime.mountWorld(world.map, function(simulationWorld)
		simulationWorld.spawnFor = spawnFor
		simulationWorld.respawnFor = spawnFor
	end)
	-- Respawns land on the runner's current station; Roblox's Reset Character works everywhere and
	-- is switched off by the client only for the reward and the gate.
	StarterPlayer.CharacterWalkSpeed = 16
	Players.RespawnTime = 1.5
	KeepThePumpkinRules.setActive(false)
	-- Wait for the pumpkin to be tracked before hooking it.
	for _ = 1, 100 do
		if Simulation.getObjective() then
			break
		end
		task.wait(0.1)
	end
	installHooks()
	resetWorld()
	spawnDisplays()
	MatchRuntime.bindBodies(bodyFor, loadoutFor)
	PlatformSystem.onArrival(onArrival)
	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function(character)
			local run = runner
			if run and run.userId == player.UserId then
				bindBody(run, character)
			end
		end)
	end)
	for _, player in Players:GetPlayers() do
		player.CharacterAdded:Connect(function(character)
			local run = runner
			if run and run.userId == player.UserId then
				bindBody(run, character)
			end
		end)
	end
	Players.PlayerRemoving:Connect(function(player)
		local userId = player.UserId
		local run = runner
		if run and run.userId == userId and Objective.holderId() == userId then
			Objective.reset(now())
		end
		waiting[userId] = nil
		visitors[userId] = nil
		published[userId] = nil
		endRun(userId)
	end)
	print("[FirstKnock] Tutorial place ready")
	local sinceTick = 0
	while true do
		local dt = task.wait(FirstKnockService.STEP_SECONDS)
		local run = runner
		if run then
			local ok, problem = pcall(observe, run)
			if not ok then
				warn("[FirstKnock] observe failed: " .. tostring(problem))
			end
			-- The holder's body went away (Reset Character, a respawn): the pumpkin goes home.
			local holder = Objective.holderId()
			if holder == run.userId and not actorOf(run.userId) then
				Objective.reset(now())
			end
		end
		sinceTick += dt
		if sinceTick >= 1 then
			sinceTick = 0
			local ok, problem = pcall(tick)
			if not ok then
				warn("[FirstKnock] tick failed: " .. tostring(problem))
			end
		end
		publish()
	end
end

-- Dev tools (Systems/DevInspectorSystem): the runner's server-side state, read-only.
function FirstKnockService.debugState(): { [string]: any }
	local run = runner
	local current = session()
	return {
		runner = if run then run.userId else nil,
		stage = if current then current.flow.stage else nil,
		completion = if current then current.completion else nil,
		transfer = if current then current.transfer else nil,
		door = if run then run.door else nil,
		dash = if run then run.dash.phase else nil,
		dashAttempts = if run then run.dash.attempts else nil,
		finalRunning = if run then run.finalRunning else nil,
		waiting = waiting,
	}
end

return FirstKnockService
