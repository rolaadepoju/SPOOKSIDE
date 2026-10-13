# UX specification index

The player-experience specification for SPOOKSIDE: onboarding, Beginner, graduation, Main Hub, rewards, loadout, Locker, Mastery, Ranked, post-match, the Midnight Paper & Ink design system, the Figma file plan, input/responsive rules, copy, failure states and UX analytics. Back to [[00_HOME]].

**What this set is.** A production UX spec detailed enough that the next implementation session can build the experience without inventing major UX decisions. **What it is not.** Final UI. Figma stays the source of truth for every production screen ([FIGMA_UX_MAP](FIGMA_UX_MAP.md), "Rule (LOCKED)"). Nothing here changes runtime code, timers, economy numbers or product rules; where the UX needs a runtime change it is written down as a **FOLLOW-UP** for the owning lane ([IMPLEMENTATION_HANDOFF](IMPLEMENTATION_HANDOFF.md) §3).

Written 2026-10-13 on `cloud/tutorial-hub-ux-foundations`. Lane report: [CLOUD_LANE_TUTORIAL_HUB_UX](../journal/CLOUD_LANE_TUTORIAL_HUB_UX.md).

## 1. Documents

| Doc | Covers |
|---|---|
| [FTUE_AND_BEGINNER](FTUE_AND_BEGINNER.md) | First session, the Yard lessons, in-match first-time tips, Beginner Levels 1–4 loop, **graduation** (first-time, interrupted, already-done) |
| [HUB_UX](HUB_UX.md) | Main Hub spatial hierarchy, HUD, "what next" logic, Current Game (fresh + join-in-progress), Customs, Party, Profile/Stats, Leaderboards, Settings, Help |
| [LOCKER_AND_MASTERY_UX](LOCKER_AND_MASTERY_UX.md) | Monster + Attack Select (4 → 20+ monsters), Locker categories and preview, Monster Mastery, attack unlocks |
| [REWARDS_UX](REWARDS_UX.md) | Daily (claim-next), Playtime (active match time), Challenges, Battle Pass (+ catch-up hooks), Premium, RolaWorks group |
| [RANKED_UX](RANKED_UX.md) | Ranked portal states, queue, match found, travel, reconnect, Ranked results and rank changes |
| [POST_MATCH_UX](POST_MATCH_UX.md) | Ending → Outro → Top 3 → Scoreboard → Rewards → next action, per match type |
| [MIDNIGHT_PAPER_AND_INK](MIDNIGHT_PAPER_AND_INK.md) | Design system: tokens, type, components, focus, motion, safe areas |
| [FIGMA_FILE_PLAN](FIGMA_FILE_PLAN.md) | Pages 00–29 and the frames each needs |
| [RESPONSIVE_INPUT_MATRIX](RESPONSIVE_INPUT_MATRIX.md) | Desktop / mobile / console rules and the per-screen input matrix |
| [ERROR_STATES_UX](ERROR_STATES_UX.md) | Every failure state in player language, mapped to `ErrorCodes` |
| [COPY_DECK](COPY_DECK.md) | Production copy with localization keys and length budgets |
| [UX_ANALYTICS_PLAN](UX_ANALYTICS_PLAN.md) | Proposed UX telemetry, kept separate from the existing analytics contract |
| [EARLY_ACCESS_UX_QUESTIONS](EARLY_ACCESS_UX_QUESTIONS.md) | Open product decisions with a recommendation and the telemetry to decide |
| [IMPLEMENTATION_HANDOFF](IMPLEMENTATION_HANDOFF.md) | Prioritized task order, dependencies, acceptance criteria, runtime follow-ups |

Existing UX contracts this set builds on (unchanged): [FIGMA_UX_MAP](FIGMA_UX_MAP.md) (screen inventory, data contracts), [SCREEN_STATE_CONTRACTS](SCREEN_STATE_CONTRACTS.md) (per-screen data, intents, codes).

## 2. Canonical sources

When this set and a canonical doc disagree, the canonical doc wins and the disagreement goes in §5.

| Topic | Canonical source |
|---|---|
| Product rules (16 players, platforms, monsters, attacks, monetization) | [PRODUCT_BLUEPRINT](../PRODUCT_BLUEPRINT.md) |
| Places, routing, Current Game, Ranked flow, reconnect | [PLACE_AND_MATCH_ARCHITECTURE](../architecture/PLACE_AND_MATCH_ARCHITECTURE.md) |
| Match lifecycle, Keep the Pumpkin rules, Beginner rules | [MODES_AND_MATCH_FLOW](../architecture/MODES_AND_MATCH_FLOW.md) |
| Catalogs, one equipped attack, unlock pattern | [MONSTER_AND_ATTACK_EXPANSION](../architecture/MONSTER_AND_ATTACK_EXPANSION.md) |
| Profile, reward matrix (Custom grants nothing), stats | [PLAYER_DATA_AND_PROGRESSION](../architecture/PLAYER_DATA_AND_PROGRESSION.md) |
| Platform services, claim keys, wire contract | [PLATFORM_AND_META_SERVICES](../architecture/PLATFORM_AND_META_SERVICES.md) |
| Ranked ranks, RP lines, Night Fare | [RANKED_SYSTEM](../architecture/RANKED_SYSTEM.md) |
| Intros, outros, Top 3, results order | [PRESENTATION_ARCHITECTURE](../architecture/PRESENTATION_ARCHITECTURE.md) |
| Input actions, camera, accessibility list | [CROSS_PLATFORM_REQUIREMENTS](../architecture/CROSS_PLATFORM_REQUIREMENTS.md) |
| Art identity, Midnight Paper & Ink direction, gameplay signal colours | [art-bible.md](../art/art-bible.md) §1, §5, §8 |
| Economy numbers, Playtime rule, Battle Pass curve | [[ECONOMY]] and [[BALANCE_REPORT]] (see §4) |
| Hub/Beginner runtime, `query.hub`, graduation hand-off | [[HUB_AND_BEGINNER]] (see §4) |
| Staging stages (`searching` … `postMatch`) | [[MATCH_STAGING]] (see §4) |
| Profile storage and failure behaviour | [[PERSISTENCE]] (see §4) |

## 3. Conventions used in every UX doc

### 3.1 Status tags

| Tag | Meaning |
|---|---|
| **LOCKED** | A product rule quoted from a canonical doc (source cited). This set never changes one. |
| **SPEC** | A UX decision made in this set. Implement as written; change it by editing the doc. |
| **RECOMMENDATION** | A UX or product proposal that needs the developer's approval or depends on an open decision ([EARLY_ACCESS_UX_QUESTIONS](EARLY_ACCESS_UX_QUESTIONS.md)). |
| **TUNABLE** | A starting value (durations, thresholds) owned by config; the UI reads it, never hardcodes it. |
| **UNRESOLVED** | Open; the UI must work for every likely answer. |
| **TELEMETRY** | A target to validate with Early Access data ([UX_ANALYTICS_PLAN](UX_ANALYTICS_PLAN.md)). |
| **FOLLOW-UP** | A runtime change another lane must make for the UX to work as specified. Not made here. Listed in [IMPLEMENTATION_HANDOFF](IMPLEMENTATION_HANDOFF.md) §3. |

### 3.2 Screen and state IDs

Every screen state has a stable ID used by the docs, the Figma frame names ([FIGMA_FILE_PLAN](FIGMA_FILE_PLAN.md) §2) and the analytics plan.

| Prefix | Area | Prefix | Area |
|---|---|---|---|
| `FTUE` | First session and the Yard | `DR` | Daily Rewards |
| `TIP` | In-match first-time tips | `PT` | Playtime Rewards |
| `BEG` | Beginner loop (Levels 1–4) | `CH` | Challenges |
| `GRAD` | Graduation | `BP` | Battle Pass |
| `HUB` | Hub HUD and spaces | `PRM` | Premium reward |
| `CG` | Current Game | `GRP` | RolaWorks group reward |
| `LS` | Monster + Attack Select | `RK` | Ranked |
| `JIP` | Join-in-progress | `PM` | Post-match |
| `LK` | Locker | `CU` / `PA` | Customs / Party |
| `MA` | Monster Mastery | `PF` / `LB` | Profile and stats / Leaderboards |
| `ST` / `HLP` | Settings / Help | `LD` / `ERR` | Loading and travel / Errors |

### 3.3 State tables

Important states are specified with the same columns everywhere: **Entry** (server fact or player action that shows it), **Player sees**, **Interaction**, **Exit**, **Failure**, **Platforms** (only what differs from [RESPONSIVE_INPUT_MATRIX](RESPONSIVE_INPUT_MATRIX.md) defaults).

### 3.4 Data rules (LOCKED, from [SCREEN_STATE_CONTRACTS](SCREEN_STATE_CONTRACTS.md))

Screens render server view models and send intents; they never compute eligibility, rewards, rank, membership or progress. Every intent can be refused; every refusal has a designed state. Deadlines are server timestamps the client counts against `workspace:GetServerTimeNow()`. Nothing in the UI shows backend vocabulary ([ERROR_STATES_UX](ERROR_STATES_UX.md) §1).

## 4. Branch base and docs that land with integration

This set was written on `origin/integration/full-production` at `8bc248c`. The requested base `539083d` is not on the remote (it is presumably a local integration commit), so the nearest pushed state was used; this set only adds files under `docs/ux/`, one journal file and one link line in `00_HOME.md`, so it applies cleanly on top of the later integration.

Several canonical docs this set relies on exist on `cloud/economy-and-balance` and `cloud/persistence-and-place-foundations` but **not yet on this base**: [[ECONOMY]], [[BALANCE_REPORT]], [[HUB_AND_BEGINNER]], [[MATCH_STAGING]], [[PERSISTENCE]]. They are referenced by wiki link and resolve once the local integration lands them. Every number quoted from them is marked with its source and status (BASELINE CANDIDATE / PLACEHOLDER) and is never a UX assumption: the UI reads amounts and thresholds from the server.

## 5. Discrepancy register

Disagreements found while writing this set. None was silently resolved; each says what this spec does and who decides.

| # | What disagrees | This spec | Owner |
|---|---|---|---|
| D-01 | Requested base `539083d` is not on the remote; `integration/full-production` tip is `8bc248c`. | Built on `8bc248c`; docs-only, so it merges onto `539083d`. | Developer (merge) |
| D-02 | **Playtime rule.** Base code and docs count presence ticks (`Meta/PlaytimeRewards.accrue`, milestones 10/30/60/120 min; [SCREEN_STATE_CONTRACTS](SCREEN_STATE_CONTRACTS.md) "seconds today"; [DECISION_LOG](../decisions/DECISION_LOG.md) "Playtime needs server-observed activity"). The brief and `cloud/economy-and-balance` ([[ECONOMY]] §9.2) count **active official match time only**, milestones 10/25/45/90, nothing after 90. | Follows the brief and the economy branch. UI reads milestones from the server, so either config renders. | Local integration lane |
| D-03 | [FIGMA_UX_MAP](FIGMA_UX_MAP.md) lists Daily states "claimable, claimed, **streak**" and data "streak"; the profile field is `DailyRewards.Streak`, which is a claim **count**, not a streak. | The word "streak" never appears in player UI. Daily shows lanterns lit on a repeating path ([REWARDS_UX](REWARDS_UX.md) §2). | Design (this set) |
| D-04 | Screen called **Quests** ([FIGMA_UX_MAP](FIGMA_UX_MAP.md), `query.hub` section `quests`) vs **Challenges** (brief, `Challenges/*`, [[ECONOMY]] §10). | Player-facing label "Challenges". Code keys may stay `quests`. | Design (this set) |
| D-05 | `Tutorial/TutorialFlow` stage `attack` completes on `AttackHit`. Ghost's Phase Glide never hits anyone, so a Ghost player cannot finish the tutorial as coded. | Per-attack success conditions specified ([FTUE_AND_BEGINNER](FTUE_AND_BEGINNER.md) §4.7); runtime change is FOLLOW-UP F-01. | Gameplay lane |
| D-06 | **Forced drops are Werewolf-only today.** In `src/shared/Gameplay`, only Pounce (uncarried) lands a heavy hit on a carrier: Hex Gust, Rattle Apart's shove and Dash are light, the heavy dash is a Studio test action with no production binding, and a thrown pumpkin cannot hit a carrier because Keep has one pumpkin. ForcedDrop challenges (`d_e_drop_2`, `d_n_drop_5`, `d_h_drop_10`, `w_drop_12` on the economy branch) are therefore effectively Werewolf-only, against `ChallengeConfig`'s intent that a player is rarely asked to leave their monster. | The FTUE teaches the universal version, "the pumpkin comes loose → snatch it" ([FTUE_AND_BEGINNER](FTUE_AND_BEGINNER.md) §4.10). Challenge copy never implies every monster can force drops. | Gameplay + economy (decision in [EARLY_ACCESS_UX_QUESTIONS](EARLY_ACCESS_UX_QUESTIONS.md) Q-15) |
| D-07 | `TutorialFlow.record` advances only the current stage, so actions shown early are not credited later. | Acceleration rule needs pre-credit: FOLLOW-UP F-02. Without it the spec still works (the prompt clears the moment the action is repeated). | Gameplay lane |
| D-08 | Ranked load timeout: `LiveConfig` `ranked.loadTimeoutSeconds` = 45 vs `MatchLifecycle` `RankedLoadTimeout` = 30. | UI counts to the server's `loadDeadline` and never assumes either. | Runtime lane |
| D-09 | Casual **Play Again**: [[MATCH_STAGING]] lists `playAgain` among post-match options, but only `ranked.playAgain` exists as an intent; [MODES_AND_MATCH_FLOW](../architecture/MODES_AND_MATCH_FLOW.md) §2 says Casual `Closed` goes "back to Current Game or Hub". | Casual Play Again specified as "next Current Game, directly" ([POST_MATCH_UX](POST_MATCH_UX.md) §5.1); runtime path is FOLLOW-UP F-05. | Runtime lane |
| D-10 | Beginner cadence: [[HUB_AND_BEGINNER]] §3 says the match service runs one Beginner match per server and `beginner.next` moves players to a fresh server; it does not say whether a server runs consecutive matches or allows join-in-progress. | UX works both ways, with one "Play again" button whose behaviour the server picks ([FTUE_AND_BEGINNER](FTUE_AND_BEGINNER.md) §6.3). Recommendation: allow Beginner join-in-progress (Q-06). | Runtime lane + developer |
| D-11 | **Time-limited rewards can be silently lost.** Reached-but-unclaimed Playtime milestones are cleared at the UTC roll (`PlaytimeRewards.roll`); completed-but-unclaimed challenges become `notActive` after their period; Battle Pass rollover resets claimed sets. This works against the brief's "no manipulative loss" goal. | Claims are offered inside the post-match flow so they are rarely missed; auto-grant recommended (Q-09). | Developer |
| D-12 | The brief asks for a graduation **reward reveal**; no graduation reward exists in the economy. | Reveal beat shown only when a reward is configured; recommended as a one-time `Meta/Milestones` cosmetic (Q-07). | Developer + content |
| D-13 | [PROJECT_STATE.md](../../PROJECT_STATE.md) EA slice names the map "likely Trick-or-Treat Street"; the production map is now the Crooked Suburb ([MODES_AND_MATCH_FLOW](../architecture/MODES_AND_MATCH_FLOW.md) §8). | UI shows map names from `MapCatalog`; no map is hardcoded. | Developer (record only) |
| D-14 | Mastery curve differs between this base (`Meta/MonsterMastery` 7,000 / 9,500 / 12,500 / 16,000 for levels 7–10) and the economy branch (`Economy/MasteryConfig` 7,500 / 10,500 / 14,500 / 20,000). Both have 10 levels. | UI reads levels and thresholds from the server; no impact. | Local integration lane |
| D-15 | Audio categories: [CROSS_PLATFORM_REQUIREMENTS](../architecture/CROSS_PLATFORM_REQUIREMENTS.md) §7 lists Master, Music, SFX, Voice/UI and Ambience (LOCKED list); `Input/ControlSettings` stores only Master, Music and SFX volumes. | Settings designs all five sliders ([HUB_UX](HUB_UX.md) §11); the two missing keys are FOLLOW-UP F-04. | Runtime lane |

Risks noticed (not contradictions) are tracked as questions in [EARLY_ACCESS_UX_QUESTIONS](EARLY_ACCESS_UX_QUESTIONS.md), notably R-01: Ranked requires the tutorial (`ranked.requireTutorial`), so players who level up before the tutorial hooks ship would be blocked; the Ranked locked state offers "I know how to play" through `TutorialFlow.canSkip` ([RANKED_UX](RANKED_UX.md) §3.1).

## 6. Rule checks this set was validated against

| Rule | Where it is honoured |
|---|---|
| Level 5 graduation, never mid-match; Level 10 Ranked target | [FTUE_AND_BEGINNER](FTUE_AND_BEGINNER.md) §7, [RANKED_UX](RANKED_UX.md) §3 |
| Custom grants no official progression | [HUB_UX](HUB_UX.md) §8, [REWARDS_UX](REWARDS_UX.md) §3.1 and §4.1, [POST_MATCH_UX](POST_MATCH_UX.md) §5.3 |
| Premium and group are non-P2W | [REWARDS_UX](REWARDS_UX.md) §6–7 |
| One equipped attack; attacks are sidegrades, never bought with Robux | [LOCKER_AND_MASTERY_UX](LOCKER_AND_MASTERY_UX.md) §2 |
| 16-player ceiling everywhere | [HUB_UX](HUB_UX.md) §2, [POST_MATCH_UX](POST_MATCH_UX.md) §3 |
| No Ranked join-in-progress; no Ranked social hub | [RANKED_UX](RANKED_UX.md) §2 |
| Figma is the final UI source of truth | Every doc's header; [FIGMA_FILE_PLAN](FIGMA_FILE_PLAN.md) |
