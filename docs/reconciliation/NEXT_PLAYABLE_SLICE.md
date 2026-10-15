# Next playable slice: First Haunt to Spookside

The next production milestone, defined as one end-to-end loop a new player can play on PC, phone and console. It is the content of the private closed test (CT-1, [CANONICAL_STATE](CANONICAL_STATE.md) §18). Runtime facts are from `2bd7ab8`; build order is in [IMPLEMENTATION_HANDOFF](IMPLEMENTATION_HANDOFF.md).

> **Updated 2026-10-14:** public Casual runs in the Hub server (no teleport). See [HUB_HOSTED_CASUAL](../architecture/HUB_HOSTED_CASUAL.md). The Hub → Match travel steps in §6 no longer apply to the Current Game.

## 1. The loop

```
NEW PLAYER
 → Router (profile readiness)
 → Beginner place "First Haunt" (admission)
 → FTUE in the Yard: reveal → first monster pick → move/jump/dash → grab/throw
     → monster attack demonstration → hold to score → Lit Fuse → snatch drill
 → first real Beginner match (official Casual rules, Levels 1–4 only)
 → results → rewards → Play again → more Beginner matches
 → Level 5 reached (graduation pending, never mid-match)
 → that match finishes → results → graduation travel
 → Main Hub (minimum shell): graduation sequence
 → Current Game → Monster + Attack select → Ready → lock → transition
 → Crooked Suburb intro → match → outro → Top 3 → scoreboard → rewards
 → Play again (next Current Game) or Hub
```

## 2. Done means

1. A fresh account on the private dev experience goes from first join to a second Hub Current Game match with **no developer intervention**, on PC, a real phone and a console (or a gamepad on PC where a console is not available; stated in the report).
2. Every screen on the path is a Figma-approved screen (no TEMP UI on the path, except anything explicitly labelled TEMP and accepted by the developer).
3. Every visible 3D asset on the path is Blender-authored, including the objective pumpkin.
4. Progress survives leaving and rejoining at every state in §7 (real DataStore, the local lane's gate).
5. 8 concurrent clients play a full Current Game match without errors; 16 where practical ([CLOSED_TEST_QA_PLAN](CLOSED_TEST_QA_PLAN.md)).
6. The closed-test telemetry package reaches a destination outside the server ([CLOSED_TEST_TELEMETRY](CLOSED_TEST_TELEMETRY.md)).

## 3. Out of scope (must not appear as working systems)

Full Shop, Battle Pass, Capture, Hoard, Customs, cosmetics catalog, public Ranked queue, Leaderboards UI, Premium and group rewards, promo codes, alternative attacks, Attack Trials, Robux products. Rule: **nothing on screen pretends to be a working system.** A system that is not in the slice is either absent or shown as an honest, non-interactive "coming" state ([HUB_MINIMUM_SLICE](HUB_MINIMUM_SLICE.md) §4).

## 4. Configuration for the slice

| Setting | Slice value | Today | Why |
|---|---|---|---|
| `PlaceConfig` Router, Beginner, Hub, Match | Real dev-experience place ids | Set: the four private dev places of GameId 10770745836 (2026-10-14) | The local lane is creating the private RolaWorks dev places; never guessed in code |
| `MapCatalog.crooked_suburb.status` | `live` (after the production loader) | `planned`; the private dev universe offers it through `PlaceConfig` `matchMaps` (code-side, `MatchMapRules`) | Production stays strict until the map is approved |
| `dailyRewards`, `playtimeRewards`, `challenges` | **on** for CT-1 only if the "earned is owned" rollover policy ships ([CANONICAL_STATE](CANONICAL_STATE.md) §12); otherwise `dailyRewards` on, the other two off | all off | Tester trust |
| `battlePass`, `premiumRewards`, `groupRewards`, `promoRewards`, `attackTrials` | off | off | Out of scope |
| Ranked (`rankedDisabled` / mode flag) | Portal visible; queue disabled for testers; enabled for internal QA accounts only | Queue exists; unreachable because the tutorial never completes | Ranked is not public in the slice |
| Customs | off (hidden) | Exists; the Match server cannot read host options (open seam) | Out of scope |
| `joinInProgress` | on | on | Fresh and JIP flows are both in the slice |
| `casual.joinCutoffSeconds` | Derived from the participation threshold (§6.2) | 30 | C-59 |
| Economy levers | defaults (scale 1) | defaults | No economy change in the slice |

## 5. Beginner: what has to change

**Decision D-01 (recommendation: keep the implemented design).** First Haunt stays one public Beginner place that runs the Yard and the Beginner match, with `BeginnerRuntime` observing the local match phase as built. The alternative (Beginner matches on reserved Match servers through a Beginner-only Current Game) would reuse the Casual pipeline but adds a teleport between the Yard and every match for brand-new players, the most fragile moment of the session. Spike first (Phase 1): can one simulation keep Yard learners fully isolated from a live Keep match in the same place? If the spike fails, switch to the reserved-server option; the rest of this slice does not change.

Required changes, all MISSING today:

1. **Consecutive matches on a Beginner server.** Today `MatchService.start` runs once and `Closed` is terminal (`MatchService.luau:740`, `MatchLifecycle.luau:158-160`), so a public Beginner server is dead after one match while Roblox can still place new players in it (C-20). The Beginner server must reset to `Waiting` after `Closed` and the choice window. `beginner.next` stays as the party/fresh-server option. (Customs "Back to lobby" needs the same reset later.)
2. **Tutorial hooks.** Nothing calls `TutorialFlow.record` (C-12). Server events for `IntroSeen` (client beat, F-10), `Moved`, `Jumped`, `Dashed`, `Grabbed`, `Thrown`, `AttackDemonstrated` (renamed from `AttackHit`, [BEGINNER_PRODUCTION_BRIEF](BEGINNER_PRODUCTION_BRIEF.md) §5), `PossessionSeconds`, `LitFuseSeen`, `PracticeFinished`. Pre-credit (F-02) is P1.
3. **Yard runtime (F-11):** personal practice objects; no player-to-player knockback in the Yard; learners still in the Yard are never rostered into the Beginner match; Yard stations are map data.
4. **First pick saves the loadout outside a match (F-07).**
5. **Lone new player (D-04):** Beginner matches start at 2 players (current `minPlayers`). Recommendation: after 90 s alone in the Yard free play, show "Nobody else is here yet" with one option, **Play with everyone**, which sends the learner to a Casual Current Game with Beginner tips. That needs a narrow routing exception for Levels 1–4 into Casual (runtime lane, after the routing verification). For CT-1, scheduled sessions make this rare; it is required before EA-1.
6. **Rules:** Beginner matches use the **same** Keep the Pumpkin rules and numbers as Casual (C-48). "Beginner-friendly" comes from protected lobbies, the Yard and in-match tips, so players never relearn numbers after graduation. Revisit only with telemetry.
7. **Beginner join-in-progress (D-06):** yes, with the Casual JIP flow and the derived cut-off (§6.2).

## 6. Current Game flow (Hub → match → next action)

> **Stale (2026-10-14):** public Casual no longer travels. PLAY joins this Hub server's own round: no `CasualStore` plan or reservation, no `TeleportCoordinator` hop, no `LD-02` travel card or `CG-12` arriving. Play again is PLAY NEXT (`casual.playAgain`), which queues the next round on the same server; no auto-join bounce and no extra teleport. See [HUB_HOSTED_CASUAL](../architecture/HUB_HOSTED_CASUAL.md) §4–7. The match steps (loadout through rewards) and Keep the Pumpkin rules below are unchanged.

Status per step: **I** implemented, **S** specified only, **M** missing.

### 6.1 Fresh match

| # | Step | Server | Client | Status |
|---|---|---|---|---|
| 1 | PLAY (HUD, or walking into the Gate past the 1 s cancel window) | `casual.join` → `CasualStore.plan` (seat hold) or create (reserve) | `CG-10` Joining | I server · M client |
| 2 | Travel | `TeleportCoordinator` with retries | `LD-02` travel card | I (Studio-unverified) · M client |
| 3 | Arrive | `MatchAdmission` admits; `Waiting` (no timer; Loadout starts at ≥ 2 players) | `CG-12` arriving; "Waiting for players 3/16" | I · M client |
| 4 | Monster + Attack select | `Loadout` 20 s; `RequestLoadout` validated; starter attack only | `LS-01` with server timer, Ready and ready count | I server · **M ready signal (F-06)** · M client |
| 5 | Ready | All present players ready → timer shrinks to a short grace (`Staging.loadoutDeadline`, never extends) | Ready stamp | S (policy exists, unused) |
| 6 | Lock | `Locked` 1 s; last valid pick or safe default | `LS-05` | I · M client |
| 7 | Transition | `Loading` 4 s, start spawns assigned | loading transition | I · M client |
| 8 | Crooked Suburb intro | `Intro` 8 s; authored 5.6 s intro; late loaders join part-way | `MapPresentation` | I, STUDIO-VERIFIED · title cards TEMP |
| 9 | Countdown | `Countdown` 3 s | 3-2-1, GO at `Live` | I · countdown card TEMP |
| 10 | Match | `Live` 240 s, timer-based (2026-10-14): no score cap; when time runs out the highest score wins | Keep HUD | I server · **M HUD** |
| 11 | End | `Ending` 1 s: result frozen, settlement on its own thread | `TIME!` stamp (Keep always ends on the timer) | I · M stamp |
| 12 | Outro | `Outro` 5 s; authored 4.2 s | `MapPresentation` | I, STUDIO-VERIFIED |
| 13 | Top 3 | `Podium` 7 s | `PM-10` podium (`UX/ResultsViews.topThree`) | I view model · **M wiring and client** |
| 14 | Scoreboard | `Scoreboard` 6 s | `PM-20` | I view model · M |
| 15 | Rewards | `Rewards` 8 s, holds ≤ 30 s only while settlement is unfinished | `PM-30` full or compact | I view model · M |
| 16 | Next action | `Closed` → `postMatch`, 45 s window, then auto-return to the Hub | `PM-40`: **Play again** (primary), Back to Hub | Back to Hub I · **Play again M** |

**Play again for the slice:** the Match server returns the player to the Hub with purpose `results` and an **auto-join** flag; on arrival the Hub runs `casual.join` for the player (and, for a party leader, the party) before the HUD deals in, so the player sees `LD-04` → `CG-10` → `LD-02` without stopping in the plaza. It reuses the Hub's own Current Game selection and costs one extra teleport. Direct Match-to-Match requeue (F-05 as originally specified) is a later optimization.

### 6.2 Casual join-in-progress

| # | Step | Server | Client | Status |
|---|---|---|---|---|
| 1 | PLAY on `CG-03` | Hub selection marks the plan `inProgress` (`Live`, policy open, before the cut-off) | `CG-10` | I · M client |
| 2 | Travel | as above | `LD-02` | I · M |
| 3 | Quick selection | Saved or default loadout resolved at once; may change once; staging `quickLoadout` 8 s | `JIP-01`: **Jump in as {monster}** / **Change** | I server · M client |
| 4 | No shared intro interruption | Joiners get `JoinTransition` + `JoinInProgressOverlay` cues; the intro is never replayed for anyone | personal transition only | I cues (logged only) · **M client** |
| 5 | Safe spawn | `SpawnResolver.pickSafe`: farthest from every actor and the pumpkin (protect radius 18) | `JIP-02` ink wipe | I · **spawn protection M** (2 s, ends on attack, dash or grab; TUNABLE) |
| 6 | Personal "match already in progress" state | n/a | `JIP-03` 3 s banner: map, mode, `Match in progress · 2:10 left`, leader's score (no target) | M |
| 7 | Reward proration | Base XP/Coins × share of `Live` played; placement and objective not prorated; **absent** below max(min(30 s, match), 0.35 × match) played | `PM-35` withheld reason when absent | I |

**Cut-off fix (C-59):** the Hub admits joiners until 30 s of `Live` remain, but a 240 s match needs 84 s of play to count. Recommendation: close Casual join-in-progress when the remaining `Live` time is below the participation threshold (0.35 × the match's `Live` length, 84 s today), so "if we let you in, you can earn". (An earlier version added a `JIP-01` line, `Late join: this one may end soon.`, when the leader passed 75% of the score target. Dropped 2026-10-14: Keep is timer-based and never ends early on score.) A LiveConfig change plus a small selection rule; no economy number changes.

## 7. First session: production state flow

`Runtime` column: what exists today. Reconnect means the player leaves (or crashes) in that state and joins again.

| # | State | Entry | Player sees | Action | Exit | Failure | Reconnect | Runtime |
|---|---|---|---|---|---|---|---|---|
| S1 | **Router: profile readiness** | Joins the experience | `LD-01` loading card (blinking carved eyes, one flavour line) | None | Profile ready → S2 | Load fails after retries: kicked with a plain message and short code (`ERR-02`); another server still holds the lease: keeps waiting while it hands over, `Still lighting the lanterns…` after 20 s | Same path | `ArrivalRouter` answers `wait` until ready (I); kick copy F-23 (M); UI M |
| S2 | **Routing** | Profile ready | `LD-01` continues | None | Level 1–4 not graduated → S3; Level 5+ → Hub (pending graduation → S17 short variant) | Teleport fails: retry per `TeleportPolicy`, then `Couldn't reach First Haunt. Try again?` | Same | `PlayerRouting.onJoin` (I, inert until `PlaceConfig`) |
| S3 | **Beginner admission** | Arrival on a Beginner server | Porch spawn | None | Tutorial incomplete → S4 (or the first unfinished stage); complete → `BEG-05` → S10 | Level 5+ or graduated arrival → sent to the Hub at once | Resume at the first unfinished stage, at its station | `admitToBeginner`, re-entry prevention (I) |
| S4 | **First-spawn reveal** `FTUE-01` | First arrival, `intro` not done | ≤ 6 s: moon over the woods → First Haunt's lanterns ignite → down to the Yard porch | Any input skips after 1 s | Ends or skipped → `IntroSeen` → S5 | Map not streamed within 8 s: cut straight to S5 | Not replayed once `intro` is recorded | M (sequence, F-10 signal) |
| S5 | **First monster pick** `FTUE-02` | No saved monster | Four tarot cards; focus plays pose + 1 s attack loop; name, title, one-line role | Focus, **Pick** | Saved as loadout → monster steps onto the porch → S6 | 60 s idle: the focused card is picked | Before picking: S5 again (no reveal) | M (F-07, UI) |
| S6 | **Contextual movement** (movement, jump, dash) | Control given | Prompt note (≤ 5 words + glyph), world cue, lesson lanterns | Walk the lantern path, hop the fence, dash the leaf pile | Each server event completes its stage | Fallback ladder L1 (8 s) … L4 (60 s idle: "Need a hand?") | Resume at the stage's station | `TutorialFlow` stages (I); hooks M; Yard M |
| S7 | **Grab and throw** | `dash` done | Practice pumpkin on the stump; wheelbarrow target | Grab, throw (quick or charged) | `Grabbed`, `Thrown` | Ladder; L3 the pumpkin rolls to the player | Same | M |
| S8 | **Attack demonstration** | `throw` done | Scarecrow station set up for the player's monster | Use the monster attack | `AttackDemonstrated` (per-monster contract, fallback on the second completed use) | Ladder; L3 scarecrows shuffle closer (Ghost: broom slows) | Same | M (contract in [BEGINNER_PRODUCTION_BRIEF](BEGINNER_PRODUCTION_BRIEF.md) §5) |
| S9 | **Pumpkin introduction** (hold to score, Lit Fuse, snatch) | `attack` done | The real score element (practice variant); heat on the pumpkin only; snatch scarecrow | Hold 5 s; keep holding to the burst; snatch the loose pumpkin | `PossessionSeconds` ×5, `LitFuseSeen`, `PracticeFinished` → `Tutorial.Completed` | Early throw → `Hold it until it pops`; missed snatch → faster retry, then the pumpkin rolls closer | Same | M |
| S10 | **Match Gate** `FTUE-20` | Tutorial complete | Gate opens; PLAY appears with the gate status: `Match starting` / `In progress · 2:10 left` / `Next match in 0:40` | Walk through or PLAY | Joins the Beginner match: fresh → S11; in progress → JIP flow (§6.2) | No match (alone): Yard free play `BEG-03` with a countdown; after 90 s alone, the lone-player option (§5) | `BEG-05` returning arrival | M |
| S11 | **First multiplayer match** | Rostered for a Beginner match | Loadout pre-filled with the first pick (`LS-01`), intro, Keep HUD, first-time tips `TIP-01…10` | Play | `Ending` (settled) → S12 | Disconnect: normal Casual rules; a leaver keeps match history only, no XP or Coins (`Eligibility` pays finished, active players; copy `PM-35`) | Arrives on a Beginner server at the porch (`BEG-05`); the finished match's result is already settled or relayed | Match I; tips M; HUD M |
| S12 | **First results** | `Outro` | Outro → Top 3 → scoreboard → rewards with intro beats 1–2 (XP and Level; Coins with honest "coming soon" copy) | Advance reveals | `Closed` → `BEG-04` | Results view missing: generic fallback with the scoreboard and `Rewards added` | Nothing replays; rewards were saved at `Ending` | View models I; wiring and UI M |
| S13 | **Repeat Beginner play** | `BEG-04` | **Play again** (primary), **Back to the Yard** | Choose | Next match on this server (after consecutive-match support) or a fresh server via `beginner.next` | `MATCH_IN_PROGRESS` → retry silently after `Closed`; party member → `Your party leader picks the next match` | Same as S11 | `beginner.next` I; consecutive matches **M** |
| S14 | **Level 5 reached** | Settlement at `Ending` crosses Level 5, or a Daily/challenge claim between matches | Nothing visible mid-match | Keep playing | Graduation pending (derived) → S15 | n/a | Next login routes to the Hub → S17 short variant | `reachedGraduation`, derived pending (I) |
| S15 | **That match finishes** | `Rewards` step with the level crossing | `PM-30g`: the level stamp becomes a lit bridge lantern, `Level 5!` `Spookside is open.` | None required | `Closed` → `GRAD-00` `Spookside is calling…` (no Play again) | Rewards step cut short: jump to the end state | As S14 | Never moved mid-match (I); UI M |
| S16 | **Graduation travel** | `Closed`, pending | `LD-GRAD` lantern bridge loading art | None | Hub arrival with purpose `graduation` | Teleport fails: `ERR-12`, retry, then **Go to Spookside** stays; still pending | Pending survives; next login → S17 short variant | `BeginnerRuntime.tick` teleport (I, unverified) |
| S17 | **Graduation** `GRAD-01…05` | Hub arrival with pending | Crossing (4 s), `WELCOME TO SPOOKSIDE`, optional graduate's gift, Hub reveal facing the Gate | Skip after 2 s | `graduation.complete` → S18 | Already graduated elsewhere (`GRADUATION_NOT_PENDING`): ignored | Interrupted: short variant ≤ 5 s (needs the arrival-purpose flag, F-18) | `graduation.complete` (I); sequence M |
| S18 | **Hub: first call to action** `GRAD-05` | Sequence done or skipped | Lantern trail to the Gate; PLAY pulses; Next Up `Play your first Spookside match` | PLAY | Current Game fresh or JIP (§6) | Current Game unavailable: Next Up shows the reason (`CG-07`) | Normal Hub arrival | M |

## 8. Minimum functionality matrix

| Component | Exists | Slice needs | Phase |
|---|---|---|---|
| Real persistence on the dev experience | Built, not real-DataStore verified | PERSISTENCE checks 1–13 pass (local lane) | 0 |
| Place routing (Router, Beginner, Hub, Match) | Built, inert | `PlaceConfig` set; PLATFORM checks §0–§4 pass (local lane) | 0 |
| First Haunt environment (Yard + match street) | Nothing | [BEGINNER_PRODUCTION_BRIEF](BEGINNER_PRODUCTION_BRIEF.md) | 1 |
| Production map loader + Crooked Suburb `live` | DEV builder only | Loader in `src/server/Maps/`, layout data unchanged | 1 |
| Objective pumpkin (Blender) | Code-built ball | Hero asset with fuse anchor and heat states | 1 |
| Tutorial hooks, attack demonstration, Yard runtime | Stage machine only | §5 items 2–4 | 2 |
| Consecutive Beginner matches | One match per server | §5 item 1 | 2 |
| Hub place and minimum shell | View model only | [HUB_MINIMUM_SLICE](HUB_MINIMUM_SLICE.md) | 3 |
| Figma P0 | Blank file | [FIGMA_PRIORITY_SLICE](FIGMA_PRIORITY_SLICE.md) §3 | 4 |
| Client UI: HUD, select, results, Hub, rewards, settings, errors | None | Built from approved Figma screens | 5–7 |
| Ready signal, loadout save, JIP protection and cues | Policies or nothing | F-06, F-07, §6.2 | 5 |
| Results wiring (`ResultsViews`, `SequenceRegistry`) | View models only | Published to clients | 7 |
| Play again (Casual) | Return to Hub only (superseded 2026-10-14: PLAY NEXT queues the next same-server Hub round, [HUB_HOSTED_CASUAL](../architecture/HUB_HOSTED_CASUAL.md) §7) | §6.1 auto-join (no longer needed) | 7 |
| Rollover policy | Rewards lost at rollover | "Earned is owned" (if those rewards are on) | 7 |
| Settings: save path, UI and Ambience volumes, UI Reduced Motion | Match-server remote only | F-04, F-16 | 5 |
| Audio minimum set | None | [ASSET_PRIORITY_SLICE](ASSET_PRIORITY_SLICE.md) audio | 1–7 |
| Mobile and controller | Input actions and touch slots exist; no UI | Touch layouts, focus navigation, safe areas | 8 |
| Telemetry destination and closed-test events | Sink never drains | [CLOSED_TEST_TELEMETRY](CLOSED_TEST_TELEMETRY.md) | 9 |

## 9. Before the closed test vs later

**Must be done before CT-1:** everything in §8; Figma P0; the decisions D-01, D-02, D-03 (if Playtime/Challenges are on), D-04, D-05, D-06; QA plan pass; telemetry flowing.

**Can wait until after CT-1:** pre-credit (F-02), tip seen counts beyond a session (F-03 can start session-scoped), the Next Up priorities 3 and 6, Party screens beyond the leader-travel toast, Mastery and Profile screens (P1), the direct Match-to-Match Play again (moot for public Casual since 2026-10-14: PLAY NEXT stays on the Hub server), the lone-player Casual fallback (required before EA-1), quality tiers if the phone test passes without them.
