# Midnight Mail pass art (skins and clips)

Status words: **AUTHORED in Blender and checked there; nothing is uploaded, no asset id exists, nothing was imported into Studio**
(IMPLEMENTED, NOT YET VERIFIED in Roblox). Every render here is a Blender stand-in, not a Studio capture.
Content plan: `docs/content/BATTLE_PASS_CONTENT_PLAN.md`. Pass manifest: `src/shared/Seasons/PassCatalog.luau`.

## What exists

| Tier | Track | Item | Monster | Art | Where |
|---|---|---|---|---|---|
| 1 | premium | `mm_skin_dead_letter_clerk` Dead Letter Clerk | witch | skin + accessory (142 tris) | `art/blender/monsters/witch/skins/` |
| 5 | premium | `mm_emote_lick_and_stamp` | witch | emote, 4.2 s once | `assets/skins_draft/anims/witch/` |
| 8 | premium | `mm_pose_signed_receipt` | witch | result pose, 2.2 s loop | same |
| 10 | premium | `mm_skin_parcel_post` Parcel Post | skeleton | skin + accessory (274 tris) | `art/blender/monsters/skeleton/skins/` |
| 12 | free | `mm_emote_special_delivery` | ghost | emote, 3.67 s once | `assets/skins_draft/anims/ghost/` |
| 13 | premium | `mm_emote_return_to_sender` | skeleton | emote, 4.93 s once | `assets/skins_draft/anims/skeleton/` |
| 16 | premium | `mm_skin_special_handling` Special Handling | vampire | skin + accessory (164 tris) | `art/blender/vampire/skins/` |
| 16 | free | `mm_skin_postage_paid` Postage Paid | werewolf | REPAINT ONLY (no new FBX) | `art/textures/werewolf/skins/pass/` |
| 18 | premium | `mm_ready_night_sorting` | skeleton | READY, 2.0 s loop | `assets/skins_draft/anims/skeleton/` |
| 20 | premium | `mm_skin_lost_letter` Lost Letter | ghost | skin + accessory (106 tris) | `art/blender/monsters/ghost/skins/` |
| 23 | premium | `mm_emote_couriers_courtesy` | werewolf | emote, 3.87 s once | `assets/skins_draft/anims/werewolf/` |
| 24 | premium | `mm_pose_signed_sealed` | ghost | result pose, 2.4 s loop | `assets/skins_draft/anims/ghost/` |
| 24 | free | `mm_pose_parcel_presented` | skeleton | result pose, 2.0 s loop | `assets/skins_draft/anims/skeleton/` |
| 26 | premium | `mm_skin_airmail` Airmail | mummy | skin + accessory (168 tris) | `art/blender/monsters/mummy/skins/` |
| 28 | premium | `mm_ready_final_delivery` | werewolf | READY, 2.0 s loop | `assets/skins_draft/anims/werewolf/` |
| 30 | premium | `mm_skin_night_courier` Night Courier | werewolf | skin + accessory (270 tris, eyes decimated) | `art/blender/monsters/werewolf/skins/` |

Identity items (titles, banners, badges, nameplates) were already FINAL; the pass was waiting on these 16 fitted pieces only.

## Skins

One family, one palette (`tools/blender/skins/midnight_mail/palette.py`): kraft paper, twine, parchment, postal navy, airmail blue, a
muted oxblood stamp ink and brass. Motifs: airmail bars, perforated postage stamps, postmarks with cancellation lines, address labels.
No saturated red, magenta, cyan, yellow or orange mass. All skins keep the default body mesh/UV/weights byte for byte (hash in each
`docs/art/<m>/skins/pass_<spec>_validation.txt`), stay inside the 8,000-triangle validator limit, and the accessory is weighted to at
most two contract bones. The pipeline is `premium_lib` (Oklab repaint + one skinned accessory with its own 256/128 atlas); the Vampire
uses its own `build_skin.py` variant `SpecialHandling` plus `build_accessory_special_handling.py`.

Rebuild (every step is a separate background Blender; the default blends are opened read only and never saved):

```
bash tools/blender/skins/midnight_mail/run_pass.sh <Witch|Skeleton|Ghost|Werewolf|Mummy> <spec> [build render check export]
bash tools/blender/vampire/skins/run_special_handling.sh [build accessory render check export]
blender -b --factory-startup --python tools/blender/skins/midnight_mail/contact_sheet_pass.py
node tools/skins/build-pass-skins.mjs --write-manifest        # then --check
```

Specs: `dead_letter_clerk`, `parcel_post`, `lost_letter`, `night_courier`, `postage_paid`, `airmail` (`tools/blender/skins/midnight_mail/specs/`).
FBX files are exported into the tracked `art/blender/monsters/<m>/skins/export/` and `art/blender/vampire/skins/export/`.

Review: `docs/art/battle_pass/MIDNIGHT_MAIL_SKINS_SHEET.png` (rows: default 3/4, pass 3/4, pass back, pass under the night grade
approximation, accessory close-up) and per skin `docs/art/battle_pass/skins/mm_<spec>_{vs_default,34,front,back,night,closeup}.png`.

## Clips

Authored on each monster's real rig with the shipped pose DSL (`tools/blender/<m>/pass_animations.py`, shared sampler
`tools/blender/presentation/anim_common.py`), sampled to `art/blender/monsters/<m>/anim/export/SS_<M>_Pass_Clips.json`, and built into
KeyframeSequence `.rbxmx` by `tools/roblox/build-monster-clips.mjs`. The Skeleton's chunk-overlap check is clean for every key.

```
bash tools/blender/run_pass_clips.sh <witch|skeleton|werewolf|ghost> [blender|rbxmx]
node tools/roblox/build-pass-clips-manifest.mjs [--check]
```

Priorities: emotes Action, READY and result poses Action2 (the runtime sets `Looped` per role; result poses loop as a hold). Review
sheets: `docs/art/battle_pass/clips/<m>/<m>_<clip>.png` (front row, side row), validation numbers in `pass_validation.json` next to them
(edge stretch is in the range of the shipped clips of the same rig).

## Registering the ids (the lead's step)

ONE file: `src/shared/Catalog/PassArt.luau`.

- Skin: after the owner uploads and the template is assembled (steps in each `pass_skins_upload.json` entry, `assemble`), drop
  `assets/skins/SS_Mm_Skin_<Item>_FBX.rbxmx` and set `SKINS.<itemId>.final = true`. The catalog row turns FINAL with
  `previewRef = <template>` (until then it is AUTHORED). Postage Paid needs no Studio import: `node tools/skins/build-pass-skins.mjs <map.json>`
  clones the Werewolf default template with the two swapped maps.
- Clip: paste `rbxassetid://<digits>` into `CLIPS.<itemId>.id` and the same digits into `assetId` in `pass_clips_upload.json` (set
  `status` to what it is). Emote clips reach the Hub emote wheel through `Presentation/EmoteClips` automatically; READY and
  result-pose clips resolve through `EmoteClips.passClip(itemId, monsterId, role)`.
- `tools/tests/ui-static-checks.mjs` (check 22) refuses a final skin without its template file, a registry id missing from the
  manifest, and authored length / loop disagreeing with the registry. `tests/PassArt.spec.luau` proves the rest on the real 30-tier manifest.

## Honest weaknesses

- Nothing was seen in Studio or the 3D Importer: bone weights, accessory placement and the template assembly are proven in Blender only.
- Night Courier's fur repaint reads close to the default's brown-grey in the Workbench stand-in; the cap, bandolier and satchel carry it.
  The cap sits on the hump behind the head (the hat socket stays free); the eyes mesh must be the 120-triangle decimated copy in that template.
- Parcel Post: the shoulder straps and shipping tag are small and hard to read from the front; the parcel on the back carries the skin.
- Dead Letter Clerk: the satchel sits behind the casting hand (the hand covers that flank from the front); the belt has a gap at the back.
- Special Handling: the tag and envelope are small at chest height and partly hidden by the hands in some poses.
- Clip review is from still sheets, not playback: the Skeleton head shakes and the Werewolf scans are subtle at thumbnail size; the
  emotes run 3.7 to 4.9 s (long next to the shipped 2.6 s Cape Flourish); the Ghost emote's root rise reaches 0.9 studs (hover, ground snap off).
- No runtime consumer plays a READY animation or result pose cosmetic yet (only emotes have a wheel): the registry and
  `EmoteClips.passClip` are ready, the equip/playback hooks are not part of this work.
