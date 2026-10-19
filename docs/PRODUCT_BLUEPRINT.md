# SPOOKSIDE product blueprint

The canonical product direction for the full long-term game, set 2026-10-12. It supersedes older product assumptions listed in "Superseded assumptions" below. Back to [[00_HOME]].

The detailed system specs live in the architecture docs this page links to. This page states *what the game is*; those pages state *how the systems are shaped*. When a detail here and a detail there disagree, the more specific architecture doc wins and this page is corrected.

**Status tags.** Every rule below is one of:

- **LOCKED**: product rule. Changing it needs an explicit decision recorded in [[DECISION_LOG]].
- **TUNABLE**: a starting value or shape. Expected to change with testing; lives in config, never hardcoded.
- **FUTURE**: architected for now, built later.
- **UNRESOLVED**: an open product question. Code must not bake in an answer.

**Design big, launch small** still holds ([PROJECT_STATE.md](../PROJECT_STATE.md), "Production constraints"). This blueprint is the full game the architecture must support. The Early Access launch slice is a separate, smaller cut (see "Launch slice" below).

## 1. Identity (LOCKED)

- A **year-round spooky-cute multiplayer monster party game**. Halloween is a seasonal layer, never the identity.
- **Art:** Crooked & Candlelit ([art-bible.md](art/art-bible.md)). Premium painted collectible/vinyl monsters, a crooked storybook world, carved-light eyes, the Curl motif, plum/teal moonlit environments, warm lantern pools. Cute/creepy about 70/30.
- **Never:** gore, realistic horror, the generic Roblox or default-R15 look, Toolbox soup, generic low-poly asset packs, simulator UI clutter, excessive neon, particle spam.
- **Impact language:** Ink Snap. Strong silhouettes, dark plum separation, directional impact graphics, restrained camera/FOV punch, no repetitive white flash or strobing.
- **UI:** Midnight Paper & Ink. Figma is the source of truth for every production screen ([[FIGMA_UX_MAP]]).

## 2. Platforms (LOCKED)

PC, mobile and console are **first-class**. A system is not finished if it only works properly on mouse/keyboard or high-end PC. Full requirements: [[CROSS_PLATFORM_REQUIREMENTS]].

## 3. Player scale (LOCKED)

- The universal normal player ceiling is **16 players** per server: Main Hub, Beginner, every standard mode, Ranked and Customs.
- 16 is a ceiling, not a start requirement. Casual matches start below 16 (minimums are TUNABLE per mode).
- Old 6–8 player tuning is **not** final. Mechanics must work at 16; balance at 16 is tuned later from real tests.

## 4. Camera and controls (LOCKED)

- **Third person only.** No first-person gameplay, anywhere.
- Fortnite-like functional philosophy, authored for SPOOKSIDE: behind/above the character, camera-relative movement, wall handling, controlled zoom with no large tactical zoom advantage, camera-based aim where appropriate, equivalent fair visibility on every platform.
- **Universal inputs:** Move, Jump, Dash, Grab/Throw, Monster Attack. Nothing else is required to play.

## 5. Monsters (LOCKED roster shape)

| # | Monster | Name | Soft role | Starter attack |
|---|---|---|---|---|
| 1 | Werewolf | The Hunchback Hunter | Hunter / initiator | Pounce |
| 2 | Witch | The Hat That Walks | Controller / space-maker | Hex Gust |
| 3 | Ghost | The Taffy Phantom | Evasive thief / repositioner | Phase Glide |
| 4 | Skeleton | The Rattle Bruiser | Scramble brawler / defender | Rattle Apart |

- All four default skins are production-ready for this phase ([[MONSTERS]]).
- **The roster scales** to 8, 12, 20+ and future seasons. Nothing is architected around exactly four. Monsters are registered data in a MonsterCatalog ([[MONSTER_AND_ATTACK_EXPANSION]]).
- Selection UI visibly teases roster growth with locked "???" slots (silhouettes, glowing eyes, "Coming Soon").
- Roles are soft. No forced composition rules unless testing proves them necessary.

## 6. Attacks (LOCKED principles, TUNABLE content)

- Each monster starts with its signature attack. Future monsters can have **multiple unlockable attacks**.
- A player equips **one Monster Attack at a time**. The control stays one Monster Attack button.
- Attacks are **sidegrades**. No direct stronger paid upgrade, no premium-only competitive attacks, no Robux-only gameplay power.
- Unlock sources (FUTURE): Coins, Monster Mastery, challenges, events, gameplay progression. A likely pattern is a Mastery requirement plus a Coin unlock.
- Attack Trials (try before unlocking) must be architecturally possible.
- Equipping is **server validated**. Clients never claim ownership.

Details: [[MONSTER_AND_ATTACK_EXPANSION]].

## 7. Modes

| Mode | Format | Status |
|---|---|---|
| **Keep the Pumpkin** | Up to 16 FFA. Flagship. Timer-based: hold the pumpkin to earn points; when time runs out, the highest score wins (no score cap, 2026-10-14). | LOCKED core rules, TUNABLE numbers |
| **Capture the Pumpkin** | 8v8 team mode. Steal the enemy pumpkin, carry it home. | LOCKED direction, FUTURE build |
| **Pumpkin Hoard** | 16 players; 4 teams of 4 is the working format. Collect, bank, steal, raid. | FUTURE, format UNRESOLVED |
| Future modes | Plug into the shared mode framework | FUTURE |

Every mode reuses the shared systems (movement, monsters, attacks, Dash, Grab/Throw, pumpkin, hits, ragdoll, scoring primitives, match lifecycle, results). Details: [[MODES_AND_MATCH_FLOW]].

## 8. Places and flows

- **Beginner experience** for levels 1–4 (a "First Haunt" neighborhood, not a sterile tutorial box). Graduation at level 5 never transfers mid-match.
- **Main Hub**: a 16-player 3D social hub with the Current Game portal, Ranked Portal, Customs, Locker, Shop, Battle Pass, rewards, quests, Mastery, profile, leaderboards, party, settings and tutorial access.
- **Casual** fresh-match and join-in-progress flows, hosted inside the Hub server (no teleport; [[HUB_HOSTED_CASUAL]], 2026-10-14); **Ranked** reserved-server flow with no Ranked social hub; **Customs** by join code.

Details: [[PLACE_AND_MATCH_ARCHITECTURE]], [[MODES_AND_MATCH_FLOW]].

## 9. Ranked (LOCKED shape, TUNABLE numbers)

- Unlock: Level 10, tutorial complete and 10 Casual matches (LiveConfig ranked.minCasualMatches). No Robux shortcut. Ranked needs 4 real players.
- Ranked Keep the Pumpkin is **solo queue**. Team Ranked modes may allow parties.
- A hidden rating moves by a pairwise Elo-style update over final placement only (abandon = last; AFK cannot gain; normalized by lobby size). 5 placement matches, then the rank is derived from the rating.
- Unranked (5 placements), Bronze III, II, I, Silver, Gold, Platinum, Diamond (III to I each), Master, Nightmare, Spookside Legend (III is the entry division, I the top one; owner-locked 2026-10-18, names revised 2026-10-19).

Details: [[RANKED_SYSTEM]].

## 10. Progression and rewards (LOCKED principles)

- One versioned, migratable PlayerProfile. No per-monster hardcoded fields.
- **Reward matrix:** Casual and Ranked grant XP, Coins, Mastery, Battle Pass XP, Challenges and stats; only Ranked grants RP. **Custom grants nothing** and never feeds stats or leaderboards.
- Three stat ecosystems: **Career** (official Casual + Ranked), **Casual**, **Ranked**.
- Reward claims are idempotent and carry provenance.

Details: [[PLAYER_DATA_AND_PROGRESSION]].

## 11. Monetization (LOCKED)

- Cosmetic only. All monsters free. Battle Pass premium track is cosmetic/progression only.
- Premium (Roblox Premium) and RolaWorks Group rewards are cosmetic or modest Coins. **Never** an RP multiplier, stronger attack or Ranked advantage.
- **UNRESOLVED:** whether Coins can ever be bought with Robux. Until decided, every gameplay-affecting unlock (attacks) must also require a non-purchasable gate (Mastery or progression), so no attack can be bought outright.

## 12. Presentation (LOCKED pillar)

Each map gets a unique authored intro and outro. Top 3 podium, then the full scoreboard, then rewards. Mid-game joiners get a short personal transition, never the full cinematic. Details: [[PRESENTATION_ARCHITECTURE]].

## 13. Maps (LOCKED constraints)

- Every production map is a dense 16-player playground, never a giant empty field: center conflict, loops, alternate routes, verticality, landmarks, escape routes, spawn protection, sightline breaks, group-fight space.
- First production environment: **The Crooked Suburb at the Edge of the Woods**. One environment can expose different areas per mode.
- Maps are data plus authored geometry: see the map contract in [[MODES_AND_MATCH_FLOW]].

## 14. Server Authority (LOCKED)

The server owns possession, score, hits, drops, captures, results, XP, Coins, Mastery, Ranked contribution, RP, reward eligibility and stats. Clients send intent only. See [physics-authority.md](spikes/physics-authority.md) §4 and [[DECISION_LOG]].

## 15. Live operations (FUTURE, architected now)

- **Feature flags**: server-controlled switches for Ranked, modes, maps, monsters, attacks, rewards, events and queue behavior.
- **Analytics** event boundaries: tutorial completion, graduation, retention exits, queue duration, match completion, map/mode popularity, monster/attack picks and win rates, possession, Ranked distribution, RP changes, Battle Pass, reward claims, platform/device performance.
- **Performance tiers** HIGH / MEDIUM / LOW; decorative effects reduce first, gameplay readability never.
- **Accessibility**: reduced camera motion, camera shake, reduced flash, audio categories, UI scale, controller navigation, safe areas, readable team indicators, text for meaningful cues, haptics supplementary only.

Details: [[CROSS_PLATFORM_REQUIREMENTS]], [[PLAYER_DATA_AND_PROGRESSION]].

## 16. Launch slice (UNRESOLVED)

[PROJECT_STATE.md](../PROJECT_STATE.md) still records an aggressive Early Access target (October 18–21, 2026) with Keep the Pumpkin, one map and four monsters. Superseded (2026-10-19): the launch roster is ten monsters. The blueprint above is far larger than that slice. Which blueprint systems ship at Early Access (Hub, Beginner, Ranked, Battle Pass, Customs) and whether the date holds is an **open scope decision for the developer**. The architecture is built so that any subset can ship and the rest can follow without data migrations from chaos.

## Superseded assumptions

These older assumptions are replaced by this blueprint. The old text stays in its historical doc for context; this table is authoritative.

| Older assumption | Where it appeared | Now |
|---|---|---|
| 6–8 player matches; "at least 4 clients … 8 if the machine can handle it" | PROJECT_STATE Decision 4, greybox tuning | 16-player ceiling everywhere; tuning at 16 TBD |
| No hub; launch straight into a match | implicit in the greybox | 16-player Main Hub plus Beginner experience |
| One fixed ability per monster forever ("one Monster Ability") | PROJECT_STATE Decision 3 | One **equipped** attack from a growing per-monster set |
| Keep the Pumpkin is the only mode | EA launch slice | Mode framework: Keep, Capture, Hoard, future |
| "PC and mobile support" | EA launch priorities | PC, mobile and console all first-class |
| Maps for small player counts (120×120 greybox arena) | `greybox/shared/SimConfig.luau` | Dense 16-player playgrounds |
| "No ranked mode and no skill-based matchmaking at Early Access" | PROJECT_STATE Decision 2 | Ranked is part of the product; its launch timing is part of the UNRESOLVED launch slice |
| Score target 45 s, fuse 9 s | greybox | Fuse 9 s is a TUNABLE starting value only. Keep has **no score target** (removed 2026-10-14): the round runs to the timer and the highest score wins |
