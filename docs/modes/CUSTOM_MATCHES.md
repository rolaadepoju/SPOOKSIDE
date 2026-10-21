# Custom Matches

Private games among friends, joined by a short code: **Keep the Pumpkin** on Crooked Suburb or Last
Train, or **Capture the Pumpkin** on Last Train. Rules from
[PLACE_AND_MATCH_ARCHITECTURE §7](../architecture/PLACE_AND_MATCH_ARCHITECTURE.md) stay locked:
2–16 players, the code maps server-side to a reserved `Match` server, and **a Custom grants no
progression of any kind**. One code is one **session**: the same lobby, host and friends play round
after round until they leave.

Status (2026-10-21): mode/map selection and the persistent session (results → PLAY AGAIN / CHANGE
MODE / CHANGE MAP / BACK) are implemented and covered by headless specs
(`tests/CustomSession.spec.luau`, `CustomMatches.spec`, `CustomGames.spec`,
`PlatformCasualCustom.spec`). Create and join by code with two real accounts was seen live on
2026-10-19 (LAUNCH_DASHBOARD). **Not yet verified live:** the mode/map change on a reserved server,
three consecutive rounds, and Capture as a Custom (needs four real accounts; the private dev
universe's `devMinPlayers` lets one developer start it).

## Flow

1. **Hub → CUSTOM.** PLAY's mode card (CASUAL · RANKED · CUSTOM) opens a Hub book
   (`Screens/Hub/CustomPanel`). Shown only while `query.hub` reports `customs.enabled`; never in the
   Yard.
2. **CREATE.** The host picks the **mode**, the **map** (only maps the Match place runs for that mode),
   the mode's own length preset and the player limit; the panel shows the mode's one-line rules and
   its real start minimum. Everything comes from `custom.options` → `CustomGameConfig.options` (one
   rule: `CustomGameConfig.maps` → `MatchMapRules.refusal(…, "Custom")`); no client list exists.
   `custom.create` validates the config, reserves a `Match` server, claims a code in MemoryStore
   (`customs` `c:<CODE>`, TTL `custom.codeTtlSeconds` = 3600 s), registers the directory entry and
   **sends the host there** (seat held). If the host's trip cannot start, the answer still carries
   the code so they can JOIN it.
3. **JOIN.** The player types the code (TextBox: keyboard, phone keyboard, or a controller's virtual
   keyboard). `custom.join` normalizes it (case-insensitive), checks expiry, closed, friends-only,
   capacity with seat holds, then teleports. Rate-limited (`customJoin`: burst 5, 10/min).
4. **Custom lobby** on the reserved server (`Screens/Match/CustomLobbyScreen`, the match screens'
   Waiting view when `MatchState.MatchType == "Custom"`): code to share, roster with HOST badge, mode,
   map, limit and length (the host picks, everyone reads), the rules line, START (host) and LEAVE.
5. **START** (host only, ≥ the mode's minimum) → the normal staging → READY → round → results flow.
6. **Results** (`Screens/Match/Postmatch`, `PostmatchView.customChoice`): PLAY AGAIN, CHANGE MODE and
   CHANGE MAP (host), PLAY AGAIN and BACK TO SPOOKSIDE (everyone). The host's choice reopens the
   lobby for everyone still here (CHANGE MODE / MAP puts focus on that setting); a guest's PLAY AGAIN
   only says "I'm in". Without a choice the lobby reopens by itself after `RESULTS_SECONDS` (45 s).
   BACK TO SPOOKSIDE (`custom.leave`) is that player's own trip; nobody else is sent anywhere.
7. **The next round** starts fresh in the lobby (step 4): same code, host and friends.

## Mode and map matrix

| Mode | Maps | Start minimum | Lengths (Standard = the official round) |
|---|---|---|---|
| Keep the Pumpkin | Crooked Suburb, Last Train | 2 | Short 2:00 · Standard 4:00 · Long 8:00 |
| Capture the Pumpkin | Last Train only | 4 | Short 5:00 · Standard 8:00 · Long 12:00 (regulation; then Last Stand and overtime) |

Capture on Crooked Suburb does not exist (MapCatalog: Crooked Suburb supports Keep only), so it is
never offered and a forged request is refused. Capture keeps its own rules: Lit Fuse off (a config
asking for it is refused), two teams, the home rule, Last Stand and overtime; only the regulation
length follows the preset (`MatchService` `customCaptureRules`). Ranked Capture stays off
(`ranked_capture_the_pumpkin`). Options and checks: `CustomGameConfig.options / modes / durations /
limitMin / minPlayers / usesLitFuse`.

## Session and rounds

The session (`Shared/CustomGames/CustomLobby`, pure) is separate from the round:

| | Session (stable) | Round (fresh each time) |
|---|---|---|
| Identity | the directory entry's `matchId`, the human code | `MatchService` round id (the first round reuses the entry's id, later rounds a new GUID) |
| Kept | host, members, code, seat holds, reconnect book, settings | nothing: roster, teams, readiness, scores, Capture state, results, rewards, settlement keys are new (`MatchService.beginRound`) |

States: `lobby` → START → `started` → round Closed → `results` → host PLAY AGAIN / CHANGE MODE /
CHANGE MAP or `RESULTS_SECONDS` → `lobby` … ; `closed` when everyone left between rounds, or an
unstarted lobby with players sat `IDLE_SECONDS` (900 s; the lobby warns in its last 2 minutes) — the
players still there are sent home with `CUSTOM_CLOSED`, the code retires.

| Rule | Where |
|---|---|
| Host = creator; host leaves (lobby, round or results) → next player by arrival order | `CustomLobby.leave` / `ensureHost` |
| Creator who never arrives keeps the seat 60 s (`HOST_GRACE_SECONDS`), then the first player here hosts | `CustomLobby.tick` (platform tick) |
| Session empties between rounds → `closed`: code retired, arrivals refused | `CustomLobby.leave`, `PlatformRuntime.matchHeartbeat` |
| A round closing never closes the session: the heartbeat keeps the code alive, the directory entry open | `PlatformRuntime.matchHeartbeat` |
| Started match drops below the minimum before the lock → lobby reopens, host starts again | `CustomLobbyHost.left` |
| The post-match hand-off (45 s → Hub) never runs for a live session; `closedAt` resets each round | `StagingPublisher.tickMatch` |
| A friend joining between rounds is a player of the next round (not a spectator) | `MatchAdmission.arrive` |
| Results → lobby: the runtime begins a fresh round in Waiting once settled; START waits for it (`CUSTOM_BUSY`) | `MatchService.step`, `CustomLobbyHost.start` |
| Match stays in Waiting until START; Live length = the host's preset | `MatchService.step` |
| Host changes and settings mirrored to the Hub-side record (mode, map, limit, friends-only host) | `CustomStore.updateLobby` |

## Host settings (safe basics only)

| Setting | Values | Notes |
|---|---|---|
| Mode | the matrix above | a change keeps the map if the new mode plays it there (else its first map), keeps the length preset, raises the limit to the mode's minimum |
| Map | the mode's maps | the new map is built beside the current one (`Match/CustomRounds`), swapped in when the fresh round begins; everyone respawns on it |
| Player limit | the mode's minimum (Keep 2, Capture 4) to 16, never below players present | becomes the entry's capacity |
| Length | the mode's three presets | clamped to ModePlatform's Custom range |

A mode or map change is **all or nothing** (`CustomLobbyHost.settings`): plan (pure) → build the map
(`Ports.CustomRounds.prepare`) → write the Hub-side record → commit lobby, entry and runtime. A failed
build or write changes nothing (the built map is discarded) and answers `SERVICE_UNAVAILABLE`. While
it runs the lobby is `pending`: START and other changes answer `CUSTOM_BUSY`. No other rule changes
in a Custom; there is no rules editor.

## Intents

| Intent | Role | Bucket | Notes |
|---|---|---|---|
| `custom.options` | Hub, Match | query | every mode with its maps, lengths and player range |
| `custom.create` | Hub | customCreate | config → reserve → code → host teleport |
| `custom.join` | Hub | customJoin | code text only |
| `custom.lobby` | Match | query | session snapshot (the screen opens from it) |
| `custom.settings` | Match | customLobby (8 burst, 40/min) | host only, lobby state only; `modeId`, `mapId`, `maxPlayers`, `duration` |
| `custom.start` | Match | customLobby | host only, lobby state only, ≥ minimum players, not mid-change |
| `custom.rematch` | Match | customLobby | results only: host reopens the lobby, a guest stays; repeats harmless |
| `custom.leave` | Match | queue | back to the Hub (this player only) |

Pushes: `customLobby` (each player's own view, `isHost` differs) on every change; the results'
`staging` push carries `options` (`Staging.customOptions`) and `returnsAt` (the lobby reopening).
Codes: `CUSTOM_NOT_HOST`, `CUSTOM_STARTED`, `CUSTOM_NEED_PLAYERS`, `CUSTOM_LIMIT_TOO_LOW`,
`CUSTOM_BUSY`, `CUSTOM_NOT_RESULTS`, `CUSTOM_CLOSED`. Analytics: `custom_created`, `custom_rematch`.

**Minimum to START:** the mode minimum (Keep 2, Capture 4). In the private dev universe only,
`devMinPlayers` (MatchMapRules.minPlayers) may lower it to 1 so one developer can run the loop. The
platform is inert in unpublished Studio places, so Customs cannot run there.

## Anti-farm (LOCKED)

A Custom grants 0 rating, 0 Coins, 0 Mastery, 0 challenge progress, 0 account XP, no stats, no
playtime credit, no leaderboard writes and no event/economy modifiers, in every round of a session.
`Meta/ProgressionPolicy` is the single rule: `Match/PlayerSettlement` returns `skipped` before
`MatchSettlement`, the post-match step or any relay, so a bonus hooked in after settlement (first win
of the day, daily bonuses, account XP) can never see a Custom. `Match/Eligibility`, `PostMatch`,
`ChallengeService`, `PlaytimeRewards`, `LeaderboardPolicy` and `RewardModifiers` refuse it again on
their own (defence in depth). The match type is the server's (directory entry), never a client's, and
every round of a session stays `Custom`. Proven by `CustomMatches.spec` "ANTI-FARM" and
`CustomSession.spec` (three rounds, each skipped).

## Needs live testing (private universe)

- CREATE as each mode; JOIN from a second Hub server lands in the same server; HOST badge and
  settings sync; START runs staging → round → results; PLAY AGAIN three times in a row.
- CHANGE MAP Keep/Crooked → Keep/Last Train (the new map builds, everyone respawns on it); CHANGE MODE
  Keep/Last Train → Capture/Last Train (teams, two pumpkins, 8:00).
- Host leaves in the lobby, mid-round and on the results → migration; the idle closeout sends players
  home with its line.
- Code entry on phone (on-screen keyboard) and controller (virtual keyboard); the results' four
  buttons on a phone and with a controller.

The panel and lobby are built from Midnight Paper & Ink primitives; there is no Figma frame for
them yet (UI inventory: NEAR). The seal icon is the existing `bell` glyph.
