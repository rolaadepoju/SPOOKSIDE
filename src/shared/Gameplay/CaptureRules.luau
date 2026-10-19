--!strict
-- Capture the Pumpkin on the live simulation (server-only behaviour; the module is shared so the
-- simulation can reach it). The pure state machine (Modes/CaptureObjective) DECIDES; this adapter
-- reports what the simulation did (grabs, throws, hits on carriers, self-drops, resets, Hearth
-- visits, distance from the stand) and then makes the physical pumpkins match the decision:
--   * a fumble or a qualified heavy hit pops the pumpkin loose (Objective.drop);
--   * a return, a scored pumpkin, a Candle or idle return sends it back to its stand;
--   * replicated part attributes follow the state every step, so client prediction refuses the
--     same grabs the server would: `capHome` (on its stand: its own team cannot grab it),
--     `locked` (returning or rearming: nobody can), `capStatus`, `candleEnd`, `jostles`;
--   * any disagreement left over (a grab the rules refused, a release the rules missed) is
--     reconciled toward the rules' state, never the other way.
-- Lit Fuse is off in Capture (KeepThePumpkinRules stays inactive). Friendly fire is off through
-- Context.friendly (Knockback, Tangle Wrap, zones). Keep the Pumpkin is untouched by this file.

local CaptureObjective = require(script.Parent.Parent.Modes.CaptureObjective)
local CaptureThePumpkin = require(script.Parent.Parent.Modes.CaptureThePumpkin)
local Actor = require(script.Parent.Actor)
local Context = require(script.Parent.Context)
local Objective = require(script.Parent.Objective)
local Types = require(script.Parent.Types)

type Obj = Types.Objective

local Rules = {}

local active = false
local state: CaptureObjective.ObjectiveState? = nil
-- Resets this adapter performs itself (a rules return): never reported back as out of bounds.
local resetting = false
-- Self-drops already reported for a carrier the physics released (reported once per release).
local reportedRelease: { [number]: boolean } = {}
-- Events drained this step, for the match service's presentation (sequenced, in order).
local pendingEvents: { CaptureObjective.Event } = {}

-- Per-actor activity for the result's participation rule (Match/CaptureResult): server-counted.
export type Activity = {
	grabs: number,
	throws: number,
	impacts: number,
	abilityUses: number,
	carrySeconds: number,
	longestCarry: number,
}
local activity: { [number]: Activity } = {}
local carryStart: { [number]: number } = {}

local function activityOf(actorId: number): Activity
	local entry = activity[actorId]
	if not entry then
		entry = {
			grabs = 0,
			throws = 0,
			impacts = 0,
			abilityUses = 0,
			carrySeconds = 0,
			longestCarry = 0,
		}
		activity[actorId] = entry
	end
	return entry
end

function Rules.activity(): { [number]: Activity }
	return activity
end

Rules.RULES = CaptureThePumpkin

-- The gameplay tunables for the simulation (Context.mode) in Capture: Keep's shared carry, throw
-- and grab numbers, with the stranded-pumpkin respawn handed to the rules (LOOSE_RETURN).
function Rules.gameplayMode(keep: { [string]: any }): { [string]: any }
	local mode = table.clone(keep)
	mode.LOOSE_RESPAWN_TIME = math.huge
	mode.PICKUP_PROTECTION = CaptureThePumpkin.PICKUP_PROTECTION
	return table.freeze(mode)
end

function Rules.isActive(): boolean
	return active and state ~= nil
end

local function objectiveFor(owner: number): Obj?
	for _, obj in Objective.all() do
		if (obj.ownerTeam or 0) == owner then
			return obj
		end
	end
	return nil
end

local function horizontal(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

-- Starts a match's objective state. `now` is the simulation clock (time()).
function Rules.start(rules: { [string]: any }?, teamCount: number, now: number)
	state = CaptureObjective.new((rules or CaptureThePumpkin) :: any, teamCount, now)
	table.clear(reportedRelease)
	table.clear(pendingEvents)
	table.clear(activity)
	table.clear(carryStart)
	active = true
end

-- Stops reporting (the round ended or the mode changed); the state stays readable for results.
function Rules.stop()
	active = false
end

function Rules.clear()
	active = false
	state = nil
	table.clear(reportedRelease)
	table.clear(pendingEvents)
	table.clear(activity)
	table.clear(carryStart)
end

function Rules.state(): CaptureObjective.ObjectiveState?
	return state
end

function Rules.snapshot(): { [string]: any }?
	local s = state
	return if s then CaptureObjective.snapshot(s) else nil
end

function Rules.result(): CaptureObjective.Result?
	local s = state
	return if s then CaptureObjective.result(s) else nil
end

-- The events since the last call (presentation: captures, returns, Jostles, Candle warnings).
function Rules.drainEvents(): { CaptureObjective.Event }
	local out = table.clone(pendingEvents)
	table.clear(pendingEvents)
	return out
end

-- A player left (or was removed from the round): a carried pumpkin drops loose, no credit.
function Rules.removePlayer(userId: number, now: number)
	local s = state
	if s and active then
		CaptureObjective.removePlayer(s, userId, now)
	end
end

-- ---- simulation hooks (server) -----------------------------------------------------------------

function Rules.released(
	holderId: number,
	now: number,
	reason: Types.ReleaseReason,
	_causeId: number?,
	charge: number?,
	_obj: Obj?
)
	local s = state
	if not Context.isServer or not active or not s then
		return
	end
	local started = carryStart[holderId]
	if started then
		local held = math.max(0, now - started)
		local entry = activityOf(holderId)
		entry.carrySeconds += held
		entry.longestCarry = math.max(entry.longestCarry, held)
		carryStart[holderId] = nil
	end
	if reason == "throw" then
		activityOf(holderId).throws += 1
		CaptureObjective.throw(s, holderId, now, charge)
		reportedRelease[holderId] = true
	elseif reason == "selfDrop" then
		CaptureObjective.drop(s, holderId, now)
		reportedRelease[holderId] = true
	end
	-- "forcedDrop" is the hit report's job (Rules.hit); "reset" reaches objectiveReset.
end

function Rules.grabbed(actorId: number, now: number, obj: Obj)
	local s = state
	if not Context.isServer or not active or not s then
		return
	end
	local owner = obj.ownerTeam or 0
	local pumpkin = s.pumpkins[owner]
	if not pumpkin then
		return
	end
	local how = if pumpkin.inFlight
		then "catch"
		elseif pumpkin.status == "HOME" or pumpkin.status == "HOME_REARMING" then "stand"
		else "loose"
	reportedRelease[actorId] = nil
	activityOf(actorId).grabs += 1
	carryStart[actorId] = now
	CaptureObjective.grab(s, owner, actorId, Context.teamOf(actorId), now, how :: any, {
		distance = horizontal(obj.part.Position, obj.home.Position),
	})
end

function Rules.hit(
	victimId: number,
	attackerId: number?,
	now: number,
	heavy: boolean,
	onCarrier: boolean
)
	local s = state
	if not Context.isServer or not active or not s or not onCarrier or attackerId == nil then
		return
	end
	-- Knockback already dropped ignored light hits (phased, collapsed) and friendly hits, so a hit
	-- that reaches here is an eligible enemy impact.
	activityOf(attackerId).impacts += 1
	local victim = Context.actors[victimId]
	local immune = victim ~= nil and Actor.isLightImmune(victim, now) and not heavy
	CaptureObjective.hit(s, victimId, attackerId, Context.teamOf(attackerId), heavy, immune, now)
end

-- Context.hooks.abilityUsed target: every real ability fire, server-counted.
function Rules.abilityUsed(actorId: number, _now: number)
	if Context.isServer and active and state then
		activityOf(actorId).abilityUses += 1
	end
end

function Rules.objectiveReset(obj: Obj, now: number, reason: string)
	local s = state
	if not Context.isServer or not active or not s or resetting then
		return
	end
	local owner = obj.ownerTeam or 0
	if s.pumpkins[owner] then
		CaptureObjective.outOfBounds(
			s,
			owner,
			now,
			if reason == "noRest" then "noRest" else "outOfBounds"
		)
	end
end

-- ---- the step ----------------------------------------------------------------------------------

local function sendHome(obj: Obj, now: number)
	resetting = true
	Objective.reset(now, obj, "capture")
	resetting = false
end

local function applyEvent(event: CaptureObjective.Event, now: number)
	local kind = event.kind
	if kind == "PumpkinDropped" and (event.cause == "fumble" or event.cause == "heavy") then
		local carrier = Context.actors[event.carrier]
		if carrier and Objective.heldBy(carrier.id) then
			Objective.drop(carrier, now, if event.cause == "fumble" then "fumble" else "heavy hit")
		end
	elseif kind == "PumpkinReturned" then
		local obj = objectiveFor(event.owner)
		if obj then
			sendHome(obj, now)
		end
	end
end

-- Replicated attributes and physical reconciliation toward the rules' state.
local function sync(now: number)
	local s = state :: CaptureObjective.ObjectiveState
	local ended = s.phase == "ENDED"
	for owner, pumpkin in s.pumpkins do
		local obj = objectiveFor(owner)
		if not obj then
			continue
		end
		local part = obj.part
		local status = pumpkin.status
		local holder = Objective.holderOf(obj)
		if status == "CARRIED" then
			local carrier = pumpkin.carrier :: number
			if holder == 0 and not reportedRelease[carrier] then
				-- The physics let go (a heavy pop landed first, Rattle Apart): tell the rules.
				CaptureObjective.drop(s, carrier, now)
				reportedRelease[carrier] = true
			elseif holder ~= 0 and holder ~= carrier then
				Objective.detach(obj)
			end
		elseif holder ~= 0 then
			-- The rules did not accept this hold (refused grab, a return): release it.
			if status == "LOOSE" then
				Objective.detach(obj)
			else
				sendHome(obj, now)
			end
		elseif
			(status == "HOME" or status == "HOME_REARMING" or status == "RETURNING")
			and horizontal(part.Position, obj.home.Position) > 3
		then
			sendHome(obj, now)
		end
		if status == "LOOSE" and pumpkin.inFlight and holder == 0 then
			if part.AssemblyLinearVelocity.Magnitude < 2 then
				CaptureObjective.landed(s, owner, now)
			end
		end
		local home = status == "HOME" or status == "HOME_REARMING"
		part:SetAttribute("capHome", home)
		part:SetAttribute("locked", ended or status == "RETURNING" or status == "HOME_REARMING")
		part:SetAttribute("capStatus", status)
		local run = pumpkin.run
		part:SetAttribute("candleEnd", if run then run.candleEndsAt else 0)
	end
end

-- Once per server step, after the simulation's own rules (Simulation.step).
function Rules.step(now: number, _deltaTime: number)
	local s = state
	if not Context.isServer or not active or not s then
		return
	end
	-- Report Hearth visits and distance travelled before the rules resolve this step.
	for owner, pumpkin in s.pumpkins do
		local obj = objectiveFor(owner)
		if not obj then
			continue
		end
		if pumpkin.status == "CARRIED" or pumpkin.status == "LOOSE" then
			CaptureObjective.moved(s, owner, horizontal(obj.part.Position, obj.home.Position), now)
		end
		local carrierId = pumpkin.carrier
		if pumpkin.status == "CARRIED" and carrierId then
			local carrier = Context.actors[carrierId]
			local team = pumpkin.carrierTeam
			local hearth = if team then objectiveFor(team) else nil
			if
				carrier
				and hearth
				and team ~= owner
				and horizontal(carrier.root.Position, hearth.home.Position)
					<= CaptureThePumpkin.CAPTURE_RADIUS
			then
				CaptureObjective.inHearth(s, carrierId, now)
			end
		end
	end
	CaptureObjective.step(s, now)
	for _, event in CaptureObjective.drainEvents(s) do
		applyEvent(event, now)
		table.insert(pendingEvents, event)
	end
	sync(now)
end

return table.freeze(Rules)
