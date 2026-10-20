--!strict
-- Pumpkin skins: the pure rules for the objective's cosmetic coats
-- (docs/content/PUMPKIN_AND_SOCIAL_COSMETICS.md section 1, docs/decisions/DECISION_LOG.md).
--
-- APPLICATION RULE: VIEWER'S OWN (the doc's Option A, recommended for early access). Keep the
-- Pumpkin has ONE shared objective; every player sees that one body in THEIR OWN equipped pumpkin
-- skin, all match. So the pumpkin never changes look mid-match for anyone, a steal never swaps a
-- skin, and "default-looking" stays free of meaning. When players own different skins each sees
-- their own; nobody sees another player's choice in play. The server stays the authority:
--
--   * Equipping goes through LaunchStore.equip (slot "pumpkinSkin": an OWNED pumpkinSkin item).
--   * The server PUBLISHES the choice as the Player attribute SS_PumpkinSkin (Platform/
--     IdentityFlair.pumpkinSkin), derived from the saved profile: only an owned, equipped and
--     FINISHED skin is ever written, as its template name. A client can neither set nor read back anything else.
--   * The client reads only ITS OWN attribute and shows that template (Presentation/Objective/
--     PumpkinPresenter). A missing template, a bad name or no choice falls back to the default hero
--     pumpkin: nothing broken ever ships.
--
-- Pure (no engine, no purchase data: gameplay folders never read ownership): the headless specs drive
-- it. Ownership is read only by the server publisher (Platform/IdentityFlair).

local PumpkinSkins = {}

-- The one application rule (named so a test or a later Option B experiment can refuse a drift).
PumpkinSkins.RULE = "VIEWER_OWN"

-- The profile slot and the LaunchCatalog kind (the same word), and the Player attribute.
PumpkinSkins.SLOT = "pumpkinSkin"
PumpkinSkins.KIND = "pumpkinSkin"
PumpkinSkins.ATTR = "SS_PumpkinSkin"

-- A template name in ReplicatedStorage.ObjectiveArt: "PumpkinSkin_<Name>". The catalog's previewRef
-- is exactly this name (never an asset id).
PumpkinSkins.TEMPLATE_PREFIX = "PumpkinSkin_"

-- The default coat is the hero pumpkin (PumpkinVisual.ART_NAME), never a skin item.
function PumpkinSkins.isTemplateName(ref: any): boolean
	return typeof(ref) == "string" and #ref <= 48 and string.match(ref, "^PumpkinSkin_%w+$") ~= nil
end

-- Which template a client should build: the viewer's published choice when it is a well-formed
-- name AND the art exists in this place (`hasTemplate`), else nil (the default hero pumpkin).
function PumpkinSkins.choose(published: any, hasTemplate: (string) -> boolean): string?
	if not PumpkinSkins.isTemplateName(published) then
		return nil
	end
	if not hasTemplate(published :: string) then
		return nil
	end
	return published :: string
end

return table.freeze(PumpkinSkins)
