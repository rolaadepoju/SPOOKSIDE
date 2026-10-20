# Pumpkin skins v1

Three cosmetic coats for the Keep the Pumpkin objective ([[PUMPKIN_AND_SOCIAL_COSMETICS]] section 1, [[hero-pumpkin]], [[art-bible]] section 17). **Status (2026-10-20): authored and exported in Blender, NOT uploaded.** The catalog rows are art `IN_PROGRESS`, so nothing is sold, shelved or published until the lead imports them and flips the rows to `FINAL`.

## The rule

**Viewer's own** (the content doc's Option A): the match has one shared pumpkin; every player sees it in *their own* equipped skin all match. The server decides what a player wears: `Platform/IdentityFlair` writes the Player attribute `SS_PumpkinSkin` (the template name) from the saved profile, only for an owned, equipped, FINAL skin. The client (`PumpkinPresenter`) shows `ReplicatedStorage.ObjectiveArt.<template>` for its own player and falls back to the default hero pumpkin when the attribute is unset, malformed or the template is not imported. Pure rules and specs: `Shared/Pumpkin/PumpkinSkins` (client choice) and `IdentityFlair.pumpkinSkin` (server publish), `tests/PumpkinSkins.spec.luau`. Podium and profile-card display of the owner's pumpkin (the doc's two "everyone sees it" places) are a later step; Option B (carrier's skin) stays a post-EA experiment.

## The skins

All use the hero pumpkin v2 geometry unchanged (same body, stem, leaf, UVs, 4,488 triangles, silhouette and StemBase), so the carry volume, the Lit Fuse seams and every cue are untouched; only the one material differs. Rules checked against the content doc 1.2: carved openings and seams glow in the objective's orange, nothing on the stem reads as wick, candle or flame, no timer shapes, mid-to-dark shells or pale shells with a dark rim.

| Item id | Name | Look | Template |
|---|---|---|---|
| `pumpkin_skin_tallow` | Tallow Pumpkin | pale honey candle-wax shell, poured wax cap round the stem, frozen drips with burnt-amber edges, plain waxy stem (no wick), grooves burnt amber so the seams glow through the wax | `PumpkinSkin_Tallow` |
| `pumpkin_skin_inkwell` | Inkwell Pumpkin | ink-blue black shell, bone-cream pen line art (lobe contours, shoulder hatching, dashes), glossy wet ink drips and stem, a crooked carved face whose openings take the Lit Fuse glow | `PumpkinSkin_Inkwell` |
| `pumpkin_skin_patchwork` | Patchwork Pumpkin | stitched quilt cloth, each lobe its own mended fabric, darned seams with the glow between the stitches, three sewn patches, two buttons, a twine-cuffed burlap stem, a felt leaf | `PumpkinSkin_Patchwork` |

Coin price 400 each (`Economy/LaunchCatalogPricing.PUMPKIN_SKIN_COINS`, TUNABLE, inside the locked 300-500 PumpkinSkin band), Coin shop only, never a crate (`LaunchCatalog.validate` refuses a crate pumpkin skin). They stand on the shop's Flair shelf once FINAL.

## Files

Build: `blender -b --factory-startup --python tools/blender/objective/build_pumpkin_skins.py` (`-- --only tallow|inkwell|patchwork`, `--no-renders`). Background Blender only.

| Per skin `<Name>` | Path |
|---|---|
| Source | `art/blender/objective/SPK_PumpkinSkin_<Name>.blend` |
| FBX (Body + Stem) | `art/blender/objective/export/SPK_PumpkinSkin_<Name>.fbx` |
| Textures | `art/textures/objective/SPK_PumpkinSkin_<Name>_Color.png`, `_Roughness.png`, `_EmissiveMask.png` |
| Review renders | `docs/art/reference/pumpkins/<Name>_{Front,ThreeQuarter,Back,Top,LitFuse_Lit,LitFuse_Hot,LitFuse_NearPop}.png` (Blender, Cycles/EEVEE per `build_kit`; not Roblox lighting) |
| Manifest | `assets/objective/pumpkin_skins.json` |

## Import (needs the owner; nothing here is uploaded)

Because the geometry is identical, the cheapest route needs **no new mesh**: upload only the nine textures and clone the existing hero template.

1. Upload the nine PNGs as images under RolaWorks (group 446344096).
2. Put the ids in `tools/roblox/assemble-pumpkin-skins.luau`, run it in Studio Edit mode in a place that has `ObjectiveArt.HeroPumpkin`. It clones the hero Model three times as `PumpkinSkin_Tallow`, `PumpkinSkin_Inkwell`, `PumpkinSkin_Patchwork` (the names the runtime expects) with the skin's three images on the Body and Stem SurfaceAppearances.
3. Save `ObjectiveArt` back to `assets/objective/ObjectiveArt.rbxmx`.
4. Flip the three `pumpkinSkin` rows to `art = "FINAL"` in `Catalog/LaunchCatalog` (the `previewRef` is already the template name) and set `"imported": true` in the manifest.
5. Studio check (not yet done): buy and equip in the shop, play Keep, and look at carried, loose and every Lit Fuse state. `PumpkinVisual.BODY_TINT` (152, 122, 110) applies to every Body; the Blender renders do not use it, so a pale Tallow or a dark Inkwell may want a per-skin tint (unverified).

If the FBX route is preferred instead, import the FBX with Set Pivot to Scene Origin and build the Model like `tools/roblox/assemble-hero-pumpkin.luau`.
