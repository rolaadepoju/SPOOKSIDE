# Analytics events for the closed playtest

This page maps the funnel questions for the private closed test onto the server analytics events
that answer them. Contracts live in `src/shared/Analytics/AnalyticsEvents.luau`.

**Delivery is still none.** Events are validated and kept in a 500-entry server buffer. On Studio
and the private dev universe their names, never their payloads, print as `[Analytics] <name>` in
the server log. See [ANALYTICS_AUDIT](ANALYTICS_AUDIT.md). For the closed test, read the funnel from
the F9 server log, or from a sink once one is chosen. Choosing a sink is a product decision and is
not in this change.

Every event is emitted by the server from authoritative state. No event carries personal data
beyond the Roblox UserId: no names, chat, device ids or free text.

## Funnel map

| Funnel step | Event | Emitted at (server decision point) | Status |
|---|---|---|---|
| TutorialStart | `tutorial_started { userId }` | `Tutorial/TutorialSessions.start`, when a First Knock session opens | Existing |
| TutorialComplete | `tutorial_complete { userId, seconds }` | `TutorialSessions.complete`, after the completion commit is durable | Existing |
| StarterChosen | `monster_unlocked { source = "starter", monster, level }` | `TutorialSessions.complete`, right after `tutorial_complete`, only when the monster is owned as the starter | **Added** |
| BeginnerRoundComplete | `match_rewards { …, beginner = true }` (one per official player result) | `EconomyAnalytics.forSettlement` from `PostMatch`; `beginner` comes from `MatchResult.beginner` | **Added** (optional field) |
| Level2MonsterChosen | `monster_unlocked { source = "level2" }` | `Handlers/RosterHandlers.settle` (`roster.choose`) | Existing |
| Level3MonsterChosen | `monster_unlocked { source = "level3" }` | same | Existing |
| AllMonstersOwned | `roster_completed { userId, level, monsters }` | `RosterHandlers.announce`, when a grant leaves no launch monster locked (the Level 4/5 automatic sync in `Systems/RosterSystem`, or a choice) | **Added** |
| Graduated | `beginner_graduated { userId, level, matches }` | `Handlers/HubHandlers` `graduation.complete` | Existing |
| HubPlayPressed | `hub_play_pressed { userId, ok, outcome, reason? }` | `Handlers/MatchHandlers` `casual.join` on a Hub, after the Casual session decided. `outcome` is the Casual state (`loadout`, `queued`, `playing`, …) or the refusal code | **Added** |
| CasualJoined | `match_joined { matchType = "Casual", matchId, joinInProgress }` | Hub-hosted Casual: `Casual/HubCasualHost.apply` after `MatchService.enroll` accepted the player (payload from `HubCasualSession.joinedEvent`). Dedicated Casual servers: `MatchHandlers` after the teleport is sent (existing) | **Added** for the Hub path |
| RoundComplete | `match_completed { matchId, matchType, mode, map, players, seconds, completion }` per round; `player_match_result` per player | `Match/MatchService` at round end | Existing |
| MasteryCandleLit | `mastery_level_up { monster, fromLevel, toLevel, candles }` | `EconomyAnalytics.forSettlement` when a settlement raises a monster's Mastery level (`candles` = candles lit after the grant, 0–10) | Existing |

Notes:
- **StarterChosen** is announced when the tutorial completes, not when the player taps the Monster
  Hall door. A pick from an unfinished run is replaced and nothing partial is saved, so only the
  completed starter is real. The door taps already show as
  `tutorial_step { step = "firstKnock:MONSTER_CHOICE" }` and `loadout_saved`.
- **Level 2 / Level 3** come from `source`. The Level 4 automatic unlock has `source = "level4"`.
  Graduation unlocks have `source = "level5"`.
- **AllMonstersOwned** fires with the grant that empties the locked list. A sync with nothing new
  never repeats it. Grandfathered (legacy) profiles that already own all four never emit it.
- **HubPlayPressed** is recorded for every PLAY that reaches the Hub's Casual host. A Hub without a
  running rotation, or a player already busy (party, teleport), is refused earlier with the usual
  error code, and nothing is emitted.
- **BeginnerRoundComplete** counts official results only (`match_rewards` is skipped for replays
  and unofficial rounds). This is the same rule that increments `Beginner.MatchesPlayed`.

## Still not emitted

These are declared in the contracts but not emitted. None is needed for the funnel above.
- `session_exit`
- `reconnect_attempt`
- `reconnect_result`
- `client_performance`

## Tests

`tests/AnalyticsFunnel.spec.luau` covers:
- the starter unlock fires once, only after the durable completion;
- `roster_completed` fires on the emptying grant and only once;
- the Hub's PLAY records its decision and never travels;
- a Hub enrollment builds a valid Casual `match_joined`;
- the Beginner flag is present on Yard rounds and absent elsewhere;
- the new contracts carry no name fields.

`Fakes.analytics` fails any spec whose event breaks its contract. Existing coverage:
`Analytics.spec`, `EconomyAnalytics.spec`, `Roster.spec` (`monster_unlocked`), `FirstKnock.spec`
(`tutorial_complete` once), `HubBeginner.spec` (`beginner_graduated`).

Studio: the Hub path's `match_joined` is emitted from engine code (`HubCasualHost`). Its payload is
verified headless. In a play session it should show as `[Analytics] match_joined` in the server log
after PLAY. That check has not been run.
