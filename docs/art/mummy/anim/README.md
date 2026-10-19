# Mummy animation clips (Blender stand-ins, not Studio captures)

Hub emote clip. 30 fps, in place, root horizontal drift <= 0.05 stud, no NaN, quaternion signs continuous, all bones exist on the rig. Not verified in Studio or in play.

| Clip | Frames (incl. end) | Seconds | Loop | Markers | Lowest vs rest ground | Edge stretch p99.5 / max |
|---|---|---|---|---|---|---|
| SS_Mummy_Emote_UnwindWave | 103 | 3.4 | once | UnwindStart 10, TaDa 50, WaveStart 58, EmbarrassedNod 92 | -0.0006 | 1.365 / 2.409 |

Loops start and end on the same key; the KeyframeSequence builder drops the duplicate last loop frame.

## Method
Unwind and Wave: stiff body twists left and right with the lappets and tail flying out (the wrappings coming undone), droop, a stiff ta-da, a polite wave alternating two mitten poses, an embarrassed nod. Poses reuse mummy_anim_poses (rigid arm shapes).

Built by tools/blender/mummy/emote_unwind_wave.py (a thin script over tools/blender/presentation/anim_common.py) from the skin blend, which is never saved. New blend: art/blender/monsters/mummy/anim/SS_Mummy_Emote_Anim.blend. Sampled JSON: art/blender/monsters/mummy/anim/export/. KeyframeSequences: assets/skins_draft/anims/mummy/*.rbxmx.

## Validation
docs/art/mummy/anim/validation_emote.json. Baseline: shipped Idle/Select/Ready: lowest ~0 to -0.08, edge stretch max 1.3-1.7.

## Known issues
Edge stretch max 2.4 vs baseline 1.7: shoulder-seam pinch at the raised arms, as already noted for the shipped Select/Ready (docs/art/mummy/review/anim/stretch_audit.md). The twist reads modestly from the front; the lappet and tail fling reads best from the side.

## Rebuild
```
SS_OVERWRITE_NEW=1 "C:/Program Files/Blender Foundation/Blender 5.2/blender.exe" -b --factory-startup art/blender/monsters/mummy/default/SS_Mummy_Default.blend --python tools/blender/mummy/emote_unwind_wave.py
node tools/roblox/build-monster-clips.mjs mummy --clips art/blender/monsters/mummy/anim/export/SS_Mummy_Emote_Clips.json --out assets/skins_draft/anims/mummy
```
The sheets show frames (top row 3/4 front, bottom row side) labelled on the images.
