--!strict
-- Which template in ReplicatedStorage.MonsterSkins a cosmetic skin item wears. One naming rule,
-- defined once, shared by the client presentation and the specs; the art for a cosmetic skin lands
-- later than its catalog item, so a missing template is normal and the client wears the monster's
-- default skin until it exists (Presentation/PresentationRegistry.templateFor).
--
--   vampire_skin_alt    -> SS_Vampire_Skin_Alt_FBX     (each underscore part capitalised, SS_..._FBX,
--                                                       the same shape as SS_Vampire_Default_FBX)
--   vampire_skin_premium -> SS_Vampire_Skin_Premium_FBX
--   moonlit_vampire_skin -> SS_Moonlit_Vampire_Skin_FBX

local LaunchCatalog = require(script.Parent.LaunchCatalog)

local SkinTemplates = {}

function SkinTemplates.templateName(itemId: string): string
	local parts = {}
	for part in string.gmatch(itemId, "[^_]+") do
		table.insert(parts, string.upper(string.sub(part, 1, 1)) .. string.sub(part, 2))
	end
	return "SS_" .. table.concat(parts, "_") .. "_FBX"
end

-- Whether `skinId` names a LaunchCatalog skin item that fits `monsterId` (the client's test before
-- it looks for a template; the server's CosmeticLook.skinFor additionally proves ownership).
function SkinTemplates.isSkinItem(
	skinId: string,
	monsterId: string,
	catalog: LaunchCatalog.Catalog?
): boolean
	local item = (catalog or LaunchCatalog.DEFAULT).byId[skinId]
	return item ~= nil and item.kind == "skin" and LaunchCatalog.fitsMonster(item, monsterId)
end

return table.freeze(SkinTemplates)
