# Persistence

How player profiles are stored, locked, saved and recovered. Back to [[00_HOME]]. Schema, migrations and rewards: [[PLAYER_DATA_AND_PROGRESSION]]. Platform seams: [[PLATFORM_AND_META_SERVICES]] §16.

Tags: **LOCKED** / **TUNABLE** / **FUTURE** / **UNRESOLVED**.

## 1. Decision (LOCKED 2026-10-13): in-house session lock, ProfileStore semantics

The open question was ProfileStore (loleris, via Wally) or an in-house session lock. We built the in-house one, modelled on ProfileStore's proven semantics.

| Requirement | ProfileStore | In-house (chosen) |
|---|---|---|
| Session lock, stale-lease takeover | Yes | Yes (`ProfileSession.acquire`) |
| Duplicate-server safety | Newest session wins; old server is told the session ended | Same: release request, hand-over, lost-session detection on every write |
| Offline/cross-server updates | `MessageAsync` | Same model: per-profile inbox (`sendMessage`) |
| Autosave, shutdown release | Yes | Yes |
| Our migrations, read-only newer schema, reconcile | Must be layered on top (it has its own `Reconcile`) | Native: `ProfileMigrations` runs inside the load path |
| Headless tests with fault injection | Not possible: it calls engine services directly | 28 specs (`tests/Persistence.spec.luau`) over a fake store |
| Strict Luau, repo conventions | Third-party style, its own Signal types | Native |
| Dependency cost | New external dependency: Wally install, `ServerPackages` mapping in four project files, CI change, network fetch | None |

Deciding factors, in order:

1. **No unapproved external dependency.** Adopting ProfileStore means the first Wally package, a network install, new project mappings and a CI step. That needs the developer's explicit approval; it was not given.
2. **Testability.** Every failure mode below is a headless spec. With ProfileStore the lock logic would only be testable in Studio.
3. **Fit.** Settlement needs a cross-server inbox and a "settle a player who already left" path; migrations and the read-only rule already exist. The protocol module is ~270 lines of pure transforms.

What we give up: ProfileStore's years of production exposure. Mitigation: the protocol is small, pure and fully specified (§3), every transform is tested, and the Studio checklist ([[PERSISTENCE_STUDIO_VERIFICATION]]) exercises it against real DataStores before launch. **Revisit** if the Studio checks or the first live weeks show lock or budget problems: ProfileStore can replace `ProfileService`'s internals without touching consumers, because consumers only see `load/get/save/commit/release/port`.

## 2. Code map

| Module | Role |
|---|---|
| `src/server/Profile/ProfileSession.luau` | Pure protocol: record shape and the `acquire` / `write` / `deliver` transforms |
| `src/server/Profile/ProfileService.luau` | The owner: load (wait/request/steal), save, commit (retries), release, autosave, shutdown, inbox, `port()` |
| `src/server/Profile/ProfileStoreConfig.luau` | TUNABLE timings, size and ledger caps, backend selection |
| `src/server/Profile/Roblox/DataStoreRecordStore.luau` | `UpdateAsync` adapter (engine, Studio-verified only) |
| `src/server/Profile/SettlementRelay.luau` | Match results for players owned by another server, via the inbox (encode/decode, owner-side handler) |
| `src/server/Match/PlayerSettlement.luau` | Settles one result entry wherever the profile lives: local commit or relay, retry queue (§6) |
| `src/server/Systems/ProfileSystem.luau` | Engine wiring: backend choice, join/leave, autosave loop, `BindToClose`, kicks, the relay handler |
| `src/shared/Profile/RewardLedger.compactMatchKeys` | Keeps profile size bounded |
| `src/shared/Profile/ProfileMigrations.shapeProblems` | Refuses damaged profiles instead of overwriting them |
| `tests/Persistence.spec.luau`, `tests/PersistenceModel.spec.luau`, `tests/Fakes/RecordStore.luau` | Failure specs, the randomized model check and the fake store |
| `tests/SettlementRelay.spec.luau` | Cross-server settlement end to end: several servers on one fake store (§6) |

`ProfileBridge`, `PurchaseEntitlements`, `PostMatch` and every handler use the same `ProfileService` / `ProfilePort` calls as before. `MatchService` settles through `Match/PlayerSettlement` (2026-10-13).

## 3. Protocol (LOCKED)

One DataStore (`SpooksideProfiles`), one key per player (`player_<userId>`), **only `UpdateAsync`** (atomic per key). The player's UserId is attached to the key for erasure requests.

```
Record = {
  Data    = <profile> | nil          -- nil until first saved; any other non-table = corrupt
  Session = { Id, JobId, PlaceId, At, Started } | nil   -- Id is a GUID per acquisition
  Release = { By, At } | nil         -- a loader asked the owner to hand over
  Inbox   = { [messageId] = { Kind, At, Body } }
  Meta    = { Protocol, Created, Saved, Writes, Loads }
}
```

**Acquire** (load):
- free, ours, or the lease is stale (`now − Session.At ≥ STALE_AFTER`) → take it;
- a live foreign lease → **busy**. The loader retries every `LOAD_RETRY` seconds. From the 2nd attempt it writes a `Release` request (once). The live owner answers on its next autosave by writing and releasing (**hand-over**). If nobody answers within `RELEASE_GRACE` (> one autosave), the owner is dead and the loader takes the session. The first quiet retry exists because teleports usually release within a second or two, and writing a request immediately would collide with the old server's release under the per-key write limit;
- newer schema (`Data.Version > ProfileSchema.VERSION`) → **read-only view**: no lease, no write, ever;
- corrupt record → **unavailable**, never written.

**Write** (autosave / save / commit / release): the transform checks `Session.Id == mine`. If not, it cancels and the server marks the profile **lost** (stops writing, kicks the player). Otherwise it writes `Data`, refreshes `Session.At`, removes inbox messages already applied, and honours a pending `Release` request by freeing the session (hand-over).

**Deliver** (inbox): adds a message by id whoever owns the session. Duplicate ids are no-ops; the inbox is capped.

**Inbox application**: the owner applies messages after a load or a write (never inside a transform, so handlers may yield), marks them consumed, and the next write removes them in the same atomic write that stores their effects. A crash in between replays them; handlers must be idempotent (settlement is, by ledger keys). Handlers receive the message id. A handler that raises leaves the message in storage; it is retried on a later write at most every `MESSAGE_RETRY_SECONDS` (30 s), `MESSAGE_ATTEMPTS` (3) times per session, and again in the next session.

## 4. Lifecycle (ProfileService)

| Event | Behaviour |
|---|---|
| Player joins (`ProfileSystem`) | `load` acquires; concurrent loads for the same user share one acquisition. Final failure → kick with a reason code. |
| Engine code calls `load` | Same profile table while owned. While unavailable: a **detached default** that is never saved (engine code that indexes it keeps working; `port().get` answers nil → `PROFILE_NOT_READY`). |
| Autosave (`AUTOSAVE_SECONDS`, checked every 5 s) | Lease refresh + data write for each due profile; notices release requests and new inbox messages; drops settlement-only profiles 30 s after use. |
| `commit` (purchases, high-value grants) | Up to `COMMIT_ATTEMPTS` with backoff; **true only after a durable write**. |
| Player leaves | `release`: write + free. If still loading, it releases the moment the load lands. |
| Shutdown (`BindToClose`) | No new loads; every profile released in parallel within `SHUTDOWN_BUDGET` (25 s of the 30 s). |
| Session lost / handed over | State `lost`: never written again, not served, player kicked. |

## 5. Failure matrix

| Failure | Behaviour | Spec |
|---|---|---|
| Store error on save | Kept dirty, next autosave retries; `save` returns false | save failure |
| Store error on commit | Retries with backoff; false after the last → purchase **not** acknowledged | save failure; purchases |
| Store down at load | Unavailable; never a saveable default; retried after `UNAVAILABLE_RETRY` | outage during load |
| Duplicate server (live) | Release request → hand-over on its autosave → we load its last save; it can never write again | duplicate server |
| Crashed owner | Taken after `RELEASE_GRACE`; a late zombie write is refused | crashed owner |
| Stale lease | Taken on the first attempt | stale lease |
| Teleport race | Quiet retry, no request needed | teleport hand-off |
| We stalled and were replaced | Next write refuses, `onSessionLost`, kick | lost session |
| Newer schema | Read-only, no lease, no writes | read-only |
| Damaged fields / failed migration | Unavailable, session freed, data untouched | damaged profile |
| Corrupt record | Unavailable, never overwritten | corrupt record |
| Leave during load | Released as soon as it lands; rejoin loads cleanly | reconnect during load |
| Routing while unavailable | `ArrivalRouter` answers `wait` | routing while unavailable |
| Duplicate settlement / PostMatch | Ledger keys survive save/reload; no double pay | duplicate PostMatch |
| Settling a player another server owns | Relayed to their inbox; the owner applies it once | SettlementRelay 2, 2b, 9 |
| Relay cannot be delivered (store down, inbox full) | Retry queue with backoff for 15 min, one last try at shutdown; a corrupt record is reported, never written | SettlementRelay 4, 4b |
| Ownership changes before the relay is consumed (once or twice) | Message stays in storage until an owner applies it | SettlementRelay 5, 6 |
| Stale owner applied a relay in memory, then lost the session | Its write is refused; the new owner applies the message | SettlementRelay 7 |
| Match server's local commit refused after a takeover | Falls back to the relay; applied once | SettlementRelay 7b |
| Malformed, mismatched-id or wrong-user relay body | Consumed without effect (logged); a newer body version is kept for a newer server | SettlementRelay 8, newer body |
| Owner's post-match step not running yet (fresh server) | Message kept and retried; never half-applied | SettlementRelay fresh server |
| Relayed Ranked result for a season the profile already closed | No RP/MMR change; the new season is untouched | SettlementRelay closed season |
| Profile not usable (loading, unavailable, read-only) | No claim, spend, queue, graduation or save | SettlementRelay placeholders |
| Duplicate receipt | One `purchase:<id>` grant across failed and successful attempts | purchases |
| Receipt while unavailable / owned elsewhere | `NotProcessedYet`; Roblox retries | purchases wait |
| Inbox full / unknown kind | `full` reported; unknown kinds kept for a newer server | inbox |
| Any interleaving of the above | Randomized model check: two servers, clock jumps past leases, crashes, steals, hand-overs and injected store failures over 40 seeds × 250 steps; stored data never moves backwards (a stale write never lands). Mutating the session check makes it fail. | `tests/PersistenceModel.spec.luau` |

## 6. Settlement wherever the profile lives (LOCKED 2026-10-13)

A match settles every entry of its frozen result, including players who already left. `Match/PlayerSettlement` decides per player, from `ProfileService.load` + `status`:

| Profile state on the Match server | Route |
|---|---|
| `active` (owned here; for an absent player whose lock was free, a settlement-only session) | `MatchSettlement.settle` → post-match step (`PostMatch.run`) → player still here: `ProfileService.commit` (durable, with retries); player gone: one releasing write (`ProfileService.release` is itself durable and frees the session) |
| `detached` (another server owns it: the Ranked abandoner already in a Hub), `readOnly` (newer schema), `unavailable`, `lost`, released mid-load | `SettlementRelay.relay` → `ProfileService.sendMessage` → the player's inbox, message id `settle:<MatchId>` |
| `active` but the commit was **not** confirmed (store errors, session taken over mid-settlement) | The relay as well: idempotent, it lands the effects for whoever owns the profile next, or is a no-op where they already landed |
| Custom or aborted match | Skipped: no load, no relay, no write (nothing official to settle) |

The owning server (`ProfileSystem` registers `SettlementRelay.handler`) applies the message on its next autosave or on load, then runs its own post-match step and Ranked analytics. Exactly once across every path:

- one message id per match and player; a duplicate delivery answers `duplicate`;
- the owner removes the message in the same atomic write that stores its effects; a crash in between replays it;
- settlement and PostMatch are idempotent by ledger keys (`match:<id>:base`, `:progress`, `ranked:<id>:rp`, `match:<id>:challenges`, `:playtime`, `:boards`), so a local settle plus a relay, a retry, or a re-delivery after consumption never pays, charges or counts twice;
- a server that lost the session can never land what it applied in memory (§3).

The owner re-validates before applying: the body version (a newer one is left for a newer server), `MatchResult.freeze`, the message id against the MatchId, and the player against the entries (mismatches are consumed without effect and logged). The match server's reward modifiers travel with the result, clamped to `RewardModifiers` bounds, so the owner pays what the match server would have. It settles with the most advanced level and graduation of the snapshot and its own profile, so a stale or placeholder snapshot never opens Beginner rewards. It applies a relay only once its post-match step can run (`PlatformSystem.postMatchDeps`); a fresh server whose platform is still starting leaves the message for a later write. A Ranked result for a season the profile has already rolled past moves no RP (`MatchSettlement.seasonClosed`): applying it would write the old season id back and trigger a second rollover.

Undeliverable relays (store errors, a full inbox) wait in the settler's retry queue: backoff 5/15/30/60 s, given up after `RELAY_RETRY_WINDOW_SECONDS` (900 s, logged and reported as route `failed`), one last attempt in `BindToClose`. Every route is reported with the `match_settlement_routed` analytics event (route, detail).

Match-server timing: the result is frozen at Ending without yielding (`Match/ResultRoster`: excused players and pre-lock leavers are not in it; no-shows and leavers are). Settlement runs on its own thread, with profiles loaded in parallel, while the results presentation plays; the Rewards phase holds at most 30 s past its deadline until settlement finished, so the post-match choice window opens on saved results ([[MATCH_STAGING]] §4). A player whose profile failed to load is never rostered, so a storage outage cannot be scored as a Ranked abandon.

**Residual risk (UNRESOLVED):** a relay is durable only once delivered. If the DataStore stays unavailable for the whole 15-minute window, or the Match server dies before delivery, that settlement is lost (logged as `failed`): the abandon penalty is missed, never doubled. A durable outbox would need a second store; not built.

Evaluated 2026-10-13 (after the real-service runs): the window is the time between Ending and a delivered `UpdateAsync` (a second or two when the store is healthy), so the retry-only design is sufficient for private testing. The two ways to close it are both larger than a fix: (1) writing a provisional abandon to the leaver's inbox when they leave is unsafe, because a Ranked leaver may reconnect and finish inside the window, and a consumed provisional penalty cannot be taken back; (2) a durable outbox (a `SettlementOutbox/<MatchId>` record written at Ending, plus a sweeper on other servers that finishes outboxes of dead Match servers) is a new subsystem with its own budget. Neither was built. Related: a match whose server shuts down before Ending (everyone left, crash) settles nothing, by design (an emptied match aborts).

## 7. Studio and dev safety

- Studio uses **session memory** by default. To test real persistence, set the ServerStorage attribute `SpooksidePersistence = "isolated"` in the Studio session of a published dev place (read only in Studio; "isolated" or "memory", never "live"): the real DataStore under scope `studio`, never touching live-server data. Never publish a place with the attribute set. (`ProfileStoreConfig.STUDIO_MODE` remains the committed default, `"memory"`; editing it is no longer needed.)
- `Platform/Roblox/PlaceConfig` is keyed by universe (GameId). A place outside a configured universe, or an unconfigured place in one, uses memory, so harness and test places can never write profiles. The private dev universe (10770745836, [[PERSISTENCE_STUDIO_VERIFICATION]]) keeps live-server profiles under the scope `dev`; the future public universe gets its own entry with the default scope.
- Studio's empty `JobId` is harmless: session ids are per-acquisition GUIDs.

## 8. Size budget

- DataStore values cap at 4,194,304 characters; the adapter warns at 500,000.
- Match-scoped ledger keys (~5 per match) are compacted to the newest 500 on every write. Without this, a heavy player passes the cap after roughly 9,000 matches.
- Other ledger families grow slowly and are kept as permanent provenance: `daily:` (≤1/day), `playtime:` and `challenge:` (a few per day), roughly 40–100 KB per year of daily play. **TUNABLE:** age-based compaction of those families is a FUTURE option once their claim rules are confirmed not to read old keys.
- `MatchHistory` is capped at 20.

## 9. Write budget

See [[PLATFORM_WRITE_BUDGET]] for every DataStore and MemoryStore write path. Profile traffic per player: one `UpdateAsync` to load (more only while waiting on another server), one per `AUTOSAVE_SECONDS` (60 s), one per `commit`, one to release. A full 16-player server makes about 16–20 profile `UpdateAsync` calls a minute against a budget of `60 + 10 × players` (220) per minute.

Match end (2026-10-13): per present player one `commit` (no change from the old `save`); per absent player whose lock is free one acquire + one releasing write (was acquire + commit + release, which queued on the per-key write limit; found on the real DataStore 2026-10-13); per absent player owned elsewhere **one** inbox delivery instead of a refused save (plus one acquire attempt that writes nothing), and retries only while the store refuses. The owner applies a relay in its regular autosave write. A worst-case 16-player Ranked match where everyone left costs at most ~48 `UpdateAsync` calls spread over the settlement, inside one minute's budget.
