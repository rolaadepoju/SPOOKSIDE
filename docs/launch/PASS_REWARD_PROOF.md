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
