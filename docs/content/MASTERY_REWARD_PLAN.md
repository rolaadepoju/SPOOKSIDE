# Monster Mastery reward plan

What each Monster Mastery level gives, when players get there, and how the set scales to every future monster. Back to [[EARLY_ACCESS_CONTENT_SLICE]]. Curve and attack bands: [[ECONOMY]] §6–7 (`Economy/MasteryConfig` and `Economy/AttackEconomy` on the economy branch; `Meta/MonsterMastery` is in `src/shared`). Concepts: [[MONSTER_SKIN_CONCEPTS]], [[PUMPKIN_AND_SOCIAL_COSMETICS]].

Tags: LOCKED / BASELINE CANDIDATE / PLACEHOLDER / NEEDS TELEMETRY / PRODUCT DECISION REQUIRED. This plan does not change the Mastery curve, the match share or the attack bands.

## 1. Principles

| Rule | Status |
|---|---|
| Mastery is per monster, cumulative and never spent; any monster id gets a track on first XP | LOCKED ([[ECONOMY]] §6) |
| Mastery rewards attachment, never power: cosmetics, titles, banners, stamps and attack **eligibility** (an attack still costs Coins) | LOCKED |
| Attack eligibility at Mastery 4 / 6 / 8 (early / mid / specialist bands: 2,000 / 4,000 / 7,000 Coins) | BASELINE CANDIDATE (economy lane), not changed here |
| **No Coins from Mastery.** Mastery is where Coins get *spent* (attacks); paying Coins here would add to the exact surplus this plan is fighting | BASELINE CANDIDATE |
| Every Mastery reward is about **that monster**: its sigil, its personality, its look | BASELINE CANDIDATE |
| Mastery is **not a second Battle Pass**: no season reset, no premium track, no expiry, no filler tiers, ten levels that each mean something | BASELINE CANDIDATE |
| A reward may ship after a player reaches its level; it is claimable the moment it ships (`mastery:<monster>:<level>` key) and the track shows "Arrives in update" instead of hiding it | BASELINE CANDIDATE |

### Mastery vs the Battle Pass

| | Mastery | Battle Pass |
|---|---|---|
| Scope | one monster | the account |
| Time | permanent | one season |
| Paid track | none | Premium |
| Rewards | that monster's identity | the season's theme |
| Cadence | 10 milestones, each meaningful | 50 tiers, some small |
| Role | attachment, attack access | season goals, revenue |

## 2. When players get there (DERIVED, NEEDS TELEMETRY)

<!-- content-economy:begin mastery-timing -->
| Player | M2 | M3 | M4 | M5 | M6 | M7 | M8 | M9 | M10 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Regular, one-monster main | 1 | 2 | 3 | 5 | 7 | 10 | 14 | 19 | 27 |
| Regular, favourite (plays it half the time) | 1 | 3 | 6 | 9 | 13 | 20 | 28 | 39 | 54 |
| Regular, one of its other monsters | 4 | 10 | 18 | 28 | 40 | 60* | 84* | 117* | 161* |
| Regular, rotating all four | 3 | 7 | 12 | 19 | 27 | 40 | 56 | 78* | 107* |
| Casual, favourite | 5 | 13 | 23 | 36 | 52 | 78* | 109* | 150* | 207* |
| Engaged, favourite | 1 | 1 | 3 | 4 | 6 | 9 | 13 | 17 | 24 |
| Grinder, rotating all four (each monster) | 1 | 1 | 2 | 3 | 5 | 7 | 10 | 14 | 19 |

Day of the season each Mastery level is reached (model: matches per week × 100 XP × the monster's share of play; curve 500 / 1,250 / 2,250 / 3,500 / 5,000 / 7,500 / 10,500 / 14,500 / 20,000). `*` = after a 56-day season. DERIVED and NEEDS TELEMETRY; calibrated against the balance report in CONTENT_ECONOMY_SCENARIOS.md.
<!-- content-economy:end mastery-timing -->

**Correction to an input.** The brief says a one-monster main reaches Mastery 10 in about two months. The economy lane's own numbers say otherwise: a regular player who plays *only* one monster gets about 5,200 Mastery XP a week and reaches Mastery 10 around **day 27**. "About two months" is the regular player who plays a favourite *half* the time (day 54), which is the simulation's default "explore" style. No report anchor covers a pure main's Mastery 10 directly. But the per-match Mastery rate the model uses is checked against the report: the rotating player's Mastery-limited first alternative, and season-end best Mastery for casual, regular and grinder ([[CONTENT_ECONOMY_SCENARIOS]] §2). The day-27 figure is that same rate at a 100% share. It is a reading of the same data, not a new curve, and the model sits within about a day of the report's medians, so use the earlier end for deadlines. Content consequence: **Mastery 10 rewards must exist about four weeks after EA**, not eight (grinders rotating all four reach it on every monster around day 19).

**Content deadlines that follow** (from EA day 1, PLACEHOLDER until telemetry):

| Levels | First players arrive | Content needed by |
|---|---|---|
| M2–M4 | day 1–3 | EA day 1 (2D only) |
| M5 (signature emote) | day 3–5 | end of week 1 |
| M6–M7 (title, Finish) | day 5–10 | end of week 1–2 |
| M8–M9 (pose, eyelight) | day 10–19 | end of week 2–3 |
| M10 (Inkwork skin, epithet, gilded stamp) | day 19–27 | end of week 3–4 |

**Can production meet it?** Not quite, at the assumed 2 producer-equivalents. The Mastery set (built right after the day-1 list, alongside Hallows' Eve) completes about **week 4.3** ([[CONTENT_ECONOMY_SCENARIOS]] §3). That is a few days after the first mains reach Mastery 10 and about 1.5 weeks after grinders do; the "Arrives in update" state covers the gap. At 3 producer-equivalents the set completes about week 2.5, on time. Either way, Mastery comes before shop drops in the build order.

## 3. Mastery 1–10 structure (BASELINE CANDIDATE)

| Level | Reward | Scope | Why here | Cost |
|---|---|---|---|---|
| 1 | — (you own the monster; its Mastery track opens) | — | starting point | — |
| 2 | **Title** (monster flavour) | account-wide item, monster-themed | an instant "this is my monster" moment after one session | LOW |
| 3 | **Banner** (the monster's signature motif) | account-wide | something visible on the profile card | LOW |
| 4 | **Early attack eligibility** + **Mastery stamp** (the monster's sigil) | stamp account-wide | the first real choice: a sidegrade to try | LOW (+ attack lane) |
| 5 | **Signature emote** | this monster | personality, social, shown to others | MEDIUM |
| 6 | **Mid attack eligibility** + **Title** | account-wide title | second sidegrade; a stronger title | LOW (+ attack lane) |
| 7 | **Mastery Finish** of the default skin | this monster | the first in-match visible change of look | LOW |
| 8 | **Specialist attack eligibility** + **Signature victory pose** | this monster | Top 3 presence | MEDIUM |
| 9 | **Mastery eyelight**: a monster-only *pattern* (colour + rim/two-tone), never sold in the shop | this monster | a subtle signal that the player really knows this monster | LOW–MEDIUM (needs Eyelight approval and validation, [[COSMETIC_SYSTEM_PLAN]] §3.1; fallback: second banner) |
| 10 | **Inkwork skin** + **epithet title** + **gilded sigil stamp** (+ Mastery 10 banner frame when frames exist) | skin: this monster; title, stamp: account-wide | the prestige moment: you *are* The Hunchback Hunter | MEDIUM–HIGH |

**Per monster:** 3 titles, 1 banner, 2 stamps, 1 signature emote, 1 Finish, 1 signature pose, 1 eyelight, 1 skin = 11 items, of which 4 need 3D or animation (emote, Finish, pose, skin).

### 3.1 Against the current placeholder plan

`MasteryConfig.REWARD_PLAN` (PLACEHOLDER, economy branch) is: 2 Banner · 3 Title · 4 Eligibility + Badge · 5 Emote · 6 Eligibility + Skin · 7 Title + Banner · 8 Eligibility + VictoryPose · 9 PodiumEffect · 10 Skin + Title + Badge.

| Change | Why |
|---|---|
| Mastery 6 Skin → Mastery 7 **Finish** | Two skins per monster per Mastery track is the expensive part of the placeholder (and doubles with every future monster). A Finish gives the same "my monster looks different" moment for about a quarter of the cost; the one full skin stays at 10 |
| Mastery 9 PodiumEffect → **Eyelight** | Podium effects are account-wide and expensive; a monster-specific podium set per monster is redundant. An eyelight is cheap and visible in every match |
| Mastery 2 Banner ↔ 3 Title | A title is the cheapest instant reward; the banner follows a session later |
| Mastery 7 Title + Banner → Mastery 6 Title | Keeps one reward per level and avoids double 2D at 7 |

Handoff: the economy lane owns `REWARD_PLAN` ([[CONTENT_IMPLEMENTATION_HANDOFF]] Phase D). This lane only recommends the change.

## 4. Named sets for the launch four (BASELINE CANDIDATE, names PLACEHOLDER)

| Level | Werewolf | Witch | Ghost | Skeleton |
|---|---|---|---|---|
| 2 Title | Night Prowler | Hexling | Taffy Thief | Bonehead |
| 3 Banner | Paw Print Page | Hat Shadow | Curl Trail | Bone Pile |
| 4 Stamp | Wolf Sigil | Hat Sigil | Taffy Sigil | Skull Sigil |
| 5 Emote | Ear Scratch | Hat Trick | Taffy Stretch | Lose Your Head |
| 6 Title | Moon-Howler | Brim Reaper | Sticky Fingers | Rattletrap |
| 7 Finish | Moonlit | Nightshade | Sugar Glass | Fossil |
| 8 Pose | Tail Flag | Hat Tower | Taffy Spiral | Wrong Way Round |
| 9 Eyelight | Wolfsbane (violet core, cream rim) | Sage Hex (sage two-tone) | Wisp (lavender core, pale rim) | Bone Candle (cream core, amber rim) |
| 10 Skin | Inkwork Wolf | Inkwork Witch | Inkwork Ghost | Inkwork Skeleton |
| 10 Title | The Hunchback Hunter | The Hat That Walks | The Taffy Phantom | The Rattle Bruiser |
| 10 Stamp | Gilded Wolf Sigil | Gilded Hat Sigil | Gilded Taffy Sigil | Gilded Skull Sigil |

Eyelights still need the route and palette validation in [[COSMETIC_SYSTEM_PLAN]] §3.1: Sage Hex against the Ghost's mint, Bone Candle against white blow-out, and every pattern on all four monsters.

## 5. Attack eligibility and alternatives

- The rewards at 4 / 6 / 8 are *eligibility*. If the monster has no alternative attack in that band yet, the level still pays its cosmetic and the attack row reads "Arrives in update"; eligibility applies automatically when the attack ships (it is computed from the Mastery level).
- **Attack Trials** (EXPERIMENTAL in the economy lane): if trials ship, Mastery 3 is the natural moment to offer a free trial of that monster's early alternative, so players try before they spend Coins.
- **Attack content recommendation** ([[EARLY_ACCESS_CONTENT_SLICE]] §5): 0 alternatives at EA day 1, one early-band alternative per launch monster during the preseason, the mid band in Season 1, the specialist band in Season 2. Attacks are designed and balanced by the gameplay lane; concepts in [[EARLY_ACCESS_CONTENT_SLICE]] §5.1.

## 6. Every future monster gets the same kit (BASELINE CANDIDATE)

A new monster's Mastery set is 11 items: 3 titles, 1 banner, 2 stamps (2D, about 1.1 producer-days), a signature emote and pose (about 1.75 days), a Finish (1 day), an eyelight (0.25 day) and an Inkwork skin (about 4 days): roughly **8 producer-days per monster** (PLACEHOLDER effort). Scaling to 20 monsters means about 160 producer-days of Mastery content in total, spread over the roster's growth: manageable because none of it is a full Remake and none of it is universal animation.

## 7. After Mastery 10 (PRODUCT DECISION REQUIRED)

The curve stops at 10, but Mastery XP keeps accumulating. Option: **Mastery Stars**, a display-only star on the monster's sigil for every further 10,000 Mastery XP (PLACEHOLDER), shown on the profile. No rewards, no curve change, no Coins: just a visible long-term record for mains. Risk: a mild grind hook. Recommendation: yes, display-only, POST-EA, after telemetry shows how many players reach Mastery 10.

## 8. Claim UX (for Figma)

- The Mastery screen shows all ten levels with the reward, its scope and its state: claimed, claimable, locked (XP to go), "Arrives in update".
- Claiming is one tap; rewards are granted by the server under `mastery:<monster>:<level>` (idempotent).
- Attack rows show the Coin price next to eligibility so players can plan their Coins.
