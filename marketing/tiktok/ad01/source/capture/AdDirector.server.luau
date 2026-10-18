--!strict
-- MARKETING CAPTURE ONLY (marketing/tiktok/ad01/source/capture.project.json). No production
-- project mounts this file.
--
-- Fills a Studio Play session with server-owned monsters for the TikTok ad. Each one is a real
-- simulation actor made by the existing harness primitive (CharacterService.spawnDummy). It is
-- driven only through the inputs the production simulation already reads: Humanoid:Move for
-- walking, and the harness hooks `tGrab` and `tAbility` for grabbing and attacking. Every hit,
-- knock-loose, carry, Pounce, Bat Burst and Lit Fuse is the real game.
--
-- Control: ServerStorage.AdDirector (BindableFunction), invoked from Studio's command bar or MCP:
--   spawn  {id, monster, at={x,y,z}, yaw}     a dummy monster (skin = the monster's default)
--   place  {id, at, yaw}                      teleport a dummy
--   role   {id, mode, ...}                    behaviour (see `step`)
--   pumpkin {at}                              put the loose pumpkin somewhere
--   give   {id}                               move the loose pumpkin onto a dummy and grab it
--   reset  {}                                 pumpkin back on its shrine
--   clear  {}                                 remove every dummy
--   state  {}                                 positions, holder, round phase
-- ReplicatedStorage.AdCapture (Configuration) carries the camera settings for AdCamera and the
-- live `holder` name; `punch` counts heavy hits for the camera's impact punch.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Gameplay = Shared:WaitForChild("Gameplay")
local Context = require(Gameplay:WaitForChild("Context")) :: any
local Actor = require(Gameplay:WaitForChild("Actor")) :: any
local Objective = require(Gameplay:WaitForChild("Objective")) :: any
local Loadout = require(Shared:WaitForChild("Catalog"):WaitForChild("Loadout")) :: any
local Server = ServerScriptService:WaitForChild("Server")
local CharacterService =
	require(Server:WaitForChild("Characters"):WaitForChild("CharacterService")) :: any

-- Reused across hot reloads: the client camera keeps its reference.
local capture = ReplicatedStorage:FindFirstChild("AdCapture") :: Configuration?
if not capture then
	local made = Instance.new("Configuration")
	made.Name = "AdCapture"
	made:SetAttribute("hud", false)
	made:SetAttribute("camMode", "game")
	made:SetAttribute("punch", 0)
	made:SetAttribute("holder", "")
	made.Parent = ReplicatedStorage
	capture = made
end
assert(capture)

-- Long rounds for capture: the Live length is read once when Live starts.
task.spawn(function()
	local map = workspace:WaitForChild("Map", 60)
	if map then
		map:SetAttribute("DevLiveSeconds", 1800)
	end
end)

type Brain = {
	id: number,
	model: Model,
	mode: string, -- idle | goto | path | chase | hold
	point: Vector3?,
	path: { Vector3 }?,
	loop: boolean,
	pathIndex: number,
	target: string?, -- a dummy id as text, "holder", "pumpkin", or a player name
	offset: Vector3, -- added to the chase target (world studs): flanking formations
	abilityAt: number?, -- fire the ability once when the target is this close
	abilityDelay: number,
	fired: boolean,
	autoGrab: boolean,
	waitLoose: boolean, -- stand still until the pumpkin is loose
	abilityWhenLoose: boolean, -- only fire the ability while the pumpkin is loose
	speedScale: number,
	stopAt: number,
	jumpEvery: number?,
	lastJump: number,
	lastGrab: number,
	stuck: number, -- seconds spent pushing without moving (auto-jump over plinths and kerbs)
}

local brains: { [number]: Brain } = {}

local function v3(t: any): Vector3
	return Vector3.new(t[1] or t.x or 0, t[2] or t.y or 0, t[3] or t.z or 0)
end

local function rootOf(model: Model?): BasePart?
	if not model then
		return nil
	end
	return model:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function pumpkinPart(): BasePart?
	local obj = Context.objective
	return if obj then obj.part else nil
end

local function holderModel(): Model?
	local id = Objective.holderId()
	if id == 0 then
		return nil
	end
	local actor = Context.actors[id]
	return if actor then actor.model else nil
end

local function targetPosition(target: string?): Vector3?
	if not target then
		return nil
	end
	if target == "pumpkin" then
		local part = pumpkinPart()
		return if part then part.Position else nil
	elseif target == "holder" then
		local root = rootOf(holderModel())
		return if root then root.Position else nil
	end
	local id = tonumber(target)
	if id then
		local actor = Context.actors[id]
		return if actor then actor.root.Position else nil
	end
	local player = Players:FindFirstChild(target) :: Player?
	local root = rootOf(player and player.Character)
	return if root then root.Position else nil
end

local function place(model: Model, at: Vector3, yaw: number?)
	local cf = CFrame.new(at) * CFrame.Angles(0, math.rad(yaw or 0), 0)
	model:PivotTo(cf)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.AssemblyLinearVelocity = Vector3.zero
			part.AssemblyAngularVelocity = Vector3.zero
		end
	end
end

local nextId = 9001

local function spawn(args: any): string
	local id = args.id or nextId
	nextId = math.max(nextId, id) + 1
	if brains[id] then
		brains[id].model:Destroy()
		brains[id] = nil
	end
	local loadout = Loadout.defaultFor(args.monster)
	assert(loadout, "no default loadout for " .. tostring(args.monster))
	local at = v3(args.at)
	local model = CharacterService.spawnDummy(id, loadout.monster, loadout.attack, CFrame.new(at))
	model:SetAttribute("skn", args.skin or loadout.skin)
	model:SetAttribute("AdDummy", true)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
	brains[id] = {
		id = id,
		model = model,
		mode = "idle",
		loop = false,
		pathIndex = 1,
		abilityDelay = 0,
		fired = false,
		autoGrab = false,
		waitLoose = false,
		abilityWhenLoose = false,
		offset = Vector3.zero,
		speedScale = 1,
		stopAt = 1.5,
		lastJump = 0,
		lastGrab = 0,
		stuck = 0,
	}
	-- The simulation moves a new actor to its spawn marker on its first step; put it back after.
	task.spawn(function()
		local deadline = os.clock() + 5
		while model.Parent and model:GetAttribute("spawned") ~= true and os.clock() < deadline do
			task.wait()
		end
		task.wait()
		if model.Parent then
			place(model, at, args.yaw)
		end
	end)
	return string.format(
		"spawned %s as %d (%s/%s)",
		args.monster,
		id,
		loadout.attack,
		args.skin or loadout.skin
	)
end

local function setRole(args: any): string
	local brain = brains[args.id]
	assert(brain, "no dummy " .. tostring(args.id))
	brain.mode = args.mode or brain.mode
	brain.point = if args.point then v3(args.point) else brain.point
	if args.path then
		local path = {}
		for _, p in args.path do
			table.insert(path, v3(p))
		end
		brain.path = path
		brain.pathIndex = 1
	end
	brain.loop = args.loop == true
	brain.target = if args.target ~= nil then tostring(args.target) else nil
	brain.abilityAt = args.abilityAt
	brain.abilityDelay = args.abilityDelay or 0
	brain.fired = false
	-- Every role call starts from the defaults: nothing carries over from an earlier take.
	brain.autoGrab = args.autoGrab == true
	brain.offset = if args.offset then v3(args.offset) else Vector3.zero
	brain.waitLoose = args.waitLoose == true
	brain.abilityWhenLoose = args.abilityWhenLoose == true
	brain.speedScale = args.speedScale or 1
	brain.stopAt = args.stopAt or 1.5
	brain.jumpEvery = args.jumpEvery
	return "ok"
end

local OPS: { [string]: (any) -> any } = {}

OPS.spawn = spawn
OPS.role = setRole

function OPS.place(args: any)
	local brain = brains[args.id]
	assert(brain, "no dummy " .. tostring(args.id))
	place(brain.model, v3(args.at), args.yaw)
	return "ok"
end

function OPS.pumpkin(args: any)
	local part = pumpkinPart()
	assert(part, "no pumpkin")
	if Objective.holderId() ~= 0 then
		return "held"
	end
	part.CFrame = CFrame.new(v3(args.at))
	part.AssemblyLinearVelocity = Vector3.zero
	return "ok"
end

function OPS.give(args: any)
	local brain = brains[args.id]
	assert(brain, "no dummy " .. tostring(args.id))
	local part = pumpkinPart()
	assert(part, "no pumpkin")
	if Objective.holderId() ~= 0 then
		Objective.reset(time())
		task.wait(0.2)
	end
	local root = rootOf(brain.model) :: BasePart
	part.CFrame = CFrame.new(root.Position + root.CFrame.LookVector * 2)
	part.AssemblyLinearVelocity = Vector3.zero
	brain.model:SetAttribute("lockEnd", 0)
	brain.model:SetAttribute("tGrab", 1)
	return "ok"
end

function OPS.player(args: any)
	local player = Players:GetPlayers()[1]
	local character = player and player.Character
	assert(character, "no player character")
	place(character, v3(args.at), args.yaw)
	return "ok"
end

function OPS.reset(_args: any)
	Objective.reset(time())
	return "ok"
end

function OPS.clear(_args: any)
	for id, brain in brains do
		brain.model:Destroy()
		brains[id] = nil
	end
	return "ok"
end

function OPS.state(_args: any)
	local out = {}
	local part = pumpkinPart()
	table.insert(
		out,
		string.format(
			"t=%.2f holder=%d pumpkin=%s",
			time(),
			Objective.holderId(),
			if part then tostring(part.Position) else "nil"
		)
	)
	for id, brain in brains do
		local root = rootOf(brain.model)
		table.insert(
			out,
			string.format(
				"%d %s mode=%s at=%s",
				id,
				tostring(brain.model:GetAttribute("mon")),
				brain.mode,
				if root then tostring(root.Position) else "?"
			)
		)
	end
	return table.concat(out, "\n")
end

local oldApi = ServerStorage:FindFirstChild("AdDirector")
if oldApi then
	oldApi:Destroy()
end
local api = Instance.new("BindableFunction")
api.Name = "AdDirector"
api.OnInvoke = function(op: string, args: any)
	local fn = OPS[op]
	assert(fn, "unknown op " .. tostring(op))
	return fn(args or {})
end
api.Parent = ServerStorage

-- Behaviour -----------------------------------------------------------------------------------

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function step(brain: Brain, now: number)
	local actor = Context.actors[brain.id]
	if not actor then
		return
	end
	local humanoid = actor.humanoid :: Humanoid
	local root = actor.root :: BasePart
	if not Actor.canAct(actor, now) then
		return
	end

	local loose = Objective.holderId() == 0
	local goal: Vector3? = nil
	if brain.waitLoose and not loose then
		goal = nil
	elseif brain.mode == "goto" then
		goal = brain.point
	elseif brain.mode == "path" and brain.path then
		local path = brain.path
		local point = path[brain.pathIndex]
		if point and flat(point - root.Position).Magnitude < 2.5 then
			brain.pathIndex += 1
			if brain.pathIndex > #path then
				brain.pathIndex = if brain.loop then 1 else #path + 1
			end
			point = path[brain.pathIndex]
		end
		goal = point
	elseif brain.mode == "chase" then
		local at = targetPosition(brain.target)
		goal = if at then at + brain.offset else nil
	end

	if goal then
		local offset = flat(goal - root.Position)
		local distance = offset.Magnitude
		if distance > brain.stopAt then
			humanoid:Move(offset.Unit * math.clamp(brain.speedScale, 0, 1))
			if flat(root.AssemblyLinearVelocity).Magnitude < 3 then
				brain.stuck += 1 / 60
				if brain.stuck > 0.2 then
					brain.stuck = 0
					humanoid.Jump = true
				end
			else
				brain.stuck = 0
			end
		else
			humanoid:Move(Vector3.zero)
		end
		if
			brain.abilityAt
			and not brain.fired
			and distance <= brain.abilityAt
			and (loose or not brain.abilityWhenLoose)
		then
			brain.fired = true
			if brain.abilityDelay > 0 then
				task.delay(brain.abilityDelay, function()
					brain.model:SetAttribute("tAbility", 1)
				end)
			else
				brain.model:SetAttribute("tAbility", 1)
			end
		end
	else
		humanoid:Move(Vector3.zero)
	end

	if brain.jumpEvery and now - brain.lastJump > brain.jumpEvery then
		brain.lastJump = now
		humanoid.Jump = true
	end

	if brain.autoGrab and Objective.holderId() == 0 and now - brain.lastGrab > 0.15 then
		local part = pumpkinPart()
		if part and (part.Position - root.Position).Magnitude < 6.5 then
			brain.lastGrab = now
			brain.model:SetAttribute("tGrab", 1)
		end
	end
end

local lastRag: { [Model]: number } = {}

RunService.Heartbeat:Connect(function()
	local now = time()
	for _, brain in brains do
		if brain.model.Parent then
			step(brain, now)
		end
	end
	local holder = holderModel()
	local name = if holder then holder.Name else ""
	if capture:GetAttribute("holder") ~= name then
		capture:SetAttribute("holder", name)
	end
	-- Heavy hits (a ragdoll starting on any actor) drive the camera's impact punch.
	for _, actor in Context.actors do
		local ragEnd = actor.model:GetAttribute("ragEnd")
		if typeof(ragEnd) == "number" and ragEnd > now and lastRag[actor.model] ~= ragEnd then
			if (lastRag[actor.model] or 0) < now then
				capture:SetAttribute("punch", (capture:GetAttribute("punch") :: number) + 1)
				capture:SetAttribute("punchAt", actor.model.Name)
			end
			lastRag[actor.model] = ragEnd
		end
	end
end)

print("[AdDirector] ready")
