--!strict
-- Hit tiers and knockback. The server decides every hit (knock); the launch is applied after a
-- short hit-stop on both sides (applyHit from Movement.maintainState), so the victim's own client
-- simulates it instead of receiving a correction. Gameplay impulses only; camera/VFX react to the
-- replicated attributes elsewhere.

local Actor = require(script.Parent.Actor)
local Config = require(script.Parent.Config)
local Context = require(script.Parent.Context)
local Objective = require(script.Parent.Objective)
local Ragdoll = require(script.Parent.Ragdoll)
local Types = require(script.Parent.Types)

type Actor = Types.Actor

local UP = Vector3.yAxis
local num = Actor.num

local Knockback = {}

-- Pure tier rule: heavy hits downgrade to light inside the anti-chain window; light hits are
-- ignored by a phased or collapsed victim (heavy hits still land).
export type TierDecision = "heavy" | "light" | "ignored"

function Knockback.decideTier(
	heavy: boolean,
	inAntiChain: boolean,
	phased: boolean,
	collapsed: boolean
): TierDecision
	local tier = heavy and not inAntiChain
	if not tier and (phased or collapsed) then
		return "ignored"
	end
	return if tier then "heavy" else "light"
end

-- Can `victim` be hit right now by a hit of this tier? Ragdolled actors are skipped, except that
-- a heavy hit still lands on a collapsed (Rattle Apart) actor.
function Knockback.hittable(victim: Actor, heavy: boolean): boolean
	if not Actor.isRagdolled(victim) then
		return true
	end
	return heavy and Actor.isCollapsed(victim)
end

-- Applies a hit that knock() scheduled. Runs on BOTH sides.
function Knockback.applyHit(victim: Actor, now: number)
	local model = victim.model
	local direction = model:GetAttribute("hDir")
	local flat = if typeof(direction) == "Vector3" then direction else Vector3.zAxis
	local mult = num(model, "hMult")
	local heavy = num(model, "hTier") == 2
	model:SetAttribute("hStart", 0)
	local velocity
	if heavy then
		velocity = flat * Config.HEAVY_HORIZONTAL * mult + UP * Config.HEAVY_VERTICAL
		Ragdoll.start(victim, now)
		local obj = Objective.heldBy(victim.id)
		if obj and now >= num(obj.part, "protEnd") then
			Objective.drop(victim, now, "heavy hit")
		end
	else
		-- A one-off velocity is braked away by the grounded Humanoid within a frame or two, so
		-- light hits hold a forced push velocity for a short window, like the dash does. A light
		-- variant (knock's `light`) replaces the impulse and the stun: knock always writes
		-- hH/hV/hStun, and a hit scheduled without them uses the Config light tier.
		local horizontal = model:GetAttribute("hH")
		local vertical = model:GetAttribute("hV")
		local stun = model:GetAttribute("hStun")
		local push = if typeof(horizontal) == "number" then horizontal else Config.LIGHT_HORIZONTAL
		local lift = if typeof(vertical) == "number" then vertical else Config.LIGHT_VERTICAL
		velocity = flat * push * mult + UP * lift
		model:SetAttribute("kEnd", now + Config.LIGHT_PUSH_TIME)
		model:SetAttribute("kVel", velocity)
		model:SetAttribute(
			"stunEnd",
			now + (if typeof(stun) == "number" then stun else Config.LIGHT_STUN)
		)
	end
	Actor.setLimbVelocity(victim, velocity)
end

-- A light hit with its own impulse and stun (an area kit's outer ring: Static Slam, Stone Drop):
-- `horizontal` / `vertical` replace LIGHT_HORIZONTAL / LIGHT_VERTICAL and `stun` replaces
-- LIGHT_STUN (0 = pure displacement). The tier rules are unchanged: it is a light hit, so it never
-- drops a pumpkin and a phased or collapsed body ignores it.
export type LightVariant = { horizontal: number, vertical: number, stun: number }

-- Server-only. `kind` names what caused the hit ("dash", "throw", "burst" or a monster key for
-- attacks); `attackerId` attributes forced drops for stats and contribution. `light` is used only
-- for a hit requested light (a heavy hit downgraded by the anti-chain window is a plain light hit).
function Knockback.knock(
	victim: Actor,
	direction: Vector3,
	heavy: boolean,
	now: number,
	source: string,
	kind: string,
	attackerId: number?,
	light: LightVariant?
)
	-- Friendly fire is off in team modes: a teammate's dash, attack or thrown pumpkin never
	-- knocks back, stuns, Jostles or drops (TEAM_MODE_SHARED_RULES).
	if Context.friendly(attackerId, victim.id) then
		return
	end
	local model = victim.model
	local flat = Actor.flatUnit(direction, Vector3.zAxis)
	local isCarrier = Objective.isCarrying(victim.id)
	local mult = if isCarrier then Context.mode.CARRIER_KNOCK_MULT else 1
	local phased = Actor.isLightImmune(victim, now) -- Phase Glide or a Bat Burst hop
	local collapsed = Actor.isCollapsed(victim)
	local decision = Knockback.decideTier(heavy, now < num(model, "immEnd"), phased, collapsed)
	if decision == "ignored" then
		-- Phase Glide and Rattle Apart shrug off light hits.
		Context.stats.lightIgnored += 1
		Context.log(
			string.format(
				"%s light hit on %d ignored (%s)",
				source,
				victim.id,
				if phased then "phased" else "collapsed"
			)
		)
		return
	end
	local tier = decision == "heavy"
	if tier and collapsed then
		model:SetAttribute("collEnd", 0) -- a heavy hit breaks the collapse; no reassembly shove
	end
	Context.lastHitKind[victim.id] = kind
	if attackerId then
		Context.lastHitBy[victim.id] = attackerId
	else
		Context.lastHitBy[victim.id] = nil
	end
	-- The server decides now, but the knockback starts after a short hit-stop. That gives the
	-- decision time to reach the victim's client before the launch begins.
	model:SetAttribute("hDir", flat)
	model:SetAttribute("hMult", mult)
	local variant = if heavy then nil else light
	model:SetAttribute("hH", if variant then variant.horizontal else Config.LIGHT_HORIZONTAL)
	model:SetAttribute("hV", if variant then variant.vertical else Config.LIGHT_VERTICAL)
	model:SetAttribute("hStun", if variant then variant.stun else Config.LIGHT_STUN)
	model:SetAttribute("hTier", if tier then 2 else 1)
	model:SetAttribute("kTier", if tier then 2 else 1)
	model:SetAttribute("hitImmEnd", now + Config.VICTIM_HIT_IMMUNITY)
	-- Who landed it (0 = burst, environment or test): presentation keys hit effects on this.
	model:SetAttribute("hBy", attackerId or 0)
	model:SetAttribute("dEnd", 0)
	Context.hooks.hit(victim.id, attackerId, now, tier, isCarrier)
	if Config.HIT_STOP > 0 then
		model:SetAttribute("hStart", now + Config.HIT_STOP)
	else
		Knockback.applyHit(victim, now)
	end
	Context.log(
		string.format(
			"%s hit on %d: %s%s%s",
			source,
			victim.id,
			if tier then "HEAVY" else "LIGHT",
			if heavy and not tier then " (downgraded by anti-chain)" else "",
			if isCarrier then " [carrier x" .. mult .. "]" else ""
		)
	)
end

return table.freeze(Knockback)
