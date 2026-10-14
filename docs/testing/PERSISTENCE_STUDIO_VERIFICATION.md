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
| Router (start place) | 102083241386412 | `default.project.json` | |
| Beginner | 117252960645693 | `production-test.project.json` | Production code + the DEV test map (solo-capable 40 s matches) |
| Hub | 79897567833540 | `default.project.json` | |
| Match | 131727241603398 | `production-test.project.json` | Production code + the DEV test map; Casual/Ranked stay refused there until a map is `live` |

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

## Not performed (and why)

- **Anything on a live game server**: Router → Beginner/Hub, Hub → Match, Match → Hub teleports, party/reconnect context, TeleportData validation in flight, live Beginner/Hub arrival. TeleportService does not run in Studio and live servers start only for a connected Roblox client; control of the Roblox Player was not granted in this session. Routing decisions were observed in Studio (a Level-1 profile on the Hub was routed to Beginner; the teleport fails in Studio as expected); destination allow-listing and forged destinations are HEADLESS VERIFIED (`PlaceDirectory.spec`, `PlatformSecurity.spec`).
- **Router → Hub / graduation live**: needs a Level 5+ profile in the `dev` scope; not created.
- **Hub → Match with a real match**: no map is `live` (Crooked Suburb is `planned`), so Current Game answers `noPlayableMap`; Ranked needs `lobbyMin` (8) accounts.
- **Check 6** (process kill), **9** (no products), **13** (outage at match end on real services).
- **Read-only profile in a live session**, Custom/aborted relays on real services: HEADLESS VERIFIED only.

## Residual risks

- A relay is durable only once delivered: if the store is down for the whole 15-minute retry window, or the Match server dies between Ending and delivery, that settlement is lost (logged `failed`); never doubled ([[PERSISTENCE]] §6).
- A match whose server shuts down before Ending (everyone left, crash) settles nothing, so leavers of such a match are not charged.
- Real multi-server timing on live servers (teleport hand-offs, `RELEASE_GRACE` after a crash) is unproven until a live session runs.

**2026-10-13 earlier run (local unpublished `production-test`, memory backend, STUDIO VERIFIED):** idle and engaged official Casual matches through the real `MatchService` (132 XP, 47 Coins, 40 s playtime, 132 Mastery XP, one settlement each, no leaderboard writes on a test place) and relay consumption through `ProfileSystem`'s handler (queued → duplicate → applied once → re-delivery no-op). That run found the Career/Casual stats bug fixed in `fix: record stats only where eligibility grants them`.
