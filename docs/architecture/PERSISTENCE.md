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
| `src/server/Profile/SettlementRelay.luau` | Match results for players owned by another server, via the inbox |
| `src/server/Systems/ProfileSystem.luau` | Engine wiring: backend choice, join/leave, autosave loop, `BindToClose`, kicks |
| `src/shared/Profile/RewardLedger.compactMatchKeys` | Keeps profile size bounded |
| `src/shared/Profile/ProfileMigrations.shapeProblems` | Refuses damaged profiles instead of overwriting them |
| `tests/Persistence.spec.luau`, `tests/Fakes/RecordStore.luau` | Failure specs and the fake store |

Consumers did not change: `MatchService`, `ProfileBridge`, `PurchaseEntitlements`, `PostMatch` and every handler use the same `ProfileService` / `ProfilePort` calls as before.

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

**Inbox application**: the owner applies messages after a load or a write (never inside a transform, so handlers may yield), marks them consumed, and the next write removes them in the same atomic write that stores their effects. A crash in between replays them; handlers must be idempotent (settlement is, by ledger keys).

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
| Duplicate receipt | One `purchase:<id>` grant across failed and successful attempts | purchases |
| Receipt while unavailable / owned elsewhere | `NotProcessedYet`; Roblox retries | purchases wait |
| Inbox full / unknown kind | `full` reported; unknown kinds kept for a newer server | inbox |
| Any interleaving of the above | Randomized model check: two servers, clock jumps past leases, crashes, steals, hand-overs and injected store failures over 40 seeds × 250 steps; stored data never moves backwards (a stale write never lands). Mutating the session check makes it fail. | `tests/PersistenceModel.spec.luau` |

## 6. Absent-player settlement (seam for the match lane)

A match settles every roster entry, including players who left. Two cases:

1. **Nobody owns the profile** (they quit the game): `ProfileService.load` takes the session briefly, `MatchService` settles, saves and releases. Works today with no MatchService change.
2. **Another server owns it** (they are already in a Hub; the common Ranked-abandon case): `load` returns a **detached** read-only copy and asks nobody to release. MatchService's current code settles that copy and the save refuses, so **those rewards and RP penalties are dropped** (safe, but lossy) until the match lane switches to the relay.

The relay is ready: `SettlementRelay.relay(ProfileService.sendMessage, result, userId, { level, graduated }, rankedContext, now)` puts the result in the player's inbox; the owning server's `ProfileSystem` handler settles it and runs `PostMatch.apply`. Proposed change to `MatchService.settlePlayer` (match lane, not made here):

```lua
local profile = ProfileService.load(userId)
if ProfileService.status(userId) == "detached" then
	SettlementRelay.relay(ProfileService.sendMessage, result, userId,
		{ level = profile.Progression.Level, graduated = profile.Beginner.Graduated },
		rankedContext, now)
	ProfileService.release(userId)
	return
end
-- existing settle → PostMatch → save → release
```

## 7. Studio and dev safety

- Studio uses **session memory** unless `ProfileStoreConfig.STUDIO_MODE` is changed locally: `"isolated"` uses the real DataStore under scope `studio` (never touches player data), `"live"` is the real store (private dev experience only). Never commit `"live"`.
- A published place that is not in `Platform/Roblox/PlaceConfig` also uses memory, so harness and test places can never write production profiles.
- Studio's empty `JobId` is harmless: session ids are per-acquisition GUIDs.

## 8. Size budget

- DataStore values cap at 4,194,304 characters; the adapter warns at 500,000.
- Match-scoped ledger keys (~5 per match) are compacted to the newest 500 on every write. Without this, a heavy player passes the cap after roughly 9,000 matches.
- Other ledger families grow slowly and are kept as permanent provenance: `daily:` (≤1/day), `playtime:` and `challenge:` (a few per day), roughly 40–100 KB per year of daily play. **TUNABLE:** age-based compaction of those families is a FUTURE option once their claim rules are confirmed not to read old keys.
- `MatchHistory` is capped at 20.

## 9. Write budget

See [[PLATFORM_WRITE_BUDGET]] for every DataStore and MemoryStore write path. Profile traffic per player: one `UpdateAsync` to load (more only while waiting on another server), one per `AUTOSAVE_SECONDS` (60 s), one per `commit`, one to release. A full 16-player server makes about 16–20 profile `UpdateAsync` calls a minute against a budget of `60 + 10 × players` (220) per minute.
