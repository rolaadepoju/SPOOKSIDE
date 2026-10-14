# Content implementation handoff

The order in which the content plan becomes production work, by dependency. Back to [[EARLY_ACCESS_CONTENT_SLICE]]. This lane implements none of it: each phase names the systems it will eventually touch so the owning lane can plan.

Tags: LOCKED / BASELINE CANDIDATE / PLACEHOLDER / NEEDS TELEMETRY / PRODUCT DECISION REQUIRED.

**Module locations.** `Catalog/*`, `Meta/CosmeticInventory`, `Meta/MonsterMastery`, `Meta/Milestones`, `Meta/AttackUnlocks`, `Seasons/BattlePass`, `Seasons/SeasonCatalog`, `Seasons/RankedSeasonRollover`, `Entitlements/*`, `LiveOps/EventCatalog`, `UX/ResultsViews` and `Profile/ProfileSchema` are in `src/shared` on `integration/full-production`. `Economy/*` (`CosmeticPricing`, `MasteryConfig`, `PassConfig`…), `Meta/CoinSpend` and `Seasons/PassBuilder` arrive with the economy integration (branch `cloud/economy-and-balance`). Client presentation lives in `src/client/Presentation`; skin templates in `assets/skins`.

**Rules for every phase:** Figma first for any screen (LOCKED); Blender-authored final 3D (LOCKED); explicit developer approval before any upload, publish or Robux decision (CLAUDE.md); new ids are never renamed or reused; everything ships behind a feature flag; formatting, lint, specs and type check pass before a push.

## Phase A: cosmetic metadata and content catalog

| | |
|---|---|
| **Prerequisites** | Developer decisions on: Eyelight category (and a validated technical route), Finishes in `SkinCatalog`, banner frames, rarity (none), source stamps ([[CONTENT_DECISION_LOG]]); the Figma design system started (the file is blank today) |
| **Assets** | None yet; id and name lists for the P0 items |
| **Code eventually touched** | `Catalog/CosmeticCatalog` (category list, metadata fields of [[COSMETIC_SYSTEM_PLAN]] §11, validation), `Catalog/SkinCatalog` (`variantOf`, `class`), `Profile/ProfileSchema` + migrations (a per-monster eyelight slot in `Loadout.Cosmetics`, if approved), `Meta/CosmeticInventory` (slots, compatibility), headless specs |
| **Figma** | Item card component: name, source stamp, craft class, availability label, owned/equipped/price states |
| **QA** | Catalog validation specs (unique ids, sources present, no power fields, attacks never from cosmetic sources); profile migration specs |
| **Acceptance** | P0 items exist as `planned` entries with full metadata; validation refuses a malformed entry; an old profile migrates and reconciles |

## Phase B: Locker preview standards

| | |
|---|---|
| **Prerequisites** | Phase A; Locker screen approved in Figma |
| **Assets** | Locker lighting presets (moonlit lane, dark edge, candle pool); podium stand-in; pumpkin preview stage |
| **Code eventually touched** | Client presentation (`src/client/Presentation`: skin template cloning, preview double), Locker view model, `locker.equip` handler (already in the platform gateway), equip validation in `Meta/CosmeticInventory` |
| **Figma** | Locker: categories, preview, compare with default, gameplay-distance toggle, card states incl. "Arrives in update" (Desktop, Mobile, Console/TV frames) |
| **QA** | Preview on PC, touch and gamepad; turntable without a mouse; pumpkin carried / loose / Lit Fuse preview; 2-client check that equips replicate and fall back safely |
| **Acceptance** | Every P0 category previews correctly on all four monsters; a player can only equip what the server says they own; a retired or unknown item falls back to the default |

## Phase C: first Coin shop content (EA day-1 floor, then weekly drops)

| | |
|---|---|
| **Prerequisites** | Phases A–B; `Meta/CoinSpend` (economy integration); pumpkin-skin display model decided (viewer's own, [[PUMPKIN_AND_SOCIAL_COSMETICS]] §1.1); Eyelight validation in Studio |
| **Assets** | Shop titles, stamps, banners (Figma); Tallow and Patchwork pumpkin skins and the pumpkin kit atlas (Blender); then shop Finishes, eyelights (once validated), Plush Prowler, Candle Ring |
| **Code eventually touched** | Shop view model and purchase intent (one `CoinSpend` transaction, `shop:<id>` key), price data per item within `Economy/CosmeticPricing` bands, 24-hour undo (new), featured shelf config, client pumpkin skin swap on the objective (viewer-local) |
| **Figma** | Shop: featured shelf, categories, item detail with preview, purchase confirm, owned state, undo |
| **QA** | Purchase idempotency (replays refused), balance never negative, undo once per item, pumpkin readability (carried, loose, Lit Fuse; decor pumpkins still distinct), eyelight palette against telegraphs on all monsters day and night |
| **Acceptance** | A day-1 player can preview and buy a Low item; nothing can be bought twice; the objective reads identically for every viewer whatever skin they own |

## Phase D: Mastery rewards

| | |
|---|---|
| **Prerequisites** | Phase A; the developer approves the Mastery structure ([[MASTERY_REWARD_PLAN]] §3); economy lane updates `MasteryConfig.REWARD_PLAN` to match |
| **Assets** | M2–M4/M6 2D (P0); M5 emotes, M7 Finishes, M8 poses, M9 eyelights, M10 Inkwork skins, titles, stamps (P1, on the schedule in [[MASTERY_REWARD_PLAN]] §2) |
| **Code eventually touched** | `Meta/MonsterMastery` milestone claims (`mastery:<monster>:<level>`), Mastery content data per monster, "Arrives in update" state for levels whose content is not live, Mastery screen view model |
| **Figma** | Mastery track per monster: ten levels, reward, scope, claim state, attack row with Coin price |
| **QA** | Claims idempotent; a level reached before its content ships becomes claimable when it does; attack eligibility still requires Coins |
| **Acceptance** | All four monsters have a complete M2–M10 set as early as capacity allows (about week 4.3 at 2 producer-equivalents, week 2.5 at 3); nothing a player has reached stays "Arrives in update" for more than about two weeks; no Mastery level pays Coins |

## Phase E: Battle Pass Season 1 (*Midnight Mail*)

| | |
|---|---|
| **Prerequisites** | Phases A–C; developer decisions: pass at EA (recommend no), tier skips (blocked), Premium Robux price (market review), back-issue policy; capacity check ([[ASSET_PRODUCTION_BACKLOG]] §4) |
| **Assets** | Four headline skins, Finishes, three pumpkin skins, emotes, pose, Moth Mail podium, Sealing Wax eyelight (if eyelights ship), banners, titles, the S1 Stamp Sheet ([[BATTLE_PASS_CONTENT_PLAN]] §5); Hub and map seasonal dressing (Hub and map owners) |
| **Code eventually touched** | `Seasons/SeasonCatalog` (S1 dates), `Seasons/PassBuilder` content function for S1, `Seasons/BattlePass` validation, Premium purchase via `ProcessReceipt`, catch-up Route (if approved: a challenge class sized by the economy lane) |
| **Figma** | Battle Pass screen: both tracks, tier detail, claim, Premium upsell copy with no power language, season exclusive labelling |
| **QA** | `BattlePass.validate` passes; Premium never changes Pass XP; late Premium purchase grants reached tiers; every tier's item previews; readability of all four skins in a 16-character lineup |
| **Acceptance** | S1 starts only when every tier's content is live; a regular player can finish around day 47 in the simulation's terms |

## Phase F: Ranked season rewards

| | |
|---|---|
| **Prerequisites** | Ranked live; developer decisions: grant timing (claimable on reaching a tier, recommended), Spookside Legend rule, no Coins |
| **Assets** | Seal stamp sheet, Season banner frame, Season Seal Pumpkin, Wax Press podium; once: animated Nightmare and Legend frames, Carved Plinth, Nightmare Bloom, Legend's Moon |
| **Code eventually touched** | Per-tier promo campaigns in `Entitlements/PromoRewards` (`season:S1:<tier>`, `seasonId` + `minPeakRankOrder`: existing conditions), `Seasons/RankedSeasonRollover` history, Ranked results presentation (promotion shows the newly earned item), Hub Moon Wall (Hub lane, later) |
| **Figma** | Ranked rewards panel per season; promotion reward beat |
| **QA** | Grants by peak only, idempotent, never from Custom; no Ranked item visible to other players during live play |
| **Acceptance** | Every tier's items are granted once per season and stay equippable after rollover |

## Phase G: Premium, group and founder rewards

| | |
|---|---|
| **Prerequisites** | RolaWorks group id configured (`group.rolaworksGroupId`); founder window dates announced; developer approval of the three recommendations |
| **Assets** | Rooftop Moon banner, Porchlight Pumpkin, First Night stamp and title |
| **Code eventually touched** | `Entitlements/PremiumRewards` (welcome cosmetic), `Entitlements/GroupRewards` (cosmetic instead of or with Coins: economy lane's config), `Entitlements/PromoRewards` (First Night campaign with `opensAt`/`closesAt` and `minLevel = 2`: existing conditions, no new code) |
| **Figma** | Premium and Group reward screens; founder info card (no countdown) |
| **QA** | Membership checked fresh on the server; Custom matches never count for the founder condition; claims idempotent |
| **Acceptance** | Each reward is granted once, never sold, and copy never mentions power or Ranked |

## Phase H: analytics and EA tuning

| | |
|---|---|
| **Prerequisites** | Phases A–C live; economy analytics events integrated |
| **Assets** | None |
| **Code eventually touched** | `Analytics/AnalyticsEvents` (proposed events in [[CONTENT_ANALYTICS_PLAN]] §2), economy analytics sink |
| **Figma** | None |
| **QA** | Events fire once per server-accepted action; no PII; no per-player price or offer targeting |
| **Acceptance** | The weekly review in [[CONTENT_ANALYTICS_PLAN]] §5 can be run from week 1; `tools/content-economy/inputs/scenarios.json` is updated with measured want rates after week 4 |

## Not in any phase yet

Attack VFX variants, trails, gifting, wishlist, banner card art, Mastery Stars, paired emotes, carrier-display pumpkin skins: POST-EA ideas with decisions pending ([[CONTENT_DECISION_LOG]] §3).
