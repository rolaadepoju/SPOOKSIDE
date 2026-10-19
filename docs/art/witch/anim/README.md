# Witch presentation clips

Select, Ready, TopKeepers, Mastery and the Hub emote Hat-Tip Flourish. 30 fps, in place, authored on the gameplay rig
(`SS_Witch_Default_Rig`), same pipeline as the Werewolf (`tools/blender/presentation/anim_common.py`).

## Clips

| Clip | Frames | Seconds | Loop | Markers (frame) |
|---|---|---|---|---|
| SS_Witch_Select | 67 (0-66) | 2.2 | loop | HatLead 9, TipFlick 17, Flourish 27 |
| SS_Witch_Ready | 41 (0-40) | 1.33 | once, ends on idle_a (hold ~0.4 s, f10-22) | Cock 5, Set 10, Release 31 |
| SS_Witch_TopKeepers | 45 (0-44) | 1.47 | loop | HatTip 0, Hop 20, HatTip 30 |
| SS_Witch_Mastery | 85 (0-84) | 2.8 | loop | Present 22, Hold 44, Lower 72 |
| SS_Witch_Emote_HatTipFlourish | 103 (0-102) | 3.4 | once, ends on idle_a | TakeBrim 22, Tip 34, TipFlop 44, Wink 56, Flourish 78 |

Select and Ready start/end on the Witch's `idle_a` key. Markers are presentation cues only.

## Method

`tools/blender/witch/presentation_animations.py` reuses `witch_animations` (idle, hat chain `X_Hat_01..03` via
`__hat__`, `rf.apply_pose`, `bw.apply_face`, `bw.apply_hand`). Each key = body pose (world-direction DSL) + face
(`focus`, `menace`, `casting`, `victory` plus new additive `wink`, `smirk`, `proud`, `glad`) + hand shape (`open`, `claw`,
`splay` plus new `pinch`, `cup`). The hat leads: base bone tilts first, tip bone overshoots a beat later. The ground snap
and CYCLES loops come from the lib. Joint limits respected; the arm rises through the elbow.

## Validation (docs/art/witch/anim/validation.json)

No NaN, no FAIL, quaternion norm and sign flips 0, root horizontal drift 0.0, loop seam error 0.0 for all loops.

| Clip | lowest_vs_rest_ground | edge_stretch p99.5 | max |
|---|---|---|---|
| Select | 0.0 | 3.14 | 10.6 |
| Ready | -0.003 | 2.49 | 15.9 |
| TopKeepers | -0.021 | 3.35 | 11.4 |
| Mastery | 0.0 | 2.48 | 9.9 |
| Emote | -0.004 | 3.43 | 13.0 |
| baseline Idle / Carry / HexGust / Run | 0 / 0 / 0 / -0.202 | 2.04 / 2.21 / 2.96 / 2.38 | 9.7 / 10.5 / 11.0 / 10.4 |

## Known issues

- Edge stretch p99.5 of 3.1-3.4 in Select, TopKeepers and Emote is above the baseline 2.0-3.0. It comes from the sleeve and
  hat chain with the hand at the brim or the hat tilted hard; reducing the elbow bend and pinch curl helped only slightly.
  Real fix is in the skin weights.
- Ready f10-22: the lowered brim hides most of the face, so the widening grin is only a sliver in the front row.
- The hand at the brim is a cartoon pinch (a small fist), not a fingertip tip; the hand does not touch the brim exactly in
  every frame (no contact constraint).
- Ready max edge stretch 15.9 (the cock pose, f5) is a single worst edge; p99.5 is fine.
- Wink is a small change at phone size; verified only in the 240x320 review tiles.
- Not played in Studio.

## Sheets (two rows: front 3/4, side)

- witch_select.png: 0, 9, 17, 27, 36, 58
- witch_ready.png: 0, 5, 10, 15, 31, 40
- witch_topkeepers.png: 0, 10, 20, 30
- witch_mastery.png: 0, 22, 44, 72, 84
- witch_emote_hattipflourish.png: 0, 12, 22, 34, 44, 56, 78, 92

## Rebuild

```
blender -b --factory-startup art/blender/monsters/witch/default/SS_Witch_Default.blend --python tools/blender/witch/presentation_animations.py
node tools/roblox/build-monster-clips.mjs witch --clips art/blender/monsters/witch/anim/export/SS_Witch_Presentation_Clips.json --out assets/skins_draft/anims/witch
node tools/roblox/build-monster-clips.mjs witch --clips art/blender/monsters/witch/anim/export/SS_Witch_Emote_Clips.json --out assets/skins_draft/anims/witch
```

Re-running over the existing output needs `SS_OVERWRITE_NEW=1` (then delete any `.blend1`). `SS_DENSE=1` renders dense
sheets for inspection (do a normal run afterwards to restore the review sheets).
