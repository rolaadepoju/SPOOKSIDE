# Midnight Mail reward proof (2026-10-21)

The launch pass is `PassCatalog.MIDNIGHT_MAIL` (`pass_mm1`, 30 tiers, free and premium tracks,
premium planned at 399 Robux, product 3720171610 in production). Candidate `lc-2026-10-21.1`;
proof spec `tests/PassProof.spec.luau` (on the shipping catalog, not a fixture), plus
`tests/BattlePass.spec.luau` for the engine rules.

| Requirement | Result | Evidence |
|---|---|---|
| 30 tiers; a premium reward on every tier; free rewards on 15 tiers plus the free track's Coins every 5th tier | PASS | SPEC (`PassCatalog.validate` empty) |
| Every configured reward exists, is FINAL, pass-only (no Coins, Robux, crate, monster) | PASS | SPEC, all 45 ids (30 premium, 15 free) |
| Premium is sellable only with a product and every premium row finished | PASS | SPEC (`premiumSellable`) |
| XP one point below a boundary vs. at it; a single grant crossing many tiers | PASS | SPEC |
| Every free reward claims without Premium; premium answers `premiumRequired` | PASS | SPEC |
| Premium bought after the tiers were earned: all 30 premium rewards claim once; duplicates `alreadyClaimed` | PASS | SPEC |
| A replayed purchase receipt adds nothing; ownership is recorded against the pass season | PASS | SPEC (`grantPremium`, receipt key) |
| Every wearable reward equips into its own slot | PASS | SPEC |
| Season rollover keeps history; a wrong season is refused | PASS | SPEC (`BattlePass.spec`) |
| No pass runs until the owner sets the window (`LiveConfig.battlePass.startsAt` = 0) | PASS (by design) | SPEC; production shows no running pass |
| Paying never adds power or Pass XP speed | PASS | SPEC (`passes may never grant attacks`); no Premium XP path exists |
| Pass art (7 skins, 9 clips, identity pieces) uploaded under RolaWorks and wired | DONE | `PassArt`, manifests in `assets/skin_manifests/` |
| Pass Book shows locked / available / claimed / owned with real art | NOT VERIFIED | needs a running pass: a DEV-only window in the private dev universe, never the production calendar |
| Live purchase prompt and receipt | NOT VERIFIED | no purchase is authorized |

## DEV QA window

The pass only runs when the owner sets a window in live config, and production has none. To QA the
Pass Book in the published DEV universe (including the Premium path, with no purchase), allow-listed
developers use `/spk` commands (Dev/DevCommands, Systems/DevInspectorSystem; one word, no arguments):

| Command | Effect |
|---|---|
| `/spk test-pass` | Opens an in-memory QA window for Midnight Mail on THIS server only (starts 1 hour ago, ends in 7 days). Nothing is written to live config or any DataStore; it is gone on restart. Premium prompts stay closed. |
| `/spk test-pass-off` | Removes the window; the pass follows live config again (none). |
| `/spk test-pass-xp` | Raises your own Pass XP to the next tier threshold (one tier per use). |
| `/spk test-pass-xp-max` | Raises your Pass XP to the final tier threshold (never lowers). |
| `/spk test-pass-premium` | Records Premium through `PassCatalog.grantPremium` (the receipt path) with the DEV receipt key `dev:<userId>:midnight_mail`: idempotent, no Robux. Earned premium tiers become claimable once each. |
| `/spk test-pass-reset` | Clears your pass XP, claims, Premium, `bp:pass_mm1:` ledger keys, History record and the DEV receipt, so the flow can be replayed (items already granted stay owned). |

Design: the window is `env.devPassWindow` on the platform server (Platform/DevPassWindow); `refreshPass`
honours it ahead of live config, so a config refresh never drops it, until `test-pass-off`. Only Pass
XP / Premium / claims change; account XP, Mastery, Ranked rating and Coins are untouched. The profile
tools use the Mastery guards (live DEV universe 10770745836 + `dev` scope + DevTestProfile.DEVELOPERS,
or Studio with memory profiles) and only run while the window is open.

Production can never open it: `window` refuses unless Studio or the platform environment is exactly
`private-dev`, and the `/spk` system itself is disabled outside those. Specs: tests/DevPass.spec.luau.
