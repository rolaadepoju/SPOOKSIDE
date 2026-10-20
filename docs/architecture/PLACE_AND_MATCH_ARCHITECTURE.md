# Place and match architecture

How players move between places and servers. Product rules come from [[PRODUCT_BLUEPRINT]]; mode and match lifecycle details are in [[MODES_AND_MATCH_FLOW]]. Back to [[00_HOME]].

> **Updated 2026-10-14:** public Casual runs in the Hub server (no teleport). See [[HUB_HOSTED_CASUAL]], which is canonical for public Casual.
>
> **Updated 2026-10-14:** first-ever players play The First Knock once, in the private `Tutorial` place, before Beginner. See [THE_FIRST_KNOCK](../tutorial/THE_FIRST_KNOCK.md), which is canonical for the tutorial.

Tags: **LOCKED** / **TUNABLE** / **FUTURE** / **UNRESOLVED** (defined in [[PRODUCT_BLUEPRINT]]).

## 1. Places (LOCKED shape, names TUNABLE)

One Roblox experience, several places. Every place runs the same production codebase (`src/`) and selects its role from a place-role table, not from per-place forks of the code.

| Place role | Purpose | Max players |
|---|---|---|
| `Router` (start place) | Loads the profile, decides the destination (Tutorial, Beginner, Hub, reconnect into a live Ranked match), teleports. Shows only a loading transition. | 16 |
| `Tutorial` | The First Knock: the one-time first-player tutorial ([THE_FIRST_KNOCK](../tutorial/THE_FIRST_KNOCK.md)). Runs the real gameplay simulation, but no match, MatchService or settlement. Dev place id 78418564011821 in the private universe 10770745836 (RolaWorks). | 1 in practice (a reserved server per player) |
| `Beginner` | First Haunt neighborhood for levels 1–4. Plays official Casual-rules matches with beginner tuning. | 16 |
| `Hub` | Main Hub: 16-player social space with every portal and menu, and its own public Casual rotation in a gameplay region ([[HUB_HOSTED_CASUAL]]). | 16 |
| `Match` | Runs one match in a reserved server: Ranked, Custom, events and testing. Public Casual does not use it. | 16 |

- **LOCKED:** the role is resolved on the server from `game.PlaceId` against a server-side table. Clients never choose a role.
- **LOCKED (2026-10-14):** every place runs TextChatService (`TextChatService.ChatVersion = TextChatService` in the Rojo projects; default channels and commands on). Legacy chat is not used; the private dev universe's `/spk` developer commands are TextChatCommands (docs/testing/PERSISTENCE_STUDIO_VERIFICATION.md).
- **LOCKED:** the role decides what runs, never the place's content. `Beginner` and `Match` run the match runtime (pumpkin, simulation, MatchService) via `PlaceDirectory.runsMatchRuntime`. The `Hub` hosts public Casual by role via `PlaceDirectory.hostsPublicCasual` (2026-10-14, [[HUB_HOSTED_CASUAL]]), not because a map exists. `Router` never runs it, even with map geometry in the workspace. `Tutorial` runs The First Knock instead, via `PlaceDirectory.runsTutorial` (`GameplaySystem` starts `Tutorial/FirstKnockService`; 2026-10-14). A Router keeps no one: no character, waits for the profile as long as the player is there (never routing a placeholder), and routes again with backoff when a teleport fails (`PlatformRuntime.arrive`).
- **TUNABLE:** whether `Router` is a separate place or the Hub place doing routing on join. A separate router keeps the Hub from flashing for players who are about to be moved; it costs one extra teleport. Start with a separate router.
- **FUTURE:** more `Match` places if one place file becomes too large for every map (maps can also stream in from `ServerStorage` within one place).

## 2. Routing on join (LOCKED rules)

```
join experience → Router
  ├ live Ranked reconnect slot for this user?     → Match (Ranked, original slot)
  ├ First Knock not completed (first-ever player) → Tutorial (reserved server per player)
  ├ Level < 5 and not graduated                   → Beginner
  └ otherwise                                     → Hub
```

- **First-player routing (2026-10-14):** `Shared/Routing/PlayerRouting` reads `Onboarding.needsTutorial` (`Shared/Onboarding/Onboarding`). `Server/Platform/ArrivalRouter` reserves one Tutorial server per player, so the tutorial is solo; `TeleportPolicy.toTutorial` uses a reserved destination. Existing profiles are grandfathered complete by migration 2 ([[PLAYER_DATA_AND_PROGRESSION]] §4), so only new players see it. A read-only (newer-schema) profile never goes to the Tutorial.
- A Tutorial server keeps only players who still need it (`PlayerRouting.admitToTutorial`): a completed player is sent on as the Router would send them (Beginner below Level 5, otherwise the Hub). A Beginner server sends a tutorial-incomplete player to the Tutorial.
- At the end of The First Knock the town gate transfers the player on through the same routing (Beginner, or the Hub at Level 5+). Completion and the welcome reward are committed first; if the teleport fails the player stays, completed, and `tutorial.leave` is **Try again**. `tutorial.pickMonster` records the first monster. **Not yet verified live:** the published Router → Tutorial → Beginner teleports.
- Level 5+ players are **never** routed to Beginner and cannot farm it. A Beginner server rejects (re-routes) a graduated profile on join.
- A player who reaches Level 5 **during** a Beginner match finishes it: match → results → rewards → graduation presentation → Hub. Never transferred mid-match.
- Tutorial replay is reachable from the Hub as a non-rewarding solo practice (FUTURE), not by re-entering Beginner.

## 3. Server types and trust

| Server | Created by | Trust boundary |
|---|---|---|
| Hub / Beginner | Roblox matchmaking (public servers) | Normal public servers |
| Tutorial | The Router's `ArrivalRouter` (one reserved server per player, `toTutorial`) | Reserved; admission re-checked on join (`PlayerRouting.admitToTutorial`) |
| Public Casual | No separate server: hosted inside the Hub server (`Casual/HubCasualHost`, [[HUB_HOSTED_CASUAL]]); no `ReserveServer` | Same as the Hub; only a player's own PLAY enrolls them |
| Ranked `Match` | Ranked matchmaker (a server holding the queue lock) | Reserved; roster fixed at creation |
| Custom `Match` | Hub server on behalf of the host | Reserved; join code → access code mapping server-side |

- **LOCKED:** every teleport into a `Match` server carries server-written teleport data (match id, match type, expected roster entry). The `Match` server re-validates it against the match record in MemoryStore. Teleport data is never trusted on its own, because clients can read it.
- **LOCKED:** clients never receive reserved access codes. They ask a Hub server to join a "party" or "code ABCD-12"; the server performs the teleport. Public Casual's Current Game is the Hub's own round and never teleports.

## 4. Match registry (FUTURE, shape LOCKED)

Cross-server state lives in `MemoryStoreService` (sorted maps and queues), with TTLs so dead servers expire on their own.

| Key space | Value | Writer |
|---|---|---|
| `match/<MatchId>` | `MatchRecord`: type, mode, map, state, player count, capacity, join policy, access code, heartbeat | The `Match` server (heartbeat every few seconds) |
| `hubgame/<HubJobId>` | **Retired from public Casual (2026-10-14).** The Hub hosts its own round; PLAY does not use a Casual listing ([[HUB_HOSTED_CASUAL]] §10) | (none for public Casual) |
| `custom/<Code>` | `MatchId` + host + expiry | Hub server that created the custom |
| `ranked/queue/<bucket>` | queued tickets | Hub servers |
| `ranked/slot/<UserId>` | `MatchId` + reconnect deadline | Ranked `Match` server |

The `MatchRecord` type is defined in code at `src/shared/Match/MatchTypes.luau` once it exists; this table is the contract.

## 5. Casual: Current Game (LOCKED flow)

Each Hub server keeps one **Current Game**: its own public Casual round, hosted in the Hub server itself in a gameplay region far from the plaza, shown in the Hub as mode, map, player count and match state. No teleport, no reserved server ([[HUB_HOSTED_CASUAL]], canonical since 2026-10-14).

```
Hub → Current Game portal → loadout (Monster + Attack + cosmetics) → ready/timer
    → loadout lock → loading transition → map intro → spawn presentation → game
```

- If the Current Game is between matches or not started, joiners enter the **fresh-match** flow.
- If it is mid-match and its join policy allows, joiners enter **join-in-progress**: quick loadout (or saved loadout) → short loading transition → safe spawn → play. No match-start cinematic, no interruption for current players. Optional personal overlay: map, mode, MATCH IN PROGRESS.
- **TUNABLE:** join-in-progress cut-off, minimum players to start, ready timer length. **Implemented (2026-10-14):**
  - PLAY stops joining a Live round once it has less than the reward floor plus a 15 s margin left: `Participation.thresholdSeconds` (84 s of a 240 s match) + 15 s = 99 s, via `CasualMatchRegistry.joinCutoffSeconds`. Past it, PLAY queues for the next round (`ROUND_CLOSING`).
  - A dedicated Match server refuses a Casual joiner who could no longer earn (`MatchAdmission`, `joinCutoff`). Reconnects keep their seat.
  - READY can only shorten the loadout timer, to a 3 s grace once everyone is ready.
- **LOCKED (2026-10-14): one map rule.** The Hub and the Match server decide map playability with the same predicate, `Matchmaking/MatchMapRules`.
  - A universe's code-side `PlaceConfig` may declare its own `matchMaps`; the private dev universe declares `crooked_suburb`. This never comes from the live-config DataStore.
  - Production offers only `live` catalog maps.
  - A Match server builds its reserved map with `Maps/MapLoader`.
  - `devMinPlayers` (private-dev only, never Ranked) lets one developer start a Casual match.
- **PLAY NEXT (Casual), implemented (2026-10-14):** `casual.playAgain` (only in `Closed`) queues the player for the next round on the same Hub server. No teleport.
- **Return to Hub:** `hub.return` on a Hub puts the player back in the social plaza (SOCIAL) on the same server. With no choice, the player returns to SOCIAL 45 s after `Closed` (`CasualDecideBy`). On a dedicated `Match` server, the 45 s return still teleports everyone to a Hub together, one teleport per group of up to 16, so they land on the same Hub server.
- **LOCKED:** an AFK player never holds the lobby. When the timer expires the server locks the last valid loadout or the safe default (the monster's starter attack, default skin).
- When the round is full or ending, PLAY queues the player for the next round on the same server (`ROUND_FULL`, `ROUND_ENDING`). The Hub never reserves a server for public Casual, and Hubs do not share a Casual round.

## 6. Ranked (LOCKED flow)

There is **no Ranked social hub**.

```
Hub Ranked Portal → matchmaking → fresh reserved Ranked match → expected players load
  → short countdown → Monster + Attack selection → lock → map intro → match → map outro
  → Top 3 → full scoreboard → RP / results / rewards → PLAY AGAIN | RETURN TO HUB
```

- PLAY AGAIN requeues directly from the `Match` server (no forced Hub visit). RETURN TO HUB teleports to a Hub.
- **No random join-in-progress.** Only the original disconnected player can reclaim their slot within the reconnect window (TUNABLE, e.g. 90 s), through the Router's reconnect check.
- Keep the Pumpkin Ranked is solo queue (LOCKED). Team Ranked modes may accept parties (FUTURE).
- If an expected player never loads, the match starts after a load timeout with the players present (TUNABLE). A no-show receives the abandon penalty, not a free loss-less exit.

Ranked math and seasons: [[RANKED_SYSTEM]].

## 7. Customs (LOCKED rules)

- 2–16 players. The host picks options; the Hub server reserves a `Match` server and generates a **human-friendly join code** (no ambiguous characters: six characters, e.g. `7XQ4MP`, since 2026-10-18). Implementation, lobby and host rules: [CUSTOM_MATCHES](../modes/CUSTOM_MATCHES.md).
- The code maps server-side to the reserved server. Clients only ever send the code text.
- Options (FUTURE, all validated server-side against the mode's allowed ranges): mode, map, player cap, timer, score target, Lit Fuse on/off, abilities on/off, spectators, join-in-progress, privacy, teams. The score target is for modes that have one (Capture, Hoard): Keep is timer-based; a Keep score target is not applied (2026-10-14).
- **Custom grants no progression of any kind** ([[PLAYER_DATA_AND_PROGRESSION]] reward matrix). The `Match` server knows its match type from the server-side record, so a client cannot relabel a Custom as Casual.

### 7.1 Spectating (public and Custom matches)

One admission path serves Custom spectators and public late joiners: `Platform/MatchAdmission.arrive` falls back to `Shared/Match/Spectating.mayWatch` when an arrival cannot be a player.

- **Who may watch.** A player present in a `Match` server who cannot take a seat: the roster is locked (a late joiner), the seats are full, or join-in-progress is off. **Casual** always allows it, **Custom** only with the host's `spectatorsEnabled`, **Ranked never** (only expected players enter). Never when the match is `Closed`, and never past 16 present (players plus spectators). A Casual joiner too late to earn (`joinCutoff`) is still sent home with its reason.
- **What a spectator is.** `state.spectating[userId]`: no slot, no reconnect session, not counted by `MatchAdmission.count`, skipped by staging, and never passed to `MatchService.admit`, so no roster, result, reward, score, possession, rank or progression system sees them. `MatchService` marks the player with the replicated attribute `Spectating` and makes their body unseen and non-colliding. Leaving leaves nothing behind.
- **No remote.** The client never asks to spectate or chooses a target on the server; it follows what the server already replicates (simulation actor bodies). The only request is the existing validated `hub.return` (the Leave button).
- **Client.** `UiRoute` routes a spectator to one view, `watch` (`Screens/Match/WatchBar`: WATCHING, the followed name, Prev / Next, Leave). `CameraPolicy` has a `spectate` mode: the shoulder rig follows `Camera/SpectateTarget`'s player with the cursor free. Cycle with Prev / Next (touch, mouse), Q / E (keyboard), LB / RB (gamepad, bound only while watching).
- **Hub-hosted Casual.** A Hub player can WATCH the Hub's own live Casual round from the plaza (ticket chip, `casual.watch`, `Shared/Match/HubSpectating`): the same Watching bar, spectate camera and `Spectating` attribute, no seat or result, the body stays in the plaza, and it ends on Leave (`hub.return`), PLAY or the round leaving Live. See HUB_HOSTED_CASUAL 6.1.
- **Not yet.** A Social-book "Watch a friend" action (no per-player action row exists there) and roster players watching after they are eliminated are not covered.

## 8. Parties (FUTURE, shape LOCKED)

- Invite, accept, leave, leader, queue together, teleport together.
- The party lives on the Hub server while all members are there; cross-server invites use `MessagingService`.
- Teleports move the party with one `TeleportAsync` call carrying the whole member list.
- FFA Ranked rejects parties (solo queue). Customs and Casual accept them (party size ≤ remaining capacity).

## 9. Reconnect (LOCKED intent)

| Match type | Behavior |
|---|---|
| Casual | Rejoin through the Hub Current Game if the match still accepts joiners; otherwise return to Hub. Score from before the disconnect is kept for the rest of that match (TUNABLE). |
| Ranked | Original player reclaims their slot within the window; their placement record stays theirs. After the window it counts as an abandon. |
| Custom | Rejoin by code if the server still exists and allows it. |

## 10. Failure handling (LOCKED)

- Every teleport is wrapped with retry and a fallback to Hub. `TeleportInitFailed` is handled.
- Results and rewards are committed **before** players are teleported out. A teleport failure can never lose a reward; a reward write failure is retried from the reward ledger ([[PLAYER_DATA_AND_PROGRESSION]] §5).
- The last `Match` server player leaving ends the match record (TTL catches crashes).
- **A Match server that cannot run its reserved match closes itself (2026-10-14):** `PlatformRuntime.declineMatch` covers an unbuildable map, a refused map, or no identity after its retries (6 attempts, 3 s apart). It closes the listing and directory entry, refuses arrivals and sends everyone home, retrying every tick until they leave.
- **On shutdown** a Match server closes its directory entry and listing (`closeForShutdown`), so a restart under the same reserved id never replays the match.
- **Beginner servers run round after round** (`Match/MatchCycle`): 20 s after a settled `Closed`, a new round starts under a new matchId. Graduates leave in the gap.

## 11. Open questions (UNRESOLVED)

- One `Match` place for all modes vs one per mode (start with one).
- Exact matchmaking buckets for Ranked (rank bands vs MMR windows widening over time).
- Whether Casual uses any skill-based matchmaking at all.
