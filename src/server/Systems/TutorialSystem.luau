--!strict
-- Invokes the tutorial (C-12) on places that run the Beginner experience: every half second it
-- observes each player's monster from server state (Tutorial/TutorialObserver: the simulation's
-- model attributes, the humanoid, the possession tracker, the Keep scores, the match phase) and
-- records the resulting events with Tutorial/TutorialFlow through the normal profile port. Nothing
-- a client sends can complete a stage, except the reveal beat (`tutorial.introSeen`, intro only).
--
-- Publishes Player.SpkData.Tutorial for that player's prompt and first pick (D-05: the first
-- monster is chosen before the tutorial). Beginner places and places outside PlaceConfig (local
-- test places) only; never the Hub, Router or a Match server.
--
-- Slice note: the Yard (practice stations, scarecrows) does not exist yet, so the stages complete
-- in a real Beginner match with the same server-observed events the Yard will use.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local KeepThePumpkinRules = require(Shared.Gameplay.KeepThePumpkinRules)
local Simulation = require(Shared.Gameplay.Simulation)
local TutorialFlow = require(Shared.Tutorial.TutorialFlow)
local TutorialObserver = require(Shared.Tutorial.TutorialObserver)
local Server = script.Parent.Parent
local AnalyticsService = require(Server.Analytics.AnalyticsService)
local PlayerData = require(Server.PlayerData)
local ProfileService = require(Server.Profile.ProfileService)
local PlatformSystem = require(script.Parent.PlatformSystem)

local TutorialSystem = {}

TutorialSystem.TICK_SECONDS = 0.5

type Watch = {
	memory: TutorialObserver.Memory,
	origin: Vector3?,
	jumped: boolean,
	published: string,
	startedAt: number,
	jumpConnection: RBXScriptConnection?,
}

local watching: { [number]: Watch } = {}

local function runsTutorial(): boolean
	local role = PlatformSystem.role()
	return role == nil or role == "Beginner"
end

local function publish(player: Player, watch: Watch)
	local profile = ProfileService.get(player.UserId)
	if not profile then
		return
	end
	local status = TutorialFlow.status(profile)
	local stage = status.stage
	local view = {
		firstPick = profile.Loadout.Monster == nil and not profile.Tutorial.Completed,
		complete = status.complete,
		stage = stage and stage.id,
		action = stage and stage.action,
		index = status.index,
		total = status.total,
		progress = status.progress,
		amount = stage and stage.amount,
		monster = profile.Loadout.Monster,
	}
	local key = table.concat({
		tostring(view.firstPick),
		tostring(view.complete),
		tostring(view.stage),
		tostring(view.progress),
		tostring(view.monster),
	}, "|")
	if key ~= watch.published then
		watch.published = key
		PlayerData.set(player, "Tutorial", view)
	end
end

local function watchJumps(player: Player, watch: Watch)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	if watch.jumpConnection then
		watch.jumpConnection:Disconnect()
	end
	watch.jumpConnection = humanoid.StateChanged:Connect(function(_, new)
		if new == Enum.HumanoidStateType.Jumping then
			watch.jumped = true
		end
	end)
end

local function observe(player: Player, watch: Watch, phase: string?)
	local character = player.Character
	if not character then
		return
	end
	local actor = Simulation.getActorByModel(character)
	if not actor then
		return
	end
	local position = actor.root.Position
	local origin = watch.origin
	if not origin then
		watch.origin = position
		origin = position
	end
	-- Read without creating an entry (the tracker is the match's result source).
	local stats = KeepThePumpkinRules.state.tracker.players[actor.id]
	local dashAt = actor.model:GetAttribute("dEnd")
	local attackAt = actor.model:GetAttribute("abAt")
	local observation: TutorialObserver.Observation = {
		travelled = (position - origin).Magnitude,
		jumped = watch.jumped,
		dashAt = if typeof(dashAt) == "number" then dashAt else nil,
		attackAt = if typeof(attackAt) == "number" then attackAt else nil,
		grabs = if stats then stats.grabs else 0,
		throws = if stats then stats.throws else 0,
		possession = KeepThePumpkinRules.state.scores[actor.id] or 0,
		holding = KeepThePumpkinRules.state.tracker.holder == actor.id,
		heat = KeepThePumpkinRules.heatFraction(),
		matchFinished = phase == "Closed",
	}
	watch.jumped = false
	local loaded = ProfileService.get(player.UserId)
	local current = loaded and TutorialFlow.status(loaded).stage
	local events = TutorialObserver.events(watch.memory, observation, current and current.event)
	if #events == 0 then
		return
	end
	local completed: { string } = {}
	local finished = false
	ProfileService.port().update(player.UserId, function(profile)
		if profile.Tutorial.Completed then
			return nil
		end
		for _, item in events do
			local done, all = TutorialFlow.record(profile, item.event, item.amount)
			for _, id in done do
				table.insert(completed, id)
			end
			finished = finished or all
		end
		return nil
	end)
	for _, id in completed do
		AnalyticsService.emit("tutorial_step", { userId = player.UserId, step = id })
	end
	if finished then
		AnalyticsService.emit(
			"tutorial_complete",
			{ userId = player.UserId, seconds = math.floor(os.clock() - watch.startedAt) }
		)
	end
end

function TutorialSystem.start()
	if not runsTutorial() then
		return
	end
	local function add(player: Player)
		local watch: Watch = {
			memory = TutorialObserver.memory(),
			origin = nil,
			jumped = false,
			published = "",
			startedAt = os.clock(),
			jumpConnection = nil,
		}
		watching[player.UserId] = watch
		player.CharacterAdded:Connect(function()
			watch.origin = nil
			task.defer(watchJumps, player, watch)
		end)
		watchJumps(player, watch)
	end
	Players.PlayerAdded:Connect(add)
	for _, player in Players:GetPlayers() do
		add(player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		local watch = watching[player.UserId]
		if watch and watch.jumpConnection then
			watch.jumpConnection:Disconnect()
		end
		watching[player.UserId] = nil
	end)
	while true do
		task.wait(TutorialSystem.TICK_SECONDS)
		local state = ReplicatedStorage:FindFirstChild("MatchState")
		local phase = state and state:GetAttribute("Phase")
		for userId, watch in watching do
			local player = Players:GetPlayerByUserId(userId)
			local profile = ProfileService.get(userId)
			if player and profile and not ProfileService.isReadOnly(userId) then
				local ok, err = pcall(function(): any
					if not profile.Tutorial.Completed and profile.Loadout.Monster ~= nil then
						-- Slice: no reveal sequence exists yet, so the first pick is the reveal beat
						-- (the tutorial.introSeen intent completes the same stage once it does).
						if not profile.Tutorial.Steps.intro then
							ProfileService.port().update(userId, function(live)
								TutorialFlow.record(live, "IntroSeen")
								return nil
							end)
						end
						observe(player, watch, if typeof(phase) == "string" then phase else nil)
					end
					publish(player, watch)
					return nil
				end)
				if not ok then
					warn("[Tutorial] observe failed for " .. userId .. ": " .. tostring(err))
				end
			end
		end
	end
end

return TutorialSystem
