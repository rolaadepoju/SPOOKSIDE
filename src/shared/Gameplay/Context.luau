--!strict
-- Runtime state shared by the gameplay simulation modules (one simulation per server, one per
-- client for its own character). Plain Lua server bookkeeping lives here too: the server never
-- resimulates, and keeping it out of attributes avoids server-only writes on predicted instances.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local MonsterCatalog = require(script.Parent.Parent.Catalog.MonsterCatalog)
local KeepThePumpkin = require(script.Parent.Parent.Modes.KeepThePumpkin)
local Types = require(script.Parent.Types)

type Actor = Types.Actor
type ReleaseReason = Types.ReleaseReason

local Context = {}

Context.ACTOR_TAG = "SpikeActor"
-- A Hub social body: presented as its monster, never a simulation actor (it cannot grab, score,
-- attack or be hit). Server/Characters/CharacterService.prepareSocial.
Context.SOCIAL_TAG = "SpkSocialBody"
Context.OBJECTIVE_TAG = "SpikeObjective"
Context.RAGDOLL_GROUP = "SpikeRagdoll"

Context.isServer = RunService:IsServer()
Context.localPlayer = Players.LocalPlayer

Context.actors = {} :: { [number]: Actor }
-- The newest simulated frame's time() (0 before the first step): Simulation.clock.
Context.clock = 0
-- The PRIMARY objective (the shared pumpkin, or the first team's): Keep-only readers use it.
-- Every tracked objective, primary first, is in `objectives` (Gameplay/Objective.all).
Context.objective = nil :: Types.Objective?
Context.objectives = {} :: { Types.Objective }
Context.world = nil :: Types.World?
-- Active mode tunables (pumpkin rules). Keep the Pumpkin until the match layer selects another.
Context.mode = KeepThePumpkin :: { [string]: any }

-- Server-only counters (debug overlay and harnesses).
Context.stats = {
	dashHits = 0,
	dashRejected = 0,
	throwHits = 0,
	grabs = 0,
	grabDenied = 0,
	throws = 0,
	forcedDrops = 0,
	bursts = 0,
	oobResets = 0,
	objectiveResets = 0,
	stuckRecoveries = 0,
	lightIgnored = 0,
}

-- Per-monster counters keyed by the actor's `mon` attribute, pre-seeded for playable monsters.
Context.monsterStats = {} :: { [string]: { [string]: number } }

function Context.monsterCounters(monster: string): { [string]: number }
	local counters = Context.monsterStats[monster]
	if not counters then
		counters = {
			uses = 0, -- attacks used
			gains = 0, -- possession gains while playing this monster
			assisted = 0, -- gains within CONTRIBUTION_WINDOW of own attack use
			held = 0, -- seconds of possession
			drops = 0, -- forced drops this monster's attack caused on a carrier
		}
		Context.monsterStats[monster] = counters
	end
	return counters
end

for _, def in MonsterCatalog.playable() do
	Context.monsterCounters(def.simKey or def.id)
end

-- Server-only hit attribution for forced drops and contribution.
Context.lastHitKind = {} :: { [number]: string }
Context.lastHitBy = {} :: { [number]: number }
Context.lastAbilityAt = {} :: { [number]: number }

-- Hooks wired by the simulation at init, so lower modules never require higher ones.
export type Hooks = {
	-- A collapse ended in a reassembly (Rattle Apart).
	reassembled: (actor: Actor, now: number) -> (),
	-- Server: a hit landed (after tier rules). `onCarrier` is true when the victim held the pumpkin.
	hit: (
		victimId: number,
		attackerId: number?,
		now: number,
		heavy: boolean,
		onCarrier: boolean
	) -> (),
	-- Server: an actor's equipped attack really fired (Attacks.activate), for match stats.
	abilityUsed: (actorId: number, now: number) -> (),
	-- The holder lost a pumpkin (server and predicting client; rules act on the server). `obj`
	-- is the objective released (Keep readers may ignore it).
	released: (
		holderId: number,
		now: number,
		reason: ReleaseReason,
		causeId: number?,
		charge: number?,
		obj: Types.Objective?
	) -> (),
	-- Server: an actor won a grab contest for `obj`.
	grabbed: (actorId: number, now: number, obj: Types.Objective) -> (),
	-- An objective was put back home (`reason`: "reset", "outOfBounds", "noRest" or a mode's).
	objectiveReset: (obj: Types.Objective, now: number, reason: string) -> (),
}

local function noop() end

Context.hooks = {
	reassembled = noop :: any,
	hit = noop :: any,
	abilityUsed = noop :: any,
	released = noop :: any,
	grabbed = noop :: any,
	objectiveReset = noop :: any,
} :: Hooks

-- An actor's team (model attribute `team`, written by the match on the server and replicated);
-- 0 when the mode has no teams.
function Context.teamOf(actorId: number?): number
	if actorId == nil then
		return 0
	end
	local actor = Context.actors[actorId]
	if not actor then
		return 0
	end
	local team = actor.model:GetAttribute("team")
	return if typeof(team) == "number" then team else 0
end

-- Friendly fire is off in team modes: true when both are on the same (non-zero) team.
function Context.friendly(aId: number?, bId: number?): boolean
	if aId == nil or bId == nil or aId == bId then
		return false
	end
	local team = Context.teamOf(aId)
	return team ~= 0 and team == Context.teamOf(bId)
end

local CLIENT_DEBUG_LOG = false -- diagnostics: print client-side simulation decisions

function Context.log(message: string)
	if Context.isServer then
		print("[Gameplay] " .. message)
	end
end

function Context.clientLog(message: string)
	if not Context.isServer and CLIENT_DEBUG_LOG and not RunService:IsResimulating() then
		print(string.format("[Gameplay client t=%.3f] %s", time(), message))
	end
end

function Context.requireWorld(): Types.World
	local world = Context.world
	assert(world, "gameplay simulation used before Simulation.init(world)")
	return world
end

return Context
