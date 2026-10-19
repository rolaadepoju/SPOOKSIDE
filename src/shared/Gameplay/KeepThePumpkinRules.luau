--!strict
-- Keep the Pumpkin mode rules (server-only): possession scoring, the Lit Fuse and its burst, and
-- the objective stats that feed the frozen MatchResult. Mechanics come from the shared gameplay
-- modules; numbers from Modes/KeepThePumpkin (Context.mode). Proven rules preserved from the
-- greybox: score accrues while carrying, heat persists for a quick self re-grab, a burst launches
-- the carrier and keeps their score.

local Shared = script.Parent.Parent
local LitFuse = require(Shared.Pumpkin.LitFuse)
local PossessionTracker = require(Shared.Pumpkin.PossessionTracker)
local PhaseGlide = require(script.Parent.AttackBehaviors.PhaseGlide)
local Actor = require(script.Parent.Actor)
local Config = require(script.Parent.Config)
local Context = require(script.Parent.Context)
local Knockback = require(script.Parent.Knockback)
local Objective = require(script.Parent.Objective)
local Types = require(script.Parent.Types)

type Actor = Types.Actor

local UP = Vector3.yAxis

local Rules = {}

-- Server-only mode state. `scores` is the possession score per actor id; `tracker` holds the
-- objective stats (grabs, steals, forced drops, longest possession...).
Rules.state = {
	fuse = LitFuse.new(),
	scores = {} :: { [number]: number },
	tracker = PossessionTracker.new(),
}

-- Scoring and the Lit Fuse run only while the match is Live. The match service closes the gate
-- outside Live (warm-up, presentation phases); harnesses without a match service leave it open.
local active = true
local publishedFuse = -1

-- The carried pumpkin's Lit Fuse stage, replicated on the objective (LitFuse.stage): 0 whenever
-- nobody carries it or scoring is closed. Written only when it changes.
local function publishFuse(stage: number)
	if stage == publishedFuse then
		return
	end
	local obj = Context.objective
	if obj then
		publishedFuse = stage
		obj.part:SetAttribute("fuse", stage)
	end
end

function Rules.setActive(on: boolean)
	active = on
end

function Rules.isActive(): boolean
	return active
end

function Rules.reset()
	publishedFuse = -1 -- republish the stage on the next step
	local state = Rules.state
	table.clear(state.scores)
	LitFuse.reset(state.fuse)
	state.tracker = PossessionTracker.new()
end

-- Context.hooks.released target: the objective lost its holder.
function Rules.released(
	holderId: number,
	now: number,
	reason: Types.ReleaseReason,
	causeId: number?,
	charge: number?
)
	if not Context.isServer then
		return
	end
	local tracker = Rules.state.tracker
	if tracker.holder == holderId then
		PossessionTracker.release(tracker, now, reason, causeId, charge, Context.mode :: any)
	end
end

-- Context.hooks.hit target: a hit on the carrier is an impactful event for its attacker.
function Rules.hit(
	_victimId: number,
	attackerId: number?,
	now: number,
	_heavy: boolean,
	onCarrier: boolean
)
	if Context.isServer and onCarrier and attackerId then
		PossessionTracker.noteImpact(Rules.state.tracker, attackerId, now)
	end
end

-- Context.hooks.abilityUsed target: the server counts every real ability fire per actor for the
-- match result (the "use your monster's ability" challenge reads it). Never reported by a client.
function Rules.abilityUsed(actorId: number, _now: number)
	if Context.isServer then
		PossessionTracker.noteAbility(Rules.state.tracker, actorId)
	end
end

local function burst(carrier: Actor, now: number)
	local obj = Context.objective
	if not obj then
		return
	end
	local mode = Context.mode
	local state = Rules.state
	-- A burst clears the carrier's fuse record, so it can't be restored by a quick re-grab.
	LitFuse.burst(state.fuse)
	Objective.detach()
	Rules.released(carrier.id, now, "burst", nil, nil)
	local back = -Actor.flatUnit(carrier.root.CFrame.LookVector, Vector3.zAxis)
	obj.part.CFrame = CFrame.new(carrier.root.Position + Config.RELEASE_OFFSET)
	obj.part.AssemblyLinearVelocity = UP * mode.BURST_POP_UP + back * mode.BURST_POP_BACK
	obj.part:SetAttribute("noGrab", now + mode.BURST_NO_GRAB)
	obj.part:SetAttribute("burstAt", now)
	carrier.model:SetAttribute("lockEnd", now + mode.BURST_LOCKOUT)
	Knockback.knock(carrier, back, mode.BURST_HEAVY, now, "burst", "burst", nil)
	Context.stats.bursts += 1
	Context.log(
		string.format("BURST on %d (score kept: %.1f)", carrier.id, state.scores[carrier.id] or 0)
	)
end

-- Possession scoring and the Lit Fuse, once per server step.
function Rules.step(now: number, deltaTime: number)
	if not active then
		publishFuse(0)
		return
	end
	local mode = Context.mode
	local state = Rules.state
	local fuse = state.fuse
	local holder = Objective.holderId()
	if holder ~= fuse.holder then
		local previous = fuse.holder
		local record = fuse.records[holder]
		local change = LitFuse.setHolder(fuse, holder, now, mode :: any)
		if previous ~= 0 then
			Context.log(
				string.format(
					"fuse: %d released, heat %.2fs saved",
					previous,
					fuse.records[previous].heat
				)
			)
		end
		if holder ~= 0 then
			if change == "restored" and record then
				Context.log(
					string.format(
						"fuse: %d re-grabbed after %.2fs, heat restored to %.2fs",
						holder,
						now - record.releasedAt,
						record.heat
					)
				)
			else
				Context.log(string.format("fuse: %d starts a fresh fuse", holder))
			end
			LitFuse.prune(fuse, now, mode :: any)
			local tracker = state.tracker
			if tracker.holder ~= 0 and tracker.holder ~= holder then
				-- Ownership moved without a reported release (should not happen); keep stats sane.
				PossessionTracker.release(tracker, now, "reset", nil, nil, mode :: any)
			end
			if tracker.holder == 0 then
				PossessionTracker.gain(tracker, holder, now, mode :: any)
			end
			local gainer = Context.actors[holder]
			if gainer then
				local counters = Context.monsterCounters(Actor.monsterOf(gainer))
				counters.gains += 1
				local abilityAt = Context.lastAbilityAt[holder]
				if abilityAt and now - abilityAt <= mode.CONTRIBUTION_WINDOW then
					counters.assisted += 1
				end
			end
		end
	end

	if holder == 0 then
		publishFuse(0)
		return
	end
	local carrier = Context.actors[holder]
	if not carrier then
		publishFuse(0)
		return
	end
	local rate = PhaseGlide.heatRate(carrier, now)
	state.scores[holder] = (state.scores[holder] or 0) + deltaTime
	PossessionTracker.tick(state.tracker, deltaTime)
	Context.monsterCounters(Actor.monsterOf(carrier)).held += deltaTime
	-- No score ends the round: Keep is timer-based (the match lifecycle ends Live on the clock).
	if LitFuse.advance(fuse, deltaTime, rate, mode :: any) then
		burst(carrier, now)
	end
	publishFuse(
		if Objective.holderId() == holder
			then LitFuse.stage(LitFuse.fraction(fuse, mode :: any))
			else 0
	)
end

-- 0..1 fuse heat for presentation (never shown as a number).
function Rules.heatFraction(): number
	return LitFuse.fraction(Rules.state.fuse, Context.mode :: any)
end

return Rules
