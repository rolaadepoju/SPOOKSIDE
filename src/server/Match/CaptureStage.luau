--!strict
-- The server side of a Capture the Pumpkin round around the match service (Match/MatchService):
-- the map contract, the two team pumpkins, team assignment and the HUD's replicated state. The
-- rules live in Gameplay/CaptureRules (over Modes/CaptureObjective); this module only stages them.
--
-- MAP CONTRACT. A map hosts Capture when it has, for each team 1 and 2, a part or attachment
-- tagged `CaptureHome` with attribute `Team` (the stand: the team's pumpkin rests there and its
-- Hearth circle is around it), and spawn markers in groups `teamA` / `teamB` (Spawning). A map
-- without both homes is not Capture-ready, and the match falls back to Keep the Pumpkin.
--
-- TRANSITIONS. `mount` swaps the shared Keep pumpkin for the two team pumpkins; `unmount` swaps
-- back. Gameplay/Objective drops destroyed parts from its set, so no stale reference survives a
-- mode change, and team attributes are cleared from every body.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CaptureRules = require(ReplicatedStorage.Shared.Gameplay.CaptureRules)
local Simulation = require(ReplicatedStorage.Shared.Gameplay.Simulation)
local TeamAssignment = require(ReplicatedStorage.Shared.Modes.TeamAssignment)
local CaptureThePumpkin = require(ReplicatedStorage.Shared.Modes.CaptureThePumpkin)
local PumpkinSpawner = require(script.Parent.Parent.Objective.PumpkinSpawner)

local CaptureStage = {}

CaptureStage.MODE_ID = "capture_the_pumpkin"
CaptureStage.HOME_TAG = "CaptureHome"
CaptureStage.TEAM_COUNT = 2
CaptureStage.SPAWN_GROUPS = table.freeze({ "teamA", "teamB" })
-- Live backstop for the lifecycle timer: the rules end the round (regulation, one Last Stand,
-- overtime: 630 s at most); the lifecycle only stops a stuck round.
CaptureStage.LIVE_BACKSTOP_SECONDS = CaptureThePumpkin.MATCH_DURATION
	+ CaptureThePumpkin.LAST_STAND.duration
	+ CaptureThePumpkin.OVERTIME.duration
	+ 5

local teams: { { number } } = {}
local mounted = false

-- Team stand positions from the map, or nil when the map is not Capture-ready.
function CaptureStage.homes(map: Instance): { [number]: Vector3 }?
	local homes: { [number]: Vector3 } = {}
	for _, marker in CollectionService:GetTagged(CaptureStage.HOME_TAG) do
		if not marker:IsDescendantOf(map) then
			continue
		end
		local team = marker:GetAttribute("Team")
		if typeof(team) ~= "number" or team < 1 or team > CaptureStage.TEAM_COUNT then
			continue
		end
		if marker:IsA("BasePart") then
			homes[team] = marker.Position + Vector3.new(0, 2, 0)
		elseif marker:IsA("Attachment") then
			homes[team] = marker.WorldPosition + Vector3.new(0, 2, 0)
		end
	end
	for team = 1, CaptureStage.TEAM_COUNT do
		if homes[team] == nil then
			return nil
		end
	end
	return homes
end

function CaptureStage.supported(map: Instance): boolean
	return CaptureStage.homes(map) ~= nil
end

local function objectiveParts(): { BasePart }
	local out = {}
	for _, part in CollectionService:GetTagged(Simulation.OBJECTIVE_TAG) do
		if part:IsA("BasePart") then
			table.insert(out, part)
		end
	end
	return out
end

-- Replaces the shared pumpkin with the two team pumpkins. False when the map cannot host it.
function CaptureStage.mount(map: Instance): boolean
	local homes = CaptureStage.homes(map)
	if not homes then
		return false
	end
	for _, part in objectiveParts() do
		part:Destroy()
	end
	for team = 1, CaptureStage.TEAM_COUNT do
		PumpkinSpawner.spawnAt(homes[team], team)
	end
	mounted = true
	return true
end

-- Back to Keep the Pumpkin: team pumpkins out, the shared pumpkin home, teams cleared.
function CaptureStage.unmount(map: Instance)
	CaptureRules.clear()
	for _, part in objectiveParts() do
		if part:GetAttribute("owner") ~= 0 then
			part:Destroy()
		end
	end
	local hasShared = false
	for _, part in objectiveParts() do
		hasShared = hasShared or part:GetAttribute("owner") == 0
	end
	if not hasShared then
		PumpkinSpawner.spawn(map)
	end
	CaptureStage.clearTeams()
	mounted = false
end

-- Forgets the stage without touching objectives (a map swap removes them itself).
function CaptureStage.reset()
	CaptureRules.clear()
	CaptureStage.clearTeams()
	mounted = false
end

-- A new round: every team pumpkin reads HOME again before the rules restart (no state from the
-- last round reaches the next one's markers or HUD).
function CaptureStage.resetObjectives()
	for _, part in objectiveParts() do
		local owner = part:GetAttribute("owner")
		if typeof(owner) == "number" and owner > 0 then
			part:SetAttribute("capHome", true)
			part:SetAttribute("capStatus", "HOME")
			part:SetAttribute("candleEnd", 0)
		end
	end
end

function CaptureStage.isMounted(): boolean
	return mounted
end

local function setTeamAttribute(userId: number, team: number?)
	local player = Players:GetPlayerByUserId(userId)
	if player then
		player:SetAttribute("SS_Team", team)
		local character = player.Character
		if character then
			character:SetAttribute("team", team)
		end
	end
end

-- Assigns teams for a round. `groups`: parties (kept together when they fit) and solo players.
-- Returns userId -> team. Writes the replicated `team` attribute on each body.
function CaptureStage.assign(groups: { TeamAssignment.Group }): { [number]: number }
	local assignment =
		TeamAssignment.assign(groups, CaptureStage.TEAM_COUNT, CaptureThePumpkin.TEAM_SIZE)
	teams = assignment.teams
	for userId, team in assignment.byUser do
		setTeamAttribute(userId, team)
	end
	return assignment.byUser
end

-- A join-in-progress player: the smaller team with a free seat (nil when both are full).
function CaptureStage.join(userId: number): number?
	for _, members in teams do
		if table.find(members, userId) then
			return nil
		end
	end
	local team = TeamAssignment.forJoiner(teams, CaptureThePumpkin.TEAM_SIZE)
	if team then
		table.insert(teams[team], userId)
		setTeamAttribute(userId, team)
	end
	return team
end

-- A player's team this round (0 when none).
function CaptureStage.teamOf(userId: number): number
	for index, members in teams do
		if table.find(members, userId) then
			return index
		end
	end
	return 0
end

-- Re-applies the team attribute after a respawn (the body is new).
function CaptureStage.applyTo(userId: number)
	local team = CaptureStage.teamOf(userId)
	if team ~= 0 then
		setTeamAttribute(userId, team)
	end
end

function CaptureStage.clearTeams()
	for _, members in teams do
		for _, userId in members do
			setTeamAttribute(userId, nil)
		end
	end
	teams = {}
end

-- What the HUD shows (replicated as JSON by the match service): scores, phase, its end, each
-- pumpkin's status, carrier and Candle end, and the pending captures.
function CaptureStage.hudState(): { [string]: any }?
	local snapshot = CaptureRules.snapshot()
	if not snapshot then
		return nil
	end
	local pumpkins = {}
	for owner, pumpkin in snapshot.pumpkins do
		pumpkins[tostring(owner)] = {
			status = pumpkin.status,
			carrier = pumpkin.carrier,
			carrierTeam = pumpkin.carrierTeam,
			candleEndsAt = pumpkin.candleEndsAt,
			looseUntil = pumpkin.looseUntil,
			returnArriveAt = pumpkin.returnArriveAt,
			jostles = pumpkin.jostles,
		}
	end
	local scores = {}
	for team, score in snapshot.scores do
		scores[tostring(team)] = score
	end
	return {
		-- Every time here is on the simulation clock: `now` anchors the client's countdowns.
		now = snapshot.now,
		phase = snapshot.phase,
		phaseEndsAt = snapshot.phaseEndsAt,
		regulationEndsAt = snapshot.regulationEndsAt,
		scores = scores,
		pumpkins = pumpkins,
		pending = snapshot.pending,
		outcome = snapshot.outcome,
	}
end

return table.freeze(CaptureStage)
