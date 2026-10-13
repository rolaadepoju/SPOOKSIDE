# Locker, Monster + Attack Select and Monster Mastery

How players choose a monster, its one equipped attack and its look, how they manage cosmetics, and how per-monster Mastery is presented. Back to [UX_SPEC_INDEX](UX_SPEC_INDEX.md). Data and rules: [MONSTER_AND_ATTACK_EXPANSION](../architecture/MONSTER_AND_ATTACK_EXPANSION.md), [[ECONOMY]] §6–7, [PLATFORM_AND_META_SERVICES](../architecture/PLATFORM_AND_META_SERVICES.md) §14. Figma pages 05, 08, 12 ([FIGMA_FILE_PLAN](FIGMA_FILE_PLAN.md)).

## 1. Rules this design obeys (LOCKED)

| Rule | Source |
|---|---|
| A player equips **one** Monster Attack at a time; the control stays one button. | [PRODUCT_BLUEPRINT](../PRODUCT_BLUEPRINT.md) §6 |
| Attacks are sidegrades. No paid, Premium-only or Robux attack; no stronger paid upgrade. | same, §6 and §11 |
| Earned attacks need a Monster Mastery level **and** a Coin price; no Robux, Premium, group or promo path. | [DECISION_LOG](../decisions/DECISION_LOG.md) "Attack unlocks are Mastery plus Coins" |
| Starter attacks are free and owned by everyone. | [MONSTER_AND_ATTACK_EXPANSION](../architecture/MONSTER_AND_ATTACK_EXPANSION.md) §3 |
| Mastery rewards attachment, never stats. | [[ECONOMY]] §6 |
| The roster is data (`MonsterCatalog`); "Coming Soon" teasers are catalog entries, focusable but not selectable. | [MONSTER_AND_ATTACK_EXPANSION](../architecture/MONSTER_AND_ATTACK_EXPANSION.md) §2, [SCREEN_STATE_CONTRACTS](SCREEN_STATE_CONTRACTS.md) |
| Equip is server-validated; an invalid request falls back to the last valid loadout, then the safe default. | [MONSTER_AND_ATTACK_EXPANSION](../architecture/MONSTER_AND_ATTACK_EXPANSION.md) §5 |
| No stat comparison that implies a paid upgrade. | [SCREEN_STATE_CONTRACTS](SCREEN_STATE_CONTRACTS.md) |
| All monsters are free. | [PRODUCT_BLUEPRINT](../PRODUCT_BLUEPRINT.md) §11 |

## 2. Monster + Attack Select (`LS-*`)

### 2.1 Contexts (one component, five variants)

| Variant | Where | Timer | Shows |
|---|---|---|---|
| **Match loadout** | Match server, staging `loadoutSelect` (Casual, Custom) | Yes (server deadline) | Full picker + Ready + ready count |
| **Ranked loadout** | Ranked match server | Yes | Full picker, Ranked theme ([RANKED_UX](RANKED_UX.md) §5) |
| **Quick loadout** | Join-in-progress, staging `quickLoadout` | 8 s | Compact: saved pick + **Jump in** + **Change** ([HUB_UX](HUB_UX.md) §7.3) |
| **Locker** | Hub, Menu → Locker → Monsters | No | Full picker + Mastery and cosmetics tabs + unlock actions |
| **First pick** | The Yard, `FTUE-02` | No | Live monsters only, no teasers, no attack strip ([FTUE_AND_BEGINNER](FTUE_AND_BEGINNER.md) §4.0) |

### 2.2 Layout

```
Desktop / Console (16:9)
┌──────────────────────────────────────────────────────────────────────────┐
│ Choose your monster                                   ⏱ 0:14   8/12 ready │
│                                                                          │
│   HERO STAGE (3D monster, selected skin, idle → select pose)             │
│   Name · The Hunchback Hunter · "Hunts down carriers"                    │
│   Mastery ▮▮▮▯▯▯▯▯▯▯ 3                                                    │
│                                     ATTACK STRIP                          │
│   skin ○ ● ○                        [Pounce ✓ Equipped] [??? ] [locked]   │
│                                                                          │
│ MONSTER RAIL  [W] [Wi] [G] [S] [???] [???] [???] [???]   ◂ ▸            │
│                                                        [ READY ]  (A)    │
└──────────────────────────────────────────────────────────────────────────┘

Phone (landscape)
┌───────────────────────────────────────────────┐
│ ⏱ 0:14                         8/12 ready     │
│  HERO (left 55%)         │ ATTACKS (right col)│
│  name · title            │ [Pounce ✓]         │
│                          │ [locked]           │
│ RAIL (swipe) [W][Wi][G][S][?]   [ READY ]     │
└───────────────────────────────────────────────┘
```

- The **hero stage** is the only live 3D render. Rail cards are painted 2D portraits so the picker costs the same with 4 or 40 monsters.
- Hero preview approach (RECOMMENDATION, verify in Studio): in the Hub Locker, render the monster in an in-world lit "dressing room" pocket behind the Wardrobe so the painted-vinyl look keeps the Crooked & Candlelit lighting; in matches, use a `ViewportFrame` with an authored three-light preset (moon key, candle fill, rim), and check that `SurfaceAppearance` and the carved-eye emissive read correctly there before committing.

### 2.3 Monster rail at 4, 8, 12 and 20+ monsters (SPEC)

| Live monsters | Desktop / TV | Phone | Console | Extras |
|---|---|---|---|---|
| **4** (now) | One row: 4 live + "???" teasers (the catalog currently has four) | Rail scrolls (≈ 4.5 cards visible) | D-pad left/right | Teasers last |
| **8** | One row, teasers reduced to 2 (teaser count is TUNABLE catalog data) | Rail scrolls with page dots | LB/RB jump 4 cards | n/a |
| **12** | Rail scrolls; page dots | Same | Same | **All monsters** button (Y / tap) opens a grid view |
| **20+** | Grid view becomes the default in the Locker; the match loadout keeps the rail (time pressure) with the current and last-played monster at the start of the viewport (not reordered, just scrolled to) | Same | Same | Role filter chips in the grid (from the catalog's soft `role`); search only past 40 |

Order is the catalog `order`, always (muscle memory). Markers show "current pick" and "last played"; favourites/pinning is FUTURE (needs a profile field).

### 2.4 Attack cards

The strip lists the focused monster's attacks in catalog order (starter first). One is equipped. Attack cards carry **no numbers and no rarity** (§1); they show the description from `AttackCatalog` and two qualitative tags (e.g. carrier rule: "Keeps the pumpkin" / "Drops the pumpkin" / "Carrier version"; a second tag such as "Heavy hit" or "Ignores light hits" needs display data: FOLLOW-UP F-22).

| State | Look | Interaction | Server truth |
|---|---|---|---|
| **Equipped** | Stamp "Equipped", carved corner notch | n/a | `Loadout` / current request |
| **Owned** | Normal card | Select → equips for this loadout (match) or saves (Locker, FOLLOW-UP F-07) | Starter or `Inventory.Attacks` |
| **Locked: Mastery not reached** | Card visible, lock seal, `Werewolf Mastery 4` with a mini candle bar `3 / 4`, and the Coin price shown dim | Focusable; in the Locker opens the Mastery track at that level | `AttackUnlocks.requirement` |
| **Locked: Mastery reached, Coins needed** | Lock seal opens halfway (shape change); `Unlock · 2,000 Coins` | Locker: **Unlock** (§3). Match loadout: `Unlock it in the Hub Locker` (no unlocking against a timer) | same |
| **Locked: not enough Coins** | As above, price in `bone-300` with `You have 1,240` | Locker: Unlock disabled with that reason | same |
| **Trial** (FUTURE, EXPERIMENTAL) | Ribbon `Trial · 2 matches left` | Equip like owned | server trial state |
| **Coming soon** | "???" attack card with a silhouette icon | Focusable, not selectable: `New attacks are on the way.` | No catalog entry yet; shown when a monster's Mastery eligibility level has no attack to point at (launch state) |
| **Unavailable** (flagged off) | Dashed border, `Resting for now` | Not selectable | `status`/`featureFlag` |

### 2.5 Skins

A row of skin chips under the hero, shown only when the monster has more than one owned skin or known locked skins. Locked skins show their source ("Mastery 6", "Battle Pass tier 30", "Shop") and never a Robux price in the match loadout. At launch only default skins exist (SkinCatalog), so the row is hidden.

### 2.6 Picker states

| ID | Entry | Player sees | Interaction | Exit | Failure | Platforms |
|---|---|---|---|---|---|---|
| `LS-01` Picking | Staging `loadoutSelect` | §2.2; initial focus on the saved monster's card; timer and ready count | Browse; select monster, attack, skin | Ready, or the timer ends | Pick refused (`monsterUnavailable`, `attackNotOwned`, `attackUnavailable`) → the card shakes once, inline reason, selection returns to the last valid one | Phone: tap a card focuses it and makes it the pick; console: A selects, Y opens the grid, LB/RB jump |
| `LS-02` Ready | **Ready** pressed | Ready button turns to **Change** with a check stamp; "You're ready" | Change → `LS-01` | Lock | Ready refused (needs F-06; until then Ready is local-only and only the timer locks) | n/a |
| `LS-03` Everyone ready | All present players ready | `Everyone's ready!`; timer drops to a short grace (TUNABLE, `Staging.loadoutDeadline`) | Change still possible until lock | Lock | n/a | n/a |
| `LS-04` Last 5 seconds | Deadline − 5 s | Timer turns amber with a soft tick per second (sound on Voice/UI) | n/a | Lock | n/a | Reduced Flash: no colour pulse, the tick stays |
| `LS-05` Locked | Staging `locked` | `Locked in!` stamp on the chosen card; the lobby's picks appear as small portraits along the bottom | None | Transition | Timer expired with no valid pick: the server's safe default (the monster's starter attack and default skin) and the note `We picked for you: Werewolf` | n/a |
| `LS-06` Not available | All monsters disabled (should not happen) | `Monsters are resting. Back soon.` | Back to Hub | n/a | n/a | n/a |

## 3. Unlocking an attack (Locker only)

```
Locked card (Mastery met) ─▶ Unlock · 2,000 Coins ─▶ confirm card ─▶ unlock.attack ─▶ success stamp ─▶ Equip now?
```

| ID | Entry | Player sees | Interaction | Exit | Failure |
|---|---|---|---|---|---|
| `LK-20` Confirm | Unlock pressed | `Modal/Card`: attack card, `Unlock {attack} for {price} Coins?` (name and price from the catalog), wallet before/after (`3,240 → 1,240`), **Unlock** / **Not now** | Confirm | Request sent | n/a |
| `LK-21` Unlocking | Request in flight | Button shows the blinking eyes; modal locked | None | Server answer | Timeout 10 s → `Couldn't unlock. Your Coins are safe.` |
| `LK-22` Unlocked | `ok` | Lock seal breaks, card flips to owned, Coins chip counts down and stamps "−2,000" in `bone-300`; `Equip it now?` **Equip** / **Later** | Equip saves the loadout (F-07) | Back to the strip | n/a |
| `LK-23` Refused | Error code | `UNLOCK_NOT_ELIGIBLE` → `Reach Mastery 4 with Witch first.`; `INSUFFICIENT_COINS` → `You need 760 more Coins.`; `ALREADY_OWNED` → silent refresh to owned | Close | n/a | Copy: [ERROR_STATES_UX](ERROR_STATES_UX.md) `ERR-25` |

The spend is one server transaction (`Meta/CoinSpend`): there is no "Coins gone, attack missing" state to design for ([[ECONOMY]] §11.2).

**Attack Trials** (FUTURE, EXPERIMENTAL, [[ECONOMY]] §7): a locked card offers `Try it · 3 matches` once per attack per account; the trial ribbon counts down after each official match; when it ends, the loadout falls back to the last owned attack with the note `Trial over. Unlock it any time in the Locker.` Decision: [EARLY_ACCESS_UX_QUESTIONS](EARLY_ACCESS_UX_QUESTIONS.md) Q-10.

## 4. Locker

### 4.1 Categories

From `Catalog/CosmeticCatalog` slots and the brief. The Locker shows a category only when it has at least one item in the catalog (owned or not); empty categories stay hidden rather than showing an empty shelf. **No inventory is invented here**: content comes from the catalogs once designed (cosmetic catalogs are empty today).

| Tab | Slot(s) | Scope |
|---|---|---|
| **Monsters** | Monster, Skin, Attack (§2), Mastery (§5) | Per monster |
| **Pumpkin** | `PumpkinSkin` | Account (how *your* carried pumpkin looks to you and others: content decision) |
| **Emotes** | `Emote:1-4` (four wheel slots) | Account |
| **Victory Pose** | `VictoryPose` | Account (Top 3) |
| **Titles** | `Title` | Account (profile card, Top 3, scoreboard) |
| **Banners** | `Banner` | Account (profile card, Top 3) |
| **Badges** | `Badge:1-3` | Account (profile card) |
| **Podium Effects** | `PodiumEffect` | Account (Top 3) |
| **Attack Effects** | `AttackVFX:<attack>` | Per attack: restrained cosmetic VFX that never changes the attack's telegraph colour, shape or readability ([art-bible.md](../art/art-bible.md) §5 signal colours stay reserved) |

### 4.2 Layout

Desktop/TV: category list (left), item grid (centre), preview stage (right, the hero stage reused). Phone: category tabs on top (scrollable), grid below, **Preview** opens full-screen. Console: LB/RB categories, D-pad grid, A equip, X preview full-screen, B back.

### 4.3 Preview behaviour (SPEC)

| Category | Preview |
|---|---|
| Skin | Hero stage swaps the skin; idle → select pose loop; rotate by drag / right stick / arrow keys (never mouse-only) |
| Attack | 2 s loop of the attack's presentation on the hero (no gameplay hit) |
| Attack Effect | Same loop with the effect applied; the gameplay signal colour stays visible |
| Pumpkin Skin | The monster carries the pumpkin skin; heat glow preview at low/high heat (no strobe) |
| Emote | The hero plays the emote once, then loops |
| Victory Pose / Podium Effect | Mini podium scene: the hero on the 1st-place step with the pose and effect |
| Title / Banner / Badge | The profile card and a scoreboard row preview with the item applied |

Preview lighting keeps the Crooked & Candlelit look: moon key, candle fill, plum shadow, carved eyes readable.

### 4.4 Item states

| State | Look | Action |
|---|---|---|
| Equipped | "Equipped" stamp | Unequip (cosmetic slots that may be empty) |
| Owned | Normal tile | Equip (`locker.equip`) |
| Not owned: earnable | Tile visible, lock seal, source caption ("Mastery 7", "Battle Pass tier 22", "Challenge reward", "Shop · 1,500 Coins") | Go to source |
| Not owned: retired | Hidden unless owned (retired items stay equippable for owners) | n/a |
| New | "New" ribbon until focused | n/a |

Equip errors: `COSMETIC_NOT_OWNED` → refresh and `You don't own that yet.`; `COSMETIC_INVALID` → `That doesn't fit here.` ([ERROR_STATES_UX](ERROR_STATES_UX.md) `ERR-26`).

### 4.5 Scale

Grids are virtualized; filters **Owned · All**; sort **Newest · Name · Source**. At 200+ cosmetics per category, add search (FUTURE).

## 5. Monster Mastery (`MA-*`)

### 5.1 Why it doesn't look like a second Battle Pass (SPEC)

| | Battle Pass | Monster Mastery |
|---|---|---|
| Metaphor | A seasonal parade route (linear rail of tiers, two tracks) | **A monster's shrine**: its tarot card with an arc of candles, one per level |
| Scope | Account, one season, resets | Per monster, permanent, never resets |
| Shape | Horizontal scrolling rail, 50 tiers | A compact arc of 10 candles visible at once, no scrolling |
| Tracks | Free + Premium | One track only; nothing to buy |
| Progress source | Pass XP from any monster and challenges | Playing *that* monster in official matches |
| Rewards | Seasonal cosmetics, Free-track Coins | Attack eligibility and monster-themed cosmetics, titles, badges |

### 5.2 Mastery index (`MA-01`)

Grid of monster tarot cards (same `Card/Monster`), each with its candle arc in miniature, level number and a "next reward" icon. Sort by catalog order; a **Most played** toggle. Scales to 20+ monsters as a grid (virtualized). Coming Soon monsters appear as "???" cards with unlit candles: `New monsters bring new shrines.` Entry: Locker → Monsters → Mastery, the Profile's Monsters tab, or a post-match Mastery line.

### 5.3 A monster's shrine (`MA-02`)

```
                 ( 4 )   ( 5 )   ( 6 )
          ( 3 )                          ( 7 )
     ( 2 )            [ TAROT CARD ]           ( 8 )
  ( 1 )                Werewolf                   ( 9 )
                    Mastery 6 · 5,120 / 7,500         (10)
       under each candle: its reward tile(s); attack eligibility marked with a claw seal
```

| Element | Spec |
|---|---|
| Candles | 10 (read `MAX_LEVEL` from data; never hardcode). Lit = reached. The next candle has a growing flame proportional to progress |
| Progress | `Mastery 6 · 5,120 / 7,500` and an ink bar under the card |
| Rewards | Tiles hang under their candle (from the reward plan: content PLACEHOLDER, [[ECONOMY]] §6). Claimed: seal stamp. Claimable: carved glow + **Claim** (FOLLOW-UP F-08: no claim intent exists for Mastery milestones; RECOMMENDATION: auto-grant at settlement and show it in results) |
| Attack eligibility | A claw/hex/glide/bone seal (per monster) at the eligibility levels (BASELINE CANDIDATE: 4, 6, 8, [[ECONOMY]] §7). Reached: `New attack slot` → opens the attack strip. If no attack exists yet for that band: "???" `New attacks are on the way.` |
| Maxed | All candles lit, the card gets a "Mastered" gilt frame and the title reward; progress line becomes total Mastery XP (no bar) |
| Never shown | Stats, power, "% stronger", comparisons with other players' Mastery |

### 5.4 States

| ID | Entry | Player sees | Interaction | Exit | Failure | Platforms |
|---|---|---|---|---|---|---|
| `MA-01` Index | Open Mastery | §5.2 | Select a monster | `MA-02` | `query.hub.mastery` missing → skeleton then `ERR-21` | Console: grid focus starts on the most-played monster |
| `MA-02` Shrine | Select | §5.3 | Focus candles/rewards; Claim (if F-08 adds claims); jump to attacks | Back | Claim refused `REWARD_NOT_READY` / `REWARD_ALREADY_CLAIMED` → refresh | Phone: candles in a flatter arc so the 10 fit at 390 pt height; reward detail as a bottom sheet |
| `MA-03` Level up (post-match) | Settlement raised a monster's Mastery | In results: the candle lights with a flame "fwoomp"; `Werewolf Mastery 4` and the reward(s) for that level; if attack eligibility: `New attack slot` | `See Mastery` (Hub only) | Next results step | n/a | [POST_MATCH_UX](POST_MATCH_UX.md) §4 |
| `MA-04` Zero state | No Mastery XP for a monster | Unlit candles, `Play as Ghost to light the first candle.` | n/a | n/a | n/a | n/a |

## 6. Platform notes

- Rotation and preview controls exist for every input (drag, right stick, arrow keys).
- The picker's initial focus is always the current pick, so a console player who just presses A twice gets their usual loadout.
- During the match timer on phones, the Ready button never moves; the attack column is within thumb reach of the right hand.
- On TV the hero stage name and title use `heading-m`/`caption` TV sizes; the rail cards keep a 200 u minimum width.

## 7. Follow-ups raised here

F-06 (ready signal), F-07 (save loadout outside a match), F-08 (Mastery reward claim or auto-grant), F-22 (attack display tags). Details: [IMPLEMENTATION_HANDOFF](IMPLEMENTATION_HANDOFF.md) §3.
