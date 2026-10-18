--!strict
-- DEV / ANIMATION PREVIEW (behavior "AnimationPreview"): the attack key of a launch monster whose
-- ability is PROPOSED, NOT implemented (owner decision: Static Slam, Crow Scatter, Stone Drop,
-- Sludge Slide). It has NO gameplay: no hitbox, force, displacement, pumpkin drop, score or
-- status. The only server-visible effect is the generic stamp every attack gets in
-- Attacks.activate (`abAt`, `abCd`, the use counter), which the client's presentation profile
-- reads to play the monster's preview clip. Catalog entries using it carry
-- `COOLDOWN = 0` (a technical value: nothing is being tuned) and are gated by the launch-monster
-- test gate, so they exist only in the production-test place. The real ability replaces this
-- behavior (new module plus a new AttackCatalog row) only after the owner approves it.

local Gameplay = script.Parent.Parent
local AttackCatalog = require(Gameplay.Parent.Catalog.AttackCatalog)
local Types = require(Gameplay.Types)

type Actor = Types.Actor
type AttackDef = AttackCatalog.AttackDef

local AnimationPreview = {}

-- Intentionally empty: see the header.
function AnimationPreview.activate(
	_actor: Actor,
	_now: number,
	_def: AttackDef,
	_carrying: boolean
)
end

return table.freeze(AnimationPreview)
