# Hub-hosted public Casual

**Status: LOCKED (2026-10-14).** Public Casual runs **inside the Hub server**. Normal PLAY never
teleports, never reserves a server and never looks for another server. Custom and Ranked stay on
dedicated reserved Match servers; Beginner stays its own place. This page is canonical for public
Casual and overrides older text in [[PLACE_AND_MATCH_ARCHITECTURE]], [[PLATFORM_AND_META_SERVICES]],
[[HUB_AND_BEGINNER]], [[MATCH_STAGING]], the UX pack and the reconciliation pages wherever they say
PLAY teleports to a Match server. Back to [[00_HOME]].

> A teleport, a "Finding server" or a "Teleporting" screen after a normal PLAY is a **bug**.

## 1. Places and who hosts what

| Place | Role | Hosts |
|---|---|---|
| Router | `Router` | Routing only (Beginner, Hub, Ranked reconnect). No match runtime. |
| Beginner (THE YARD; **Beginner is internal terminology only**) | `Beginner` | The same social runtime as the Hub: `Casual/HubCasualHost` with the Yard's arena and Policy, `PlaceDirectory.hostsSameServerCasual`. SOCIAL → PLAY → QUEUED → LOADOUT → READY → PLAYING → POSTMATCH → SOCIAL, no auto-queue, no auto-requeue; a Level 2/3/4 round returns to the social Yard (only BACK TO THE YARD), Level 5 refuses PLAY and routes to the Hub. See [[THE_YARD]]. |
| Hub | `Hub` | The social plaza **and** its own public Casual rotation (`Casual/HubCasualHost`). |
| Match | `Match` | Ranked, Custom, events and testing on reserved servers (unchanged). |

`PlaceDirectory.hostsPublicCasual(role)` is true for `Hub` only; `PlaceDirectory.hostsSameServerCasual(role)` is true for `Hub` and `Beginner` (THE YARD). `PlaceDirectory.runsMatchRuntime`
is unchanged (Beginner, Match and unconfigured test places with a `workspace.Map`); "any place with
a `workspace.Map` starts Keep" is not reintroduced: the Hub hosts by role, not because a map exists.

## 2. One shared match runtime, three hosts

`Match/MatchService` is the only match runtime. `Match/MatchRuntime.mount(map, kind, host?)` does
the place setup every host shares (prepare map, collision groups, StarterCharacter template,
pumpkin, `Simulation.init`, `MatchService.start`).

| Host | Where | Roster | Next round |
|---|---|---|---|
| Dedicated | Match place | platform admission (`MatchAdmission`) | none: the server closes after the match |
| Local | Beginner, unconfigured Studio places | everyone present | restarts for whoever is present |
| Hub | `Casual/HubCasualHost` | only players who pressed PLAY (`MatchService.enroll`) | `canStartNextRound` once settlement finished |

With a Hub host, `MatchService` skips PlayerAdded admission and start-of-match placement, calls
`host.onTransition` after each phase publish, and asks `host.canStartNextRound()` before a new
round. `MatchService.enroll`, `withdraw` (Waiting or Loadout only), `isMember` and `roundFacts`
are the host API.

## 3. Map topology, mount, reset, streaming

- **Topology (option A):** Crooked Suburb is mounted **once** at server start by
  `MapLoader.build(mapId, { offset = REGION_OFFSET })`, `REGION_OFFSET = (4096, 0, 0)`. The plaza
  spans about ±110 studs; the map's widest piece (a 2,048-stud far-ground plane) still leaves about
  2,960 studs of gap.
- **Mount:** the map stays mounted between rounds. Rotation entries (`HubCasualHost.ROTATION`) are
  `{ modeId, mapId }`; today only Keep the Pumpkin on Crooked Suburb has a production runtime.
  Another map would mount into its own region the same way.
- **Reset:** each round is a fresh `MatchService` round (new matchId, new pumpkin state, scores
  cleared). Bodies are reset by respawning (`LoadCharacter`) on every transition between social and
  actor, which clears ragdoll, carry, cooldowns and attributes; the client's "Through the Gate"
  card covers it.
- **Streaming:** StreamingEnabled with the default target radius (1,024) never streams the plaza and
  the gameplay region to the same client together. The gameplay client waits up to 60 s for the
  map instance before binding (`GameplayController`). Not yet measured on a phone; see risks.

## 4. Participant state model (`Platform/HubCasualSession`, pure)

```
SOCIAL ──PLAY──▶ QUEUED (Waiting) ──Loadout──▶ LOADOUT ──Ready──▶ READY
   ▲                                                 └── lock ──▶ PLAYING ──end──▶ POSTMATCH
   │◀──────────── Return to Hub / 45 s ─────────────────────────────────────────────┘
   └── Play Next: QUEUED for the next round, back in the plaza while it forms
```

| State | Body | HUD | Gameplay input |
|---|---|---|---|
| `social` | social body in the plaza (`SpkSocialBody` tag, monster on show, never an actor) | Hub HUD | off |
| `queued` | social body | Hub HUD + ticket | off |
| `loadout`, `ready` | social body | loadout screen | off |
| `playing` | actor in the gameplay region (`SpikeActor` + `aid`) | match HUD | on |
| `postmatch` | actor until they choose | results, then PLAY NEXT / RETURN TO HUB | on |

A social player is never enrolled by anything but their own PLAY. Pre-Live phases never move a
body into the region; the move happens at the lock.

## 5. PLAY by round phase

| Round | Admission | PLAY does |
|---|---|---|
| Waiting, Loadout | `open` | enroll now (Loadout: straight to monster choice) |
| Locked … Live, before the cut-off | `joinInProgress` | enroll as a joiner and enter the region now (quick loadout) |
| Live, past the cut-off (99 s left: participation threshold 84 s + 15 s margin, `CasualMatchRegistry.joinCutoffSeconds`) | `closing` | queue for the next round, reason `ROUND_CLOSING` |
| mode or live flag without join-in-progress | `closed` | queue, reason `JOIN_CLOSED` |
| Ending … Closed (results) | `closed` | queue, reason `ROUND_ENDING` |
| roster full (16) | `full` | queue, reason `ROUND_FULL` |
| no round (host not running) | `unavailable` | `QUEUE_MODE_UNAVAILABLE` |

PLAY never fails silently and never teleports. The Ranked queue, a pending teleport (Custom or
Ranked) and maintenance still block it (`HubState.playBlock`). Party size no longer blocks PLAY.

## 6. Current Game contract (`Shared/Platform/CurrentGame`, VERSION 1)

Published per player in `SpkData.CurrentGame` and in `query.hub`'s `currentGame`:

`v, matchId, modeId, mapId, phase, endsAt, participants, capacity, minPlayers, admission, state,
queuedNext, ready, action, primary, secondary, reason, decideBy, watch?, watching?`

- `admission`: `open | joinInProgress | closing | closed | full | unavailable`.
- `state`: the player's state from §4.
- `primary` / `secondary` (the recommended action, ids only, `CurrentGame.actions`):
  `JOIN_UPCOMING | OPEN_LOADOUT | JOIN_CURRENT | QUEUE_NEXT | ALREADY_ENROLLED | DISABLED | READY |
  RETURN_SOCIAL | PLAY_NEXT`. `CurrentGame.INTENTS` names the request each one sends
  (`casual.join`, `ReadyUp`, `hub.return`, `casual.playAgain`); the server decides the outcome from
  its own state, never from the id or any copy.
- `action` (legacy, kept for older clients): `play | joinNow | nextGame | closing | youreIn | live | unavailable`.
- `reason`: `ROUND_ENDING | ROUND_CLOSING | ROUND_FULL | JOIN_CLOSED | CASUAL_UNAVAILABLE`.

Player copy comes from `UX/GateTicketView` (the Gate Ticket) and `SliceViews.queuedText`: PLAY,
JOIN NOW, NEXT GAME, READY, YOU'RE IN, QUEUED, and STEP IN only as the word after a press; never
"Finding server", "Teleporting" or any travel word (spec- and static-check-enforced).

### 6.1 Watching the live round from the plaza

A Hub player who is not in the round can WATCH it while it is Live (`Shared/Match/HubSpectating`,
pure; `Casual/HubCasualHost` carries it out). The server marks `view.watch` (offered) and
`view.watching`; the Gate Ticket prints a quiet "Watch" chip (`GateTicketView.watch`, drawn by
`Screens/Hub/GateTicket`), never beside a Leave chip and never for a player the round holds.

- **Request.** `casual.watch` (empty payload, role Hub, `queue` rate bucket, refused while a
  teleport or Ranked queue is pending) goes to `CasualHost.watch`, which re-derives everything:
  the round is Live, someone is in it, the viewer is SOCIAL (or only queued for the NEXT round).
  Refusals: `CASUAL_IN_MATCH`, `WATCH_UNAVAILABLE`, `BUSY` / `TELEPORT_IN_PROGRESS`.
- **What it is.** A set of user ids beside the session, never an entry in it: no seat, no roster, no
  score, no reward, no progression, no results screen. The body stays in the plaza, shown and
  unmoved. The server sets the replicated `Spectating` attribute (the same one a Match server
  uses) and points the player's `ReplicationFocus` at an invisible anchor at the round map's
  centre, because the map is about 4,000 studs from the plaza and streaming follows the body
  otherwise.
- **Client.** `UiRoute` routes a social/queued Hub player with `Spectating` to `watch` (no Hub
  chrome, the Settings seal), `CameraPolicy` to `spectate`, and `Camera/SpectateTarget` follows the
  live simulation bodies, which in the Hub are only the round's players (social bodies carry no
  actor tag). Cycle with the Watching bar's Prev / Next, Q / E, LB / RB. Same-server Leave shows no
  travel card.
- **Leaving.** The bar's Leave sends the existing `hub.return`, which also ends watching. PLAY and
  Play Next end it too. The host's 0.25 s tick expires every watcher the moment the round leaves
  Live (results, a new round, no round); the attribute and replication focus are cleared, so the
  Hub chrome and the standard camera come back on their own. Leaving the server drops the entry.
- **Not covered.** THE YARD (watching is Hub-only); a Social-book "Watch" action (that book has no
  per-player action row yet).

## 7. Loadout, Ready, postmatch

- Loadout is PLAY → choose monster → READY. Each monster has its one canonical attack; there is no
  attack choice.
- Joiners in progress get the quick loadout (`CasualJoiner` attribute).
- Results run Ending → Outro → Top 3 → Scoreboard → Rewards → Closed. In Closed, the player sees
  **PLAY NEXT** (`casual.playAgain`: queue for the next same-server round) and **RETURN TO HUB**
  (`hub.return`: back to SOCIAL, not enrolled). No choice within **45 s** (`CasualDecideBy`) →
  SOCIAL. Both stay on the same server. `hub.return` while playing is refused (`CASUAL_IN_MATCH`).

## 8. Profiles and settlement

The Hub keeps every profile for the whole session: no release, no reacquire, no session handoff.
Settlement is the ordinary local one (`PostMatch` with local deps), exactly once per player per
matchId (idempotent; verified "local: committed" once per round). Persistence guarantees are
unchanged: session locking, lease, stale takeover, old-owner refusal, newer-schema read-only,
corrupt refusal, profile-ready gating.

## 9. Keep the Pumpkin

**Same rules as the dedicated runtime.** Hosting Casual in the Hub did not change Keep's rules,
scoring, fuse, burst or timer.

**Win condition changed separately (2026-10-14):** the score cap was removed by an explicit owner
decision, and Keep the Pumpkin is now **timer-based**. Hold the pumpkin to earn points; when time
runs out, the player with the highest score wins. No score ends the round: a round ends when the
timer expires, when `/spk short` ends a private-dev test round, or for administrative/shutdown
reasons. This applies to Hub-hosted and dedicated rounds alike ([[MODES_AND_MATCH_FLOW]] §3).
Mockup copy such as "First to 2,000" is not an instruction.

## 10. What was retired from public Casual, what stays

| Piece | Public Casual | Still used for |
|---|---|---|
| `TeleportService` / `TeleportCoordinator` | **not used** | Router, Ranked, Custom, dedicated sessions |
| `ReserveServer` | **not used** | Ranked, Custom |
| `CasualMatchRegistry` discovery (MemoryStore listing) | **retired** | `MatchHandlers.dedicatedCasual` (no intent reaches it); `joinCutoffSeconds` rule |
| `CasualStore` | **not used** | dedicated Casual sessions (tests, events) |
| `HubPortal` refresh on the Hub tick | **removed** | module kept for dedicated portals |
| Match place | not used by PLAY | Ranked, Custom, events, testing |

`casual.join` on a Hub calls `CasualHost.play`; `casual.playAgain` on a Hub calls `playNext`;
`hub.return` on a Hub calls `returnToSocial`. Specs assert that none of them reaches a teleport,
a reservation or the Casual store (`tests/HubCasualPlatform.spec.luau`), and that an external
listing cannot hijack PLAY.

## 11. Developer commands

- `/spk status` adds `Casual <state> · <mode> on <map> · <phase> · next yes/no`.
- `/spk short` shortens the current round's Live (dev universe 10770745836, allow-listed account,
  live dev scope only; production duration config untouched). Works on the Hub's own round.

## 12. Verification

- Specs: `HubCasual.spec` (19), `HubCasualPlatform.spec` (9), plus migrated Customs, SliceFlow,
  MatchStaging, PlatformSecurity, PlaceDirectory, HubBeginner, DevCommands and SliceViews specs.
- Studio, on the real Hub place identity (79897567833540, branch Rojo-synced, not published):
  hosting log, SOCIAL plaza body, PLAY → loadout with no teleport, READY → region, full Keep Live
  (grab, carry, score, fuse stages, burst, ability), `/spk short`, Top 3 → Scoreboard → Rewards →
  Closed, settlement once, 45 s auto-return, Play Next into a new round, Return to Hub, three
  consecutive rounds, isolation dummy (social bodies are never hit or scored), input off in the plaza.
- Not verified: a 2-client session (the Studio MCP plays single-client), a physical gamepad or
  phone pass, a live server with real players.

## 13. Risks and limits

- **One server carries both** the plaza and the round: 16 players total, server CPU shared with the
  simulation. Measure frame time with a full round before the private playtest grows.
- **Streaming on phones** across the region gap is unmeasured.
- **Social bodies are physical**: an actor can push a social body only if they are close, which
  the region gap prevents; still watch for exploits once real clients run.
- **Rotation** has one entry; adding modes needs each mode's runtime to support the Hub host.

## 14. Runtime UI (Midnight Paper and Ink)

Built: see [RUNTIME_UI_V1](../ui/runtime-validation/RUNTIME_UI_V1.md). In short:

- **Gate Ticket** (`Screens/Hub/GateTicket`, `UX/GateTicketView`) is the Current Game: the big word
  says what pressing does, the status line where the round is, the stub its state. Enrolled players
  press again to leave (RETURN_SOCIAL) before the lock.
- **Monster select** opens for `loadout`/`ready` players; on a Hub, Back tucks it away and the
  ticket reads READY to reopen it. Join-in-progress players get the quick select once.
- **Through the Gate** (`Screens/GateTransition`) covers the same-server respawn both ways, driven
  by `CasualState`; never travel words; at least 1.2 s, at most 6 s.
- **Postmatch** ends in PLAY NEXT (primary) and BACK TO TOWN with the `CasualDecideBy` countdown.
- **Routing** (`UX/UiRoute`): the Hub chrome and the match screens are never up together; social
  and queued players never see the round's screens.
- **Settings → Feedback:** see [[PLAYER_FEEDBACK_SYSTEM]] (`docs/platform/`).
