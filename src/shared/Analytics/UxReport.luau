--!strict
-- The client side of the UX reports (Platform/Handlers/UxReportHandlers): turns what the player
-- looked at into the one allowlisted, low-cardinality value the server accepts. Never an item id.

local Shared = script.Parent.Parent
local BundleCatalog = require(Shared.Catalog.BundleCatalog)
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)

local UxReport = {}

local KIND_VALUE: { [string]: string } = {
	skin = "skin",
	inkwork = "skin",
	emote = "emote",
	readyAnim = "animation",
	resultPose = "animation",
	selectAnim = "animation",
	socialIdle = "animation",
	title = "title",
	nameplate = "nameplate",
	banner = "banner",
	badge = "badge",
	stamp = "badge",
	pumpkinSkin = "pumpkin",
	abilityVfx = "vfx",
}

-- The preview value for an item id the shop selected (nil when it is not a known kind).
function UxReport.previewValue(itemId: string): string?
	local item = LaunchCatalog.DEFAULT.byId[itemId]
	if item then
		return KIND_VALUE[item.kind]
	end
	if LaunchCatalog.DEFAULT.monsterById[itemId] then
		return "monster"
	end
	if BundleCatalog.get(itemId) then
		return "bundle"
	end
	return nil
end

return table.freeze(UxReport)
