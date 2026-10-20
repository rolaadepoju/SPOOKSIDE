# MASTERED skins (candle 10)

LADDER row `skin_mastered` (kind `skin`, `src/shared/Catalog/LaunchCatalog.luau`): the most prestigious skin a player earns for a monster. Ten finishes, one per launch monster. **Status: AUTHORED, NOT UPLOADED, NOT WIRED.** No Roblox ids exist; the catalog row stays as it is until the owner uploads the PNGs.

## Look: night-gold / candle-gilt

Each is the monster's own base look, elevated, in the Midnight Paper & Ink language:

- an ink-dark, low-chroma base that keeps the default's painted structure (the base texture is translated, not replaced);
- warm antique gold (a four-stop ramp from shadowed leaf to candle highlight, never flat yellow) on trim, edges and named regions of the default, lit by form (up-facing surfaces catch more) and polished (low roughness), so it reads as metal under the night grade;
- one or two embossed candle-flame roundels (gilt outline, dark inlay, bright core). The Mastery candle device is reserved for Mastery items, and this is one;
- no emissive, no noise, no new colour that fights a gameplay signal. Eyes, Face and Glow textures are the default's, so the Skeleton's yellow Collapse cue and the Ghost's cyan Phase cue are unchanged.

It is distinct from the Coin finish (a colour re-grade of the whole body), the Premium skin (an accessory and its own mesh) and the base (full colour).

| Monster | Look |
|---|---|
| Werewolf | ink-plum fur, gilded claws, spikes, ear rims and back plate, bronze-dark chest bearing a flame |
| Witch | ink-navy robe and hat, gilded hat band, hem, brim edge and gloves, a robe flame front and back |
| Ghost | ink-violet sheet, gold pinstripes on the neck and tail, a ringed flame on the back of the head |
| Skeleton | cream bone stays the main surface; gold only on joints, the crown ridge and two flames (sternum, back of skull) |
| Mummy | ink wraps with gold-leaf wraps where the default is brightest, the turquoise gem kept, a flame on the belly |
| Patchwork | ink cloth, gilded belt, patches, stitch lines and stem, warm parchment head, a flame on the chest |
| Scarecrow | ink-plum coat, gilded straw cuffs, buttons and hat band, dimmed burlap head, a flame on the chest |
| Gargoyle | ink slate, gilded horns, claws and the default's cracks (kintsugi), a flame on the belly and one on each wing |
| Slime | ink teal-indigo, gilded stem and base pinstripes, a ringed flame on the belly |
| Vampire | ink-violet coat, the default's gold trim brought up to gilt, a flame on the chest and one on the cape |

## Pipeline (same as the Coin finishes, texture-only, same UVs)

- Authored in a **background** Blender only: `tools/blender/skins/mastered/` (`run_mastered.ps1` or `.sh`, `build_mastered.py`, `mastered_defs.py` for the per-monster specs, `mastered_lib.py`, `render_mastered.py`). The default blend is opened read only and never saved; mesh, UVs, rig and weights are untouched (the build prints a mesh hash check).
- Output: `art/textures/<m>/skins/mastered/SS_<M>_Skin_Mastered_Color.png` (1024), `_Roughness.png` (512) and `_Metalness.png` (512: 1.0 on every gilt region, 0.0 elsewhere, anti-aliased; gold roughness about 0.30; gold base colour #B8862B to #D9A441 so metal plus colour reads as polished gold). Git LFS.
- Review renders: `docs/art/reference/mastered/<m>_night_compare.png` and `<m>_studio_compare.png` (columns base | Coin finish | MASTERED; rows front, three-quarter, close-up; the Vampire has no Coin finish on its base mesh). The night look is a Blender stand-in for the Crooked Suburb grade, not a Studio capture.
- Manifest: `assets/skin_manifests/mastered_skins_upload.json` (status `PENDING_OWNER_UPLOAD`, no ids, sha256 per PNG).

## After the owner uploads the 30 PNGs as Images

Write `{ "SS_Werewolf_Skin_Mastered_Color.png": "<imageId>", ... }` (all 30 names in the manifest), then:

```
node tools/skins/build-finish-templates.mjs --kind mastered --check <ids.json>
node tools/skins/build-finish-templates.mjs --kind mastered <ids.json>
```

This writes `assets/skins/SS_<M>_Skin_Mastered_FBX.rbxmx` for all ten: each is the default template with only the body name, `ColorMap`, `RoughnessMap` and `MetalnessMap` swapped (the body `TexturePack` dropped), the same pattern as the Coin finishes. Then wire the catalog `previewRef`/template for `skin_mastered` and check it in Studio.
