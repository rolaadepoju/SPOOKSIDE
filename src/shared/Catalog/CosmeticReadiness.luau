--!strict
-- The ONE answer to "is this cosmetic finished?" (owner launch directive, 2026-10-19). A catalog
-- row is not a finished cosmetic: only a finished item may be sold for Coins or Robux, rolled by a
-- crate, put in a bundle or a pass row, or shown on a shop shelf. Earned rewards use the same test
-- before they are presented as obtainable.
--
-- Finished means:
--   * `art` is "FINAL" (uploaded and integrated; PLANNED / AUTHORED / IN_PROGRESS never are), and
--   * the kind's runtime implementation resolves:
--       - identity kinds (nameplate, banner, badge, stamp) name an existing recipe in
--         Catalog/IdentityStyles through `previewRef = "style:<key>"`;
--       - a title is its text: no reference, or an existing title style;
--       - a Mastery inkwork names its recipe in IdentityStyles.INKWORKS (`style:<key>`) and an
--         ability VFX its recolour in Catalog/MasteryVfx (`vfx:<monster>`);
--       - a skin names its MonsterSkins template (`previewRef`, Catalog/SkinTemplates);
--       - a pumpkin skin names its ObjectiveArt template (`previewRef = "PumpkinSkin_<Name>"`);
--       - animation kinds (emote, READY, Select, result pose, social idle) are
--         resolved by the client registries (Presentation/EmoteClips and friends); the static UI
--         check `tools/tests/ui-static-checks.mjs` proves every FINAL one has its clip.
-- The `art` label alone is never proof: the reference must resolve too.

local IdentityStyles = require(script.Parent.IdentityStyles)
local MasteryVfx = require(script.Parent.MasteryVfx)

local CosmeticReadiness = {}

export type Reason = "ART_NOT_FINAL" | "NO_STYLE" | "NO_TEMPLATE" | "NO_VFX"

-- Reads `kind`, `art` and `previewRef` (a LaunchCatalog.Item or a store view row). Typed `any`
-- because Luau table properties are invariant: the Item's literal unions would not unify.
export type ItemLike = any

function CosmeticReadiness.check(item: ItemLike): (boolean, Reason?)
	if item.art ~= "FINAL" then
		return false, "ART_NOT_FINAL"
	end
	local kind = item.kind
	if kind == "title" then
		local key = IdentityStyles.keyOf(item.previewRef)
		if item.previewRef ~= nil and IdentityStyles.get("title", key) == nil then
			return false, "NO_STYLE"
		end
		return true, nil
	end
	if IdentityStyles.isStyled(kind) then
		if IdentityStyles.get(kind, IdentityStyles.keyOf(item.previewRef)) == nil then
			return false, "NO_STYLE"
		end
		return true, nil
	end
	if kind == "abilityVfx" then
		local variant = MasteryVfx.fromRef(item.previewRef)
		if variant == nil or variant.monsterId ~= item.monsterId then
			return false, "NO_VFX"
		end
		return true, nil
	end
	if kind == "skin" then
		local ref = item.previewRef
		if typeof(ref) ~= "string" or not string.match(ref, "^SS_[%w_]+_FBX$") then
			return false, "NO_TEMPLATE"
		end
	end
	if kind == "pumpkinSkin" then
		local ref = item.previewRef
		if typeof(ref) ~= "string" or not string.match(ref, "^PumpkinSkin_%w+$") then
			return false, "NO_TEMPLATE"
		end
	end
	return true, nil
end

function CosmeticReadiness.isFinished(item: ItemLike): boolean
	return (CosmeticReadiness.check(item))
end

return table.freeze(CosmeticReadiness)
