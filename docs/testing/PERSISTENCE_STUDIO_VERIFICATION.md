# Persistence Studio verification

What the headless specs cannot prove about [[PERSISTENCE]]: real `UpdateAsync` behaviour, budgets and multi-server timing. Back to [[00_HOME]].

**Evidence levels used on this page**

| Level | Meaning |
|---|---|
| HEADLESS VERIFIED | `node tools/tests/run-luau-tests.mjs` (fake stores, deterministic) |
| STUDIO VERIFIED | Real engine in Studio, but session-memory storage or no second server |
| LIVE ROBLOX SERVICE VERIFIED | Real Roblox DataStore / MemoryStore of the private dev universe, from published places opened in Studio (*Studio Access to API Services* on). Not a live game server. |
| LIVE GAME SERVER | A real Roblox server joined by a Roblox client. **Nothing on this page has reached this level yet.** |

## Private dev universe (test infrastructure, not the public release)

| | |
|---|---|
| Experience | **SPOOKSIDE DEV - Platform Test** |
| Universe (GameId) | **10770745836** |
| Owner | RolaWorks group (446344096); every place's creator checked with `MarketplaceService:GetProductInfo` |
| Visibility | Private: Studio's Manage Audience shows "Only available to you and your collaborators". Not released, no monetization, no products. |
| Team Create | Off (builds are published from the repo with *Publish As*) |
| Studio API access | On (needed for these checks); HTTP, third-party sales and third-party teleports off |
| Created | 2026-10-13 |

| Role | PlaceId | Published build | Notes |
|---|---|---|---|
| Router (start place) | 102083241386412 | `default.project.json` | No map. Only routes: never starts gameplay, no character while it waits |
| Beginner | 117252960645693 | `default.project.json` | Production code + the Crooked Suburb kit: THE YARD and the Beginner Keep arena are built at runtime ([THE_YARD](../architecture/THE_YARD.md); since 2026-10-15, replacing the DEV GREYBOX YARD `DevTestMap`) |
| Hub | 79897567833540 | `default.project.json` | No map; never starts a match, even with map geometry |
| Match | 131727241603398 | `production-test.project.json` | Production code + the DEV GREYBOX YARD; Casual/Ranked stay refused there until a map is `live` |

**Publishing the dev places.** `node tools/roblox/build-dev-places.mjs` builds `spookside-dev-<role>.rbxlx` from the project each role needs, takes the ids from `PlaceConfig`, and refuses builds where the greybox yard is in the wrong place, the place-role gate is missing, or `STUDIO_MODE` is not `"memory"`. Then, per file: open it in Studio, *File → Publish As* → RolaWorks → "SPOOKSIDE DEV - Platform Test" → overwrite the place whose name ends `_1` (Router), `_2` (Beginner), `_3` (Hub) or `_4` (Match), and check the reopened place's `game.PlaceId`. Every place runs the same code; the role comes from the PlaceId, never from the map.

The four ids live in `Platform/Roblox/PlaceConfig` under the universe's own entry (environment `private-dev`), so they never apply in any other universe. Live servers there keep profiles under the DataStore scope **`dev`**; Studio uses session memory unless the place has the ServerStorage attribute `SpooksidePersistence = "isolated"` (scope **`studio`**). That attribute was set only in local, never-published Studio sessions and removed afterwards; no published version contains it.

Why not the existing private universe 10769820302 ("SPOOKSIDE DEV – Greybox Test")? Its start place is the greybox test place; the Router has to be the start place (players can only enter a universe through it), so reusing it would have meant overwriting that place.

## Checklist

How to run it: open a place of the dev universe in Studio (Asset Manager), set the attribute above in the Edit DataModel (never publish it), Play. `ServerStorage.SpooksideDevInspector.Snapshot` (DEV-only, `Systems/DevInspectorSystem`) shows each loaded profile's lease, dirty flag, last write and inbox counts; read raw records with `DataStoreService:GetDataStore("SpooksideProfiles", "studio"):GetAsync(key, options)` with `options.UseCache = false` (cached reads lag by a few seconds).

| # | Check | Expected | Result 2026-10-13 |
|---|---|---|---|
| 1 | Play, change the profile, stop, play again | Change kept; `storage: datastore:SpooksideProfiles/studio (studio-isolated)` | **PASS** (LIVE SERVICE): lease in storage = inspector lease, `Loads 1`, UserId attached to the key; marker set in memory reached storage on autosave; rejoin loaded it |
| 2 | Inspect `player_<id>` | `Data`, `Session = nil` after stop, `Meta.Writes` increasing, UserId attached | **PASS** (LIVE SERVICE) |
| 3 | Stay 2+ minutes | One write per ~60 s, none extra while idle | **PASS** (LIVE SERVICE): first autosave 69 s after load, next 60.9 s later |
| 4 | Local server with two clients | Two sessions, no warnings | **PASS** (LIVE SERVICE): Player1 (−1) and Player2 (−2) each held a lease |
| 5 | Second server, same account, first still holds the lease | Second waits and requests release; first hands over on its next autosave and kicks "opened on another server" | **PASS** (LIVE SERVICE): Beginner session waited ~40 s, Hub honoured the request on its autosave (`ended: handedOver`, kick), Beginner acquired with its own lease |
| 6 | Hard-stop a server holding a lease, rejoin | Rejoin waits ≤ `RELEASE_GRACE` | Not run as stated (no process kill with a player in). Stale-lease takeover proven instead (row S below) |
| 7 | API access off, play | Kicked "couldn't load … storeUnavailable"; nothing written | **PASS** (LIVE SERVICE): 120 s of backed-off retries, `unavailable`, `[Match] … not rostered: profile unavailable`, kick; stored `Writes` unchanged |
| 8 | Stop with players in | Every session released within the `BindToClose` budget | **PASS** (LIVE SERVICE) for one player: release landed ~3 s after Stop (`Session = nil`) |
| 9 | Test product purchase | Granted only after commit, once | Not run: no developer products exist (none were created; none may be invented) |
| 10 | `GetRequestBudgetForRequestType(UpdateAsync)` during check 3 | Stays well above zero | **PASS** (LIVE SERVICE): 579–707 |
| 11 | Ranked: leave a running match for the Hub, let the match end | `relayed: detached:queued`; the owner applies it once; inbox empty after its next write | **PASS** (LIVE SERVICE), see "Cross-server relay" below. Not on live game servers |
| 12 | Same, but the player is offline (lock free) | The match server settles it itself and releases | **PASS** (LIVE SERVICE): `local` settlement, session released; found the per-key write queueing fixed below |
| 13 | API access off at match end | `pending`, then `relayed` within 15 min | Not run on real services; HEADLESS VERIFIED (`SettlementRelay.spec` 4) |
| S | Stale foreign lease on a test key | Taken on the first attempt | **PASS** (LIVE SERVICE) on `player_-9001` |
| O | Old owner writes after a takeover | Refused (`lost`), new owner's data intact | **PASS** (LIVE SERVICE): `ProfileSession.write` with the old session id → `lost`, stored data unchanged |
| N | Newer-schema record (`Version = 99`) | Read-only, no lease, never written | **PASS** (LIVE SERVICE) on `player_-9002`: `readOnly`, save refused, `Writes` unchanged |
| C | Corrupt record | Unavailable, never overwritten | **PASS** (LIVE SERVICE) on `player_-9003` |
| R | Profile readiness while loading / unavailable | Claims, Coin spend, queue, graduation, save refused | **PASS** (LIVE SERVICE): `reward.daily`, `unlock.attack`, `query.beginner`, `beginner.next` → `PROFILE_NOT_READY`; `ranked.queue` refused on Beginner (`NOT_AVAILABLE_HERE`); `save`/`commit`/`update` false. Read-only profiles: HEADLESS VERIFIED (`SettlementRelay.spec`, placeholders) |
| M | Idle Hub MemoryStore usage | No quota errors | **FAIL, then fixed and PASS** (LIVE SERVICE), see Bugs |

Test keys `player_-1`, `player_-2` (Studio local-server players) and `player_-9001..-9003` (synthetic) live only in the `studio` scope of the dev universe; the developer's own account was used in that scope too.

### Cross-server relay (checks 11 and 12)

Two real Roblox processes against the real DataStore of the dev universe:

1. **Server B**: the Beginner place as a Studio local server with two players (Player2 keeps it alive), running the production `MatchService` (local Beginner match, 40 s Live).
2. Player1 (−1) left mid-match; B released the profile at once (`match_abandoned`).
3. **Owner A**: a second Studio process running the production `ProfileService` + `SettlementRelay` handler + post-match step on the same store took Player1's profile (fresh lease).
4. B's match ended: `settled -1 (relayed: detached:queued) … absent abandoned`; Player2 settled locally (`local: committed`).
5. Storage: lease = A's, inbox = `settle:<matchId>` (body v1), profile data without the match yet.
6. A's autosave applied it once in memory (match key, history 1 → 2, 0 XP / 0 Coins / no Casual stats for an abandoner); A's next write stored it and emptied the inbox.
7. The same message replayed after consumption: accepted, applied as a ledger no-op, removed; history, XP and Coins unchanged.
8. **Ranked abandon** (server-built but synthetic result, since one account cannot form an 8-player lobby): B's production `PlayerSettlement` relayed it (`detached:queued`), a duplicate send answered `duplicate`; A applied it once: RP 500 → 450 (−50), `ranked:<id>:rp` stored, `RPDelta −50` in history, Ranked stats +1. A fresh re-send after consumption changed nothing (RP stayed 450).

What this is not: a live game server. A was a Studio process running the production modules on the real store, not a Hub server with a connected client.

An earlier run with Play Solo showed why: a solo Studio session (like a live server) shuts down ~12 s after its only player leaves, before the match ends, so nothing settles. That is by design (an emptied match aborts), and it is why the relay test needs a second player keeping the match server alive.

## Bugs found and fixed (2026-10-13)

| Bug | Evidence | Fix |
|---|---|---|
| Idle Hubs exhausted the universe's MemoryStore quota | `TotalRequestsOverLimit … HashMap.ListItems … spk.v1.casual` every few seconds on an idle Hub. Hash-map `ListItemsAsync` costs partitions scanned + items returned; the quota is 1000 + 120 × users/min per universe (same in Studio). Every other platform MemoryStore request would have failed with it | `fix: list platform MemoryStore maps from sorted maps`: the Casual listings and the Ranked queue are sorted maps (`GetRangeAsync` costs the items returned, 1 when empty). Re-verified: 90 s idle Hub, no quota errors, `query.hub` portal fresh |
| An absent player settled locally did acquire, commit and release on one key within seconds | `DataStore request was added to queue … Key = player_<id>` | `fix: settle absent players with one releasing write` |
| `beginner.next` answered `NOT_AVAILABLE_HERE` while the profile was loading | Readiness check R | `fix: answer PROFILE_NOT_READY for beginner.next while loading`; re-verified live-service during check 7 |

## First live Roblox Player test (2026-10-14 01:47 UTC)

**Reported:** launching "SPOOKSIDE DEV - Platform Test" put the developer straight into DEV GREYBOX YARD as the Werewolf with a Keep match running; no Router → Beginner teleport was noticed in about 80 s. Classified as a failure.

**What the evidence shows (LIVE GAME SERVER, Roblox Player client log `…_Player_0627A_last.log`):**

| UTC | Client log |
|---|---|
| 01:47:12.751 | Joining game, place 102083241386412 (Router) |
| 01:47:16.077 | `doTeleport` |
| 01:47:17.110 | `Teleported.` |
| 01:47:17.134 | Joining game, place 117252960645693 (Beginner) |
| 01:48:12.523 | Client disconnect |

The Router routed the Level 1 profile to Beginner 3.4 s after the join. The yard and the Keep match were the **Beginner** place, which runs its local Beginner match on the DEV GREYBOX YARD by design. Dev-scope record `player_1400765970`: Level 1, no match history, `Session = nil` (released). The published Router had no map and no `DevTestMap` (checked before any change), so the wrong build had **not** been published to the Router.

**Classification:** mostly a misidentification. Nothing showed which place the player was in, and the Router's empty world, where a character fell for about 3 s, looked like nothing happened. Reviewing the path turned up three latent defects, fixed although none caused this report:

| Defect | Fix |
|---|---|
| `GameplaySystem`/`MatchService` started a match on **any** place with a `workspace.Map`, whatever its role: a Router or Hub carrying map geometry would have run the pumpkin, the simulation and the match lifecycle | `fix: gate the match runtime by place role, never by the map` (`PlaceDirectory.runsMatchRuntime`: Beginner and Match yes, Router and Hub never, unconfigured places keep local matches) |
| The arrival loop gave up after 30 s of waiting for the profile and never retried a failed teleport: a slow hand-off or one failed `TeleportAsync` stranded the player on the Router | `fix: keep routing Router arrivals until the player leaves` (`PlatformRuntime.arrive`: waits while the player is here, never routes a placeholder, retries after 2/5/10/20/30 s; Beginner and Hub still decide once) |
| The Router spawned characters into its empty world | Same commit: `Players.CharacterAutoLoads = false` on Router servers |

Plus `feat: show a dev-only place-role label`: developers (Studio, private-dev) see "DEV · <role> place <id> · private-dev" at the bottom left.

**After the fixes (2026-10-14 ≈02:05–02:16 UTC):** all four places rebuilt with `build-dev-places.mjs` and republished. Each reopened cloud place was checked in Studio:

| Place | Cloud content | Studio Play (STUDIO VERIFIED) |
|---|---|---|
| Router | creator Group 446344096; no `DevTestMap`, no map (workspace = Terrain + Camera); gate and arrival loop present; `STUDIO_MODE = "memory"`; no persistence attribute | With a dummy `workspace.Map` injected for the test: `[Gameplay] Router place: no match runtime`, no pumpkin, no `MatchState`, no character, label "DEV · Router place 102083241386412 · private-dev"; the Level 1 profile routed `toBeginner` and retried with backoff (Studio cannot teleport). The dummy map was removed and the reopened cloud place confirmed clean |
| Hub | same checks | With a dummy map: `[Gameplay] Hub place: no match runtime`, no pumpkin, no `MatchState`; dummy removed, cloud place confirmed clean |
| Beginner | `DevTestMap` present, gates present | Local Keep match on `dev_greybox_yard`, player registered as Werewolf, `arrival … stay (notGraduated)` |
| Match | `DevTestMap` present, gates present | Role Match, gate passed (pumpkin spawned); no registered match in Studio, so no match ran, and the player was sent away (fails in Studio) |

Owner of all four places: Group RolaWorks (446344096) (`GetProductInfo`). Manage Audience still reads "Only available to you and your collaborators"; nothing was released.

**Live retest:** passed on 2026-10-14 (reported by the developer): Router → Beginner.

## Dev command: `/spk test-level5` (Level 5+ Router → Hub test)

The developer's dev profile is Level 1, so the Level 5+ route needs a prepared profile. `/spk test-level5` (`Profile/DevTestProfile`, dispatched by `Systems/DevInspectorSystem`) raises **the speaker's own** profile to Level 5. It runs only when **all** of these hold, checked on the server:

- a live server, not Studio;
- universe 10770745836;
- the profile store is exactly `datastore:SpooksideProfiles/dev`;
- the speaker's UserId is on the module's allow-list (1400765970 only);
- this server owns the profile's session.

It uses the normal path: `ProfileService.port().update` on the owned session, then `port().commit`, and reports success only after the commit returns true (see the TextChatService migration below for how the command arrives and answers). It changes Progression only: the missing XP is added the way earned XP is, and `Progression.applyLevels` levels it, giving Level 5, XP 0 and LifetimeXP 1650 from a fresh profile. Coins, Ranked, inventory, purchases, Mastery, Battle Pass, stats, history and `Beginner.Graduated` are untouched, so graduation stays pending exactly as if Level 5 had been earned. The Router then sends the profile to the Hub with the graduation sequence. Running it again changes nothing and commits again. Each run writes one `[DevTest] …` line to the server log, with exact before/after values, and shows a short result above the DEV place label.

**First live attempt (2026-10-14): no answer at all.** Two causes:

1. **Group rank.** The inspector answered only "developers": Studio, or rank 254+ in the creator group. Roblox's public groups API shows UserId 1400765970 as rank 1 ("Member") in RolaWorks (446344096). Live servers therefore ignored every `/spk` silently and never showed the DEV label; Studio skips the check, so every Studio test passed.
2. **Legacy chat.** `TextChatService.ChatVersion` was `LegacyChatService` in every published place, because the projects didn't set it and Rojo builds get the engine default. TextChatService commands never fire under legacy chat.

### TextChatService migration (2026-10-14)

- **Chat system.** `default.project.json`, `production-test.project.json` and `crooked-suburb.project.json` set `TextChatService.ChatVersion = TextChatService`. Default channels and commands stay on, so normal chat and the standard chat UI are unchanged. `build-dev-places.mjs` refuses a dev build without it. The harness projects (greybox, character spike) keep Studio's default; they don't use chat.
- **One command path.** `/spk` arrives only through the server-side `TextChatCommand` "SpooksideDevCommand" (alias `/spk`). The message is never broadcast, and the speaker is the server's `TextSource`. The legacy `Player.Chatted` hook and its de-duplication were **retired**; nothing listens to legacy chat any more.
- **Policy (`Dev/DevCommands`, headless-tested).**
  - Answers go to anyone in Studio. On live servers they go only to allow-listed UserIds (1400765970) in universe 10770745836; everyone else is ignored silently. This replaces the group-rank check, and the DEV label follows the same rule.
  - A command is `/spk` plus exactly one word and **no arguments**, so chat text can never name a user, a level, an amount or a field. Malformed or unknown commands get help.
  - Rate limit: one command per 1.5 s per user.
- **Answers.** Each answer goes to the speaker only: as a chat system message (`Controllers/DevChatController`, through the `SpooksideDevReply` RemoteEvent, which exists only where the inspector runs), and on the yellow line above the DEV label. Each one is also logged as `[DevInspector] reply to …`.
- **`/spk status`.** Shows `SPK STATUS: <role> place <id> | scope <dev/studio/memory/production> | profile <ready/loading/read-only/…> | <owned / not owned> by this server | Level N | graduated true/false`. No keys, leases or other players' data. The full JSON snapshot still goes to the server log only.
- **`/spk test-level5`.** Same guards and logic as above, now with separate refusals: profile still loading, read-only here, or not owned by this server. A profile already at Level 5+ is never updated; the command only confirms it is saved. Replies:
  - `LEVEL 5 SAVED — LEAVE AND REJOIN (was Level N)`;
  - `ALREADY LEVEL N, NOTHING CHANGED — LEAVE AND REJOIN`;
  - `LEVEL 5 NOT SAVED YET. Run /spk test-level5 again.` (never a success);
  - `LEVEL 5 REFUSED: <safe reason>. Nothing changed.`

| Level | Evidence |
|---|---|
| HEADLESS VERIFIED | `DevCommands.spec` (5) and `DevTestProfile.spec` (9). The ProfileService specs use the real ProfileService on a fake store. Covered: <ul><li>parsing, including arguments refused (`/spk test-level5 1400765970`), malformed and unknown commands;</li><li>access: Studio, the allow-listed developer, another user, another universe, production;</li><li>the rate limit and the status text;</li><li>every test-level5 guard refusing without reading or writing the profile, including read-only (newer schema) and not-owned;</li><li>only Progression changing (Coins, RP, inventory, Mastery, Battle Pass, stats, history, ledger unchanged), a valid record shape and durable before success;</li><li>idempotence (no second XP grant; already Level 5+ is never updated);</li><li>an unconfirmed write never reported as saved;</li><li>the Router decision (`Hub`, `graduationPending`).</li></ul> |
| STUDIO VERIFIED (local build) | Beginner build with `ChatVersion = TextChatService` (enum value 1), Play: <ul><li>"hello spookside chat test" appeared as a normal chat message with a bubble;</li><li>`/spk status` was not broadcast, and its status line came back as a chat system message and on the DEV line;</li><li>`/spk test-level5`: "LEVEL 5 REFUSED: not available in Studio. Nothing changed.";</li><li>`/spk test-level5 1400765970` was answered as malformed;</li><li>a second command within 1.5 s got "too fast";</li><li>`/spk foo` got help;</li><li>status afterwards showed Level 1, LifetimeXP 0, Coins 0 (unchanged).</li></ul> Each command reached the server exactly once. |
| STUDIO VERIFIED (published Router) | <ul><li>`/spk status` answered "Router place 102083241386412 … Level 1 \| graduated false" in chat and on the label;</li><li>no character, no map, no pumpkin, no match state;</li><li>`DefaultChatSystemChatEvents` absent (legacy chat not running);</li><li>routing to Beginner kept retrying (Studio cannot teleport).</li></ul> |
| LIVE | Not run by Claude; the developer runs it (next exact task in [[SESSION_JOURNAL]]) |

**Published place check (2026-10-14).** All four dev places were republished from `24eaa12` and reopened from Roblox. Each reads `ChatVersion = TextChatService` and contains `Dev/DevCommands` and `DevChatController`. Router and Hub have no map and no `DevTestMap`; Beginner and Match have `DevTestMap`. `STUDIO_MODE = "memory"` and no persistence attribute in all four. Every place's creator is Group RolaWorks (446344096). Manage Audience still reads "Only available to you and your collaborators". Nothing was released, no products or monetization were added, no assets were uploaded and no Robux were spent.

## Dev command: `/spk test-fresh` (replay the brand-new-player path)

The developer's dev profile is already Level 5+, graduated and owns all four launch monsters (legacy grant), so the new-player path can't be replayed with it. `/spk test-fresh` (`Profile/DevFreshProfile`, dispatched by `Systems/DevInspectorSystem`) makes **the speaker's own** profile look like a player who has never played, for the parts that routing, The First Knock, the roster and graduation read. It takes no argument and has the same guards as `/spk tutorial-reset` (`DevTutorialProfile.refusal`): Studio only with session-memory profiles, or a live server of universe 10770745836 on the `dev` scope for an allow-listed developer. It then needs a ready, writable profile owned by this server. The change goes through `port().update` on the owned session and `port().commit`, and is reported as saved only after the commit returns true. The server log line is `[DevTest] test-fresh for <id>: <every changed field>; ... saved (durable)`.

| Changes | Kept |
|---|---|
| `Progression` → Level 1, XP 0, LifetimeXP 0. LifetimeXP is reset too, so it stays consistent with the level (any XP earned later adds up the normal way). | Coins and currencies, every ledger key except `tutorial:v1` (purchases, match settlements), Robux-related data |
| `Beginner.Graduated` → false, `GraduatedAt` → 0 (the only graduation record: "pending" is derived from the level, so reaching Level 5 again graduates again) | `Beginner.MatchesPlayed`, stats, match history |
| Every launch monster removed from `Inventory.Monsters` and `Roster.Unlocked` (starter, level choices, legacy); `Roster.Grandfathered` → false. The profile stays at the current schema version, so migration 3 (the legacy grant of all four) never runs on it again | Non-launch monsters, attacks, skins, cosmetics |
| `Loadout.Monster/Attack/Skin` → default (none) | `Loadout.PerMonster`, equipped cosmetics |
| `Onboarding.devReset`, exactly as `/spk tutorial-reset`: tutorial versions 0, first monster cleared, not grandfathered, the `tutorial:v1` ledger key removed (the welcome reward can be paid again) | Ranked, Battle Pass, daily/playtime rewards, challenges, `Tutorial` (TutorialFlow), Settings, **Monster Mastery** |

After leaving and rejoining, the Router sends the profile to The First Knock; the Monster Hall pick is the starter-only grant; the welcome reward pays again; Level 2/3 choices and the Level 4 unlock follow; and reaching Level 5 is "graduation pending" again. Replies: `FRESH PROFILE SAVED (coins/Mastery kept) — LEAVE AND REJOIN`, `ALREADY FRESH, NOTHING CHANGED — LEAVE AND REJOIN`, `FRESH PROFILE NOT SAVED YET. Run /spk test-fresh again.` and `FRESH PROFILE REFUSED: <safe reason>. Nothing changed.`

| Level | Evidence |
|---|---|
| HEADLESS VERIFIED | `tests/DevFresh.spec.luau`: on a veteran profile (pre-roster save loaded through the migrations, Level 7, graduated, all four legacy) the profile becomes Level 1 with no launch monster, needs the tutorial, routes to the Tutorial; the tutorial pick then grants only the starter and pays the welcome reward again; Level 5 later is graduation pending and completes; coins, purchases, Ranked, Battle Pass, stats and Mastery unchanged; a `ProfileMigrations.load` round trip does not re-grant the four; every guard refuses without changing anything; an unconfirmed commit is never reported as saved |
| STUDIO / LIVE | Not run yet |

## Not performed (and why)

- **Most of the live game server checks**: Router → Hub, Hub → Match, Match → Hub teleports, party/reconnect context, TeleportData validation in flight, live Beginner/Hub arrival. TeleportService does not run in Studio and live servers start only for a connected Roblox client; control of the Roblox Player was not granted in this session. The only live game server evidence is the developer's own session above (Router → Beginner, pre-fix build). Routing decisions were observed in Studio (a Level-1 profile on the Hub was routed to Beginner; the teleport fails in Studio as expected); destination allow-listing and forged destinations are HEADLESS VERIFIED (`PlaceDirectory.spec`, `PlatformSecurity.spec`).
- **Router → Hub / graduation live**: needs a Level 5+ profile in the `dev` scope; not created.
- **Hub → Match with a real match**: no map is `live` (Crooked Suburb is `planned`), so Current Game answers `noPlayableMap`; Ranked needs `lobbyMin` (8) accounts.
- **Check 6** (process kill), **9** (no products), **13** (outage at match end on real services).
- **Read-only profile in a live session**, Custom/aborted relays on real services: HEADLESS VERIFIED only.

## Residual risks

- A relay is durable only once delivered: if the store is down for the whole 15-minute retry window, or the Match server dies between Ending and delivery, that settlement is lost (logged `failed`); never doubled ([[PERSISTENCE]] §6).
- A match whose server shuts down before Ending (everyone left, crash) settles nothing, so leavers of such a match are not charged.
- Real multi-server timing on live servers (teleport hand-offs, `RELEASE_GRACE` after a crash) is unproven until a live session runs.

**2026-10-13 earlier run (local unpublished `production-test`, memory backend, STUDIO VERIFIED):** idle and engaged official Casual matches through the real `MatchService` (132 XP, 47 Coins, 40 s playtime, 132 Mastery XP, one settlement each, no leaderboard writes on a test place) and relay consumption through `ProfileSystem`'s handler (queued → duplicate → applied once → re-delivery no-op). That run found the Career/Casual stats bug fixed in `fix: record stats only where eligibility grants them`.
