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

- Economy: `econ-1-baseline-candidate` from the economy lane (branch `cloud/economy-and-balance`; ECONOMY and BALANCE_REPORT land with the local integration). Regular player about 741 Coins/hour and 26,600 a season; grinder about 100,800; casual about 7,900. First alternative attack around day 5 (regular), day 18 (casual). Free pass track pays 100 Coins every 5th tier; Premium track pays none.
- The economy's red flag: grinders and one-monster mains end a season with about 49,000 unspendable Coins. **That figure already assumes twelve alternative attacks exist** (three per launch monster, 52,000 Coins); the model reproduces it exactly ([[CONTENT_ECONOMY_SCENARIOS]] §2).
- Art and rig constraints: [art-bible.md](../art/art-bible.md), [rig-contract.md](../art/rig-contract.md). UI: [[FIGMA_UX_MAP]].
- The EA target in [PROJECT_STATE.md](../../PROJECT_STATE.md) is **October 18–21, 2026**; the launch slice is UNRESOLVED ([[PRODUCT_BLUEPRINT]] §16). Today is October 13.

## 3. Reality check

1. **The date and the content don't fit.** A content-complete cosmetic slice with Blender skins cannot be built in the week left. The plan separates a **day-1 floor** (2D items, one or two pumpkin skins, eyelights if approved, default victory poses) from **EA content complete**, which arrives in weekly drops over the first four weeks, with Mastery content timed to when players actually reach each level.
2. **No Battle Pass at EA day 1.** EA runs as a **Preseason**. Season 1 (*Midnight Mail*) starts when its four headline skins pass QA: about 8–11 weeks after EA at the assumed capacity, i.e. mid-December 2026 to early January 2027.
3. **Production is the constraint.** At an assumed 2 producer-equivalents, the lean plan fits steady 8-week seasons; the full plan needs about 3 ([[ASSET_PRODUCTION_BACKLOG]] §4). Capacity is PLACEHOLDER: the developer should calibrate it with the first four items.
4. **Content will not absorb every grinder's Coins, and shouldn't try.** The plan keeps regulars and collectors in a healthy backlog (full plan), gives mains account-wide sinks and Finishes, and treats grinder surplus as pre-saved for future drops instead of inventing taxes ([[CONTENT_ECONOMY_SCENARIOS]] §8).

## 4. The Early Access content package (BASELINE CANDIDATE)

**MUST HAVE FOR EA** = needed on day 1. **HIGH VALUE** = the preseason, EA to Season 1, delivered in weekly drops; "EA content complete" is reached at the end of week 4. **POST-EA** = Season 1. Numbers in parentheses are full-plan additions over the lean plan.

| Category | MUST HAVE FOR EA (day 1) | HIGH VALUE (preseason) | POST-EA (Season 1) |
|---|---|---|---|
| Launch monsters | 4 (done) + "???" teaser slots (catalog) | — | roster growth is the roadmap's call |
| Default skins | 4 (done) | — | — |
| Skins beyond default (per monster) | 0 | Inkwork (Mastery 10) for all 4; shop Costumes: 1 (+1) | Pass: 4; shop: 1 (+1 Prestige); event: (+1) |
| Skin Finishes | 0 | 4 shop + 4 Mastery 7 | (+3 pass premium, +4 pass free, +2 shop) |
| Alternative attacks | 0 (starters are complete and viable) | 4: one early-band per monster (gameplay lane) | 4 mid-band; specialist band in S2 |
| Pumpkin skins | 2 shop | Halloween event 1, group 1, (+1 shop) | Pass 3, Ranked 1, winter event 1, shop 1 (+1), (+1 milestone) |
| Emotes | 0 | 4 signature (Mastery 5), (+2 universal shop) | Pass 2 (+1), (+1 universal, +2 signature shop) |
| Victory poses | 4 defaults (one per monster, with the presentation lane) | 4 signature (Mastery 8), (+1 universal shop) | Pass 1, (+2 signature shop) |
| Podium effects | 0 | 1 shop | Pass 1, shop 1, Ranked 4 |
| Eyelights (if approved) | 4 shop | 4 Mastery 9, 2 shop | Pass 1, Ranked 1 (Nightmare), shop 2 |
| Titles | 15: 6 shop, 8 Mastery (M2, M6), 1 founder | 4 Mastery 10, 2 shop, 2 Halloween, 4 milestone, (+3 Ranked preseason) | Pass 8, Ranked 4, shop 4, winter 2 |
| Banners | 9: 4 shop, 4 Mastery 3, 1 Premium welcome | 2 shop, 1 Halloween | Pass 8, Ranked 2 frames, shop 3, winter 1 |
| Stamps | 11: 6 shop, 4 Mastery 4, 1 founder | 4 Mastery 10, 3 shop, 3 Halloween, 4 milestone, (+9 Ranked preseason) | Pass 35, Ranked 9, shop 4, winter 3 |
| Profile cosmetics | player card with title, banner, 3 stamps | — | banner frames (if approved) |
| Battle Pass | none (Preseason) | S1 content built here | Season 1: 50 tiers ([[BATTLE_PASS_CONTENT_PLAN]] §5) |
| Ranked season rewards | Preseason 2D set if Ranked ships at EA | — | S1 ladder ([[RANKED_REWARD_PLAN]]) |
| Founder / group / Premium | First Night stamp + title; Premium welcome banner | Porchlight Pumpkin (group) | — |
| Attack VFX, trails | none | none | none (S2 at the earliest) |

<!-- content-economy:begin catalog -->
| Window (plan) | Cosmetics added | Coin-priced | Coin value at band midpoints (min–max) | Skins (not finishes) | Animations |
| --- | --- | --- | --- | --- | --- |
| EA day 1 (lean) | 45 | 22 | 27,000 (19,000–35,000) | 0 | 4 |
| EA day 1 (full) | 45 | 22 | 27,000 (19,000–35,000) | 0 | 4 |
| Preseason (EA to S1) (lean) | 59 | 18 | 33,250 (25,000–41,500) | 5 | 8 |
| Preseason (EA to S1) (full) | 76 | 23 | 48,250 (36,500–60,000) | 6 | 11 |
| Season 1 (lean) | 107 | 19 | 29,375 (21,250–37,500) | 5 | 3 |
| Season 1 (full) | 126 | 29 | 64,625 (48,750–80,500) | 7 | 9 |
| Each later season (steady state) (lean) | 95 | 25 | 40,625 (29,750–51,500) | 5 | 4 |
| Each later season (steady state) (full) | 125 | 33 | 72,875 (55,250–90,500) | 8 | 8 |

Counts include every source (shop, Mastery, pass, Ranked, events, founder, group, Premium). Only shop and event-shop rows are Coin sinks. Attacks are counted separately (attack lane).
<!-- content-economy:end catalog -->

## 5. Attack content (BASELINE CANDIDATE; gameplay lane designs and balances)

Attacks are competitive sidegrades, one equipped at a time, unlocked only by Mastery + Coins (LOCKED). This lane plans quantity, themes and pacing only.

| When | Alternatives | Why |
|---|---|---|
| EA day 1 | **0** | Starters are complete and viable; nothing half-balanced ships |
| Preseason (target weeks 3–4) | **4**: one early-band (Mastery 4, 2,000 Coins) per monster | Gives Mastery 4 its payoff and regulars their first Coin goal (eligible around days 3–6) |
| Season 1 | **4** mid-band (Mastery 6, 4,000) | A second choice for players who stay with a monster |
| Season 2 | **4** specialist-band (Mastery 8, 7,000) | Reaches the twelve the economy simulation assumed |
| New monsters | 1–3 each over its first two seasons | The roster grows by data ([[MONSTER_AND_ATTACK_EXPANSION]]) |

Until the twelve exist, attacks absorb less than the simulation assumed, so the Coin shop carries more of the sink: with four early alternatives, attacks take 8,000 of a grinder's season, not 52,000.

**Visual rule (PRODUCT DECISION REQUIRED, attack lane):** an alternative keeps its monster's signal colour (red Werewolf, magenta Witch, cyan Ghost, yellow Skeleton) so players still identify the threat by monster, and differs by telegraph **shape**. Impact frames follow Ink Snap.

### 5.1 Concepts (CONCEPT ONLY)

| Monster | Band | Concept | Intent vs the starter | Visual theme |
|---|---|---|---|---|
| Werewolf (hunter) | early | **Tail Sweep** | A close 180° sweep that peels pursuers instead of Pounce's committed lunge | A red half-ring telegraph behind the wolf; curled fur-clump shards |
| | mid | **Moon Howl** | A short-radius stagger shout with a long, obvious wind-up: area control instead of a single target | Expanding crescent rings; head-back key pose |
| | specialist | **Claw Hook** | A short tethered pull that repositions a target without forcing a drop | A red hooked line; claw-rake impact frame |
| Witch (controller) | early | **Sticky Hex** | A placed slowing ink puddle: zone control instead of a push | Magenta curl-ink pool with a crooked rim |
| | mid | **Curl Wall** | A brief crooked barrier that splits a lane | A wall drawn as one magenta ink curl |
| | specialist | **Hat Swap** | Swap places with a target in a short line (possession never transfers) | The hat flips; two magenta curl portals |
| Ghost (thief) | early | **Taffy Tug** | A stretchy ranged pull on a *loose* pumpkin only | A cyan taffy strand; stretch-and-snap motion |
| | mid | **Startle** | A short cone flinch (light knock and brief slow) | Cyan cone of ectoplasm curls |
| | specialist | **Haunt Hop** | A short blink forward through players, never through walls | Cyan echo silhouette left behind |
| Skeleton (brawler) | early | **Bone Toss** | A ranged light poke for a melee brawler | A tumbling yellow-rimmed bone; bone-burst impact |
| | mid | **Rib Guard** | A brief block that shrugs off light hits | Ribs fold forward as a yellow cage |
| | specialist | **Skull Bowl** | The skull rolls ahead like a bowling ball and the body follows | Yellow ground streak; comedic reassembly |

Each needs the attack lane's feasibility, carrier rule and sidegrade review; any concept that turns out to be an upgrade is cut.

## 6. Skins per monster (BASELINE CANDIDATE)

Day 1: default only. End of preseason: default + Inkwork + 2 Finishes, and a shop Costume for two monsters. End of Season 1: 3–4 skins + 3 Finishes each. End of year 1: about 8–10 skins + 5–7 Finishes each. Details and fairness rule: [[MONSTER_SKIN_CONCEPTS]] §5.

## 7. Player archetypes: what each chases

| Player | Chases | Main sources | Watch for |
|---|---|---|---|
| **New player** | Graduating at Level 5, a first title, a first Coin purchase, the founder stamp | Mastery 2–4, Low shop items, First Night | First purchase within the first week |
| **Casual** (~1.5 h/week) | Free pass pumpkin (tier 12) and emote (tier 16), a favourite's Mastery 5–6, an event title | Free track, Mastery, events, Low and Medium shop | Can they buy anything by day 21? |
| **Regular** | First and second alternative attacks, Mastery 10 on a favourite, finishing the pass (~day 47), a Costume or two | Everything; the shop backlog keeps Coins meaningful | Backlog through week 6 |
| **Engaged** | Mastery 10 on several monsters, the whole pass by ~day 29, Prestige skins | Mastery, pass, shop | Saturation |
| **One-monster main** | Everything for one monster: all its attacks, its Inkwork skin (~day 27), its Finishes, its signature emote and pose; account-wide items next | Mastery, monster-specific shop items, account-wide sinks | Surplus from week 4 |
| **Multi-monster player** | Early alternatives for every monster, a skin for each, sets | Mastery across monsters, families | Attack vs cosmetic tension |
| **Ranked-focused** | Peak rank: Gold pumpkin, Platinum podium, Diamond title, Nightmare eyelight | Ranked ladder | Surplus (high earning, narrow wants) |
| **Collector** | Sets, every Finish, the Stamp Album, event items each year | Shop, pass, events | Backlog is the goal |
| **Grinder** | Everything by week 3; Prestige skins on day one of each drop | Shop, Mastery on all four by ~day 19 | Accepted surplus |
| **Social player** | Emotes, Porch Wave and group reward, podium moments, gifting later | Emotes, group, podium effects | Emote spam and harassment rules |

## 8. Release cadence (BASELINE CANDIDATE; dates PLACEHOLDER)

Rule: something small every week, something notable every two weeks, something big every season. No weekly 3D skins.

| Window | Content |
|---|---|
| **EA launch** (Oct 18–21) | Day-1 floor: shop 2D, Mastery M2–M4/M6 2D, founder, Premium welcome, 1–2 shop pumpkin skins, eyelights if approved, default victory poses |
| Week 1 | Mastery 5 signature emotes; second pumpkin skin; shop Finishes begin |
| Week 2 (Hallows' Eve, ~Oct 24 – Nov 2) | Halloween free quest chain and event shop (Hallows' Lantern); Mastery 7 Finishes; Porchlight Pumpkin |
| Week 3 | Mastery 8 poses and 9 eyelights; first shop Costume (Plush Prowler); Candle Ring podium; early alternative attacks when the attack lane is ready |
| Week 4 | Mastery 10 Inkwork skins for all four (**EA content complete**); milestones |
| Weeks 5–11 | Weekly featured shelf and a small drop (Finishes, eyelights, 2D); S1 pass production; Ranked preseason continues |
| **Season 1** (starts when the pass passes QA) | Midnight Mail pass; shop drops at launch and mid-season; Longest Night (Dec 21) in late preseason or S1; Ranked S1; mid-band attacks |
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
| Ranked rewards give no power | Yes: no skins, no Coins, no RP effects | [[RANKED_REWARD_PLAN]] |
| Custom progression irrelevant to content earning | Yes: Mastery, pass, milestones, events and the founder reward all need official matches | [[PREMIUM_AND_GROUP_REWARDS]] §4 |
| Four launch monsters supported | Yes: every set covers all four | [[MASTERY_REWARD_PLAN]] §4, [[MONSTER_SKIN_CONCEPTS]] §4 |
| Future 20+ roster supported | Yes: per-monster Mastery kit, Inkwork standard, families, account-wide sinks, universal-animation cap | [[MASTERY_REWARD_PLAN]] §6, [[COSMETIC_SYSTEM_PLAN]] §2.1 |
| Blender-authored final art | Yes: every visible 3D cosmetic goes through the Blender pipeline; nothing code-built is final | [[ASSET_PRODUCTION_BACKLOG]] §2 |
| Figma is the UI source of truth | Yes: all screens and 2D cosmetics are Figma deliverables | [[CONTENT_IMPLEMENTATION_HANDOFF]] |
