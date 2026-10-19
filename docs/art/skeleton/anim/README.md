# Skeleton presentation clips

Select, Ready, TopKeepers, Mastery and the Hub emote Bone-Rattle Dance (phase 2). 30 fps, in place, authored in
background Blender with `tools/blender/skeleton/presentation_animations.py` over the shared
`tools/blender/presentation/anim_common.py` (same pipeline as the Werewolf).

| Clip | Frames | Seconds | Loop | Markers (frame) |
|---|---|---|---|---|
| SS_Skeleton_Select | 73 (0-72) | 2.4 | loop, first key == last key (idle_a) | SquareUp 9, Challenge 19, Knock 45 |
| SS_Skeleton_Ready | 43 (0-42) | 1.4 | once, ends at idle_a | Load 7, Clack 12, Hold 17 |
| SS_Skeleton_TopKeepers | 49 (0-48) | 1.6 | loop | Pump 0, Pump 24 |
| SS_Skeleton_Mastery | 91 (0-90) | 3.0 | loop | Rise 22, Salute 44, Lower 76 |
| SS_Skeleton_Emote_BoneRattleDance | 113 (0-112) | 3.73 | once, ends at idle_a | BeatA 20/44, BeatB 32/56, BigA 70, BigB 78, Clack 92 |

## Method

"The Rattle Bruiser": Select squares up in the knuckle stance, jaw chatters, skull tilts, fists knock together at the belly.
Ready is a boxer guard (fists up through the elbow), jaw clack, shiver, ~0.5 s hold. TopKeepers is an alternating-pump
shimmy with laughing jaw. Mastery is chest out, slow rib heave, right fist salute, skull tilted up, jaw slightly open.
The emote is a beat dance (hip sway, alternating arm swings, bobbing skull) ending in a jaw clack.

Poses use the existing world-direction DSL (`poses.arms/legs/merge`) plus the face expressions of `skeleton_face`
(a custom jaw/skew/brow/eyes expression per key). Shivers are the Rattle scatter helper at 0.02-0.14 of full scale
(outward-only offsets, children inherit). Ground snap, CYCLES loops, EXPO snaps on Clack/Knock, JSON sampling and
validation come from `anim_common`. Joint limits and bone names follow `docs/art/rig-contract.md`; no carry sockets touched.

Every key is checked with `deform_skeleton.overlaps` against rest and the build aborts unless there are zero NEW chunk
overlaps (KEYS_CLEAN; `SS_FORCE=1` overrides, `SS_CHECK_ONLY=1` only checks). Final keys: 0 new overlaps.

## Validation (docs/art/skeleton/anim/validation.json)

No NaN, no FAIL, quaternion norm error 0, no sign flips, root horizontal drift 0.0 (limit 0.1), loop seam error 0 on
all loops, edge stretch p99.5 and max 1.0 (rigid chunks), same as the baseline Idle/Run/Carry/Rattle. Lowest vertex vs
rest ground is -0.003 to -0.008 studs for the new clips (ground snap), baseline -0.0 to -0.18 (unsnapped).

## Review sheets (two camera rows: front 3/4, side)

- skeleton_select.png: frames 0, 9, 19, 23, 40, 45, 60
- skeleton_ready.png: 0, 7, 12, 17, 23, 42
- skeleton_topkeepers.png: 0, 12, 24, 36
- skeleton_mastery.png: 0, 22, 44, 60, 76
- skeleton_emote_bonerattledance.png: 0, 10, 20, 32, 70, 78, 86, 92

## Known issues

- The lantern jaw sits in front of the chest and blocks the centre, so "fist knocks palm" is a two-fist knock at belly
  height below the jaw (hands meet at rest of overlap checks, they do not interpenetrate); it reads as a fist-bump, not a palm slap.
- The Select skull tilt is subtle (head roll was limited to ~10 degrees; more drives the skull into the upper torso chunk).
  The challenge reads mostly through the jaw chatter and the square-up.
- Hip sway in the emote is modest (lean plus alternating leg offsets) because root drift must stay under 0.1 stud.
- Left/right hands are asymmetric in the review images because of the camera angle, not the poses.
- Not yet reviewed in Studio; no upload (owner step).

## Rebuild

```
SS_OVERWRITE_NEW=1 "/c/Program Files/Blender Foundation/Blender 5.2/blender.exe" -b --factory-startup \
  art/blender/monsters/skeleton/default/SS_Skeleton_Default.blend --python tools/blender/skeleton/presentation_animations.py
node tools/roblox/build-monster-clips.mjs skeleton --clips art/blender/monsters/skeleton/anim/export/SS_Skeleton_Presentation_Clips.json --out assets/skins_draft/anims/skeleton
node tools/roblox/build-monster-clips.mjs skeleton --clips art/blender/monsters/skeleton/anim/export/SS_Skeleton_Emote_Clips.json --out assets/skins_draft/anims/skeleton
```

Delete stray `.blend1` after a re-run.
