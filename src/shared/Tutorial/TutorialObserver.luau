--!strict
-- Turns what the server observes about one player's monster into the tutorial's semantic events
-- (Tutorial/TutorialFlow). Pure: the server builds an Observation each tick from its own state
-- (the simulation's model attributes, the humanoid, the possession tracker, the Keep scores) and
-- records whatever this returns; nothing here comes from a client.
--
--   Moved               travelled MOVE_STUDS from where the player was first seen
--   Jumped              the humanoid jumped
--   Dashed              a dash started (its end time changed)
--   AttackDemonstrated  the monster attack activated (its activation time changed): a completed
--                       use, never a hit, so the Ghost's Phase Glide demonstrates like any other
--   Grabbed / Thrown    the possession tracker counted a grab / a throw for this player
--   PossessionSeconds   whole seconds of possession score gained
--   LitFuseSeen         holding the pumpkin with the fuse at least LIT_FUSE_HEAT hot
--   PracticeFinished    the player finished a whole match (rostered when it closed)
--
-- The tracker and scores reset when a match goes Live; a drop in a count re-baselines silently.

export type Observation = {
	travelled: number,
	jumped: boolean,
	dashAt: number?,
	attackAt: number?,
	grabs: number,
	throws: number,
	possession: number,
	holding: boolean,
	heat: number,
	matchFinished: boolean,
}

export type Memory = {
	moved: boolean,
	dashAt: number?,
	attackAt: number?,
	grabs: number,
	throws: number,
	possession: number,
	fuseSeen: boolean,
	finished: boolean,
	primed: boolean,
}

export type Event = { event: string, amount: number }

local TutorialObserver = {}

TutorialObserver.MOVE_STUDS = 12
TutorialObserver.LIT_FUSE_HEAT = 0.5

function TutorialObserver.memory(): Memory
	return {
		moved = false,
		dashAt = nil,
		attackAt = nil,
		grabs = 0,
		throws = 0,
		possession = 0,
		fuseSeen = false,
		finished = false,
		primed = false,
	}
end

-- The events since the last call. The first call only records the baseline (a player who joins
-- with a cooldown already set has not demonstrated anything yet).
--
-- `wanted` is the event the current stage waits for (TutorialFlow.status). Conditions (Moved,
-- LitFuseSeen) are reported once, and only while their stage is current: one met early, like a
-- long hold heating the fuse during the possession stage, is not used up and lost. Without
-- `wanted` they are reported as soon as they are met. Actions (dash, grab, throw...) are counted
-- whenever they happen; one at the wrong stage is ignored, and the player can simply repeat it.
function TutorialObserver.events(memory: Memory, now: Observation, wanted: string?): { Event }
	local out: { Event } = {}
	local function add(event: string, amount: number?)
		table.insert(out, { event = event, amount = amount or 1 })
	end
	local function taught(event: string): boolean
		return wanted == nil or wanted == event
	end
	if not memory.primed then
		memory.primed = true
		memory.dashAt = now.dashAt
		memory.attackAt = now.attackAt
		memory.grabs = now.grabs
		memory.throws = now.throws
		memory.possession = now.possession
		return out
	end
	if not memory.moved and now.travelled >= TutorialObserver.MOVE_STUDS and taught("Moved") then
		memory.moved = true
		add("Moved")
	end
	if now.jumped then
		add("Jumped")
	end
	if now.dashAt ~= nil and now.dashAt ~= memory.dashAt then
		memory.dashAt = now.dashAt
		add("Dashed")
	end
	if now.attackAt ~= nil and now.attackAt ~= memory.attackAt then
		memory.attackAt = now.attackAt
		add("AttackDemonstrated")
	end
	if
		now.grabs < memory.grabs
		or now.throws < memory.throws
		or now.possession < memory.possession
	then
		-- A new round reset the tracker and scores: start counting again from here.
		memory.grabs = now.grabs
		memory.throws = now.throws
		memory.possession = now.possession
	end
	if now.grabs > memory.grabs then
		add("Grabbed", now.grabs - memory.grabs)
		memory.grabs = now.grabs
	end
	if now.throws > memory.throws then
		add("Thrown", now.throws - memory.throws)
		memory.throws = now.throws
	end
	local whole = math.floor(now.possession) - math.floor(memory.possession)
	if whole > 0 then
		add("PossessionSeconds", whole)
		memory.possession = now.possession
	end
	if
		not memory.fuseSeen
		and now.holding
		and now.heat >= TutorialObserver.LIT_FUSE_HEAT
		and taught("LitFuseSeen")
	then
		memory.fuseSeen = true
		add("LitFuseSeen")
	end
	if now.matchFinished and not memory.finished then
		memory.finished = true
		add("PracticeFinished")
	elseif not now.matchFinished then
		memory.finished = false
	end
	return out
end

return table.freeze(TutorialObserver)
