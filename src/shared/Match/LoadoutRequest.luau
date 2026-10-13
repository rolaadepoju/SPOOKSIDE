--!strict
-- Server validation for a player's loadout request (NEXT_IMPLEMENTATION_PLAN.md §4). Order: shape
-- (untrusted payload), phase (only before the lock, or when joining in progress), then catalog,
-- ownership and feature flags through Loadout.check. Pure, so every rejection path is tested.

local Loadout = require(script.Parent.Parent.Catalog.Loadout)
local MatchTypes = require(script.Parent.MatchTypes)

export type Rejection = "malformed" | "locked" | Loadout.Rejection

local LoadoutRequest = {}

-- Phases in which a loadout may still change. A Casual join-in-progress player picks theirs
-- before spawning (`joining`), whatever the match phase.
local OPEN: { [string]: boolean } = { Waiting = true, Loadout = true }

function LoadoutRequest.validate(
	payload: unknown,
	phase: MatchTypes.Phase,
	joining: boolean,
	ownership: Loadout.Ownership,
	disabled: { [string]: boolean }?
): (Loadout.Loadout?, Rejection?)
	local loadout = Loadout.parse(payload)
	if not loadout then
		return nil, "malformed"
	end
	if not OPEN[phase] and not joining then
		return nil, "locked"
	end
	local rejection = Loadout.check(loadout, ownership, disabled)
	if rejection then
		return nil, rejection :: any
	end
	return loadout, nil
end

return table.freeze(LoadoutRequest)
