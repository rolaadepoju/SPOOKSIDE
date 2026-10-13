# Ranked season reward plan

What a Ranked season gives by peak rank, how it escalates without recolouring one item eight times, when it is granted and what it costs to make. Back to [[EARLY_ACCESS_CONTENT_SLICE]]. Ladder and RP: [[RANKED_SYSTEM]] (unchanged by this plan). Season rollover: `Seasons/RankedSeasonRollover` (economy branch).

Tags: LOCKED / BASELINE CANDIDATE / PLACEHOLDER / NEEDS TELEMETRY / PRODUCT DECISION REQUIRED.

## 1. What is fixed

| Rule | Status |
|---|---|
| Ladder: Bronze III … Diamond I, Master, Nightmare, Spookside Legend; Legend is top N of the season among players above a minimum RP (direction UNRESOLVED) | LOCKED shape ([[RANKED_SYSTEM]] §2) |
| RP formula, Night Fare, protections | LOCKED structure, not touched here |
| Season rewards by peak rank go through the reward ledger | LOCKED ([[RANKED_SYSTEM]] §4) |
| No Ranked reward gives power, RP, MMR, queue priority or any match advantage | LOCKED |
| Whether Ranked season rewards include Coins | UNRESOLVED ([[ECONOMY]] §18); this plan recommends **no** (§5) |

## 2. Philosophy (BASELINE CANDIDATE)

- **Signal achievement honestly.** Ranked rewards are the only cosmetics that claim competitive skill, so they are only earned in Ranked and never sold.
- **Escalate by category, not by colour.** Each step up the ladder adds a *different kind* of item: profile marks at the bottom, an in-match item in the middle, presentation at the top. The tier seal stamp is the only item that changes ink by tier, and it is one stamp, not the whole reward.
- **One season sigil.** Every season has a sigil (S1: the wax seal shared with the Midnight Mail pass) carried by that season's Ranked items. Old seasons' items stay equippable forever as a record.
- **Lower ranks still get something real.** Every Ranked player who plays a real season gets a stamp; Silver adds a frame; Gold adds a pumpkin skin. Bronze and Silver players are most of the ladder; their rewards are small but genuine and on theme.
- **Readability first.** No Ranked skins (they would put a rank signal on the silhouette and tempt recolour ladders). In-match Ranked items are limited to the pumpkin skin (seen by its owner, [[PUMPKIN_AND_SOCIAL_COSMETICS]] §1.1) and the opt-in Nightmare eyelight.
- **Recurring prestige items** (built once, earned again each season): the Master plinth, the Nightmare eyelight and bloom, the Legend's moon. A player who reaches Nightmare in S3 for the first time gets the same Nightmare items the S1 Nightmares got; the season-stamped items (seal, frame, pumpkin, titles) record *when*.

## 3. Ladder (BASELINE CANDIDATE; peak rank, cumulative)

A player receives their peak tier's items **and** every lower tier's non-stamp items. Stamps and titles: only the peak one (lower ones would be clutter).

| Peak tier | New at this tier | Kind | In match? |
|---|---|---|---|
| Any (≥ 10 Ranked matches after placements, PLACEHOLDER) | **Season Contender stamp** (S1 sigil, plain ink) | 2D | no |
| Bronze | **Bronze seal** (tier stamp) | 2D | no |
| Silver | Silver seal + **Season banner frame** | 2D | no (profile, Top 3) |
| Gold | Gold seal + **Season Seal Pumpkin** | 3D | yes (owner's view, podium trophy) |
| Platinum | Platinum seal + **Seal Stamp podium effect** (season sigil) | VFX | results only |
| Diamond | Diamond seal + **title "S1 Diamond"** | 2D | name line |
| Master | Master seal + title "S1 Master" + **Carved Plinth** podium (recurring) | VFX | results only |
| Nightmare | Nightmare seal + title "S1 Nightmare" + **Nightmare eyelight** and **Nightmare Bloom** podium (recurring) + animated frame | VFX, 2D | eyelight: yes, opt-in |
| Spookside Legend | Legend seal + title "S1 Legend" + **Legend's Moon** podium (recurring) + Legend animated frame + name on the Hub's **Moon Wall** (Hub lane, POST-EA) | VFX, 2D, Hub | results, Hub |

Examples: a Gold peak gets the Gold seal, the Season frame and the Season Seal Pumpkin. A Nightmare peak gets the Nightmare seal, the frame, the pumpkin, the Seal Stamp podium, the Carved Plinth, the Nightmare eyelight and bloom, the animated frame and the "S1 Nightmare" title.

**Watch item (NEEDS TELEMETRY):** a visible Nightmare eyelight in a 16-player FFA can invite dogpiling on that player. It is opt-in; if Nightmare players who equip it lose noticeably more, keep it as a profile/results-only item.

## 4. When rewards are granted (PRODUCT DECISION REQUIRED)

| Option | How | Pros | Cons |
|---|---|---|---|
| **A. On reaching the tier (recommended)** | Grant a tier's items the first time the season peak reaches it; Legend at season end (it is a final top-N) | Players use and show the items during the season; motivation mid-season; peak rank never falls inside a season, so it is equivalent to "by peak" | One ledger key per tier (`rankedSeason:<SeasonId>:<tier>`) instead of the single end-of-season key the architecture names today (`rankedSeason:<SeasonId>:<UserId>`) |
| B. At season end by peak | One grant at rollover | Matches today's key; simplest | Rewards arrive after the season they celebrate; nothing to chase visibly mid-season |

Either way the grant is idempotent, keyed and server-side; history lives in `Ranked.History` (peak rank per season).

## 5. No Coins from Ranked (BASELINE CANDIDATE)

- Ranked players already earn Coins per match (with the Ranked XP multiplier on XP).
- Rank-scaled Coins pay the best players the most, the cohort that already holds surplus (the ranked-focused main ends S1 with the largest surplus outside the grinder scenarios in [[CONTENT_ECONOMY_SCENARIOS]] §4).
- Cosmetic-only rewards keep Ranked about prestige, not farming.

## 6. Ranked preseason (if Ranked ships at EA)

2D only, buildable before EA ends: Preseason tier seals (9 stamp variants on one sheet) and titles for Master, Nightmare and Legend ("Preseason Nightmare"…). Recurring prestige items start with S1, so preseason players are not given a permanent advantage in rare items for a short, unbalanced first season.

## 7. Production per season (BASELINE CANDIDATE)

| Item | Per season | Built once |
|---|---|---|
| Seal stamps (8 tiers + Contender), one sheet | 9 stamps (2D) | |
| Season banner frame + animated variant | 2 (2D) | |
| Season Seal Pumpkin | 1 pumpkin skin (3D, LOW–MEDIUM) | |
| Seal Stamp podium (season sigil) | 1 (VFX) | |
| Titles | 4 (Diamond, Master, Nightmare, Legend) | |
| Carved Plinth, Nightmare Bloom, Legend's Moon podiums | | 3 (VFX, S1) |
| Nightmare eyelight | | 1 (S1, needs Eyelight approval; fallback: Nightmare banner frame) |

About 6 producer-days a season after S1 (model: [[ASSET_PRODUCTION_BACKLOG]] §4). It does not scale with the roster.

## 8. Risks

| Risk | Mitigation |
|---|---|
| Lower ranks feel worthless | Contender stamp for real participation, frame at Silver, pumpkin at Gold; every item shares the season sigil so a Gold player's set looks like part of the same season, not a lesser copy |
| Collusion to reach reward tiers | Solo queue for FFA Ranked and capped contribution (LOCKED, [[RANKED_SYSTEM]] §6); rewards add no new incentive beyond rank itself |
| Recolour fatigue | Only the seal stamp changes ink by tier |
| Spookside Legend undefined | Its rewards wait for the Legend rule; until then the top reward is Nightmare |
| AFK/boosted accounts | AFK protection blocks positive RP (LOCKED); rewards read peak rank only |
