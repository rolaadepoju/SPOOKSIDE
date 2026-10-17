--!strict
-- Production character bodies (rig contract): every player is a clone of ONE frozen R15
-- gameplay template, never their avatar, so hitboxes, mass and carry point are identical for every
-- monster and skin. Skins are client-only visuals. Proven in the character spike
-- (spikes/character/server/init.server.luau); this is the production home of that setup.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local Gameplay = ReplicatedStorage.Shared.Gameplay
local Actor = require(Gameplay.Actor)
local GameplayConfig = require(Gameplay.Config)
local Simulation = require(Gameplay.Simulation)

local CharacterService = {}

local templateReference: Model? = nil

local function buildTemplate(): Model
	local description = Instance.new("HumanoidDescription")
	for property, value in GameplayConfig.TEMPLATE_SCALES do
		(description :: any)[property] = value
	end
	local model = Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R15)
	model.Name = "StarterCharacter"
	-- Every R15 part holds a layered-clothing WrapTarget named like the part, which collides with
	-- skin bones named after the contract bones. The gameplay body never wears layered clothing.
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("WrapTarget") then
			descendant:Destroy()
		end
	end
	return model
end

-- Installs the template as the place's StarterCharacter (players spawn as it).
function CharacterService.installTemplate()
	if templateReference then
		return
	end
	-- With appearance loading on, Roblox dresses even a StarterCharacter in the player's avatar
	-- (clothing and accessories over the monster skin). The body is never the avatar.
	StarterPlayer.LoadCharacterAppearance = false
	local template = buildTemplate()
	template.Parent = StarterPlayer
	local reference = template:Clone()
	reference.Name = "SS_GameplayRig"
	reference.Parent = ServerStorage
	templateReference = reference
end

-- Turns a character model into a simulation actor: catalog monster and attack, carry point,
-- collision group, actor id and tag. `actorId` is the player's UserId (dummies use their own).
-- `skin` (catalog skin id) is published as "skn" for client presentation only; it never touches
-- the gameplay body.
function CharacterService.prepare(
	model: Model,
	actorId: number,
	monster: string,
	attack: string,
	skin: string?
)
	local root = model:WaitForChild("HumanoidRootPart") :: BasePart
	model:SetAttribute("mon", monster)
	model:SetAttribute("atk", attack)
	model:SetAttribute("skn", skin)
	local carry = (root:FindFirstChild(GameplayConfig.CARRY_ATTACHMENT) :: Attachment?)
		or Instance.new("Attachment")
	carry.Name = GameplayConfig.CARRY_ATTACHMENT
	carry.Position = Actor.carryOffsetFor(monster)
	carry.Parent = root
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.CollisionGroup = Simulation.CHARACTER_GROUP
		end
	end
	model:SetAttribute("aid", actorId)
	model:AddTag(Simulation.ACTOR_TAG)
end

-- A Hub social body (docs/architecture/HUB_HOSTED_CASUAL.md): the same frozen gameplay template,
-- presented as the player's monster and skin, but never a simulation actor: no actor id, no actor
-- tag, no carry point. It cannot grab or score, its attacks do nothing and nothing can hit it.
-- Entering the Hub's Casual round respawns the player as an actor (CharacterService.prepare).
function CharacterService.prepareSocial(model: Model, monster: string, skin: string?)
	model:SetAttribute("mon", monster)
	model:SetAttribute("skn", skin)
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.CollisionGroup = Simulation.CHARACTER_GROUP
		end
	end
	model:AddTag(Simulation.SOCIAL_TAG)
end

-- The Locker's equip, shown at once (no respawn, reset, match or teleport): a social body takes the
-- newly equipped monster and skin, and the client presentation reskins it from the attributes.
-- Only a social body: a simulation actor's monster is its round's locked loadout and is never
-- swapped here. Returns whether a social body took it.
function CharacterService.wearSocial(player: Player, monster: string, skin: string?): boolean
	local character = player.Character
	if not character or not character:HasTag(Simulation.SOCIAL_TAG) then
		return false
	end
	character:SetAttribute("mon", monster)
	character:SetAttribute("skn", skin)
	return true
end

-- A validated Hub emote, shown on every client: `emt` is the catalog item id and `emn` a counter that
-- changes on each play (clients play the clip when `emn` changes, never for the value they join
-- with). Only a social body that wears `monster` takes it: a gameplay actor never emotes, so an
-- emote can neither alter a round nor move the hull (it is an animation, not a state).
local emoteCounter = 0
function CharacterService.playEmote(player: Player, monster: string, itemId: string): boolean
	local character = player.Character
	if not character or not character:HasTag(Simulation.SOCIAL_TAG) then
		return false
	end
	if character:GetAttribute("mon") ~= monster then
		return false
	end
	emoteCounter += 1
	character:SetAttribute("emt", itemId)
	character:SetAttribute("emn", emoteCounter)
	return true
end

-- A display monster (the Yard's Monster Hall): the same frozen template as a social body, anchored
-- where it stands. Never a simulation actor: it cannot grab, score, attack or be hit, and it never
-- streams out (the client presents it as `monster` in `skin`).
function CharacterService.spawnDisplay(
	name: string,
	monster: string,
	skin: string?,
	at: CFrame
): Model
	local reference = templateReference
	assert(reference, "installTemplate first")
	local display = reference:Clone()
	display.Name = name
	display:PivotTo(at)
	CharacterService.prepareSocial(display, monster, skin)
	local humanoid = display:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
	local root = display:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		root.Anchored = true
	end
	display.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	display.Parent = workspace
	return display
end

-- A server-owned test body (harness dummies, bots later).
function CharacterService.spawnDummy(
	actorId: number,
	monster: string,
	attack: string,
	at: CFrame
): Model
	local reference = templateReference
	assert(reference, "installTemplate first")
	local dummy = reference:Clone()
	dummy.Name = "Dummy" .. actorId
	dummy:PivotTo(at)
	CharacterService.prepare(dummy, actorId, monster, attack)
	dummy.Parent = workspace
	return dummy
end

return CharacterService
