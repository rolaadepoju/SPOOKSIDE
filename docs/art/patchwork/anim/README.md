# Patchwork animation clips (Blender stand-ins, not Studio captures)

Hub emote clip. 30 fps, in place, root horizontal drift <= 0.05 stud, no NaN, quaternion signs continuous, all bones exist on the rig. Not verified in Studio or in play.

| Clip | Frames (incl. end) | Seconds | Loop | Markers | Lowest vs rest ground | Edge stretch p99.5 / max |
|---|---|---|---|---|---|---|
| SS_Patchwork_Emote_ProudBow | 89 | 2.933 | once | ChestOut 12, BowStart 28, StaticShiver 32, Rise 56, TaDa 66 | -0.134 | 1.363 / 2.05 |

Loops start and end on the same key; the KeyframeSequence builder drops the duplicate last loop frame.

## Method
Proud Static Bow: chest out, wooden fist over the heart, stuffed arm sweeping out; a deep stiff bow held while the stuffed arm and curl give a small static-electricity shiver (four short linear keys); proud rise and a one-fist ta-da.

Built by tools/blender/patchwork/emote_proud_bow.py (a thin script over tools/blender/presentation/anim_common.py) from the skin blend, which is never saved. New blend: art/blender/monsters/patchwork/anim/SS_Patchwork_Emote_Anim.blend. Sampled JSON: art/blender/monsters/patchwork/anim/export/. KeyframeSequences: assets/skins_draft/anims/patchwork/*.rbxmx.

## Validation
docs/art/patchwork/anim/validation_emote.json. Baseline: shipped clips: lowest -0.00 to -0.38 (Ready), edge stretch max 1.4-1.5.

## Known issues
Lowest point -0.13 at the bow (baseline Ready -0.38). Edge stretch max 2.05 vs 1.5 at the folded bow.

## Rebuild
```
SS_OVERWRITE_NEW=1 "C:/Program Files/Blender Foundation/Blender 5.2/blender.exe" -b --factory-startup art/blender/monsters/patchwork/default/SS_Patchwork_Default.blend --python tools/blender/patchwork/emote_proud_bow.py
node tools/roblox/build-monster-clips.mjs patchwork --clips art/blender/monsters/patchwork/anim/export/SS_Patchwork_Emote_Clips.json --out assets/skins_draft/anims/patchwork
```
The sheets show frames (top row 3/4 front, bottom row side) labelled on the images.
