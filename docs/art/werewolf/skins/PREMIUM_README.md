# Werewolf: Moonlit Inspector (Premium, 149 Robux design target, `werewolf_skin_premium`)

Status: AUTHORED in background Blender and verified there only. **Nothing is uploaded, no asset id exists, nothing was imported into Studio** (IMPLEMENTED, NOT YET VERIFIED in Roblox). The catalog row stays PLANNED. This replaces the v2 "Lamplit Detective" (tweed capelet), which read as a recolor of the default from the front.

## What it is

- Accessory (296 triangles, one mesh, Head and UpperTorso only, no new bones): a crooked battered plum top hat with a moon-silver band seated into the crown behind the ears, brim touching the skull (ears still read), a short stiff plum inverness cape over the upper back with a silver-piped hem (herringbone with a moon-silver pinstripe; reads from 3/4 and back; the front stays open so the arms swing free), a narrower plum waistcoat panel (cream belly shows at its sides) with two brass buttons, and a larger brass magnifier pendant (glinting pale lens) on the waistcoat.
- Repaint: darker charcoal-slate fur (back, limbs, mane) with a lighter cool cream-grey belly and muzzle and a moonlit sheen as highlights on upward-facing fur only and silver guard hairs, cream chest kept, harness and belt patches turned plum leather, painted brass chain to the pendant.
- Not done: the plum scarf and front shoulder lapels were tried and cut (they read as floating paper against the mane and shoulder spikes). The cape is therefore a back/3-4 read; the front silhouette comes from the hat, waistcoat and pendant.

## Budget and rules

Default 7,950 triangles vs the validator's 8,000. As in v2, inside this PREMIUM blend and FBX only the 440-triangle Eyes mesh is decimated to 120 (same UVs, group and texture; default untouched) to pay for the accessory: total 7,926. Body mesh hash identical to the default (`0726b8cf5942e6c2`). Textures: body Color 1024 / Roughness 512, accessory Color 256 / Roughness 128. Materials 3 of 3.

## Numbers (`premium_validation.txt`)

| | |
|---|---|
| Accessory / total triangles | 296 / 7926 of 8,000 |
| Validator carry gap (rest, rule 0.5) | 1.82 (default 2.41; the hat top is now the nearest part) |
| Accessory worst gap to the carried pumpkin over rest, 7 stress poses and the monster's pose set | 1.18 |
| Hat distance to the HatAttachment socket | 0.65 OK |
| Validator result | FAIL NORMALS_INSIDE_OUT, pre-existing and identical to the default |

## Files

`art/blender/monsters/werewolf/skins/SS_Werewolf_Skin_Premium.blend`, `art/textures/werewolf/skins/premium/`, `art/export/werewolf/skins/premium/SS_Werewolf_Skin_Premium.fbx`, review renders `premium_front/34/back/closeup/night/vs_default.png` (Blender stand-ins, NOT Studio captures; vs_default now has front, 3/4 and back rows), `premium_report.json`, `premium_validation.txt`.
Rebuild (separate background Blender each): `build_premium.py -- Werewolf` (from the default blend), `render_premium.py`, `export_premium.py`, `validate_premium.sh Werewolf` (spec: `tools/blender/skins/premium/specs/werewolf.py`).

## Open items

Studio import, SkinValidator, play-mode night read and pumpkin-glow checks are not done. Per-pose accessory-vs-arm penetration was not measured (the cape stays on the upper back, above the arms' swing). Roblox PBR here is colour plus roughness only, so brass and glass read through roughness. The eyes mesh is decimated in this skin only.
