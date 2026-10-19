# Ranked UX

> Superseded (2026-10-19): there is no physical Night Fare Stop portal and no RP: Ranked opens from the Ranked panel and mode card in the Hub, and the rating is Elo-style (see [RANKED_SYSTEM](../architecture/RANKED_SYSTEM.md)). The ladder is Unranked (5 placements), Bronze III, II, I, Silver, Gold, Platinum, Diamond (III to I each), Master, Nightmare, Spookside Legend. Ranked needs 4 real players and unlocks at Level 10, tutorial complete and 10 Casual matches (LiveConfig ranked.minCasualMatches).

The Ranked journey from the Hub portal to the post-match choice, plus rank presentation. Back to [UX_SPEC_INDEX](UX_SPEC_INDEX.md). Rules: [RANKED_SYSTEM](../architecture/RANKED_SYSTEM.md), [PLACE_AND_MATCH_ARCHITECTURE](../architecture/PLACE_AND_MATCH_ARCHITECTURE.md) §6, [PLATFORM_AND_META_SERVICES](../architecture/PLATFORM_AND_META_SERVICES.md) §5–6; staging stages: [[MATCH_STAGING]] §3. Figma page 16 ([FIGMA_FILE_PLAN](FIGMA_FILE_PLAN.md)). Whether Ranked ships at Early Access is part of the open launch slice ([PRODUCT_BLUEPRINT](../PRODUCT_BLUEPRINT.md) §16); this spec works either way (every state below has a "Ranked is resting" fallback).

## 1. Tone

Ranked is the same world at a later hour: **more serious, still SPOOKSIDE.**

| Ranked theme (SPEC) | Not this |
|---|---|
| Deeper ink (`ink-950`), moonlit teal surfaces, moon-silver accents (the `Ranked` variable mode, [MIDNIGHT_PAPER_AND_INK](MIDNIGHT_PAPER_AND_INK.md) §2.4) | Neon esports blue/red, hex grids, chrome |
| Carved rank crests with candle-lit eyes | Generic shield/chevron icons |
| Tighter motion: no wobble, crooked tilt halved, stamps without overshoot | Bouncy party motion |
| Few words, precise numbers (rating lines) | Hype copy, "GG EZ" energy |
| One warm candle accent per screen (the action) | Gold everywhere |

## 2. Rules (LOCKED)

- Unlock target **Level 10**, plus the tutorial and a minimum of official Casual matches (TUNABLE, default 10). **No Robux path.** ([RANKED_SYSTEM](../architecture/RANKED_SYSTEM.md) §1)
- Ranked Keep the Pumpkin is **solo queue**.
- **There is no Ranked social lobby.** Queue from the Hub, play in a fresh reserved match server, return or requeue.
- **No join-in-progress.** Only the original player may reclaim their slot within the reconnect window (TUNABLE, 90 s).
- A teleport failure before arrival is **excused** (no abandon, no result) and frees the queue.
- No match decline in v1.
- Results show the high-level rating lines only; coefficients are never shown.
- Up to 16 players per Ranked match; lobbies may start smaller after the fill wait (TUNABLE).

## 3. Portal and queue states

Data: `query.hub.ranked` (eligibility and unmet requirements, rank, rating, peak, season, playable Ranked modes, queue state); pushes `queue` and `staging`.

```
RK-01 locked ──(requirements met)──▶ RK-02 first-time open ──▶ RK-03 eligible
RK-03 ──Find match──▶ RK-04 searching ──Cancel──▶ RK-05 cancelling ──▶ RK-03
RK-04 ──matchFound──▶ RK-06 match found ──▶ RK-07 travel ──▶ RK-08 arriving ──▶ RK-10 loadout ──▶ match
RK-08 ──not enough arrived──▶ RK-09 aborted ──▶ RK-03 (requeue offer)
any travel ──teleport failed──▶ RK-16 excused ──▶ RK-03
disconnect mid-match ──▶ RK-12 reconnecting ──▶ match | RK-13 window expired
```

### 3.1 States

| ID | Entry | Player sees | Interaction | Exit | Failure | Platforms |
|---|---|---|---|---|---|---|
| `RK-01` Locked | `failed` non-empty | The Ranked panel shows a checklist, each with progress: `Reach Level 10 · 7 / 10`, `Finish the tutorial · ✓`, `Play Casual matches · 6 / 10`. Header `Ranked opens soon`. **Play Casual** as the action (it advances two of the three) | Play Casual; for the tutorial line, **Play the tutorial** or, when `TutorialFlow.canSkip` is true, **I know how to play** (FOLLOW-UP F-09; covers risk R-01) | Requirements met → `RK-02` | `rankedDisabled` → `RK-15`; `readOnlyProfile` → line `Your progress can't save right now` | Checklist reads at TV distance |
| `RK-02` Ranked is open | First time eligible (seen-flag F-03) | ≤ 3 s: `RANKED IS OPEN` stamp on the Ranked panel; Next Up card `Ranked is open` ([HUB_UX](HUB_UX.md) §5) | Skip | → `RK-03` | n/a | Reduced Motion: static |
| `RK-03` Eligible | Eligible, not queued | Rank crest (or `Unranked · Placement 0 / N`), rating and rank progress bar, season and days left, peak rank; the Ranked mode card (Keep the Pumpkin, solo); **Find match** | Find match | `ranked.queue` ok → `RK-04` | Codes §3.2 | Phone: Find match in the right thumb zone |
| `RK-04` Searching | `queue` push `searching` (`since`) | Panel: `Searching…` with a count-up from the server's enqueue time (`0:42`), the crest gently breathing (≤ 0.5 Hz); **Cancel**. The panel can be closed: a **queue chip** stays on the HUD (`Ranked · 0:42`) and PLAY is disabled with `You're in the Ranked queue` | Cancel; browse menus; walk around | `matchFound` → `RK-06`; cancel → `RK-05` | Long wait: after 3 min a calm line `Still looking. Fewer monsters are out right now.` (no auto-cancel from the client) | Console: B cancels only inside the panel; the HUD chip shows the View-button hint |
| `RK-05` Cancelling | Cancel pressed | Cancel button shows the blinking eyes, `Leaving the queue…` | None | `ranked.cancel` ok → `RK-03` | `QUEUE_NOT_JOINED` → `RK-03` silently; `BUSY` (already matched) → `Too late, match found!` → `RK-06` | n/a |
| `RK-06` Match found | `queue` push `matchFound` | Full-screen card (TV-readable): `MATCH FOUND` stamp, soft bell, mode and map, `Get ready…` with a 3 s ink line | None (no decline in v1) | Teleport starts → `RK-07` | n/a | Interrupts menus (closes them) because travel is imminent |
| `RK-07` Travel | Staging `teleporting` | Ranked travel card: the map at night in Ranked colours, crest top-left, `Ranked · Keep the Pumpkin` | None | Arrival | `TELEPORT_FAILED` → `RK-16` | n/a |
| `RK-08` Arriving | Staging `arriving` (`expected`, `arrived`, `loadDeadline`) | Roster ring: tarot card backs flip face-up as players arrive, `12 / 14 here`, deadline as a thin ink line | None | Start → `RK-10` | Aborted → `RK-09` | n/a |
| `RK-09` Aborted | Roster decided to abort (not enough loaded) | `Not enough players arrived. No rating lost.` **Search again** (primary) / **Back to Hub** | Either | Requeue or Hub | n/a | n/a |
| `RK-10` Loadout | Staging `loadoutSelect` | Monster + Attack Select, Ranked variant ([LOCKER_AND_MASTERY_UX](LOCKER_AND_MASTERY_UX.md) §2) with the countdown | Pick, Ready | Locked → intro → match | Timer expiry: last valid pick or safe default (LOCKED) | n/a |
| `RK-11` Match | Intro → `Live` → `Ending` | Ranked HUD = the mode HUD with a small crest and rating-at-stake hidden (no live rating numbers during play) | Play | Results ([POST_MATCH_UX](POST_MATCH_UX.md)) | Disconnect → `RK-12` | n/a |
| `RK-12` Reconnecting | The Router finds a live Ranked reconnect slot on join | Ranked travel card variant: `Rejoining your Ranked match…` with the time left in the reconnect window | None | Back in the match at a safe spawn (no quick loadout: an original player keeps their loadout) | Window expired on arrival → `RK-13` | n/a |
| `RK-13` Window expired | `RECONNECT_EXPIRED` | Hub banner: `Your Ranked match moved on. Leaving a match counts as a loss.` (the abandon result is real; say it plainly, once) | Dismiss | n/a | n/a | n/a |
| `RK-14` Queue refused | `ranked.queue` refused | Inline in the panel per §3.2 | n/a | n/a | n/a | n/a |
| `RK-15` Temporarily unavailable | `rankedDisabled`, `QUEUE_MODE_UNAVAILABLE`, `MAINTENANCE` | Panel: `Ranked is resting. Back soon.`; Find match disabled with that reason | n/a | Re-enabled | n/a | n/a |
| `RK-16` Teleport failed (excused) | `TELEPORT_FAILED` / push `teleportFailed` before arrival | `Couldn't reach the match. You weren't penalized.` **Search again** | Search again | `RK-04` | n/a | n/a |

### 3.2 Queue refusals

| Code | Copy | Action |
|---|---|---|
| `QUEUE_NOT_ELIGIBLE` (with `data.failed`) | The `RK-01` checklist | Play Casual |
| `QUEUE_PARTY_NOT_ALLOWED` | `Ranked is solo. Leave your party to queue.` | **Leave party** |
| `QUEUE_PARTY_TOO_LARGE` | `Your party is too big for this mode.` (team modes, FUTURE) | n/a |
| `QUEUE_ALREADY_JOINED` | Silently show `RK-04` | n/a |
| `QUEUE_MODE_UNAVAILABLE` | `RK-15` | n/a |
| `BUSY` | `You're already heading into a match.` | n/a |
| `PROFILE_NOT_READY` | `Loading your stuff…` | Retry when ready |
| `RATE_LIMITED` | `One sec…` | Button locks 2 s |

## 4. Ranked results content

The screen order is in [POST_MATCH_UX](POST_MATCH_UX.md) §2; Ranked adds these beats after the scoreboard.

| ID | Beat | Spec |
|---|---|---|
| `RK-20` Rating change | The rank slip on the rewards sheet (Screens/Match/RankedResult, 2026-10-18) | `GOLD II · +16` and the place (`3rd of 8`). Negative deltas in ink with "−", never red. The raw rating is never shown; only the delta and the progress through the division ([RANKED_SYSTEM](../architecture/RANKED_SYSTEM.md) §3, §6) |
| `RK-21` Rank progress | Rank bar fills or drains to the new rating within the division; division notches | Drains are shown honestly but quickly (≤ 600 ms) |
| `RK-22` Promotion | New division or tier | ≤ 3 s, skippable after 1 s: the crest is re-carved with candle light, `GOLD III` stamp. Tier promotions get the full beat; division promotions a shorter one |
| `RK-23` Demotion | Dropped a division | Quiet beat: the crest dims and resettles; `Silver I. You'll climb back.` No shake, no red, no sad trombone |
| `RK-25` Withheld / clamped | Insufficient participation (no gain), abandon, small lobby (unrated) | Plain reason line: `Not enough action this match. No rating gained.` / `Left early: counted as last place.` / `Fewer than 4 players: this match was unrated.` |
| `RK-26` Placement matches | New season or new player | `Placement 3 / 5` instead of a crest; after the last one, a reveal of the starting rank (crest carve) |
| `RK-27` Next action | `Closed` | **Play again** (primary, requeues directly from the match server) / **Return to Hub**. [POST_MATCH_UX](POST_MATCH_UX.md) §5.2 |

## 5. Ranked loadout

Same picker as Casual ([LOCKER_AND_MASTERY_UX](LOCKER_AND_MASTERY_UX.md) §2) with the Ranked theme, and three differences: the roster ring of arrived players stays visible along the top; no "Change" after the timer's last 3 s (prevents last-second swaps reading as glitches); locked attacks show their requirement only (no unlocks in a match).

## 6. Rank crests (SPEC concept; art in Blender/Figma)

| Tier | Crest concept | Divisions |
|---|---|---|
| Bronze | Carved wooden lantern crest | I / II / III shown as one, two, three carved notches (shape, not colour) |
| Silver | Wrought-iron crest | same |
| Gold | Gilt crest with a Curl | same |
| Platinum | Moonstone crest | same |
| Diamond | Faceted crystal crest | same |
| Master | Crest whose carved eyes glow | rating band, no divisions |
| Nightmare | Dark crest with a lit Curl | rating band, no divisions |
| Spookside Legend | Crowned crest with a lit Curl | open top rating band |

III is the entry division within a tier and I the top one (owner-locked 2026-10-18). Below Bronze the player is Unranked during the 5 placements. Until the art ships, `UX/RankedView.BADGES` maps every rank to image id 0 and the runtime draws an ink/text badge.

Names and thresholds are TUNABLE; crests are keyed by tier id, never by threshold.

## 7. Seasons

- The Ranked panel always shows `Season {n} · {days} left`.
- Season end: a one-time Hub card (seen-flag) with the final and peak rank and the season reward (content FUTURE, Q-08). Soft reset copy: `New season. Your rank starts closer to the middle.` No countdown pressure before the end.
- Historical seasons are read-only in Leaderboards and Profile.

## 8. Follow-ups raised here

F-03 (first-time "Ranked is open" seen-flag), F-09 (tutorial skip intent for returning players). [IMPLEMENTATION_HANDOFF](IMPLEMENTATION_HANDOFF.md) §3.
