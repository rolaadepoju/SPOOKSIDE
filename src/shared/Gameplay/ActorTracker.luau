--!strict
-- Builds Actor records for tagged character models, outside the simulation step: the step may
-- only touch Simulation Access members, so every instance reference is cached here.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local Actor = require(script.Parent.Actor)
local Config = require(script.Parent.Config)
local Context = require(script.Parent.Context)
local Types = require(script.Parent.Types)

type Actor = Types.Actor

local ActorTracker = {}

local function build(model: Model): Actor?
	local id = model:GetAttribute("aid")
	if typeof(id) ~= "number" then
		return nil
	end
	local root = model:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	local humanoid = model:WaitForChild("Humanoid", 10) :: Humanoid?
	if not root or not humanoid then
		return nil
	end
	local carryAttachment = root:WaitForChild(Config.CARRY_ATTACHMENT, 10) :: Attachment?
	if not carryAttachment then
		return nil
	end

	local joints: { AnimationConstraint } = {}
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("AnimationConstraint") and descendant.Name ~= "Root" then
			table.insert(joints, descendant)
		end
	end
	local limbs: { BasePart } = {}
	local limbCollide: { [BasePart]: boolean } = {}
	for _, child in model:GetChildren() do
		-- Skin parts parented to the character are cosmetic, never ragdoll limbs.
		if child:IsA("BasePart") and child ~= root and child:GetAttribute("cosmetic") ~= true then
			table.insert(limbs, child)
			limbCollide[child] = child.CanCollide
		end
	end

	local world = Context.requireWorld()
	local player = Players:GetPlayerFromCharacter(model)
	local dash, heavyDash, grab, ability, resetKey = nil, nil, nil, nil, nil
	local monsterKeys: { InputAction } = {}
	if player then
		local context = player:WaitForChild(world.inputContext, 10)
		if context then
			dash = context:WaitForChild("Dash", 10) :: InputAction?
			grab = context:WaitForChild("Grab", 10) :: InputAction?
			ability = context:WaitForChild("Ability", 10) :: InputAction?
			-- Debug actions exist only in test harnesses; don't stall without them.
			heavyDash = context:FindFirstChild("HeavyDash") :: InputAction?
			resetKey = context:FindFirstChild("DebugReset") :: InputAction?
			for index in world.debugMonsterKeys or {} do
				local key = context:FindFirstChild("Monster" .. index) :: InputAction?
				if key then
					table.insert(monsterKeys, key)
				end
			end
		end
	end

	return {
		id = id,
		model = model,
		root = root,
		humanoid = humanoid,
		player = player,
		dash = dash,
		heavyDash = heavyDash,
		grab = grab,
		ability = ability,
		monsterKeys = monsterKeys,
		resetKey = resetKey,
		joints = joints,
		limbs = limbs,
		limbCollide = limbCollide,
		carryAttachment = carryAttachment,
		spawnCFrame = world.spawnFor(id),
		moving = model:GetAttribute("moving") == true,
	}
end

function ActorTracker.track()
	local function onAdded(instance: Instance)
		if not instance:IsA("Model") then
			return
		end
		task.spawn(function()
			local actor = build(instance)
			if actor and instance.Parent then
				Context.actors[actor.id] = actor
				Context.log(
					string.format(
						"actor %d registered as %s (%d joints, %d limbs)",
						actor.id,
						Actor.monsterOf(actor),
						#actor.joints,
						#actor.limbs
					)
				)
			end
		end)
	end
	local function onRemoved(instance: Instance)
		for id, actor in Context.actors do
			if actor.model == instance then
				Context.actors[id] = nil
			end
		end
	end
	CollectionService:GetInstanceAddedSignal(Context.ACTOR_TAG):Connect(onAdded)
	CollectionService:GetInstanceRemovedSignal(Context.ACTOR_TAG):Connect(onRemoved)
	for _, instance in CollectionService:GetTagged(Context.ACTOR_TAG) do
		onAdded(instance)
	end
end

return table.freeze(ActorTracker)
