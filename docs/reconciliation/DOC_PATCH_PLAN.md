# Doc patch plan

The exact edits to existing docs that the reconciliation implies. **None is applied in this lane**: a local session is changing persistence and runtime code in parallel, and `SESSION_JOURNAL.md` and `00_HOME.md` are avoided until it finishes. Each patch names its target, the text to replace, the replacement, its trigger and its source in the [CONTRADICTION_REGISTER](CONTRADICTION_REGISTER.md). Back to [CANONICAL_STATE](CANONICAL_STATE.md).

## 0. How to apply

1. **Wait** for the local lane's runtime verification to merge into `integration/full-production`.
2. **Re-check every fact** a patch states against the merged code (the local lane may have changed `MatchService`, staging, `PlaceConfig`, settings or settlement). If a fact moved, update the patch text first.
3. Apply **Wave 1** in one commit per doc family (architecture, UX, modes, content). Run the repo checks (`stylua --check src tests`, `selene src tests`, the specs, the type check) even though only docs change, to confirm nothing else drifted.
4. Apply **Wave 2** patches only after the developer records the decision in [DECISION_LOG](../decisions/DECISION_LOG.md).
5. Apply **Wave 3** after this lane is merged. Apply **Wave 4** with the implementation change it tracks, never before.
6. Old text that carries history is marked superseded with a date and a link, not deleted.

## 1. Wave 1: facts (after the local verification merges)

### P-01 · `PROJECT_STATE.md` (C-01, C-02, C-25)

| Where | Replace | With |
|---|---|---|
| Header | `Last updated: 2026-10-12` | the application date |
| Project · Git branches | `` `main` is production. The throwaway monster greybox lives on `greybox/monster-abilities`. `` | `` `main` is production. Integration happens on `integration/full-production`; lanes branch from it. The throwaway monster greybox lives on `greybox/monster-abilities`. `` |
| Project · Git remote | `none configured yet` | `` GitHub `rolaadepoju/SPOOKSIDE` `` |
| Project · Phase | `preproduction and game design. The physics spike and the monster greybox are done. Production gameplay implementation has not started.` | `production. Server-side gameplay, the match lifecycle, settlement, persistence, platform services, the economy and the Crooked Suburb map (art pass 2) are in src/. No production UI, Hub or Beginner environment, tutorial hooks, objective pumpkin asset or audio exists yet. Status of record: docs/reconciliation/CANONICAL_STATE.md.` (state the persistence verification result the local lane reports) |
| Early Access launch target heading | `(locked)` | `(superseded 2026-10-14, see CANONICAL_STATE §18)`, and add one paragraph under it: `The October 18–21, 2026 public target is not achievable at the project's quality bar. Early Access is now gated by two milestones, a private closed test (CT-1) and public Early Access (EA-1), with no date set until CT-1 exits. The first production map is The Crooked Suburb, not Trick-or-Treat Street.` Keep the old bullets beneath it for history |
| Not built yet | the whole list | `Superseded 2026-10-14: see CANONICAL_STATE §0 for what exists.` |
| Figma | `The file is currently blank.` | `The file is still blank (one empty page, verified 2026-10-14).` |
| Decision 3 · Objective carrier · `heavy hits force a drop` | add after the bullet | `In production Keep the Pumpkin only an uncarried Werewolf Pounce lands a heavy hit on a carrier (CANONICAL_STATE §5).` |

### P-02 · `docs/ROADMAP.md` (C-03)

Replace the Production list's last five lines with:

```
- [x] **Production runtime integration**: gameplay, match lifecycle, settlement, platform services, economy (`src/`)
- [x] **Persistence and settlement relay** (real-DataStore verification: local lane, state its result)
- [x] **Crooked Suburb art pass 2** (DEV assembly; production loader pending)
- [~] **Next playable slice: First Haunt to Spookside** (`docs/reconciliation/NEXT_PLAYABLE_SLICE.md`)
- [ ] **Closed test (CT-1)**
- [ ] **Public Early Access (EA-1)**
```

### P-04 · `docs/architecture/NEXT_IMPLEMENTATION_PLAN.md` (C-35)

Add under the title: `Superseded for ordering on 2026-10-14 by docs/reconciliation/IMPLEMENTATION_HANDOFF.md; kept for history.` In §2 change `Remaining: presentation controllers on clients, multi-player runs.` to `Remaining: multi-player runs (presentation controllers done 2026-10-13).`

### P-05 · `docs/PRODUCT_BLUEPRINT.md` §6, §11, §16 (C-04, C-07)

| Where | Replace | With |
|---|---|---|
| §6 | `- Unlock sources (FUTURE): Coins, Monster Mastery, challenges, events, gameplay progression. A likely pattern is a Mastery requirement plus a Coin unlock.` | `- Unlocks (LOCKED 2026-10-13): an alternative attack is unlocked only by reaching its Monster Mastery level on that monster and paying its Coin price. No Robux, Premium, group, promo, Battle Pass, challenge, event or Ranked path; no attack is Premium-, Robux- or event-exclusive. Starters are free.` |
| §11 | `every gameplay-affecting unlock (attacks) must also require a non-purchasable gate (Mastery or progression)` | `every gameplay-affecting unlock (attacks) must also require a non-purchasable gate: the Monster Mastery level` |
| §16 | append | `Reconciled 2026-10-14: two milestones (closed test CT-1, public EA-1) with scope in docs/reconciliation/CANONICAL_STATE.md §18; no date until CT-1 exits.` |

### P-06 · `docs/architecture/MONSTER_AND_ATTACK_EXPANSION.md` §3, §6 (C-05)

| Where | Replace | With |
|---|---|---|
| §3 `unlock` row | `` `{ kind = "starter" }` or `{ kind = "earned", mastery = n, coins = n }` or `{ kind = "event", source = "..." }` `` | `` `{ kind = "starter" }` or `{ kind = "earned", mastery = n, coins = n }`. The `event` kind is retired: no event, challenge or purchase may grant an attack (the type still allows it in code; remove when the catalog is next touched). `` |
| §6 first bullet | `- Unlock sources: Coins, Monster Mastery, challenges, events, gameplay progression.` | `- Unlock source: Monster Mastery level plus a Coin price, nothing else (DECISION_LOG "Attack unlocks are Mastery plus Coins").` |

### P-07 · `docs/architecture/PLATFORM_AND_META_SERVICES.md` §8 (C-06)

Replace `a reward check that refuses unknown fields and attacks (only Mastery may grant an attack, and only that monster's)` with `a reward check that refuses unknown fields and attacks (attacks are granted only by Meta/AttackUnlocks once both the Mastery level and the Coin price are met; the Mastery milestone path must not grant attacks)`.

### P-08 · `docs/architecture/ECONOMY.md` §6 (C-08)

Replace `(a one-monster main reaches 10 in about two months at a regular pace)` with `(at the simulated regular pace, a player who plays only that monster reaches 10 around day 27, a regular who plays a favourite half the time around day 54, an engaged player around day 24, and a grinder rotating all four reaches it on every monster around day 19; DERIVED, NEEDS TELEMETRY; MASTERY_REWARD_PLAN §2)`.

### P-09 · UX index and rewards header (C-09, C-10)

| Target | Change |
|---|---|
| `docs/ux/UX_SPEC_INDEX.md` D-02 | Append `Resolved 2026-10-13 by runtime: playtime is credited from active official match time at settlement (Meta/PlaytimeRewards.creditMatch); presence accrual removed.` |
| same, D-14 | Append `Resolved by runtime: Meta/MonsterMastery uses Economy/MasteryConfig (…/7,500/10,500/14,500/20,000).` |
| `docs/ux/REWARDS_UX.md` header | Delete `(on this base the older values live in src/shared/Meta/*, see UX_SPEC_INDEX D-02)` |

### P-10 · `docs/architecture/MODES_AND_MATCH_FLOW.md` §3 (C-13)

After `- Heavy hits cause a drop (after a short pickup-protection window); light hits never do.` add: `In production the only heavy hit a carrier can receive is an uncarried Werewolf Pounce (Dash is light, HeavyDash has no production binding, a thrown pumpkin cannot hit a carrier while only one pumpkin exists). The Lit Fuse burst is the universal possession rotator. Content, challenges and tutorials must not assume every monster can force a drop.`

### P-15 · Tutorial attack stage (C-11)

| Target | Change |
|---|---|
| `docs/ux/FTUE_AND_BEGINNER.md` §4.1 row 7 | Stage event `AttackHit` → `AttackDemonstrated`; success `per monster, CANONICAL_STATE §4` |
| same, §4.7 | Replace the "Success (proposed for F-01)" column with the four conditions and the second-use fallback from [BEGINNER_PRODUCTION_BRIEF](BEGINNER_PRODUCTION_BRIEF.md) §5; prompt for Ghost `[Attack] Glide through the broom` |
| `docs/architecture/PLATFORM_AND_META_SERVICES.md` §16 Tutorial row | Event list `AttackHit` → `AttackDemonstrated` |
| `docs/ux/IMPLEMENTATION_HANDOFF.md` F-01 | Acceptance: `Each starter attack completes the stage through AttackDemonstrated; the Ghost never needs a hit; a second completed use always completes it.` |

### P-16 · Beginner runtime status (C-12, C-20)

| Target | Change |
|---|---|
| `docs/architecture/HUB_AND_BEGINNER.md` §3, Tutorial row | Append `Status 2026-10-14: no gameplay hook calls TutorialFlow.record yet, so no stage advances and the Ranked tutorial requirement cannot be met.` |
| same, §3, add a row | `Consecutive matches | Today a Beginner server runs one match and stays Closed; consecutive matches are required (NEXT_PLAYABLE_SLICE §5) | MatchService` |
| `docs/architecture/RANKED_SYSTEM.md` §1 | Append `Until tutorial hooks exist, ranked.requireTutorial blocks every player (UX risk R-01).` |

### P-17 · Fumble wording and the Hoard tag (C-14, C-40)

| Target | Change |
|---|---|
| `docs/modes/TEAM_MODE_SHARED_RULES.md` §5 "Rule." | Add two bullets: `Any possession change (throw or pass, catch, fumble, heavy drop, capture, deposit, return, out of bounds, carrier disconnect) clears the carrier's Jostles; a new carrier always starts at zero.` and `"Two hits" means two distinct hit events: one Hex Gust cone or one shove counts once on a carrier; the same attacker may land both.` |
| `docs/modes/TEAM_MODE_TEST_PLAN.md` | Add `SH-11`: carrier passes at 10.0 after one Jostle, catches the return pass at 11.0, light hit at 11.5 → no fumble (cleared). Add `SH-12`: one Hex Gust cone on a carrier → exactly one Jostle |
| `docs/modes/TEAM_MODES.md` | `Two light bumps fumble a carrier.` → `Two light bumps fumble a carrier (BASELINE CANDIDATE, NEEDS TELEMETRY).`; `The bottom 3 of every pile are sealed.` → `The bottom 3 of every pile are sealed (BASELINE CANDIDATE, NEEDS TELEMETRY).` |

### P-19 · Ranked timers (C-17, C-18)

| Target | Change |
|---|---|
| `docs/ux/UX_SPEC_INDEX.md` D-08 | Append `Resolved 2026-10-14: two timers. ranked.loadTimeoutSeconds (45 s) is the admission/load timeout and decides; MatchLifecycle.RankedLoadTimeout (30 s default) is a backstop overridden to 49 s on platform Ranked matches. Post-match choice window 45 s is separate (CANONICAL_STATE §10).` |
| `docs/architecture/MATCH_STAGING.md` §4 | Add the timer table from [CANONICAL_STATE](CANONICAL_STATE.md) §10 |
| `docs/architecture/PLATFORM_AND_META_SERVICES.md` §12 | After `load timeout 45 s`, add `(ranked.countdownSeconds 5 is carried but not read; the countdown is the lifecycle's 3 s)` |

### P-20 · Casual next action (C-19, C-47)

| Target | Change |
|---|---|
| `docs/architecture/MODES_AND_MATCH_FLOW.md` §2 `Closed` row | `Casual: back to Current Game or Hub.` → `Casual: return to the Hub; Play again is a Hub auto-join (NEXT_PLAYABLE_SLICE §6.1, not built yet).` |
| `docs/architecture/MATCH_STAGING.md` §1 `postMatch` row | `options (playAgain, returnHub, nextBeginner)` → `options: Ranked playAgain + returnHub; Casual and Custom returnHub; Beginner nextBeginner` |
| `docs/ux/POST_MATCH_UX.md` §5.1 Play again status | `Until it exists, Play again = return to the Hub and auto-press PLAY on arrival` → `Slice implementation: return to the Hub with an auto-join flag; the Hub runs casual.join before the HUD shows. Direct Match-to-Match requeue later.` |
| `docs/ux/UX_SPEC_INDEX.md` D-09 | Append the same resolution |
| `docs/ux/IMPLEMENTATION_HANDOFF.md` §1 item 2 | Append `Superseded 2026-10-14: the slice includes a minimum Hub (docs/reconciliation/HUB_MINIMUM_SLICE.md).` |

### P-23 · `docs/ux/UX_ANALYTICS_PLAN.md` §2 (C-24)

Add a column "Emitted today?" to the existing-events table: `no` for `tutorial_started`, `tutorial_step`, `tutorial_complete`, `session_exit`, `reconnect_attempt`, `reconnect_result`, `client_performance`; `yes` for the rest. Add under the table: `As of 2026-10-14 the server sink never forwards events anywhere (AnalyticsService.drain has no caller); see docs/reconciliation/CLOSED_TEST_TELEMETRY.md.`

### P-24 · Objective pumpkin (C-29)

| Target | Change |
|---|---|
| `docs/content/ASSET_PRODUCTION_BACKLOG.md` §6.1 | Add the first P0 row: `Default objective pumpkin | 3D hero | 1 | MEDIUM–HIGH | Lit Fuse heat states, fuse anchor, carry clearance | every match | Replaces the code-built ball in PumpkinSpawner; pumpkin skins build on it` |
| `docs/art/environment/crooked-suburb-kit.md` "Known gaps" | Add `The objective pumpkin is still a code-built SmoothPlastic ball (PumpkinSpawner); its Blender hero asset is a slice blocker.` and `No audio direction exists yet.` |

### P-26 · `docs/ux/FIGMA_UX_MAP.md` (C-38, C-39)

Daily row states `claimable, claimed, streak` → `claimable, claimed, round (never "streak")`; data `streak, day, claimed` → `claim count (DailyRewards.Streak), day, claimed`. Quests screen label → `Challenges (code key quests)`.

### P-31 · `docs/architecture/PLAYER_DATA_AND_PROGRESSION.md` §2 (C-23)

Settings row → `` `Settings` | An untyped table sanitized by Input/ControlSettings (camera, accessibility, Master/Music/SFX volumes, UI scale, button size). Saved today only by the match-server UpdateSettings remote, which replaces the whole table; Hub and Beginner save paths and the UI/Ambience/Reduced Motion keys are pending (F-04, F-16) ``.

## 2. Wave 2: after a developer decision

| Patch | Decision | Targets and change |
|---|---|---|
| P-01b | D-02 testing-policy amendment | `PROJECT_STATE.md` "Testing policy": add `Amended <date>: a private closed test (CT-1) of the next playable slice is the first human playtest, on the private dev experience with invited testers only.` |
| P-11 | D-07 forced-drop challenges | `docs/architecture/ECONOMY.md` §10 and `docs/ux/REWARDS_UX.md` §4.1: `In Keep the Pumpkin forced-drop challenges are Werewolf-tagged (easy slot, quarter weight); universal slots use steal, recovery and possession goals; team modes may use carrier-stop goals.` |
| P-12 | D-03 "earned is owned" | `REWARDS_UX.md` §3 "Unclaimed milestones at reset", `CH-04`, §5 season end: `Reached or completed rewards are granted at rollover under their normal keys and shown as "Collected for you".`; `PLATFORM_AND_META_SERVICES.md` §8: add the rule; `UX_SPEC_INDEX.md` D-11: resolved |
| P-13 | D-10 Coins for Robux | `PRODUCT_BLUEPRINT.md` §11 and `ECONOMY.md` §3, §18: `Decided <date>: no Coin purchases with Robux through Season 1. Roblox Premium's modest monthly Coins are a membership perk, not a Coin product.` |
| P-14 | Slice copy (with Figma P0) | `FTUE_AND_BEGINNER.md` §6.4 beat 2 and `COPY_DECK.md` `beg.intro.coins`: `Save Coins for attacks and style, coming soon.` while no sink exists; restore the original when the first sink ships |
| P-18 | D-09 overtime name | `CAPTURE_DESIGN.md` §2 rule 6, §11.1 table, §11.3 heading, §11.4 plates and naming note; `TEAM_MODE_HUD_REQUIREMENTS.md` state plates; `TEAM_MODES.md`; `TEAM_MODE_DECISION_LOG.md` D-08 title; `TEAM_MODE_TEST_PLAN.md` CA-10, CA-25, CA-29, CA-34, CA-38: player-facing "Sudden Death" → "Last Light"; "Last Stand" label → the approved alternative (candidate "Final Run"). Internal ids (`overtime`, `lastStand`) unchanged |
| P-21 | Beginner rules (C-48) | `MODES_AND_MATCH_FLOW.md` §9: `Beginner matches use the same Keep the Pumpkin rules and numbers as Casual; protection comes from Level 1–4 lobbies, the Yard and first-time tips. No bots.` |
| P-22 | Audio list (LOCKED list, needs approval) | `CROSS_PLATFORM_REQUIREMENTS.md` §7: audio row `Master, Music, SFX, UI, Ambience (Voice when voice-over or voice packs exist)`; add a `Reduced Motion (UI)` row; `HUB_UX.md` §11 Audio and Accessibility rows to match; `UX_SPEC_INDEX.md` D-15 resolved when F-04 lands |
| P-25 | D-12 Battle Pass at EA | `FTUE_AND_BEGINNER.md` §6.1 last row and `GRAD-04`, `HUB_UX.md` §4.1: note that Pass, Shop and Customs are hidden while flagged off; `ECONOMY.md` §8: `No pass at EA launch: EA runs as a Preseason; Season 1 starts when every tier's content, screens and QA are production-ready.`; `PRODUCT_BLUEPRINT.md` §16 |
| P-27 | Cross-lane conflicts (D-15) | `EARLY_ACCESS_UX_QUESTIONS.md` Q-03, Q-04, Q-05, Q-11, Q-16, Q-17: append `Superseded by the content lane's recommendation C-xx (pending approval)`; `MIDNIGHT_PAPER_AND_INK.md` §10 and `FIGMA_FILE_PLAN.md` page 02: rarity frames LATER, likely cut |
| P-28 | Every approved decision | `docs/decisions/DECISION_LOG.md`: one row each, pointing at its canonical page |

## 3. Wave 3: after this lane merges

| Patch | Target | Change |
|---|---|---|
| P-03 | `docs/00_HOME.md` | "Next action" → `The next playable slice (docs/reconciliation/NEXT_PLAYABLE_SLICE.md), starting with Phase 0 of docs/reconciliation/IMPLEMENTATION_HANDOFF.md.`; remove "production map" from Deferred; add a "Reconciliation" link line to `docs/reconciliation/CANONICAL_STATE.md` under Architecture; branch name `integration/full-production` |
| P-29 | `docs/journal/SESSION_JOURNAL.md` | One entry for this reconciliation lane: branch, base, files, findings (C-12, C-20, C-29, C-24, C-59 as the headline gaps), nothing runtime changed |

## 4. Wave 4: with the implementation it tracks

| Patch | Lands with | Change |
|---|---|---|
| P-16b | Tutorial hooks | Remove the 2026-10-14 status note from `HUB_AND_BEGINNER.md` §3 and `RANKED_SYSTEM.md` §1 |
| P-20b | Casual Play again | Mark built in `POST_MATCH_UX.md` §5.1 and `MATCH_STAGING.md` §1 |
| P-23b | Telemetry destination | Replace the sink note in `UX_ANALYTICS_PLAN.md` with the destination actually used |
| P-31b | Settings intent and keys | Update `PLAYER_DATA_AND_PROGRESSION.md` §2 and `CROSS_PLATFORM_REQUIREMENTS.md` §3 code notes |
| P-32 | JIP cues and spawn protection | `PRESENTATION_ARCHITECTURE.md` §6b and `MODES_AND_MATCH_FLOW.md` §7: state the protection value actually shipped |
| P-33 | Crooked Suburb `live` | `MODES_AND_MATCH_FLOW.md` §8 and `crooked-suburb-kit.md`: the production loader and the status change |

## 5. Not patched (owned elsewhere)

`docs/testing/PERSISTENCE_STUDIO_VERIFICATION.md`, `docs/testing/PLATFORM_STUDIO_VERIFICATION.md` and `docs/architecture/PERSISTENCE.md` record the local lane's runs and are updated by that lane. The generated `docs/balance/BALANCE_REPORT.md` and the generated tables in `docs/content/` and `docs/modes/TEAM_MODE_MODEL_REPORT.md` are never hand-edited; they regenerate from their tools.
