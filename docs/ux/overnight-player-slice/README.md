# Overnight player slice: canonical UX for the first playable loop

> **Updated 2026-10-14:** public Casual now runs inside the Hub server. PLAY joins that server's own round and never travels: no "Finding server", "Teleporting", travel card or auto-join on arrival for Casual; Play again is **Play next** (the next same-server round) and Back to Hub stays on the same server. Travel states here still apply to Ranked and Custom. Canonical: [HUB_HOSTED_CASUAL](../../architecture/HUB_HOSTED_CASUAL.md).


The implementation-ready player-facing spec for the **first playable vertical slice only**, written overnight on 2026-10-14 on `cloud/overnight-player-slice-ux` from `integration/full-production` at `feb2b5c`. It consolidates the earlier UX set ([UX_SPEC_INDEX](../UX_SPEC_INDEX.md)) and the reconciliation pack ([CANONICAL_STATE](../../reconciliation/CANONICAL_STATE.md)) against the runtime as it is **today**, and fixes what had gone stale. Back to [00_HOME](../../00_HOME.md).

**Precedence.** For the slice's screens, this pack wins over the older UX docs; every place it differs is listed in [CONTRADICTIONS.md](CONTRADICTIONS.md) §B. Runtime facts beat both. Locked product rules (art bible, cross-platform requirements, Level 5 graduation, server authority) are never changed here.

## Scope

**In:** loading and profile ready · first monster choice · FTUE objective · Beginner HUD · Level 5 graduation · Hub HUD · PLAY / Current Game · Monster + Attack select · Ready · match loading · Keep HUD · ending · Top 3 · scoreboard · rewards · Play Again / Hub · settings essentials · error states · mobile and controller behaviour.

**Out (must not appear as working systems):** Capture, Hoard, Battle Pass, Coin shop, Ranked production, seasons, monetization, cosmetics catalog, Customs UI, leaderboards UI. A system that is out is **absent**, never a dead button or fake data.

## Style anchor

**SPOOKSIDE · Crooked & Candlelit · Midnight Paper & Ink.** Cute/creepy about 70/30; plum and teal moonlight broken by warm candle pools; storybook, hand-inked, crooked silhouettes, the Curl as a sparing accent; carved-light eyes as the loading and focus motif; ink stamps instead of floating glows. The full system is [MIDNIGHT_PAPER_AND_INK](../MIDNIGHT_PAPER_AND_INK.md).

Reject in review: generic Roblox simulator UI, neon sci-fi panels, giant flat buttons framing the screen, default grey admin UI, gradient-filled anything, glossy highlights, badge spam, cluttered mobile layouts, tiny text, hover-only information.

**Figma** is the eventual source of truth. The production file `SPOOKSIDE-UI` was read through the Figma connector on 2026-10-14 and still has one empty page. Nothing was drawn into it overnight: unreviewed frames in the source-of-truth file would look approved when they are not. This pack is the brief those frames should be drawn from ([FIGMA_PRIORITY_SLICE](../../reconciliation/FIGMA_PRIORITY_SLICE.md) has the page order).

## Deliverables

| # | Deliverable | File |
|---|---|---|
| 1 | Folder | `docs/ux/overnight-player-slice/` (this) |
| 2 | Screen-by-screen canonical spec | [SCREENS_1_ARRIVAL_FTUE_GRADUATION.md](SCREENS_1_ARRIVAL_FTUE_GRADUATION.md) · [SCREENS_2_HUB_AND_PLAY.md](SCREENS_2_HUB_AND_PLAY.md) · [SCREENS_3_MATCH_AND_RESULTS.md](SCREENS_3_MATCH_AND_RESULTS.md) · [SCREENS_4_SETTINGS_AND_ERRORS.md](SCREENS_4_SETTINGS_AND_ERRORS.md) |
| 3 | Runtime UI component map | [COMPONENT_MAP.md](COMPONENT_MAP.md) |
| 4 | State transition diagrams | [STATE_FLOW.md](STATE_FLOW.md) |
| 5 | Copy deck | [COPY_DECK.md](COPY_DECK.md) |
| 6 | Mobile / controller matrix | [INPUT_MATRIX.md](INPUT_MATRIX.md) |
| 7 | Accessibility checklist | [ACCESSIBILITY_CHECKLIST.md](ACCESSIBILITY_CHECKLIST.md) |
| 8 | Implementation order | [IMPLEMENTATION_ORDER.md](IMPLEMENTATION_ORDER.md) |
| 9 | Contradictions found | [CONTRADICTIONS.md](CONTRADICTIONS.md) |
| 10 | Morning handoff | [MORNING_HANDOFF.md](MORNING_HANDOFF.md) |

Code (pure, engine-free, headless-tested). Merged into `integration/full-production` on 2026-10-14 and aligned with the runtime at `6368a34` (see [Runtime alignment](#runtime-alignment-at-integration-2026-10-14)):

| Module | What it does | Spec |
|---|---|---|
| `src/shared/UX/Countdown.luau` | Server-deadline timers: seconds left (rounded up, never negative), "0:42", "2h 15m", "Starting now" threshold | `tests/PlayerSliceUX.spec.luau` |
| `src/shared/UX/FocusGraph.luau` | Validates a screen's controller focus contract: initial focus, real links, reachability, no traps, declared Back. A Back that does nothing needs a server deadline, a required choice (the first pick) or a base HUD (the Hub) | same |
| `src/shared/UX/SliceFocusMaps.luau` | The focus contract of every interactive slice screen: built screens as the runtime has them, unbuilt ones marked `planned` | `tests/PlayerSliceScreens.spec.luau` |
| `src/shared/UX/MatchScreens.luau` | Phase/staging/completion → which slice screen; local results skips; post-match decision buttons (Casual Play Again = `casual.playAgain`, Ranked `ranked.playAgain`, Back = `hub.return`; Beginner asks nothing because the next round starts by itself; graduation replaces the choice) | same |

## P0 screen index

| Brief item | Screen id(s) | File |
|---|---|---|
| Loading / profile ready | `LD-01` | SCREENS_1 |
| First monster choice | `FTUE-02` | SCREENS_1 |
| FTUE objective | `FTUE-L` + the attack lesson "Use your monster attack" | SCREENS_1 |
| Beginner HUD | `BEG-01` (+ `BEG-04` post-match) | SCREENS_1, SCREENS_3 |
| Graduation | `PM-30g`, `GRAD-00`, `LD-GRAD`, `GRAD-01` | SCREENS_1 |
| Hub HUD | `HUB-01` | SCREENS_2 |
| PLAY / Current Game | `CG-01…08`, `CG-10` | SCREENS_2 |
| Monster select | `LS-01` | SCREENS_2 |
| Attack select | `LS-02` | SCREENS_2 |
| Ready state | `LS-03`, `LS-05` | SCREENS_2 |
| Match loading | `LD-02`, `MT-01` (+ `JIP-01`) | SCREENS_2 |
| Keep HUD | `HUD-K` (+ `TIP-*`) | SCREENS_3 |
| Ending | `PM-01`, `PM-05` | SCREENS_3 |
| Top 3 | `PM-10` | SCREENS_3 |
| Scoreboard | `PM-20` | SCREENS_3 |
| Rewards | `PM-30` | SCREENS_3 |
| Play Again / Hub | `PM-40`, `HUB-11P` | SCREENS_3 |
| Settings essentials | `ST-01` | SCREENS_4 |
| Error states | `ERR-*` slice catalogue | SCREENS_4 |

## How to read a screen block

Every screen has the same 13 fields: **Purpose** · **Player state** (the server facts that put the player there) · **Hierarchy** (what the eye reads first, second, third) · **Primary action** · **Secondary actions** · **Copy** (keys in [COPY_DECK.md](COPY_DECK.md)) · **Error state** · **Controller** (initial focus, order, Back; the code contract is in `SliceFocusMaps`) · **Landscape phone** · **Accessibility** · **Transition in / out** · **Runtime data** (source and status) · **Analytics** (existing events, or proposed `ux_*` names from [UX_ANALYTICS_PLAN](../UX_ANALYTICS_PLAN.md); no event leaves the server today, C-24).

Status words: **I** implemented in the runtime at `feb2b5c` · **M** missing · **S** specified elsewhere and still valid · **TEMP** built before Figma approval and labelled so.

## Decisions this pack applies

From the brief (treated as the developer's decisions): first monster pick **before** the tutorial; the attack lesson objective is **"Use your monster attack"** for all four monsters; Level 5 graduation **after** results and rewards, never mid-match, **brief and skippable**; Casual **Play Again → Hub → Current Game reopens**, no direct rematch assumed; settings P0 = Master, Music, SFX, Ambience, Reduced motion, Camera shake, Reduced flash, UI scale, controller focus/Back.

Made here (changeable by editing the docs): graduation ≤ 8 s with one variant for every arrival (matches the runtime's 8 s sequence cap, removes F-18 from the slice); READY means "my pick is in" until a ready signal exists; the minimum Hub shows only PLAY, Settings and Help (+ Party); one Reduced motion toggle drives camera and UI motion; Play Again's "reopen" is carried client-side (API to verify) and sends a normal `casual.join`; dead Current Game states removed; a few strings changed to fit their length budgets.

---

## Verdicts

### PLAYER-SLICE UX READY FOR IMPLEMENTATION: YES

The spec is complete for every P0 screen, consistent with the runtime at `feb2b5c`, and every data dependency is named with its status. Screens can be built now as TEMP UI that follows this spec's structure, copy keys and focus contracts; the approved Figma visuals replace the skin later. What blocks a *shippable* slice is runtime data and the Figma gate, listed next, not missing UX decisions.

### BLOCKING CONTRADICTIONS

Only the ones that stop the player-facing loop from working as specified:

1. **Tutorial attack objective (OPS-01).** The brief and the canonical contract say "Use your monster attack"; the runtime still completes the stage on `AttackHit`, which Ghost's Phase Glide can never produce (and nothing feeds the tutorial at all).
2. **Results never reach the client (OPS-03).** The presentation architecture says the server publishes the frozen result; nothing does. Top 3, scoreboard, rewards, the winner stamp and the graduation beat have no data.
3. **Keep HUD has no scores (OPS-04).** The HUD is specified with own score and leader (no target: Keep is timer-based since 2026-10-14); no score is replicated.
4. **Lit Fuse heat is invisible to clients (OPS-05).** LOCKED strong heat feedback on the pumpkin; heat is server-only.
5. **Settings never apply (OPS-08).** LOCKED accessibility settings must be honoured; the client never loads them, can only read them in the Hub and can only save them on Beginner/Match places (full replace).
6. **B is both Back and Dash, with gameplay live under every menu (OPS-16).** The controller rule "B = back, always" cannot hold while gameplay input is ungated outside `Live`.
7. **PLAY cannot start a match (OPS-30).** Crooked Suburb is "the first production map" in the docs but `planned` in `MapCatalog`, so `casual.join` answers `MATCH_UNAVAILABLE`.

Gate, not a contradiction: **no production GUI before Figma approval**, and the Figma file is still blank.

### TOP 10 PLAYER-FACING RISKS

1. **Nobody can tell who is winning** (no scores in the HUD), so Keep the Pumpkin reads as random chaos on a phone.
2. **Results look broken or empty**: the podium, scoreboard and rewards have nothing to show, so earning feels fake even though settlement works.
3. **Accessibility settings silently do nothing**, including Reduced Flash, which matters for photosensitive players.
4. **Controller players dash when they press Back**, and inputs leak into the world under loadout, podium and results screens.
5. **Unfair starts**: whoever grabs the pumpkin during the intro starts `Live` already carrying it, because nothing sends it home.
6. **PLAY says "Matches are resting" for everyone** until Crooked Suburb goes `live`.
7. **PLAY bounces you back**: pressing PLAY late in the 20 s loadout (or off a portal snapshot up to 10 s old) can land you in the 16 s `Locked`…`Countdown` window, where Casual arrivals are refused and silently sent back to the Hub (OPS-36).
8. **Friends get split up after every match**: a party is not carried through the Match server, so it is gone when everyone returns to the Hub (OPS-40). Closed-test players will mostly play in groups.
9. **New players stall in First Haunt**: one match per Beginner server, no timer in `Waiting`, no bots, and `beginner.next` can land on another server whose match already closed (OPS-42); a lone learner can wait indefinitely.
10. **Ghost players get stuck on the attack lesson** if the tutorial ships with `AttackHit`; until hooks exist the FTUE is only a first pick plus tips.

Next in line: joining in progress can pay nothing (joiners admitted with 31–83 s left, below the 84 s earning threshold, C-59); the Hub is a crowd of stock Roblox avatars (OPS-06); read-only players see PLAY disabled in the Hub (OPS-37); a 16-row scoreboard on a 640 × 360 phone; the Play Again marker relies on a client API still to be verified.

### FIRST 10 UI COMPONENTS TO IMPLEMENT

1. UiRoot (layers, safe areas, UI scale)
2. Focus + InputMode (contracts, Back, glyphs, held-input guard, modal input suspension)
3. Btn/Primary, Btn/Secondary, Btn/HUDPlay (with glyph, loading and disabled-with-reason states)
4. Countdown label (server-deadline text)
5. Loading/travel card (`LD-01`, `LD-02`, `LD-04`)
6. Card/Monster rail + hero stage (`FTUE-02`, `LS-01`)
7. Card/Attack (equipped + teaser)
8. Keep HUD strip + touch cluster
9. Results stack (score rows, stamps, reward lines)
10. Toast/Banner/Inline error presenter

Detail and acceptance per step: [IMPLEMENTATION_ORDER.md](IMPLEMENTATION_ORDER.md).

### SAFE TO MERGE CLOUD BRANCH: YES

Additive only: this folder, one journal file, four new pure modules in `src/shared/UX/` and two new spec files. No existing file is modified, so it merges cleanly onto any later integration tip. Checks on the branch: `stylua --check` clean, the headless specs pass (525, 61 files), the type check is clean (33 pure roots), all five Rojo projects build. Selene ran with a local stand-in for its Roblox standard library because the container could not download the real one (0 errors, 0 warnings); CI runs the real one. Nothing was verified in Studio.

## Runtime alignment at integration (2026-10-14)

This pack was written against `feb2b5c`. When it was merged into `integration/full-production` (runtime `6368a34`, places published from `7699053`), its modules were checked against the runtime. Where a module promised behaviour that contradicts a later runtime decision, the module was changed, not the runtime.

| Module | Change at integration | Why (runtime fact) |
|---|---|---|
| `Countdown` | none | Server-deadline countdowns, as the runtime counts (`PhaseEndsAt`, `returnsAt`, `GetServerTimeNow`) |
| `FocusGraph` | Adds `required`, `root` and `planned` | The first pick is a required choice with no timer; the Hub HUD is a base screen; some specified screens are not built yet |
| `SliceFocusMaps` | Several contracts changed or removed (below) | Built screens now match `src/client/UI/Screens` and `Kit.focus` |
| `MatchScreens` | Casual Play Again is `casual.playAgain`; the Beginner decision is `nextRound` (no buttons); the party-leader wait and `leaveParty` are removed | `casual.playAgain` exists (review P1-7); Beginner servers run consecutive rounds (`Match/MatchCycle`); parties do not travel into matches |

**Focus contracts changed:**

- `FTUE-02`:
  - Required; nothing picks for the player. The 60 s auto-pick is dropped: the runtime never picks for a new player, and the match loadout may not send one for them.
  - The runtime has one Pick per card. The two-press PICK in [SCREENS_1](SCREENS_1_ARRIVAL_FTUE_GRADUATION.md) is still the Figma target.
- `HUB-01`: the runtime Hub HUD, with PLAY plus Locker, Rewards, Profile, Settings and Ranked, focus on PLAY and no Back. The View-opened Hub menu of [SCREENS_2](SCREENS_2_HUB_AND_PLAY.md) is still the design target.
- `HUB-PANEL` and `GRAD-01` (new): a Hub panel focuses Close and B closes it. The welcome card focuses "Let's go".
- `LS-01`: the rail and READY, with focus on READY. There is no attack choice: every monster has one starter attack.
- `JIP-01`: B jumps in with the current pick.
- `ST-01`: one scrolling list and DONE, with focus on DONE. B saves and closes.
- **Removed:**
  - `LS-03` (no unready on the server);
  - `HUB-11P` (the Hub runs `casual.join` at once on a Play Again arrival, with no cancel window);
  - `PM-40-member` (parties do not travel into matches);
  - `BEG-04` (no controls; the next round starts by itself).
- **`planned` (specified, not built):** `FTUE-L4`, `HLP-01`, `BEG-01` (without PLAY), and `PM-20`/`PM-30` (the runtime results screens have no buttons and no local skip).
- **Not wired yet:**
  - `PM-40`'s "B moves focus to the secondary" is specified but not bound in the runtime.
  - `NextSelection*` links from these contracts are not set in the runtime (review P2-9).

**Resolved since `feb2b5c`** (the screen specs, [CONTRADICTIONS](CONTRADICTIONS.md), [STATE_FLOW](STATE_FLOW.md) and [MORNING_HANDOFF](MORNING_HANDOFF.md) describe `feb2b5c`; read them with this list). Commits are in [OVERNIGHT_SLICE_REVIEW_STATUS](../../reviews/OVERNIGHT_SLICE_REVIEW_STATUS_2026-10-14.md):

- the tutorial is fed from server-observed play;
- results and live scores are replicated;
- Ready exists and shortens the timer;
- Beginner servers run consecutive rounds;
- settings flow end to end and apply from the first session;
- menus capture input, and B is Back in menus while Dash stays B in play;
- the pumpkin is locked before Live;
- the Lit Fuse has stages;
- refusals carry stable codes the Hub shows;
- the post-match return is one group teleport;
- the first pick is only the player's.
