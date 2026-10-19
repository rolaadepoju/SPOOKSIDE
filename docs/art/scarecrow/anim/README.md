# Scarecrow animation clips (Blender stand-ins, not Studio captures)

Hub emote clip. 30 fps, in place, root horizontal drift <= 0.05 stud, no NaN, quaternion signs continuous, all bones exist on the rig. Not verified in Studio or in play.

| Clip | Frames (incl. end) | Seconds | Loop | Markers | Lowest vs rest ground | Edge stretch p99.5 / max |
|---|---|---|---|---|---|---|
| SS_Scarecrow_Emote_CrowCourtesy | 99 | 3.267 | once | DrawUp 10, BowStart 26, CrowFlap 34, Rise 66, CrowGlance 76, Shrug 86 | -0.1241 | 1.291 / 1.536 |

Loops start and end on the same key; the KeyframeSequence builder drops the duplicate last loop frame.

## Method
Crow-Assisted Courtesy using the rig's existing X_Crow bone (no new mesh): the pole draws up, sweeps an arm out and folds into a deep bow while the crow flaps up and bows with it, then rises with the crow caw, a glance at the crow and a shrug. Poses go through apply_clip_pose (floor lock), so the shared ground snap is off.

Built by tools/blender/scarecrow/emote_crow_courtesy.py (a thin script over tools/blender/presentation/anim_common.py) from the skin blend, which is never saved. New blend: art/blender/monsters/scarecrow/anim/SS_Scarecrow_Emote_Anim.blend. Sampled JSON: art/blender/monsters/scarecrow/anim/export/. KeyframeSequences: assets/skins_draft/anims/scarecrow/*.rbxmx.

## Validation
docs/art/scarecrow/anim/validation_emote.json. Baseline: shipped clips: lowest ~0 to -0.12, edge stretch max 1.1-1.5.

## Known issues
The wide hat hides the face during the bow (reads as a bow from the side). The crow flap is only visible beside the hat; check the crow clears the hat in Studio.

## Rebuild
```
SS_OVERWRITE_NEW=1 "C:/Program Files/Blender Foundation/Blender 5.2/blender.exe" -b --factory-startup art/blender/monsters/scarecrow/default/SS_Scarecrow_Default.blend --python tools/blender/scarecrow/emote_crow_courtesy.py
node tools/roblox/build-monster-clips.mjs scarecrow --clips art/blender/monsters/scarecrow/anim/export/SS_Scarecrow_Emote_Clips.json --out assets/skins_draft/anims/scarecrow
```
The sheets show frames (top row 3/4 front, bottom row side) labelled on the images.
