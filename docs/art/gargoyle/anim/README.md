# Gargoyle animation clips (Blender stand-ins, not Studio captures)

Hub emote clip. 30 fps, in place, root horizontal drift <= 0.05 stud, no NaN, quaternion signs continuous, all bones exist on the rig. Not verified in Studio or in play.

| Clip | Frames (incl. end) | Seconds | Loop | Markers | Lowest vs rest ground | Edge stretch p99.5 / max |
|---|---|---|---|---|---|---|
| SS_Gargoyle_Emote_GrumpySalute | 79 | 2.6 | once | Glare 9, Snap 15, Huff 54, TurnAway 66 | -0.0058 | 2.017 / 3.213 |

Loops start and end on the same key; the KeyframeSequence builder drops the duplicate last loop frame.

## Method
Grumpy Stone Salute: scowling pre-glare, a stone-stiff BACK-eased snap to attention with one fist to the brow and wings clamped tight, a held salute with a grumble tremor, a huff (wings puff once), a turn-away.

Built by tools/blender/gargoyle/emote_grumpy_salute.py (a thin script over tools/blender/presentation/anim_common.py) from the skin blend, which is never saved. New blend: art/blender/monsters/gargoyle/anim/SS_Gargoyle_Emote_Anim.blend. Sampled JSON: art/blender/monsters/gargoyle/anim/export/. KeyframeSequences: assets/skins_draft/anims/gargoyle/*.rbxmx.

## Validation
docs/art/gargoyle/anim/validation_emote.json. Baseline: shipped Idle: lowest -0.06, edge stretch p99.5 1.9 / max 3.2 (the new emote 2.0 / 3.2).

## Known issues
The salute fist reaches the brow/horn from the side camera; from the front the raised arm is partly hidden behind the head. The chunky head blocks a true flat-hand salute.

## Rebuild
```
SS_OVERWRITE_NEW=1 "C:/Program Files/Blender Foundation/Blender 5.2/blender.exe" -b --factory-startup art/blender/monsters/gargoyle/default/SS_Gargoyle_Default.blend --python tools/blender/gargoyle/emote_grumpy_salute.py
node tools/roblox/build-monster-clips.mjs gargoyle --clips art/blender/monsters/gargoyle/anim/export/SS_Gargoyle_Emote_Clips.json --out assets/skins_draft/anims/gargoyle
```
The sheets show frames (top row 3/4 front, bottom row side) labelled on the images.
