--!strict
-- The public face of a player's equipped identity on the Hub / Yard: three Player attributes that
-- replicate to every client, which draw the overhead nameplate (client Controllers/
-- NameplateController over UI/Ink/Identity). The server derives them from the SAVED profile
-- through Meta/ProfileCard.identity, so only an item the player owns AND has equipped is ever
-- written; a client can neither set nor read back anything else through this path.
--
--   SS_Title        the equipped title's display text ("Gravedigger"); absent when none
--   SS_TitleStyle   its Catalog/IdentityStyles title key ("whisper"); absent for a plain title
--   SS_Nameplate    the equipped nameplate's style key ("moth_wing"); absent when none
--   SS_PumpkinSkin  the equipped pumpkin skin's ObjectiveArt template ("PumpkinSkin_Tallow"); absent
--                   when none, unowned or not finished. Only the player's OWN client reads it
--                   (viewer-own application rule, Shared/Pumpkin/PumpkinSkins).
--
-- Written on join (Systems/ProfileSystem) and whenever a title, nameplate or pumpkin skin is
-- equipped or cleared
-- (Handlers/StoreHandlers through the BodyPort). Pure apart from `apply`'s SetAttribute calls, so
-- the specs drive it with a fake host.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local CosmeticReadiness = require(Shared.Catalog.CosmeticReadiness)
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local ProfileCard = require(Shared.Meta.ProfileCard)
local PumpkinSkins = require(Shared.Pumpkin.PumpkinSkins)
local IdentityView = require(Shared.UX.IdentityView)
local ProfileSchema = require(Shared.Profile.ProfileSchema)

local IdentityFlair = {}

IdentityFlair.ATTR_TITLE = IdentityView.ATTR.title
IdentityFlair.ATTR_TITLE_STYLE = IdentityView.ATTR.titleStyle
IdentityFlair.ATTR_NAMEPLATE = IdentityView.ATTR.nameplate
IdentityFlair.ATTR_PUMPKIN_SKIN = PumpkinSkins.ATTR
-- Profile slots whose equip changes what the server publishes (the overhead plate, the pumpkin).
IdentityFlair.SLOTS = table.freeze({ title = true, nameplate = true, pumpkinSkin = true })

export type Values = {
	title: string?,
	titleStyle: string?,
	nameplate: string?,
	pumpkinSkin: string?,
}

-- Anything with Instance:SetAttribute (a Player; a table in specs).
export type Host = any

-- The template name of the profile's equipped pumpkin skin, or nil. The skin must be a real
-- pumpkinSkin item, owned (Inventory.Cosmetics) and finished (FINAL art with a resolving template
-- name), so an unowned, unknown or unfinished id is never published. Ownership is read HERE, in
-- the server publisher, never by the pure Shared/Pumpkin rules or any gameplay code.
function IdentityFlair.pumpkinSkin(
	profile: ProfileSchema.Profile,
	catalog: LaunchCatalog.Catalog?
): string?
	local items = (catalog or LaunchCatalog.DEFAULT).byId
	local equipped = (profile.Store.ProfileEquipped :: { [string]: string? })[PumpkinSkins.SLOT]
	local item = if typeof(equipped) == "string" then items[equipped] else nil
	if
		item == nil
		or item.kind ~= PumpkinSkins.KIND
		or profile.Inventory.Cosmetics[item.id] ~= true
		or not CosmeticReadiness.isFinished(item)
		or not PumpkinSkins.isTemplateName(item.previewRef)
	then
		return nil
	end
	return item.previewRef
end

function IdentityFlair.values(
	profile: ProfileSchema.Profile,
	catalog: LaunchCatalog.Catalog?
): Values
	local identity = ProfileCard.identity(profile, catalog)
	local nameplate = identity.nameplate
	return {
		title = if identity.title then identity.title.name else nil,
		titleStyle = if identity.title then identity.title.style else nil,
		nameplate = if nameplate then nameplate.style else nil,
		pumpkinSkin = IdentityFlair.pumpkinSkin(profile, catalog),
	}
end

function IdentityFlair.apply(host: Host, values: Values)
	host:SetAttribute(IdentityFlair.ATTR_TITLE, values.title)
	host:SetAttribute(IdentityFlair.ATTR_TITLE_STYLE, values.titleStyle)
	host:SetAttribute(IdentityFlair.ATTR_NAMEPLATE, values.nameplate)
	host:SetAttribute(IdentityFlair.ATTR_PUMPKIN_SKIN, values.pumpkinSkin)
end

return table.freeze(IdentityFlair)
