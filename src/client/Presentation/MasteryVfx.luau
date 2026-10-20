--!strict
-- The client half of Mastery Ability VFX (candle 8; data in Shared/Catalog/MasteryVfx): turns the
-- server-verified `mvx` attribute of a monster's body into the accent colours its attack effect
-- takes. The server publishes `mvx` only for a player who owns AND equips that monster's candle-8
-- item (Meta/CosmeticLook.vfxFor); this module re-derives the look from the shared table and
-- refuses an id that is not the body's own monster's, so a stale or forged attribute shows the
-- standard effect.
--
-- It is read once, when an effect is CREATED (a ring, a ribbon set, a trail): it adds no listener,
-- no per-frame work and no instance. A recolour never changes a hull, a number or a timing.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Effects = require(script.Parent.Effects)
local Data = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Catalog"):WaitForChild("MasteryVfx")
)

local MasteryVfx = {}

export type Variant = Data.Variant

-- The variant `model` wears right now, or nil (the standard effect).
function MasteryVfx.of(model: Instance?): Variant?
	if model == nil then
		return nil
	end
	local itemId = model:GetAttribute("mvx")
	if typeof(itemId) ~= "string" then
		return nil
	end
	return Data.forItem(itemId, model:GetAttribute("mon"))
end

local function colour(rgb: Data.Rgb): Color3
	return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

-- The candle-edge accent of `model`'s variant, or nil.
function MasteryVfx.edge(model: Instance?): Color3?
	local variant = MasteryVfx.of(model)
	return if variant then colour(variant.edge) else nil
end

-- The darker partner of the accent, or nil.
function MasteryVfx.deep(model: Instance?): Color3?
	local variant = MasteryVfx.of(model)
	return if variant then colour(variant.deep) else nil
end

-- `base` unchanged for a standard body; for a mastered one the accent replaces it.
function MasteryVfx.pick(model: Instance?, base: Color3): Color3
	return MasteryVfx.edge(model) or base
end

-- `base` unchanged for a standard body; for a mastered one `base` blended toward the accent by
-- Data.HAZARD_BLEND. For rings that stay on the ground as the threat read (a zone, a puddle).
function MasteryVfx.blend(model: Instance?, base: Color3): Color3
	local edge = MasteryVfx.edge(model)
	return if edge then base:Lerp(edge, Data.HAZARD_BLEND) else base
end

-- Radius (studs) and life (seconds) of the one-shot accent ring a mastered Rattle Apart and
-- Tangle Wrap leave: those two attacks are body animations with no authored colour effect to
-- recolour, so the variant marks the authoritative moment with the existing ground-ring helper.
MasteryVfx.MARK_RADIUS = 5
MasteryVfx.MARK_LIFE = 0.5

-- The accent ring under `model`'s root, for a mastered body only; nothing for a standard one.
function MasteryVfx.mark(model: Instance)
	local accent = MasteryVfx.edge(model)
	local root = model:FindFirstChild("HumanoidRootPart")
	if accent and root and root:IsA("BasePart") then
		Effects.groundRing(root.Position, MasteryVfx.MARK_RADIUS, accent, 0.3, MasteryVfx.MARK_LIFE)
	end
end

return table.freeze(MasteryVfx)
