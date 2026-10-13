--!strict
-- Turns replicated hit stamps into "a new confirmed hit just happened" events for presentation.
-- The server stamps every hit it decides on the victim (Knockback.knock: "hBy" = attacker id,
-- "hitImmEnd" = hit time + immunity). Presentation reacts to the attacker and the confirmed hit,
-- never to the victim's monster. Pure, so the rule is tested headless.

export type Observation = {
	victim: any, -- the victim's model (opaque here)
	stamp: number, -- "hitImmEnd" as replicated
	attacker: number, -- "hBy" as replicated (0 = environment, burst or test)
}

export type Event = { victim: any, attacker: number }

export type Tracker = { last: { [any]: number } }

local HitEvents = {}

function HitEvents.new(): Tracker
	return { last = {} }
end

-- Feeds this frame's observations; returns the hits that are new since the last call. The first
-- observation of a victim only records its stamp (no event for hits from before tracking began).
function HitEvents.update(tracker: Tracker, observations: { Observation }): { Event }
	local events: { Event } = {}
	for _, seen in observations do
		local previous = tracker.last[seen.victim]
		tracker.last[seen.victim] = seen.stamp
		if previous ~= nil and seen.stamp > previous and seen.attacker ~= 0 then
			table.insert(events, { victim = seen.victim, attacker = seen.attacker })
		end
	end
	return events
end

-- The first new hit landed by `attacker` (and not on itself), if any.
function HitEvents.firstBy(events: { Event }, attacker: number, self: any): Event?
	for _, event in events do
		if event.attacker == attacker and event.victim ~= self then
			return event
		end
	end
	return nil
end

-- Hits stay claimable for a short window: a hit stamp and the attacker's attack start can arrive
-- in the same client frame (separate instances replicate independently), so the attack's
-- presentation may be ready to react a few frames after the hit is first seen.
export type Memory = { [number]: { victim: any, at: number } }

function HitEvents.remember(memory: Memory, events: { Event }, now: number)
	for _, event in events do
		memory[event.attacker] = { victim = event.victim, at = now }
	end
end

-- Takes (and forgets) the attacker's most recent hit if it is newer than `window` seconds and was
-- seen no earlier than `notBefore` (the start of the attack it should belong to).
function HitEvents.takeRecent(
	memory: Memory,
	attacker: number,
	self: any,
	now: number,
	window: number,
	notBefore: number
): any?
	local entry = memory[attacker]
	if not entry then
		return nil
	end
	memory[attacker] = nil
	if now - entry.at > window or entry.at < notBefore or entry.victim == self then
		return nil
	end
	return entry.victim
end

-- Drops victims that are gone so the tracker never grows without bound.
function HitEvents.prune(tracker: Tracker, alive: { [any]: boolean })
	for victim in tracker.last do
		if not alive[victim] then
			tracker.last[victim] = nil
		end
	end
end

return table.freeze(HitEvents)
