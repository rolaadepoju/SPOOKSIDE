--!strict
-- Which pumpkin sounds a change of the objective's replicated attributes asks for
-- (Gameplay/Objective, Combat, KeepThePumpkinRules). Pure: the client (Audio/GameAudio) snapshots
-- the attributes, diffs the snapshot against the previous one and plays the named cues
-- (Audio/SoundRegistry).
--
--   holder      0 -> a player          Pumpkin_Pickup, or, with a Memory:
--                                        Pumpkin_Regrab      the last carrier again within
--                                                            FUSE_PERSIST (the fuse is restored)
--                                        Pumpkin_NewCarrier  another player within STEAL_WINDOW
--                                                            of a drop that was not a throw (the
--                                                            client's view of a steal)
--   thrownBy    0 -> a player          Pumpkin_Throw, or Pumpkin_ThrowHeavy at a charged throw
--   thrownBy    a player -> 0, loose   Pumpkin_Impact (the throw landed or hit someone)
--   burstAt     changed                Fuse_Burst
--   resetAt     changed                Pumpkin_Reset (alone: a reset replaces every other beat)
--   fuse        1 / 2 / 3              the Fuse_Stage1..3 loop while carried; 0 = silence

export type Snapshot = {
	holder: number,
	thrownBy: number,
	thrownCharge: number,
	fuse: number,
	burstAt: number?,
	resetAt: number?,
}

export type Release = "drop" | "throw" | "burst" | "reset"

-- What the client remembers between diffs: who last carried it, when and how it left them.
export type Memory = {
	fusePersist: number,
	stealWindow: number,
	lastHolder: number,
	releasedAt: number,
	release: Release?,
}

local PumpkinAudioCues = {}

local function num(value: any): number
	return if typeof(value) == "number" and value == value then value else 0
end

local function stamp(value: any): number?
	return if typeof(value) == "number" then value else nil
end

-- A snapshot from an attribute reader (`instance:GetAttribute` on the client, a table in specs).
function PumpkinAudioCues.read(get: (string) -> any): Snapshot
	return {
		holder = num(get("holder")),
		thrownBy = num(get("thrownBy")),
		thrownCharge = num(get("thrownCharge")),
		fuse = math.clamp(math.floor(num(get("fuse"))), 0, 3),
		burstAt = stamp(get("burstAt")),
		resetAt = stamp(get("resetAt")),
	}
end

-- A fresh memory with the mode's windows (KeepThePumpkin FUSE_PERSIST and STEAL_WINDOW).
function PumpkinAudioCues.memory(fusePersist: number, stealWindow: number): Memory
	return {
		fusePersist = fusePersist,
		stealWindow = stealWindow,
		lastHolder = 0,
		releasedAt = -math.huge,
		release = nil,
	}
end

local function pickup(memory: Memory?, holder: number, now: number): string
	if not memory or memory.lastHolder == 0 or memory.release == nil then
		return "Pumpkin_Pickup"
	end
	local since = now - memory.releasedAt
	local release = memory.release
	if
		holder == memory.lastHolder
		and (release == "drop" or release == "throw")
		and since <= memory.fusePersist
	then
		return "Pumpkin_Regrab"
	end
	if holder ~= memory.lastHolder and release == "drop" and since <= memory.stealWindow then
		return "Pumpkin_NewCarrier"
	end
	return "Pumpkin_Pickup"
end

local function remember(
	memory: Memory,
	before: Snapshot,
	after: Snapshot,
	now: number,
	reset: boolean,
	burst: boolean
)
	if before.holder ~= 0 and after.holder == 0 then
		memory.lastHolder = before.holder
		memory.releasedAt = now
		memory.release = if reset
			then "reset"
			elseif burst then "burst"
			elseif after.thrownBy ~= 0 then "throw"
			else "drop"
	elseif reset then
		memory.release = "reset"
	elseif burst then
		memory.release = "burst"
	end
	-- The holder cleared first and the throw stamp arrived in a later change: still a throw.
	if after.thrownBy ~= 0 and after.thrownBy == memory.lastHolder and memory.release == "drop" then
		memory.release = "throw"
	end
end

-- The one-shot cues between two snapshots, in play order. `memory` and `now` (seconds, any one
-- clock) tell a re-grab and a new carrier from a plain pickup; without them every gain is a pickup.
function PumpkinAudioCues.diff(
	before: Snapshot,
	after: Snapshot,
	chargedThrow: number,
	memory: Memory?,
	now: number?
): { string }
	local at = now or 0
	local reset = after.resetAt ~= nil and after.resetAt ~= before.resetAt
	local burst = after.burstAt ~= nil and after.burstAt ~= before.burstAt
	if memory then
		remember(memory, before, after, at, reset, burst)
	end
	if reset then
		return { "Pumpkin_Reset" }
	end
	local out = {}
	if burst then
		table.insert(out, "Fuse_Burst")
	end
	if after.holder ~= 0 and after.holder ~= before.holder then
		table.insert(
			out,
			if before.holder == 0 then pickup(memory, after.holder, at) else "Pumpkin_Pickup"
		)
	elseif after.thrownBy ~= 0 and after.thrownBy ~= before.thrownBy then
		table.insert(
			out,
			if after.thrownCharge >= chargedThrow then "Pumpkin_ThrowHeavy" else "Pumpkin_Throw"
		)
	elseif before.thrownBy ~= 0 and after.thrownBy == 0 and after.holder == 0 and not burst then
		table.insert(out, "Pumpkin_Impact")
	end
	return out
end

-- The fuse loop that should be sounding for this snapshot, or nil for silence.
function PumpkinAudioCues.loopFor(snapshot: Snapshot): string?
	if snapshot.holder == 0 or snapshot.fuse <= 0 then
		return nil
	end
	return "Fuse_Stage" .. tostring(snapshot.fuse)
end

return table.freeze(PumpkinAudioCues)
