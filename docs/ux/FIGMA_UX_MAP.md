# Figma UX map

The inventory of production screens, their states and the data each one needs. Figma is the source of truth for every visual decision; this page is the **contract** between design and code. Back to [[00_HOME]].

Design file: [SPOOKSIDE-UI](https://www.figma.com/design/rKQFL22WY1iGJOyYzX5gtP/SPOOKSIDE-UI?node-id=0-1&p=f&m=draw) (blank as of 2026-10-11). UI identity: **Midnight Paper & Ink** ([art-bible.md](../art/art-bible.md)).

**Rule (LOCKED):** no final production GUI is built in Studio until the screen is approved in Figma. Code may prepare data contracts and state machines only.

Per-screen data, actions, loading/empty/error states and platform notes: [[SCREEN_STATE_CONTRACTS]].

Every screen needs three frames: **Desktop**, **Mobile**, **Console/TV** ([[CROSS_PLATFORM_REQUIREMENTS]] §4).

## 1. Design system (first)

Tokens (color, type, spacing, radius, elevation, motion), minimum touch target, TV minimum text size, focus ring, safe-area guides, iconography, Ink Snap motion rules, "???" locked-slot treatment.

## 2. Screen inventory

| Area | Screen | Key states | Data contract (server → client) |
|---|---|---|---|
| Hub | **Hub HUD** | default, party, notifications | level, XP %, coins, party members, unclaimed rewards count |
| Hub | **Current Game** | not started, starting (timer), in progress (joinable), full, ending | mode, map, players/capacity, match state, phase deadline |
| Loadout | **Monster Select** | selectable, locked "???", disabled | MonsterCatalog entries with `status`, owned flags |
| Loadout | **Attack Select** | owned, locked (requirement), trial, equipped | AttackCatalog entries for the monster, ownership, unlock requirement |
| Loadout | **Locker** | monster, skins, cosmetics, preview | Inventory sets, current loadout |
| Ranked | **Ranked Portal / Queue** | locked (requirement), idle, searching (time), found | rank, RP, unlock progress, queue time |
| Ranked | **Match Found** | countdown, players loading | roster count, load progress |
| Ranked | **Ranked Results** | gain, loss, promotion, demotion | RP breakdown lines, old/new rank |
| Custom | **Customs** | browse, create (options), lobby | allowed option ranges per mode |
| Custom | **Join Code** | entry, invalid, full, joining | — (code text only goes up) |
| Social | **Party** | invite, pending, member list, leader controls | party state |
| Economy | **Shop** | featured, categories, item detail, owned | catalog items, prices, owned |
| Economy | **Battle Pass** | free/premium tracks, tier detail, claim | season, tier, XP, claimed sets |
| Rewards | **Daily** | claimable, claimed, streak | streak, day, claimed |
| Rewards | **Playtime** | progress, claimable | active match seconds today, thresholds |
| Rewards | **Premium** | member, non-member upsell (no gameplay power) | membership flag, claimed |
| Rewards | **Group Rewards** | not member, member unclaimed, claimed | verified membership, claimed |
| Progress | **Quests** | daily, weekly, progress, claim | challenge list |
| Progress | **Profile** | overview, career, casual, ranked tabs | StatBlocks, level, titles, banner |
| Progress | **Monster Mastery** | per monster track, unlock detail | mastery map |
| Progress | **Career stats** | totals, per monster, per mode | CareerStats |
| Boards | **Casual leaderboards** | global, friends, daily/weekly/all-time | leaderboard pages |
| Boards | **Ranked leaderboards** | season, global, friends | leaderboard pages |
| Match | **Match HUD** (Keep) | normal, carrying, Lit Fuse heat (no numbers), OOB penalty | score list, holder, phase timer |
| Match | **Capture HUD** | team scores, flag states | FUTURE |
| Match | **Hoard HUD** | team hoards, carried count | FUTURE |
| Match | **Join-in-progress overlay** | map, mode, MATCH IN PROGRESS | map, mode |
| Results | **Top 3** | podium | frozen MatchResult top 3 + cosmetics |
| Results | **Scoreboard** | up to 16 rows | frozen MatchResult |
| Results | **Reward breakdown** | XP, coins, mastery, pass, challenges, PB | committed rewards |
| Results | **Level up** | level, unlocks | new level, unlocks |
| Results | **Promotion / demotion** | up, down | old/new rank |
| System | **Settings** | gameplay, camera, accessibility, audio, controls, graphics | Settings domain |
| System | **Tutorial / Beginner** | step prompts, graduation | tutorial steps |
| System | **Loading transition** | fresh match, join-in-progress, teleport | — |

## 3. Order of design work (TUNABLE)

1. Design system.
2. Match HUD (Keep) + touch control layout (gameplay depends on it).
3. Monster Select + Attack Select (with "???" teaser row).
4. Top 3 + Scoreboard + Reward breakdown.
5. Hub HUD + Current Game.
6. Everything else by launch-slice priority ([[PRODUCT_BLUEPRINT]] §16).

## 4. UI code boundary (LOCKED)

- Screens consume **view models** built from server data; they never read DataStores or compute rewards.
- UI actions send intent (e.g. `EquipAttack(attackId)`); the server validates and replies with the new state.
