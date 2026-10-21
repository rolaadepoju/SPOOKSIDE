# Mastery reward proof (2026-10-21)

Every launch monster (Werewolf, Witch, Ghost, Skeleton, Vampire, Mummy, Patchwork, Scarecrow,
Gargoyle, Slime) has the same eleven rewards on ten candles. Ids are `<monster>_<suffix>`. Candidate
`lc-2026-10-21.1` (`1dac7c10`); the proof spec `tests/MasteryProof.spec.luau` walks all 110 rows.

Evidence levels: **SPEC** = headless, on the real production modules; **STUDIO** = seen in a Studio
session; **LIVE** = seen in a published place; **NOT VERIFIED** = no runtime evidence yet.

| Candle | Reward (suffix) | Binding (real asset / recipe) | Grant path | Equip path | Runtime surface | Evidence |
|---|---|---|---|---|---|---|
| 1 | Stamp (`stamp`) | `IdentityStyles` badge recipe `mastery_stamp_<m>` (candle mark, initials) | `LaunchStore.claimMastery` → `RewardLedger` key `store:mastery:<m>:1` → `Inventory.Cosmetics` | not worn (profile/shrine display) | Mastery shrine, Locker | SPEC grant + idempotency; STUDIO shrine (earlier) |
| 2 | Emote (`emote_mastery`) | RolaWorks Animation id in `Catalog/MasteryArt` (40-clip set) | same, candle 2 | `emote1`..`emote6` (`LaunchStore.equip`, slot limit from Emote Wheel+) | emote wheel | SPEC; LIVE clip load (all 40 lengths > 0, lc-2026-10-20.5); playback in a round NOT VERIFIED |
| 3 | Title (`title_mastery`) | the title text (a title is its words) | candle 3 | profile `title` | profile card, overhead plate, results | SPEC; STUDIO identity rendering (earlier) |
| 4 | Inkwork (`inkwork_mastery`) | `IdentityStyles` inkwork `mastery_inkwork_<m>` (own motif, hatch, candle seal) | candle 4 | `inkwork` on that monster | portrait frame (Locker, Profile card) | SPEC (MasteryRungs + proof); NOT VERIFIED on screen |
| 5 | Result pose (`pose_mastery`) | MasteryArt Animation id | candle 5 | `resultPose` | Top 3 stage | SPEC; LIVE clip load; playback NOT VERIFIED |
| 6 | Social idle (`idle_mastery`) | MasteryArt Animation id | candle 6 | `socialIdle` | Hub plaza body | SPEC; LIVE clip load; playback NOT VERIFIED |
| 7 | Badge (`badge_mastery`) | `IdentityStyles` badge `mastery_seal_<m>` | candle 7 | profile `badge` | profile card, plate | SPEC; STUDIO identity rendering (earlier) |
| 8 | Ability VFX (`vfx_mastery`) | the attack's mastered variant data (gold accents; telegraph unchanged) | candle 8 | `abilityVfx` | the ability's own effect in a round | SPEC (publishes only for an owned, equipped, own-monster item); NOT VERIFIED in a round; telegraph clarity NOT VERIFIED on screen |
| 9 | READY animation (`ready_mastery`) | MasteryArt Animation id | candle 9 | `readyAnim` | Monster Select READY | SPEC; LIVE clip load; playback NOT VERIFIED |
| 10 | MASTERED pose (`pose_mastered`) | MasteryArt Animation id (10 clips, lc-2026-10-20.6) | candle 10 | `resultPose` | Top 3 stage | SPEC; LIVE clip load (lc-2026-10-20.6); playback NOT VERIFIED |
| 10 | MASTERED skin, Night-Gold (`skin_mastered`) | template `SS_<M>_Skin_Mastered_FBX` (`assets/skins`), 30 RolaWorks Images (`assets/skin_manifests/mastered_skins_ids_2026-10-20.json`, all preloaded Success) | candle 10 | `skin` on that monster only | monster body, Locker, Shop locked goal | SPEC; STUDIO preview (3d50e0bb); Shop locked-goal view SPEC only; lighting/readability per monster NOT VERIFIED |

## What the spec proves for all ten monsters

- Each of the 110 rows exists, is FINAL and finished (`CosmeticReadiness`), is earned only
  (`acquisition = { "MASTERY" }`), has no Coin or Robux price and is never crate-eligible.
- **Claims are automatic (2026-10-21).** No screen ever sent `store.claimMastery`, so lit candles never granted their rewards (found in the DEV Player: Witch at 3 candles without its title). The server now claims every lit, unclaimed candle of an owned monster in match settlement (`summary.masteryRewards`) and before it answers `store.catalog` (`LaunchStore.claimLitMastery`; `tests/MasteryAutoClaim.spec`). The intent stays for completeness.
- A Mastery-maxed profile claims each candle once: the claim grants exactly that rung's ids into the
  inventory; a second claim answers `ALREADY_CLAIMED` and grants nothing.
- Every wearable reward equips into its own slot on its own monster; another monster's MASTERED
  skin never fits.
- One candle short, candle 10 answers `MASTERY_NOT_EARNED` and the skin cannot be worn; the moment
  the XP reaches the threshold, candle 10 claims once and the skin equips.

Related specs: `Mastery.spec` (thresholds, once-per-round award, AFK/Custom exclusion, DEV
`test-mastery` gating), `MasteryClips.spec` (40 clips), `MasteryRungs.spec` (inkwork, VFX),
`ShopMasteredEmote.spec` (locked goal, server refusals).

## Still to see at runtime

A DEV profile walked through all ten candles in Studio or a published place (the DEV tools
`/spk test-mastery` and `test-mastery-near` exist and are DEV-universe, store and allow-list gated);
each animation playing at its moment; the candle-8 effects in a round with telegraph clarity checked;
the Night-Gold finish read under Hub and both maps' lighting for all ten (face, eyes, silhouette).
