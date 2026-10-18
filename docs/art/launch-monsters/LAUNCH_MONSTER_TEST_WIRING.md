# Launch monsters in the production-test place (DEV-ONLY wiring)

Patchwork is wired; Slime, Scarecrow, Gargoyle and Mummy are added the same way when their assets land. Everything is
invisible outside the **production-test** place and `default.project.json` mounts none of it.

## Gate

One shared gate for Patchwork, Slime, Scarecrow and Gargoyle: `DevTestGate.launchMonsterTest()` (flag `launchMonsterTest`,
ReplicatedStorage attribute `SS_LaunchMonsterTest`, set only by `production-test.project.json`). It is the Vampire's rule
(Studio + unpublished place or private-dev + the attribute; `FeatureFlags.resolve` forces it, no live config can open it).
One gate because the four share the mount, the clip pipeline and the owner approval; it is separate from `vampireTest`
and `mummyTest`. The Mummy keeps its own `mummyTest` gate (its Tangle Wrap is implemented and is wired normally later).

## Per-monster recipe (what Patchwork has)

1. `MonsterCatalog` entry: `devOnly`, `featureFlag = "launchMonsterTest"`, default skin, `presentation` (animationSet,
   skinBody, carrierGlow). Per-monster carry offsets stay empty. Price is the existing launch pricing
   (`LaunchCatalogPricing.COIN_MONSTERS`, 600 Coins, Level 5); nothing was changed there.
2. `SkinCatalog` `<m>_default` with template `SS_<M>_Default_FBX`, same flag.
3. `AttackCatalog` `<ability>_preview` row (behavior `AnimationPreview`, `COOLDOWN = 0`, same flag; see below).
4. `src/client/Presentation/Monsters/<M>.luau` with `CLIP_IDS` (idle, run, carry, carryRun, select, ready, topKeepers,
   mastery, and the preview clip under `slam`/its own key).
5. `production-test.project.json`: mount `assets/skins_draft/SS_<M>_Default.rbxmx` as `MonsterSkins.SS_<M>_Default_FBX`.
6. `assets/skins_draft/<m>_assets.json`: fill `animations` (`{ "clip": "SS_<M>_<Clip>", "key": "<key>", "id": <number>, "assetTypeId": 24 }`).
7. Add a case to `tests/LaunchMonsterGate.spec.luau` (the loops over `wired()` already cover the generic rules).

`ui-static-checks.mjs` fails if the profile references an id the manifest does not list, or the manifest has a clip id the
profile lacks. `/spk test-launch-monsters` (Studio, session-memory profile, open gate) grants every monster on the gate.

## Ability preview (DEV / ANIMATION PREVIEW)

Static Slam, Crow Scatter, Stone Drop and Sludge Slide are PROPOSED, NOT implemented (owner decision). The monster's
attack key is an `AnimationPreview` attack row: the behavior module does nothing, so there is no hitbox, force,
displacement, pumpkin drop, score or status, and no proposed number is in `src/`. The only server trace is the generic
`abAt` stamp every attack gets. The presentation profile plays the `_Preview` clip when `abAt` changes (client only,
no effect, no sound). The row and the clip are marked DEV in names and descriptions, and the clip carries the
`DEV_ANIMATION_PREVIEW` marker. Remove the row and profile hook when the real ability is approved.

## Presentation base

`MonsterAnimBase` plays an optional `carryRun` track (full-body run with the carry arms) while carrying and moving;
profiles without that clip behave exactly as before.

## Not verified

Studio playback of the Patchwork clips and skin, the Select/Ready/TopKeepers/Mastery hooks in their presenters (only
registered, as the Vampire's), and the carry pose against the pumpkin. Headless specs only.

## Mummy (implemented ability)

Tangle Wrap is real gameplay, so the Mummy is wired like the Vampire: `status = "live"`, `devOnly`, gate `mummyTest`
(attribute `SS_MummyTest`, now set by `production-test.project.json` only). "live" is required: `playable()` needs live AND an open
gate, and a "disabled" status would hide it even in production-test. `Presentation/Monsters/Mummy.luau` plays the TangleWrap clip
when `twAt` (the windup end stamp) changes, so the clip's Release marker lands on the catalog WINDUP; a cancelled windup stops it.
No gameplay number was changed.

## Studio validation run (production-test)

1. `rojo build production-test.project.json -o production-test.rbxlx`, open it in Studio, press Play (solo).
2. Chat `/spk test-level5`, then `/spk test-launch-monsters` (grants Patchwork, Slime, Scarecrow, Gargoyle and the Mummy to the session profile).
   Or buy each for 600 Coins: `/spk test-coins 3000`, then the Shop.
3. Pick the monster in the Locker or Monster Select (a deliberate pick; hover only previews). Patchwork, Slime, Scarecrow and
   Gargoyle: the attack key plays the DEV preview clip only. The Mummy: the attack key throws the real Tangle Wrap.
4. Carry the pumpkin and move to see Carry and CarryRun.
