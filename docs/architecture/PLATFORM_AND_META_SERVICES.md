# Platform and meta services

Routing, matchmaking, parties, Customs, reconnect, live config, meta progression, entitlements, challenges, leaderboards, team-mode contracts and analytics. Back to [[00_HOME]]. Product rules: [[PRODUCT_BLUEPRINT]]; flows: [[PLACE_AND_MATCH_ARCHITECTURE]]; data: [[PLAYER_DATA_AND_PROGRESSION]].

Tags: **LOCKED** / **TUNABLE** / **FUTURE** / **UNRESOLVED** (defined in [[PRODUCT_BLUEPRINT]]).

## 1. Shape (LOCKED)

Every module below is **pure policy** in `src/shared/`: no Roblox services, server time passed in as `now`, deterministic, headless-tested. The Roblox side (MemoryStore, TeleportService, MessagingService, DataStore, `Player.MembershipType`, `Player:IsInGroup`, remotes) is a thin **adapter** that gathers server facts, calls the policy, and executes its answer. Adapters decide nothing.

- The client can only **request**. Every input that matters (level, graduation, eligibility, membership, party membership, queue state, reconnect ownership, reward eligibility, destination) is read by the server from its own data.
- Untrusted payloads go through a `parse` function first (`CustomGameConfig.parse`, `CustomGameCode.normalize`, `PromoRewards.normalizeCode`, `CasualMatchRegistry.parseListing` for storage reads), then the policy check.
- Modules live in `src/shared` for headless testing, so clients *can* require them. That is harmless: they hold no secrets, and a client running them only greys out UI. Server-only data (access codes, MMR, campaign codes) never leaves the server.

## 2. Module map

| Domain | Module | Owns |
|---|---|---|
| Live config | `Flags/LiveConfig` | Typed, range-checked settings over `Flags/FeatureFlags`; `clientView` is presentation-safe only |
| Maps | `Catalog/MapCatalog` | Map ids, status (`live`/`planned`/`dev`), supported modes, flags |
| Routing | `Routing/PlayerRouting` | Router/Beginner decisions, graduation pending, Ranked reconnect first |
| | `Routing/RankedEligibility` | Level 10, tutorial, Casual-match requirements with progress |
| Casual | `Matchmaking/CasualMatchRegistry` | Join cut-off rule; listing selection and creation request for dedicated Casual sessions only (retired from public Casual, which the Hub hosts: [[HUB_HOSTED_CASUAL]]) |
| Ranked | `Matchmaking/RankedQueue` | Tickets, solo/party rules, MMR-window lobbies, reserved config, Play Again |
| | `Matchmaking/RankedRoster` | Expected players, load timeout, no-shows, abandonment |
| Sessions | `Sessions/ReconnectSessions` | Slots, deadlines, reclaim (owner only) for Casual/Ranked/Custom |
| Parties | `Parties/PartyRegistry` | Invites, membership, leader, queue state, teleport group, Custom follow |
| Customs | `CustomGames/CustomGameConfig`, `CustomGameCode`, `CustomGameRegistry` | Options and ranges, join codes, code → reserved server |
| Progression gate | `Meta/ProgressionPolicy` | The single "may this feed progression?" rule (Custom never) |
| Rewards | `Entitlements/RewardClaim` | Shared claim path: key, provenance, idempotency, non-competitive check |
| | `Meta/DailyRewards`, `Meta/PlaytimeRewards` | Daily claim-next, daily playtime bucket |
| | `Entitlements/PremiumRewards`, `GroupRewards`, `PromoRewards` | Premium, RolaWorks group, campaigns and codes |
| | `Meta/MonsterMastery` | Mastery levels and milestone claims |
| Seasons | `Seasons/SeasonCatalog`, `Seasons/BattlePass` | Calendar; Free/Premium tracks, tiers, rollover |
| Challenges | `Challenges/ChallengeEvents`, `ChallengeCatalog`, `ChallengeService` | Semantic events, pool, progress and claims |
| Leaderboards | `Leaderboards/LeaderboardCatalog`, `LeaderboardPolicy` | Boards per ecosystem, windows, writes, query keys |
| Team modes | `Modes/CaptureThePumpkin`, `CaptureObjective`, `PumpkinHoard`, `HoardLedger`, `TeamAssignment`, `MapObjectives` | Contracts only, no gameplay |
| Analytics | `Analytics/AnalyticsEvents` | Event names and payloads (additions in §11) |

Specs: `tests/Routing`, `LiveConfig`, `Matchmaking`, `Parties`, `CustomGames`, `Rewards`, `BattlePass`, `Challenges`, `TeamModes`, `Analytics` (`.spec.luau`).

## 3. Routing (LOCKED rules)

`PlayerRouting.onJoin(facts)`: live Ranked reconnect slot → that match; level 1–4 → Beginner; level 5+ → Hub. **Graduation pending** is derived, not stored: level ≥ 5 and `Beginner.Graduated == false`. A Beginner match never moves the player while its phase is not `Closed` (`duringBeginnerMatch`); after it closes the Hub runs the graduation sequence and `completeGraduation` sets `Graduated`. A Beginner server re-routes any graduated or level 5+ profile (`admitToBeginner`). Facts come from `factsFromProfile` (the server-loaded profile), so there is no client input path.

## 4. Casual Current Game

> **Updated 2026-10-14:** public Casual runs in the Hub server; PLAY joins that Hub's own round and never selects or creates a listing ([[HUB_HOSTED_CASUAL]]). The selection below remains only behind `MatchHandlers.dedicatedCasual` (no intent reaches it); `joinCutoffSeconds` still sets the Hub's cut-off.

`CasualMatchRegistry.select(listings, request, config, now)` rejects: not Casual, stale heartbeat, mode/map disabled, ending phases (`Ending` → `Closed`), full, no room for the party, closed/fresh-only policies, Live with join-in-progress off, Live within the cut-off. It prefers the same region, then fresh lobbies over matches in progress, then the fuller match. With nothing suitable it returns `create` with a playable mode and map, or `unavailable` (today: no `live` production map yet). Listings come only from Match servers via server storage.

## 5. Ranked orchestration

Queue → `formMatches` (oldest ticket anchors; MMR windows widen with wait; a full lobby forms at once, a lobby ≥ `lobbyMin` after `fillAfterSeconds`) → `reserve` (closed join policy, expected players, timeouts; the access code stays in the adapter) → `RankedRoster` on the Match server (only expected players; start when all arrive or on load timeout with enough players; otherwise abort and nobody is charged; missing players are no-shows) → `ReconnectSessions` after lock → Play Again (`playAgain` re-checks eligibility, requeues directly). FFA Ranked rejects parties; team Ranked accepts a party up to one team. RP math is not here.

## 6. Reconnect (LOCKED security rule)

- **Slow loaders (Ranked):** players still loading when the load timeout starts the match keep their slot for the reconnect window, like a disconnect; only never arriving inside it makes them a no-show (abandon result). A failed teleport is *excused* instead (no result at all).
- **Casual rejoin:** a Casual disconnect leaves a soft preference; the next Current Game press tries that match first if it still accepts the player. Nothing auto-routes a Casual or Custom player back. On a Hub, PLAY joins that Hub's own round ([[HUB_HOSTED_CASUAL]]).
- **Party follow:** a party leader joining a Custom pushes the human code to members, who join under the normal checks.


A claim names no slot: the server passes the arriving Player's own UserId. `claimSlot(book, claimant, owner)` exists only to make a replacement attempt explicit, and it is always refused (`notSlotOwner`). Ranked holds turn into abandons after the window; Casual holds expire; Custom rejoin depends on the host's join-in-progress option and the server being open.

## 7. Parties and Customs

Parties: leader-only invite/transfer/disband/queue/follow; invites expire and duplicates are refused; the leader leaving promotes the longest member; one member left dissolves the party; any membership change cancels the queue; stale members are cleaned up. Customs: 2–16 players, per-mode ranges, planned modes and non-live maps refused, codes `KTP-7XQ4` from an unambiguous alphabet resolved server-side, `publicView` never carries the access code, one active Custom per host (TUNABLE).

**Custom grants nothing (LOCKED).** `Meta/ProgressionPolicy` checks Custom first and unconditionally for every channel (XP, Coins, Mastery, Battle Pass XP, challenges, Career/Casual/Ranked stats, RP, leaderboards, history, playtime). Challenges, playtime and leaderboards call it; match settlement goes through `Match/Eligibility` (built on `Match/RewardRules`, which this policy also wraps). A spec settles a Custom result end to end and asserts nothing changed.

## 8. Rewards and entitlements

All non-match rewards go through `RewardClaim.grant`: a key per real-world event, a ledger source (provenance), replay = `alreadyClaimed`, and a reward check that refuses unknown fields and attacks (only Mastery may grant an attack, and only that monster's). Keys:

| Reward | Key | Notes |
|---|---|---|
| Daily | `daily:<utcDay>` | **Claim-next**: each claim pays the next sequence entry; missing days never reset. `DailyRewards.Streak` stores the claim count. |
| Playtime | `playtime:<utcDay>:<milestone>`; credit guard `match:<MatchId>:playtime` | Active official match seconds credited at settlement by `PostMatch` (earning entries only, scaled by engagement, ≤ 600 s per match); no presence accrual ([[ECONOMY]] §9.2) |
| Premium | `premium:<YYYY-MM>`, `premium:welcome` | Membership is a fresh server fact (`verifiedAt` ≤ `premium.verifyMaxAgeSeconds`); never stored |
| Group | `group:rolaworks:<id>` | Fresh membership + rank; `group.rolaworksGroupId` is 0 until set, claims fail closed |
| Promo | campaign key (`promo:Launch2026`, `creator:Campaign01`, `season:S1:Gold`) | Window, live event, level, group, Ranked season peak |
| Battle Pass | `bp:<season>:<tier>:<track>`, ownership `bp:<season>:premium` via `purchase:<receipt>` | Season-scoped keys keep history after rollover |
| Challenge | `challenge:<periodId>:<id>`; match guard `match:<MatchId>:challenges` | |
| Mastery | `mastery:<monster>:<level>` | |

Premium, group, promo and Battle Pass rewards are cosmetic or modest Coins/XP: no RP, no multiplier, no attack, no Ranked advantage (LOCKED, enforced by `RewardClaim.problems` and `BattlePass.validate`).

## 9. Challenges and leaderboards

Challenges count semantic events read from the frozen `MatchResult` (`ChallengeEvents.fromMatch`), never combat internals; Capture/Hoard counters arrive through `modeStats` (`captures`, `returns`, `banked`). Selection is a deterministic hash of period and user. Leaderboards: Career, Casual and Ranked boards never mix; Ranked boards are season-only (`lb:ranked_rating:season:S1`), so seasons never blend; Friends is a query-time filter. An abandon still updates the current Ranked rating (a `set` board, once placements are done) but earns no other credit.

## 10. Team-mode contracts (FUTURE gameplay)

Capture: 2 teams of 8, home pumpkins, steal/carry/drop/carrier-stop/return/capture, captures to win, own pumpkin home to score (UNRESOLVED, default yes), touch return (UNRESOLVED), overtime. Hoard: N teams (4×4 working format), spawn sources, banks, deposit only at your own bank, raids, recoveries. `TeamAssignment` keeps parties together when they fit. `MapObjectives` lists the markers a map must declare per mode.

## 11. Analytics

New events (additive): `tutorial_started`, `queue_left`, `match_joined` (`joinInProgress`, `partySize`), `match_abandoned`, `reconnect_attempt`, `reconnect_result`, `rank_changed`, `challenge_completed`, `custom_created`. Mapping of the product names: QueueEntered → `queue_joined`; QueueDuration → `waitSeconds` on `queue_matched`/`queue_left`; MonsterSelected/AttackSelected → `loadout_locked`; ModePlayed/MapPlayed → `match_completed`; Win/Placement/PossessionSeconds → `player_match_result`; RatingChanged → `ranked_rating_change`; BattlePassTier → `battle_pass_progress`; PremiumRewardClaimed/GroupRewardClaimed → `reward_claimed` with source `premium`/`group`. `platform` is client-reported and used for breakdowns only. Economy balancing events (`match_rewards`, `economy_earned`, `economy_spent`, `level_up`, `mastery_level_up`, `attack_unlocked`, `reward_denied`): [[ECONOMY]] §14.

## 12. Live config defaults (TUNABLE)

Ranked: level 10, tutorial, 10 Casual matches, lobby 8–16, fill after 60 s, MMR window 150 (+5/s, max 600), load timeout 45 s, reconnect 90 s. Casual: heartbeat TTL 30 s, join cut-off 30 s, reconnect 120 s. Customs: code TTL 1 h, 1 per host, dev maps off. Party: 4 members, invite 60 s, stale 120 s. Premium re-verify 300 s. Economy: `xpScale`, `coinScale` (0.5–1.5) and `passXpScale` (0.5–2), default 1 ([[ECONOMY]] §15). New reward flags (`playtimeRewards`, `challenges`, `premiumRewards`, `groupRewards`, `promoRewards`) default **off** with `dailyRewards` and `battlePass` until storage and UI are wired. `promoRewards` ships **on** since 2026-10-22, with one server-only campaign (`MIDNIGHTMAIL`, [PROMO_CODES](../platform/PROMO_CODES.md)).

## 13. Roblox adapter layer (built, NOT Studio-verified)

```
client intent ──PlatformRequest──▶ RemoteGateway (schema → presence → rate limit → place role
                                   → maintenance/flag) ──▶ Handlers (party, match, reward, query)
                                          │ server facts only
                     ┌────────────────────┼─────────────────────────────┐
              pure domains          platform services                Ports (interfaces)
        (src/shared, §2)     Casual/Custom/Ranked/Reconnect stores,   ──▶ Roblox/ implementations
                             MatchDirectory, PartyTravel,                  (MemoryStore, Teleport,
                             TeleportCoordinator, ArrivalRouter,          Groups, DataStore...)
                             MatchAdmission, Membership, Purchases    ──▶ tests/Fakes (headless)
```

- Code: `src/server/Platform/` (services, `Handlers/`, `Roblox/`), `src/shared/Platform/` (`ErrorCodes`, `Intents`), boot in `src/server/Systems/PlatformSystem.luau`. The system is **inert** until `Platform/Roblox/PlaceConfig` lists the place's id (empty in git).
- **MemoryStore maps** (`spk.v1.*`, all TTL'd): `casual` (listing + seat holds, TTL = heartbeat TTL; dedicated Casual sessions only, not public Casual), `customs` (`c:<CODE>`, `h:<host>`), `rankedQueue` (`t:<leader>`, `u:<user>` dedupe), `rankedLeases`, `rankedAssignments` (`a:<user>`, `f:<match>:<user>`), `matches` (`ps:<privateServerId>`, `id:<matchId>`), `reconnect` (`slot:<user>`, Ranked only), `parties` (`p:<partyId>` travel snapshots). No profile data lives there.
- **Atomicity:** capacity checks and seat holds share one `UpdateAsync`; Ranked lobbies commit only if every ticket flips queued → matched, otherwise they roll back; every transform resets its flags because `UpdateAsync` may re-run it.
- **Teleports:** `TeleportCoordinator` + `TeleportPolicy` (per-purpose retries and cleanup). A Ranked teleport failure excuses the player (no abandon) and frees their queue.
- **Profiles:** only through `Roblox/ProfileBridge`, which the persistence layer provides; the platform never loads or saves.
- **Purchases:** `PurchaseEntitlements` via `ProcessReceipt`, bound only when products are configured; idempotent by PurchaseId; granted only after a successful save.
- **Client results:** `{ ok, code, data }` with `ErrorCodes`; no access codes, MMR or internals in any payload (asserted by specs).
- Specs: `tests/Platform*.spec.luau` over `tests/Fakes` (retrying transforms, outages, races, failure injection). Studio checks: [[PLATFORM_STUDIO_VERIFICATION]].
- FUTURE: cross-server party invites (MessagingService), forwarding analytics to Roblox, Casual region preference (no region data source yet).

## 14. Progression, identity and live-ops modules (2026-10-13)

| Module | Owns |
|---|---|
| `Catalog/CosmeticCatalog`, `Meta/CosmeticInventory` | Cosmetic content as data (empty until designed), slots (`Title`, `Banner`, `Emote:1-4`, `VictoryPose`, `PodiumEffect`, `PumpkinSkin`, `AttackVFX:<attack>`, `Badge:1-3`), ownership via the ledger, equip into `Loadout.Cosmetics` |
| `Meta/AttackUnlocks` | Earned attacks need Mastery level AND Coins (price bands in `Economy/AttackEconomy`); one `Meta/CoinSpend` transaction (validate, grant, debit) under `unlock:attack:<id>`; no Robux/Premium/promo path; trial lending only from server state |
| `src/shared/Economy/*`, `Meta/CoinSpend` | Every economy number with its tuning status, the versioned `EconomyConfig`, and the one Coin spend transaction ([[ECONOMY]]) |
| `Meta/Milestones` | One-time threshold rewards on server-written metrics (`milestone:<id>`) |
| `Meta/ProfileCard`, `Meta/StatsViews`, `Meta/Onboarding` | Public and owner profile cards, per-ecosystem stats and history, the new-player phase |
| `Moderation/ReportPolicy` + `report.submit` | Server-observed report records to a moderator-only sink; cooldown, daily cap, no self or unseen targets |
| `LiveOps/EventCatalog` | Windowed events switched on by live config; capped bonuses on official XP/Coins/Mastery/Pass XP only (never RP, never Customs) |
| `Tutorial/TutorialFlow` | Resumable stages advanced by server-observed events; skip only for returning players |
| `UX/ResultsViews`, `UX/SequenceRegistry` | Top 3, scoreboard and reward/RP view models; presentation sequences with a generic, time-capped fallback |
| `Modes/ModePlatform` | Per-mode platform data (Custom ranges, code prefix, map markers, counters, result kind, UI keys) |
| `Platform/PostMatch` | The step after settlement: challenges, playtime, Mastery sync, milestones, leaderboards. `run(deps, …)` takes only what it needs (`PostMatch.deps(server)` on platform places; `localDeps` on inert/test places: no leaderboard writes) |
| `Meta/PlaytimeRewards.creditMatch` | Playtime from active official match time, credited by `PostMatch` at settlement (replaced the presence-based `PlatformRuntime.accruePlaytime`, 2026-10-13) |

## 16. Integration seams for the match service and persistence layer

The platform never runs gameplay or saves profiles. The local runtime lane plugs in here:

| Owner | Call | When |
|---|---|---|
| Persistence layer | `Platform/Roblox/ProfileBridge.provide({ get, update, commit })` | Once profiles can be served. Until then every profile-dependent request answers `PROFILE_NOT_READY`. `commit` must save synchronously-enough for purchases (receipts are acknowledged only after it returns true). |
| Match service | `PlatformSystem.server().match.phase = phase` (and `.liveEndsAt`, `.joinInProgress`) | On every lifecycle transition. The runtime heartbeats the Casual listing / Custom code / directory from it and refuses joins by phase. |
| Match service (Ranked) | `MatchAdmission.excuseFailedTeleports(ctx, state)` before `RankedRoster.startDecision`/`lock` | During the load wait. Excused players get no result entry; `noShow` players get the abandon result (`finished = false`). |
| Match service | `RankedRoster.abandonment(roster, userId, now)` | When building `MatchResult` entries: `abandoned`/`noShow` → `finished = false`; `excused` → no entry at all. |
| Match service (team modes) | `Modes/TeamResult.place(rows, teamScores)` | Instead of `MatchResult.place` when `ModePlatform.get(mode).resultKind == "teamScore"`. |
| Match service | `Match/PlayerSettlement.settle` per entry: `MatchSettlement.settle` → `PostMatch.run(PlatformSystem.postMatchDeps(), …)` → commit, or `SettlementRelay` when another server owns the profile | After freezing the result, per player: challenges, playtime credit, Mastery sync, milestones, leaderboards, balancing analytics ([[PERSISTENCE]] §6). |
| Match service (presentation) | `UX/ResultsViews.topThree/scoreboard/rewards`, `UX/SequenceRegistry.resolve` | Building the Top 3, scoreboard and reward screens; sequences always resolve (generic fallback). |
| Tutorial gameplay | `TutorialFlow.record(profile, event, amount)` via `ProfileBridge` update | On the server-observed tutorial events (`IntroSeen`, `Moved`, `Jumped`, `Dashed`, `Grabbed`, `Thrown`, `AttackDemonstrated`, `PossessionSeconds`, `LitFuseSeen`, `PracticeFinished`). Conditions (`Moved`, `LitFuseSeen`) count only while their stage is current (`TutorialObserver`). |
| Match service (rewards) | `LiveOps/RewardModifiers.forMatch(live, events, matchType, now)` → `MatchSettlement` option `modifiers` | Live economy scales × event bonuses on official XP/Coins/Mastery/Pass XP (never RP). |

### 16.1 Wiring status (2026-10-13, integration branch)

| Seam | Status |
|---|---|
| `ProfileBridge.provide` | **Wired**: `Systems/ProfileSystem` provides `ProfileService.port()` at init (read-only profiles refuse `update`/`commit`; failed writes report false). Session-locked DataStore persistence on configured places, memory elsewhere ([[PERSISTENCE]]). `commit` retries and is true only after a durable write. |
| `match.phase`, `liveEndsAt`, `joinInProgress` | **Wired**: `MatchService` writes them on every transition (`MatchTypes.Phase` is shared, so platform phase = lifecycle phase). Custom keeps the platform's value for `joinInProgress`. |
| Match identity | **Wired**: matchId, type, mode, map and season come from the server's own directory entry; a mismatched map or an unregistered server runs no match. |
| Admission | **Wired**: `PlatformSystem.onAdmitted`; MatchService rosters only admitted non-spectators. |
| `excuseFailedTeleports`, `RankedRoster.startDecision`/`lock` | **Wired** in Waiting (excuse poll every 2 s); abort closes the match with no settlement. |
| `RankedRoster.abandonment` → results | **Wired** through `Match/Attendance`: excused → no entry; noShow/abandoned → `finished = false`; reconnects keep play time and loadout. |
| `MatchSettlement.settle` → `PostMatch` | **Wired**, per player in parallel, errors contained; PostMatch is idempotent (`match:<id>:boards` guards leaderboard writes) and also runs on inert places (no leaderboards). Battle Pass XP only with a running pass and the `battlePass` flag. Players owned by another server are settled through `SettlementRelay` (**wired** 2026-10-13, [[PERSISTENCE]] §6). |
| Analytics | **One sink**: `Server/Analytics/AnalyticsService` (never throws); the platform's port is `AnalyticsService.sink()`. |
| Rate limits | **One token bucket** (`Shared/Util/RateLimiter`) under the named policies of `Platform/RateLimiter`, used by the gateway and the runtime remotes (`loadout`, `settings`). The two remote paths stay separate on purpose: runtime remotes (`ReplicatedStorage.Remotes`) and the platform intent gateway (`PlatformRemotes`). |
| `TeamResult.place` | Not yet: only Keep the Pumpkin has a runtime; MatchService refuses modes without one. |
| `ResultsViews`, `SequenceRegistry` | Not yet: presentation migration. |
| `TutorialFlow.record` | Not yet. |
| Custom options on the Match server (round time, score target, host join-in-progress) | **Open seam**: the directory entry carries no Custom config; the Match server cannot read the host's options yet. Keep is timer-based; a Keep score target is not applied (2026-10-14). |
| `RewardModifiers` (live scales + `EventCatalog.multiplier`) | **Wired** in `MatchService` and the `SettlementRelay` owner (2026-10-13); no events configured yet. |

`Platform/Roblox/PlaceConfig` is keyed by universe (GameId); a server uses only its own universe's role table, and every other universe is inert (`Platform/PlaceDirectory` still refuses a role table with a shared id, a non-integer or an unknown role, accepts a partial one, and logs which flows are ready at boot: arrival needs Router+Beginner+Hub, Current Game/Ranked/Customs need Hub+Match). The only entry (2026-10-13) is the **private dev universe** 10770745836 ("SPOOKSIDE DEV - Platform Test", RolaWorks, private): Router 102083241386412, Beginner 117252960645693, Hub 79897567833540, Match 131727241603398, profile scope `dev` ([[PERSISTENCE_STUDIO_VERIFICATION]]). Manual values still needed (none are guessed in code): the **public production universe's** four place ids (its own PlaceConfig entry, when it exists); LiveConfig `group.rolaworksGroupId`; developer product ids and kinds (`PlatformServer` environment `products`); the season id and Battle Pass definition (`seasonId`, `currentPass`); the `PlatformLiveConfig` DataStore contents. Until then PlatformSystem stays inert and MatchService runs local matches.

## 17. Open items (UNRESOLVED)

RolaWorks group id; Premium and group reward contents beyond Coins (needs a cosmetic catalog); season dates and Battle Pass tiers; promo campaigns after `MIDNIGHTMAIL`; Ranked matchmaking buckets (MMR windows are the starting point); whether Casual uses any skill matching (currently none); Capture return rule and home-to-score; Hoard format.
