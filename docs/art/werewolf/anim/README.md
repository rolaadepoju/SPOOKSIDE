# Werewolf animation clips (Blender stand-ins, not Studio captures)

Select, Ready, TopKeepers, Mastery and the Hub emote Moonward Howl. 30 fps, in place, root horizontal drift <= 0.05 stud, no NaN, quaternion signs continuous, all bones exist on the rig. Not verified in Studio or in play.

| Clip | Frames (incl. end) | Seconds | Loop | Markers | Lowest vs rest ground | Edge stretch p99.5 / max |
|---|---|---|---|---|---|---|
| SS_Werewolf_Mastery | 85 | 2.8 | loop | Open 18, Offering 36, Bow 66 | -0.0104 | 1.921 / 4.129 |
| SS_Werewolf_Ready | 43 | 1.4 | once | Coil 5, Set 9, Release 33 | -0.0892 | 2.073 / 5 |
| SS_Werewolf_Select | 73 | 2.4 | loop | Notice 10, MoonLook 29, Stare 47 | 0 | 1.669 / 3.287 |
| SS_Werewolf_TopKeepers | 41 | 1.333 | loop | Pump 0, Pump 20 | -0.0263 | 1.815 / 4.199 |
| SS_Werewolf_Emote_MoonwardHowl | 103 | 3.4 | once | HowlStart 34, HowlFade 72, Nod 92 | -0.0261 | 2.172 / 4.131 |

Loops start and end on the same key; the KeyframeSequence builder drops the duplicate last loop frame.

## Method
Restrained Hunchback Hunter: Select straightens the hunch and tests the moon, then snaps to a hard stare (BACK easing); Ready is a calm predator coil and held SET (trembling); TopKeepers an alternating smug fist-pump with a knee bounce; Mastery a slow ceremonial offering to the moon then a reverent bow; Emote Moonward Howl: gather, rise, a held jaw-working howl, fade, nod. Fists go up through the elbow (shoulder cone 110). Shared ground snap on.

Built by tools/blender/werewolf/presentation_animations.py (a thin script over tools/blender/presentation/anim_common.py) from the skin blend, which is never saved. New blend: art/blender/monsters/werewolf/anim/SS_Werewolf_Presentation_Anim.blend. Sampled JSON: art/blender/monsters/werewolf/anim/export/. KeyframeSequences: assets/skins_draft/anims/werewolf/*.rbxmx.

## Validation
docs/art/werewolf/anim/validation.json. Baseline: SS_Werewolf_Default_Anim.blend baseline (Idle/Run/Pounce/Carry): lowest -0.31 (Run), -0.87 (Pounce); edge stretch p99.5 1.3-2.6, max 1.8-5.3.

## Known issues
Mastery bow: the hands pass close to the snout (reads as reverent, check in Studio). Tail rotation is bone-only (no tail mesh bending beyond the 3 bones). Select is 2.4 s, Emote 3.4 s.

## Rebuild
```
SS_OVERWRITE_NEW=1 "C:/Program Files/Blender Foundation/Blender 5.2/blender.exe" -b --factory-startup art/blender/monsters/werewolf/default/SS_Werewolf_Default.blend --python tools/blender/werewolf/presentation_animations.py
node tools/roblox/build-monster-clips.mjs werewolf --clips art/blender/monsters/werewolf/anim/export/SS_Werewolf_Presentation_Clips.json --out assets/skins_draft/anims/werewolf
node tools/roblox/build-monster-clips.mjs werewolf --clips art/blender/monsters/werewolf/anim/export/SS_Werewolf_Emote_Clips.json --out assets/skins_draft/anims/werewolf
```
The sheets show frames (top row 3/4 front, bottom row side) labelled on the images.
