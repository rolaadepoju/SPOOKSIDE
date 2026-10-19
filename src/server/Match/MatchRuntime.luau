--!strict
-- The shared match runtime's place setup (docs/architecture/HUB_HOSTED_CASUAL.md §2): one
-- implementation for every host, never duplicated. A dedicated Match server (Ranked, Custom), a
-- Beginner or test place, and a Hub's public Casual rotation all mount their map here: the map's
-- lighting profile and marker check, the collision groups, the frozen gameplay body, the pumpkin,
-- the authoritative simulation and the match service. Bodies follow the host's choice at every
-- spawn: a simulation actor, or (on a Hub) a social body that is never part of the match.

local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Gameplay = ReplicatedStorage.Shared.Gameplay
local MapContent = require(ReplicatedStorage.Shared.Maps.MapContent)
local MatchTypes = require(ReplicatedStorage.Shared.Match.MatchTypes)
local MapWorld = require(Gameplay.MapWorld)
local Simulation = require(Gameplay.Simulation)
local Server = script.Parent.Parent
local BodyDressing = require(Server.Characters.BodyDressing)
local CharacterService = require(Server.Characters.CharacterService)
local InputContexts = require(Server.Input.InputContexts)
local MapEnvironment = require(Server.Maps.MapEnvironment)
local MapMarkers = require(Server.Maps.MapMarkers)
local MapVisuals = require(Server.Maps.MapVisuals)
local PumpkinSpawner = require(Server.Objective.PumpkinSpawner)
local MatchService = require(script.Parent.MatchService)

local MatchRuntime = {}

-- What a player's body is at a spawn: a simulation actor, or a Hub social body.
export type Body = "actor" | "social"

local function registerCollisionGroups()
	local ragdoll = Simulation.RAGDOLL_GROUP
	PhysicsService:RegisterCollisionGroup(ragdoll)
	PhysicsService:CollisionGroupSetCollidable(ragdoll, ragdoll, false)
	if Simulation.CHARACTER_GROUP ~= "Default" then
		local character = Simulation.CHARACTER_GROUP
		PhysicsService:RegisterCollisionGroup(character)
		PhysicsService:CollisionGroupSetCollidable(character, character, false)
		PhysicsService:CollisionGroupSetCollidable(character, ragdoll, false)
	end
	-- Last: map art occluders ignore every group above (characters walk on layout colliders).
	MapVisuals.registerGroups()
end

-- The map's lighting profile and a marker check against the layout rules (Shared/Maps).
local function prepareMap(map: Instance)
	local mapId = map:GetAttribute("MapId")
	local content = if typeof(mapId) == "string" then MapContent.get(mapId) else nil
	if not content then
		return
	end
	if content.environment then
		MapEnvironment.apply(content.environment)
	end
	local cameras = {}
	for _, sequence in if content.presentation then content.presentation.sequences else {} do
		for _, beat in sequence.beats do
			if beat.kind == "camera" and beat.marker and not table.find(cameras, beat.marker) then
				table.insert(cameras, beat.marker)
			end
		end
	end
	local problems = MapMarkers.check(map, cameras)
	print(string.format("[Map] %s markers checked: %d problem(s)", mapId :: string, #problems))
end

-- A rotation's next map (built between rounds): its lighting profile and marker check.
function MatchRuntime.prepare(map: Instance)
	prepareMap(map)
end

-- Readies `map` for play without a match: the lighting profile and marker check, the collision
-- groups, the gameplay body template, the pumpkin and the authoritative simulation. The First Knock
-- (Tutorial/FirstKnockService) uses this alone: the real mechanics, no match service, no settlement;
-- `adjust` lets it replace the map's spawn rules (its checkpoints) before the simulation starts.
function MatchRuntime.mountWorld(map: Instance, adjust: ((world: Simulation.World) -> ())?)
	prepareMap(map)
	registerCollisionGroups()
	CharacterService.installTemplate()
	PumpkinSpawner.spawn(map)
	local world = MapWorld.fromMap(map, "keep_the_pumpkin", nil, MatchService.spawnRule)
	if adjust then
		adjust(world)
	end
	Simulation.init(world)
end

-- Readies `map` for play and starts the match service (with a Hub host on a Hub). `adjust` (the
-- Beginner Yard) may wrap the map's spawn rules before the simulation starts, as mountWorld's does.
function MatchRuntime.mount(
	map: Instance,
	kind: MatchTypes.MatchType?,
	host: MatchService.Host?,
	adjust: ((world: Simulation.World) -> ())?
)
	MatchRuntime.mountWorld(map, adjust)
	MatchService.start(map, kind, host)
end

export type LoadoutSource = (userId: number) -> { monster: string, attack: string, skin: string }

-- Every player's body from now on: `bodyFor` decides at each spawn. Players already here respawn
-- once, as the gameplay template (they spawned before it existed). `loadoutFor` defaults to the
-- match service's resolution (the saved profile loadout, validated), and then the body also wears
-- the player's equipped, owned cosmetic skin (MatchService.lookFor); a custom source (The First Knock)
-- keeps exactly the skin it names.
function MatchRuntime.bindBodies(bodyFor: (userId: number) -> Body, loadoutFor: LoadoutSource?)
	local resolve: LoadoutSource = loadoutFor or MatchService.loadoutFor
	local function look(userId: number, loadout: { monster: string, attack: string, skin: string })
		return if loadoutFor == nil then MatchService.lookFor(userId, loadout) else loadout.skin
	end
	local function onPlayerAdded(player: Player)
		-- Copied from StarterPlayer only on join: a player here before the template was installed
		-- would otherwise respawn wearing their avatar's clothing and accessories.
		player.CanLoadCharacterAppearance = false
		InputContexts.build(player, RunService:IsStudio())
		-- A body must be born dressed (Characters/BodyDressing): when its look resolves only after
		-- a yield (the profile still held by the server the player just left), it is respawned once.
		local afterLateRespawn = false
		local function onCharacter(character: Model)
			local userId = player.UserId
			local respawned = afterLateRespawn
			afterLateRespawn = false
			local late, dress = BodyDressing.resolve(function()
				local loadout = resolve(userId)
				return {
					social = bodyFor(userId) == "social",
					loadout = loadout,
					skin = look(userId, loadout),
				}
			end)
			local plan = BodyDressing.plan({
				late = late,
				current = player.Character == character and player.Parent ~= nil,
				afterLateRespawn = respawned,
			})
			if plan == "skip" then
				return
			elseif plan == "respawn" then
				print(string.format("[Bodies] %d's look resolved late: respawning dressed", userId))
				afterLateRespawn = true
				player:LoadCharacter()
				return
			end
			local loadout = dress.loadout
			if dress.social then
				CharacterService.prepareSocial(character, loadout.monster, dress.skin)
			else
				CharacterService.prepare(
					character,
					userId,
					loadout.monster,
					loadout.attack,
					dress.skin
				)
			end
		end
		player.CharacterAdded:Connect(onCharacter)
		if player.Character then
			onCharacter(player.Character)
		end
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(function()
			onPlayerAdded(player)
			player:LoadCharacter()
		end)
	end
end

return table.freeze(MatchRuntime)
