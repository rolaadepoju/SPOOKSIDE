# Custom Matches

Private Keep the Pumpkin games among friends, joined by a short code. Rules from
[PLACE_AND_MATCH_ARCHITECTURE §7](../architecture/PLACE_AND_MATCH_ARCHITECTURE.md) stay locked:
2–16 players, the code maps server-side to a reserved `Match` server, and **a Custom grants no
progression of any kind**.

Status: implemented and covered by headless specs (`tests/CustomMatches.spec.luau`,
`CustomGames.spec`, `PlatformCasualCustom.spec`). **Not yet verified live across servers** (Hub →
reserved Match → Hub needs the private universe).

## Flow

1. **Hub → CUSTOM.** A "Custom" seal beside the Settings seal (the Gate Ticket keeps its four tabs,
   FINAL_PASS_V1_1 §2) opens a Hub book (`Screens/Hub/CustomPanel`). Shown only while `query.hub`
   reports `customs.enabled`; never in the Yard.
2. **CREATE.** The host picks the map (only maps the Match place runs: `custom.options` →
   `CustomGameConfig.maps` → `MatchMapRules.refusal(…, "Custom")`), the length preset and the player
   limit. `custom.create` validates the config, reserves a `Match` server, claims a code in
   MemoryStore (`customs` `c:<CODE>`, TTL `custom.codeTtlSeconds` = 3600 s), registers the directory
   entry and **sends the host there** (seat held). If the host's trip cannot start, the answer still
   carries the code so they can JOIN it.
3. **JOIN.** The player types the code (TextBox: keyboard, phone keyboard, or a controller's virtual
   keyboard). `custom.join` normalizes it (case-insensitive), checks expiry, closed, friends-only,
   capacity with seat holds, then teleports. Rate-limited (`customJoin`: burst 5, 10/min).
4. **Custom lobby** on the reserved server (`Screens/Match/CustomLobbyScreen`, the match screens'
   Waiting view when `MatchState.MatchType == "Custom"`): code to share, roster with HOST badge,
   settings, START (host) and LEAVE.
5. **START** (host only, ≥ minimum players) → the normal staging → Keep → results flow on that
   server → everyone returns to the Hub through the Match place's existing hand-off
   (`StagingPublisher`, 45 s after Closed, or LEAVE / Return).

## Codes

`Shared/CustomGames/CustomGameCode`: six characters from `ABCDEFGHJKMNPQRSTUVWXYZ23456789` (no
0/O/1/I/L), no mode prefix, shown grouped (`7XQ 4MP`). 31⁶ ≈ 887 million codes; claimed atomically
(`UpdateAsync`), retried on collision. A code expires on its TTL (refreshed by the Match server's
heartbeat while it runs), when the match closes, or when the lobby empties before START.

## Where the lobby lives

The reserved Match server identifies itself from its **own directory entry** (`MatchDirectory`,
`ps:<PrivateServerId>`), never from teleport data. The Hub writes `matchType = "Custom"`,
`customCode`, `customHostUserId`, `customRoundTime` and `capacity` there. `MatchAdmission.identify`
builds the lobby (`Shared/CustomGames/CustomLobby`, pure) through `Platform/CustomLobbyHost`;
admission feeds it arrivals and departures.

| Rule | Where |
|---|---|
| Host = creator; host leaves → next player by arrival order | `CustomLobby.leave` / `ensureHost` |
| Creator who never arrives keeps the seat 60 s (`HOST_GRACE_SECONDS`), then the first player here hosts | `CustomLobby.tick` (platform tick) |
| Lobby empties before START → `closed`: code retired, arrivals refused | `CustomLobby.leave`, `PlatformRuntime.matchHeartbeat` |
| Started match drops below the minimum before the lock → lobby reopens, host starts again | `CustomLobbyHost.left` |
| Match stays in Waiting until START; Live length = the host's preset | `MatchService.step` |
| Host changes and settings mirrored to the Hub-side record (limit, friends-only host) | `CustomStore.updateLobby` |

## Host settings (safe basics only)

| Setting | Values | Notes |
|---|---|---|
| Player limit | 2–16, never below players present | `custom.settings { maxPlayers }`; becomes the entry's capacity |
| Length | Short 2:00 · Standard 4:00 · Long 8:00 | `CustomGameConfig.DURATIONS` (TUNABLE), clamped to ModePlatform's Keep Custom range; Standard is the official Live length |
| Map | picked at CREATE | Shown in the lobby, not changeable there: the reserved server builds exactly that map on boot (`GameplaySystem.reservedMap`) and the runtime mounts once |

No other rule changes in a Custom.

## Intents

| Intent | Role | Bucket | Notes |
|---|---|---|---|
| `custom.options` | Hub | query | maps and length presets CREATE may offer |
| `custom.create` | Hub | customCreate | config → reserve → code → host teleport |
| `custom.join` | Hub | customJoin | code text only |
| `custom.lobby` | Match | query | lobby snapshot (the screen opens from it) |
| `custom.settings` | Match | customLobby (8 burst, 40/min) | host only, lobby state only |
| `custom.start` | Match | customLobby | host only, lobby state only, ≥ minimum players |
| `custom.leave` | Match | queue | back to the Hub |

Pushes: `customLobby` (each player's own view, `isHost` differs) on every change. New codes:
`CUSTOM_NOT_HOST`, `CUSTOM_STARTED`, `CUSTOM_NEED_PLAYERS`, `CUSTOM_LIMIT_TOO_LOW`.

**Minimum to START:** the mode minimum (Keep: 2). In the private dev universe only,
`devMinPlayers` (MatchMapRules.minPlayers) may lower it to 1 so one developer can run the loop. The
platform is inert in unpublished Studio places, so Customs cannot run there.

## Anti-farm (LOCKED)

A Custom grants 0 rating, 0 Coins, 0 Mastery, 0 challenge progress, 0 account XP, no stats, no
playtime credit, no leaderboard writes and no event/economy modifiers. `Meta/ProgressionPolicy` is
the single rule: `Match/PlayerSettlement` returns `skipped` before `MatchSettlement`, the post-match
step or any relay, so a bonus hooked in after settlement (first win of the day, daily bonuses,
account XP) can never see a Custom. `Match/Eligibility`, `PostMatch`, `ChallengeService`,
`PlaytimeRewards`, `LeaderboardPolicy` and `RewardModifiers` refuse it again on their own (defence in
depth). Proven by `CustomMatches.spec` "ANTI-FARM".

## Needs live testing (private universe)

- CREATE teleports the host and the lobby appears; JOIN from a second Hub server lands in the same
  server; HOST badge and settings sync; START runs staging → Keep → results → Hub.
- Host leaves mid-lobby → migration; everyone leaves → code reports closed.
- Code entry on phone (on-screen keyboard) and controller (virtual keyboard), focus links of the
  Custom seal.

The panel and lobby are built from Midnight Paper & Ink primitives; there is no Figma frame for
them yet (UI inventory: NEAR). The seal icon is the existing `bell` glyph.
