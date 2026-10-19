# Slime animation clips (Blender stand-ins, not Studio captures)

Hub emote clip. 30 fps, in place, root horizontal drift <= 0.05 stud, no NaN, quaternion signs continuous, all bones exist on the rig. Not verified in Studio or in play.

| Clip | Frames (incl. end) | Seconds | Loop | Markers | Lowest vs rest ground | Edge stretch p99.5 / max |
|---|---|---|---|---|---|---|
| SS_Slime_Emote_JellyWobble | 91 | 3 | once | Beat 8, Beat 22, Beat 36, Beat 50, FinalSquash 64, Wobble 76 | 0 | 9.388 / 21.849 |

Loops start and end on the same key; the KeyframeSequence builder drops the duplicate last loop frame.

## Method
Jelly Wobble Dance: four-beat squash, sway, stretch bounce alternating sides and arms, head/curl/drips on lagged tracks (2/4/6 frames), a final big squash, a raised-arms pop and a decaying wobble. Ground snap off (the puddle skirt is the ground contact).

Built by tools/blender/slime/emote_jelly_wobble.py (a thin script over tools/blender/presentation/anim_common.py) from the skin blend, which is never saved. New blend: art/blender/monsters/slime/anim/SS_Slime_Emote_Anim.blend. Sampled JSON: art/blender/monsters/slime/anim/export/. KeyframeSequences: assets/skins_draft/anims/slime/*.rbxmx.

## Validation
docs/art/slime/anim/validation_emote.json. Baseline: shipped clips: edge stretch p99.5 1.3-5.8, max 2.3-13.6 (goo stretch is the design); the emote 9.4 / 21.8.

## Known issues
Edge stretch max 21.8 exceeds the shipped Mastery (13.6): the raised nub arm is pulled out of the shoulder goo; soften the arm raise (ARM_R_UP target) if it shows thin in Studio.

## Rebuild
```
SS_OVERWRITE_NEW=1 "C:/Program Files/Blender Foundation/Blender 5.2/blender.exe" -b --factory-startup art/blender/monsters/slime/default/SS_Slime_Default.blend --python tools/blender/slime/emote_jelly_wobble.py
node tools/roblox/build-monster-clips.mjs slime --clips art/blender/monsters/slime/anim/export/SS_Slime_Emote_Clips.json --out assets/skins_draft/anims/slime
```
The sheets show frames (top row 3/4 front, bottom row side) labelled on the images.
