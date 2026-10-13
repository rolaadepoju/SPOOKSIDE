# Coin sink plan

How Coins stay worth earning: sink principles, the Coin shop, price bands, the grinder surplus, monetization boundaries and the no-paid-randomness rule. Back to [[EARLY_ACCESS_CONTENT_SLICE]]. Numbers: [[CONTENT_ECONOMY_SCENARIOS]]. Economy rules: [[ECONOMY]] §3, §7, §11 (economy branch).

Tags: LOCKED / BASELINE CANDIDATE / PLACEHOLDER / NEEDS TELEMETRY / PRODUCT DECISION REQUIRED. This plan sets no final prices and changes no earning formula.

## 1. Sink principles (BASELINE CANDIDATE)

| Good sink | Bad sink (never) |
|---|---|
| Desirable: players want the thing, not the act of spending | Repair fees, upkeep, durability |
| Visible: others see it, or the player sees it every match | Entry fees for Casual (or anything) |
| Identity-driven: about *my* monster, *my* card, *my* pumpkin | Arbitrary deletion: wallet caps, Coin decay, "taxes" |
| Optional: no competitive need | Loot boxes, eggs, crates or spins bought with anything |
| Repeatable enough: new items keep arriving, Finishes grow with every skin | Punitive rerolls (paying to re-roll a shop or a challenge) |
| Honest: the price matches the work and the item says where it comes from | "Pay Coins or wait" timers, fake inconvenience |
| Never required for competitive power | Stat power of any kind |

## 2. What Coins buy, and what never pays Coins

**Coins buy** (LOCKED): earned attacks (with their Mastery requirement, [[ECONOMY]] §7) and cosmetics. One spend transaction, `Meta/CoinSpend` (validate, grant, then debit; one ledger key per purchase).

**Content sources that should not pay Coins** (BASELINE CANDIDATE): Monster Mastery, Ranked season rewards, the founder reward, the group reward (prefer the Porchlight Pumpkin over the current 250 Coins), events, promo and creator codes. Every Coin they pay is a Coin the shop then has to absorb. Existing Coin faucets (matches, Daily, Playtime, challenges, the Free track's 100 every 5th tier, Premium) are the economy lane's and are not changed here.

## 3. The Coin shop (BASELINE CANDIDATE; Figma owns the screens)

Working name: **the Curio Cabinet** (PLACEHOLDER; the Hub lane owns Hub naming).

| Question | Recommendation |
|---|---|
| Permanent catalog or rotation? | **Permanent catalog.** Every Coin-priced item stays buyable for as long as it is live. Coin items never expire |
| Rotation? | A **featured shelf** refreshes weekly (PLACEHOLDER cadence) as merchandising only: new items, a monster spotlight, a family. Featured never means limited; everything on it is also in its category forever |
| New drops | Arrive with a "New" stamp for two weeks, then join their category |
| Event items | In the event shop during the event, returning every year ([[COSMETIC_SYSTEM_PLAN]] §10). The only Coin items with a window, and the window repeats |
| Direct purchase | Always. One item, one price, one tap and a confirm |
| Preview | Every item previews on the player's own monster with the Locker standards ([[COSMETIC_SYSTEM_PLAN]] §12), including a gameplay-distance view |
| Owned state | Owned items show "Owned" and an Equip button; they can't be bought again (`CoinSpend` refuses replays) |
| Duplicates | Impossible by design. Sets price only the parts not owned. If a reward source would grant an item already owned (an event quest returning next year), the item shows "Owned" and the source's other rewards still pay; no conversion into Coins |
| Sets | Themed sets (a family across monsters, a pass-free shop set) bought together at the sum of the unowned parts, no "bundle discount" pressure |
| Changed your mind | **Undo within 24 hours** if the item has not been used in a match: full Coin refund, once per item. Kind to a 9–15 audience; nothing to abuse |
| Wishlist | POST-EA: mark items; the shop notes when you can afford one. Valuable demand telemetry (preview → wishlist → purchase) |
| Gifting | POST-EA, see §7 |
| Prices | Stable. No Coin "sales" in EA; if sales ever happen they are rare, short and never countdown-driven |

**Composition of a drop** (from [[CONTENT_ECONOMY_SCENARIOS]] §8): mostly account-wide Medium items (pumpkin skins, eyelights, podium effects) and Finishes, a Costume or two as the headline, one Prestige skin a season, and a few 2D items. Universal emotes sparingly: they cost more with every monster.

## 4. Price bands (PLACEHOLDER; economy lane decides final values)

Four planning classes over the existing `Economy/CosmeticPricing` bands:

<!-- content-economy:begin price-bands -->
| Class | CosmeticPricing bands (PLACEHOLDER) | Coins | Regular play to earn | Regular weeks |
| --- | --- | --- | --- | --- |
| **Low** | Title, ProfileBadge, Banner | 500–1,500 | 0.7–2.0 h | 0.2–0.5 |
| **Medium** | Emote, PumpkinSkin, SkinRecolor, Eyelight | 1,500–3,500 | 2.0–4.7 h | 0.5–1.1 |
| **High** | VictoryPose, PodiumEffect, AttackVFX, SkinStandard | 2,500–6,000 | 3.4–8.1 h | 0.8–1.8 |
| **Prestige** | SkinPremiumEarnable | 8,000–12,000 | 10.8–16.2 h | 2.4–3.6 |

Regular player: 741 Coins/hour, about 3,323 Coins/week (all sources, balance report). "Eyelight" is this lane's proposed band; every other band is `Economy/CosmeticPricing` as published (PLACEHOLDER).
<!-- content-economy:end price-bands -->

| Class | Typical items | Who it is for |
|---|---|---|
| **Low** | titles, stamps, banners | everyone; a first purchase in the first session or two |
| **Medium** | pumpkin skins, emotes, Finishes, eyelights | the bread and butter; a regular buys one most weeks |
| **High** | victory poses, podium effects, Costume skins | a goal over one to two weeks |
| **Prestige** | Remake and Heirloom Coin skins | a month's goal; the season's flagship for mains and grinders |

Rules:

- A Finish of a skin costs less than the skin itself; a Finish of a non-default skin requires owning that skin.
- Price by work and desirability, never by artificial scarcity.
- Low and Medium items near the bottom of their bands, Prestige near the top: it keeps light spenders in and gives surplus holders somewhere to go ([[CONTENT_ECONOMY_SCENARIOS]] §6, §10).
- No Coin price above `MAX_COIN_PRICE` (50,000, economy config).

## 5. Attack unlocks vs cosmetics

In the simulation, regular players unlock their first alternative attack around day 5 (2,000 Coins) and their second around day 12. In this plan they become *eligible* about then, but no alternative ships until the attack lane is ready: no earlier than a few weeks into the preseason ([[EARLY_ACCESS_CONTENT_SLICE]] §5).

- **Before attacks arrive,** the early Coin shop carries the sink alone. By week 3 a regular player holds about 7,000–10,000 Coins.
- **After they arrive,** attacks compete with cosmetics. That is a fair choice for the player (attacks are sidegrades), as long as it is visible: the Attack Select and Mastery screens always show the Coin price next to the Mastery requirement.
- **Watch** (NEEDS TELEMETRY): the share of players eligible for an attack who have bought cosmetics but not the attack after 14 days ([[CONTENT_ANALYTICS_PLAN]] §3).

## 6. Surplus: what content can and can't do

From [[CONTENT_ECONOMY_SCENARIOS]] §1 and §10:

- **The gap.** At the current Coin earn rate and the assumed capacity, Coins outrun content. A regular player ends Season 1 holding about 27,000–31,000 Coins with nothing they want to buy.
- **What content can do:**
  - spend producer-days where they absorb the most (Finishes, pumpkin skins, eyelights once validated, podium effects, one Prestige skin a season);
  - price High and Prestige items toward the top of their bands;
  - never pay Coins from content sources;
  - add gifting later.
- **What content can't do:** close the gap alone without about twice the production capacity. The economy lane is asked to size the earn rate to sustainable content (fewer Coins in, never Coins deleted) and to re-express the red flag around players content can serve (the P75 balance, the regular cohort's backlog).
- **Grinders' wallets** are pre-saved for future drops.
- **One-monster mains:** their lever is account-wide items and Finishes for the skins they own.

## 7. Gifting (POST-EA, PRODUCT DECISION REQUIRED)

Buying a Coin-priced cosmetic for a friend is the one sink that grows with the community instead of the art team. Guardrails before it ships:

- Gift only items the recipient does not own; the recipient accepts or declines (declined gifts refund).
- Friends of at least a week (PLACEHOLDER), gifter at Level 15+ (PLACEHOLDER), a daily gift cap: makes alt-account Coin farming (Daily logins on alts gifted to a main) pointless.
- Never gift Coins, attacks, or Ranked, founder, Mastery or pass items.
- Needs a Roblox policy and moderation review (gift messages off, or fixed phrases only).

## 8. Monetization boundaries

| Question | Category | Recommendation and risk |
|---|---|---|
| Cosmetic-only; no stat, attack or Ranked advantage for Robux, Premium or group | **CAN DECIDE NOW** (already LOCKED) | — |
| No paid random items of any kind | **CAN DECIDE NOW** | §9 |
| Coin price bands as planning classes | **CAN DECIDE NOW** | §4 |
| Permanent Coin catalog, featured shelf as merchandising only, event items return yearly | **CAN DECIDE NOW** | §3 |
| No Coins from content sources (Mastery, Ranked, founder, events, codes) | **CAN DECIDE NOW** (economy lane agrees on config) | §2 |
| Exact Coin prices per item | **NEEDS TELEMETRY** | Start from band midpoints, move by purchase and wishlist data |
| Want rates, appeal, how fast each cohort saturates | **NEEDS TELEMETRY** | [[CONTENT_ANALYTICS_PLAN]] |
| Premium pass Robux price | **NEEDS ROBLOX MARKET REVIEW** | Compare similar-audience Roblox passes at the time; price for value at tier 18 (what a casual buyer gets), not tier 50 |
| Robux prices for direct cosmetics and bundles | **NEEDS ROBLOX MARKET REVIEW** | Same; no "starter pack" pressure bundles at EA |
| Gifting and paid-pass gifting rules | **NEEDS ROBLOX MARKET REVIEW** | §7 |
| **Can Coins be bought with Robux?** | **NEEDS USER PRODUCT DECISION** | **Recommend no, at least through Season 1.** If yes: attacks become semi-purchasable (the Mastery gate still holds, but the Coin half is bought), Coin prices start meaning money for a 9–15 audience, the surplus problem flips into a price-integrity problem, and Free-track Coins would make Robux tier skips a Coin sale. If it ever happens: no Coin packs bigger than a Prestige item, no discounts by volume, attacks keep their Mastery gate |
| Robux cosmetics: separate catalog or dual-priced items? | **NEEDS USER PRODUCT DECISION** | **Separate.** A small Robux "Showcase" per season and a Coin catalog with no item in both. Dual pricing creates an implicit Coin-to-Robux exchange rate. Craft parity rule: every season at least one earnable skin of the highest class sold for Robux ([[MONSTER_SKIN_CONCEPTS]] §1) |
| Robux shop at EA day 1 | **NEEDS USER PRODUCT DECISION** | **Recommend none at day 1.** The content is too thin to sell and a cash-grab first impression is hard to undo; introduce the Premium pass and the Showcase with Season 1 |
| Battle Pass tier skips for Robux | **NEEDS USER PRODUCT DECISION** | Blocked while the Free track pays Coins and Robux-for-Coins is unresolved ([[BATTLE_PASS_CONTENT_PLAN]] §6) |
| Pass items returning later | **NEEDS USER PRODUCT DECISION** | [[BATTLE_PASS_CONTENT_PLAN]] §6 |

## 9. No paid random items (LOCKED for this plan)

- No loot boxes, eggs, crates, spins, mystery bundles or "random skin" purchases, for Robux or Coins. Every purchase shows exactly what the player gets.
- Roblox exposes `PolicyService` information including whether paid random items are restricted for a player (`ArePaidRandomItemsRestricted`); SPOOKSIDE does not need it because it sells none.
- **Free randomized drops** (a random cosmetic from a free reward) are also not planned. If ever proposed, flag first: for a 9–15 audience even free randomness trains gambling-like habits; a free random drop that can be accelerated or rerolled with anything purchasable becomes a paid random item; odds disclosure and regional rules would apply; and random duplicates create pressure for conversion currencies. Direct, chosen rewards are preferred everywhere.
