--!strict
-- DEV ONLY (production-test.project.json): measures each monster's real ability against other
-- simulation actors, with no second client. Set ReplicatedStorage attribute `SS_AbilityProbe` to a
-- monster id (or "all"); for each monster it spawns the attacker plus three Werewolf victims
-- straight ahead at 4, 9 and 14 studs, fires the attack through the ActorRules `tAbility` hook
-- (the same path FirstKnockService uses), and samples the victims for 3 s: who hit them
-- (Context.lastHitBy / lastHitKind), peak speed, displacement and the lowest walk speed (slows,
-- Modifiers.walkSpeed). The JSON result is written to
-- the ReplicatedStorage StringValue `SS_AbilityProbeResult` and printed. Nothing here ships.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Gameplay = Shared:WaitForChild("Gameplay")
local Context = require(Gameplay:WaitForChild("Context")) :: any
local Loadout = require(Shared:WaitForChild("Catalog"):WaitForChild("Loadout")) :: any
local Modifiers = require(Gameplay:WaitForChild("Modifiers")) :: any
local MonsterCatalog = require(Shared:WaitForChild("Catalog"):WaitForChild("MonsterCatalog")) :: any
local CharacterService = require(
	ServerScriptService:WaitForChild("Server")
		:WaitForChild("Characters")
		:WaitForChild("CharacterService")
) :: any

local ORIGIN = Vector3.new(-30, 3, 20)
local DISTANCES = { 4, 9, 14 }
local SAMPLE_SECONDS = 3

local nextId = 9500

local function spawnAt(monster: string, at: Vector3): (Model, number)
	nextId += 1
	local loadout = Loadout.defaultFor(monster)
	assert(loadout, "no default loadout for " .. monster)
	local model =
		CharacterService.spawnDummy(nextId, loadout.monster, loadout.attack, CFrame.new(at))
	model:SetAttribute("skn", loadout.skin)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	return model, nextId
end

-- The simulation moves a new actor to its spawn marker on its first step; put it back after.
local function settle(model: Model, at: Vector3)
	local deadline = os.clock() + 5
	while model.Parent and model:GetAttribute("spawned") ~= true and os.clock() < deadline do
		task.wait()
	end
	task.wait()
	model:PivotTo(CFrame.new(at)) -- faces -Z, toward the victims
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.AssemblyLinearVelocity = Vector3.zero
			part.AssemblyAngularVelocity = Vector3.zero
		end
	end
end

local function probe(monster: string): { [string]: any }
	local attacker, attackerId = spawnAt(monster, ORIGIN)
	local victims = {}
	for _, distance in DISTANCES do
		local at = ORIGIN + Vector3.new(0, 0, -distance)
		local model, id = spawnAt("werewolf", at)
		table.insert(victims, { model = model, id = id, at = at, distance = distance })
	end
	settle(attacker, ORIGIN)
	for _, victim in victims do
		settle(victim.model, victim.at)
	end
	task.wait(0.5)
	for _, victim in victims do
		Context.lastHitBy[victim.id] = nil
		Context.lastHitKind[victim.id] = nil
	end
	local startAbility = Context.lastAbilityAt[attackerId]
	attacker:SetAttribute("tAbility", 1)

	local rows = {}
	for _, victim in victims do
		rows[victim.id] = {
			distance = victim.distance,
			peakSpeed = 0,
			minWalk = math.huge,
			hitBy = nil,
			kind = nil,
		}
	end
	local attackerRoot = attacker:FindFirstChild("HumanoidRootPart") :: BasePart?
	local attackerTravel = 0
	local started = os.clock()
	while os.clock() - started < SAMPLE_SECONDS do
		for _, victim in victims do
			local row = rows[victim.id]
			local root = victim.model:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				row.peakSpeed = math.max(row.peakSpeed, root.AssemblyLinearVelocity.Magnitude)
				row.moved = (root.Position - victim.at).Magnitude
			end
			local actor = Context.actors[victim.id]
			if actor then
				-- Slows (Tangle Wrap, crow zones, puddles) never displace: read the walk speed.
				row.minWalk = math.min(row.minWalk, Modifiers.walkSpeed(actor, Context.clock))
			end
			if Context.lastHitBy[victim.id] == attackerId then
				row.hitBy = attackerId
				row.kind = Context.lastHitKind[victim.id]
			end
		end
		if attackerRoot then
			attackerTravel = math.max(attackerTravel, (attackerRoot.Position - ORIGIN).Magnitude)
		end
		task.wait()
	end

	local result = {
		monster = monster,
		abilityFired = Context.lastAbilityAt[attackerId] ~= startAbility,
		attackerTravel = math.floor(attackerTravel * 10) / 10,
		victims = {},
	}
	for _, victim in victims do
		local row = rows[victim.id]
		table.insert(result.victims, {
			distance = row.distance,
			hit = row.hitBy ~= nil,
			kind = row.kind,
			peakSpeed = math.floor(row.peakSpeed * 10) / 10,
			moved = math.floor((row.moved or 0) * 10) / 10,
			minWalk = if row.minWalk < math.huge then math.floor(row.minWalk * 10) / 10 else nil,
		})
		victim.model:Destroy()
	end
	attacker:Destroy()
	task.wait(0.5)
	return result
end

local function run(target: string)
	local monsters = {}
	if target == "all" then
		for _, def in MonsterCatalog.playable() do
			table.insert(monsters, def.id)
		end
	else
		table.insert(monsters, target)
	end
	local results = {}
	for _, monster in monsters do
		local ok, result = pcall(probe, monster)
		table.insert(
			results,
			if ok then result else { monster = monster, error = tostring(result) }
		)
	end
	local json = HttpService:JSONEncode(results)
	-- Attributes cap strings at 50 characters in this context: the JSON goes in a StringValue.
	local holder = ReplicatedStorage:FindFirstChild("SS_AbilityProbeResult") :: StringValue?
	if not holder then
		local made = Instance.new("StringValue")
		made.Name = "SS_AbilityProbeResult"
		made.Parent = ReplicatedStorage
		holder = made
	end
	assert(holder, "probe result holder")
	holder.Value = json
	print("[AbilityHitProbe] " .. json)
end

ReplicatedStorage:GetAttributeChangedSignal("SS_AbilityProbe"):Connect(function()
	local target = ReplicatedStorage:GetAttribute("SS_AbilityProbe")
	if typeof(target) == "string" and target ~= "" then
		ReplicatedStorage:SetAttribute("SS_AbilityProbe", "")
		task.spawn(run, target)
	end
end)
