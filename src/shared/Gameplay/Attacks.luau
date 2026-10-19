--!strict
-- Monster Attack runtime: the behavior registry, activation (cooldown, carrier rules) and the
-- per-step and server passes. Behaviors register by AttackCatalog `behavior` id, so a new attack
-- that reuses a behavior is pure data, and a new behavior is one module in AttackBehaviors/
-- plus one line in BEHAVIORS. Nothing here names a monster.

local Behaviors = script.Parent.AttackBehaviors
local AttackCatalog = require(script.Parent.Parent.Catalog.AttackCatalog)
local Actor = require(script.Parent.Actor)
local Context = require(script.Parent.Context)
local Objective = require(script.Parent.Objective)
local Types = require(script.Parent.Types)

type Actor = Types.Actor
type AttackDef = AttackCatalog.AttackDef

export type Behavior = {
	-- Starts the attack (both sides for the predicting player; server for everyone).
	activate: (actor: Actor, now: number, def: AttackDef, carrying: boolean) -> (),
	-- Movement-side effects every step (both sides).
	apply: ((actor: Actor, now: number) -> ())?,
	-- Server-only pass after actor rules (hit detection).
	serverStep: ((now: number) -> ())?,
	-- Server-only: a collapse this behavior started ended in a reassembly.
	reassembled: ((actor: Actor, now: number) -> ())?,
	-- Seconds added to COOLDOWN at activation, for an attack whose cooldown starts when its last
	-- phase ends (Bat Burst: the hop plus the re-hop window, the worst case).
	cooldownLead: ((def: AttackDef) -> number)?,
	-- A press while the attack is mid-sequence (Bat Burst's second hop), tried before the cooldown
	-- gate. Returns true when the attack took the press.
	followUp: ((actor: Actor, now: number, def: AttackDef) -> boolean)?,
}

local BEHAVIORS: { [string]: Behavior } = {
	Pounce = require(Behaviors.Pounce) :: any,
	HexGust = require(Behaviors.HexGust) :: any,
	PhaseGlide = require(Behaviors.PhaseGlide) :: any,
	RattleApart = require(Behaviors.RattleApart) :: any,
	BatBurst = require(Behaviors.BatBurst) :: any,
	TangleWrap = require(Behaviors.TangleWrap) :: any,
	StaticSlam = require(Behaviors.StaticSlam) :: any,
	CrowScatter = require(Behaviors.CrowScatter) :: any,
	StoneDrop = require(Behaviors.StoneDrop) :: any,
	SludgeSlide = require(Behaviors.SludgeSlide) :: any,
}
-- Stable order for per-step passes (the proven greybox order, then the launch kits).
local ORDER = {
	"Pounce",
	"PhaseGlide",
	"HexGust",
	"RattleApart",
	"BatBurst",
	"TangleWrap",
	"StaticSlam",
	"CrowScatter",
	"StoneDrop",
	"SludgeSlide",
}

local Attacks = {}

function Attacks.behavior(id: string): Behavior?
	return BEHAVIORS[id]
end

-- Every catalog attack must name a registered behavior (checked at boot and in tests).
function Attacks.missingBehaviors(): { string }
	local missing = {}
	for _, def in AttackCatalog.all() do
		if not BEHAVIORS[def.behavior] then
			table.insert(missing, def.id .. " -> " .. def.behavior)
		end
	end
	return missing
end

-- Starts the actor's equipped attack. Callers have already checked cooldown and canAct.
function Attacks.activate(actor: Actor, now: number)
	local model = actor.model
	local monster = Actor.monsterOf(actor)
	local def = Actor.attackOf(actor)
	local behavior = if def then BEHAVIORS[def.behavior] else nil
	if not def or not behavior then
		return
	end
	local carrying = Objective.holderId() == actor.id
	if carrying and def.carrier == "blocked" then
		return
	end
	if carrying and def.carrier == "dropsPumpkin" then
		Objective.drop(actor, now, string.lower(def.displayName))
	end
	behavior.activate(actor, now, def, carrying)
	local lead = if behavior.cooldownLead then behavior.cooldownLead(def) else 0
	model:SetAttribute("abCd", now + lead + Actor.tune(def, "COOLDOWN"))
	model:SetAttribute("abAt", now)
	if Context.isServer then
		Context.monsterCounters(monster).uses += 1
		Context.lastAbilityAt[actor.id] = now
		Context.hooks.abilityUsed(actor.id, now)
		Context.log(
			string.format(
				"ability %s by %d%s",
				monster,
				actor.id,
				if carrying then " (carrying)" else ""
			)
		)
	end
	Context.clientLog("ability " .. monster)
end

-- The Monster Attack input (edge-triggered).
function Attacks.input(actor: Actor, now: number)
	local action = actor.ability
	if not action then
		return
	end
	local model = actor.model
	local pressed = action:GetState() == true
	local wasHeld = model:GetAttribute("abHeld") == true
	if pressed ~= wasHeld then
		model:SetAttribute("abHeld", pressed)
	end
	if pressed and not wasHeld and Actor.canAct(actor, now) then
		-- A second press of a multi-step attack (Bat Burst's re-hop) comes before the cooldown gate.
		local def = Actor.attackOf(actor)
		local behavior = if def then BEHAVIORS[def.behavior] else nil
		if def and behavior and behavior.followUp and behavior.followUp(actor, now, def) then
			return
		end
	end
	if
		pressed
		and not wasHeld
		and now >= Actor.num(model, "abCd")
		and Actor.canAct(actor, now)
		and not Actor.abilityBusy(actor, now)
	then
		Attacks.activate(actor, now)
	end
end

function Attacks.apply(actor: Actor, now: number)
	for _, id in ORDER do
		local apply = BEHAVIORS[id].apply
		if apply then
			apply(actor, now)
		end
	end
end

-- Context.hooks.reassembled target (wired by Simulation.init).
function Attacks.reassembled(actor: Actor, now: number)
	for _, id in ORDER do
		local reassembled = BEHAVIORS[id].reassembled
		if reassembled then
			reassembled(actor, now)
		end
	end
end

function Attacks.serverStep(now: number)
	for _, id in ORDER do
		local serverStep = BEHAVIORS[id].serverStep
		if serverStep then
			serverStep(now)
		end
	end
end

return table.freeze(Attacks)
