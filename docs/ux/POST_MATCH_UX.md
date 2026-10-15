# Post-match UX

Everything from the final whistle to the player's next decision: Ending → Outro → Top 3 → Scoreboard → Rewards → next action, for Casual, Ranked, Custom and Beginner matches. Back to [UX_SPEC_INDEX](UX_SPEC_INDEX.md). Canonical order and rules: [PRESENTATION_ARCHITECTURE](../architecture/PRESENTATION_ARCHITECTURE.md) §4–6, [MODES_AND_MATCH_FLOW](../architecture/MODES_AND_MATCH_FLOW.md) §2; staging: [[MATCH_STAGING]] §1 and §4. View models: `UX/ResultsViews`. Figma page 24 ([FIGMA_FILE_PLAN](FIGMA_FILE_PLAN.md)).

**Timing is not designed here.** The runtime lane is reconciling exact phase durations. This page fixes screen hierarchy and interaction; every screen renders against the server's phase and deadline and works for any duration.

## 1. Principles

| Rule | Status |
|---|---|
| The result is frozen and rewards are **committed before** any results screen plays. Presentation only reveals. Skipping or leaving never loses anything. | LOCKED ([PRESENTATION_ARCHITECTURE](../architecture/PRESENTATION_ARCHITECTURE.md) §6) |
| Phases advance on server time; no screen waits for a client. | LOCKED |
| Order: Ending → map Outro → Top 3 → full scoreboard → rewards → decision. | LOCKED |
| No input is ever required to get through results; every reveal can be advanced locally. | SPEC |
| Information hierarchy: *how did the match go* (Top 3, scoreboard) → *what did I get* (rewards) → *what now* (decision). Never a reward before the podium. | SPEC |
| One focal animation at a time; total reveal stays short and gets shorter for repeat players (§4.3). | SPEC |
| No upsells anywhere in results (no Shop, no Premium, no Pass purchase). | SPEC |

## 2. Sequence

| Step | Server phase / staging | Screen | Player can |
|---|---|---|---|
| Ending | `Ending` (`results`) | Gameplay freezes; `TIME!` or `{name} WINS!` stamp over the frozen frame (Ink Snap darken, never white). Keep is timer-based since 2026-10-14, so a Keep round always shows `TIME!` | n/a |
| Outro | `Outro` | The map's authored end event ([PRESENTATION_ARCHITECTURE](../architecture/PRESENTATION_ARCHITECTURE.md) §9b); UI hidden except a small placement chip `You placed 4th` from the frozen result | Skip to Top 3 (local) after 1 s |
| Top 3 | `Podium` | `PM-10` | Skip to scoreboard (local) |
| Scoreboard | `Scoreboard` | `PM-20` | Continue (local) |
| Rewards | `Rewards` | `PM-30` (+ Ranked beats, [RANKED_UX](RANKED_UX.md) §4) | Advance reveals; claim post-match claimables |
| Decision | `Closed` (`postMatch` with `options`, `returnsAt`) | `PM-40` | Choose the next action |
| Return | `returning` | Travel card (Ranked, Custom; a Hub-hosted Casual round returns on the same server behind the "Back to the Hub…" card, [[HUB_HOSTED_CASUAL]] §7) | n/a |

**Local skip semantics (SPEC):** skipping moves *this player's* view to the next screen early. If the player gets ahead of the server, they wait on the Rewards summary with a calm line `Next game options in 0:05` (from the server deadline); decision buttons appear only when `postMatch` arrives, because the server accepts the choices only then.

## 3. Top 3 and the scoreboard

### 3.1 Top 3 (`PM-10`)

| Element | Spec |
|---|---|
| Scene | The 3D podium at the end of the map's outro: 1st centre and highest, 2nd left, 3rd right. Monsters in their equipped skin, victory pose, banner behind each, podium effect (cosmetics from `ResultsViews.topThree`; missing cosmetics fall back to the default pose) |
| Labels | Placement number stamped, display name, title, score and **one notable stat** each (e.g. `Longest hold 22s`, `5 steals`) chosen server-side or from the frozen result |
| 1st | Strongest: camera favours it, its stamp is display-xl, its podium effect plays first. 2nd and 3rd still get their own moment (LOCKED) |
| Your placement | If you're not in the Top 3, a small card bottom-right: `You placed 7th of 14` |
| Fewer than 3 players | Empty podium steps stay dark (no fake entries) |
| Ties | Keep ranks by final score when time runs out (2026-10-14). Equal final scores share a rank: `=1` on the scoreboard, `You tied for 1st of 12`, tied slots marked on Top 3. The server's deterministic tie order (`MatchResult.place`) is kept for row order, settlement and Ranked only; it is not a gameplay victory rule. The UI never re-sorts |
| Reduced Camera Motion | Fixed wide shot, no orbit |

Never 16 separate hero animations (LOCKED).

### 3.2 Scoreboard (`PM-20`)

| Column | Casual / Beginner | Ranked | Custom |
|---|---|---|---|
| Place | ✓ (1–3 stamped) | ✓ | ✓ |
| Player (portrait, name, title) | ✓ | ✓ + crest | ✓ |
| Monster icon (+ attack icon on desktop/TV) | ✓ | ✓ | ✓ |
| Score | ✓ | ✓ | ✓ |
| Pumpkin time | ✓ | ✓ | ✓ |
| RP change | n/a | after `RK-20` | n/a |

- Up to **16 rows**, all visible without horizontal scroll on a landscape phone (LOCKED): phone rows are 20 pt with 13 pt text; names truncate at 14 characters; pumpkin time moves behind a **Details** toggle; the header is one 28 pt line. 16 × 20 + 28 = 348 pt fits a 390 pt-tall phone inside its safe area.
- Own row: candle border, pinned to the bottom if it would scroll off.
- Players who left: row dimmed with `Left` (from `ScoreRow.left`).
- Select a row (desktop/console focus, phone tap) → public profile card with **Invite to party** and **Report** ([HUB_UX](HUB_UX.md) `PF-04`, `HLP-04`).

## 4. Rewards (`PM-30`)

### 4.1 Reveal order (LOCKED order, [PRESENTATION_ARCHITECTURE](../architecture/PRESENTATION_ARCHITECTURE.md) §6)

XP → Coins → placement/objective bonuses → Monster Mastery → Battle Pass XP → Challenges → Personal Best → Level Up → Unlocks. Ranked inserts the RP breakdown, rank progress and promotion/demotion ([RANKED_UX](RANKED_UX.md) §4). This spec adds **Playtime** credit between Pass XP and Challenges.

### 4.2 Lines and beats

| ID | Beat | Spec |
|---|---|---|
| `PM-30` XP | Account XP bar fills with `+142 XP` and the level number; breakdown on focus: `Played 98 · Placement 29 · Objective 15` |
| `PM-30` Coins | `+38 Coins` stamps into the Coins chip |
| `PM-30` Mastery | The monster's candle row with `+142 Mastery`; a level crossed → `MA-03` ([LOCKER_AND_MASTERY_UX](LOCKER_AND_MASTERY_UX.md) §5.4) |
| `PM-30` Pass XP | `+85 Pass XP`; a tier crossed → `BP-03` with the Free tile preview (only with a running pass) |
| `PM-30` Playtime | `+4 min match time` on the moon bar; a milestone reached → inline **Claim** (`PT-02`, [REWARDS_UX](REWARDS_UX.md) §3) |
| `PM-32` Challenges | One line per challenge that progressed: `Steal a pumpkin 3 times · 2 / 3`; completed ones stamp `Done!` with an inline **Claim** |
| `PM-33` Personal best | Only when the server flags one (FOLLOW-UP F-21): `New best: longest hold 22s` |
| `PM-31` Level up | Stamp `LEVEL 6`; the next level's goal line (`Level 10 opens Ranked` while below 10). Beginner Level 5: the graduation variant `PM-30g` ([FTUE_AND_BEGINNER](FTUE_AND_BEGINNER.md) §7.3) |
| `PM-34` Unlocks | Things that became available: `New attack slot for Werewolf`, `Founding Banner added to your Locker`, `Ranked is open` (first time) |
| `PM-35` Withheld | Plain reasons from `ResultsViews.withheld`: `You left early, so this match didn't count.` / `Not enough action this match. Join in to earn rewards.` |
| `PM-36` Custom | One panel replaces all lines: `Custom games don't award progress.` (LOCKED rule) |
| `PM-37` Aborted | `Match cancelled. Nothing was lost.` (no Top 3, no scoreboard) |

### 4.3 Pacing (SPEC)

| Mode | When | Behaviour |
|---|---|---|
| **Full reveal** | The player's first 5 official matches, any level-up, rank change or graduation | Beats reveal one after another; each can be advanced (A / Enter / tap); target ≤ 8 s total without input |
| **Compact** | Afterwards (or the Settings toggle, FOLLOW-UP F-04) | One summary card: all lines count up together (≤ 2 s), special beats (level up, Mastery level, tier, challenge done) as stamped chips; **Details** expands |
| **Skip all** | Hold the advance input 0.5 s | Jump to the final state of every beat |

Claims offered in results (Playtime milestone, completed challenge) stay claimable from their menus too; claiming here is a convenience so nothing is forgotten (D-11).

## 5. The decision (`PM-40`)

Shown at `postMatch` with the server's `options` and `returnsAt`. Primary action on the right (console A), secondary on the left (B); a countdown line `Back to the Hub in 0:24` (from `returnsAt`). When the window ends, players who have not chosen return to the Hub automatically (LOCKED behaviour, [[MATCH_STAGING]] §4). Results were saved at `Ending`, so leaving at any point is safe.

### 5.1 Casual

> **Updated 2026-10-14:** public Casual runs in the Hub server, so the decision never travels ([[HUB_HOSTED_CASUAL]] §7). No `Finding your next game…`, no travel card, no auto-press on arrival. With no choice within 45 s (`CasualDecideBy`) the player returns to the plaza on the same server.

| Option | Behaviour | Status |
|---|---|---|
| **Play next** (primary) | `casual.playAgain`: queued for the next round on the same Hub server; back in the plaza while it forms, then its loadout | Exists (2026-10-14) |
| **Back to Hub** (secondary) | `hub.return`: back to the social plaza on the same server, not enrolled | Exists |
| Party member | Buttons replaced by `Waiting for your party leader…` + **Leave party** | n/a |

### 5.2 Ranked

| Option | Behaviour |
|---|---|
| **Play again** (primary) | `ranked.playAgain`: requeue directly from the match server (eligibility re-checked); the player sees `RK-04` searching on a results backdrop, then travel |
| **Return to Hub** | `hub.return` |
| Refusals | `QUEUE_NOT_ELIGIBLE` (e.g. profile turned read-only) → `You can't queue right now.` with the reason; `NOT_AVAILABLE_HERE` → Return to Hub only |

### 5.3 Custom

| Option | Behaviour |
|---|---|
| **Back to lobby** (primary, if the Custom continues) | The Custom's lobby (`CU-04`) for another round with the same code |
| **Back to Hub** | `hub.return` |

No Rewards step: the `PM-36` panel stands in its place.

### 5.4 Beginner

`BEG-04` ([FTUE_AND_BEGINNER](FTUE_AND_BEGINNER.md) §6.3): **Play again** / **Back to the Yard**. Graduation pending replaces both with `GRAD-00`.

## 6. Edge cases

| Case | Behaviour |
|---|---|
| Player disconnects during results | Rewards already committed; next arrival shows nothing extra (no replay of results) |
| Player leaves the experience after `Ending` | Same; graduation, if earned, plays on the next Hub arrival (interrupted variant) |
| Return teleport fails (Match place only; a Hub-hosted Casual return never teleports) | Stay on the decision screen: `Couldn't get you to the Hub. Trying again…`; then **Try again** |
| Results view model missing (presentation error) | Generic fallback sequence (`UX/SequenceRegistry` resolves a time-capped generic) with the scoreboard and a single `Rewards added` line |
| The player was AFK all match | `PM-35` withheld reason; no shaming copy |
| Server shuts down during results | Roblox's own disconnect; rewards were saved at `Ending` |

## 7. Platform notes

- Phone: advance by tapping anywhere outside buttons; decision buttons in the right thumb zone; the scoreboard is compact by default (§3.2).
- Console: A advances, hold A to skip all; LB/RB switch between Scoreboard and Rewards while both are available; B is the secondary decision.
- TV: the podium labels and scoreboard use TV sizes; rows stay readable at couch distance (16 rows at `type/caption` TV 22 u need a 2-column layout above 12 players on TV only: rows 1–8 left, 9–16 right).
- Accessibility: Reduced Motion turns reveals into instant stamps; Reduced Flash removes the ink-darken frame; every audio stinger has its text.
