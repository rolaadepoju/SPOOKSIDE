# Platform write budget

Every DataStore and MemoryStore call path in the production code, how often it runs, and what was changed to avoid write amplification. Back to [[00_HOME]]. Persistence: [[PERSISTENCE]]. Platform: [[PLATFORM_AND_META_SERVICES]].

**Limits used below** are Roblox's documented request budgets as remembered at the time of writing; **check them against the current Roblox documentation before launch** (Roblox has revised DataStore limits before). Per server per minute: DataStore get and set/update budgets of `60 + 10 × players`, ordered-store writes `30 + 5 × players`. MemoryStore: `1000 + 100 × concurrent users` requests per minute for the whole experience. A full 16-player server therefore has about 220 DataStore writes and 110 ordered writes per minute.

## 1. DataStore

| Path | Call | When | Per 16-player server |
|---|---|---|---|
| Profile load | `UpdateAsync` | join | 1 per join; +1 per 4 s only while waiting on another server (teleport race, duplicate session) |
| Profile autosave (lease refresh) | `UpdateAsync` | every 60 s per profile (`AUTOSAVE_SECONDS`) | ~16/min |
| Settlement save | `UpdateAsync` | MatchService after settling each player | 16 per match |
| Commit | `UpdateAsync` (≤3 tries) | purchases, an inbox message applied locally | rare |
| Release | `UpdateAsync` | leave, shutdown | 1 per player |
| Inbox delivery | `UpdateAsync` | a match result for a player owned elsewhere | per such leaver |
| Live config | `GetAsync` | every 60 s | 1/min |
| Reports | `SetAsync` (one key per report) | `report.submit` (2 burst, 4/min per player) | rare |
| All-time leaderboards | `OrderedDataStore` `SetAsync`/`IncrementAsync` | per settled player | Casual ≤ 8 (typically 4), Ranked ≤ 6 |

Profiles use only `UpdateAsync` (atomic session checks), never `SetAsync`/`GetAsync`. Profile traffic is ~16–20 writes a minute on a full server: under 10% of the budget.

**Match end** is the burst: 16 settlement saves plus up to ~70 ordered leaderboard writes for a full Casual match. The match service settles players one after another, so the calls are serialized rather than fired at once, and the total stays inside one minute's budget (~64% of the ordered-write budget at worst).

## 2. MemoryStore

| Path | Call | Cadence | Notes |
|---|---|---|---|
| Casual listing heartbeat | `UpdateAsync` | ≤ 12/min per Match server | only when phase/players/policy changed or every 5 s (TTL 30 s); dedicated Casual sessions only since 2026-10-14 (public Casual runs in the Hub, [[HUB_HOSTED_CASUAL]]) |
| Match directory | `SetAsync` | ≤ 1/min per Match server | plus on every visible change |
| Current Game portal | sorted map `GetRangeAsync` (items returned, 1 unit when empty) | **0 on a Hub since 2026-10-14**: the `HubPortal` refresh on the Hub tick was removed (the Hub hosts its own round, [[HUB_HOSTED_CASUAL]]) | was 6/min per Hub (`HubPortal.REFRESH_SECONDS = 10`); was hash-map `ListItemsAsync` until 2026-10-13 (below) |
| Ranked lease | `UpdateAsync` | 30/min, **only on servers holding a queued ticket** | changed 2026-10-13 (below) |
| Ranked queue list | sorted map `GetRangeAsync` | 30/min on the lease holder only | sorted map since 2026-10-13 |
| Ranked assignment poll | `GetAsync` | 30/min per queued party leader | ticket + dedupe-key refresh 6/min (stale after 35 s) |
| Windowed leaderboards | sorted map `UpdateAsync` | per settled player | Casual ≤ 7 |
| Customs, reconnect, parties | event-driven | on create/join/leave/travel | TTL'd |

No profile data is stored in MemoryStore.

## 3. Changes made in this review

- **Ranked lease contention (fixed).** Every Hub called `UpdateAsync` on the single lease key every 2 s per Ranked mode even with nobody queued anywhere, so lease traffic grew with the number of Hubs, not players. Now only servers holding a locally queued ticket (Hubs, and Match servers after Play Again) compete. Liveness holds because every live ticket's home server refreshes it and is therefore one of the competitors; a ticket whose home dies expires. Worst-case extra latency is one lease lifetime (15 s) when the previous holder's own queue empties. Spec: `tests/PlatformRanked.spec.luau` ("idle Hubs make no lease requests…").
- **Current Game portal** reads one shared snapshot per Hub instead of a read per player. (Since 2026-10-14 the Hub no longer refreshes the portal at all.)
- **Staging pushes** are deduplicated per player (no store traffic at all).
- **Profile size** is bounded by ledger compaction ([[PERSISTENCE]] §8), so autosave payloads do not grow with matches played.
- **`account_level` board (fixed 2026-10-13).** It was a `set` write on every settled match (~16 of the ~70 ordered writes per Casual match) even when the level had not moved. `PostMatch` now passes whether the settlement moved the level and `LeaderboardPolicy` skips the write when it provably did not (an unknown change, e.g. a replayed settlement, still writes). Claims that level the account write the board themselves (`LeaderboardWriter.submitLevel`), so the board still follows every level change. Spec: `tests/LevelIntegration.spec.luau`. Caveat: a level write that fails is only repaired by the next level change.
- **Settlement relay.** One inbox `UpdateAsync` per absent player owned by another server instead of a refused save; retries only while the store refuses ([[PERSISTENCE]] §9). An absent player settled on the match server costs one releasing write instead of a commit plus a release (2026-10-13).
- **MemoryStore listing (fixed 2026-10-13, found with real services in the private dev universe).** Hash-map `ListItemsAsync` costs partitions scanned + items returned, so an idle Hub listing the Casual map every 10 s exhausted the universe quota (1000 + 120 × concurrent users per minute, the same in Studio) and would have failed every other platform MemoryStore request. The two listed maps (`spk.v1.casual`, `spk.v1.rankedQueue`) are now sorted maps: `GetRangeAsync` costs the items returned (1 when empty) and sorted-map `UpdateAsync` costs 1 unit instead of 2+. Verified: 90 s idle Hub with no quota errors.

## 4. Recommendations (not changed)

| Item | Why | Suggested change |
|---|---|---|
| Autosave writes even when not dirty | Needed: the write refreshes the session lease | Keep. If budgets tighten, raise `AUTOSAVE_SECONDS` together with `STALE_AFTER_SECONDS`/`RELEASE_GRACE_SECONDS` (their ratios are checked by `ProfileStoreConfig.problems`) |
| Lease release on an empty queue | A holder whose own queue empties keeps the lease up to 15 s | Remove the lease key when the holder has nothing queued (one call) if Ranked hand-over latency matters in practice |
| Verify limits | Numbers above are from memory | Read `GetRequestBudgetForRequestType` during the Studio checks ([[PERSISTENCE_STUDIO_VERIFICATION]] #10) |
