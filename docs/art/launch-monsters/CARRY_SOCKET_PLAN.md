# Carry socket plan (PROPOSED, nothing changed yet)

Question: lower the universal carry socket about 1 stud so the squat new monsters can hold the pumpkin.
Measured 2026-10-17 in background Blender, all ten monsters at rest (the shipped five read-only, the new five from their
`SS_<M>_Default.blend`). Gap = nearest monster vertex to the pumpkin centre minus the pumpkin radius 1.25. Rule (rig
contract §7, validate_skin): gap >= 0.5. Positions are `HumanoidRootPart` space (x, up, forward = -z). The root is 3.19
above the ground.

## Finding 1: the art contract and the runtime disagree today

| | Visible pumpkin centre |
|---|---|
| Rig contract §7, `validate_skin.py`, every Blender carry check (`rv.CARRY`) | (0, 5.5, -1.5) |
| Runtime: `Config.CARRY_OFFSET` (0, 4.5, 0) on the `SpikeCarry` root attachment + `PumpkinVisual.CARRY_LIFT` 0.22 | **(0, 4.72, 0)**: 0.78 lower, centred over the head |

So in game the pumpkin already sits lower and further back than anything the art was validated against. At the runtime
point the Vampire's gap is **-0.03** (it touches the hair curl) and the Scarecrow's is -0.10. The Studio check of the Vampire
carry passed visually, but the numbers say contact. Whatever we decide, one source of truth is needed.

## Finding 2: a straight 1-stud drop breaks three monsters

| Monster (top) | contract (0,5.5,-1.5) | runtime (0,4.72,0) | -1 stud (0,4.5,-1.5) | **D (0,5.0,-2.0)** | E (0,4.75,-2.25) |
|---|---|---|---|---|---|
| Werewolf (5.43) | 2.40 | 1.29 | 1.50 | **2.14** | 2.06 |
| Witch (6.98) | 1.74 | 0.39 | 0.92 | **1.60** | 1.57 |
| Ghost (6.15) | 1.52 | 0.51 | 0.59 | **1.26** | 1.17 |
| Skeleton (6.01) | 1.54 | 0.69 | 0.58 | **1.21** | 1.10 |
| Vampire (6.84) | 0.83 | -0.03 | 0.01 | **0.71** | 0.74 |
| Mummy (6.39) | 1.19 | 0.29 | 0.22 | **0.87** | 0.77 |
| Patchwork (6.60) | 1.33 | 0.23 | 0.57 | **1.25** | 1.17 |
| Scarecrow (6.96) | 0.89 | -0.10 | 0.01 | **0.60** | 0.49 |
| Gargoyle (6.36) | 2.16 | 1.13 | 1.19 | **1.84** | 1.74 |
| Slime (6.91) | 1.86 | 0.75 | 1.00 | **1.65** | 1.60 |

Dropping 1 stud straight down fails the Vampire (0.01), the Scarecrow (0.01) and the Mummy (0.22). The tall curl, brim and
headcloth sit right under the socket. Going FORWARD buys the room: candidate **D (0, 5.0, -2.0)** is 0.5 lower and 0.5
further forward, passes all ten (minimum Scarecrow 0.60, Vampire 0.71), and brings the pumpkin about 0.7 studs closer to the
shoulders. It is the most a single universal socket can move without breaking a shipped silhouette.

## Recommendation

1. Adopt **D (0, 5.0, -2.0)** as the ONE visible carry centre for the rig contract, the validator and the runtime
   (runtime attachment `(0, 4.78, -2.0)` + the 0.22 visual lift; or zero the lift and use `(0, 5.0, -2.0)`).
2. Do not lower it further. The remaining reach gap of the short-armed monsters (Mummy, Patchwork, Gargoyle) is solved in
   their Carry clips: shoulder shrug + arms up, and the "arms in support" gesture already used by the Vampire. The Gargoyle's
   1.8-stud arm telescope shrinks to about 1.1.
3. Reject per-monster carry heights. They would break "skins can't move gameplay sockets", the beacon/nameplate/throw
   consistency and the read of who has the pumpkin.

## Impact if approved

Runtime (needs a gameplay change, Studio verification and a coordinated publish):
- `src/shared/Gameplay/Config.luau` `CARRY_OFFSET`, and `greybox/shared/SimConfig.luau` (the greybox harness).
- **Bug to fix with it:** `KeepThePumpkinRules.luau:109` (burst respawn) and `Objective.luau:114` (throw origin) add
  `CARRY_OFFSET` as a WORLD vector. With a non-zero forward component they must use `root.CFrame:PointToWorldSpace(...)`.
  Today this is harmless only because the offset has no forward part.
- Grab, steal and hit checks that measure from the pumpkin part: re-measure ranges, since the part moves 2 studs forward.
  `PumpkinPresenter` carry lift, the carrier beacon and the nameplate (`SS_Nameplate` (0, 7.5, 0) still clears the pumpkin
  top at 6.25) need a visual check.
- Headless specs touching the carry position; the balance smoke run.

Art and tools:
- `docs/art/rig-contract.md` §7 and the socket table (`SS_Carry`, `SS_Beacon`), `art/rig/rig_reference.json`,
  `tools/blender/validate_skin.py` `CARRY_POINT_ROOT`, `tools/blender/vampire/review_vampire.py` `CARRY` (shared by every
  monster's tools), the per-monster fit scripts, `marketing/build_launch_art.py`, `objective/render_hero_pumpkin_review.py`,
  `spikes/character/shared/SkinValidator.luau` (advisory).
- **Shipped Carry clips** (Werewolf, Witch, Ghost, Skeleton, Vampire, Vampire CarryRun) were posed for the old points. Their
  hands may now overlap or miss the pumpkin. Re-check each in Blender, re-pose where needed, rebuild the KeyframeSequences,
  and re-upload under RolaWorks (uploads need owner approval).
- The new five: re-fit the carry poses in their rigs (cheap; no mesh changes; all already pass at D).

Verification order: Blender gap table at D (done above), shipped clips re-check, then the runtime change behind the
same commit as the contract change, headless specs, then a Studio look from the gameplay camera (front-high and
3/4-back-high) for all monsters available in production-test.

## Decision needed

APPROVE D (0, 5.0, -2.0) / KEEP the contract point and only reconcile the runtime to it / OTHER.

## Owner decision and outcome (2026-10-17)

- **Decision:** keep the universal socket unchanged; add data-driven per-monster downward drops for squat monsters only.
- **Implemented:** `src/shared/Catalog/CarryOffsets.luau` (monster id -> drop) through `Actor.carryOffsetFor`, used by the
  carry attachment (`CharacterService`), the burst respawn point and the throw origin. Unlisted monsters keep
  `Config.CARRY_OFFSET` exactly (spec `tests/CarryOffsets.spec.luau`).
- **Tested** at the RUNTIME point (`carry_offsets/RESULTS.md`): d = 0.75 / 1.0 / 1.25 (plus 0.25 / 0.5). Every drop only
  pushes the pumpkin into the head: the runtime pumpkin sits straight over the head, so lowering it never adds reach.
  The Gargoyle already holds it at d = 0 (hands 0.07/0.06, head gap 1.21; 0.44 at 0.75, 0.18 at 1.0). **Chosen drop: 0
  for all five**, so the table is empty and the mechanism stays for later.
- **Real issue surfaced instead:** head gaps at the runtime point are under the 0.5 rule for the Witch 0.39, the Vampire
  -0.03, the Scarecrow -0.20 and the Slime 0.19. The art was validated at the contract point (0, 5.5, -1.5) that the
  runtime does not use. Fixing it means moving the runtime toward the contract point, which changes the original five's
  carry. That is an owner decision, not made here.

## Reconcile (2026-10-17, owner-approved direction)

- **Art contract:** (0, 5.5, -1.5) in HumanoidRootPart space (Y up, -Z forward), identity orientation; Blender (0, -1.5, 8.69) with
  the HRP 3.1924 above the ground. Source: the character spike (2026-10-07), copied into the rig contract §7 and `validate_skin.py`.
- **Old runtime:** the `SpikeCarry` attachment on the HRP at `Config.CARRY_OFFSET` (0, 4.5, 0), identity orientation, studs (no scale).
  A RigidConstraint locks the pumpkin's `Hold` attachment (its ball centre) to it, and `PumpkinPresenter` adds world +Y
  `PumpkinVisual.CARRY_LIFT` 0.22 (plus the bob). Visible centre (0, 4.72, 0).
- **Why they differ:** the greybox value (2026-10-07, `greybox/shared/SimConfig.luau`, sized for the default avatar head) was
  copied into the production `Gameplay/Config` on 2026-10-12 (24bb347). The spike's production value was never wired to runtime.
- **Canonical chosen:** the art contract. `Config.CARRY_OFFSET` = (0, 5.28, -1.5), so attachment + lift = (0, 5.5, -1.5).
  Throw and burst keep their old origin via `Config.RELEASE_OFFSET` (0, 4.5, 0). A held pumpkin has collision off and every
  grab/steal/gust check skips a held pumpkin, so gameplay is unchanged. Spec pins visible = contract.
- **Regression** (`carry_reconcile/RESULTS.md`, true-size Hero Pumpkin, each monster's real carry pose): the minimum mesh gap at
  the canonical point is 0.79 (Scarecrow). Vampire 0.00 -> 0.94 and Scarecrow 0.00 -> 0.79. Pumpkin 100% visible from both
  cameras, 0% of any face hidden. The only failing criteria are pose properties identical at both points (the raw arm
  stretch metric, and the shipped arms-up carry gestures not touching the pumpkin). They are not placement issues.
- **Per-monster drops:** NONE (table empty).
- **Not verified:** Studio (the gameplay camera, the carry clips playing against the new point, the beacon/nameplate).
