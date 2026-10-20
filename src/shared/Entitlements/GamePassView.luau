--!strict
-- The client's read-only Game Pass view (Platform/Handlers/PassHandlers, query.hub `passes`):
-- every pass with whether the player owns it and whether it can be bought in this universe, the
-- player's slot limits, their presets and their showcase. Pure. The client uses it to DRAW; every
-- action is an intent the server re-checks, and a purchase is only ever MarketplaceService:
-- PromptGamePassPurchase with `gamePassId`, which is sent only when the pass is for sale (id > 0)
-- and not already owned, so a pass with id 0 has no price tag, no button and no prompt.

local Shared = script.Parent.Parent
local GamePassCatalog = require(Shared.Catalog.GamePassCatalog)
local GamePassEntitlements = require(script.Parent.GamePassEntitlements)
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local LoadoutPresets = require(Shared.Meta.LoadoutPresets)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local ProfileShowcase = require(Shared.Meta.ProfileShowcase)

export type PassEntry = {
	id: string,
	name: string,
	description: string,
	benefits: { string },
	robux: number, -- the suggested price; the Roblox prompt shows the real one
	owned: boolean,
	forSale: boolean, -- a real Game Pass id exists in this universe
	gamePassId: number, -- 0 unless forSale and not owned: the only id the client may prompt
}

export type View = {
	passes: { PassEntry },
	limits: GamePassEntitlements.Limits,
	base: GamePassEntitlements.Limits,
	presets: { LoadoutPresets.Slot },
	showcase: { entries: { ProfileShowcase.Entry }, slots: number },
}

local GamePassView = {}

function GamePassView.build(
	profile: ProfileSchema.Profile,
	owned: GamePassEntitlements.Owned,
	idOf: (passId: string) -> number,
	catalog: LaunchCatalog.Catalog?
): View
	local limits = GamePassEntitlements.limits(owned)
	local passes: { PassEntry } = {}
	for _, pass in GamePassCatalog.PASSES do
		local id = idOf(pass.id)
		local isOwned = owned[pass.id] == true
		table.insert(passes, {
			id = pass.id,
			name = pass.displayName,
			description = pass.description,
			benefits = table.clone(pass.benefits),
			robux = pass.robux,
			owned = isOwned,
			forSale = id > 0,
			gamePassId = if id > 0 and not isOwned then id else 0,
		})
	end
	return {
		passes = passes,
		limits = limits,
		base = table.clone(GamePassEntitlements.BASE),
		presets = LoadoutPresets.view(profile, limits.presets),
		showcase = {
			entries = ProfileShowcase.entries(profile, catalog, ProfileShowcase.MAX),
			slots = limits.showcase,
		},
	}
end

-- The passes the shop shelf lists: only those for sale here, or already owned (an owned pass
-- always shows, so a supporter sees their pass even if it is later taken off sale).
function GamePassView.shelf(view: View): { PassEntry }
	local out = {}
	for _, entry in view.passes do
		if entry.forSale or entry.owned then
			table.insert(out, entry)
		end
	end
	return out
end

-- The one prompt a client may open for `passId`: its Game Pass id, or nil (not for sale here,
-- already owned, or unknown).
function GamePassView.promptId(view: View, passId: string): number?
	for _, entry in view.passes do
		if entry.id == passId and entry.gamePassId > 0 then
			return entry.gamePassId
		end
	end
	return nil
end

return table.freeze(GamePassView)
