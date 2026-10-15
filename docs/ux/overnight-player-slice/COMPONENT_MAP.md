# Runtime UI component map (player slice)

> **Updated 2026-10-14:** public Casual now runs inside the Hub server. PLAY joins that server's own round and never travels: no "Finding server", "Teleporting", travel card or auto-join on arrival for Casual; Play again is **Play next** (the next same-server round) and Back to Hub stays on the same server. Travel states here still apply to Ranked and Custom. Canonical: [HUB_HOSTED_CASUAL](../../architecture/HUB_HOSTED_CASUAL.md).


How the slice's screens should be built in `src/client`, what each piece reads and sends, and the data contracts the runtime still has to publish. Part of the [overnight player-slice spec](README.md). It follows the project's two-phase bootstrap: one controller per UI area in `src/client/Controllers/` with `init` (wiring, no yields) and `start` (loops), pure logic in `src/shared/UX/` with headless specs.

**Figma gate (LOCKED):** no production GUI before its Figma screen is approved. Anything built before approval is visibly labelled TEMP in code and on screen (as `TEMP_MapPresentation` already is). The pure modules below are allowed now.

## 1. Layers

```
src/shared/UX/                 pure, headless-tested (exists on this branch unless marked NEW)
  Countdown          server-deadline timers ("0:42", "2h 15m", Starting now)
  FocusGraph         validates a screen's controller focus contract
  SliceFocusMaps     the focus contracts of every interactive slice screen
  MatchScreens       phase/staging/completion → screen id; post-match decision buttons
  ResultsViews       (I) Top 3, scoreboard and reward view models from the frozen result
  SequenceRegistry   (I) intro/outro/graduation sequence caps
  NEW later: KeepHudView (score strip from the score snapshot), NextUp (Hub card picker),
             FallbackLadder (lesson hint timers), PlatformClass (phone/tablet/desktop/TV)

src/client/UI/                 NEW: engine-side component layer (TEMP until Figma approval)
  UiRoot             one ScreenGui per layer, safe-area insets, UIScale from settings
  InputMode          last input type → glyph set and focus visuals
  Focus              applies SliceFocusMaps to GuiObjects (NextSelection*), owns Back,
                     suspends gameplay actions while a modal screen has focus (OPS-16)
  Components         Btn/Primary, Btn/Secondary, Btn/HUDPlay, Glyph/Input, Chip/Currency,
                     Card/Monster, Card/Attack, Row/Score, Progress/Ink, Note/Ink,
                     Toast/Stamp, Banner/Inline, Skeleton, LoadingMark (carved eyes)

src/client/Controllers/        NEW controllers (two-phase bootstrap)
  SettingsController     load settings → PresentationSettings.set + UiRoot scale/motion
  PlatformController     requires Platform/PlatformClient; one PlatformPush listener;
                         routes topics: staging, graduation, teleportFailed, party
  LoadingController      LD-01 / LD-02 / LD-04 / LD-GRAD cards and the teleport GUI
  HubController          HUB-01, CG status line, CG-10, HUB-11P (Hub place only)
  BeginnerController     BEG-01, FTUE-02, FTUE-L prompts (Beginner place only)
  MatchFlowController    MatchState watcher → MatchScreens → shows LS/MT/HUD/PM screens
  LoadoutController      LS-01/02/03/05, JIP-01 (RequestLoadout)
  MatchHudController     HUD-K, TIP-* slot, touch cluster binding
  ResultsController      PM-01…PM-40, BEG-04, GRAD-00 (consumes the results publication)
  GraduationController   GRAD-01 sequence, graduation.complete once
  SettingsScreenController  ST-01 overlay on every place
  ErrorPresenter         toast/banner/inline routing for ERR-* (one queue, max 3)

Existing, kept: PresentationController, MapPresentationController (cinematics, TEMP cards),
GameplayController (prediction), DevChatController (DEV only).
```

**ScreenGui layering (DisplayOrder, low → high):** HUD 10 · Hub/Beginner HUD 10 · menus and select screens 20 · results 30 · TEMP_MapPresentation 50 (exists) · loading/travel 80 · toasts/banners 90 · DEV banner (exists, developer-only). Every ScreenGui uses the safe-area insets (verify `ScreenInsets` behaviour in Studio); only full-bleed art ignores them.

## 2. Screen → owner → data → intents

| Screen | Controller | Reads | Sends | Data status |
|---|---|---|---|---|
| `LD-01` loading | LoadingController | first successful `query.*`; `PROFILE_NOT_READY` answers | `query.state` / `query.hub` / `query.beginner` polls (≤ 1 / 2 s) | I (no push for readiness) |
| `FTUE-02` first pick | BeginnerController | `MonsterCatalog`; `query.beginner.tutorial` | `RequestLoadout` (Waiting/Loadout, or one change after a late admission; answers ok even when the write is refused, OPS-43) → `loadout.save` (F-07) | **M** save outside a match |
| `FTUE-L` lessons | BeginnerController | `query.beginner.tutorial { stage, index, total, progress }`; `InputBindings` | none (server-observed events) | **M** stage events (OPS-01) |
| `BEG-01` Beginner HUD | BeginnerController | `query.beginner` (`next`, `levelsToGo`, `matchRunning`); `MatchState` | `beginner.next` | I (`next` is always `tutorial` today, OPS-44) |
| `GRAD-00` / `LD-GRAD` | ResultsController / LoadingController | push `graduation { pending, leaving }`; push `teleportFailed` | none (the server re-sends the teleport every 2 s, OPS-41) | I |
| `GRAD-01` | GraduationController | push `graduation { pending }`; `query.hub.arrival` | `graduation.complete` (once) | I |
| `HUB-01` | HubController | `query.hub` (profile, currentGame, party, readOnly, actions) | `casual.join` | I |
| `CG-10` / `HUB-11P` | HubController | `casual.join` answer; push `staging teleporting`; Play Again marker | `casual.join` | I (marker API: verify) |
| `LD-02` / `LD-04` | LoadingController | push `staging` (`teleporting`; `returning` only on the 45 s auto-return, so after a Play again / Back to Hub press the client shows `LD-04` itself); `MapCatalog`/`ModeCatalog` | none | I |
| `LS-01…05`, `JIP-01` | LoadoutController | `MatchState.Phase/PhaseEndsAt`; character `mon`/`atk`/`skn`; catalogs; push `staging quickLoadout` | `RequestLoadout` | I (ready signal **M**) |
| `MT-01` | MapPresentationController (exists) + MatchFlowController | `MatchState` | none | I (Loading cover **M**) |
| `HUD-K` | MatchHudController | `MatchState.PhaseEndsAt`; pumpkin `holder`; character `abCd`/`dCd` changes; **score snapshot (§4)** | none | **M** scores, heat |
| `PM-01…30` | ResultsController | `MatchState.Completion`; **results publication (§4)** | none | **M** |
| `PM-40` | ResultsController | push `staging postMatch { options, returnsAt }`; party role (**M** on Match servers, OPS-40) | `hub.return`, `ranked.playAgain` (not in slice) | I (party variant M) |
| `BEG-04` | ResultsController | `MatchState.Phase == Closed` | `beginner.next` | I |
| `ST-01` | SettingsScreenController | `query.hub.settings` (Hub only) | `UpdateSettings` (Beginner/Match only) | **M** read/write elsewhere (OPS-08) |

## 3. Client-side rules every controller follows

1. **Never compute what the server owns.** Eligibility, rewards, placements, scores, level changes and routing come from the server; the client only formats them.
2. **Deadlines are server timestamps.** Count with `Countdown.secondsLeft(deadline, workspace:GetServerTimeNow())`. A past deadline is a state ("Saving your rewards…"), never an error (OPS-09).
3. **Phase beats staging.** On a Match server, `MatchState.Phase` changes instantly and staging rides a 2 s tick, so `MatchScreens.screen` decides from the phase and uses staging only for `quickLoadout`, `returning`, `postMatch` options and the flow.
4. **One request per press.** Buttons show the loading mark while a request is in flight; 10 s timeout → `ERR-21`.
5. **Full settings table on every save** (the server replaces the table). Apply locally first.
6. **Modal screens own the controller.** While `LS-*`, `PM-*`, `ST-01` or `GRAD-01` has focus, gameplay actions must not fire (B is also Dash). Verify in Studio how client-side changes to the `GameplayInput` context behave under Server Authority before relying on them.
7. **Inputs held across a screen change are ignored** until released (no accidental PICK/READY/skip from a button mashed during loading).
8. **TEMP UI is labelled TEMP** until its Figma frame is approved.

## 4. Data contracts the runtime must publish (asks for the local lane)

These are the smallest additions that unblock the slice's player-facing screens. Names are proposals; the shapes are what the screens need. None exists today.

### 4.1 Score snapshot (Keep HUD, OPS-04)

Replicated during `Live` at ≤ 4 Hz, only when it changes (attributes on `ReplicatedStorage.MatchState` or a small push):

```
score = {
  -- no target: Keep is timer-based since 2026-10-14 (SCORE_TARGET removed; the HUD shows the score alone)
  leader = { userId, score },                -- score in seconds, 0.1 precision
  top = { { userId, score }, ... },          -- up to 4, ordered by the same rule as MatchResult.place
  -- every client also needs its own score; either the full list (≤ 16 entries) or a per-player
  -- attribute on the character ("score") is fine.
}
```

### 4.2 Pumpkin heat stage (Lit Fuse presentation, OPS-05)

One integer attribute on the pumpkin, `heat` 0–4 (cool, warm, hot, critical, burst), updated on stage change only. Presentation only; never shown as a number.

### 4.3 Results publication (PM screens, OPS-03, OPS-11)

Pushed to every rostered player at `Ending` (frozen result) and per player once settlement finishes (or when the hold expires):

```
results = {                                  -- at Ending, same for everyone
  matchId, mode, map, completion,            -- completion: "timer" | "scoreTarget" | "aborted" (Keep: never "scoreTarget")
  winnerUserId?,                             -- for "scoreTarget" (never set for timer-based Keep)
  topThree = ResultsViews.topThree(result),  -- + display names (players may have left)
  scoreboard = ResultsViews.scoreboard(result), -- + display names
  entrants = #result.entries,
}
rewards = {                                  -- per player, after settlement
  official, lines,                           -- ResultsViews.rewards(summary), minus passXp while no pass runs
  levels = { from, to, reachedGraduation }?, -- from MatchSettlement.Summary.levels
  mastery = { monster, from, to, xp }?,      -- from Summary.mastery
  withheld = { reason },                     -- plain reasons
}
```

### 4.4 Settings on every place (OPS-08)

`settings.get` → the sanitized table; `settings.update { partial }` → merged, sanitized, saved; both valid on Hub, Beginner and Match through the platform gateway. New keys: `AmbienceVolume` (0–1, default 1).

### 4.5 Smaller asks

| Ask | For | Status |
|---|---|---|
| `loadout.save { monster, attack, skin }` on every role | `FTUE-02`, a future Hub Locker (F-07) | M |
| Tutorial stage events, `AttackDemonstrated` per attack | `FTUE-L` (OPS-01) | M |
| Ready signal → `Staging.loadoutDeadline` | `LS-03` ready count (F-06) | M |
| Republish `PhaseEndsAt` when the Rewards hold extends it | `PM-30` (OPS-09) | M |
| Hub social mode with monster presentation | `HUB-01` (OPS-06) | M |
| `Beginner.MatchesPlayed` incremented at settlement | analytics, `Onboarding` (OPS-07) | M |
| Parties survive a match (kept through the Match server, or re-formed on return) | playing together; the `PM-40` party variant (OPS-40) | M |
| `RequestLoadout` reports a refused profile write | honest `FTUE-02` / `LS-01` saves (OPS-43) | M |
| Admit Casual arrivals in `Locked`…`Countdown` as joiners | PLAY reliability (OPS-36) | M |
| Back off the graduation re-send loop after repeated failures | `GRAD-00` (OPS-41) | M |
