# Canonical state (reconciliation, 2026-10-14)

> Superseded (2026-10-19): this page is a historical snapshot. the launch roster is exactly ten monsters (Werewolf, Witch, Ghost, Skeleton, Vampire, Mummy, Patchwork, Scarecrow, Gargoyle, Slime); the Vampire is a launch monster, not DEV-only; the six non-starter monsters cost 600 Coins each. See docs/decisions/DECISION_LOG.md and docs/LAUNCH_DASHBOARD.md. The Hub tabs are PLAY, LOCKER, SHOP, MASTERY, PROFILE with no physical Ranked portal. the Ranked ladder is Unranked (5 placements), Bronze III, II, I, Silver, Gold, Platinum, Diamond (III to I each), Master, Nightmare, Spookside Legend; III is the entry division. The Wick, Haunted and Crowned ladder, RP and Night Fare no longer exist. Ranked needs 4 real players and unlocks at Level 10, tutorial complete and 10 Casual matches (LiveConfig ranked.minCasualMatches).

One page that says what is true now, what is stale, what is undecided and what comes next. Written on `cloud/canonical-reconciliation-next-slice` from `origin/integration/full-production` at `2bd7ab8`. Every runtime claim below was read from the code on that commit and is cited by file. Nothing here changes runtime, economy numbers or canonical docs; the doc edits it implies are listed in [DOC_PATCH_PLAN](DOC_PATCH_PLAN.md).

Companion pages: [CONTRADICTION_REGISTER](CONTRADICTION_REGISTER.md) (every disagreement found, `C-xx` ids), [NEXT_PLAYABLE_SLICE](NEXT_PLAYABLE_SLICE.md), [IMPLEMENTATION_HANDOFF](IMPLEMENTATION_HANDOFF.md).

## How disagreements were resolved

Priority used, highest first:

1. **Current implemented runtime behaviour**, if it is deliberate, tested and not superseded.
2. **A newer explicit product decision** (the developer's, recorded in [DECISION_LOG](../decisions/DECISION_LOG.md) or a lane's decision log).
3. **A newer specialized design document** (economy, content, UX, team modes).
4. **The older blueprint** ([PRODUCT_BLUEPRINT](../PRODUCT_BLUEPRINT.md), [PROJECT_STATE.md](../../PROJECT_STATE.md)).

A runtime fact that is a **stub or gap** (for example a hook that is never called) does not win over a spec; it is recorded as MISSING. History is not rewritten: stale text is listed with its replacement, and the old doc keeps its context until its patch lands.

Status words on this page: **IMPLEMENTED** (in code, headless-tested), **STUDIO-VERIFIED** (seen working in Studio, client count stated in the source), **SPECIFIED** (designed in a doc, not in code), **MISSING** (needed, neither built nor fully designed), **DECISION** (the developer must choose), **BASELINE CANDIDATE**, **NEEDS TELEMETRY**.

## 0. What exists today (snapshot)

| Area | State | Evidence |
|---|---|---|
| Four production monsters (default skins, clips, presentation) | IMPLEMENTED, STUDIO-VERIFIED up to 3 clients; real phone and performance not tested | `assets/skins/`, `src/client/Presentation/`, [SESSION_JOURNAL](../journal/SESSION_JOURNAL.md) 2026-10-13 |
| Gameplay simulation, Keep the Pumpkin rules, Lit Fuse | IMPLEMENTED (server authority); STUDIO-VERIFIED in local test places | `src/shared/Gameplay/`, `src/shared/Modes/KeepThePumpkin.luau` |
| Match lifecycle, results, settlement, rewards, stats | IMPLEMENTED; local Studio runs on `production-test` with the memory backend | `src/server/Match/MatchService.luau`, [PERSISTENCE_STUDIO_VERIFICATION](../testing/PERSISTENCE_STUDIO_VERIFICATION.md) "Runs" |
| Session-locked DataStore persistence and settlement relay | IMPLEMENTED; **real-DataStore checks 1–13 not yet run** (the local lane is running them now) | [PERSISTENCE](../architecture/PERSISTENCE.md), [PERSISTENCE_STUDIO_VERIFICATION](../testing/PERSISTENCE_STUDIO_VERIFICATION.md) |
| Platform layer (routing, Current Game, Ranked queue, parties, Customs, rewards intents, Hub view model, staging pushes) | IMPLEMENTED as pure policy plus Roblox adapters; **inert everywhere** because every `PlaceConfig` slot is `0` | `src/server/Platform/Roblox/PlaceConfig.luau:12-17`; [PLATFORM_STUDIO_VERIFICATION](../testing/PLATFORM_STUDIO_VERIFICATION.md) "nothing on this page has been run" |
| Crooked Suburb | Layout, lighting, intro/outro IMPLEMENTED; Blender kit passes 1+2 imported for RolaWorks; STUDIO-VERIFIED single client and 4 clients. **Assembled by a DEV builder** (`dev/crooked-suburb/`); **`MapCatalog` status `planned`, not `live`** | `src/shared/Catalog/MapCatalog.luau:35-41`, [crooked-suburb-kit.md](../art/environment/crooked-suburb-kit.md) |
| Objective pumpkin | **Code-built placeholder**: an orange SmoothPlastic ball made in `PumpkinSpawner.spawn`. No Blender objective pumpkin exists (only muted decor pumpkins in the kit) | `src/server/Objective/PumpkinSpawner.luau:29-48` |
| Production client UI | **None.** Client controllers are only Gameplay, Presentation and MapPresentation; the platform client wrapper is unused; title cards are TEMP | `src/client/Controllers/`, `src/client/Platform/PlatformClient.luau:2` |
| Figma | **Blank**: the production file has one empty page (read through the Figma MCP, 2026-10-14) | [FIGMA_PRIORITY_SLICE](FIGMA_PRIORITY_SLICE.md) §1 |
| Hub place, Beginner environment, Router place | **None** (roles and logic exist; no place files, maps or art) | `MapCatalog` has `crooked_suburb`, `greybox_arena`, `dev_greybox_yard` only |
| Tutorial | Stage machine IMPLEMENTED; **never fed**: `TutorialFlow.record` and `skip` have no runtime caller | `src/shared/Tutorial/TutorialFlow.luau:106,142`; no caller in `src/` |
| Analytics | Event contracts and emitters IMPLEMENTED; the sink keeps a 500-entry memory buffer and **nothing ever drains it**: no event leaves the server | `src/server/Analytics/AnalyticsService.luau:19-57` |
| Audio | **None approved**, and **no audio direction exists** (the art bible has no audio section; no sound palette, music identity, mix or sourcing policy). Intro/outro sound beats are empty slots | [PRESENTATION_ARCHITECTURE](../architecture/PRESENTATION_ARCHITECTURE.md) §9b, [art-bible.md](../art/art-bible.md) |
| Alternative attacks, cosmetics, Coin shop, Battle Pass season, products | **None.** All four attacks are `starter`; `SeasonCatalog.SEASONS` empty; `products = {}` | `AttackCatalog.luau:70,89,106,122`; `SeasonCatalog.luau:19`; `PlatformServer.luau:68-80` |
| Reward feature flags | `dailyRewards`, `playtimeRewards`, `challenges`, `battlePass`, `premiumRewards`, `groupRewards`, `promoRewards`, `attackTrials` all default **off** | `src/shared/Flags/FeatureFlags.luau:12-36` |

**Bottom line.** The server-side game is far ahead of everything a player sees. The loop runs in Studio as a server process with no UI, on a DEV-assembled map, with a placeholder pumpkin, and no place routing outside Studio yet.

### Since this snapshot (overnight run, 2026-10-14, `integration/full-production`)

The table above is the reconciliation snapshot at `2bd7ab8` and is kept as written. These rows have changed since; the fix-by-fix trace is in [OVERNIGHT_SLICE_REVIEW_STATUS](../reviews/OVERNIGHT_SLICE_REVIEW_STATUS_2026-10-14.md).

| Area | Now | Evidence |
|---|---|---|
| Session-locked persistence | Real-DataStore checks 1–5, 7, 8, 10–12 and S/O/N/C/R/M **PASS** in Studio against live services; 6 was replaced by the stale-lease takeover (S), 9 has no developer product to test, 13 is headless only | [PERSISTENCE_STUDIO_VERIFICATION](../testing/PERSISTENCE_STUDIO_VERIFICATION.md) |
| Platform layer | **Active on the private dev universe** (GameId 10770745836): `PlaceConfig` holds the dev place ids for Router, Beginner, Hub, Match and, since 2026-10-14, **Tutorial** (78418564011821). Router → Beginner passed live; Router → Tutorial → Beginner is **not live-verified**; Hub → Match → Hub is code-complete and Studio-checked per place, **not live-verified**. Since 2026-10-14 that path is for Ranked and Custom only: public Casual runs inside the Hub server, with no teleport ([HUB_HOSTED_CASUAL](../architecture/HUB_HOSTED_CASUAL.md)) | `PlaceConfig.luau`, [PLATFORM_STUDIO_VERIFICATION](../testing/PLATFORM_STUDIO_VERIFICATION.md) |
| Casual maps | One rule for Hub and Match server (`Matchmaking/MatchMapRules`); the private dev universe offers `crooked_suburb` through code-side `PlaceConfig` `matchMaps`; `MapCatalog` stays `planned` for production | `MatchMapRules.luau`, `PlaceConfig.luau` |
| Crooked Suburb | Built by the production `Maps/MapLoader` (the DEV builder now calls it); a Match server builds its reserved map; the Hub mounts it once in a gameplay region at offset (4096, 0, 0) for its own Casual rotation (2026-10-14) | `src/server/Maps/MapLoader.luau`, [HUB_HOSTED_CASUAL](../architecture/HUB_HOSTED_CASUAL.md) §3 |
| Production client UI | **P0 slice screens implemented** in code with the Midnight Paper & Ink tokens (Hub HUD, PLAY / Current Game, first pick, tutorial prompt, loadout + Ready, Keep HUD, Top 3, scoreboard, rewards, Play again / Back to Spookside, Settings). **Not Figma-approved**; cut corners and final type wait for Figma | `src/client/UI/` |
| Hub place | A **dev** Hub plaza assembled from Crooked Suburb kit pieces with a stand-in Gate (`TEMP_GateStandIn`) and a PLAY prompt; not the final Hub. The hero **Gate is modeled** in Blender on the CS_Kit2 atlas (5,870 tris, validated) but **not imported or integrated** | `src/server/Maps/HubPlaza.luau`, [hub-gate](../art/hub/hub-gate.md) |
| Tutorial | **Fed**: `TutorialSystem` observes server state on Beginner places; Level 5+ can skip on the Hub. Conditions (moved, Lit Fuse seen) count only while their stage is current. All 10 stages were played to `tutorial_complete` with keyboard input in Studio | `src/server/Systems/TutorialSystem.luau`, `Tutorial/TutorialObserver.luau` |
| First-time experience | **The First Knock** (2026-10-14): first-ever players (`Onboarding.needsTutorial`) play a one-time solo tutorial in the private `Tutorial` place, then go on to Beginner; returning players route by level. Profile v2 `Onboarding`, migration 2 grandfathers existing profiles (no reward). Welcome reward 100 Coins + 150 XP, **PLACEHOLDER pending approval**, paid once under `tutorial:v1`. Completing it also sets `Tutorial.Completed`. **STUDIO-VERIFIED** (single client, every beat, reward once, gate, Studio teleport failure handled); **not live-verified**: published cross-place teleports and the live `/spk tutorial-*` commands. The place is named "SPOOKSIDE DEV - The First Knock" (Max Players = 1 not yet set; cosmetic). 2026-10-15: the starter flow (CHOOSE → confirm → attack lesson → final test → gate) replayed in Studio with the imported FirstKnockKit art | [THE_FIRST_KNOCK](../tutorial/THE_FIRST_KNOCK.md), `src/shared/Onboarding/Onboarding.luau`, `src/server/Tutorial/` |
| First pick | Answered only by the player: the match loadout never sends a pick for them. The screen closes whenever the server has a monster, and the pick is worn at once | `UI/Screens/BeginnerScreens.luau`, `UI/Screens/MatchScreens.luau` |
| Beginner servers | Run consecutive rounds (new matchId each) | `Match/MatchCycle.luau` |
| Post-match return | On a dedicated Match server, everyone the 45 s auto-return sends home travels as one group teleport (up to 16), so they share a Hub server. On the Hub's own Casual round (2026-10-14) there is no teleport: PLAY NEXT queues the next same-server round, RETURN TO HUB or the 45 s timeout puts the player back in the plaza | `Platform/StagingPublisher.luau`, [HUB_HOSTED_CASUAL](../architecture/HUB_HOSTED_CASUAL.md) §7 |
| Gamepad focus | Menus are stop-at-edge selection groups and give focus back on close; B is Back in menus, and Dash stays B in play. No physical-gamepad pass yet | `UI/Kit.luau` |
| Forced-drop challenges | Werewolf-tagged only (D-07 implemented) | `ChallengeCatalog.luau` |
| Objective pumpkin | **Hero pumpkin v2 MODELED in Blender** (4,488 tris, deep crooked lobes, chunky Curl stem, no face; emissive groove mask for the Lit Fuse; carry poses checked against all four monsters) and **one shared runtime system** for Keep and The First Knock (`Pumpkin/PumpkinVisual` contract + client `PumpkinPresenter`; the body stays the standardized 2.5-stud ball). **Uploaded under RolaWorks** (template `assets/objective/ObjectiveArt.rbxmx`) and shown in The First Knock and normal Keep; the orange ball is retired | [hero-pumpkin](../art/objective/hero-pumpkin.md) |
| Analytics | Still **no delivery** (memory buffer only); 31 of 36 contracts emitted; event names now printed to the server log on the private dev universe for live tests | [ANALYTICS_AUDIT](../testing/ANALYTICS_AUDIT.md) |

## 1. Playtime

**Canonical rule (IMPLEMENTED).** Playtime counts **active official match time only**. A match entry earns playtime when it is an official match (Casual, including Beginner matches, or Ranked), the player finished it with active participation (`grants.xp`), and only for the seconds played from `Live`. The seconds are scaled by the engagement factor (0.25–1), capped at 600 per match, and credited once at settlement under `match:<MatchId>:playtime`. **Nothing else counts:** not the Hub, not the Beginner Yard or free play, not the Router, not Customs, not AFK, not an anti-AFK jiggler, not passive or absent match entries.

- Code: `PlaytimeRewards.creditMatch` (`src/shared/Meta/PlaytimeRewards.luau:52-76`), called from `Platform/PostMatch.run` (`PostMatch.luau:113-116`) for local and relayed settlements; gates in `Meta/ProgressionPolicy.luau:41-58` and `Match/Eligibility.luau:58-118`; participation in `Match/Participation.luau:25-43`.
- Why a jiggler earns nothing: a match entry with no grabs, steals, forced drops, throws, impacts or possession is `passive` and gets no `grants.xp`. A single token action stays near the 0.25 engagement floor.
- Milestones (BASELINE CANDIDATE): 10 / 25 / 45 / 90 minutes → 45 / 40 / 40 / 50 Coins, then nothing that UTC day.
- Note: seconds are credited even while the `playtimeRewards` flag is off; only the claim is gated. Turning the flag on mid-day makes that day's earlier credit claimable. Acceptable, but the UI must not show a moon bar while the flag is off.
- Stale text: [UX_SPEC_INDEX](../ux/UX_SPEC_INDEX.md) D-02 still describes the presence-based base as current; [REWARDS_UX](../ux/REWARDS_UX.md) header points to "older values in `src/shared/Meta/*`". Both superseded (C-09). Canonical docs ([ECONOMY](../architecture/ECONOMY.md) §9.2, [DECISION_LOG](../decisions/DECISION_LOG.md), [PLATFORM_AND_META_SERVICES](../architecture/PLATFORM_AND_META_SERVICES.md) §8 and §14, [SCREEN_STATE_CONTRACTS](../ux/SCREEN_STATE_CONTRACTS.md), [FIGMA_UX_MAP](../ux/FIGMA_UX_MAP.md)) already agree.

## 2. Attack unlock sources

**Canonical rule (IMPLEMENTED transaction; product rule).** Exact wording to use everywhere:

> A competitive alternative attack is unlocked only by reaching its Monster Mastery level on that monster **and** paying its Coin price, in one server transaction. There is no other source: no Robux, Premium, RolaWorks group, promo or creator code, Battle Pass, challenge, event, Ranked reward or purchase path. No attack is Premium-exclusive, Robux-exclusive or event-exclusive. Starter attacks are free and owned by everyone. Attack Trials, if they ship, lend an attack from server state for a few matches and never grant ownership.

- Code: `Meta/AttackUnlocks.unlock` (`AttackUnlocks.luau:70-115`): live and flag-enabled, not owned, `kind == "earned"`, Mastery level ≥ gate, then `Meta/CoinSpend.spend` under `unlock:attack:<id>`. Bands (BASELINE CANDIDATE, `Economy/AttackEconomy.luau:21-31`): Mastery 4 / 2,000, 6 / 4,000, 8 / 7,000; Mastery floor 2.
- `RewardClaim.problems` refuses attacks unless `allowAttacks` is passed (`RewardClaim.luau:47-65`); challenges never pass it; purchase kinds are only `battlePassPremium` and `cosmetics`.
- **No alternative attack exists yet** (all four catalog attacks are `starter`). Eligibility at Mastery 4/6/8 has no payoff until the attack lane ships one.
- Contradictions (C-04 to C-07): [PRODUCT_BLUEPRINT](../PRODUCT_BLUEPRINT.md) §6 and [MONSTER_AND_ATTACK_EXPANSION](../architecture/MONSTER_AND_ATTACK_EXPANSION.md) §6 list "challenges, events, gameplay progression" as sources; MONSTER_AND_ATTACK_EXPANSION §3 documents an `{ kind = "event" }` unlock; [PLATFORM_AND_META_SERVICES](../architecture/PLATFORM_AND_META_SERVICES.md) §8 says "only Mastery may grant an attack"; BLUEPRINT §11 says "Mastery **or progression**".
- Runtime residue that contradicts the rule (unreachable today, fix when touched): the `UnlockRule` type still allows `kind = "event"` (`AttackCatalog.luau:23-28`; `AttackUnlocks.pricingProblems` handles it); `MonsterMastery.claimMilestone` passes `allowAttacks = true` (`MonsterMastery.luau:92`), which would let a Mastery milestone grant an attack **without Coins**, but it has no intent or route; the comment at `RewardClaim.luau:45-46` says challenges may grant attacks.

## 3. Mastery timing

**Canonical wording (curve unchanged).**

> Mastery 10 needs 20,000 cumulative Mastery XP on one monster. At the simulated regular pace, a player who plays **only** that monster reaches it around **day 27** (about four weeks); a regular who plays a favourite **half the time** reaches it around **day 54** (about two months); an engaged player's favourite around day 24; a grinder rotating all four reaches it on every monster around day 19. All of these are DERIVED from the baseline candidate and NEED TELEMETRY. Content deadlines use the earliest arrival.

- Curve (BASELINE CANDIDATE, `Economy/MasteryConfig.luau:14`): cumulative 500, 1,250, 2,250, 3,500, 5,000, 7,500, 10,500, 14,500, 20,000 for Levels 2–10. Mastery XP = match XP × 1.0 for the monster played (`MatchRewards.luau:113-114,129`). A perfect Casual win pays at most about 200, so Mastery 10 is at least about 100 perfect matches.
- Source of the days: [MASTERY_REWARD_PLAN](../content/MASTERY_REWARD_PLAN.md) §2 (model calibrated against the balance report; no report anchor covers a pure main directly). The balance report's "main" row shows best Mastery 10 inside the 56-day season, consistent with day 27.
- Stale: [ECONOMY](../architecture/ECONOMY.md) §6 "a one-monster main reaches 10 in about two months at a regular pace" (C-08). "About two months" describes the half-time favourite, not a main.
- Closed-test note: a closed test will not run long enough to see Mastery 10; it can measure the real Mastery XP per week, which is what the day-27 figure depends on.

## 4. Ghost tutorial attack lesson

**Fact (IMPLEMENTED, a gap).** `TutorialFlow` completes the `attack` stage on `AttackHit` (`TutorialFlow.luau:20-54`). Phase Glide never hits anyone (`AttackBehaviors/PhaseGlide.luau:19-51`: a 0.6 s glide that ignores light hits). A Ghost player can never finish the tutorial as coded, and since nothing calls `TutorialFlow.record` yet, no player can.

**Canonical contract (SPECIFIED here; replaces "hit something with your attack").** The `attack` stage is **"Use your monster attack"**. It completes on a server-observed `AttackDemonstrated` event that each attack behaviour emits when its signature effect actually happened. Per starter attack:

| Monster / attack | Demonstrated when (server-observed) | Guaranteed fallback |
|---|---|---|
| Werewolf / Pounce | The lunge executed (wind-up not cancelled) and its path came within the Pounce hit radius (4.5 studs) of a practice scarecrow | The second completed lunge counts, near a scarecrow or not |
| Witch / Hex Gust | The gust released with at least one practice scarecrow inside the cone (range 12, half-angle 30°) | The second release counts |
| Ghost / Phase Glide | A glide ran its full duration (not interrupted) and carried the Ghost across the station's broom lane; no hit is involved | The second completed glide anywhere in the station counts |
| Skeleton / Rattle Apart | The collapse completed and the reassembly shove fired with at least one practice scarecrow inside its radius (8 studs) | The second completed collapse counts |

Rules: no lesson copy says "hit" for every monster; the event is emitted on the server from the attack behaviour's own events and server-known positions, never reported by the client; practice scarecrows are station props checked geometrically, not gameplay bodies (Pounce only hits monsters); the fallback guarantees no stall; every future attack declares its own demonstrate condition as catalog data. Full lesson design: [BEGINNER_PRODUCTION_BRIEF](BEGINNER_PRODUCTION_BRIEF.md) §5. Supersedes FOLLOW-UP F-01's open wording in [FTUE_AND_BEGINNER](../ux/FTUE_AND_BEGINNER.md) §4.7, which already proposed per-attack conditions; this adds the event name, the fallback and the data rule.

## 5. Forced drop and Werewolf bias

**Fact (IMPLEMENTED).** In production Keep the Pumpkin a carrier loses the pumpkin only through:

1. a **heavy hit** after the 0.8 s pickup protection (`Gameplay/Knockback.luau:56-62`); the only heavy hit a carrier can receive in production is an **uncarried Werewolf Pounce** (`AttackBehaviors/Pounce.luau:70-111`), because production input has no HeavyDash (`Input/InputBindings.luau:25-73`; HeavyDash exists only in the greybox and spike harnesses), Hex Gust and the Rattle shove are light, Phase Glide hits nothing, and a charged thrown pumpkin cannot hit a carrier in a one-pumpkin mode (`Gameplay/Combat.luau:85,98`);
2. the **Lit Fuse burst** (no attacker);
3. **Rattle Apart while carrying** (self-drop, `dropsPumpkin`);
4. throwing, or falling out of bounds.

Light hits never drop the pumpkin; no Fumble logic exists in `src/`.

**Consequences.** Everything that counts *forced drops* is Werewolf-biased in Keep: the `ForcedDrops` stat, the four forced-drop challenges (`d_e_drop_2`, `d_n_drop_5`, `d_h_drop_10`, `w_drop_12`), objective XP (4 per forced drop) and engagement points, Ranked contribution, and the balance simulator's assumption of 1.4 forced drops per average player (C-13).

**Recommendation (not one rule for every mode):**

| Area | Recommendation | Status |
|---|---|---|
| Keep the Pumpkin rules | **Unchanged.** Heavy hit drops, light never does; Lit Fuse is the universal possession rotator. No Fumble in Keep unless separately approved | BASELINE (current runtime) |
| Tutorial | Teach the universal truth: the pumpkin comes loose, whoever is closest snatches it ([FTUE_AND_BEGINNER](../ux/FTUE_AND_BEGINNER.md) §4.10, already correct). Werewolf alone gets the extra "Pounce the carrier" line. `TIP-04` "Heavy hits knock it loose!" stays (it describes being hit) | SPECIFIED |
| Challenges | Take forced-drop challenges out of the **universal** Keep pool. Keep them only as Werewolf-tagged monster challenges (the easy-slot, quarter-weight rule that already exists) and, once team modes exist, as team-mode "carrier stop" challenges where any monster can cause a Fumble. Replace the universal slots with steal / recover / possession goals | IMPLEMENTED 2026-10-14 (`ChallengeCatalog`: `d_e_werewolf_drop_2` plus `Recover` goals; `validate` rejects an untagged one; balance completion within the documented bands) |
| Economy and Ranked | Keep the objective-XP and contribution weights for now; add per-monster XP/hour, Coins/hour and RP-contribution telemetry; re-weight only if the Werewolf gap is material. Ask the economy lane to make the simulator's forced-drop rate per monster | NEEDS TELEMETRY |
| Capture and Hoard | Fumble rule (§6) makes every monster able to stop a carrier | BASELINE CANDIDATE |
| Monster balance | Measure per-monster win rate, possession share and steal share in Keep before considering any non-Werewolf drop option | NEEDS TELEMETRY |

## 6. Fumble rule (Capture and Hoard only)

**Status: BASELINE CANDIDATE · NEEDS PLAYTEST TELEMETRY · NOT IMPLEMENTED · Keep the Pumpkin untouched.**

Canonical rule:

- An enemy **heavy** hit on a carrier drops the pumpkin immediately (as today).
- Two **separate qualifying enemy light hits** within **3 s** make the carrier **fumble** (drop, same pop and re-grab lockout as a heavy drop). "Separate" means two distinct hit events; one Hex Gust cone or one shove counts once on a given carrier; the same attacker may supply both.
- Qualifying: an enemy hit outside pickup protection (0.8 s); friendly hits never count; a phased Ghost carrier takes no Jostle from light hits.
- The first qualifying hit shows a readable instability state on the carried pumpkin (crack, wobble, distinct sound); it heals visibly when it expires. No numeric meter.
- **Any possession change clears the state**: throw or pass, catch, fumble, heavy drop, capture, deposit, return, out of bounds or carrier disconnect. A new carrier always starts at zero.
- Server authoritative: Jostles are counted in the server step (hits phase, [TEAM_MODE_SHARED_RULES](../modes/TEAM_MODE_SHARED_RULES.md) §15).
- Keep the Pumpkin is untouched.

Doc check: [TEAM_MODE_SHARED_RULES](../modes/TEAM_MODE_SHARED_RULES.md) §5, [TEAM_MODE_TUNING](../modes/TEAM_MODE_TUNING.md) (`FUMBLE_HITS` 2 BASELINE CANDIDATE + NEEDS TELEMETRY, `FUMBLE_WINDOW` 3.0 s PLACEHOLDER + NEEDS TELEMETRY), [TEAM_MODE_DECISION_LOG](../modes/TEAM_MODE_DECISION_LOG.md) D-01, [CAPTURE_DESIGN](../modes/CAPTURE_DESIGN.md), [HOARD_DESIGN](../modes/HOARD_DESIGN.md) and [TEAM_MODE_TEST_PLAN](../modes/TEAM_MODE_TEST_PLAN.md) SH-05…SH-10 match on heavy drop, 2 hits in 3 s, readability, team-modes-only and Keep untouched. **Missing from the docs:** the possession-change clear and the "separate hit events" definition (C-14). Patch in [DOC_PATCH_PLAN](DOC_PATCH_PLAN.md).

## 7. Capture regulation

**Canonical: 480 s regulation, BASELINE CANDIDATE + NEEDS TELEMETRY.** Hard maximum 480 + 30 (Last Stand) + 120 (overtime) = 630 s. 540 s is the telemetry fallback lever (if draws exceed 5% or matches run short), not the working value.

- Consistent across [CAPTURE_DESIGN](../modes/CAPTURE_DESIGN.md) §6, [TEAM_MODE_TUNING](../modes/TEAM_MODE_TUNING.md), [TEAM_MODE_DECISION_LOG](../modes/TEAM_MODE_DECISION_LOG.md) D-07 (open "480 vs 540"), [TEAM_MODE_ANALYTICS](../modes/TEAM_MODE_ANALYTICS.md).
- Known code delta: the pure contract `src/shared/Modes/CaptureThePumpkin.luau` still says 600 (listed in [TEAM_MODE_IMPLEMENTATION_HANDOFF](../modes/TEAM_MODE_IMPLEMENTATION_HANDOFF.md) §2; C-15). No Capture runtime exists.
- Do not confuse with Hoard: 480 s regulation + 60 s overtime = 540 s hard maximum.

## 8. Hoard bottom seal

**Canonical: the bottom 3 pumpkins of every hoard are sealed (`SAFE_FLOOR` 3), BASELINE CANDIDATE + NEEDS TELEMETRY.** The telemetry that decides 3 vs 2 is raid targeting (richest vs nearest hoard), [TEAM_MODE_ANALYTICS](../modes/TEAM_MODE_ANALYTICS.md). Consistent in [HOARD_DESIGN](../modes/HOARD_DESIGN.md), [TEAM_MODE_TUNING](../modes/TEAM_MODE_TUNING.md), [TEAM_MODE_DECISION_LOG](../modes/TEAM_MODE_DECISION_LOG.md) D-21. Only the [TEAM_MODES](../modes/TEAM_MODES.md) index states it untagged (C-40, cosmetic).

## 9. "Sudden Death"

**Recommendation: rename Capture's overtime to LAST LIGHT** (player-facing copy; internal ids stay `overtime`).

Why LAST LIGHT over FINAL FLAME:

- It is the world's own language: Crooked & Candlelit is lanterns, moonlight and candle pools. "The last light" maps directly onto the existing overtime beat (the bell tolls, the Hearth lanterns burn tall) and onto a clean visual: every lantern dims but the Hearths.
- **FINAL FLAME collides with two reserved signals.** Fire and heat belong to the Lit Fuse (orange→red is a reserved signal and the fuse is Keep-exclusive), and Capture already has a burning **Candle** that sends a stolen pumpkin home. "Final flame" would read as "the Candle is about to go out" and invites flame-orange VFX on the state plate.
- It reads plainly for 9–15 and states the stakes: "LAST LIGHT: next capture wins."
- No death language. The game has no death, elimination or respawn loop.

**Knock-on (flag, not decided):** Capture's other overtime state is "LAST STAND". Two state plates both starting with "LAST" on the same HUD slot is a readability risk for young players. If LAST LIGHT is adopted, give Last Stand a distinct first word in the same copy pass (candidate: **FINAL RUN**, "Moon's pumpkin is still out"). Hoard keeps **Sudden Harvest** (already themed, no death).

Runtime: no player-facing string exists; "sudden death" appears only in code comments and a test name in the Capture contract (`Modes/CaptureObjective.luau:26,147`, `tests/SeasonsTeams.spec.luau:48`) and in Capture docs (C-16). Rename the comments when the Capture runtime is built; do not touch them now.

## 10. Ranked load timeout (30 s vs 45 s)

**Conclusion: two different timers, not a behaviour contradiction. A naming and default problem.**

| Canonical name | Value | Governs | Source |
|---|---|---|---|
| **Ranked load timeout** | **45 s** (TUNABLE, LiveConfig) | Admission/load: from the Match server identifying itself, wait up to 45 s for expected players, then start with ≥ `minPlayersToStart` or abort (no RP lost) | `LiveConfig.luau:81` (`ranked.loadTimeoutSeconds`), `RankedRoster.luau:88-100`, `MatchAdmission.luau:56-69`; pushed as `loadDeadline` (`StagingPublisher.luau:134`) |
| Lifecycle load backstop | 30 s default; **overridden to 49 s** (45 + 2 × 2 s excuse poll) on every platform Ranked match | Safety net only; the roster decides first | `MatchLifecycle.luau:54` (`RankedLoadTimeout`), `MatchService.luau:777-781` |
| **Post-match choice window** | **45 s** (TUNABLE) | After `Closed`: Play Again (Ranked) or Return to Hub; then automatic return | `StagingPublisher.luau:22` (`AUTO_RETURN_SECONDS`) |
| Settlement hold | ≤ 30 s | Rewards phase may hold past its deadline only while settlement is unfinished | `MatchService.luau:75,595-601` |
| Teleport timeout | 30 s | A player still on the server 30 s after a teleport started counts as failed | `TeleportPolicy.luau:107` |
| Ranked reconnect window | 90 s | Slot reclaim after a disconnect or slow load | `LiveConfig.luau:83` |
| Ranked countdown | **3 s in practice**; `ranked.countdownSeconds = 5` is carried but **never read** | Pre-intro countdown | `MatchLifecycle.luau:42-55`, `LiveConfig.luau:82` |

So the UX lane's D-08 ("45 vs 30") compares the canonical load timeout with a backstop default that never decides on a platform match. The 30 s default only applies to an unmanaged (test) Ranked lifecycle. Recommended code hygiene for later (not now): rename `RankedLoadTimeout` to `RankedLoadBackstop` and derive its default from LiveConfig; delete or wire `ranked.countdownSeconds` (C-17, C-18). The UI always counts to the server's `loadDeadline` (already specified).

## 11. Casual Play Again

> **Superseded 2026-10-14:** public Casual runs in the Hub server (no teleport). In `Closed`, PLAY NEXT (`casual.playAgain`) queues the player for the next round on the same Hub server and RETURN TO HUB (`hub.return`) puts them back in the plaza; no auto-join bounce and no Match-to-Match requeue are needed. See [HUB_HOSTED_CASUAL](../architecture/HUB_HOSTED_CASUAL.md) §7. The table below is the reconciliation snapshot of the dedicated Match-server path.

| | State |
|---|---|
| **IMPLEMENTED** | One match per Match server (`MatchService.start` asserts single use, `MatchService.luau:740`). At `Closed` the Casual listing is removed; the staging push is `postMatch` with `options = { "returnHub" }` and `returnsAt = closedAt + 45 s` (`Staging.luau:94-101`, `StagingPublisher.luau:135-139`); after 45 s everyone left is teleported to the Hub with purpose `results`; `hub.return` does it manually (`MatchHandlers.luau:136-162, 382-388`). Ranked has `ranked.playAgain` (direct requeue, `MatchHandlers.luau:280-299`). Beginner offers only `nextBeginner` (a fresh public Beginner server). **Superseded 2026-10-14:** a Beginner server now runs round after round on the same server (`Match/MatchCycle`, a new matchId 20 s after a settled `Closed`); its post-match screen is "Nice haunting! Next match in…" and no `nextBeginner` push is sent. Casual `Closed` adds Play again (`casual.playAgain`, a Hub `autoJoin` hint). |
| **SPECIFIED** | [POST_MATCH_UX](../ux/POST_MATCH_UX.md) §5.1: Casual **Play again** (primary) goes straight to the next Current Game with the party; interim: return to the Hub and auto-press PLAY (FOLLOW-UP F-05). [HUB_UX](../ux/HUB_UX.md) §4.2 lists post-match Play again as a Current Game entry point. |
| **MISSING** | Any Casual requeue path from a Match server; any client post-match, staging or results UI (`ReturnOrRequeue` cue has no consumer); a client for `hub.return`. |

Stale: [MODES_AND_MATCH_FLOW](../architecture/MODES_AND_MATCH_FLOW.md) §2 ("Casual: back to Current Game or Hub") and [MATCH_STAGING](../architecture/MATCH_STAGING.md) §1 (`playAgain` listed among generic options) overstate runtime (C-19). Slice recommendation: Play again = return to the Hub with an **auto-join** intent so the Hub runs `casual.join` for the player (and party) on arrival without showing the Hub HUD; direct Match-to-Match requeue later ([NEXT_PLAYABLE_SLICE](NEXT_PLAYABLE_SLICE.md) §6).

**Related Beginner gap (blocker):** a public Beginner server also runs exactly one match. After `Closed` it never starts another, so a new player Roblox places in that server later has no match to join (C-20). The slice needs consecutive matches on Beginner servers ([NEXT_PLAYABLE_SLICE](NEXT_PLAYABLE_SLICE.md) §5).

## 12. Unclaimed reward rollovers

**Current behaviour (IMPLEMENTED):**

| Reward | At rollover | Code |
|---|---|---|
| Daily reward | No loss of progress: claim-next. A day without a claim simply is not claimed; the next claim pays the same next entry | `Meta/DailyRewards.luau:34-74` |
| Playtime milestones reached but unclaimed | **Lost** at the UTC day roll (`Seconds = 0`, `Claimed = {}`) | `Meta/PlaytimeRewards.luau:34-42` |
| Daily challenge completed but unclaimed | **Lost** at the daily roll; a later claim answers `notActive` | `Challenges/ChallengeService.luau:121-131, 200-222` |
| Weekly challenge completed but unclaimed | **Lost** at the Monday 00:00 UTC roll | same |
| Battle Pass tiers reached but unclaimed | **Lost** at season rollover (`ensureSeason` clears XP, Premium and both claim sets; old-season claims answer `wrongSeason`) | `Seasons/BattlePass.luau:82-93, 126-128` |
| Mastery milestones | **Unclaimable**: `claimMilestone` has no intent | `Meta/MonsterMastery.luau:70-97` |

Rolls run lazily (on the next match, claim or view after the boundary). Challenge progress and playtime seconds accumulate even while their flags are off.

**Recommended policy: "Earned is owned."** Anything a player has *earned* (a reached milestone, a completed challenge, a reached tier, a reached Mastery level) is never taken away by a clock.

- At the roll, before resetting, the server grants every reached-but-unclaimed reward under **its normal ledger key** (`playtime:<day>:<m>`, `challenge:<period>:<id>`, `bp:<season>:<tier>:free`, and the premium tier if owned), so a later manual claim is a no-op and nothing can pay twice. The next view shows "Collected for you".
- Grant only what was claimable when earned: progress made while a feature flag was off is not auto-granted.
- Mastery rewards are granted at settlement when the level is reached (no clock involved, and no claim route is needed).
- The Daily login reward keeps claim-next: it is a login gift, not something earned; a missed day is a delay, not a loss.
- Manual claims stay, in results and in the menus, as the satisfying ritual.

This is UX question Q-09 and risk R-04, still a **DECISION**. Recommendation: required before Playtime, Challenges or Mastery rewards are switched on for any external player, closed test included (tester trust is part of what the test measures). It is pure, headless-testable work in the three roll functions.

## 13. Audio and settings

**Persisted today (IMPLEMENTED, `src/shared/Input/ControlSettings.luau:6-54`):** Mouse/Gamepad/Touch sensitivity, GamepadDeadzone, CameraZoom, InvertY, CameraShake, ReducedCameraMotion, ReducedFlash, UIScale (0.8–1.4), MobileButtonSize, Subtitles, Haptics, **MasterVolume, MusicVolume, SfxVolume**. `sanitize` drops unknown keys and clamps values. `Profile.Settings` is an untyped bag.

**Gaps (MISSING):**

- No **UI**, **Ambience** or **Voice** volume (the LOCKED list in [CROSS_PLATFORM_REQUIREMENTS](../architecture/CROSS_PLATFORM_REQUIREMENTS.md) §7 is Master, Music, SFX, Voice/UI, Ambience; C-22).
- No UI **Reduced Motion** (only ReducedCameraMotion), yet the UX specs use Reduced Motion for reveals and stamps.
- The only save path is the `UpdateSettings` remote on the **match server** (`MatchService.luau:386-406`); no client calls it; there is no Hub or Beginner save path; the client always runs on defaults (C-23).
- `UpdateSettings` replaces the whole table, so future `Settings.Controls` rebinding overrides would be wiped (note for later).

**Minimum production set for the slice:** Master, Music, SFX, **UI**, **Ambience** volumes; ReducedCameraMotion, CameraShake, ReducedFlash, **ReducedMotion (UI)**, UIScale, Subtitles/cue text, MobileButtonSize, Haptics, sensitivities, InvertY, gamepad deadzone; Tips on/off and Compact results (F-04). **Voice** is deferred: there is no voice chat or character voice-over; monster vocal sounds play on SFX. A Voice slider appears only when VO or voice packs exist. Settings must save from the Hub, Beginner and Match places (F-16).

## 14. Coin earn rate vs content capacity

**Facts.** Simulated season Coins (56 days, `econ-1-baseline-candidate`): casual ≈ 7,900, regular ≈ 26,600 (≈ 3,300 a week), engaged/collector ≈ 49,600, grinder ≈ 100,800. At the assumed 2 producer-equivalents the lean plan leaves a multi-monster regular ≈ +30,700 Coins of surplus at the end of Season 1, a one-monster main ≈ +41,200, a collector ≈ +58,600 and a grinder ≈ +188,500 ([CONTENT_ECONOMY_SCENARIOS](../content/CONTENT_ECONOMY_SCENARIOS.md) §5). Capacity is the strongest lever; going to 3 producer-equivalents roughly halves a regular's surplus.

**What the live lever can and cannot do.** `economy.coinScale` (0.5–1.5) scales **match** Coins only. Match Coins are ≈ 46% of a regular's season Coins (base 31, placement 9, objective 6; [BALANCE_REPORT](../balance/BALANCE_REPORT.md)). Even the floor (0.5) removes only ≈ 23% of a regular's Coins, which still leaves a regular in surplus through Season 1 at 2 producer-equivalents. **Lowering the earn rate alone, within the existing lever, cannot close the gap.**

**In the next slice Coins have no sink at all**: no alternative attack exists and there is no Coin shop. Coins accumulate and are visible but unspendable. Copy must say so honestly ("Save Coins for attacks and style, coming soon"), never "Coins unlock attacks and style" as if they did today.

The decision framework, per-archetype analysis and the recommended next balance experiment are in §14a below. **No economy number changes here.**

### 14a. Decision framework

| Option | Casual | Regular | One-monster main | Collector | Grinder | Risk |
|---|---|---|---|---|---|---|
| **A. Lower earn rate** (match or Playtime Coins, Free-track Coin tiers) | Hurts most if it touches Daily or challenges (≈ 48% of a casual's Coins); first purchase slips | Helps a little; within the live lever ≤ 23% | Helps a little | Helps a little | Barely matters | Breaks "playing pays"; slows the first alternative attack (day 5 target) |
| **A2. Diminishing match Coins after a daily play budget** (XP and Mastery untouched) | Unaffected | Slight | Slight | Moderate | Large cut | Can read as a tax on long sessions; must be stated openly like Playtime's cap |
| **B. Higher prices** (High and Prestige toward band tops; Low stays cheap) | Unaffected if Low stays cheap | ≈ 6,000–10,000 more demand over EA→S1 | Helps on its own monster's items | Helps | Negligible | Items feel expensive; stays inside PLACEHOLDER bands |
| **C. More content** (capacity, sink-efficient kinds: Finishes, pumpkin skins, titles, signature poses) | More to want | Strongest lever | Account-wide items matter most | Their goal | Never enough (≈ 166,000 a season needed) | Production-bound; quality risk if rushed |
| **D. Surplus accepted as savings** | n/a | Acceptable only during the thin preseason, and only if said honestly | Acceptable | Acceptable (backlog is their goal) | **Accept** | "Nothing to buy" sentiment if it lasts |
| **E. Gifting later** (POST-EA, guardrails) | n/a | Social sink | Social sink | Social sink | Large sink that grows with the community | Alt-account Coin farming; policy review |
| **F. Combination** | **Recommended** | | | | | |

**Recommendation (F):** protect casual earning (no cut to Daily, challenges or the first hour's sources); accept surplus as savings for grinders and during the preseason, communicated honestly; price High and Prestige toward band tops; spend producer-days on sink-efficient content; consider A2 only if telemetry shows regular-cohort surplus is driven by long sessions; gifting post-EA. Re-express the red flag from "grinder unspent ≤ 20,000" (unreachable) to **"the P75 player's balance at season end ≤ one season's Coin drop"** and **"the regular cohort keeps a wishlist backlog through week 6"**.

**Next balance experiment (E-1), for the economy lane, before any Coin shop ships (not before the closed test, which has no sink):**

1. Calibrate capacity: build the four calibration items ([ASSET_PRODUCTION_BACKLOG](../content/ASSET_PRODUCTION_BACKLOG.md) §7) and record real producer-days. Capacity is the biggest unknown in every surplus number.
2. Replace the simulator's play-pattern guesses (matches per day, days per week, queue time between matches, lobby sizes) with closed-test telemetry ([CLOSED_TEST_TELEMETRY](CLOSED_TEST_TELEMETRY.md)).
3. Re-run the content model and the simulator for: baseline; `coinScale` 0.8; A2 at a 90-minute daily budget; band-top pricing for High/Prestige; and the combination of A2 + band tops.
4. Pick the variant that keeps the casual first purchase within the first week, the regular's first alternative attack inside the 3–10 day target, the regular backlog positive through week 6, and the P75 season-end balance under one season's drop.

## 15. Coins for Robux

**Product direction (recommendation, not implemented monetization): no Coin purchases with Robux, at least through Season 1.** The canonical question stays UNRESOLVED in [PRODUCT_BLUEPRINT](../PRODUCT_BLUEPRINT.md) §11 and [ECONOMY](../architecture/ECONOMY.md) §18 until the developer records it.

- Runtime: no Coin product exists; `PurchaseEntitlements` accepts only `battlePassPremium` and `cosmetics` kinds and rejects others; no products are configured, so no `ProcessReceipt` handler is bound.
- No existing doc implies Coins can be bought. [COIN_SINK_PLAN](../content/COIN_SINK_PLAN.md) §8 only lists guardrails "if it ever happens".
- **Clarification to add to the canonical rule:** Roblox Premium membership pays modest monthly Coins (150 a month, 100 welcome; PLACEHOLDER). That is a membership perk, not a Coin product, and attacks keep their Mastery gate, so it does not breach the rule; it should be named explicitly so it is not mistaken for one.

## 16. Robux shop at Early Access

**Recommendation: no Robux shop on day 1 unless the core free experience is complete.** Introduce the Premium pass and a small Robux Showcase with Season 1 ([COIN_SINK_PLAN](../content/COIN_SINK_PLAN.md) §8, [CONTENT_DECISION_LOG](../content/CONTENT_DECISION_LOG.md) §3). DECISION. Runtime: none exists; `query.hub.shop` reports `open = false` with no products.

## 17. Battle Pass at Early Access

**Recommendation: no Battle Pass at EA launch.** EA runs as a Preseason. **Season 1 starts only when every tier's content, its screens and its QA are production-ready** ([BATTLE_PASS_CONTENT_PLAN](../content/BATTLE_PASS_CONTENT_PLAN.md) §3). DECISION.

- Runtime: no season, no pass definition, flag off; Pass XP is banked only when a pass runs (`MatchService.luau:524-526`), so challenge claims in the slice pay Coins and XP only.
- Old EA assumptions to reconcile: [PRODUCT_BLUEPRINT](../PRODUCT_BLUEPRINT.md) §16 lists the Battle Pass among open EA systems; [ECONOMY](../architecture/ECONOMY.md) §8 and the balance report's pass targets assume a running season; [FTUE_AND_BEGINNER](../ux/FTUE_AND_BEGINNER.md) §6.1 and `GRAD-04` introduce the Pass after graduation; [HUB_UX](../ux/HUB_UX.md) §4.1 lists Pass in the menu; challenge cards show Pass XP chips ([REWARDS_UX](../ux/REWARDS_UX.md) §4). In the slice these are hidden, not faked (C-27).

## 18. Early Access scope

**The October 18–21, 2026 public EA target in [PROJECT_STATE.md](../../PROJECT_STATE.md) is not achievable at the project's own quality bar.** As of October 14: the Figma file is blank and no production GUI may be built before approval; the client has no UI; no Hub, Beginner or Router place exists; the tutorial is not hooked up; the objective pumpkin is a placeholder sphere; no audio is approved; persistence has not passed real-DataStore checks; no event reaches analytics. No new date is invented here; the milestones below are gated by criteria instead.

| | **Private dev / closed test milestone (CT-1)** | **Public Early Access milestone (EA-1)** |
|---|---|---|
| Where | The private RolaWorks dev experience; not discoverable; no monetization | A production experience (does not exist yet; creating and publishing it needs explicit approval) |
| Who | Testers the developer invites | The public |
| Gameplay | Keep the Pumpkin on Crooked Suburb; four monsters, starter attacks | Same, plus whatever CT-1 findings require |
| Flow | The full [NEXT_PLAYABLE_SLICE](NEXT_PLAYABLE_SLICE.md): Router → Beginner → FTUE → Beginner matches → Level 5 → graduation → Hub → Current Game → results → rewards → replay | Same, hardened |
| Progression | Levels, XP, Coins (no sink), Mastery (view only), Daily, Playtime, Challenges (if "earned is owned" ships) | Plus at least one Coin sink (early alternative attacks or a Coin shop with 2D items) and the Mastery M2–M4 2D rewards |
| Excluded | Shop, Battle Pass, Capture, Hoard, Customs, cosmetics catalog, public Ranked, Robux | Battle Pass (Preseason), Robux shop (unless core free experience complete), Capture, Hoard |
| Ranked | Portal visible, locked/resting; internal-only queue behind a flag for QA | DECISION: likely a Ranked preseason after EA population is known |
| Quality | [CLOSED_TEST_QA_PLAN](CLOSED_TEST_QA_PLAN.md) passed; telemetry flowing | CT-1 human findings fixed; real-device matrix; 16-player stress; moderation/report path; Roblox policy and maturity questionnaire reviewed; data and support copy |
| Prerequisite decisions | Testing-policy amendment (human testing before the full EA build; C-28), Beginner architecture (D-01), rollover policy | Monetization day-1 decisions, Ranked timing, content floor, EA date |

Halloween 2026 relevance is a seasonal hook only; the identity is year-round ([PROJECT_STATE.md](../../PROJECT_STATE.md) "Permanent identity"), so missing it costs a marketing beat, not the product.

## 19. Content production rule

**Canonical (LOCKED, [art-bible.md](../art/art-bible.md) §17):** final production-visible assets are Blender-authored meshes. Code-built geometry is only for greybox, collision, invisible bodies, markers, tests and temporary placeholders, and a code-built visible asset is a placeholder until the replacement check is recorded.

Audit against what exists:

| Asset | State | Ruling |
|---|---|---|
| Monster skins | Blender, imported for RolaWorks | Production |
| Crooked Suburb houses, heroes, ground, dressing, woods | Blender kit passes 1+2 | Production art; colliders are code-built (allowed) |
| Map assembly | DEV builder positions Blender assets | Allowed in principle ("code owns positioning"), but it lives in `dev/` and must become a production loader |
| **Objective pumpkin** | **Code-built orange ball** | **Placeholder. Must become a Blender hero asset before CT-1** (it is the game's icon and carries the Lit Fuse presentation) |
| Title cards, countdown | TEMP code | Placeholder until Figma |
| VFX (beacon, tether, Ink Snap, Hex Gust telegraph) | Code-driven effects | Allowed ("code drives VFX"); art review still applies |
| Hub, Beginner environments | Not started | Blender kit reuse + a few unique hero pieces ([ASSET_PRIORITY_SLICE](ASSET_PRIORITY_SLICE.md)) |

The content plans already respect the rule ([EARLY_ACCESS_CONTENT_SLICE](../content/EARLY_ACCESS_CONTENT_SLICE.md) §9). None of them lists the default objective pumpkin, which is the gap (C-29).

## 20. Crooked Suburb

First production map; not redesigned here. Status of the known items:

| Item | Class | Why |
|---|---|---|
| Production map loader (assembly is DEV in `dev/crooked-suburb/`) | **BLOCKER** | Production places cannot depend on DEV code |
| `MapCatalog` status `planned` → `live` | **BLOCKER** | With no `live` map, Current Game answers `unavailable` and Ranked commits fail `noPlayableMap` |
| Objective pumpkin asset (shared with every mode) | **BLOCKER** | §19 |
| Minimum audio (ambience, objective, Lit Fuse heat and burst, intro/outro beats, bell, UI) | **BLOCKER** | Lit Fuse's strong audio feedback is a LOCKED rule; intro/outro sound slots are empty |
| 16-client test (server and replication) | **BLOCKER** for a 16-player closed test | Only 4 clients tested |
| Device performance capture on a lower-end phone and a console | **BLOCKER** for mobile/console testers | Desktop Studio only so far; no quality tiers exist |
| Saturation of decor pumpkins and the hay mound under patch lanterns | **POLISH, high priority** | Competes with the reserved objective orange; re-check against the new objective asset |
| Terrace hides the bell tower's entrance stair from the plaza (front-step readability) | **POLISH, high priority** | Route readability |
| Drifting leaves (needs one small leaf sprite upload, shared with the Yard leaf pile) | POLISH | |
| Far ground plane | POLISH | |
| Pass-1 zero-thickness roof shells | POLISH | |
| Route use, chokepoints, spawn safety at 16, objective sightlines, fight density, FPS by device | **TELEMETRY** | |

## 21. What is undecided (developer decisions)

Ranked by how soon they block work. Recommendations are in the linked sections.

| # | Decision | Blocks | Recommendation |
|---|---|---|---|
| D-01 | Beginner architecture: Yard + consecutive matches in one Beginner place (current design) vs Beginner matches on reserved Match servers | Phase 1–2 | Keep the current design, add consecutive matches; spike the Yard/match isolation first ([NEXT_PLAYABLE_SLICE](NEXT_PLAYABLE_SLICE.md) §5) |
| D-02 | Amend the testing policy so a closed human test happens before the full EA build | CT-1 | Yes, scoped to CT-1 |
| D-03 | "Earned is owned" rollover policy (Q-09) | Enabling Playtime/Challenges for testers | Yes (§12) |
| D-04 | Lone new player fallback (Q-23): Beginner minimum and what a solo learner does | Phase 2 | Start at 2; after 90 s alone in the Yard, offer a Casual match with Beginner tips |
| D-05 | First monster pick before the Yard (Q-02) | Phase 2 | Pick first |
| D-06 | Beginner join-in-progress (Q-06) | Phase 2 | Yes, Casual rules |
| D-07 | Forced-drop challenges out of the universal Keep pool (Q-15) | Enabling Challenges | Yes (§5); implemented 2026-10-14 |
| D-08 | Display font (Q-22) with the testing policy constraint | Figma approval | Provisional internal pick, kid test in CT-1 |
| D-09 | LAST LIGHT for Capture overtime (+ Last Stand label) | Capture copy, not the slice | Yes (§9) |
| D-10 | Coins for Robux | Monetization, not the slice | No through Season 1 |
| D-11 | Robux shop at EA day 1 | EA-1 | No unless the free experience is complete |
| D-12 | Battle Pass at EA | EA-1 | No; Season 1 when production-ready |
| D-13 | Closed-test data carries to public EA? | CT-1 tester comms | No (the dev experience is a different universe; say so) |
| D-14 | Graduation reward (Q-07) | Figma P0-8 | One cosmetic title, if 2D content exists in time |
| D-15 | Cross-lane recommendation conflicts: rarity tiers, Coin shop rotation, Premium monthly cosmetic, group reward, Pass catch-up | Content and Figma components, not the slice | Content lane's newer recommendations ([CONTRADICTION_REGISTER](CONTRADICTION_REGISTER.md) C-53…C-57) |
| D-16 | EA-1 date | Public launch | Set only after CT-1 exits |

## 22. What can wait (not in the next slice)

Shop and cosmetics catalog; Battle Pass and seasons; Capture and Hoard runtime; Customs UI; Leaderboards UI; public Ranked; alternative attacks and Attack Trials; Eyelights, Finishes, emotes, victory poses; Premium and group rewards; promo codes; cross-server party invites; Hub Wardrobe, Practice Pen, Hall of Haunts and Night Fare Stop as physical destinations; the 8/12/20+ monster rail layouts; Mastery Stars; gifting.
