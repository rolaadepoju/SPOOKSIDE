# Implementation handoff

> **Updated 2026-10-14:** public Casual now runs inside the Hub server. PLAY joins that server's own round and never travels: no "Finding server", "Teleporting", travel card or auto-join on arrival for Casual; Play again is **Play next** (the next same-server round) and Back to Hub stays on the same server. Travel states here still apply to Ranked and Custom. Canonical: [HUB_HOSTED_CASUAL](../architecture/HUB_HOSTED_CASUAL.md).


What the next sessions build, in what order, what each piece depends on, and how to tell it is done. Back to [UX_SPEC_INDEX](UX_SPEC_INDEX.md).

## 1. Read this first

- **Figma gate (LOCKED, [FIGMA_UX_MAP](FIGMA_UX_MAP.md)):** no final production GUI is built in Studio before its screen is approved in Figma. Before approval, code may build **data contracts, view models and state machines only**. This handoff therefore splits client work into **C-pre** (allowed now, pure and headless-testable) and **C-post** (visual screens, after approval).
- **Do not change** the areas the local integration lane owns (persistence, SettlementRelay, economy, MatchService, ProfileSystem, Hub/Beginner runtime state, playtime rewards, post-match routing) from a UX task. The UX needs from those areas are the **follow-ups** in §3, for that lane to schedule.
- **Reality check on the Early Access date.** [PROJECT_STATE.md](../../PROJECT_STATE.md) targets EA around **October 18–21, 2026**; this spec is dated October 13 and the Figma file was blank on October 11. The full spec is weeks of design and build. If the date holds, only the **EA critical path** below is realistic, and even that is tight for one developer. Recommended EA slice (decision Q-20, the developer's call):
  1. Match HUD (Keep) with touch layout, Monster + Attack Select, post-match results: required to play at all.
  2. A minimal Hub (PLAY / Current Game, Settings, Daily) **or** no Hub at EA (Router → match), depending on whether the Hub environment exists.
  3. FTUE as **in-match tips + a controls card** if the Yard (Blender space + F-01/F-11) cannot be built in time; the full Yard follows in the first post-EA update.
  4. Ranked, Battle Pass, Customs, Shop, Locker cosmetics: post-EA, shown as "resting"/hidden by flags.

## 2. Task order

Tracks: **D** decision · **A** Figma design · **B** runtime follow-up (other lanes, §3) · **C-pre** pure client/shared logic (now) · **C-post** visual client (after Figma approval) · **V** verification. ★ = EA critical path.

| # | Task | Depends on | Deliverable | Acceptance criteria |
|---|---|---|---|---|
| ★1 | **D: launch slice and blocking decisions** | n/a | Decisions recorded in [DECISION_LOG](../decisions/DECISION_LOG.md): Q-20 (slice), Q-02 (first pick), Q-06 (Beginner JIP), Q-09 (auto-grant), Q-15 (forced drops), Q-23 (Beginner population), Q-24 (Ranked at EA) | Each decision has an owner and a date; the affected spec sections are updated or marked |
| ★2 | **A: Foundations** (page 01) | 1 | Variables (primitives, semantic Default/Ranked), text styles per platform, spacing, grids, shape, motion tokens, safe-area templates, glyph sets | Every token in [MIDNIGHT_PAPER_AND_INK](MIDNIGHT_PAPER_AND_INK.md) §2–6, §9, §12, §14 exists; contrast table re-checked; display font chosen after the readability test (Q-22) |
| ★3 | **A: Core components** (page 02) | 2 | Buttons, cards (monster, attack), progress, chips, nav, modal, toast, note, score row, glyphs, skeletons | Every component has size, state ([MIDNIGHT_PAPER_AND_INK](MIDNIGHT_PAPER_AND_INK.md) §8) and platform variants; focus visual on every interactive component |
| ★4 | **C-pre: client UI foundations** | n/a | Pure modules with specs (suggested home `src/shared/UX/` next to `ResultsViews`): platform class from screen size + ten-foot flag; last-input mode; server-deadline countdown formatting; staging stage → screen ID router ([[MATCH_STAGING]] stages to `LS`/`JIP`/`PM` IDs); focus-graph validator (every screen declares initial focus and back target) | Headless specs cover every branch; no engine globals beyond what the test harness stubs; `stylua`, `selene`, the specs and the type check pass |
| ★5 | **A: Match HUD: Keep** (page 21) incl. touch layout | 3 | D/P/Ps/T/C frames, touch cluster at three sizes | Centre 60% × 60% free; heat only on the pumpkin; 44 pt minimum targets; objective colour reserved |
| ★6 | **C-post: Match HUD** | 5, approval | Production HUD in `src/client` | Studio MCP playtest on desktop and emulated phone; real-phone check before EA; glyphs swap with input; Reduced Flash honoured |
| ★7 | **A: Monster + Attack Select** (page 05) | 3 | `LS-01`…`LS-06`, quick and first-pick variants, rail at 4/8/12/20+ | All attack states (8) designed; no numbers on attack cards; phone READY in the thumb zone |
| ★8 | **B: F-06 ready signal; F-07 save loadout** | 1 | Runtime intents | All-ready shortens, never extends, the timer; a saved loadout is used at lock and in quick loadout |
| ★9 | **C-post: Monster + Attack Select** | 7, 8, approval | Picker in match loadout and JIP | Timer from the server deadline; invalid picks fall back; Studio test with 2+ clients that lock and the safe default |
| ★10 | **A: Post-match** (page 24) | 3 | Top 3, scoreboard (16 rows on P/Ps), rewards full/compact, decisions per match type | 16 rows fit 640×360 without horizontal scroll; withheld and Custom panels designed |
| ★11 | **B: wire `UX/ResultsViews` and `SequenceRegistry` (seam "Not yet")**; F-05 Casual Play Again | 1 | Results view models published to clients | Each client receives Top 3, scoreboard and reward lines from the frozen result; Play Again lands in the next loadout |
| ★12 | **C-post: Post-match** | 10, 11, approval | Results screens | Skipping never loses anything (rewards already saved); auto-return countdown matches `returnsAt` |
| 13 | **A: Hub HUD + Current Game** (pages 03–04) | 3, Q-14 blockout | HUD, menu (rail/PocketBook/TabBar), Next Up, `CG-*`, `JIP-*`, arrivals | PLAY reachable in one input on all three platforms; no arrival modal except the two in [HUB_UX](HUB_UX.md) §6 |
| 14 | **C-pre: Next Up picker** | 4 | Pure `NextUp.pick(hubView)` per [HUB_UX](HUB_UX.md) §5 | Spec per priority; a spec asserting the picker never returns Shop/Premium/Pass-purchase cards |
| 15 | **B: F-21 view-model additions, F-16 settings on Hub, F-17 Hub interaction rules, F-20 party heads-up** | 1 | Runtime | `query.hub` exposes rejoin and bonus-week fields; Settings save works in the Hub; no player knockback in the plaza |
| 16 | **C-post: Hub HUD + Current Game** | 13–15, approval | Hub UI | Studio: 16 clients in a Hub (or the closest multi-client test available), Gate board matches `currentGame`; failure codes shown per [HUB_UX](HUB_UX.md) §7.5 |
| 17 | **A: FTUE + Yard + Beginner** (page 06) and a Blender Yard blockout | 3, Q-02 | Lesson frames, prompt system, `BEG-*`, Yard layout | Every lesson has trigger, success, cue, fallback L0–L4 designed per platform |
| 18 | **B: F-01, F-02, F-03, F-10, F-11, F-19** | 1 | Tutorial events per attack, pre-credit, seen-flags, intro signal, Yard runtime, Beginner next-match behaviour | All four monsters can finish the tutorial; Yard objects are personal; unfinished learners are not rostered |
| 19 | **C-pre: prompt fallback ladder** | 4 | Pure ladder state machine (active-time timers, wrong-input acceleration, L0–L4) | Specs for each transition and for "menu open pauses timers" |
| 20 | **C-post: FTUE + tips** | 17–19, approval | Yard prompts, lesson lanterns, `TIP-*` | Studio: a fresh test profile completes the Yard on keyboard, emulated touch and gamepad; a returning profile sees no lessons; tips respect caps |
| 21 | **A: Graduation** (page 07); **B: F-12, F-13, F-18** | 17 | Storyboards and runtime hand-off details | First-time ≤ 12 s, skippable after 2 s; interrupted variant ≤ 5 s |
| 22 | **C-post: Graduation** | 21, approval | Sequence | Studio: Level 4 test profile reaches Level 5 mid-match, finishes the match, graduates in the Hub; reconnect replays the short variant; `graduation.complete` sent once |
| 23 | **A: Errors and loading** (page 28) | 3 | `ERR-*`, `LD-*` | Every `ErrorCodes` value has a designed home ([ERROR_STATES_UX](ERROR_STATES_UX.md) §5) |
| 24 | **A + C: Rewards** (pages 09–15); **B: F-08, F-14** | 3, Q-09 | Daily, Playtime, Challenges, Pass, Premium, group | No "streak" wording; Playtime stops at its last milestone with no "keep playing" copy; Premium never appears outside Perks |
| 25 | **A + C: Locker and Mastery** (pages 08, 12); **B: F-22** | 3, 8 | Locker categories, previews, shrine | Hidden empty categories; no stats on Mastery; unlock spends via one server call |
| 26 | **A + C: Ranked** (page 16); **B: F-09** | 3, Q-24 | Portal, queue, results beats | No join-in-progress path exists; excused teleport copy says "not penalized" |
| 27 | **A + C: Customs, Party, Profile, Leaderboards, Settings, Help** (pages 17–20, 25) | 3 | Screens | Custom no-progress copy on create, lobby and results |
| 28 | **B: F-15 UX analytics intake; F-23 kick copy** | approval of [UX_ANALYTICS_PLAN](UX_ANALYTICS_PLAN.md) | Events | Client UX events are schema-checked, rate-limited and never read by reward code |
| 29 | **V: device pass** | each C-post | [RESPONSIVE_INPUT_MATRIX](RESPONSIVE_INPUT_MATRIX.md) §7 devices | Every implemented screen checked on a real phone, a TV with a controller and a small laptop; issues filed before EA |

## 3. Runtime follow-ups (not made in this lane)

Owner lanes: **Gameplay** (simulation, tutorial events), **Runtime** (local integration: MatchService, platform intents, Hub/Beginner runtime), **Profile** (schema-adjacent storage of flags), **Content**.

| ID | Follow-up | Why (spec) | Owner | Acceptance |
|---|---|---|---|---|
| F-01 | Per-attack tutorial success for the `attack` stage (Phase Glide has no hit) | [FTUE_AND_BEGINNER](FTUE_AND_BEGINNER.md) §4.7, D-05 | Gameplay | Each starter attack can complete the stage in the Yard |
| F-02 | Pre-credit actions performed before their stage (acceleration) | [FTUE_AND_BEGINNER](FTUE_AND_BEGINNER.md) §3.4, D-07 | Gameplay | A dash done on the path completes the dash lesson on arrival |
| F-03 | Persisted one-time UX flags (tips seen counts, intro beats, Ranked open, season intro, last-week toast), e.g. prefixed keys in `Tutorial.Steps` or a new profile domain via migration | [FTUE_AND_BEGINNER](FTUE_AND_BEGINNER.md) §5.1 and §6.4; [HUB_UX](HUB_UX.md) §6; [RANKED_UX](RANKED_UX.md) | Profile + Runtime | Flags survive rejoin; storage is capped |
| F-04 | `ControlSettings` keys: gameplay tips, compact results, Voice/UI volume, Ambience volume (D-15) | [HUB_UX](HUB_UX.md) §11 | Runtime | `sanitize` covers the new keys with specs |
| F-05 | Casual **Play Again** from the match server straight to the next Current Game (party preserved) | [POST_MATCH_UX](POST_MATCH_UX.md) §5.1, D-09 | Runtime | No Hub visit between matches when Play again is chosen |
| F-06 | Ready signal remote + `Staging.loadoutDeadline` in MatchService | [HUB_UX](HUB_UX.md) §7.2 | Runtime | Timer shortens when all present players are ready; never extends |
| F-07 | Save monster/attack/skin outside a match (Yard first pick, Locker) | [FTUE_AND_BEGINNER](FTUE_AND_BEGINNER.md) §4.0, [LOCKER_AND_MASTERY_UX](LOCKER_AND_MASTERY_UX.md) §2.4 | Runtime | Saved loadout validated by `Loadout` and used at the next lock |
| F-08 | Mastery milestone rewards: a claim intent or auto-grant at settlement | [LOCKER_AND_MASTERY_UX](LOCKER_AND_MASTERY_UX.md) §5.3 | Runtime | No Mastery reward can be stranded |
| F-09 | Tutorial skip intent for `TutorialFlow.canSkip` players | [RANKED_UX](RANKED_UX.md) §3.1, R-01 | Runtime | Returning players can clear the Ranked tutorial requirement; first-timers cannot |
| F-10 | Signal for the client-only `IntroSeen` beat | [FTUE_AND_BEGINNER](FTUE_AND_BEGINNER.md) §4.0 | Runtime | Completes `intro` only; cannot complete other stages |
| F-11 | Yard runtime: personal practice objects, no player knockback in the Yard, unfinished learners not rostered into the Beginner match, Yard stations as map data | [FTUE_AND_BEGINNER](FTUE_AND_BEGINNER.md) §4 | Runtime + Content | Two learners cannot affect each other; the match never rosters a learner mid-Yard |
| F-12 | ~5 s grace before a between-match Level 5 graduation teleport | [FTUE_AND_BEGINNER](FTUE_AND_BEGINNER.md) §7.4 | Runtime | The claim reveal finishes before travel |
| F-13 | Graduation reward grant (after Q-07) | [FTUE_AND_BEGINNER](FTUE_AND_BEGINNER.md) §7.3 | Runtime + Content | Granted once; shown in `GRAD-03` |
| F-14 | Auto-grant reached time-limited rewards (after Q-09) | [REWARDS_UX](REWARDS_UX.md), D-11 | Runtime | `ux_reward_lost` drops to zero for that source |
| F-15 | UX analytics intake | [UX_ANALYTICS_PLAN](UX_ANALYTICS_PLAN.md) §5 | Runtime | Events validated by the shared contract |
| F-16 | Settings saving on Hub and Beginner places (verify the settings remote is served there) | [HUB_UX](HUB_UX.md) §11 | Runtime | Settings change and persist from the Hub |
| F-17 | Hub interaction rules: no plaza knockback, attack show-off, Practice Pen | [HUB_UX](HUB_UX.md) §2.3, Q-19 | Runtime + Gameplay | No player can move another player in the plaza |
| F-18 | The Hub's graduation push says whether this arrival is the graduation teleport | [FTUE_AND_BEGINNER](FTUE_AND_BEGINNER.md) §7.4 | Runtime | Full sequence only on the first-time arrival |
| F-19 | Beginner next-match behaviour (consecutive matches and/or join-in-progress, Q-06) behind one "Play again" | [FTUE_AND_BEGINNER](FTUE_AND_BEGINNER.md) §6.3, D-10 | Runtime | One button; the server picks the faster option |
| F-20 | 3 s party heads-up with **Leave party** before leader-started travel | [HUB_UX](HUB_UX.md) §7.4 | Runtime | Members can opt out before travel |
| F-21 | `query.hub` / results view-model additions: Casual rejoin target and time left, active Pass XP modifier (bonus week), personal-best flags | [HUB_UX](HUB_UX.md) §5, [REWARDS_UX](REWARDS_UX.md) §5.4, [POST_MATCH_UX](POST_MATCH_UX.md) §4.2 | Runtime | Fields present and versioned (`version` bump only if changed/removed) |
| F-22 | Localized qualitative attack tags in `AttackCatalog` (e.g. "Heavy hit", "Ignores light hits") | [LOCKER_AND_MASTERY_UX](LOCKER_AND_MASTERY_UX.md) §2.4 | Gameplay + Content | Tags never show numbers |
| F-23 | Kick messages in player language with a short support ref instead of the raw reason | [ERROR_STATES_UX](ERROR_STATES_UX.md) `ERR-02`, `ERR-23` | Runtime | No internal reason string reaches players |

## 4. Client structure guidance

- Screens consume **view models** built from server data and send **intents** (LOCKED, [FIGMA_UX_MAP](FIGMA_UX_MAP.md) §4). Keep each screen's state machine pure and testable; the engine side only renders and forwards input.
- Follow the two-phase bootstrap: one controller per UI area in `src/client/Controllers/` with `init` (wiring, no yields) and `start` (loops).
- Every screen module declares: its ID(s), initial focus, back target, the intents it can send and the codes it handles. A shared validator spec (task 4) fails if a screen omits any of them.
- Copy comes from keys ([COPY_DECK](COPY_DECK.md)), never inline strings.
- Countdowns use server deadlines; nothing computes eligibility, rewards or progress client-side.

## 5. Definition of done for any screen

- [ ] Approved Figma frames for D, P and C (plus check frames where required).
- [ ] Every state in its spec table implemented, including refusal and loading states.
- [ ] Works with mouse/keyboard, touch and gamepad with no input missing ([RESPONSIVE_INPUT_MATRIX](RESPONSIVE_INPUT_MATRIX.md)).
- [ ] Focus: initial focus, order, back target; nothing hover-only.
- [ ] Text within platform minimums at UI Scale 80% and 140%; +35% localization length fits.
- [ ] Reduced Motion and Reduced Flash honoured.
- [ ] No backend vocabulary in any string ([ERROR_STATES_UX](ERROR_STATES_UX.md) §1).
- [ ] Verified in Studio through the MCP (state the client count used); real-device checks scheduled per §2 task 29. Never claimed as device-verified without a device.
- [ ] `stylua --check src tests`, `selene src tests`, the headless specs and the type check pass.
