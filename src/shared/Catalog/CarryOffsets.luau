--!strict
-- Per-monster carry drop (docs/art/launch-monsters/CARRY_SOCKET_PLAN.md, owner decision 2026-10-17).
--
-- The universal carry point (Gameplay/Config.CARRY_OFFSET) is unchanged. A squat monster whose
-- arms cannot reach it carries the pumpkin this many studs LOWER, straight down in
-- HumanoidRootPart space. It is gameplay data keyed by monster id, never by skin (skins can't
-- move gameplay sockets, rig contract §7). A monster that is not listed drops 0, so the original
-- roster keeps its carry exactly as it was.
--
-- Values come from the Blender carry tests at the runtime carry point
-- (docs/art/launch-monsters/carry_offsets/RESULTS.md): the smallest drop that gives a clean,
-- readable two-hand hold.

local MAX_DROP = 1.5

-- Empty on purpose (RESULTS.md, 2026-10-17): at the runtime carry point the pumpkin sits straight
-- over the head, so every tested drop (0.25-1.25) for the Gargoyle, Slime, Patchwork, Mummy and
-- Scarecrow only pushed it into the head; the Gargoyle already reaches it at 0. Add an entry only
-- when a carry render proves a drop helps.
local drops: { [string]: number } = {}

for id, drop in drops do
	assert(drop >= 0 and drop <= MAX_DROP, "carry drop out of range for " .. id)
end
table.freeze(drops)

local CarryOffsets = {}

CarryOffsets.MAX_DROP = MAX_DROP

-- Studs below the universal carry point for this monster id (0 when not listed).
function CarryOffsets.dropFor(monsterId: string): number
	return drops[monsterId] or 0
end

-- Every listed monster id and its drop (read-only), for validation and tools.
function CarryOffsets.all(): { [string]: number }
	return drops
end

return table.freeze(CarryOffsets)
