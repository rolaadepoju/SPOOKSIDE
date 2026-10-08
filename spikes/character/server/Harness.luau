--!strict
-- Character-framework spike: server test harness. Throwaway. Required fresh from Studio
-- execute_luau calls, so it only uses instances, tags and attributes (never Sim internals).
-- Uses the greybox TEST-ONLY hooks: tHit (1 light, 2 heavy), tAbility, tGrab.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Harness = {}

local ORIGIN = Vector3.new(1400, 60, 0) -- greybox SimConfig.ARENA_ORIGIN

function Harness.actor(name: string): Model?
	if name == "player" then
		local player = Players:GetPlayers()[1]
		return player and player.Character
	end
	for _, model in CollectionService:GetTagged("SpikeActor") do
		if model.Name == name then
			return model :: Model
		end
	end
	return nil
end

function Harness.pumpkin(): BasePart?
	return CollectionService:GetTagged("SpikeObjective")[1] :: BasePart?
end

local function root(model: Model): BasePart
	return model:FindFirstChild("HumanoidRootPart") :: BasePart
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Puts an actor at a clean spot facing +X (so "backwards" knockback goes toward -X).
function Harness.place(model: Model, offset: Vector3)
	local r = root(model)
	r.CFrame = CFrame.lookAt(
		ORIGIN + offset + Vector3.new(0, 3.2, 0),
		ORIGIN + offset + Vector3.new(1, 3.2, 0)
	)
	r.AssemblyLinearVelocity = Vector3.zero
	r.AssemblyAngularVelocity = Vector3.zero
end

-- Knocks an actor and measures horizontal travel and (for heavy) ragdoll duration.
function Harness.knock(
	model: Model,
	tier: number
): {
	distance: number,
	ragdolled: boolean,
	ragdollSeconds: number,
	uprightAfter: boolean,
}
	local r = root(model)
	local start = r.Position
	local ragStart: number? = nil
	local ragSeconds = 0
	local ragdolled = false
	model:SetAttribute("tHit", tier)
	local t0 = os.clock()
	while os.clock() - t0 < 2.4 do
		RunService.Heartbeat:Wait()
		local ragEnd = model:GetAttribute("ragEnd")
		local active = typeof(ragEnd) == "number" and ragEnd > 0
		if active and not ragStart then
			ragStart = os.clock()
			ragdolled = true
		elseif not active and ragStart and ragSeconds == 0 then
			ragSeconds = os.clock() - ragStart
		end
	end
	return {
		distance = flat(r.Position - start).Magnitude,
		ragdolled = ragdolled,
		ragdollSeconds = ragSeconds,
		uprightAfter = r.CFrame.UpVector.Y > 0.5,
	}
end

-- Moves the loose pumpkin next to an actor and asks it to grab. Returns the holder id.
function Harness.carry(model: Model): number
	local pumpkin = Harness.pumpkin()
	if not pumpkin then
		return -1
	end
	local r = root(model)
	pumpkin.CFrame = CFrame.new(r.Position + r.CFrame.LookVector * 2 - Vector3.new(0, 1.5, 0))
	pumpkin.AssemblyLinearVelocity = Vector3.zero
	task.wait(0.2)
	model:SetAttribute("tGrab", 1)
	task.wait(0.6)
	local holder = pumpkin:GetAttribute("holder")
	return if typeof(holder) == "number" then holder else 0
end

-- One pass of the motion suite on the dummies: carry, heavy hit while carrying (forced drop and
-- ragdoll), light hit, ability, and a heavy hit on the player. Returns a summary line.
function Harness.motionSuite(): string
	local dummy = Harness.actor("Dummy")
	local mover = Harness.actor("MovingDummy")
	local player = Harness.actor("player")
	if not (dummy and mover and player) then
		return "missing actors"
	end
	local lines = {}
	Harness.place(dummy, Vector3.new(-10, 0, 10))
	Harness.place(player, Vector3.new(-10, 0, -10))
	task.wait(1)
	local holder = Harness.carry(dummy)
	table.insert(lines, "dummy carry holder=" .. holder)
	local heavy = Harness.knock(dummy, 2)
	table.insert(
		lines,
		string.format(
			"dummy heavy: %.2f studs ragdoll=%s %.2fs upright=%s",
			heavy.distance,
			tostring(heavy.ragdolled),
			heavy.ragdollSeconds,
			tostring(heavy.uprightAfter)
		)
	)
	local pumpkin = Harness.pumpkin()
	table.insert(
		lines,
		"after heavy holder=" .. tostring(pumpkin and pumpkin:GetAttribute("holder"))
	)
	local light = Harness.knock(mover, 1)
	table.insert(
		lines,
		string.format(
			"mover light: %.2f studs ragdoll=%s",
			light.distance,
			tostring(light.ragdolled)
		)
	)
	dummy:SetAttribute("tAbility", 1)
	mover:SetAttribute("tAbility", 1)
	task.wait(1.5)
	local playerHeavy = Harness.knock(player, 2)
	table.insert(
		lines,
		string.format(
			"player heavy: %.2f studs ragdoll=%s %.2fs upright=%s",
			playerHeavy.distance,
			tostring(playerHeavy.ragdolled),
			playerHeavy.ragdollSeconds,
			tostring(playerHeavy.uprightAfter)
		)
	)
	return table.concat(lines, "\n")
end

-- Repeated identical trials for the neutrality comparison (dummy only, server-simulated).
function Harness.neutrality(trials: number): string
	local dummy = Harness.actor("Dummy")
	if not dummy then
		return "no dummy"
	end
	local heavy, light, ragTimes = {}, {}, {}
	local mass = root(dummy).AssemblyMass
	for _ = 1, trials do
		Harness.place(dummy, Vector3.new(10, 0, 0))
		task.wait(0.8)
		local h = Harness.knock(dummy, 2)
		table.insert(heavy, h.distance)
		table.insert(ragTimes, h.ragdollSeconds)
		Harness.place(dummy, Vector3.new(10, 0, 0))
		task.wait(1.0)
		local l = Harness.knock(dummy, 1)
		table.insert(light, l.distance)
	end
	local function stats(list: { number }): string
		local lo, hi, sum = math.huge, -math.huge, 0
		for _, v in list do
			lo = math.min(lo, v)
			hi = math.max(hi, v)
			sum += v
		end
		return string.format("mean %.3f [%.3f..%.3f]", sum / #list, lo, hi)
	end
	return string.format(
		"mass=%.4f | heavy %s | light %s | ragdoll s %s",
		mass,
		stats(heavy),
		stats(light),
		stats(ragTimes)
	)
end

-- Spatial queries must never return visual parts.
function Harness.queryCheck(): string
	local hits, visual = 0, 0
	for _, model in CollectionService:GetTagged("SpikeActor") do
		local r = root(model :: Model)
		local params = OverlapParams.new()
		for _, part in workspace:GetPartBoundsInRadius(r.Position, 6, params) do
			hits += 1
			if
				part:GetAttribute("cosmetic") == true
				or part.Parent and part.Parent.Name == "Skin"
			then
				visual += 1
			end
		end
		local ray = workspace:Raycast(r.Position + Vector3.new(0, 10, 0), Vector3.new(0, -20, 0))
		if
			ray
			and (
				ray.Instance:GetAttribute("cosmetic") == true
				or ray.Instance.Parent and ray.Instance.Parent.Name == "Skin"
			)
		then
			visual += 1
		end
	end
	return string.format("overlap hits=%d, visual parts returned=%d", hits, visual)
end

return Harness
