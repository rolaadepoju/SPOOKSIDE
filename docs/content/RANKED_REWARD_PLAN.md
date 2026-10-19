# Ranked season reward plan

What a Ranked season gives by peak rank, how it escalates without recolouring one item eight times, when it is granted and what it costs to make. Back to [[EARLY_ACCESS_CONTENT_SLICE]]. Ladder and RP: [[RANKED_SYSTEM]] (unchanged by this plan). Season rollover: `Seasons/RankedSeasonRollover`; per-tier grants: `Entitlements/PromoRewards` (both in `src/shared`).

Tags: LOCKED / BASELINE CANDIDATE / PLACEHOLDER / NEEDS TELEMETRY / PRODUCT DECISION REQUIRED.

## 1. What is fixed

| Rule | Status |
|---|---|
| Ladder: Bronze III … Diamond I, Master, Nightmare, Spookside Legend; Legend is top N of the season among players above a minimum rating (direction UNRESOLVED) | LOCKED shape ([[RANKED_SYSTEM]] §2) |
| Rating formula (Elo-style; RP and Night Fare are superseded), protections | LOCKED structure, not touched here |
| Season rewards by peak rank go through the reward ledger | LOCKED ([[RANKED_SYSTEM]] §4) |
| No Ranked reward gives power, rating, MMR, queue priority or any match advantage | LOCKED |
| Whether Ranked season rewards include Coins | UNRESOLVED ([[ECONOMY]] §18); this plan recommends **no** (§5) |

## 2. Philosophy (BASELINE CANDIDATE)

- **Signal achievement honestly.** Ranked rewards are the only cosmetics that claim competitive skill, so they are only earned in Ranked and never sold.
- **Escalate by category, not by colour.** Each step up adds a *different kind* of item: a profile mark for everyone, then a frame, a podium effect, a pumpkin skin and a title, then presentation pieces at the top. The tier seal stamp is the only item that changes ink by tier, and it is one stamp, not the whole reward.
- **Set thresholds by share of players, not tier names.** The economy lane's Ranked simulation ends a season roughly: Bronze 10%, Silver 16%, Gold 22%, Platinum 26%, Diamond 15%, Master 9%, Nightmare 2% (BALANCE_REPORT, synthetic, NEEDS TELEMETRY). That makes Gold and above about 74% of Ranked players, Platinum and above about 52%, Diamond and above about 26% and Master and above about 11%. A reward meant to be prestigious sits at Diamond or higher. Once real distributions exist, re-anchor each reward to its target share.
- **One season sigil.** Every season has a sigil (S1: the wax seal shared with the Midnight Mail pass) carried by that season's Ranked items. Old seasons' items stay equippable forever as a record.
- **No in-match rank signal to other players.**
  - No Ranked skins and no Ranked eyelights: a visible rank mark in a 16-player FFA invites dogpiling and recolour ladders.
  - The only in-match Ranked item is the pumpkin skin, and only its owner sees it in a match ([[PUMPKIN_AND_SOCIAL_COSMETICS]] §1.1). Everyone sees it on the podium, which is the results screen, not live play.
- **Recurring prestige items** are built once and earned again each season: the Carved Plinth, Nightmare Bloom, Legend's Moon and the animated Nightmare and Legend frames. Season-stamped items (seal, frame, pumpkin, titles) record *when*.
- **Lower ranks still get something real.** Every Ranked player who plays a real season gets a stamp, and most get the season frame. The items share the season sigil, so a Gold set reads as part of the same season, not a lesser copy.

## 3. Ladder (BASELINE CANDIDATE; peak rank, cumulative)

A player receives their peak tier's items **and** every lower tier's non-stamp items. Stamps and titles: only the peak one (lower ones would be clutter).

| Peak tier (simulated share at or above) | New at this tier | Kind |
|---|---|---|
| Any (≥ 10 Ranked matches after placements, PLACEHOLDER) | **Season Contender stamp** (S1 sigil, plain ink) | 2D |
| Bronze, Silver | **Tier seal** stamp | 2D |
| Gold (~74%) | Gold seal + **Season banner frame** | 2D |
| Platinum (~52%) | Platinum seal + **Wax Press** podium effect (season sigil) | VFX |
| Diamond (~26%) | Diamond seal + **Season Seal Pumpkin** + title **"S1 Diamond"** | 3D, 2D |
| Master (~11%) | Master seal + title "S1 Master" + **Carved Plinth** podium (recurring) | VFX |
| Nightmare (~2%) | Nightmare seal + title "S1 Nightmare" + **Nightmare Bloom** podium and the animated **Nightmare frame** (both recurring) | VFX, 2D |
| Spookside Legend (top N) | Legend seal + title "S1 Legend" + **Legend's Moon** podium and the animated **Legend frame** (recurring) + name on the Hub's **Moon Wall** (Hub lane, POST-EA) | VFX, 2D, Hub |

Examples:

- **Gold peak:** the Gold seal and the Season frame.
- **Nightmare peak:** the Nightmare seal, the Season frame, the Wax Press, the Season Seal Pumpkin, the Carved Plinth, the Nightmare Bloom, the Nightmare frame and the "S1 Nightmare" title.

**Spookside Legend** items are designed and built with S1 so they are ready, but they are only granted once the Legend rule exists. Until then the ladder tops out at Nightmare.

## 4. When rewards are granted (PRODUCT DECISION REQUIRED)

The code already supports per-tier grants. `Entitlements/PromoRewards` campaigns can require a Ranked season and a minimum season-peak rank (`seasonId`, `minPeakRankOrder`). Its own example key is `season:S1:Gold`, and [[PLATFORM_AND_META_SERVICES]] §8 lists the same promo key pattern. So no new key scheme is needed.

| Option | How | Pros | Cons |
|---|---|---|---|
| **A. Claimable on reaching the tier (recommended)** | One campaign per tier (`season:S1:Gold`…), open for the season. A player claims a tier's items the first time their season peak reaches it. Legend opens at season end (it is a final top N) | Players use and show the items during the season; motivation mid-season. Peak never falls inside a season, so this equals "by peak" | Nine small campaigns per season to configure |
| B. At season end by peak | One grant at rollover | Simplest | Rewards arrive after the season they celebrate; nothing to chase visibly mid-season |

Either way the grant is idempotent, keyed and server-side. History lives in `Ranked.History` (peak rank per season).

## 5. No Coins from Ranked (BASELINE CANDIDATE)

- Ranked players already earn Coins per match (with the Ranked XP multiplier on XP).
- Rank-scaled Coins would pay the best players the most, and that cohort already holds a surplus: the ranked-focused main has one of the largest surpluses in [[CONTENT_ECONOMY_SCENARIOS]] §5.
- Cosmetic-only rewards keep Ranked about prestige, not farming.

## 6. Ranked preseason (if Ranked ships at EA)

2D only, buildable during the preseason: Preseason tier seals (nine stamp variants on one sheet) and titles for Master, Nightmare and Legend ("Preseason Nightmare"…). Recurring prestige items start with S1, so preseason players don't get a permanent head start on rare items from a short, unbalanced first season.

## 7. Production (BASELINE CANDIDATE)

| Item | Per season | Built once (S1) |
|---|---|---|
| Seal stamps (8 tiers + Contender), one sheet | 9 stamps (2D) | |
| Season banner frame | 1 (2D) | |
| Animated Nightmare and Legend frames | | 2 (2D) |
| Season Seal Pumpkin | 1 pumpkin skin (3D, LOW–MEDIUM) | |
| Wax Press podium (season sigil) | 1 (VFX) | |
| Titles | 4 (Diamond, Master, Nightmare, Legend) | |
| Carved Plinth, Nightmare Bloom, Legend's Moon podiums | | 3 (VFX) |

That is about 6 producer-days a season after S1 at the PLACEHOLDER effort numbers (9 × 0.15 + 0.5 + 1.5 + 2 + 0.4, [[ASSET_PRODUCTION_BACKLOG]] §1). It does not scale with the roster.

## 8. Risks

| Risk | Mitigation |
|---|---|
| Lower ranks feel worthless | A Contender stamp for real participation and a frame at Gold, which most Ranked players reach. Every item shares the season sigil |
| Rewards too easy to be prestige | Thresholds set by share of players (§2), re-anchored to real distributions after the first season |
| Collusion to reach reward tiers | Solo queue for FFA Ranked ([[RANKED_SYSTEM]] §1, §6) and capped contribution ([[RANKED_SYSTEM]] §3); rewards add no new incentive beyond rank itself |
| Recolour fatigue | Only the seal stamp changes ink by tier |
| Spookside Legend undefined | Its items wait for the Legend rule; until then the top reward is Nightmare |
| AFK or boosted accounts | AFK protection blocks positive rating (LOCKED); rewards read peak rank only |
