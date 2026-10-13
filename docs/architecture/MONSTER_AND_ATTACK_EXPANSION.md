# Monster and attack expansion

How monsters and attacks are registered so the roster can grow from 4 to 20+ without broad code changes. Back to [[00_HOME]]. Product rules: [[PRODUCT_BLUEPRINT]] §5–6. Existing runtime: [[RUNTIME_ARCHITECTURE]], [[MONSTER_SYSTEMS]].

Tags: **LOCKED** / **TUNABLE** / **FUTURE** / **UNRESOLVED**.

## 1. Principles (LOCKED)

- Monsters and attacks are **data** in two catalogs. Gameplay code looks up behavior by id; it never branches on a monster name.
- A monster **owns** a set of attacks. A player equips **one** attack for the chosen monster.
- Every monster shares the standardized gameplay body (frozen R15 template, same hull, same carry point). A monster's identity is its skin, presentation and attacks, never its hitbox ([rig-contract.md](../art/rig-contract.md)).
- Attacks are sidegrades. No attack is sold for Robux; no premium-only attack.
- Ownership and equip are validated on the server against the profile and the catalog.

## 2. MonsterCatalog (LOCKED shape)

Code: `src/shared/Catalog/MonsterCatalog.luau`.

| Field | Meaning |
|---|---|
| `id` | Stable string id (`"werewolf"`). Never reused, never renamed (saved data keys on it). |
| `displayName`, `title` | "Werewolf", "The Hunchback Hunter" |
| `role` | Soft role text (`"Hunter / initiator"`) |
| `order` | Sort order in selection UI |
| `status` | `"live"`, `"comingSoon"` (teaser slot), `"disabled"` |
| `starterAttack` | Attack id every owner has for free |
| `attacks` | Ordered attack ids the monster can ever equip |
| `defaultSkin` | Skin id equipped by default |
| `masteryTrack` | Mastery track id (defaults to the monster id) |
| `presentation` | Presentation keys: animation set id, telegraph set id, select pose id |
| `featureFlag` | Optional flag name that can disable the monster server-side |
| `simKey` | Greybox migration key (`"wolf"`, `"witch"`, `"ghost"`, `"skel"`), only while the greybox `Sim` is the gameplay runtime |

- **LOCKED:** the four launch monsters are `werewolf`, `witch`, `ghost`, `skeleton`.
- **LOCKED:** "Coming Soon" teaser slots are catalog entries with `status = "comingSoon"` and no attacks, so the selection grid is data-driven (`[Werewolf][Witch][Ghost][Skeleton] / [???]×4`). The teaser count is TUNABLE.
- Adding a monster = one catalog entry + its skin/presentation assets + its attack behaviors (if new). No edits to selection, loadout, profile or mode code.

## 3. AttackCatalog (LOCKED shape)

Code: `src/shared/Catalog/AttackCatalog.luau`.

| Field | Meaning |
|---|---|
| `id` | Stable string id (`"pounce"`) |
| `displayName`, `description` | UI text |
| `monster` | Owning monster id |
| `behavior` | Server behavior id that implements it (`"Pounce"`). Several attacks may share a behavior with different tunables. |
| `tunables` | Cooldown, windup, range… (TUNABLE values; replicated, never secret) |
| `carrier` | How the attack behaves while carrying the pumpkin: `"normal"`, `"variant"` (uses `carrierTunables`), `"dropsPumpkin"`, `"blocked"` |
| `unlock` | `{ kind = "starter" }` or `{ kind = "earned", mastery = n, coins = n }` or `{ kind = "event", source = "..." }` |
| `trial` | Whether Attack Trials may lend it temporarily (FUTURE) |
| `status` | `"live"`, `"disabled"` |
| `featureFlag` | Optional flag name |

Starter attacks (LOCKED behavior, TUNABLE numbers; values from `greybox/shared/SimConfig.luau`):

| Attack | Monster | Behavior | Carrier rule |
|---|---|---|---|
| Pounce | werewolf | Wind-up crouch, then a lunge that lands one heavy hit | `variant`: shorter, flatter lunge with a light hit |
| Hex Gust | witch | Cone gust after a short windup; light-knocks players in the cone and nudges a loose pumpkin | `normal` |
| Phase Glide | ghost | Short glide; ignores light hits; fuse heats faster while phased and carrying | `normal` (heat multiplier applies) |
| Rattle Apart | skeleton | Voluntary collapse; ignores light hits; reassembles with a light shove around it | `dropsPumpkin` |

## 4. Attack behaviors (LOCKED boundary)

- A behavior is server-authoritative gameplay code (`src/server/...` once migrated; today inside `greybox/shared/Sim.luau`). It receives the actor, the attack definition's tunables and the time; it never reads the monster id.
- Client presentation for an attack (telegraph, clip, VFX) is keyed by attack id and skin, not by behavior, so two attacks sharing a behavior can still look different.
- **FUTURE:** new attacks add a behavior module only when no existing behavior fits with different tunables.

## 5. Loadout and equip (LOCKED rules)

- A loadout is `{ monster, attack, skin }` (plus cosmetic slots, FUTURE).
- The server accepts an equip request only if: the monster is live and enabled; the attack belongs to that monster, is live and enabled, and is owned (starter, unlocked, or an active trial); the skin belongs to that monster and is owned.
- Invalid requests fall back to the last valid loadout, then to the safe default `{ monster's starterAttack, monster's defaultSkin }`.
- Code: `src/shared/Catalog/Loadout.luau` (pure validation, testable headless).

## 6. Unlocks (FUTURE, rules LOCKED)

- Unlock sources: Coins, Monster Mastery, challenges, events, gameplay progression.
- Default pattern: Mastery requirement + Coin price on one of three price bands (early Mastery 4 / 2,000, mid 6 / 4,000, specialist 8 / 7,000 Coins; BASELINE CANDIDATE, `Economy/AttackEconomy`). Every earned attack must sit on a band (spec-enforced); see [[ECONOMY]] §7.
- Ownership is saved as **ids in a set** in the profile (`Inventory.attacks[id] = true`), never per-monster booleans.
- Every unlock is a ledger entry with provenance ([[PLAYER_DATA_AND_PROGRESSION]] §5).

## 7. Animation and presentation layer (current state → target)

**Done (2026-10-13), production client:** `src/client/Presentation/` (see [[PRESENTATION_ARCHITECTURE]] §10). `MonsterAnimBase` is the shared base, `Monsters/<Monster>.luau` are the profiles (registered by key), and `PresentationRegistry` resolves the controller from the catalog `presentation.animationSet` with a generic fallback, so a new monster is a catalog entry plus one profile module. Previously each monster had its own spike controller dispatched by skin name (Graphify G2 flagged the duplication).

Target (LOCKED direction):

- One shared **monster presentation base** owns the common lifecycle: attach to a skin's Animator, load the clip set, locomotion (idle/run with speed matching), carry layer, ragdoll fade-out, marker logging, cleanup.
- Each monster supplies a **profile**: clip ids, priorities, run reference speed, and hooks for its signature attack presentation (Pounce telegraph and claw, Hex Gust cone, Phase echo, Rattle scatter).
- The client picks the controller from the catalog's `presentation` key, not by checking skin part names.
- Monster-unique logic stays unique. The base never forces a monster into a generic attack shape.

## 8. Feature flags (FUTURE)

Monsters and attacks each carry an optional `featureFlag`. The server's flag service can disable one live; loadout validation then falls back to defaults, and selection UI shows it unavailable.
