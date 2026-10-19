# Player data and progression

The PlayerProfile schema, migrations, rewards, stats and match history. Back to [[00_HOME]]. Product rules: [[PRODUCT_BLUEPRINT]] §10–11.

Tags: **LOCKED** / **TUNABLE** / **FUTURE** / **UNRESOLVED**.

## 1. Principles (LOCKED)

- **One versioned profile** per player, with explicit migrations from every older version.
- **Catalog-driven shape.** Ownership, mastery and stats are maps keyed by catalog ids. No `WerewolfOwned`-style fields.
- **Server-only writes.** Clients receive a read-only replica of the parts they display.
- **Idempotent rewards with provenance.** Every grant has a unique key and a source; replaying it is a no-op.
- **Custom grants nothing.** Eligibility is decided from the server-side match type.
- **Uncontested Casual rounds are practice** (owner decision 2026-10-18; `Match/Eligibility`). A lone Casual player may start after a 20 s wait (`Match/MatchLifecycle.SOLO_WAIT_SECONDS`), but a round rewards only when at least two players finished it as **active** participants (`Match/Participation`: most of the round plus an objective or impact event), so a late-joining or idle alt never counts. Practice grants nothing: no XP, Coins, Mastery, challenges, first-of-day bonuses, stats, leaderboards, history or playtime. The one exception is **Yard onboarding**: a player below Level 5 in the Yard earns Account XP only, capped at the graduation level (`MatchSettlement.xpToGraduation`). Level milestones (they hold Coins) are not paid by practice; they are idempotent catch-ups paid by the next rewarded settlement or claim. From Level 5 on, practice gives nothing.
- **Career ≠ Casual ≠ Ranked.** Three stat ecosystems, never mixed.

## 2. Schema (version 3)

Code: `src/shared/Profile/` — `ProfileSchema.luau` (types + default), `ProfileMigrations.luau` (versioned load, reconcile, read-only newer versions), `RewardLedger.luau` (idempotent grants with provenance) and `StatsRecorder.luau` (Career/Casual/Ranked stats and match history from a frozen MatchResult). Tests: `tests/Profile.spec.luau`. Storage: session-locked DataStore persistence, see [[PERSISTENCE]].

| Domain | Contents |
|---|---|
| `Version` | Integer schema version |
| `Progression` | `Level`, `XP` (into current level), `LifetimeXP` |
| `Wallet` | `Coins`; `Currencies` map for future currencies |
| `Inventory` | `Monsters`, `Attacks`, `Skins`, `Cosmetics` as id sets (`Monsters` is the one monster ownership set since v3, [§2.1](#21-launch-roster-locked-2026-10-15)) |
| `Loadout` | `Monster`, `Attack`, `Skin`, plus `PerMonster` last-used attack/skin |
| `MonsterMastery` | map monster id → `{ XP, Level, Claimed }` |
| `BattlePass` | `SeasonId`, `XP`, `Premium`, `ClaimedFree`, `ClaimedPremium` |
| `DailyRewards` | `Streak`, `LastClaimDay` |
| `PlaytimeRewards` | `Day`, `Seconds`, `Claimed` |
| `Challenges` | `Daily`, `Weekly`: `{ PeriodId, Progress, Claimed }` |
| `CareerStats` / `CasualStats` / `RankedStats` | `StatBlock` each ([§6](#6-stats)) |
| `MatchHistory` | Most recent official matches, capped list ([§8](#8-match-history)) |
| `Ranked` | `SeasonId`, `MMR`, `RP`, `Rank`, `PlacementsPlayed`, `PeakRank`, `History` ([[RANKED_SYSTEM]]) |
| `Beginner` | `Graduated`, `GraduatedAt`, `MatchesPlayed` |
| `Tutorial` | `Completed`, `Steps` set (the Beginner `TutorialFlow`; completing The First Knock also sets `Completed`) |
| `Onboarding` | The First Knock (version 2, 2026-10-14): `TutorialVersionCompleted`, `TutorialRewardVersionClaimed` (versions, 0 = never), `FirstMonsterChoice`, `CompletedAt`, `Grandfathered`. Rules in `src/shared/Onboarding/Onboarding.luau` (`isComplete`, `needsTutorial`, `chooseFirstMonster`, `completeAndReward`, `devReset`, `devComplete`, `status`); see [THE_FIRST_KNOCK](../tutorial/THE_FIRST_KNOCK.md) |
| `Roster` | v3 (2026-10-15): `Unlocked` (launch monster id → how it was unlocked: `starter`, `level2`, `level3`, `level4`, `level5`, `legacy`) and `Grandfathered`. Rules in `src/shared/Meta/MonsterRoster.luau`, [§2.1](#21-launch-roster-locked-2026-10-15) |
| `Entitlements` | Ledger of granted reward keys with provenance ([§5](#5-reward-ledger-and-entitlements)) |
| `Settings` | Camera, accessibility, audio, controls, UI scale ([[CROSS_PLATFORM_REQUIREMENTS]]) |

- `DailyRewards.Streak` counts claims made (daily rewards are claim-next; a missed day never resets it). Claim rules for daily, playtime, Premium, group, promo, Battle Pass, challenges and Mastery: [[PLATFORM_AND_META_SERVICES]] §8.
- **TUNABLE:** list caps (match history 20; match-scoped ledger keys compacted to the newest 500, [[PERSISTENCE]] §8).
- **FUTURE:** cosmetics loadout slots (title, banner, emote, victory pose, trail, pumpkin skin).

### 2.1 Launch roster (LOCKED 2026-10-15)

The four launch monsters (Werewolf, Witch, Ghost, Skeleton) are earned by playing, never sold (no Coins, no Robux: `Economy/RosterUnlockConfig`, [[ECONOMY]] §9.5). Rules: `src/shared/Meta/MonsterRoster.luau`; specs: `tests/Roster.spec.luau`.

| When | What the player owns |
|---|---|
| The First Knock | the ONE starter they pick (and confirm) in the Monster Hall: `Onboarding.chooseFirstMonster` → `MonsterRoster.grantStarter` |
| Level 2 | they choose one of the remaining three |
| Level 3 | they choose one of the remaining two |
| Level 4 | the last one unlocks by itself |
| Level 5 | all four (graduation; also completes any choice never made) |
| Profile older than v3 | all four (`legacy`, migration 3): access is never taken away |

- **Ownership** is `Inventory.Monsters`. `Catalog/Loadout.check` refuses an unowned monster (`monsterNotOwned`) wherever a loadout is chosen: Monster Select (`RequestLoadout`, `ReadyUp`), the Locker (`loadout.save`, code `MONSTER_NOT_OWNED`) and the match lock (`Loadout.resolve` never plays an unowned monster; only a player who owns none yet gets the catalog's first monster as a loaner).
- **Choices** are server-authoritative: `roster.choose { monster }` (`Platform/Handlers/RosterHandlers`); the server decides which choice is open (`MonsterRoster.pending`: the starter where no First Knock ran, else Level 2, then Level 3) and what is on offer. A pending choice is derived from the level and `Roster.Unlocked`, so it survives every disconnect; each milestone is recorded once, so nothing unlocks twice. `ROSTER_NO_CHOICE` when none is open.
- **Mid-round:** a player who levels during a round finishes it first: `roster.choose` answers `MATCH_IN_PROGRESS` while their round is in play (Locked → Live, `Platform/RoundGate`), and `Systems/RosterSystem` runs the automatic unlocks (Level 4, Level 5) only outside play.
- **Client:** `Systems/RosterSystem` publishes `PlayerGui.SpkData.Roster` (`MonsterRoster.view`: owned, locked with "Unlocks at Level N", the open choice and whether it can be made now). `src/client/Platform/RosterClient` is the one client API (`view`, `pending`, `owns`, `choose`, `onChanged`); on places without the platform `choose` uses the match-side `ChooseMonster` remote with the same rules.
- **Analytics:** `monster_unlocked { userId, monster, source, level }` once per unlock.
- **Verified in Studio (2026-10-15):** The First Knock starter (Ghost; `/spk status` "roster 1/4 (ghost)") and, on the Beginner place, the starter → Level 2 → Level 3 choices and the Level 4 auto-unlock to 4/4, with the Level 2 choice held until the round ended ([THE_FIRST_KNOCK](../tutorial/THE_FIRST_KNOCK.md), [THE_YARD](THE_YARD.md) §7). Not yet verified: the Level 5 grant at graduation (`/spk test-level5` is refused in Studio by design).

## 3. Storage (LOCKED 2026-10-13)

- One DataStore key per user, session-locked so two servers never write the same profile. **Decided:** an in-house session lock with ProfileStore's semantics (lease, release request, hand-over, stale takeover, inbox), no external dependency. Decision record, protocol and failure matrix: [[PERSISTENCE]].
- Saves on interval, on leave, on server close, and immediately after high-value grants (purchases, Ranked results).
- Size budget: a profile must stay far below the DataStore value limit. Match history and ledger are capped and compacted.

### 3.1 Profile lifecycle and adapter requirements (LOCKED; met by [[PERSISTENCE]])

One lifecycle, one owner: `src/server/Profile/ProfileService` loads (adapter read → `ProfileMigrations.load`: migrate, reconcile, read-only if newer), owns the loaded profile, and saves/releases through a storage **adapter**. `src/server/Systems/ProfileSystem` loads on join, releases on leave, saves on close, and hands the platform its only access with `ProfileBridge.provide(ProfileService.port())` (`get` returns the profile and read-only flag; `update` refuses unloaded and read-only profiles; `commit` saves now and reports success). Match settlement and platform services mutate the same loaded profile; the client never receives a writable reference. The DataStore backend runs on configured production places; Studio and unconfigured places use session memory ([[PERSISTENCE]] §7).

The requirements the persistence layer meets ([[PERSISTENCE]] §5 maps each to a spec):

1. **Session lock** per user: one server owns a profile at a time; a second server's load waits or steals only after the lock is stale. Releasing on leave frees it.
2. **`read(userId)`** returning the raw stored table (or nil for a new player), retried on transient DataStore errors; a hard failure must keep the player out of profile-dependent features (`PROFILE_NOT_READY`), never hand out a default profile that later overwrites real data.
3. **`write(userId, profile)`** returning success (false or an error on failure). Purchases are acknowledged only after `commit` returns true, so a write must be durable when it reports success.
4. **Offline update** for players who left before settlement: if nobody owns the profile, settlement takes the session briefly; if another server owns it, the result goes to that player's inbox (`Profile/SettlementRelay`) and the owner applies it under the same ledger keys. Wired 2026-10-13: `MatchService` settles every entry through `Match/PlayerSettlement` ([[PERSISTENCE]] §6).
5. **Never write read-only (newer-version) profiles.**
6. Saves on interval, leave, close and after high-value grants; size stays far below the value limit.

## 4. Migrations (LOCKED)

- `ProfileMigrations` holds an ordered list: migration *n* turns version *n−1* into version *n*.
- On load: `reconcile(migrate(raw))`. `migrate` runs every step from the stored version up. `reconcile` fills missing fields from the default without overwriting existing values.
- A profile whose version is **newer** than the server knows is loaded read-only and never saved (protects data during staged rollouts).
- Migrations are pure functions with headless tests.
- **Migration 2 (2026-10-14)** adds `Onboarding` and **grandfathers** every existing profile: marked complete at tutorial and reward version 1, `Grandfathered = true`, with **no reward** paid. Existing players never see The First Knock; its welcome reward is granted only by completing it (`Onboarding.completeAndReward`), never by migration. A genuinely new profile is created at version 2 and never runs this step.
- **Migration 3 (2026-10-15)** adds `Roster` and **grandfathers** every existing profile: `Inventory.Monsters` gains Werewolf, Witch, Ghost and Skeleton (`Roster.Unlocked` = `legacy`, `Grandfathered = true`). Nothing else changes (no Coins, XP or other inventory). The list is history: it never follows later catalog changes. A new profile is created at version 3 owning no monster until its First Knock starter. A v3 profile on an older server loads read-only and is never saved.

- **Migration 7 (2026-10-18)** renames the stored Ranked rank names to the canonical ladder ([[RANKED_SYSTEM]] §2: Bronze III .. Diamond I, Master, Nightmare, Spookside Legend): `Ranked.Rank`, `Ranked.PeakRank` and each `Ranked.History[].PeakRank` move rung for rung (the v6 "Bronze I" was the lowest rung and is now "Bronze III"; Haunted becomes Master, Crowned becomes Nightmare, and a Crowned rating at or above 1700 shows as Spookside Legend). The rating, placements and counters never move and nothing is paid. Migration 6 writes the frozen v6 names, so a v5 profile is renamed once, not twice.

## 5. Reward ledger and entitlements (LOCKED)

- Every grant goes through one server function: `grant(profile, grantKey, source, rewards)`.
- **First Night** (founder identity, `Meta/FirstNight`, [[ECONOMY]] §9.7) is one permanent `Entitlements["founder:first_night"]` entry, written only by `FirstNight.grantIfEarned` (never sold, no schema field).
- `grantKey` is unique per real-world event, e.g. `match:<MatchId>:<UserId>`, `group:rolaworks:join`, `premium:2026-10`, `code:<CODE>`, `bp:<season>:<tier>:free`, `tutorial:v1`.
- If the key is already in `Entitlements`, the grant is a no-op and returns "already granted".
- Each entry records `source` (`match`, `group`, `premium`, `code`, `creator`, `event`, `anniversary`, `rankedSeason`, `battlePass`, `purchase`, `tutorial`, among others in `RewardLedger.SOURCES`), timestamp and a compact reward summary.
- **The First Knock welcome reward** (2026-10-14) is paid once through `Entitlements/RewardClaim` under `tutorial:v1` (source `tutorial`). `Onboarding.completeAndReward` marks completion and pays it in one mutation, and the server commits before showing the reward or moving the player. Amounts: [[ECONOMY]] §9.4.
- Group membership and Premium are verified on the server (`Player:IsInGroup`, `Player.MembershipType`). Never from the client.
- Purchases (FUTURE) use `ProcessReceipt` with the receipt id as the grant key.

## 6. Stats

**Ecosystems (LOCKED):**

| Ecosystem | Fed by |
|---|---|
| Career | official Casual + Ranked |
| Casual | Casual only |
| Ranked | Ranked only |
| — | Custom feeds nothing |

**StatBlock (version 1):** `Matches`, `Wins`, `Top3`, `Score`, `PossessionSeconds`, `LongestPossession`, `Grabs`, `Steals`, `ForcedDrops`, `ChargedThrows`, `FuseBursts`, plus `PerMonster` (`Seconds`, `Matches`, `Wins`) and `PerMode` (`Matches`, `Wins`, `Top3`, plus mode counters).

Mode counters (FUTURE): Keep — possession, score, steals, drops; Capture — captures, returns, carrier stops, defense; Hoard — banked, stolen, recoveries.

Total pumpkin possession is cumulative seconds and is shown as hours when large.

## 7. Reward matrix (LOCKED)

| Reward | Casual | Ranked | Custom |
|---|---|---|---|
| XP | ✅ | ✅ | ❌ |
| Coins | ✅ | ✅ | ❌ |
| Monster Mastery | ✅ | ✅ | ❌ |
| Battle Pass XP | ✅ | ✅ | ❌ |
| Challenges | ✅ | ✅ | ❌ |
| Career stats | ✅ | ✅ | ❌ |
| Casual stats | ✅ | ❌ | ❌ |
| Ranked stats | ❌ | ✅ | ❌ |
| RP | ❌ | ✅ | ❌ |
| Leaderboards | ✅ | ✅ | ❌ |

Code: `src/shared/Match/RewardRules.luau` encodes this table. `src/shared/Match/Eligibility.luau` is the single policy that combines it with the facts that withhold rewards (aborted match, abandon, passive/absent participation from `Match/Participation`, graduated players in Beginner); settlement, stats and presentation all ask it. `StatsRecorder` writes each stat ecosystem only where the settlement's grants allow it (2026-10-13): a passive, absent or abandoning Casual player feeds no Career or Casual stats (so idling never counts towards the Ranked unlock's Casual matches); a Ranked abandon is still recorded in Career and Ranked stats; every official match stays in history.

Settlement: `src/shared/Profile/MatchSettlement.luau` applies one frozen result to one profile under ledger keys `match:<MatchId>:base` (XP, Coins, stats and history), `match:<MatchId>:progress` (Mastery, Battle Pass XP) and `ranked:<MatchId>:rp` (RP, MMR); replays are no-ops. Rewards come from `Match/MatchRewards` (formula and values: [[ECONOMY]] §5, numbers in `src/shared/Economy/MatchRewardConfig`). Specs: `tests/Settlement.spec.luau`, `tests/Economy.spec.luau`, `tests/EconomyIdempotency.spec.luau`.

## 8. Match result and history (LOCKED shape)

The server freezes one `MatchResult` per match (`src/shared/Match/MatchResult.luau`, validated before freezing; Keep the Pumpkin builds it from the gameplay tracker in `Match/KeepThePumpkinResult`). It carries completion (`scoreTarget`, `timer`, `aborted`; Keep is timer-based since 2026-10-14 and never completes on `scoreTarget`, which stays for possible future modes), the Beginner flag, and per player played seconds, participation and mode-specific counters (`modeStats`, summed per mode by the stat pipeline): `MatchId`, `MatchType`, `Mode`, `Map`, `SeasonId`, start/end time, and per player: placement, score, team, monster, attack, possession seconds, grabs, steals, forced drops, charged throws, bursts, participation flags.

`MatchHistory` entries (capped, newest first): `MatchId`, `MatchType`, `Mode`, `Map`, `At`, `Placement`, `Score`, `Monster`, key objective stats, `RPDelta` (Ranked only).

## 9. Progression curves (TUNABLE)

- Level curve, XP per match (participation + placement + objective), Coins per match, Mastery XP per match are config tables in `src/shared/Economy/` with tuning statuses ([[ECONOMY]]).
- Ranked unlock target Level 10 ([[RANKED_SYSTEM]]).
- Beginner graduation at Level 5 (LOCKED).
- **Routing reads onboarding first, then level (2026-10-14):** after a live Ranked reconnect slot, a profile that still needs The First Knock (`Onboarding.needsTutorial`) goes to the Tutorial place; then levels 1–4 go to Beginner and Level 5+ to the Hub (`PlayerRouting`, [[PLACE_AND_MATCH_ARCHITECTURE]] §2).
- Implemented in `src/shared/Profile/Progression.luau` from `Economy/AccountProgression`: 300, 375, 450, 525 XP for Levels 1–4, 700–1,100 for 5–9, then 475 + 75 × (L − 1) capped at 2,500 (max level 200); BASELINE CANDIDATE from the simulations ([[ECONOMY]] §4). `MatchSettlement` converts banked XP into levels after the base grant and reports `reachedGraduation`; it never sets `Beginner.Graduated`. Claim XP (daily, playtime, challenges, Mastery, promos, Battle Pass) levels the account at claim time through `RewardClaim.grant` (2026-10-13; before, it waited for the next settled match), so a claim can make a player graduation pending or reach the Level 10 Ranked target at once; routing still never moves anyone mid-match. The profile is then *graduation pending* (derived: level ≥ 5 and not graduated) until the Hub runs the sequence and `PlayerRouting.completeGraduation` sets the flag after the match has closed.
- Monster Mastery has one representation: `MonsterMastery[monster] = { XP (cumulative, never spent), Level = levelFor(XP), Claimed }`, owned by `Meta/MonsterMastery` (curve, `addXp` used by settlement, `sync`, milestone claims, attack-unlock gate). **Ten candles per monster (2026-10-15):** candles lit = thresholds passed (0–10) and the stored `Level` = candles + 1 (1–11); players see candles only ([[ECONOMY]] §6). No schema change: the fields are the same. Settlement writes Mastery only to the monster the entry played and only for catalog monsters; Mastery XP is separate from account XP and never moves `Progression`. Any monster id gets a track on its first official match, so new monsters need no migration.
- Battle Pass XP from matches goes through `Seasons/BattlePass.addXp` for the running pass only; with no pass configured (or the `battlePass` flag off) settlement banks none.
- The Ranked level default (`LiveConfig` `ranked.minLevel`) and `PlayerRouting.GRADUATION_LEVEL` read `Progression.CONFIG`, so the locked numbers live in one place.

## 10. Leaderboards (FUTURE)

- Career: wins, pumpkin time, score, level. Casual: wins, Top 3, possession, mode wins. Ranked: season RP/rank and ranked performance.
- Filters: Global, Friends, Daily, Weekly, Season, All Time where appropriate.
- Backed by `OrderedDataStore` for all-time boards and MemoryStore sorted maps for daily/weekly; written only from server-committed results.

## 11. Analytics (FUTURE boundaries)

The reward/stat pipeline emits analytics events at the same boundaries: match completion, reward claims, graduation, RP changes. Event names and payloads are defined once in shared code so gameplay modules never format analytics strings.
