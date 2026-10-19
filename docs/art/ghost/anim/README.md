# Ghost presentation clips

Select, Ready, TopKeepers, Mastery and the Hub emote Almost-Scary Bow. 30 fps, in place (root horizontal drift 0.0), Taffy Phantom personality: smooth acceleration then spectral snaps (BACK easing on the snap keys), stretch through root rise, torso lean and a lagging tail chain. Legs stay tucked (hidden). Faces are bone motion only (lid, glance, tilt, mouth); no new geometry.

| Clip | Frames (incl. end) | Seconds | Loop | Markers |
|---|---|---|---|---|
| SS_Ghost_Select | 73 (0-72) | 2.40 | yes | Squash 8, Rise 17, Glance 33, Grin 49 |
| SS_Ghost_Ready | 43 (0-42) | 1.40 (hold f14-f27, 0.43 s) | no, ends at idle_up | Squash 7, Commit 14, Release 27 |
| SS_Ghost_TopKeepers | 49 (0-48) | 1.60 | yes | Bounce 0, Bounce 24 |
| SS_Ghost_Mastery | 85 (0-84) | 2.80 | yes | ChestOut 18, Pride 36, TailCurl 54, EyesOpen 66 |
| SS_Ghost_Emote_AlmostScaryBow | 107 (0-106) | 3.53 | no, ends at idle_up | Crouch 9, Loom 20, Boo 37, Collapse 53, Bow 64, Wink 88 |

Loops start and end on the same key (Select ends on the Ghost's idle_up key, as does Ready/Emote); the exported JSON drops the duplicate loop frame.

## Method
`tools/blender/ghost/presentation_animations.py` (thin script over `tools/blender/presentation/anim_common.py`). Poses use the world-direction DSL via `ghost_rigfit.apply_pose` and faces via `build_ghost.apply_face`. The shared lib got one additive option, `ground_snap` (default True); the Ghost sets it False because it hovers, so the authored root dz is used as is. Joint limits respected (shoulder cone ~110, elbow, waist 20, neck 45); carry sockets untouched.

## Validation (docs/art/ghost/anim/validation.json)
No NaN, no FAIL, no missing bones, quaternion norm error 0, loop seam error 0, root drift 0 for all clips.

| Clip | lowest vs rest ground | edge stretch p99.5 / max |
|---|---|---|
| Select | +0.017 | 2.12 / 7.04 |
| Ready | +0.106 | 1.85 / 5.03 |
| TopKeepers | -0.112 | 1.89 / 3.60 |
| Mastery | +0.146 | 2.15 / 7.13 |
| Emote | -0.044 | 2.55 / 8.98 |
| baseline Idle | -0.075 | 1.31 / 2.30 |
| baseline Run | -0.103 | 1.29 / 1.92 |
| baseline Carry | 0.000 | 1.70 / 3.32 |
| baseline Phase | -0.007 | 1.32 / 2.42 |

Hover height stays within the baseline idle/run band or above it (floating higher is intended for the stretch beats).

## Known issues
- Edge stretch max (5-9x) is above the baseline (about 3.3x); it is a few edges, most likely on the thin thief arm at the extreme arm-up poses (Mastery arms open, Emote loom and boo). p99.5 is 1.9-2.6 vs 1.3-1.7. Worth a Studio check; soften arm poses if it shows.
- TopKeepers' lowest point reaches -0.11 (baseline Run -0.10) from the tail whip between keys; the BACK overshoot is what dips it.
- In the Emote's bow (f64-f76) the face is turned down and mostly hidden from the front camera; it reads as a bow from the side.
- Ready is the subtlest clip (a lean and rise on a small character); the read depends on the stretch and the eyes.
- Review sheets are Workbench renders on the untextured/vertex skin; not Studio-verified, not playtested.

## Sheets (frames; row 1 three-quarter, row 2 front)
- ghost_select.png: 0, 8, 17, 23, 33, 43, 49, 64
- ghost_ready.png: 0, 7, 14, 21, 35, 42
- ghost_topkeepers.png: 0, 6, 12, 18, 24, 36
- ghost_mastery.png: 0, 18, 36, 54, 66, 84
- ghost_emote_almostscarybow.png: 0, 9, 20, 32, 37, 53, 64, 76, 88, 106

## Rebuild
```
SS_OVERWRITE_NEW=1 "/c/Program Files/Blender Foundation/Blender 5.2/blender.exe" -b --factory-startup \
  art/blender/monsters/ghost/default/SS_Ghost_Default.blend --python tools/blender/ghost/presentation_animations.py
node tools/roblox/build-monster-clips.mjs ghost --clips art/blender/monsters/ghost/anim/export/SS_Ghost_Presentation_Clips.json --out assets/skins_draft/anims/ghost
node tools/roblox/build-monster-clips.mjs ghost --clips art/blender/monsters/ghost/anim/export/SS_Ghost_Emote_Clips.json --out assets/skins_draft/anims/ghost
```
Delete any stray `.blend1` after a re-run.
