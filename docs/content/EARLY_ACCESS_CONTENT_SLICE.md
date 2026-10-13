# Early Access content slice

The content plan for SPOOKSIDE's Early Access and first season: what ships when, in what quantity, for whom, and what it costs to make. This page is the entry point for `docs/content/`. Product direction: [[PRODUCT_BLUEPRINT]]. Economy: [[ECONOMY]], [[BALANCE_REPORT]].

**This is a planning lane.** It decides no Robux prices, changes no economy formula, adds no runtime code and uploads nothing. Every recommendation waits for the developer's approval ([[CONTENT_DECISION_LOG]]).

## 1. Document map

| Page | Answers |
|---|---|
| **Early Access content slice** (this page) | What ships at EA and after; attack content; who chases what; cadence; canonical audit |
| [[COSMETIC_SYSTEM_PLAN]] | Categories, rarity, naming, readability rules, events, Locker metadata and preview standards |
| [[MONSTER_SKIN_CONCEPTS]] | Skin classes, the SPOOKSIDE skin test, families, 24 concept briefs and 12 Finishes |
| [[PUMPKIN_AND_SOCIAL_COSMETICS]] | Pumpkin skins, emotes, victory poses, titles, banners, stamps, podium effects |
| [[MASTERY_REWARD_PLAN]] | Mastery 1–10 rewards, timing, future monsters |
| [[BATTLE_PASS_CONTENT_PLAN]] | Pass philosophy, Season 1 *Midnight Mail*, 50-tier table, catch-up hooks |
| [[RANKED_REWARD_PLAN]] | Ranked season ladder and grant timing |
| [[PREMIUM_AND_GROUP_REWARDS]] | Premium, RolaWorks group, founder |
| [[COIN_SINK_PLAN]] | Sink principles, Coin shop, price bands, monetization boundaries, no paid randomness |
| [[CONTENT_ECONOMY_SCENARIOS]] | How much content the economy needs; backlog vs surplus by player type |
| [[ASSET_PRODUCTION_BACKLOG]] | Effort, pipeline, shared materials, P0–P3 backlog, capacity |
| [[CONTENT_ANALYTICS_PLAN]] | Metrics, events, tripwires |
| [[CONTENT_IMPLEMENTATION_HANDOFF]] | Phases A–H for production, by dependency |
| [[CONTENT_DECISION_LOG]] | Every recommendation, inherited constraint and open decision |
| [tools/content-economy](../../tools/content-economy/README.md) | The planning model behind the numbers |

**Status tags:** LOCKED (inherited from a canonical doc) · BASELINE CANDIDATE (this lane's recommendation) · PLACEHOLDER · NEEDS TELEMETRY · PRODUCT DECISION REQUIRED.

## 2. Inputs

- **Economy:** `econ-1-baseline-candidate` from the economy lane (branch `cloud/economy-and-balance`; ECONOMY and BALANCE_REPORT land with the local integration).
  - Coins per season: regular player about 26,600 (about 741 an hour), grinder about 100,800, casual about 7,900.
  - First alternative attack: around day 5 for a regular player, day 18 for a casual one.
  - Pass Coins: the Free track pays 100 every 5th tier; the Premium track pays none.
- **The economy's red flag:** the balance report says grinders end a season with about 48,800 Coins they can't spend. One-monster mains end with about 12,200, not 49,000.
  - The grinder figure is *after* buying twelve alternative attacks (three per launch monster, 52,000 Coins), and none of those exist yet.
  - With this plan's four early alternatives, attacks absorb only 8,000 Coins (§5).
- **Art and UI:** constraints in [art-bible.md](../art/art-bible.md) and [rig-contract.md](../art/rig-contract.md). UI: [[FIGMA_UX_MAP]]. The Figma file is still blank, and Figma approval before production UI is LOCKED.
- **Coin spending:** the spend transaction (`Meta/CoinSpend`) is on the economy branch, not yet integrated.
- **EA date:** the target in [PROJECT_STATE.md](../../PROJECT_STATE.md) is **October 18–21, 2026**, and the launch slice is UNRESOLVED ([[PRODUCT_BLUEPRINT]] §16). Today is October 13.

## 3. Reality check

1. **Screens, not cosmetics, are the long pole for day 1.**
   - Shop, Locker, Mastery and the profile card need approved Figma screens (LOCKED) and code, and the Figma file is blank.
   - Day-1 content only matters where a screen exists to show it. If the Shop isn't live at EA, the Coin shop rows move to the first drop.
2. **The day-1 list is about 11 producer-days of art.** At the assumed 2 producer-equivalents (PLACEHOLDER), that is about 1.3 weeks from today: a little past an October 18–21 launch even with nothing competing.
   - If the date must hold, the floor is the 2D set (about 7.7 producer-days) plus one pumpkin skin.
   - Eyelights and custom victory poses are not day-1 items. Eyelights are unvalidated, and a custom victory clip is not required at EA (PROJECT_STATE).
3. **Timeline at 2 producer-equivalents** (generated, [[CONTENT_ECONOMY_SCENARIOS]] §3). These count art and animation only; Figma and code come on top.

   | Milestone | Lean plan | Full plan |
   |---|---|---|
   | Hallows' Eve content | about October 26 (built right after the floor) | same |
   | Mastery set done | about week 4.3: a few days after the first mains reach Mastery 10 (about day 27) and about 1.5 weeks after grinders (day 19); until then their reward shows "Arrives in update" | same |
   | EA content complete | about week 7 | about week 9 |
   | Season 1 can start | about week 12 (mid-January 2027) | about week 16 (mid-February) |

   At 3 producer-equivalents, Season 1 moves to about week 8 (lean) or week 10 (full).
4. **No Battle Pass at EA day 1.** EA runs as a **Preseason**. **Season 1 (*Midnight Mail*) starts when every tier's content is live and has passed QA.** That is the one gate used across these docs.
5. **Coins will outrun content at the current earn rate.**
   - At 2 producer-equivalents, a regular player ends Season 1 with about 27,000–31,000 Coins and nothing they want to buy. Content alone needs about 4 producer-equivalents to keep them in balance.
   - The plan maximises Coin content per producer-day and keeps content rewards Coin-free.
   - It also asks the economy lane to size the Coin earn rate to the content the team can make ([[CONTENT_ECONOMY_SCENARIOS]] §1, §10). That is fewer Coins in, not a tax.

## 4. The Early Access content package (BASELINE CANDIDATE)

**MUST HAVE FOR EA** = needed on day 1, wherever its screen exists. **HIGH VALUE** = the preseason drops, EA to Season 1, delivered weekly; Mastery first. "EA content complete" is the end of these drops: about week 7 (lean) at the assumed capacity. **POST-EA** = Season 1. Numbers in parentheses are what the full plan adds over the lean plan.

| Category | MUST HAVE FOR EA (day 1) | HIGH VALUE (preseason) | POST-EA (Season 1) |
|---|---|---|---|
| Launch monsters | 4 (done) + "???" teaser slots (catalog) | — | roster growth is the roadmap's call |
| Default skins | 4 (done) | — | — |
| Skins beyond default | 0 | Inkwork (Mastery 10) for all 4; shop Costume 1 (+1); Longest Night skin (+1) | Pass 4 (lean: all Costumes; full: 3 Costumes + 1 Remake); shop 1 (+1 Prestige Remake) |
| Skin Finishes | 0 | 4 shop + 4 Mastery 7 | (+3 pass premium, +4 pass free, +2 shop) |
| Alternative attacks | 0 (starters are complete and viable) | 4: one early-band per monster (gameplay lane) | 4 mid-band; specialist band in S2 |
| Pumpkin skins | 2 shop (floor: 1) | Halloween 1, Longest Night 1, group 1, (+1 shop) | Pass 3, Ranked 1, shop 1 (+1), (+1 milestone) |
| Emotes | 0 | 4 signature (Mastery 5), (+2 universal shop) | Pass 2 (+1), (+1 universal, +2 signature shop) |
| Victory poses | 0 (a custom clip isn't required at EA) | 4 defaults (after the Mastery set, about weeks 5–7, with the presentation lane), 4 signature (Mastery 8), (+1 universal shop) | Pass 1, (+2 signature shop) |
| Podium effects | 0 | 1 shop | Pass 1, shop 1, Ranked 4 |
| Eyelights (if approved and validated) | 0 | 3 shop, 4 Mastery 9 | Pass 1, shop 1 |
| Titles | 15: 6 shop, 8 Mastery (M2, M6), 1 founder | 4 Mastery 10, 2 shop, 2 Halloween, 2 Longest Night, 4 milestone, (+3 Ranked preseason) | Pass 8, Ranked 4, shop 4 |
| Banners | 9: 4 shop, 4 Mastery 3, 1 Premium welcome | 2 shop, 1 Halloween, 1 Longest Night | Pass 8, Ranked 3 frames, shop 3 |
| Stamps | 11: 6 shop, 4 Mastery 4, 1 founder | 4 Mastery 10, 3 shop, 3 Halloween, 3 Longest Night, 4 milestone, (+9 Ranked preseason) | Pass 35, Ranked 9, shop 4 |
| Profile cosmetics | player card with title, banner, 3 stamps | — | banner frames (if approved) |
| Battle Pass | none (Preseason) | S1 pass built here | Season 1: 50 tiers ([[BATTLE_PASS_CONTENT_PLAN]] §5) |
| Ranked season rewards | — | (Preseason 2D set, if Ranked ships at EA) | S1 ladder ([[RANKED_REWARD_PLAN]]) |
| Founder / group / Premium | First Night stamp + title; Premium welcome banner | Porchlight Pumpkin (group) | — |
| Attack VFX, trails | none | none | none (S2 at the earliest) |

<!-- content-economy:begin catalog -->
| Window (plan) | Cosmetics added | Coin-priced | Coin value at band midpoints (min–max) | Skins (not finishes) | Animations |
| --- | --- | --- | --- | --- | --- |
| EA day 1 (lean) | 37 | 18 | 19,000 (13,000–25,000) | 0 | 0 |
| EA day 1 (full) | 37 | 18 | 19,000 (13,000–25,000) | 0 | 0 |
| Preseason (EA to S1) (lean) | 71 | 22 | 39,500 (29,500–49,500) | 5 | 12 |
| Preseason (EA to S1) (full) | 89 | 28 | 59,500 (45,000–74,000) | 7 | 15 |
| Season 1 (lean) | 99 | 15 | 23,125 (16,750–29,500) | 5 | 3 |
| Season 1 (full) | 117 | 24 | 53,375 (40,250–66,500) | 6 | 9 |
| Each later season (steady state) (lean) | 94 | 24 | 38,625 (28,250–49,000) | 5 | 4 |
| Each later season (steady state) (full) | 123 | 32 | 70,875 (53,750–88,000) | 8 | 8 |

Counts include every source (shop, Mastery, pass, Ranked, events, founder, group, Premium). Only shop and event-shop rows are Coin sinks. Attacks are counted separately (attack lane).
<!-- content-economy:end catalog -->

## 5. Attack content (BASELINE CANDIDATE; gameplay lane designs and balances)

Attacks are competitive sidegrades, one equipped at a time, unlocked only by Mastery + Coins ([[DECISION_LOG]] "Attack unlocks are Mastery plus Coins"). This lane plans quantity, themes and pacing only.

| When | Alternatives | Why |
|---|---|---|
| EA day 1 | **0** | Starters are complete and viable; nothing half-balanced ships |
| Preseason (as soon as the attack lane is ready) | **4**: one early-band (Mastery 4, 2,000 Coins) per monster | Gives Mastery 4 its payoff and regulars their first Coin goal |
| Season 1 | **4** mid-band (Mastery 6, 4,000) | A second choice for players who stay with a monster |
| Season 2 | **4** specialist-band (Mastery 8, 7,000) | Reaches the twelve the economy simulation assumed |
| New monsters | 1–3 each over its first two seasons | The roster grows by data ([[MONSTER_AND_ATTACK_EXPANSION]]) |

**Pacing consequences:**

- Regular players become *eligible* for an early alternative around days 3–6, but none exists until the attack lane ships it. By week 3 a regular player holds about 7,000–10,000 Coins, so the early Coin shop carries the sink alone.
- Until all twelve alternatives exist, attacks absorb far less than the simulation assumed: with four early alternatives, 8,000 of a grinder's season, not 52,000.

**Telegraph colour (PRODUCT DECISION REQUIRED, art direction + attack lane).** Art bible §5 reserves each signal colour for one *specific* signal: red for Pounce, magenta for Hex Gust, yellow for Collapse, cyan for Phase, and orange→red for the Lit Fuse. They are not monster palettes. Alternatives need a decision:

| Option | Effect |
|---|---|
| A. Monster colour + new telegraph shape (amend art bible §5 so colours mean "this monster's attack") | Threat read by monster, scales to 12+ attacks, but a cyan Ghost alternative stops meaning "phasing, ignores light hits" |
| B. A new reserved colour per alternative | Keeps today's meanings, but the safe palette runs out after a handful of attacks |
| C. Alternatives share a neutral telegraph colour with distinct shapes; signal colours stay with the starters | Keeps meanings and scales; weaker monster identity |

Recommendation: decide before the first alternative ships. A, with the art bible amended, is the only one that scales to 20+ monsters. The concepts below avoid naming colours until then.

### 5.1 Concepts (CONCEPT ONLY)

| Monster | Band | Concept | Intent vs the starter | Visual theme |
|---|---|---|---|---|
| Werewolf (hunter) | early | **Tail Sweep** | A close 180° sweep that peels pursuers instead of Pounce's committed lunge | Half-ring telegraph behind the wolf; curled fur-clump shards |
| | mid | **Bristle Howl** | A short-radius stagger shout with a long, obvious wind-up: area control instead of a single target | Expanding crescent rings; head-back key pose |
| | specialist | **Claw Hook** | A short tethered pull that repositions a target without forcing a drop | Hooked line; claw-rake impact frame |
| Witch (controller) | early | **Sticky Hex** | A placed slowing ink puddle: zone control instead of a push | Curl-ink pool with a crooked rim |
| | mid | **Curl Wall** | A brief crooked barrier that splits a lane | A wall drawn as one ink curl |
| | specialist | **Hat Swap** | Swap places with a target in a short line (possession never transfers) | The hat flips; two curl portals |
| Ghost (thief) | early | **Taffy Tug** | A stretchy ranged pull on a *loose* pumpkin only | Taffy strand; stretch-and-snap motion |
| | mid | **Echo Return** | Mark a spot, then snap back to it within a few seconds: escape and reposition, no hit | A faint outline left at the mark |
| | specialist | **Haunt Hop** | A short blink forward through players, never through walls | Echo silhouette left behind |
| Skeleton (brawler) | early | **Bone Toss** | A ranged light poke for a melee brawler | Tumbling bone; bone-burst impact |
| | mid | **Shoulder Barge** | A short, wide shove that moves players but can't force a drop on its own | Ribs and shoulder lead; dust curl |
| | specialist | **Skull Bowl** | The skull rolls ahead like a bowling ball and the body follows | Ground streak; comedic reassembly |

Each needs the attack lane's feasibility, carrier rule and sidegrade review. Any concept that turns out to be an upgrade, or duplicates a starter's behaviour, is cut.

## 6. Skins per monster (BASELINE CANDIDATE)

| Point | Lean plan | Full plan |
|---|---|---|
| Day 1 | default only | default only |
| End of preseason | default + Inkwork + 2 Finishes (shop, Mastery 7); one monster also has a shop Costume | as lean, plus a second shop Costume and the Longest Night skin |
| End of Season 1 | 2–3 skins beyond default + 2 Finishes each | 3–4 skins + 3–5 Finishes each |
| End of year 1 (about Season 4) | about 6–7 skins + 3–4 Finishes each | about 9–10 skins + 11–13 Finishes each |

Details and the fairness rule: [[MONSTER_SKIN_CONCEPTS]] §5.

## 7. Player archetypes: what each chases

| Player | Chases | Main sources | Watch for |
|---|---|---|---|
| **New player** | Graduating at Level 5, a first title, a first Coin purchase, the founder stamp | Mastery 2–4, Low shop items, First Night | First purchase within the first week |
| **Casual** (~1.5 h/week) | Free pass pumpkin (tier 12) and emote (tier 16), a favourite's Mastery 5–6, an event title | Free track, Mastery, events, Low and Medium shop | Can they buy anything by day 21? |
| **Regular** | First and second alternative attacks, Mastery 10 on a favourite, finishing the pass (~day 47), a Costume or two | Everything | Surplus by Season 1 at the current earn rate ([[CONTENT_ECONOMY_SCENARIOS]] §5) |
| **Engaged** | Mastery 10 on its favourite (~day 24) and 8–9 on the others by season end, the whole pass by ~day 29, Prestige skins | Mastery, pass, shop | Saturation |
| **One-monster main** | Everything for one monster: all its attacks, its Inkwork skin (~day 27), its Finishes, its signature emote and pose; account-wide items next | Mastery, monster-specific shop items, account-wide sinks | Surplus from week 4 |
| **Multi-monster player** | Early alternatives for every monster, a skin for each, sets | Mastery across monsters, families | Attack vs cosmetic tension |
| **Ranked-focused** | Peak rank: the Season frame (Gold), the Diamond pumpkin and title, the Master plinth, the Nightmare frame and bloom | Ranked ladder | Surplus (high earning, narrow wants) |
| **Collector** | Sets, every Finish, the Stamp Album, event items each year | Shop, pass, events | Backlog is the goal |
| **Grinder** | Everything within a few weeks; Prestige skins on day one of each drop | Shop, Mastery on all four by ~day 19 | Accepted surplus |
| **Social player** | Emotes, podium moments, the group's Porchlight Pumpkin, gifting later | Emotes, group, podium effects | Emote spam and harassment rules |

## 8. Release cadence (BASELINE CANDIDATE; dates at the assumed 2 producer-equivalents, PLACEHOLDER)

Rule: something small every week, something notable every two weeks, something big every season. No weekly 3D skins. Mastery content first, because players arrive on a clock.

| Window | Content |
|---|---|
| **EA launch** (Oct 18–21) | The floor: shop 2D, Mastery M2–M4/M6 2D, founder, Premium welcome, one or two shop pumpkin skins (where the screens exist) |
| Weeks 1–4 | Hallows' Eve free chain and Hallows' Lantern first (Halloween is about 10 days after EA; ready around October 26); then Mastery M5 emotes, M7 Finishes, M8 poses, M9 eyelights (if validated), M10 Inkwork skins by about week 4.3 |
| Weeks 5–7 (lean) / 5–9 (full) | Default victory poses (the generic fallback covers Top 3 until then), shop Finishes, the first shop Costume (Plush Prowler), Candle Ring podium, eyelights, Porchlight Pumpkin, milestones, Longest Night (Dec 21) |
| Weeks 8–12 (lean) / 10–16 (full) | S1 pass production; weekly featured shelf and small 2D drops; early alternative attacks whenever the attack lane ships them |
| **Season 1** (when every tier is live and QA'd: about mid-January 2027 lean, mid-February full) | Midnight Mail pass; shop drops at launch and mid-season; Ranked S1; mid-band attacks |
| **Later seasons** (8 weeks, PLACEHOLDER) | One pass, one Ranked season, two shop drops plus the weekly featured shelf, one event (Hallows' Eve, Longest Night, Moth Moon or Firefly Fair), new attacks; a new monster arrives with its Mastery kit and animation backfill |

## 9. Canonical audit

| Rule | Holds in this plan | Where |
|---|---|---|
| No pay-to-win | Yes: every cosmetic is visual only; the planning model refuses rows that carry power | [[COSMETIC_SYSTEM_PLAN]] §1; tool validation |
| One equipped attack | Yes: unchanged | §5 |
| Attacks are sidegrades | Yes: concepts cut if they become upgrades | §5.1 |
| No Robux-exclusive competitive attack | Yes: attacks only from Mastery + Coins; the model refuses any other source | §5; tool validation |
| No paid random items | Yes: direct purchase only; free random drops also not planned | [[COIN_SINK_PLAN]] §9 |
| Premium modest | Yes: monthly Coins as configured + one welcome banner | [[PREMIUM_AND_GROUP_REWARDS]] §2 |
| Group reward non-competitive | Yes: Porchlight Pumpkin | [[PREMIUM_AND_GROUP_REWARDS]] §3 |
| Battle Pass gives no power | Yes: cosmetics and Free-track Coins only | [[BATTLE_PASS_CONTENT_PLAN]] §1 |
| Ranked rewards give no power | Yes: no skins, no Coins, no RP effects, no in-match rank signal to other players | [[RANKED_REWARD_PLAN]] |
| Custom progression irrelevant to content earning | Yes: Mastery, pass, milestones and events need official matches; the founder reward needs Level 2, which Customs can't give | [[PREMIUM_AND_GROUP_REWARDS]] §4 |
| Four launch monsters supported | Yes: every set covers all four | [[MASTERY_REWARD_PLAN]] §4, [[MONSTER_SKIN_CONCEPTS]] §4 |
| Future 20+ roster supported | Yes: per-monster Mastery kit, Inkwork standard, families, account-wide sinks, universal-animation cap | [[MASTERY_REWARD_PLAN]] §6, [[COSMETIC_SYSTEM_PLAN]] §2.1 |
| Blender-authored final art | Yes: every visible 3D cosmetic goes through the Blender pipeline; nothing code-built is final | [[ASSET_PRODUCTION_BACKLOG]] §2 |
| Figma is the UI source of truth | Yes: all screens and 2D cosmetics are Figma deliverables | [[CONTENT_IMPLEMENTATION_HANDOFF]] |
