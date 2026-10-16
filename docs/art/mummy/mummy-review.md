# Mummy stage-1 review sheet and stage-2 production plan

For the owner. Stage 1 = design, ability, blockout, review. Nothing here is final art, nothing is uploaded, nothing is player-visible. Design: `mummy-design.md`. Renders in this folder (`mummy_lineup_front.png`, `mummy_lineup_front_64px_x4.png`, `mummy_lineup_side.png`, `mummy_contact_sheet.png`, `mummy_{A,B,C}_{front,side,back,34,carry_front,carry_side}.png`).

## 1. What stage 1 delivers

| Item | State |
|---|---|
| Identity, personality, silhouette rules, palette, carry plan, animation and sound lists | written (`mummy-design.md`) |
| Three concept directions with a recommendation | C (Headcloth), see design section 5 |
| Ability Tangle Wrap | implemented as a data-driven `AttackBehavior`, 22 headless specs, gated and disabled |
| Greybox blockout | built by `tools/blender/mummy/blockout.py` in a background Blender; contract limits pass for A, B and C |
| Final model, rig, skin, animations, audio, presentation, store entry | NOT started (stage 2) |

## 2. Pass/fail questions for the owner

Answer each PASS or FAIL (a FAIL needs a one-line reason).

Identity and silhouette
1. In `mummy_lineup_front_64px_x4.png`, is the Mummy (recommended C) identifiable from silhouette alone among Ghost, Werewolf, Witch, Skeleton and Vampire?
2. Is the flat-topped, flared headcloth the right "unique read", or does it look like a bucket or a costume hat? (If FAIL: A, B or a new direction?)
3. Is the Mummy clearly NOT a generic bandaged zombie (no outstretched arms, soft toddler stance, shy)?
4. Does the linen ochre read as a different monster from the Skeleton's bone at phone size?
5. Cute/creepy about 80/20: is that the right balance for this monster, or should it be creepier (70/30 like the others)?
6. Is the single ember eye with one covered eye the right face, or does it need two readable eyes for emotion?
7. Is the tail Curl a good Wrap-readability anchor, and is the shoulder streamer worth keeping (it adds width: body 3.9, with the streamer 5.77)?
8. Carry: with the 1.75 clearance wireframe (`mummy_C_carry_front.png`, `_side`), is the pumpkin read clear over the headcloth, and is a 1-stud gap above the flat top acceptable?

Ability
9. Tangle Wrap as the signature: projectile that slows one monster for 1.4 s and caps a carrier's throw at 0.4. Is it fun and distinct, or too weak to matter?
10. Is the 7.84 studs of lost speed per wrap enough to feel, given any Dash breaks it?
11. Is cancelling the throw on any hit during the 0.25 s windup (cooldown spent) fair, or should a cancelled windup refund part of the 8 s?
12. Should the evasion kits (Phase Glide, Bat Burst, Rattle Apart) pass through the bandage (current) or be hit by it?
13. Do you accept dropping the matrix's 12 studs/s pull (design 8.2) until it can be tried in Studio?
14. Should the pumpkin-throw cap (0.4) stay, or is the slow doing all the work (kit matrix section 7, item 4)?

Gating and policy
15. Do you accept that the store now refuses the Mummy (dev-only, disabled) and that `tests/LaunchStore.spec.luau` now uses Patchwork as its fixture coin monster?
16. Approve proceeding to stage 2? (If PASS, name the direction: A, B or C.)

## 3. Known weaknesses of the blockout (seen in the renders)

- The headcloth is a plain prism with a rounded crown; it looks like a bucket from the 3/4 view.
- The tail reads as a thick bent arm from the side; the shoulder streamer likewise is a stiff loop.
- The eye pair (ember plus covered-eye bump) reads as two balls.
- Wrap bands are thin flat ellipsoids that float off the body; production wraps are carved grooves.
- Triangle count about 20k (blockout only; base skin budget 6,000).
- Not checked in this stage: Studio, a rig, animation, the wall ray of the bandage and the presentation of the wrap. Headless specs cover the rules only; the feel of a 1.4 s slow, the 0.27 s flight and whether the throw cap matters need a Studio playtest.

## 4. Stage-2 production plan (follows the Vampire pipeline, `vampire-production.md`)

Prerequisite: the owner picks a direction and approves the ability numbers. Everything runs in a background Blender (`blender -b --factory-startup`), never the owner's interactive Blender.

1. **Final mesh** (`tools/blender/mummy/build_mummy.py`): authored topology to the 6,000 triangle budget, one body mesh plus eyes; rounded vinyl forms; a softened headcloth with draped lappets; a flat-ribbon tail with a spiral Curl; carry-clearance check at >= 1.75 (the blockout script's report is reused). Renders: front/side/back/3-4 plus the 64 px lineup against all five monsters and the carry check.
2. **UV and bake** (`bake_mummy.py`): two surfaces, painted linen gradient and baked large-form shading into the colour map; emissive eye.
3. **Rig** (`rig_mummy.py`): the contract R15-compatible skeleton (22 bones, the 7 sockets) plus `X_` cosmetic bones: `X_Tail_1..4`, `X_Streamer_1..3`, `X_Lid`; rest-pose-safe.
4. **Animations** (`build_animations.py`, poses): idle, run, carry, Tangle Wrap throw, hit reactions as per the contract, Monster Select, READY, Top Keepers, Mastery, reveal; clips exported as JSON for Studio KeyframeSequences.
5. **Export and Studio import**: FBX with the exact import settings; SkinValidator, neutrality checks, the play-mode look; the template saved under `assets/skins_draft` (draft, like the Vampire). Upload ONLY with explicit owner approval.
6. **Presentation**: a `Monsters/Mummy.luau` profile (clip set, wrap coils on the victim reading `twEnd`, windup arm reading `twAt`, bandage flight reading `twFired`/`twFrom`/`twDir`), a `TangleWrapFx`, the cue mapping in `MonsterAudioCues` (approved sounds only), a `tangleWrap` cooldown and "wrapped" HUD cue that is not colour-only.
7. **Runtime in the test place only** (its own `production-test`-style project with `SS_MummyTest = true`): a `/spk test-mummy` grant like `test-vampire`, the DEV skin, a live loop test like `VampireLoop.spec`, the mobile/gamepad aim decision, the wall-ray and slow feel in Studio, a stress pass at 16 players.
8. **Only then**: owner approval, flipping `status`, adding the default skin and `LaunchCatalog` wiring, pricing review (600 Coins, Level 5), and removing the gate. Each step is a logical commit.

Open items for stage 2: whether to restore a small pull toward the Mummy; the touch/gamepad aim-assist cone; whether the throw cap is needed; audio; the 80/20 versus 70/30 tone decision; carry-pose tuck for the streamer and tail.
