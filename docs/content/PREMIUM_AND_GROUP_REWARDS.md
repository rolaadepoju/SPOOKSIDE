# Premium, group and founder rewards

Roblox Premium benefits, the RolaWorks group reward and an Early Access founder reward. Back to [[EARLY_ACCESS_CONTENT_SLICE]]. Claim mechanics: [[PLATFORM_AND_META_SERVICES]] §8 (keys `premium:<YYYY-MM>`, `premium:welcome`, `group:rolaworks:<id>`, promo keys). Values: `Economy/MetaRewardConfig` (economy branch).

Tags: LOCKED / BASELINE CANDIDATE / PLACEHOLDER / NEEDS TELEMETRY / PRODUCT DECISION REQUIRED.

## 1. What is fixed

| Rule | Status |
|---|---|
| Premium and group rewards are cosmetic or modest Coins; never an RP multiplier, stronger attack, XP or Pass XP boost, matchmaking priority or Ranked advantage | LOCKED ([[PRODUCT_BLUEPRINT]] §11, enforced by `RewardClaim.problems`) |
| Membership is a fresh server fact, never stored; only claims are saved | LOCKED |
| Premium: 150 Coins a month + 100 welcome (about 1% of a regular player's Coins) | PLACEHOLDER (economy lane) |
| Group: 250 Coins once (founding reward) | PLACEHOLDER (economy lane) |

## 2. Roblox Premium (BASELINE CANDIDATE)

| Option | Value to the player | Risk | Verdict |
|---|---|---|---|
| Small monthly Coins (current config) | A perk, not a requirement (simulated Premium players unlock attacks and finish the pass on the same days) | Adds slightly to surplus; harmless at this size | **Keep** (economy lane's number) |
| One-time welcome cosmetic | A visible thank-you | None at 2D scale | **Add**: the *Rooftop Moon* banner (a moon over crooked rooftops, silver-ink trim) |
| A cosmetic every month | Recurring reason to stay subscribed | Premium-only collection pressure on kids, a monthly production commitment | **No** |
| Public Premium badge or stamp | Status | Shames non-Premium players; "pay to look important" | **No**; Premium shows only on the Premium screen |
| Extra Locker preset slots | Convenience | Paywalls a quality-of-life feature | **No**; presets for everyone when built |
| Premium-only eyelight or Finish line | Exclusive look | Splits the catalog by subscription | **No** beyond the one welcome item |
| XP, Pass XP, RP, matchmaking or attack perks | — | Pay-to-win | **Forbidden** (LOCKED) |

**Recommendation:** monthly Coins as configured + one welcome banner. Premium screen copy talks about thanks and the banner, never about Ranked, speed or power ([[SCREEN_STATE_CONTRACTS]] already requires this).

## 3. RolaWorks group reward (BASELINE CANDIDATE)

A one-time, meaningful community reward, never a daily farming chest.

| Candidate | Why | Cost | Roster scaling | Verdict |
|---|---|---|---|---|
| **Porchlight Pumpkin** (pumpkin skin: carved like a little lit house with windows and a round door, a brass letterbox slot, a woven welcome-mat band; stem untouched) | The game's icon, desirable, in every match for its owner and on the podium for everyone | LOW–MEDIUM (one pumpkin skin) | none | **Recommended** |
| Porch Wave (universal emote) | Social, visible to others | MEDIUM, and a new version for every future monster | grows | Strong second; held back by its forever cost |
| Lantern Street (banner) | Visible on the profile card | LOW | none | Good, less desirable |
| Good Neighbor (title) | Cheap, friendly | LOW | none | Add-on only |
| Porch Lamp (stamp) | Collection | LOW | none | Add-on only |

**Recommendation:** the **Porchlight Pumpkin**, granted once under the existing group key. Keep it after a player leaves the group (revoking a cosmetic is punitive and complicates ownership). Content preference for the economy lane: replace the 250 group Coins with this cosmetic, or at least never raise them; Coins are the one thing grinders already have too many of.

## 4. Early Access founder reward (BASELINE CANDIDATE: yes, small)

**Should SPOOKSIDE grant one?** Yes, if it stays a thank-you and never becomes a pressure tool.

| Question | Answer |
|---|---|
| **Eligibility** | Any account that reaches **Level 2** during the **first 60 days after EA launch** (PLACEHOLDER length; a fixed date announced on day 1, independent of the Season 1 date, which is gated on QA and unknown). Level 2 is about 300 XP: two or three official matches, possibly helped by a Daily claim. Custom games grant no XP, so they can't qualify anyone. It keeps the reward to people who actually played without becoming a grind |
| **Reward** | The **First Night** stamp (with an "Earned" postmark) and the **First Night** title. Profile and name line only: nothing in-match, no skin, no pumpkin skin |
| **Messaging** | Day 1: "Reach Level 2 before (date) to receive the First Night stamp and title: a thank-you for being here at the start." On grant: "You were here for SPOOKSIDE's first nights. Thank you. This stamp is yours forever." |
| **No pressure** | The end date is announced once on day 1 and shown on the reward's info card. No countdown timers, no "last chance" pop-ups, no push notifications about it expiring |
| **Permanence** | Permanent. Never sold, never gifted, never re-run. Each anniversary (the *First Night* event) gives everyone who plays that week a *different* anniversary stamp, so newcomers have their own version of the moment |
| **Grant path** | A promo campaign (e.g. `promo:FirstNight`) with `opensAt`/`closesAt` and `minLevel = 2`: conditions `Entitlements/PromoRewards` already checks, so no new code. (A literal "3 official matches" condition would be new code.) |

**Why not more:** a founder *skin* or in-match item would split every future lobby into founders and everyone else forever, and turn a thank-you into scarcity marketing. A stamp and a title are a quiet, honest record.

## 5. Promo and creator codes (BASELINE CANDIDATE)

Codes grant 2D cosmetics only (a stamp, a banner), never Coins, never anything in-match, never anything also sold. Each code has a window and a key; creator campaigns get their own stamp so a creator's community has a shared mark.
