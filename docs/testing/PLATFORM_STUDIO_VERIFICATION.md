# Platform Studio verification

What the cloud session could NOT prove headlessly about the platform layer (`src/server/Platform/`, `src/server/Systems/PlatformSystem.luau`). Everything else (routing, matching policy, races between servers, failure policies, reward rules, remote validation) is covered by the specs in `tests/Platform*.spec.luau` against in-memory fakes. Back to [[00_HOME]]. Architecture: [[PLATFORM_AND_META_SERVICES]].

**Status (2026-10-13):** the private dev universe exists and `PlaceConfig` is set (universe 10770745836; ids and evidence in [[PERSISTENCE_STUDIO_VERIFICATION]]). Run from Studio against its real services: §0 setup; §1 partly (the sorted-map KVStore API shape, and the Current Game snapshot read through it); the idle-Hub MemoryStore budget (it failed and was fixed: listed maps are sorted maps now). Routing decisions were observed in Studio (a Level-1 profile on the Hub is sent towards Beginner; TeleportService fails in Studio as documented). **Not run:** everything that needs a live game server and a Roblox client (§2–§10 teleports, reserved servers, Ranked, Customs, parties, purchases). Use the private dev experience only. Publishing, product creation and visibility changes need the developer's approval.

## 0. Setup

1. ~~Fill `PlaceConfig`~~ Done 2026-10-13: the private dev universe's entry (keyed by GameId).
2. Enable Studio access to API services (MemoryStore, DataStore, Teleport need a published place; TeleportService does not work in local Studio playtests, so §3–§6 need live dev servers).
3. The persistence layer must call `ProfileBridge.provide(port)`; until then every profile-dependent request answers `PROFILE_NOT_READY` (expected, and a useful first check).
4. Unconfigured places must print `[Platform] inert` and create no `ReplicatedStorage.PlatformRemotes`.

## 1. MemoryStore (`Roblox/RobloxStores`)

- [ ] `SetAsync`/`GetAsync`/`UpdateAsync`/`RemoveAsync` round-trip a table value on each `spk.v1.*` map.
- [ ] Entries disappear after their expiration (casual listing after `casual.heartbeatTtlSeconds` with heartbeats stopped).
- [ ] `ListItemsAsync` paging returns every live key up to the limit; the result shape is `{ key, value }`.
- [ ] Under contention (two servers updating one key), transforms re-run and the final state is still correct (no double seat hold, no double ticket claim).
- [ ] Throttling: a burst of requests returns ok=false rather than erroring a handler.

## 2. Remotes and gateway (`Roblox/PlatformRemotes`)

- [ ] Client `PlatformRequest:InvokeServer("query.state")` returns `{ ok = true, data = ... }`.
- [ ] Malformed payloads, unknown intents and extra keys return `REQUEST_INVALID`; spam returns `RATE_LIMITED`; no server error reaches the client output.
- [ ] `PlatformPush` delivers `party`, `queue`, `teleportFailed`, `graduation` topics to the right player only.
- [ ] Payload sizes stay small (no accidental profile dumps).

## 3. Teleports (`RobloxServices.teleport`, `TeleportCoordinator`)

- [ ] Hub → Casual (reserved server) with a party of 2 arrives together; teleport data arrives as a hint only.
- [ ] Router → Beginner (level 1–4) and Router → Hub (5+); Beginner graduation → Hub. **Router → Beginner PASSED live** (developer retest, 2026-10-14, [[PERSISTENCE_STUDIO_VERIFICATION]]). Router → Hub (Level 5 through `/spk test-level5`) and graduation are **not yet run live**: first steps of [[MORNING_LIVE_TEST]].
- [ ] `TeleportInitFailed` fires the coordinator's failure path (simulate with an invalid access code): Casual seats are released, the player sees `TELEPORT_FAILED`, a retry works.
- [ ] A player who left mid-teleport does not leave a pending entry (no stuck `TELEPORT_IN_PROGRESS`).
- [ ] Teleport to a place not in PlaceConfig is refused before any engine call.

## 4. Reserved servers and the match directory

- [ ] `ReserveServer` returns an access code and private server id; the Match server finds itself via `game.PrivateServerId` (`MatchAdmission.identify`).
- [ ] A reserved server with no directory entry sends every arrival to the Hub.
- [ ] The access code never appears in any client-visible payload (check `custom.create`, `query.state`, pushes).

## 5. Ranked (`RankedStore`, `RankedRoster`)

- [ ] Two Hubs queueing 16 players form exactly one lobby; one reservation; all 16 arrive.
- [ ] Only expected players are admitted; a stranger following via the access code is sent back.
- [ ] Disconnect mid-match → Router sends the same account back within the window; another account cannot.
- [ ] A forced teleport failure before arrival marks the player excused (no abandon) and they can requeue.
- [ ] Play Again from a closed Ranked match requeues without visiting the Hub.

## 6. Customs and parties

- [ ] Create → human code only on the client; join from another Hub server by code; friends-only refuses a non-friend (`Player:IsFriendsWith`).
- [ ] Code expiry and `CUSTOM_FULL` with real players.
- [ ] Party travel: the destination adopts the party from the store; a member who failed to teleport is dropped.

## 7. Premium, group, purchases

- [ ] Premium monthly claim works for a Premium test account, refuses a non-Premium one; `PlayerMembershipChanged` clears cached facts.
- [ ] With `group.rolaworksGroupId` = 0 the group claim answers `GROUP_NOT_CONFIGURED` with no Roblox call. With the real id (developer-provided), `GroupService:GetGroupsAsync` membership and rank are read.
- [ ] `ProcessReceipt` is bound only when products are configured; a test product (created by the developer) grants once, re-delivery does not double-grant, and a forced save failure returns `NotProcessedYet`.

## 8. Leaderboards and live config

- [ ] All-time/season boards write to OrderedDataStores (`IncrementAsync`/`SetAsync`), daily/weekly to MemoryStore sorted maps; pages read best-first.
- [ ] The live-config DataStore document (`PlatformLiveConfig/current`) applies on reload; a malformed document falls back to defaults with a warning.

## 9. Platform and device checks

- [ ] Slow mobile load: a Ranked player who loads within `ranked.loadTimeoutSeconds` is not a no-show.
- [ ] Mobile app backgrounding briefly: reconnect within the window works.
- [ ] Console: every intent is reachable from gamepad UI (no request needs hover or keyboard).

## 10. Added after the first checklist

- [ ] Match-server heartbeat: a running Casual match stays listed past 30 s (listing refreshed every 5 s or on change) and disappears when the match closes; a crashed server's listing expires within the TTL.
- [ ] Playtime: walking around the Hub adds nothing; after an official match in which the player took part, today's playtime seconds rise by about the time played (once, even if settlement is retried); an idle (passive) match adds nothing ([[ECONOMY]] §9.2).
- [ ] Reports land in the `PlatformReports` DataStore with server-observed context; nothing is shown to the reported player.
- [ ] Locker equip and attack unlock round-trip (after real cosmetic content and an earned attack exist).
- [ ] Season boundaries: with `seasonId`/`currentPass` set in the environment, a profile from the previous season is rolled over exactly once across two server joins.
- [ ] Party queue: a team-Ranked party member leaving cancels the ticket for everyone (`ranked/queue` key gone).
- [ ] `PlatformClient` (client) can call `query.state` and receives `queue`/`party` pushes on PC, mobile and console clients.

## 11. Overnight vertical slice (2026-10-14)

The Hub → Match → Hub code path, prepared on `integration/full-production`. Review findings and their status: [OVERNIGHT_SLICE_REVIEW_STATUS](../reviews/OVERNIGHT_SLICE_REVIEW_STATUS_2026-10-14.md). The morning test is [[MORNING_LIVE_TEST]].

**Verified in Studio (MCP), each place on its own; TeleportService does not run in Studio:**

- **Cloud Hub (79897567833540):** a dev plaza from 52 kit models, the Hub HUD (Level, Coins, PLAY), the Gate's PLAY prompt. Reserving a Casual server fails in Studio, as expected.
- **Cloud Match (131727241603398), no reservation:** "Match server declined its match: no registered match"; arrivals are refused and re-sent home every tick.
- **Cloud Beginner (117252960645693):**
  - first-pick screen → `loadout.save` → the tutorial prompt "Jump! First Haunt 2 / 9";
  - two consecutive rounds, each under its own matchId;
  - a passive round's rewards view honestly withheld ("insufficient participation");
  - respawn during Live on a spawn marker away from the pumpkin.
- **Local `crooked-suburb-test`:**
  - the production `MapLoader` built the map;
  - loadout and Ready → Locked → Live;
  - `/spk short` ended Live in 20 s;
  - Top 3, scoreboard, Rewards panel and the next round.

**Published (2026-10-14, about 02:30 CDT), from the build at `86d7f1f`:**

- Router (`_1`, 102083241386412), Hub (`_3`, 79897567833540) and Match (`_4`, 131727241603398) from `default.project.json`.
- Beginner (`_2`, 117252960645693) from `production-test.project.json`.
- Each was reopened from Roblox and checked:
  - its placeId and GameId 10770745836;
  - creator RolaWorks (Group), via `GetProductInfo`;
  - `ChatVersion = TextChatService`;
  - tonight's code markers present (`closeForShutdown`, `setLogNames`, the hero-pumpkin hook, `HIDDEN_PHASES`, the `MatchesPlayed` count);
  - the Hub and the Match carry `MapKit2`; the Match has no static map.
- Manage Audience still reads "Only available to you and your collaborators". Nothing was released or shared, no products or monetization were added, and no Robux were spent.

**Republished again (2026-10-14, about 03:45 CDT), from `b2408f2`:** all four places, adding the dev-universe diagnostics (refused intents, teleport reasons, Match arrivals) and the compact phone layouts. Each was checked again after reopening: ids, RolaWorks (Group) creator, TextChatService and the new code markers. In Studio:

- the Hub shows the new left column with Level and Coins, and logs the Studio teleport failure reason;
- the Match declines with no reservation (arrival refused, players sent home);
- the Beginner shows the first pick, with no errors.

Manage Audience still reads "Only available to you and your collaborators".

**Republished a third time (2026-10-14, about 04:15 CDT), from `9750016`:** all four places, adding the fix for live scores that froze at the start of Live. On the cloud Beginner in Studio, a held pumpkin's score climbed 1 → 2.7 → 4.4 in `MatchState.Scores`, with the carrier set. Ids, the RolaWorks creator and the fix marker were checked on all four.

**Republished again (2026-10-14, about 04:55 CDT from `2508eb2`, then about 05:40 CDT from `d4d47dd`):**

- the join-in-progress HUD fix;
- the supplemental UX review fixes: pre-Live grab lock, Lit Fuse stages, settings into the presentation, modal input, refusal codes.

Each place was checked again after reopening: ids, RolaWorks (Group) creator and code markers. In Studio:

- the cloud Hub HUD runs with no errors;
- on the cloud Beginner, the pumpkin unlocks at Live, the grab works and the fuse stage publishes.

Manage Audience still reads "Only available to you and your collaborators".

**Final local regression (2026-10-14, about 05:45 CDT, `crooked-suburb.project.json` at `49d7777`):** a full round on the production-built Crooked Suburb.

- The pumpkin was locked before Live; the grab worked at Live.
- The fuse stage published, and the Lit Fuse burst at 9 s with the score kept.
- Live scores updated.
- Live → Ending → Outro → Top 3 → Scoreboard → Rewards → Closed, settled "active finished".
- The next round started with the pumpkin locked again.
- 0 client errors. One cosmetic warning: `PlatformClient` waits for platform remotes that an unconfigured test place never has.

**Final republish (2026-10-14, about 06:10 CDT, from `305d96b`):** all four places, adding:

- copy for every PLAY failure code (`QUEUE_MODE_UNAVAILABLE`, `MATCH_DECLINED`, refusal codes);
- no idle wait warning from `PlatformClient` (the cosmetic warning above).

Each place was checked after reopening:

| Place | Id | Checks |
|---|---|---|
| Router | 102083241386412 | GameId 10770745836, RolaWorks (Group) creator, code markers |
| Hub | 79897567833540 | same |
| Match | 131727241603398 | same, plus `MapKit2` |
| Beginner | 117252960645693 | same |

Manage Audience still reads "Only available to you and your collaborators".

**Republished twice more (2026-10-14):** about 07:15 CDT from `60ff814`, then about 07:30 CDT from `8fa145f`. These add:

- the group post-match return (review P2-1);
- menus that keep gamepad focus inside and return it on close (P2-9);
- the tutorial fix: a condition met early no longer sticks the tutorial;
- the first-pick fix: never used up by the loadout screen, and closed when the server has a pick.

Each place was checked after reopening: ids, RolaWorks (Group) creator and every new code marker. In Studio on the published places:

- **Beginner, fresh memory profile:** the first pick stays pending through Loadout. A real mouse click on Ghost closes it and applies Ghost, and at Live gameplay input is on.
- **Hub:**
  - a real click opens the Locker panel, which is a stop-at-edge selection group;
  - Close shuts it;
  - PLAY by click shows "Couldn't reach the game right now. Try again." (Studio cannot reserve).
  - Gamepad B cannot be simulated in Studio (core-bound key), so B = Back remains code-checked.

Manage Audience still reads "Only available to you and your collaborators".

**Final republish (2026-10-14, about 08:30 CDT, from `7699053`):** all four places. Hub, Match and Beginner went out from `b64c04d` at about 08:05, then all four from `7699053`. These builds add three client fixes found with real clicks:

- the match loadout highlight follows the body;
- a new player's settings start at the model defaults (Music and Ambience 80%);
- a Beginner's first pick is worn at once.

Each place was checked after reopening: ids, RolaWorks (Group) creator and every code marker. In Studio on the published Beginner, a fresh profile picked Skeleton by click during Loadout. The body became Skeleton at once and the loadout highlighted Skeleton. With nothing saved, the sound groups start at Music 0.80 and Ambience 0.80.

Manage Audience still reads "Only available to you and your collaborators".

**Full tutorial, real keyboard input (production test place, `60ff814`):** all 10 stages over three rounds, to `tutorial_complete`, with 0 errors. This run found the stuck Lit Fuse stage, now fixed.

**Not run (needs a live Roblox client; the developer's step):**

- Router → Hub at Level 5 and the graduation sequence.
- Hub PLAY / Gate → reserved Match server → Crooked Suburb solo start (private-dev `devMinPlayers = 1`).
- Results and rewards on a live Match server.
- Play again (Hub `autoJoin`) and Back to Spookside.
- A shutdown closing a live Match entry.

