--!strict
-- Which pumpkin sounds a change of the objective's replicated attributes asks for
-- (Gameplay/Objective, Combat, KeepThePumpkinRules). Pure: the client (Audio/GameAudio) snapshots
-- the attributes, diffs the snapshot against the previous one and plays the named cues
-- (Audio/SoundRegistry), each silent until an approved asset id exists.
--
--   holder      0 -> a player          Pumpkin_Pickup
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

-- The one-shot cues between two snapshots, in play order.
function PumpkinAudioCues.diff(before: Snapshot, after: Snapshot, chargedThrow: number): { string }
	if after.resetAt ~= nil and after.resetAt ~= before.resetAt then
		return { "Pumpkin_Reset" }
	end
	local out = {}
	local burst = after.burstAt ~= nil and after.burstAt ~= before.burstAt
	if burst then
		table.insert(out, "Fuse_Burst")
	end
	if after.holder ~= 0 and after.holder ~= before.holder then
		table.insert(out, "Pumpkin_Pickup")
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
