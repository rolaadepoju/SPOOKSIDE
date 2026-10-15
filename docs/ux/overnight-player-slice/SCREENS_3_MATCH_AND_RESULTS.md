# Screens 3: Keep HUD, ending, Top 3, scoreboard, rewards, Play Again

> **Updated 2026-10-14:** public Casual now runs inside the Hub server. PLAY joins that server's own round and never travels: no "Finding server", "Teleporting", travel card or auto-join on arrival for Casual; Play again is **Play next** (the next same-server round) and Back to Hub stays on the same server. Travel states here still apply to Ranked and Custom. Canonical: [HUB_HOSTED_CASUAL](../../architecture/HUB_HOSTED_CASUAL.md).


Part of the [overnight player-slice spec](README.md). Same 13-field blocks; runtime facts from `feb2b5c`; **I** implemented, **M** missing. Copy keys: [COPY_DECK.md](COPY_DECK.md). Focus contracts: [INPUT_MATRIX.md](INPUT_MATRIX.md) and `src/shared/UX/SliceFocusMaps.luau`.

Screens here: `HUD-K` Keep HUD (with `TIP-*` and `JIP-03` slots) · `PM-01` Ending stamp · `PM-05` Outro placement chip · `PM-10` Top 3 · `PM-20` Scoreboard · `PM-30` Rewards · `PM-40` Play Again / Hub decision · `HUB-11P` Play Again arrival.

## Timeline these screens render against

Server phases and default durations (`MatchLifecycle.DEFAULT_DURATIONS`, I). The UI reads `ReplicatedStorage.MatchState` `Phase` and `PhaseEndsAt` (server wall time) and never hardcodes a number below.

```
Live 240 s by default (DevLiveSeconds off the platform: 40 s on the dev Beginner yard); timer-based
                   since 2026-10-14: no score ends the round, the highest score at the timer wins
 → Ending 1 s      result frozen; settlement starts on its own thread      PM-01 stamp
 → Outro 5 s       Crooked Suburb outro (authored 4.2 s, then held black)  PM-05 chip
 → Podium 7 s                                                             PM-10 Top 3
 → Scoreboard 6 s                                                         PM-20
 → Rewards 8 s     may hold ≤ 30 s past its deadline while settlement runs PM-30
 → Closed          Match place: 45 s choice window, then auto-return       PM-40
                   Beginner place: no window; Level 5 → graduation; others stay
```

Two runtime facts every results screen must handle:

1. **No results data reaches the client today** (no remote, no push, no attribute carries the frozen result, the reward summary, level changes or a winner). Every `PM-*` screen below depends on the **results publication** contract in [COMPONENT_MAP.md](COMPONENT_MAP.md) §4. That is the single biggest blocker of the post-match slice (OPS-03).
2. During the settlement hold, `PhaseEndsAt` is **not** republished, so the client sees a Rewards deadline already in the past. The Rewards screen treats a past deadline as "still saving", never as an error (OPS-09).

---

## HUD-K Keep the Pumpkin HUD

| Field | Spec |
|---|---|
| **Purpose** | Answer three questions at a glance, on a phone, mid-chaos: who has the pumpkin, who is winning and by how much, and how long is left. Everything else stays out of the way. |
| **Player state** | Match phase `Live` (rostered, or joined in progress). Also shown, minimal, during `Countdown` (timer area shows 3-2-1, owned by the presentation cards). |
| **Hierarchy** | 1. **Score strip** top-centre: the leader's portrait + score, the player's own score (always, highlighted), shown alone with no target denominator (Keep is timer-based since 2026-10-14); up to 3 rival pips. 2. **Time left** next to it (`2:10`); in the last 30 s it switches to its "final" state. 3. **Carrier state**: when the player carries, their own score chip glows objective orange and ticks; when someone else carries, that player's world marker (beacon, I) is the signal; when loose, a "Loose!" marker on the pumpkin (world space) and an edge arrow if off-screen. 4. Ability and dash cooldown rings on their buttons/glyphs. 5. Transient slots: `TIP-*` (top-centre under the strip, 3 s), `JIP-03` banner, out-of-bounds note. |
| **Primary action** | Gameplay (no UI button is primary). |
| **Secondary actions** | Settings overlay (pause-free) from the menu button / Start-adjacent binding; the game never pauses. |
| **Copy** | `hud.timeLeft` "{time}" · `hud.final` "Last 30 seconds!" (stamp, once) · ~~`hud.target` "/ {target}"~~ (retired 2026-10-14: Keep has no target) · `hud.you` "You" · `hud.loose` "Loose!" · `hud.carrying` "You have it!" (first carry of a match only) · `hud.oob` "Fell off! You'll be right back." (= `tip.fell` on first occurrence) · tips `tip.*`. |
| **Error state** | Score data missing (publication not built or stale > 2 s): hide the strip's numbers and show only time left and the carrier markers; never show zeros that look real. Phase timer missing (`PhaseEndsAt` −1): hide the clock. Connection loss is Roblox's own screen. |
| **Controller** | No focusable nodes in play. The settings overlay has its own contract (`ST-01`). Glyph hints on the attack/dash/grab glyph cluster show the active pad's glyphs (Y attack, B dash, X grab, A jump; `InputBindings`). |
| **Landscape phone** | Score strip top-centre at ≤ 44 pt tall, inside the safe area and clear of Roblox's top-bar buttons; time left on the strip's right. Touch cluster bottom-right: Jump (largest), Dash left of it, Grab above-left (charge ring while held), Attack above (cooldown ring + attack icon); thumbstick bottom-left (dynamic origin). Centre 60% × 60% holds no persistent UI. `MobileButtonSize` scales the cluster (Small/Default/Large). Touch buttons are not bound today (`InputContexts` comment: bound by the production HUD, M). |
| **Accessibility** | The player's own row is marked by outline + "You", not colour. Carrier = beacon + orange chip + a "carrying" icon (shape). Last-30 s state uses a stamp and a sound with a caption, no flashing; pulses ≤ 1 Hz. Lit Fuse heat is shown **only on the pumpkin** (LOCKED: no numeric heat UI). Reduced Flash: no full-strip flash on score changes, only the number stamp. Reduced Motion: numbers update without count-up. |
| **Transition in / out** | In: `GO!` at `Live` (TEMP card today) → strip deals in (200 ms). Out: `Ending` → the strip freezes and fades under the `PM-01` stamp. |
| **Runtime data** | Phase timer: `MatchState.PhaseEndsAt` during `Live` (I). Target: none (`KeepThePumpkin.SCORE_TARGET` removed 2026-10-14; Keep is timer-based). Carrier: `workspace.Pumpkin` attribute `holder` (I, 0 = loose). **Per-player scores and the leader: M** (no attribute, no leaderstats, no remote; OPS-04). Attack cooldown: character attribute `abCd` changes on use (I) but is written in the server simulation's `time()`, not server wall time, so the ring runs locally for the attack's catalog `COOLDOWN` from the moment `abCd` changes (OPS-10). Fuse heat for the pumpkin's visual heat states: **M** (`LitFuse` state is server-only; OPS-05). |
| **Analytics** | Proposed `ux_tip_shown { tipId, matchIndex }`, `ux_first_possession { matchIndex, secondsIntoLive }` (server). |

### First-time tips (`TIP-*`) inside the HUD

Unchanged from [FTUE_AND_BEGINNER](../FTUE_AND_BEGINNER.md) §5 except: tips run in Beginner matches and the first 3 official Casual matches after graduation; ≤ 1 per 20 s, ≤ 4 per match, never in the first 3 s of `Live` or the countdown. Until persisted seen-counts exist (F-03, M), counts are session-scoped. `TIP-08` uses the catalog attack name: "Try your {attack}!" (never "hit").

---

## PM-01 Ending stamp

| Field | Spec |
|---|---|
| **Purpose** | Make the end unmistakable in under a second and tell everyone *why* it ended. |
| **Player state** | Phase `Ending` (1 s). Result frozen on the server; settlement started. |
| **Hierarchy** | A stamp over the frozen frame: `TIME!` when `Completion == "timer"` (every Keep round: Keep is timer-based since 2026-10-14); `WINNER!` with the winner's name on a second line when `Completion == "scoreTarget"` (only for a future mode with a score target; Keep never completes this way). Ink-plum darken behind (never white). |
| **Primary action** | None. |
| **Secondary actions** | None. |
| **Copy** | `pm.time` "TIME!" · `pm.winner` "WINNER!" · `pm.winnerName` "{name}" (second line) · fallback `pm.over` "MATCH OVER!" when the winner is not known. |
| **Error state** | Winner not published (M): show `MATCH OVER!`. Aborts happen only from `Waiting` straight to `Closed` (Ranked load timeout), so this screen never sees one; `PM-37` shows at `Closed`. |
| **Controller** | No nodes. Inputs pressed during the stamp do not carry into the next screen. |
| **Landscape phone** | Stamp centred at `type/display-xl` (40 pt), name at `heading-m`, both inside the safe area. |
| **Accessibility** | Reduced Flash: no darken frame, stamp only. Reduced Motion: stamp appears without overshoot. Sound (bell) has a caption with Subtitles on. |
| **Transition in / out** | In: HUD freezes. Out: `Outro` starts the map outro; the stamp fades with the first cut. |
| **Runtime data** | `MatchState.Completion` (I: `scoreTarget`/`timer`/`aborted`; Keep publishes `timer`). Winner's user id: **M** (part of the results publication). |
| **Analytics** | None client-side; server `match_completed` (I). |

## PM-05 Outro placement chip

| Field | Spec |
|---|---|
| **Purpose** | Let every player know their own placement during the outro, before the podium makes them guess. |
| **Player state** | Phase `Outro` (5 s; the Crooked Suburb outro is 4.2 s and then holds its last black frame until `Podium`). |
| **Hierarchy** | UI hidden except one small chip bottom-centre: "You placed 4th of 12". |
| **Primary action** | None. |
| **Secondary actions** | Local skip to Top 3 after 1 s (any button / tap). |
| **Copy** | `pm.placed` "You placed {placement} of {total}" (ordinal through localization). |
| **Error state** | Own placement unknown (no publication, or the player joined after Live and has no entry): no chip. |
| **Controller** | No nodes; any button skips after 1 s. |
| **Landscape phone** | Chip bottom-centre above the home indicator, ≤ 1 line. |
| **Accessibility** | Static chip; no animation beyond a fade. |
| **Transition in / out** | In: with the outro's first cut. Out: `Podium` (or local skip) → `PM-10`. |
| **Runtime data** | Own placement and entrant count: **M** (results publication). Outro sequence: I (authored, Studio-verified single client). Skip: **M** (`SequenceRegistry` `skippable` is never read; a local skip must cancel the outro and restore the camera through `SequencePlayer`). |
| **Analytics** | Proposed `ux_results_skipped { step = "outro" }`. |

## PM-10 Top 3

| Field | Spec |
|---|---|
| **Purpose** | Celebrate the top three, with first clearly strongest, in one short moment that the whole server shares. |
| **Player state** | Phase `Podium` (7 s). |
| **Hierarchy** | 1. 3D podium at the end of the outro: 1st centre/highest, 2nd left, 3rd right, each in their equipped skin and default pose. 2. Labels per slot: placement stamp, display name, score (seconds, 1 decimal) and one notable stat. 3. If the player is not top 3: a small card bottom-right "You placed 7th of 14". |
| **Primary action** | None. |
| **Secondary actions** | Local skip to the scoreboard (A / Enter / tap). |
| **Copy** | `pm.place.1` "1st" · `pm.place.2` "2nd" · `pm.place.3` "3rd" · `pm.stat.longestHold` "Longest hold {seconds}s" · `pm.stat.steals` "{n} steals" · `pm.placed`. |
| **Error state** | Fewer than 3 entrants: empty steps stay dark (no fake entries). Publication missing: skip straight to the scoreboard's fallback. Skin missing: generic presentation fallback (I in `PresentationRegistry`). |
| **Controller** | No nodes; A advances; hold A 0.5 s skips all results. |
| **Landscape phone** | Labels under each monster at `heading-s`; names truncate at 14 characters with an ellipsis; the "you placed" card in the bottom-right thumb zone. |
| **Accessibility** | Placement is a numeral stamp, not colour. Reduced Camera Motion: fixed wide shot, no orbit. Reduced Flash: no podium flare. |
| **Transition in / out** | In: from the outro's held frame. Out: `Scoreboard` → paper card slides up (`PM-20`). |
| **Runtime data** | `ResultsViews.topThree` view model (I, pure, never called at runtime) fed by the published result (**M**). Notable stat: `longestPossession`, `steals` exist on the result entry (I). Podium scene: **M** (no authored podium; `SequenceRegistry` generic cap 8 s is longer than the 7 s phase, OPS-12). |
| **Analytics** | Proposed `ux_results_skipped { step = "podium" }`. |

## PM-20 Scoreboard

| Field | Spec |
|---|---|
| **Purpose** | The full, fair account of the match: every player, in order, with the player's own row impossible to miss. |
| **Player state** | Phase `Scoreboard` (6 s), or reached early by local skip. |
| **Hierarchy** | Header (one line: mode · map) → up to 16 rows: place, portrait + name, monster icon, score, pumpkin time (desktop/TV; behind **Details** on phone) → own row with candle border, pinned at the bottom if it would scroll off. Players who left: dimmed with "Left". |
| **Primary action** | **Continue** (local advance to Rewards). |
| **Secondary actions** | **Details** toggle (phone); select a row → public profile card is P1 (not in the slice). |
| **Copy** | `pm.sb.header` "{mode} · {map}" · `pm.sb.left` "Left" · `pm.sb.details` "Details" · `pm.continue` "Continue". |
| **Error state** | No publication: show `PM-38` "Results are on their way" for the remaining phase time and move on; never an empty table. |
| **Controller** | Initial focus: the player's own row (read-only focus stop), then **Continue**. Up/down moves between own row and Continue; Back = action `advance`? No: Back does nothing on results (reason: server-paced, screen is timed). |
| **Landscape phone** | 16 rows × 20 pt + 28 pt header = 348 pt, fits 390 pt with the safe area and at 640 × 360 in compact mode (rows 18 pt, `type/caption` 13 pt); names truncate at 14 characters; no horizontal scroll. TV: two columns above 12 players. |
| **Accessibility** | Own row = border + "You" tag. Text ≥ 13 pt at UI Scale 0.8. Left rows also carry the word "Left", not only dimming. |
| **Transition in / out** | In: card slides up over the podium (Reduced Motion: fade). Out: `Rewards` or Continue → `PM-30`. |
| **Runtime data** | `ResultsViews.scoreboard` rows (I, pure) from the publication (**M**). Display names: client resolves from `Players` by userId (left players: the publication must carry the name; M). |
| **Analytics** | Proposed `ux_results_skipped { step = "scoreboard" }`. |

## PM-30 Rewards

| Field | Spec |
|---|---|
| **Purpose** | Show what this match earned, honestly and quickly, and celebrate level-ups. Settlement started at `Ending` and is normally saved before this screen appears; the screen only reveals. |
| **Player state** | Phase `Rewards` (8 s, may hold ≤ 30 s while settlement finishes), or reached early by local skip. |
| **Hierarchy** | Reveal order (LOCKED): XP bar (+ amount, level number) → Coins (stamps into the chip) → placement/objective breakdown (on focus/Details) → Monster Mastery candle row (+ amount) → Level Up stamp if any → `PM-30g` graduation beat if Level 5 was crossed in a Beginner match. **Hidden in the slice:** Pass XP (no pass runs), challenges and playtime lines unless their flags are on. Withheld reasons replace the lines when the player earned nothing. |
| **Primary action** | **Continue** (or wait). |
| **Secondary actions** | A / tap advances one beat; hold 0.5 s skips to the end state. |
| **Copy** | `pm.xp` "+{n} XP" · `pm.coins` "+{n} Coins" · `pm.mastery` "+{n} {monster} Mastery" · `pm.levelUp` "LEVEL {n}" · `pm.rankedGoal` "Level 10 opens Ranked" (only below 10 and only after graduation) · `pm.coinsNote` "Save Coins for attacks and style, coming soon." (first results only) · `pm.withheld.left`, `pm.withheld.passive` · `pm.saving` "Saving your rewards…" · `pm.nextIn` "Next game options in {time}". |
| **Error state** | Deadline in the past (settlement hold): show `pm.saving` with the blinking-eyes mark instead of a countdown (OPS-09). Summary missing for this player (relay, or publication not built): one line "Rewards added" and no numbers (settlement runs server-side whatever the screen does; nothing is lost). Custom (not in the slice): `pm.custom`. |
| **Controller** | Initial focus **Continue**; Back does nothing (server-paced, timed). A advances a beat; hold A skips all. |
| **Landscape phone** | One column of lines in the centre-left 60%; Coins chip top-right animates the stamp; Continue in the right thumb zone. Compact card after the first 5 official matches: all lines count up together (≤ 2 s). |
| **Accessibility** | Every amount is text; bars also show "320 / 450 XP". Reduced Motion: final values set with one stamp, no count-ups. Reduced Flash: no ink-darken on stamps. Sounds (coin clinks ≤ 6, level bell) all have visual twins; captions with Subtitles on. |
| **Transition in / out** | In: card slides up. Out: `Closed` → `PM-40` (Match place), `BEG-04` (Beginner), or `GRAD-00` (graduation pending). If the player skipped ahead, they wait here on the summary with `pm.nextIn`. |
| **Runtime data** | Settlement `Summary` (I server-side: `rewards`, `levels { from, to, reachedGraduation }`, `mastery { monster, from, to }`) → `ResultsViews.rewards` (I, pure, but it has no level, graduation or Mastery-level fields and shows a `passXp` line from `grants.battlePassXp` even though nothing is banked without a pass: OPS-11). Delivery to the client: **M**. |
| **Analytics** | Existing `match_rewards`, `level_up`, `mastery_level_up` (server, I). Proposed `ux_results_skipped { step = "rewards", mode }`. |

---

## PM-40 Play Again / Back to Hub (Match place)

**Brief (canonical):** the safe Casual Play Again is **Play Again → Hub → automatically reopen the Current Game flow**. Direct rematch does not exist (`Staging.options` gives Casual and Custom only `returnHub`; no Casual requeue path in `src/`, I). Do not build UI that implies a rematch.

| Field | Spec |
|---|---|
| **Purpose** | One obvious next step that keeps the player playing, with an equally clear way back to the Hub. |
| **Player state** | Phase `Closed`; staging push `postMatch { options, returnsAt }` (I on a configured Match place). `returnsAt` = `Closed` + 45 s (TUNABLE). |
| **Hierarchy** | 1. **Play again** (primary, right / A). 2. **Back to Hub** (secondary, left / B). 3. Line under them: "Back to the Hub in 0:24" (from `returnsAt`). 4. Party member variant (once the runtime can tell, OPS-40): buttons replaced by "Waiting for your party leader…" + **Leave party**. |
| **Primary action** | **Play again** → the client marks "play again" for the Hub (see "Carrying the choice") and sends `hub.return`; the card becomes "Finding your next game…". |
| **Secondary actions** | **Back to Hub** → `hub.return` with no mark. Doing nothing → automatic return at `returnsAt` with no mark (normal Hub arrival). |
| **Copy** | `pm.playAgain` "Play again" · `pm.backHub` "Back to Hub" · `pm.returning` "Back to the Hub in {time}" · `pm.findingNext` "Finding your next game…" · `pm.waitLeader` "Waiting for your party leader…" · `pa.leave` "Leave party". |
| **Error state** | `hub.return` fails or the teleport fails (`teleportFailed` push): inline "Couldn't get you to the Hub. Trying again…", then **Try again**; the automatic return also retries. `RATE_LIMITED`: button locks 2 s. Options missing (Beginner or unconfigured place): see `BEG-04` below; on an unconfigured Studio place nothing happens after `Closed`, so show only the results summary. |
| **Controller** | Initial focus **Play again**; left/right between the two buttons; Back = focus **Back to Hub** (Back never triggers travel by itself). Party-member variant: single node **Leave party**, Back = none (reason: the leader decides; timed by `returnsAt`). |
| **Landscape phone** | Both buttons ≥ 56 pt in the right thumb zone, Play again rightmost; the countdown line above them; the results summary stays visible behind on the left. |
| **Accessibility** | The countdown is text (no shrinking ring only). The primary is distinguished by fill and position, not colour alone. Reduced Motion: no button deal-in. |
| **Transition in / out** | In: replaces `PM-30` at `Closed`. Out: ink wipe into the travel card (`LD-04` "Heading back to the Hub…"); on Hub arrival with the mark → `HUB-11P`. |
| **Runtime data** | `staging` push `postMatch` with `options` and `returnsAt` (I); `hub.return` (I, any phase on a Match place); `teleportFailed` push (I). Party role: **M** on Match servers (they never adopt parties, so `query.state.party` is nil and `party.leave` answers `PARTY_NOT_MEMBER`, OPS-40); until then every player sees both buttons. `hub.return` pushes no staging, so `LD-04` is shown locally on the press. |
| **Analytics** | Proposed `ux_post_match_choice { matchType, choice (playAgain/hub/auto), secondsToChoose }`. |

### Carrying the choice across the teleport

The Hub must know the arrival came from **Play again**. Two ways; the first needs no server change:

1. **Client-carried (recommended for the slice):** before sending `hub.return`, the Match client stores a short-lived marker in a client-side teleport setting that survives teleports within the same game session; the Hub client reads and clears it on arrival. **Verify the exact API in the current Roblox documentation and in Studio before building** (the candidate is `TeleportService:SetTeleportSetting` / `GetTeleportSetting`). It carries no authority: the Hub still sends a normal `casual.join` that the server validates.
2. **Server-carried (later, runtime lane):** `hub.return { playAgain = true }` makes the Match server teleport with purpose `playAgain`, and the Hub's arrival push carries it. Needs `Intents` schema, `MatchHandlers`, `PlatformRuntime` changes (owned by the local lane).

The teleport data's `purpose` (probably readable by the arriving client, OPS-45) cannot tell the two choices apart today: `hub.return` and the automatic return both use `results`.

## HUB-11P Play Again arrival (Hub)

| Field | Spec |
|---|---|
| **Purpose** | Turn "Play again" into the next match with no extra decisions, while still landing safely in the Hub. |
| **Player state** | Hub arrival with the Play Again marker, or with a "joining" marker that the Match server never cleared (the arrival was refused, OPS-36); profile ready. |
| **Hierarchy** | Travel card stays up → straight into `CG-10` "Finding your next game…" with a 3 s **Cancel** → `casual.join` → `LD-02` travel. The plaza and HUD are not shown unless the player cancels or the join fails. |
| **Primary action** | None needed (automatic). |
| **Secondary actions** | **Cancel** (3 s window) → normal Hub (`HUB-01`), PLAY focused. |
| **Copy** | `pm.findingNext` · `cg.cancel` "Cancel" · `cg.missedStart` "That game started without you. Finding another…" (the bounced-arrival variant, OPS-36) · join failures as `CG-*` ([SCREENS_2](SCREENS_2_HUB_AND_PLAY.md)). |
| **Error state** | Any `casual.join` refusal or `MATCH_UNAVAILABLE`: drop to the normal Hub with the matching toast; the marker is cleared (no retry loop). `PROFILE_NOT_READY`: wait for ready (≤ 30 s), then join. Party member arriving with a marker: ignore the marker (only the leader starts games). |
| **Controller** | Initial focus **Cancel**; Back = action `cancel`. Timed (3 s), then the join is sent. |
| **Landscape phone** | Cancel in the right thumb zone under the "Finding your next game…" line. |
| **Accessibility** | The 3 s window is shown as text ("Joining in 3…"), not only a ring. Reduced Motion: no ring animation. |
| **Transition in / out** | In: travel card from the Match place. Out: `LD-02` to the next match, or `HUB-01` on cancel/failure. |
| **Runtime data** | Marker (client, see above). `casual.join` (I). `query.hub.currentGame` for the status (I). |
| **Analytics** | Proposed `ux_play_pressed { source = "postMatch" }` (the derived "Play again rate" in the closed-test telemetry plan). |

## BEG-04 Beginner post-match (Beginner place)

The Beginner place publishes **no** staging pushes and runs one match per server (I). After `Closed`, Level 1–4 players stay on that server indefinitely (read-only profiles are sent to the Hub whenever no match runs); Level 5+ are teleported to the Hub within about 2 s (graduation). So:

| Option | Behaviour |
|---|---|
| **Play again** (primary) | `beginner.next` → a public Beginner server Roblox picks (allowed in `Waiting` or `Closed`, I); not guaranteed fresh, it may be one whose single match already closed (OPS-42). Card: "Finding your next match…". |
| **Back to Yard** (secondary) | Dismiss results; `BEG-01` with PLAY (which also calls `beginner.next` while this server has no next match). |
| Party member | "Your party leader picks the next match" (`PARTY_NOT_LEADER`). |
| Graduation pending | Both replaced by `GRAD-00`. |

When consecutive matches on one Beginner server exist (C-20, M), **Play again** keeps the same label and the server picks the faster option; the UI does not change.
