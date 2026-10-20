# Main Hub UX

> Superseded (2026-10-19): the Hub is now a tabbed screen, PLAY, LOCKER, SHOP, MASTERY, PROFILE (Settings secondary), with no sidebar. There is no Gate, Wardrobe, Notice Board, Practice Pen or Ranked panel (no physical portal) as a physical destination: Ranked opens from the PLAY tab's Ranked mode card. Casual is same-server in the Hub. See [RUNTIME_UI_V1](../ui/runtime-validation/RUNTIME_UI_V1.md) and `src/shared/UX/HubViews.luau`. The destination list below is historical.

The Main Hub as a 16-player social 3D space and the HUD and menus layered on it, including the Current Game flow (fresh and join-in-progress), Customs, Party, Profile and stats, Leaderboards, Settings and Help. Back to [UX_SPEC_INDEX](UX_SPEC_INDEX.md). Runtime contract: [[HUB_AND_BEGINNER]] §2 (`query.hub`), [[MATCH_STAGING]] (staging pushes). Figma pages 03, 04, 17–20, 25 ([FIGMA_FILE_PLAN](FIGMA_FILE_PLAN.md)).

> **Updated 2026-10-14:** public Casual runs in the Hub server (no teleport). See [[HUB_HOSTED_CASUAL]]. §7's travel states are superseded for the Current Game.

## 1. Goals

1. **"What should I do next?" always has an answer on screen**, and the default answer is **PLAY** (the Current Game).
2. PLAY is reachable in **one input** from anywhere in the Hub, on every platform, without walking.
3. The Hub feels like a place full of monsters, not a wall of kiosks: few physical destinations, each worth walking to, each with a menu shortcut so walking is never required.
4. No arrival modals (two exceptions, §6), no badge spam, no monetization in the "what next" slot.

| Measure | Target (TELEMETRY) |
|---|---|
| Hub arrival → PLAY pressed, returning players | median ≤ 45 s |
| First Hub arrival after graduation → PLAY | median ≤ 30 s |
| Players who open ≥ 1 menu per Hub visit | tracked, no target (we want play, not menu time) |
| Next Up card tap-through | tracked per card type |

## 2. Spatial hierarchy (16-player 3D space)

Up to 16 players (LOCKED, [PRODUCT_BLUEPRINT](../PRODUCT_BLUEPRINT.md) §3). The Hub is a crooked town square at night across the lantern bridge from First Haunt. The final layout needs a Blender blockout and playtests ([EARLY_ACCESS_UX_QUESTIONS](EARLY_ACCESS_UX_QUESTIONS.md) Q-14); this section fixes the **hierarchy** the layout must express.

### 2.1 Destinations

| Tier | Destination (working name) | System | Physical? | Why |
|---|---|---|---|---|
| **Primary** | **The Gate** (Current Game) | Current Game | Yes, centre stage, brightest light in the Hub, visible from every spawn point | The default action. Its live board (mode, map, players, state) makes the Hub feel connected to matches. Walking in is a social signal ("they're going, I'm going") |
| Secondary | **Ranked panel (no physical portal)** (Ranked) | Ranked portal | Yes, off to one side, moon-silver lamps | Aspirational before Level 10 (players see others leave for Ranked); a plaque shows the unlock progress |
| Secondary | **Notice Board** | Customs (join code / create) and the season's news art | Yes, beside the Gate | Codes are social (friends gather); news as art replaces arrival popups |
| Secondary | **The Wardrobe** (Locker) | Locker, Monster Mastery | Yes: a crooked wardrobe with a full-length mirror showing the player's monster | Seeing your own monster in the mirror is the hook; a natural meeting spot |
| Secondary | **Practice Pen** | Practice dummies and a practice pumpkin, no rewards | Yes, fenced, opt-in | Warm-up and showing off attacks without griefing others |
| Ambient | **Hall of Haunts** | Leaderboard statues (top 3 weekly Casual wins; Ranked season top 3 when Ranked is live) | Yes, look-only; an interaction opens Leaderboards | Status and aspiration without UI |
| Ambient | Plaza, lantern steps, fountain | Social space: emotes, sitting, gathering | Yes | Where 16 players hang out |
| Menu-only | Battle Pass, Challenges, Rewards (Daily, Playtime, Premium, community group), Shop, Profile and stats, Leaderboards (full), Party, Settings, Help | n/a | No | Information-dense or personal; a 3D kiosk would only add walking. Shop may get a physical stall later (RECOMMENDATION: not at EA) |

**SPEC:** at most **five interactive physical destinations** (Gate, Ranked panel (no physical portal), Notice Board, Wardrobe, Practice Pen) plus look-only ambient pieces. Every physical destination opens **the same screen** as its HUD entry (one implementation, two doors). No reward chests in the world: claims live in menus so the plaza is not a farm route.

### 2.2 Layout concept (RECOMMENDATION, to blockout)

```
                         Hall of Haunts (statues)
        Ranked panel (no physical portal)                                Wardrobe (mirror)
                  \          ┌───────────────┐          /
                   \         │   THE GATE    │         /
     Practice Pen ──── plaza ─┤ live board    ├─ plaza ──── lantern steps
                             └───────────────┘
                     Notice Board        fountain
                              spawn crescent (16 points, facing the Gate)
                                      │
                               lantern bridge (to First Haunt, look-only)
```

- Every spawn faces the Gate. The camera's first frame on arrival frames the Gate (graduation: `GRAD-04`).
- The Gate is ≤ 6 s of walking from any spawn; secondary destinations ≤ 12 s.
- Lighting hierarchy (art bible): the Gate is the warmest, brightest pool; secondary destinations are softer pools; ambient areas moonlit. The pumpkin-orange objective colour is not used in the Hub's lighting (it belongs to matches).

### 2.3 Physical interaction (SPEC)

- Interactions use proximity prompts styled in Midnight Paper & Ink (custom prompt UI), triggered by the **Grab** binding (E / X-Square / tap the prompt). One prompt visible at a time (the nearest).
- Walking into the Gate starts the same request as pressing PLAY. A 1 s "step back to cancel" window prevents accidental joins from players walking through.
- Hub rules (RECOMMENDATION, FOLLOW-UP F-17): Move, Jump, Dash and emotes everywhere; no player-to-player knockback in the plaza; the Monster Attack button plays a harmless "show-off" version of the attack in the plaza and the real one in the Practice Pen (against dummies only).

## 3. HUD (`HUB-01`)

### 3.1 Elements

| Element | Content (from `query.hub`) | Always visible? |
|---|---|---|
| Profile chip | Monster portrait in banner frame, display name, level number in an XP ring | Yes |
| Coins chip | Coins balance (`profile.coins`) | Yes |
| **PLAY** (`Btn/HUDPlay`) | Label "PLAY"; status line above: mode · map · players/16 · state ("Starting 0:24", "In progress · 2:10 left") | Yes |
| "More ways to play" chip | Opens Play panel: Current Game, Ranked (with lock/progress), Customs | Yes (next to PLAY) |
| Next Up card | One recommendation (§5) | When it has something other than "Play" |
| Hub menu entries | Locker, Challenges, Pass, Rewards, Shop, Profile, Settings, Help | Desktop: left rail; phone/console: behind Menu |
| Party chip | Party member portraits + invite | Yes when in a party; "Invite" otherwise |
| Notification dots | One dot per menu entry that has something claimable or new | When applicable |
| Toast slot | One toast at a time | Transient |

### 3.2 Layout per platform (SPEC)

| Region | Desktop | Phone (landscape) | Console/TV |
|---|---|---|---|
| Top-left | Profile chip (below Roblox's top-bar inset) | Profile chip (after Roblox's buttons, inside safe area) | Profile chip inside title-safe |
| Top-right | Coins chip, Party chip | Coins chip, **Menu** button (`Nav/PocketBook`) | Coins chip, Party chip |
| Left edge | `Nav/HubRail` (vertical card stack) | Thumbstick zone (empty UI) | None (menu opens as `Nav/TabBar` overlay) |
| Bottom-right | PLAY + status line + "More ways to play"; Next Up card to the left of PLAY | PLAY (≥ 72 pt) above-left of Jump; Next Up as a one-line chip above PLAY | PLAY with Y glyph; Next Up above it |
| Bottom-left | Party panel (expanded when in a party) | None (party inside Menu) | Party chip with View-button hint |
| Bottom-centre | Toasts | Toasts move to top-centre (thumbs) | Toasts |

Console menu binding (RECOMMENDATION, **verify on device**): the Hub menu toggles on the View/Back (Select) button with the engine's automatic UI selection disabled so our focus system owns navigation; Menu/Start stays Roblox's own menu. Y is a PLAY shortcut in the Hub only (Monster Attack is not needed there). D-pad remains free.

### 3.3 HUD rules (SPEC)

- PLAY is never covered, disabled without a visible reason, or moved.
- The HUD never shows more than one pulsing element ([MIDNIGHT_PAPER_AND_INK](MIDNIGHT_PAPER_AND_INK.md) §12.1).
- Dots, not counts, on the HUD. Counts appear inside the opened screen.
- The HUD hides (fades to 10%) while the player is in an open menu, and fully while a sequence plays (graduation, season intro).

## 4. Information architecture

### 4.1 Hub menu sections (order is SPEC)

| # | Section | Contains | Spec |
|---|---|---|---|
| 1 | **Play** | Current Game, Ranked, Customs | §7, [RANKED_UX](RANKED_UX.md), §8 |
| 2 | **Locker** | Monsters (Monster + Attack + Skin), Mastery, cosmetics categories | [LOCKER_AND_MASTERY_UX](LOCKER_AND_MASTERY_UX.md) |
| 3 | **Challenges** | Daily, Weekly | [REWARDS_UX](REWARDS_UX.md) §4 |
| 4 | **Pass** | Battle Pass | [REWARDS_UX](REWARDS_UX.md) §5 |
| 5 | **Rewards** | Daily, Playtime, Perks (Premium, community group) | [REWARDS_UX](REWARDS_UX.md) §2–3, §6–7 |
| 6 | **Shop** | Cosmetics (Coins; Robux storefront FUTURE) | §14 |
| 7 | **Profile** | Profile card, Career / Casual / Ranked stats, history, Leaderboards | §10 |
| 8 | **Settings** | §11 | |
| 9 | **Help** | Controls, how to play, report a player | §12 |

Party lives on the HUD (chip/panel), not as a menu section, because it must be reachable while browsing anything.

### 4.2 Entry points (SPEC)

| System | HUD | Physical | Post-match | Next Up / dot |
|---|---|---|---|---|
| Current Game | PLAY | The Gate | Play again | Default Next Up |
| Ranked | More ways to play | Ranked panel (no physical portal) | Ranked results (Play again) | "Ranked is open" (once) |
| Customs | More ways to play | Notice Board | n/a | n/a |
| Locker / Mastery | Menu | Wardrobe | Mastery level up → "See Mastery" | "New attack ready" |
| Challenges | Menu | n/a | Challenge progress lines | Dot when claimable |
| Battle Pass | Menu | n/a | Pass XP line | Dot when a tier is claimable |
| Daily / Playtime / Perks | Menu → Rewards | n/a | Playtime milestone claim | Dot when claimable |
| Leaderboards | Menu → Profile | Hall of Haunts | n/a | n/a |

## 5. "What next": the Next Up card (SPEC)

One card, one recommendation, chosen by priority from server data. It sits beside PLAY and never replaces it.

| Priority | Condition (server view model) | Card | Action |
|---|---|---|---|
| 1 | First Hub visit after graduation (`GRAD-05`) | `Play your first Spookside match` | PLAY |
| 2 | The player's previous Casual match still accepts them (Casual rejoin preference; FOLLOW-UP F-21 exposes it) | `Rejoin your game · 1:30 left` | PLAY (the join already prefers that match) |
| 3 | Ranked eligibility just turned true (first time, seen-flag F-03) | `Ranked is open` | Ranked panel |
| 4 | Anything claimable: Daily, a reached Playtime milestone, a completed challenge, a Pass tier, a Mastery reward | `3 rewards ready` (count of distinct items) | Opens the screen with the most valuable claim first: Challenges → Pass → Rewards |
| 5 | A challenge ≥ 75% complete | `1 more Top 3 for a challenge` | PLAY |
| 6 | An attack is eligible (Mastery met) and affordable but not unlocked | `New attack ready for your Witch` | Locker → that monster's attacks |
| 7 | Otherwise | Hidden (PLAY's status line is enough) | n/a |

Rules: dismissing a card hides that item for the session; the card never opens anything by itself; **Next Up never shows Shop items, Premium, Robux offers or the Battle Pass purchase.**

## 6. Hub arrival

**SPEC:** arrivals never open a modal, except the graduation sequence (once per account, [FTUE_AND_BEGINNER](FTUE_AND_BEGINNER.md) §7) and the season intro (once per season, `HUB-12`).

| ID | Entry | Player sees | Interaction | Exit | Failure | Platforms |
|---|---|---|---|---|---|---|
| `HUB-10` Normal arrival | Router → Hub, profile ready, graduated | Loading ink wipe out; spawn facing the Gate; HUD deals in (≤ 400 ms); Next Up | Free | n/a | n/a | n/a |
| `HUB-11` Back from a match | `hub.return` or the automatic post-match return | Same as `HUB-10`, spawn near the Gate; no rewards recap (results already showed it). After a Hub-hosted Casual round this is a same-server return to SOCIAL behind the "Back to the Hub…" card, not an arrival ([[HUB_HOSTED_CASUAL]] §7) | Free | n/a | n/a | n/a |
| `HUB-12` New season | First arrival after a new Battle Pass season starts (seen-flag F-03) | Season card: season art, name, `See the Pass` (primary) / `Later` | Either | Closes | Pass flag off: card not shown | One modal, B closes |
| `HUB-13` Graduation | Graduation pending | [FTUE_AND_BEGINNER](FTUE_AND_BEGINNER.md) §7 | | | | |
| `HUB-14` After a failed teleport | Return after `TELEPORT_FAILED` (Ranked or Custom; public Casual never teleports) | Banner `Couldn't reach that game. You're back in the Hub.` (6 s) | PLAY again | n/a | n/a | n/a |
| `HUB-15` Profile still loading | `query.hub` → `PROFILE_NOT_READY` | HUD skeleton; profile chip shows blinking eyes; PLAY disabled with `Loading your stuff…`; walking allowed | n/a | Profile ready → `HUB-10` HUD | Not ready after 30 s → `ERR-02` | n/a |
| `HUB-16` Read-only profile | Profile loaded read-only | Banner `Your progress can't save right now. You can still play.`; claim buttons disabled with that reason; Ranked locked (`readOnlyProfile`) | Play Casual | n/a | n/a | n/a |
| `HUB-17` Followed a party | Arrival with a party | Party chip expands for 3 s showing the members here | n/a | n/a | A member failed to travel → toast `Sam didn't make it. Re-invite?` | n/a |
| `HUB-18` First-visit pointer | The first Hub visit after the graduation welcome (`arrival.hubPointer.show`; Hub servers only; never for read-only profiles) | A small paper card with a candle ring round the thing it means, three steps: PLAY (`Press PLAY at the Gate to join the next round.`), Locker and Shop, Rewards (`Daily and playtime rewards wait here. A glowing dot means one is ready.`). Never a modal, never over the HUD | **Next** / **Got it**, **Skip** (B on a controller); PLAY, the tabs and seals stay live | Done or skipped → `hub.pointerSeen` records `Onboarding.HubPointerVersionSeen` = 1 once. Hidden (not finished) while a book, the shop or Settings is open or in a round | Players who had already graduated when this shipped were marked seen by profile migration 8 and never get it | Touch: standard 44 px buttons; controller: focus on Next, back to PLAY at the end |

## 7. Current Game

> **Stale (2026-10-14):** public Casual no longer travels. PLAY joins this Hub server's own round; see [[HUB_HOSTED_CASUAL]]. The board now reads `CurrentGame.View` (`action`, `reason`, `admission`) instead of `kind`/`stale`; there is no `CG-11` travel, `LD-02` card, `CG-12` arriving, "Finding another…" re-selection or other server: a closing, full or ending round queues the player for the next one (`ROUND_CLOSING`, `ROUND_FULL`, `ROUND_ENDING`, `JOIN_CLOSED`), and party size no longer blocks PLAY. Social → match uses the "Through the Gate…" transition card. Loadout, Ready, lock, intro, join-in-progress (quick loadout, safe spawn, overlay) and the 99 s cut-off still apply. The travel and teleport states below apply only to Ranked and Custom.

### 7.1 Portal states (the Gate board and PLAY's status line)

From `query.hub.currentGame` (`kind`, mode, map, phase, players/capacity, `liveEndsAt`, `stale`). The board in the world and the HUD status line show the same state.

| ID | Entry (`kind` / phase) | Player sees | PLAY does | Notes |
|---|---|---|---|---|
| `CG-01` Gathering | `lobby`, `Waiting` | `Starting soon · 6/16` + mode/map art | Joins (fresh flow) | |
| `CG-02` Loadout running | `lobby`, `Loadout` (deadline) | `Starting in 0:14 · 11/16` | Joins (fresh flow; the player picks with the remaining timer) | If < 5 s remain, show `Starting now` |
| `CG-03` In progress, joinable | `inProgress` | `In progress · 2:10 left · 12/16` and `Join now` | Joins (join-in-progress, §7.3) | |
| `CG-04` Ending soon | `inProgress` within the join cut-off, or `Ending`+ | `Ending soon · next game next` | Joins whatever the server selects (another joinable match or a new one) | Never tells the player to wait |
| `CG-05` Full | Selected match full for the player/party | `Full · PLAY finds another` | Server selects another or creates | |
| `CG-06` New game | `newGame` | `New game · be first in` | Creates/joins a fresh match | |
| `CG-07` Unavailable | `unavailable` | `Matches are resting. Back soon.`; PLAY disabled with that reason | n/a | E.g. no live map or the mode is flagged off |
| `CG-08` Stale | `stale` true | Board shows the last state with a small `Updating…` | PLAY works (the join re-checks atomically) | |
| `CG-09` Party doesn't fit | Room < party size | `Not enough room for your party · PLAY finds another` | Server selects | |

### 7.2 Fresh match flow

```
Hub: PLAY ─▶ CG-10 joining ─▶ CG-11 travel (LD-02) ─▶ Match: arriving ─▶ LS-01 Monster + Attack Select (timer, Ready)
     ─▶ LS-05 locked ─▶ loading transition ─▶ map intro (MapIntro) ─▶ countdown ─▶ GO ─▶ match
```

| ID | Entry | Player sees | Interaction | Exit | Failure | Platforms |
|---|---|---|---|---|---|---|
| `CG-10` Joining | PLAY pressed (or walked into the Gate past the 1 s cancel window) | PLAY becomes `Joining…` with the blinking-eyes mark; the rest of the HUD stays usable | None (no cancel once sent) | `casual.join` ok → `CG-11` | Codes → §7.5 | n/a |
| `CG-11` Travel | Teleport started (staging `teleporting`) | `LD-02` match travel card: map art, mode name, map name, one rotating tip line from the mode | None | Arrival on the Match server | `TELEPORT_FAILED` → back in Hub (`HUB-14`) | Same everywhere |
| `CG-12` Arriving | Staging `arriving` | Loading card continues; for Casual, no roster count | None | Staging `loadoutSelect` → `LS-01` | n/a | n/a |
| `LS-01` Monster + Attack Select | Staging `loadoutSelect` | [LOCKER_AND_MASTERY_UX](LOCKER_AND_MASTERY_UX.md) §2, plus the timer (server `PhaseEndsAt`) and `8/12 ready` | Pick, **Ready** | All ready → timer drops to a short grace (needs FOLLOW-UP F-06) or timer expiry | Timer expires: the server locks the last valid pick or the safe default (LOCKED); the player sees `LS-05` with what was locked | n/a |
| `LS-05` Locked | Staging `locked` | The chosen monster card stamps `Locked in!`; others' picks appear as small portraits | None | Staging `transition` | n/a | n/a |
| `CG-13` Transition | Staging `transition` | Loading transition → the map's authored intro ([PRESENTATION_ARCHITECTURE](../architecture/PRESENTATION_ARCHITECTURE.md) §3) → 3-2-1 → GO | Intro is not skippable (it is shared and short, ≤ 8 s; Reduced Camera Motion uses cuts) | `playing` | Late loader joins the intro part-way (implemented) | n/a |

Timers are server deadlines; values (Loadout 20 s, Intro 8 s, Countdown 3 s) are TUNABLE in `MatchLifecycle` and are never hardcoded in UI.

### 7.3 Join-in-progress flow (Casual only)

```
Hub: PLAY on CG-03 ─▶ CG-10 ─▶ CG-11 travel ─▶ Match: JIP-01 quick loadout (8 s)
     ─▶ JIP-02 safe spawn ─▶ JIP-03 personal "match in progress" overlay ─▶ playing
```

No shared intro or countdown is replayed and current players are never interrupted (LOCKED, [PRESENTATION_ARCHITECTURE](../architecture/PRESENTATION_ARCHITECTURE.md) §3).

| ID | Entry | Player sees | Interaction | Exit | Failure | Platforms |
|---|---|---|---|---|---|---|
| `JIP-01` Quick loadout | Staging `quickLoadout` (first 8 s after arrival, TUNABLE) | Compact card over a light scrim of the live match: the saved monster's portrait, **Jump in as Werewolf** (primary), **Change** (secondary) opening the compact picker (monster rail + attack strip only) | Confirm or change once | Confirm or 8 s → spawn with the choice (or the saved loadout) | Choice invalid → saved loadout or safe default (LOCKED) | Phone: both buttons in the right thumb zone; console: A / X |
| `JIP-02` Safe spawn | Spawned by `SpawnResolver.pickSafe` | Ink wipe straight to the gameplay camera behind the player; a faint candle shimmer on the player during spawn protection (TUNABLE) | Play | Protection ends | n/a | Reduced Flash: shimmer is a static outline |
| `JIP-03` Match-in-progress overlay | First 3 s after spawn | Top banner: map name, mode, `Match in progress · 2:10 left`, and the leader's score `Leader 31` (no target: Keep is timer-based since 2026-10-14) | None | Fades after 3 s | n/a | Phone: compact one-line banner under the score bar |

Edge: the Hub stops offering a Live match 99 s before it ends (the 84 s participation floor plus a 15 s travel margin, `CasualMatchRegistry.joinCutoffSeconds`). If the match passes the floor or ends while the player travels, the Match server refuses them (`MatchAdmission`, `joinCutoff`) and they return to the Hub with `That game just ended. PLAY for the next one.` (`ERR-08`).

### 7.4 Parties and the Current Game

| Case | Behaviour |
|---|---|
| Leader presses PLAY | Whole party travels together (one teleport). Members see a toast `Your party is heading into a game` and the travel card. RECOMMENDATION: a 3 s heads-up with **Leave party** before travel (FOLLOW-UP F-20) |
| Member presses PLAY | `PARTY_NOT_LEADER` → `Your party leader starts games.` with **Leave party** as the secondary action |
| Party bigger than the room | Server selects another match (`CG-09`) |
| Party member busy (in a menu purchase, travelling) | `PARTY_BUSY` → `Someone in your party is busy. Try again in a moment.` |

### 7.5 Join failures

| Code | Player copy | Then |
|---|---|---|
| `MATCH_FULL` | `That game just filled up. Finding another…` | Auto-retry once (the server re-selects); second failure → toast and PLAY re-enabled |
| `MATCH_ENDING` / `MATCH_NOT_JOINABLE` | `That game is wrapping up. Finding another…` | Same |
| `MATCH_UNAVAILABLE` | `Matches are resting. Back soon.` | `CG-07` |
| `TELEPORT_IN_PROGRESS` | (none; PLAY already shows `Joining…`) | n/a |
| `TELEPORT_FAILED` | `Couldn't reach that game. Try again?` | PLAY re-enabled |
| `PROFILE_NOT_READY` | `Loading your stuff…` | PLAY disabled until ready |
| `RATE_LIMITED` | `One sec…` | Button locks 2 s |
| `SERVICE_UNAVAILABLE` / `INTERNAL` | `Something went bump. Try again.` | PLAY re-enabled |

Full catalogue: [ERROR_STATES_UX](ERROR_STATES_UX.md).

## 8. Customs

Custom games are for friends, creators and practice. **They grant no official progression of any kind** (LOCKED, [PLAYER_DATA_AND_PROGRESSION](../architecture/PLAYER_DATA_AND_PROGRESSION.md) §7), and the UI says so wherever a player might expect rewards.

| ID | Entry | Player sees | Interaction | Exit | Failure | Platforms |
|---|---|---|---|---|---|---|
| `CU-01` Customs panel | Play panel → Customs, or the Notice Board | Two big choices: **Join with a code**, **Create a game**; "Your game" card if the player hosts one; **Follow party** if the party leader is in a Custom (`partyFollow`) | Pick | → `CU-02` / `CU-03` | Customs flag off → `FEATURE_DISABLED`: `Custom games are resting.` | n/a |
| `CU-02` Join code | Join with a code | Seven large character boxes in the `KTP-7XQ4` pattern (dash optional, unambiguous alphabet), paste on desktop, on-screen keyboard on phone/console; **Join**; **Spectate** appears when the game is full and allows spectators | Type, Join | → travel | `CUSTOM_*` codes ([ERROR_STATES_UX](ERROR_STATES_UX.md) `ERR-24`) inline under the boxes | Console: the system keyboard opens on focus; D-pad moves between boxes |
| `CU-03` Create | Create a game | Step cards: Mode → Map → Options (steppers and toggles only: players 2–16, round time, score target, Lit Fuse, abilities, spectators, join-in-progress; Keep is timer-based, so a Keep score target is not applied) → Privacy → **Create**. Banner at the top: `Custom games don't count for XP, Coins, challenges or stats.` | Steppers, toggles | `custom.create` ok → travel to the Custom lobby | `CUSTOM_CONFIG_INVALID` → the offending field highlighted with the server reason; `CUSTOM_HOST_LIMIT` → `You're already hosting a game.` with **Go to it** | No free-text numbers anywhere (console) |
| `CU-04` Custom lobby | In the Custom's Match server before start | The code shown large (`display-l`) with **Copy** (desktop) and a "share it with friends" hint; player list with the host's crown; host: **Start**, **Options**; everyone: the no-progress banner | Host starts | Match flow (Custom loadout, intro) | Host leaves → host passes to the longest member (if supported) or the lobby closes with `The host left.` | Code readable at TV distance |
| `CU-05` Custom results | Custom match ends | Top 3 and scoreboard as normal; Rewards step replaced by the panel `Custom games don't award progress` ([POST_MATCH_UX](POST_MATCH_UX.md) §5.3) | **Back to lobby** / **Back to Hub** | n/a | n/a | n/a |

## 9. Party

Party size up to 4 (TUNABLE, `party.maxSize`). Parties live on the Hub server; cross-server invites are FUTURE.

| ID | Entry | Player sees | Interaction | Exit | Failure | Platforms |
|---|---|---|---|---|---|---|
| `PA-01` Party panel | Party chip | Members with portraits, leader crown, empty slots as dotted cards with **Invite**; pending invites with an expiry ring | Invite, Leave; leader: Transfer, Kick | Close | n/a | Phone: inside Menu; console: View-button menu → Party tab |
| `PA-02` Invite picker | Invite | Players in this Hub (portrait, name, level), friends first | Select → invite | Sent: the card shows "Invited" with a 60 s ring | `PARTY_TARGET_UNAVAILABLE` → `They're not in this Hub.`; `PARTY_FULL`, `PARTY_INVITE_DUPLICATE`, `PARTY_ALREADY_IN_PARTY` inline | n/a |
| `PA-03` Invite received | Push `partyInvite` | Non-modal toast with the inviter's portrait: `Sam invited you to a party` · **Join** · **No thanks**, 60 s ring | Accept / decline | n/a | `PARTY_INVITE_EXPIRED` → `That invite expired.` | Console: toast shows A/B glyphs; it does not steal focus from an open menu (accept via the Party tab) |
| `PA-04` Party changes | Push `party` | Toasts: `Sam joined`, `Sam left`, `You're the leader now` | n/a | n/a | n/a | n/a |
| `PA-05` Party and Ranked | Leader or member opens Ranked | `Ranked is solo. Leave your party to queue.` with **Leave party** (Keep the Pumpkin Ranked is solo, LOCKED) | n/a | n/a | n/a | n/a |

## 10. Profile, stats and leaderboards

| ID | Entry | Player sees | Interaction | Exit | Failure | Platforms |
|---|---|---|---|---|---|---|
| `PF-01` Profile | Profile chip or Menu → Profile | Profile card (monster portrait in the equipped banner, title, level, badges), then tabs **Career · Casual · Ranked · Monsters · History** | Tabs (LB/RB) | Back | `query.profile` fails → skeleton then `ERR-21` | n/a |
| `PF-02` Stats tab | A stats tab | 6 headline stats as stamped tiles (matches, wins, Top 3, pumpkin time shown as hours, steals, bursts) and per-monster/per-mode tables. Ranked tab adds the rank crest, rating, peak rank and season. Zero state: `Your story starts with your first match.` | Scroll | n/a | n/a | Tables collapse to cards on phone |
| `PF-03` History | History tab | Last 20 official matches: date, mode/map, monster, placement, score, rating delta (Ranked) | Select a row → result summary | n/a | Empty: zero state | n/a |
| `PF-04` Another player's profile | Select a player on a scoreboard, in the party picker, or via a Hub proximity "Inspect" | Public card (no private data), **Invite to party**, **Report** | n/a | n/a | Report → `HLP-04` | n/a |
| `LB-01` Leaderboards | Profile → Leaderboards, or the Hall of Haunts | Ecosystem tabs **Casual · Ranked**; board picker (wins, Top 3, pumpkin time …); window (Daily, Weekly, All-time; Ranked: this season); scope **Global / Friends**. Own row pinned at the bottom when off-screen | Change board/window/scope, page | n/a | Empty board: `Nobody's here yet. Be first.`; `SERVICE_UNAVAILABLE` → `Leaderboards are taking a nap.` | Virtualized list; console LT/RT pages |

Career, Casual and Ranked numbers are never mixed in one view; Custom matches never appear anywhere here (LOCKED).

## 11. Settings (`ST-*`)

Tabs: **Gameplay · Camera · Accessibility · Audio · Controls · Graphics**. Changes apply immediately with a live preview where it matters (UI Scale, button size); **Reset tab to defaults** at the bottom of each tab. Saved through the settings remote and sanitized on the server (`ControlSettings.sanitize`).

| Tab | Options (existing `ControlSettings` keys unless marked) |
|---|---|
| Gameplay | Tips on/off (new key, FOLLOW-UP F-04), compact results (new key, F-04) |
| Camera | Mouse / gamepad / touch sensitivity, gamepad deadzone, invert Y, zoom preference, Reduced Camera Motion, Camera Shake (0–100%) |
| Accessibility | Reduced Flash, UI Scale (80–140%, live preview), Subtitles / cue text, Mobile button size (Small / Default / Large), Haptics |
| Audio | Master, Music, SFX; Voice/UI and Ambience are in the LOCKED category list ([CROSS_PLATFORM_REQUIREMENTS](../architecture/CROSS_PLATFORM_REQUIREMENTS.md) §7) but not yet in `ControlSettings` (discrepancy D-15, FOLLOW-UP F-04) |
| Controls | Binding display per input (Move, Jump, Dash, Grab/Throw, Monster Attack); rebinding is FUTURE |
| Graphics | Quality tier display (Auto / High / Medium / Low) once tiers exist (FUTURE) |

Settings must also be reachable in matches (pause-free overlay) and in First Haunt. Whether the settings remote is served on Hub and Beginner places needs checking (FOLLOW-UP F-16).

## 12. Help (`HLP-*`)

| ID | Content |
|---|---|
| `HLP-01` Controls card | Illustrated layout for the active input (keyboard, gamepad, touch) with the five actions and their glyphs |
| `HLP-02` How to play | Three picture cards for the current mode: "Hold it to score" · "Hits and heat" · "Snatch it" (≤ 12 words each) |
| `HLP-03` Replay practice | FUTURE: solo non-rewarding Yard replay from the Hub ([PLACE_AND_MATCH_ARCHITECTURE](../architecture/PLACE_AND_MATCH_ARCHITECTURE.md) §2) |
| `HLP-04` Report a player | Pick a player you've seen, a category (cheating, harassment, inappropriate, griefing, teaming, other), optional note ≤ 200 characters; the same thank-you message for every outcome (the server reveals nothing, `REPORT_INVALID`) |
| `HLP-05` Community | RolaWorks group info and the community reward ([REWARDS_UX](REWARDS_UX.md) §7) |

## 13. Notifications policy (SPEC)

| Kind | Where | Max |
|---|---|---|
| Something claimable | A dot on the menu entry; the Next Up card | 1 dot per entry |
| Social (invites, party changes) | Toast | 1 visible, 3 queued |
| Errors from an action | Inline at the action; toast only if the screen closed | n/a |
| System (read-only, maintenance soon) | Banner at the top of the HUD | 1 |
| Arrival | Nothing, except §6's two exceptions | n/a |

## 14. Shop (summary)

Cosmetic only (LOCKED). Coins and Robux prices are separate models; whether Coins can be bought with Robux is UNRESOLVED ([PRODUCT_BLUEPRINT](../PRODUCT_BLUEPRINT.md) §11), so the Shop shows Coin items only until that is decided. Items show source and price openly; no countdown pressure timers, no "only 2 left" scarcity. No attack, stat or Ranked item can exist in the Shop. Layout follows the Locker's category tabs ([LOCKER_AND_MASTERY_UX](LOCKER_AND_MASTERY_UX.md) §4) with a Featured row. Purchase-processing states: [ERROR_STATES_UX](ERROR_STATES_UX.md) `ERR-16`.
