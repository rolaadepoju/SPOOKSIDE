# Overnight independent review: Hub → Match → Hub slice (2026-10-14)

Independent review lane (cloud). **Not canonical**: this is a review note for the local builder and the developer. Where it disagrees with a canonical doc, the code at the reviewed commit is the evidence; the decision stays with the developer.

- **Reviewed:** `integration/full-production` at `feb2b5c` ("docs: record the TextChatService migration and the live /spk retest"). Anything the local session has not pushed is not reviewed.
- **Branch:** `cloud/overnight-slice-review` (this file only; no runtime, test or config change).
- **Run here:** `node tools/tests/run-luau-tests.mjs` (496 passed, 0 failed, 59 files), `stylua --check src tests tools/balance` (clean). Selene could not run in the cloud container (its Roblox std download is blocked by the proxy), so lint is unverified here; CI covers it.
- **Not run:** nothing in Studio, nothing on a live server. Every engine-side statement below comes from reading code, and says so.
- **Repro specs:** four contracts were proven failing headlessly with a throwaway spec (appendix A). The spec was removed afterwards; it is not on this branch.

## Slice as the code implements it today

```
Router ──(Level 1-4)──► Beginner (local match, 1 per server, then nothing)
   └──(Level 5+)──────► Hub ──casual.join──► CasualStore.plan/create ──TeleportAsync(accessCode)──► Match
                                                                                                    │
  Match: PlatformSystem.start → MatchAdmission.identify(PrivateServerId) (once)                     │
         MatchService.start → waits ≤30 s for identity → map/mode refusal checks → lifecycle        │
         Waiting(≥2 players) → Loadout 20 s → Locked → Loading → Intro → Countdown → Live 240 s     │
         → Ending (freeze + settle on own thread) → Outro → Podium → Scoreboard → Rewards (≤30 s hold)
         → Closed → 45 s → StagingPublisher sends each player "results" → Hub ◄──────────────────────┘
```

There is no client UI in the pushed code for Current Game, loadout, Ready, results or rewards (`src/client/Controllers` has DevChat, Gameplay, MapPresentation and Presentation only; `Platform/PlatformClient` is a wrapper with no callers). The flow can still be driven with `/spk casual.join` and `/spk hub.return` (`Dev/DevCommands.luau:46-55`) by the one allow-listed account.

---

## MORNING LIVE TEST BLOCKERS

Only items that stop a live Hub → Match → Hub run in the dev universe at `feb2b5c`.

1. **B1 · Current Game cannot produce a running match** (P0-1). With default live config no map is `live`, so Current Game answers `noPlayableMap`. Turning on `custom.allowDevMaps` makes it worse: the Hub reserves `greybox_arena`, the dev Match place contains `dev_greybox_yard`, and the Match server refuses dev maps for Casual anyway. The result is a match server that never starts and keeps advertising itself (P0-2).
2. **B2 · Two players are needed, but only one account can reach the Hub** (P0-3). Managed Casual matches need 2 present players (`ModeCatalog.luau:37`; `DevMinPlayers` is ignored on managed servers, `MatchService.luau:683`). Only UserId 1400765970 can run `/spk test-level5` or any `/spk` command live (`DevTestProfile.luau:57-58`, `DevCommands.luau:100-106`). A second Level 1 account has to grind Beginner matches on servers that die after one match (P0-4). A solo run sits in `Waiting` forever.

Conditional, only if the test's pass criteria include it:

3. **Visible Results/Rewards data** (P0-5). Phases advance and rewards are saved, but nothing sends the per-player result or reward summary to clients. Verify saved rewards with `/spk status` and the F9 server log instead.

**Single action needed from the developer for B2:** either name the second test account's UserId (so it can be allow-listed in `DevTestProfile.DEVELOPERS` and republished), or approve a dev-universe-only `minPlayers = 1` for managed matches (see fix P0-3).

---

## P0 · launch blockers

### P0-1 · The Hub and the Match server disagree on which maps Casual may use

- **Where:**
  - Hub side: `src/shared/Matchmaking/CasualMatchRegistry.luau:94` (evaluate) and `:162` (`creationTarget`: `playableFor(..., settings.custom.allowDevMaps)[1]`).
  - Match side: `src/server/Match/MatchService.luau:733-737` (`refusal`: `allowDev` only when `matchType == "Custom"`) and `:790-795` (reserved map ≠ place map → return).
  - Catalog: `src/shared/Catalog/MapCatalog.luau:35-60`. The order is `crooked_suburb` (planned), then `greybox_arena` (dev), then `dev_greybox_yard` (dev).
  - Dev Match place map: `dev/production-test/server/DevTestMap.server.luau:8`.
- **Failure scenarios:**
  - **Default live config:** no `live` map, so the Hub portal is `unavailable/noPlayableMap` and `casual.join` fails. This is what the morning test hits first.
  - **`custom.allowDevMaps = true`:** the Hub reserves `greybox_arena`, the first dev map. The Match place has `dev_greybox_yard`, so MatchService warns and returns without running.
  - **Even if the ids matched:** `refusal(managed = true)` rejects dev maps for Casual.
  - **`crooked_suburb` flipped to `live`:** the dev Match place still contains the yard, so the same mismatch occurs.
- **Why tests miss it:** `CasualMatchRegistry` is tested against fixtures that list matches on `greybox_arena` with `allowDevMaps` on (`tests/HubBeginner.spec.luau:16`). The Match-side refusal is a local function in engine code that no spec reaches. No spec checks that the two sides use the same rule.
- **Fix:**
  1. One server-side predicate for "may this map host this match type here", used by `creationTarget`, `evaluate` and `MatchService.refusal`.
  2. Give Casual its own dev setting, for example a `casual.allowDevMaps` live setting or, better for the dev universe, a code-side PlaceConfig environment field. The Hub then never depends on an unwritten `PlatformLiveConfig` DataStore document; no tool writes it today.
  3. Record which maps the Match place actually contains, for example PlaceConfig environment `matchMaps = { "dev_greybox_yard" }`, and filter `creationTarget` by it.
  4. Keep `crooked_suburb` `planned` until the Match place carries it.
- **Test:** the appendix A1–A3 contracts: for every live config, any map `creationTarget` returns is accepted by the shared predicate for Casual and is in the environment's `matchMaps`. Move the predicate out of MatchService so it can be headless-tested.
- **Blocks the morning test:** YES.

### P0-2 · A Match server that refuses to run becomes a black hole

- **Where:**
  - `MatchService.luau:790-795` and `:800-804` return early after the server is identified. `:779-782` does too if identification lands after the 30 s wait. Nothing tells the platform.
  - `PlatformSystem.luau:216-231` keeps admitting.
  - `PlatformRuntime.luau:129-178` (`matchHeartbeat`) keeps listing the match as Casual `Waiting`, `joinPolicy = "open"`, because `MatchAdmission.identify` starts it that way (`MatchAdmission.luau:71-80`) and only MatchService ever changes `match.phase`.
- **Failure scenario:** any refusal (map mismatch, unplayable map, unknown mode) leaves a server that admits players and heartbeats a joinable fresh lobby every 5 s. The Hub portal ranks fresh lobbies, and fuller ones, first (`CasualMatchRegistry.luau:133-150`), so every Current Game press funnels into it. Players sit on "arriving" with no match until they leave. The directory entry stays up to 3 h.
- **Why tests miss it:** the platform specs drive `server.match.phase` by hand. No spec models "MatchService declined to start".
- **Fix:** add a seam such as `PlatformSystem.declineMatch(reason)`. It marks `match.phase = "Closed"` (so the heartbeat removes the listing and `MatchDirectory.touch` writes `closed = true`), refuses new arrivals, and sends everyone present to the Hub. MatchService calls it on every early return after identity.
- **Test:** a PlatformRuntime spec where the match is declined. After one tick the Casual listing is gone, the directory entry is closed, a new arrival is refused and sent home, and a present player gets a `results` teleport.
- **Blocks the morning test:** YES as soon as B1 is half-fixed (only one side changed).

### P0-3 · A solo or one-account test cannot start a managed match

- **Where:**
  - `ModeCatalog.luau:37` (`minPlayers = 2`).
  - `MatchService.luau:683` and `:808`: `DevMinPlayers` and `DevLiveSeconds` apply only when `not platformMatch` or `not managed`.
  - `DevTestProfile.luau:57-58`: one allow-listed account.
  - `DevCommands.luau:100-106`: `/spk` only for that account live.
- **Failure scenario:** the developer reaches the Hub with the Level 5 account and presses Current Game. The match reserves and the player is admitted, but `Waiting` needs 2, so the match never starts. A second account starts at Level 1, is routed to Beginner, and cannot use `/spk beginner.next` or `test-level5`.
- **Why tests miss it:** lifecycle specs inject `minPlayers`. The Studio production-test place is unmanaged, so the dev attributes apply there and a solo Studio test "works".
- **Fix, pick one:**
  - **(a)** Allow-list the second account (needs its UserId; republish).
  - **(b)** Honour `DevMinPlayers` on managed servers only when `PlatformSystem.environment().name == "private-dev"`.

  (b) also shortens rounds through `DevLiveSeconds` (Live is otherwise 240 s on the Match server). Never enable it outside the dev universe.
- **Test:** a spec for the environment gate: in `private-dev`, `minPlayers` comes from the map attribute; with no environment or another one, it comes from ModeCatalog.
- **Blocks the morning test:** YES unless two Level 5+ accounts are available.

### P0-4 · Beginner servers die after one match and keep receiving new players

- **Where:**
  - `MatchService.luau:770` (start asserts single use).
  - `MatchTypes` `Closed` is terminal.
  - `BeginnerRuntime.luau:89-126` moves only Level 5+ players after `Closed`.
  - `BeginnerRuntime.luau:132-182` (`beginner.next`) teleports to the public place id with no access code (`RobloxServices.luau:66-73`).
  - No staging pushes on Beginner: `PlatformRuntime.luau:193-199` and `StagingPublisher.luau:98-103` are Match-only, and `Staging.flowFor` never returns `"beginner"`.
- **Failure scenario:**
  1. The first Beginner match closes. Level 1–4 players stay on a server with no match, no push, and no automatic next step.
  2. Roblox public matchmaking keeps placing new Router arrivals into that server because it has free slots, so they land in a dead match.
  3. `beginner.next` sends players to "a fresh public Beginner server", which may itself be dead. Nothing guarantees freshness.
  4. Over time most Beginner servers are dead.
- **Why tests miss it:** `HubBeginner.spec` checks `beginner.next` with a fake teleport port and never models where Roblox places a public teleport. MatchService is engine code.
- **Fix (recommended):** let MatchService run consecutive matches on Beginner (and unmanaged) places. After `Closed` plus a short gap, reset the lifecycle with a **new matchId** (ledger keys are per matchId, so there is no double pay), clear the roster and `settlement`, and reset KeepThePumpkinRules. Keep `beginner.next` only as a party "move together" tool.

  Alternative: reserve Beginner servers like Match servers. That is heavier and changes the Router.
- **Test:** pure-test the reset decision with a state machine in `Shared/Match`, for example `MatchCycle`: after `Closed` plus N seconds a new id is issued, the previous result is untouched, and a second settle for the old id is refused.
- **Blocks the morning test:** NO (the Hub → Match → Hub account is Level 5). **Blocks launch:** YES.

### P0-5 · No server → client channel for results or rewards

- **Where:**
  - `src/shared/UX/ResultsViews.luau` is never required by server code (only `tests/TutorialUX.spec.luau:12`).
  - `MatchService.luau:203-222` publishes only `MatchId`, `MatchType`, `Mode`, `Map`, `Phase`, `PhaseEndsAt`, `Cue` and `Completion`.
  - No push carries the frozen result or the `MatchSettlement.Summary`.
- **Failure scenario:** the Results, Top 3, Scoreboard and Rewards screens have phases but no data. A builder could fill the gap from client-side guesses (forbidden) or from `query.profile` diffs. The diffs are wrong for relayed players and for anyone whose settlement was still running.
- **Why tests miss it:** `ResultsViews` is pure and tested in isolation; nothing tests the wiring.
- **Fix:**
  1. After `settleAll`, push one `matchResult` topic per present player: `ResultsViews` built from the frozen result and that player's own summary. A relayed or failed settlement sends the degraded "rewards added" view.
  2. Also publish the public scoreboard (no private data) once at `Ending`.
  3. Clients must also be able to *query* it (`query.lastMatch` on the Match role), because pushes can be missed (P1-5).
- **Test:** a spec over a builder function `MatchResults.viewFor(result, userId, outcome)`. Local, relayed, pending, failed and skipped outcomes each produce a view; nothing leaks another player's summary.
- **Blocks the morning test:** only if "Results → Rewards" must show real numbers.

---

## P1 · serious

### P1-1 · The join-in-progress cut-off (30 s) is far below the reward floor (84 s)

- **Where:**
  - `LiveConfig.luau:87` (`joinCutoffSeconds = 30`).
  - `MatchLifecycle.luau:48` (Live 240 s).
  - `Participation.luau:25-33` (`max(min(30, M), 0.35·M)`, which is 84 s at M = 240).
  - The Match server never re-checks the cut-off: `MatchAdmission.luau:138-150`, `MatchTypes.luau:89-103`.
- **Failure scenario:** the Hub shows "In progress · 0:50 left" and sends the player. After a 10–20 s teleport they play about 30 s and earn nothing (`absent`). This is honest but feels like a bug. A slow teleport can also arrive after the cut-off and still be admitted.
- **Why tests miss it:** the cut-off and the participation floor are each tested alone (appendix B1 shows the gap).
- **Fix:**
  - Derive the cut-off from the floor plus a teleport budget. One way is to publish `liveStartedAt` in the listing so the Hub can compute `endsAt - now ≥ floor(M) + 20`.
  - Re-check the same rule in `MatchAdmission.arrive`.
  - Show "joins too late to earn" honestly if a join below the floor is still allowed.
  - This is matchmaking, not economy: no reward value changes.
- **Test:** for the default config, any join the Hub accepts with a 20 s teleport is still `active` given activity (appendix B1). Admission refuses a Casual joiner past the cut-off.
- **Blocks the morning test:** no (fresh match).

### P1-2 · Match identity is read once and never retried

- **Where:** `PlatformSystem.luau:202-204` (`MatchAdmission.identify` once), `MatchDirectory.luau:125-128` (a read error looks the same as "no entry").
- **Failure scenario:** one MemoryStore throttle or error at boot means no match on this server. Every arrival is sent home, and MatchService gives up after 30 s. The party that reserved it is bounced, and the listing lingers until its 30 s TTL.
- **Why tests miss it:** the fakes either have the entry or do not; none fails transiently.
- **Fix:** retry identification with backoff for about 20 s, and distinguish "store error" from "no entry". Only "no entry" or "closed" is final.
- **Test:** a fake store that fails the first two reads and then succeeds identifies the match.
- **Blocks the morning test:** no (rare).

### P1-3 · Refused Match arrivals can be stranded

- **Where:**
  - `PlatformSystem.luau:206-224`: `sendHome` is fire-and-forget. If it gives up, nobody retries, because `StagingPublisher.tickMatch` only walks `match.present`, which excludes refused players.
  - `GameplaySystem.luau:47-63`: refused players still get a gameplay body.
- **Failure scenario:**
  1. A full or Closed match, or a server with no identity, refuses an arrival.
  2. The teleport home fails all 3 attempts, and TeleportPolicy `results` gives up.
  3. The player stays on a Match server with no UI path. `hub.return` works only if a client button exists.
- **Fix:** keep a `refused` set, retry `sendHome` on the platform tick (like the `results` loop), and skip `CharacterService.prepare` for non-rostered players.
- **Test:** a refused arrival whose teleport fails is retried on the next tick until it leaves.
- **Blocks the morning test:** no.

### P1-4 · The tutorial is never invoked and can never complete

- **Where:**
  - `TutorialFlow.record` and `TutorialFlow.skip` have no callers in `src/` (`TutorialFlow.luau:106,138,142`).
  - `BeginnerRuntime.luau:64-65` answers `next = "tutorial"` while it is incomplete.
  - Ranked requires it: `RankedEligibility.luau:48-50`, `LiveConfig.luau:73`.
  - Beginner players are rostered into the match with no tutorial gate (`MatchService.luau:864-869`).
- **Failure scenario:**
  - A Beginner HUD wired to `query.beginner.next` shows "tutorial" forever and never "play".
  - No profile can ever become Ranked-eligible. That includes the `/spk test-level5` account: Level 5+ players are bounced out of Beginner, the only place a tutorial could run.
- **Why tests miss it:** "query.beginner: tutorial first, then play, then graduate" (`HubBeginner.spec`) records steps by hand.
- **Fix:**
  - For this slice, either hide `next = "tutorial"` (treat it as `play`) until the Yard exists, or wire the match's semantic events (dash, grab, throw, possession) to `TutorialFlow.record` on Beginner.
  - Add a server `tutorial.skip` for Level 5+ per `FTUE_AND_BEGINNER.md:31`.
  - Until then, set `ranked.requireTutorial = false` for closed tests or Ranked is unreachable.
- **Test:** an integration-level spec where a Beginner result's events for a player advance `Tutorial.Steps`.
- **Blocks the morning test:** no.

### P1-5 · Pushes can be lost before the client listens, and the staging dedupe never resends them

- **Where:**
  - `PlatformClient.luau:44-60`: `on()` connects only if `PlatformRemotes` already exists, and only once. `request()` returns `SERVICE_UNAVAILABLE` immediately if the folder is missing.
  - The remotes are created after `LiveConfigLoader.load` (a DataStore read) in `PlatformSystem.start`.
  - `StagingPublisher.push` dedupes by signature (`StagingPublisher.luau:40-46`), so a first push that went unheard is not resent until the stage changes.
  - The Hub's `graduation` push is sent as soon as routing decides (`PlatformRuntime.luau:263-265`), usually before any UI exists.
- **Failure scenario:** the UI misses "arriving" or "graduation pending" and shows nothing until the next change. On a slow boot, the client's first request fails with `SERVICE_UNAVAILABLE` even though the server is fine.
- **Fix:**
  - The client waits for `PlatformRemotes`, retries the push connection, and treats pushes as hints.
  - On every place start it queries the state (`query.hub`, `query.beginner`, and a Match-side `query.staging` or `query.lastMatch`).
  - On the server, clear a player's staging signature on their first request so the next tick re-sends.
- **Test:** headless: `StagingPublisher` re-sends after a `resync(userId)`. In Studio: join with the remotes delayed.
- **Blocks the morning test:** no for a chat-driven test; yes for a UI-driven one if the UI depends on the first push.

### P1-6 · "Ready" does not exist on the server

- **Where:**
  - `Staging.loadoutDeadline` (`Staging.luau:103-117`) has no caller in `src/`.
  - Loadout is a fixed 20 s (`MatchLifecycle.luau:43`).
  - There is no ready intent or remote. `RequestLoadout` (`MatchService.luau:350-385`) only stores the choice.
- **Failure scenario:** a Ready button in the UI does nothing visible, and players always wait out the 20 s.
- **Fix:** treat a valid `RequestLoadout` during `Loadout` as ready (or add `SetReady`). Feed `ready/present` into `Staging.loadoutDeadline` from `step()` by shortening `state.phaseEndsAt`. It must never extend.
- **Test:** the lifecycle advances to `Locked` within the grace period once all present players are ready, and never later than the original deadline.
- **Blocks the morning test:** no (the timer still runs).

### P1-7 · Docs promise Casual "Play Again" and kept disconnect rewards; the code does neither

- **Where:**
  - Code: `Staging.options` gives Casual `returnHub` only (`Staging.luau:94-101`). `Eligibility.luau:103-116` pays only `finished and active`.
  - Docs: `MODES_AND_MATCH_FLOW.md:41` ("back to Current Game or Hub"), `MATCH_STAGING.md:22`, `POST_MATCH_UX.md:106` ("auto-press PLAY"), and `NEXT_PLAYABLE_SLICE.md:121` (S11: "rewards for time played are kept").
- **Risk:**
  - The builder adds a Casual Play Again button with no server intent behind it (`casual.join` is Hub-only).
  - Or the builder writes reward copy that promises payouts to leavers.
- **Recommendation:**
  - For this slice, keep Casual as **Return to Hub only**, with the 45 s auto-return. If Play Again is wanted later, it should be a Hub-arrival hint (`purpose = "results", next = "casual"`) that runs `casual.join` server-side once the profile is ready. Teleport data is a hint only.
  - Fix S11 to "leavers keep match history only; no XP or Coins" (copy PM-35 already says this).
- **Blocks the morning test:** no.

### P1-8 · Join-in-progress and respawn have no safe spawn

- **Where:** `MatchService.luau:323-347` (`placeAtStart` runs only on `Loading`). No `SpawnLocation` exists in any map or dev map (`grep SpawnLocation` returns nothing). `CharacterService` never positions characters.
- **Failure scenario:** a join-in-progress player, or anyone who resets or dies, spawns at the engine default. On the dev yard that may look fine; on the Crooked Suburb it can be inside geometry or at the pumpkin.
- **Fix:** on `CharacterAdded` for a rostered player after `Loading`, place them with `SpawnResolver` against live actor positions (the "safe spawn" in `MATCH_STAGING.md:42`).
- **Blocks the morning test:** no (fresh match).

---

## P2 · polish and latent

| # | Where | Issue | Fix |
|---|---|---|---|
| P2-1 | `StagingPublisher.luau:140-156` | The post-match return teleports one player per `TeleportAsync`, serially, inside the platform tick (up to 16 yields per tick). | Batch every due player into one `results` request. |
| P2-2 | `MatchService.luau:306-311` vs `:371-377` | `lockLoadouts` re-resolves from the saved profile, so a read-only profile's in-match pick (whose save was refused) is discarded at the lock. | Lock `member.loadout` when it is valid; resolve only when it is unset. |
| P2-3 | `MatchService.luau:836-848` (BindToClose) | Shutdown never marks the directory entry closed or removes the listing. Engine behaviour not verified here: if a soft shutdown restarts a reserved server with the same PrivateServerId, `identify` finds a not-closed entry and runs a second match under the **same matchId**. The ledger then silently pays nothing for it. | Mark the entry closed and remove the listing in BindToClose; refuse to identify an entry older than the match length plus margin. |
| P2-4 | Lease hand-off (`ProfileService.luau:524-533`) | If the Hub's release write fails, the entry is dropped, so a later release request is never honoured. The Match server waits for `RELEASE_GRACE_SECONDS` (90 s) and the player misses Loadout. | Acceptable for now; log it. Consider retrying the release from a "pending release" list on autosave. |
| P2-5 | `HubHandlers.luau:73`, `ProfileSchema.luau:86` | `Beginner.MatchesPlayed` is never written, so `beginner_graduated.matches` is always 0 and the onboarding phase logic (`Onboarding.luau:44`) reads a constant. | Increment it in Beginner settlement (official, finished) or drop the field from telemetry. |
| P2-6 | `CasualMatchRegistry.luau:99-129` | A match in Locked…Countdown or in results is refused, so at low player counts a Current Game press during that window creates a second, one-player lobby that waits forever. | At low player counts, prefer "next match on this server", or merge lone lobbies. Needs a decision, not a quick fix. |
| P2-7 | `PlaceDirectory.luau:82-84` + `ProfileStoreConfig.luau:104-105` | A universe missing from PlaceConfig (the future production universe) runs a local match on any place with a map, using **memory profiles**. Publishing production before its PlaceConfig entry exists ships a non-saving game. | Add it to the pre-launch checklist; consider refusing gameplay when not in Studio and not configured. |
| P2-8 | `DevCommands.luau:100-103` | In Studio anyone can use `/spk`, including other Team Test clients. Harmless (Studio only; `test-level5` refuses in Studio). | None needed; note only. |
| P2-9 | Menus | No gamepad or touch navigation exists for menus (no `GuiService.SelectedObject` use anywhere). Gameplay bindings do have gamepad and touch slots (`InputBindings.luau:18,39,58`). | Build the slice UI with gamepad selection and touch targets from the start (`RESPONSIVE_INPUT_MATRIX.md`). |
| P2-10 | Dev Beginner place | Runs 1-player, 40 s rounds (`DevTestMap.server.luau:9-10`, unmanaged), while the docs say 2 players and 240 s. | Do not use dev-place timings for closed-test pacing; record this in `NEXT_PLAYABLE_SLICE`. |
| P2-11 | `PlatformSystem.luau:288-302` | The Beginner phase is observed every 2 s, so graduation and any future auto-next can lag up to 2 s. | Fine; note only. |

---

## Audit checklist (each item asked for)

| Item | Verdict | Notes |
|---|---|---|
| Profile lease release/acquire during teleports | **OK, with P2-4** | Release on `PlayerRemoving`; the destination does quiet retries, then a release request, then a stale takeover (`ProfileService.luau:286-383`). An absent player owned elsewhere gets a detached, never-saved copy and never a release request (`:329-342`). |
| Duplicate settlement | **OK, with P2-3** | Settled once per lifecycle (`MatchLifecycle` `settle` flag). The local path and the relay share ledger keys, and the relay is keyed `settle:<MatchId>`. Any Beginner match restart (P0-4) **must** use a new matchId. |
| Failed teleport recovery | **OK, with P1-3** | Per-purpose give-up hooks (`PlatformServer.luau:108-139`); Casual seat holds are released; `results` keeps retrying each tick. Refused arrivals are the gap. |
| Match context spoofing | **OK** | Identity comes from `game.PrivateServerId` against the server-written directory (`MatchAdmission.luau:44-81`). Teleport data is read only for a party hint, and only off Match (`PlatformRuntime.luau:209-213`). |
| Malformed teleport data | **OK** | `pcall`, type and length checks (`PlatformSystem.luau:148-156`); party membership is re-checked against the store (`PartyTravel.luau:199-225`). |
| Late join handling | **P1-1, P1-8** | Admission checks phase, policy and capacity, but not the cut-off. No safe spawn. |
| Reward eligibility vs JIP cut-off | **P1-1** | 30 s cut-off vs 84 s floor. |
| Hub accidentally starting gameplay | **OK** | The role gate (`GameplaySystem.luau:87-94`, `PlaceDirectory.luau:82-84`); the Hub build has no map. |
| Match place starting without valid context | **OK, with P0-2 / P1-2** | No identity: arrivals are sent home and MatchService gives up. A refusal *after* identity is the black hole (P0-2). |
| Beginner one-match dead server | **P0-4** | Confirmed. |
| Tutorial invocation | **P1-4** | Never invoked. |
| Level 5 graduation state | **OK** | Pending is derived from the profile; `graduation.complete` is idempotent and Hub-only; pending does not block `casual.join` (`HubState.luau:275`). Until a client calls `graduation.complete`, every Hub arrival re-pushes `graduation pending` (`/spk graduation.complete` exists for the test). |
| Casual Play Again | **P1-7** | Not in code; the docs disagree. |
| Mobile/controller flow | **P2-9** | No menu UI to review yet. |
| TextChatService dev command security | **OK** | Identity from the server's `TextSource`; the private-dev environment gate (`DevInspectorSystem.luau:53-59`); an explicit UserId allow-list; no arguments; 1.5 s limit; intents go through every gateway gate. `test-level5` refuses in Studio, outside the universe, off the `dev` store, and on Level 5+. |
| Abandoned/disconnected settlement | **OK** | Absent players are settled locally with one releasing write, or relayed with retry for 15 min and a shutdown flush. Casual leavers get history only (see P1-7 for the doc mismatch). |
| Server shutdown during transition | **Partly** | Settled matches finish during BindToClose (≤15 s, then a relay flush). A shutdown during Live drops the match with no record (acceptable for Casual). See P2-3. |

---

## Doc contradictions that could make the builder implement the wrong thing

Verified against code at `feb2b5c`. The reconciliation set was written at `2bd7ab8`, 21 commits earlier.

1. **Beginner post-match.**
   - Docs: `CANONICAL_STATE.md:177` ("Beginner offers only `nextBeginner`"), `MATCH_STAGING.md:22`, and `FTUE_AND_BEGINNER.md:294` (BEG-04, "the server picks").
   - Code: Beginner never receives a staging push or the `nextBeginner` option (P0-4).
   - Risk: wiring BEG-04 to a push that never arrives.
2. **Casual Play Again** (P1-7): `MODES_AND_MATCH_FLOW.md:41`, `MATCH_STAGING.md:22`, `POST_MATCH_UX.md:106` vs `Staging.luau:94-101`.
3. **Disconnect rewards kept:** `NEXT_PLAYABLE_SLICE.md:121` vs `Eligibility.luau:103-116`.
4. **Join-in-progress means "past the lock".**
   - Docs: `MATCH_STAGING.md:42`.
   - Code: only `Live` is join-in-progress. Locked through Countdown is refused (`MatchTypes.luau:99-102`).
   - `HUB_UX.md:212` also says the match refuses a traveller who passes the cut-off; it does not (P1-1).
5. **Beginner minimum players.**
   - Docs: `NEXT_PLAYABLE_SLICE.md:60`, C-37 and C-48 say 2.
   - Dev Beginner place: runs with 1 (P2-10).
   - Production code: 2.
6. **GameplaySystem starts whenever `workspace.Map` exists.**
   - Stale: `HUB_MINIMUM_SLICE.md:8`, C-49 (`CONTRADICTION_REGISTER.md:64`), and the Orientation section of `CLAUDE.md`.
   - Code: the place role decides (`3614376`).
7. **PlaceConfig all zero, routing inert.**
   - Stale: `CANONICAL_STATE.md:28,33` and `NEXT_PLAYABLE_SLICE.md:40,135`.
   - Code: the four dev ids are set (`PlaceConfig.luau:27-40`).
8. **Beginner join-in-progress (D-06) listed as open.**
   - Code already rosters every Beginner arrival at any phase, with no cut-off and no tutorial gate (`MatchService.luau:864-869`, `:238-279`).
   - Risk: assuming the Casual cut-off protects Beginner.
9. **Read-only beginners.**
   - Docs: `FTUE_AND_BEGINNER.md:329` and QA PS-8 assume they play in Beginner.
   - Code: they are routed to the Hub (`PlayerRouting.luau:95-97,111-119`).
10. **`Beginner.MatchesPlayed` "exists".**
    - Docs: `FTUE_AND_BEGINNER.md:396`, `CLOSED_TEST_TELEMETRY.md:35`.
    - Code: it is never written (P2-5).
11. **Tutorial skip rules LOCKED** (`FTUE_AND_BEGINNER.md:31`), but there is no tutorial runtime and no skip path (P1-4).
12. **Verification status disagrees between docs.**
    - `PLATFORM_STUDIO_VERIFICATION.md:32` says the Router → Beginner retest is "pending". `PERSISTENCE_STUDIO_VERIFICATION.md:129` and the journal say it passed.
    - `PERSISTENCE_STUDIO_VERIFICATION.md:12` says nothing reached LIVE GAME SERVER, yet `:96` labels evidence LIVE GAME SERVER.
    - `CANONICAL_STATE.md:27-28` says checks 1–13 were "not yet run"; several are now recorded PASS.
    - No doc claims a verified second Beginner match, graduation teleport, Play Again, or Hub → Match → Hub.

Consistent: graduation is Level 5 only (no match count, no tutorial requirement); place roles are Router, Beginner, Hub and Match, with Casual, Ranked and Custom as match types on one Match place; the Match server's auto-return is 45 s; Keep rules are identical in Beginner and Casual; there are no bots.

---

## TOP 10 RISKS

1. **Hub/Match map disagreement** creates matches that never start (P0-1).
2. **Black-hole Match servers** soak up every Current Game press once anything refuses (P0-2).
3. **Dead Beginner servers** accumulate and keep receiving new players (P0-4).
4. **No results/rewards data path**, so the UI is built on guesses or profile diffs (P0-5).
5. **The join-in-progress cut-off sends players into matches they cannot earn from** (P1-1).
6. **The tutorial is never recorded**, so the Beginner HUD stalls on "tutorial" and Ranked is unreachable (P1-4).
7. **Lost first pushes plus the client's no-wait remotes** produce a blank UI on slow boots (P1-5).
8. **Low-population lobby splitting:** two players can sit in separate one-player lobbies (P0-3, P2-6).
9. **One-shot Match identity:** a single MemoryStore hiccup bounces a whole match (P1-2).
10. **Stale reconciliation docs** steer the builder toward Casual Play Again, Beginner push options and the old place-gating story (doc list above).

## RECOMMENDED FIRST 5 FIXES

1. **One map-playability predicate, plus the dev Match place's map list** (P0-1). Shared by `CasualMatchRegistry` and `MatchService.refusal`; dev-universe Casual allowed only on maps the Match place contains. Code-side, not the `PlatformLiveConfig` DataStore. Add the appendix A1–A3 contracts as real specs with the fix.
2. **`declineMatch` seam** (P0-2): any MatchService early return after identity closes the listing and directory entry and sends players home.
3. **Unblock the two-player requirement for the dev test** (P0-3): allow-list the second account (needs its UserId) or a `private-dev`-only `DevMinPlayers` on managed servers.
4. **Per-player result and reward push plus `query.lastMatch`** (P0-5), built with `ResultsViews` from the frozen result and that player's own summary, with the degraded view for relayed or failed outcomes.
5. **Beginner match cycling with a new matchId per match** (P0-4), before any Level 1–4 closed test.

Right after those: the cut-off fix (P1-1) and the tutorial decision (P1-4: hide it or wire it, and `ranked.requireTutorial` for closed tests).

## SAFE TO MERGE REVIEW BRANCH: YES

This branch adds this one document and changes no runtime, test, config or project file, so CI and the Rojo builds are unaffected. Merging is still the developer's call. It is a review note, not a canonical doc, so it is deliberately not linked from `docs/00_HOME.md` or the reconciliation index (to avoid merge conflicts with the local session).

---

## Appendix A · throwaway repro spec (run, then deleted)

Copied into `tests/ZReviewRepro.spec.luau`, run with `node tools/tests/run-luau-tests.mjs ZReviewRepro`, then removed. Each case states a contract; a FAIL is a finding.

```lua
-- The rule MatchService.refusal applies on a managed Match server (MatchService.luau:733-737).
local function matchServerAccepts(config, matchType, mapId, modeId)
	local allowDev = matchType == "Custom" and config.settings.custom.allowDevMaps
	return MapCatalog.isPlayable(mapId, modeId, FeatureFlags.disabledSet(config.flags), allowDev)
end
-- A1 default config: creationTarget({ partySize = 1 }, LiveConfig.default()) returns a map
-- A2 allowDevMaps: the map creationTarget returns satisfies matchServerAccepts(config, "Casual", ...)
-- A3 allowDevMaps: creationTarget returns "dev_greybox_yard" (the dev Match place's map)
-- B1 Participation.evaluate({ playedSeconds = joinCutoffSeconds, <active activity> }, Live) == "active"
```

Output at `feb2b5c`:

```
FAIL  REPRO A1 default config: the Hub can create a Casual match
      map for a new Casual match (got nil: noPlayableMap), got false
FAIL  REPRO A2 allowDevMaps: the map the Hub reserves for Casual is one the Match server runs
      Match server accepts Casual on greybox_arena, got false
FAIL  REPRO A3 allowDevMaps: the Hub picks the map the dev Match place contains
      dev Match place map (DevTestMap.server.luau:8): expected "dev_greybox_yard", got "greybox_arena"
FAIL  REPRO B1 a joiner the Hub admits at the cut-off, even with an instant teleport, can earn
      participation at cut-off: expected "active", got "absent"
[repro] Live 240s needs 84s played; cut-off is 30s
```

Once the matching fix lands, A1–A3 and B1 (with the teleport budget the fix picks) should become permanent specs.
