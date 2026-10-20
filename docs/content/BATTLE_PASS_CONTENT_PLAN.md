# Battle Pass content plan

How a 50-tier season pass is filled without 50 unique 3D assets, the Season 1 theme, its tier table, pass policies and casual catch-up hooks. Back to [[EARLY_ACCESS_CONTENT_SLICE]]. Pass shape: [[ECONOMY]] §8 (`Economy/PassConfig` and `Seasons/PassBuilder` on the economy branch; `Seasons/BattlePass` is in `src/shared`).

Tags: LOCKED / BASELINE CANDIDATE / PLACEHOLDER / NEEDS TELEMETRY / PRODUCT DECISION REQUIRED. This plan does not change the pass XP formula, the tier count or the Free-track Coins.

## 1. What is fixed

| Rule | Status |
|---|---|
| Free + Premium tracks; cosmetic/progression only; owning Premium never changes the Pass XP rate | LOCKED |
| A pass can never grant an attack or anything competitive (`BattlePass.validate`, `RewardClaim.problems`) | LOCKED |
| 50 tiers × 1,800 Pass XP (flat) | BASELINE CANDIDATE |
| Free track: 100 Coins every 5th tier (1,000 a season) | PLACEHOLDER (economy lane) |
| Premium track pays **no Coins** while "can Coins be bought with Robux?" is UNRESOLVED | LOCKED until that decision |
| Season length 56 days | PLACEHOLDER |

Simulated progress (BALANCE_REPORT, NEEDS TELEMETRY): regular finishes around **day 47**, engaged **day 29**, grinder **day 19**; a casual player ends around **tier 18** (P10–P90 16–24), a new player around **tier 16**.

## 2. Philosophy (BASELINE CANDIDATE)

**Free track.** Everyone who plays gets real things, front-loaded so casual players reach the good ones: the Free pumpkin skin at tier 12 and the Free emote at tier 16 sit inside the casual P10–P50 range. Above that the Free track keeps a reason to continue (the Free Finishes at tier 30, the finisher title at tier 50). About half the Free tiers carry a reward; an empty tier is better than junk.

**Premium track.** Every tier carries something on theme. The value is concentrated in four headline skins placed at tiers **1, 15, 30 and 50**: a buyer gets one immediately, a casual buyer (about tier 18) gets two, a regular player gets all four around day 47. No Coins, no XP boosts, no Ranked anything.

**Headline rewards.** Four monster skins (one per launch monster this season), two premium pumpkin skins, one victory pose, one podium effect, one eyelight, universal emotes.

**Tier cadence.** In the full plan, something visible (skin, pumpkin skin, emote, pose, podium, eyelight, Finish) every 5 Premium tiers or less; 2D rewards (banners, titles, stamps) in between. The lean plan has two longer gaps (tiers 20–30 and 35–45).

**Duplicates and filler.** No item appears twice. No Pass XP boosters, "mystery" rewards or currency on Premium. The filler is the season's **Stamp Sheet**: one illustrated artboard cut into stamps, which completes as a collection on the profile. It is cheap (about 0.15 producer-days a stamp) and coherent, which is the difference between filler and a set.

**Theme coherence.** Every item belongs to the season's theme; the season sigil also marks that season's Ranked rewards.

**Roster rule.** Four headline skins a season whatever the roster size; with more than four monsters they rotate. "Every monster gets a pass skin at least every other season" only holds up to eight monsters. Beyond that the yearly fairness rule takes over (every monster gets a new non-Robux skin each year, [[MONSTER_SKIN_CONCEPTS]] §5), and a new monster debuts with a pass skin in its launch season or the next.

## 3. Pass at Early Access (PRODUCT DECISION REQUIRED)

**Recommendation: no Battle Pass at EA day 1.** EA runs as a **Preseason** (Coin shop, Mastery, events, Ranked preseason if Ranked ships). **Season 1 starts when every tier's content is live and has passed QA.**

Why: a 50-tier pass bought for Robux with thin content is the worst first impression a cosmetic-only game can make, and the content model shows the S1 pass is about 40–55 producer-days of work by itself ("Season 1 pass" package, [[ASSET_PRODUCTION_BACKLOG]] §4). The preseason also gives the first real telemetry on Pass XP rates before money is involved. At the assumed 2 producer-equivalents, S1 can start about 12 weeks after EA (lean, mid-January 2027) or 16 (full, mid-February); at 3, about 8–10 weeks ([[CONTENT_ECONOMY_SCENARIOS]] §3).

If the developer wants a pass at EA anyway: run a **Free-only Preseason track** (no Premium purchase) built from preseason 2D content and the Hallows' Eve free-chain items (not the event shop's Coin pumpkin), and keep Premium for S1.

## 4. Season 1: **Midnight Mail** (BASELINE CANDIDATE)

**Fantasy.** The neighbourhood's night post office reopens. Letters to and from monsters travel after dark by lantern light and paper moth; some letters bite, some get lost and haunt the streets, and the most important parcel in town is, of course, the pumpkin.

**Why it fits year-round.** Mail has no season. It turns the UI language itself (Midnight Paper & Ink: paper, ink, stamps, wax seals) into the theme, it is cute-creepy without Halloween props, and it works in winter or spring.

**Key visuals.** Plum wax seals (the S1 sigil), twine, circular ink postmarks with crooked lettering, envelopes with curled flaps, paper moths, crooked mailboxes with raised flags, lantern-lit sorting walls of pigeon-holes. Palette: plum wax, bone-cream paper, ink teal-black, oiled leather, a little brass.

**Originality guardrail.** No delivery-witch-on-a-broom image (a well-known film reference): the Witch is the dead-letter *clerk*, a creature under a hat stamping envelopes, never a girl courier.

**Headline skins** ([[MONSTER_SKIN_CONCEPTS]] §4):

| Tier | Skin | Monster | Class |
|---|---|---|---|
| 1 | Dead Letter Clerk | Witch | Costume |
| 15 | Parcel Post | Skeleton | Costume |
| 30 | Lost Letter | Ghost | Costume |
| 50 | Night Courier | Werewolf | Remake |

**Pumpkin skins:** Wax-Sealed Pumpkin (premium 5), Parcel Pumpkin (free 12, "THIS SIDE BOO"), Dead Letter Pumpkin (premium 37).
**Emotes:** Lick and Stamp (premium 7), Special Delivery (free 16), Return to Sender (premium 25, full plan).
**Victory pose:** Signed, Sealed (premium 35). **Podium effect:** Moth Mail (premium 20). **Eyelight:** Sealing Wax, a deep plum-violet glow (premium 10, if eyelights ship; check against Hex Gust magenta).
**Banners:** Postage Sheet, Sorting Office, Moth Mail Night, Airmail Border, Wax and Wick, Midnight Route (premium); Dead Letter Drawer, Postmark (free).
**Titles:** Postmarked, Wrong Address, First Class, Express Post (premium); Pen Pal, Letter Opener, Night Post, Midnight Mail (free). No title shares a name with another pass item.
**Finishes:** Carbon Copy (Dead Letter Clerk), Special Handling (Parcel Post), Airmail (Lost Letter) on Premium; Postage Paid for all four default skins on Free tier 30 (full plan).

**Hub dressing implications** (Hub lane owns the Hub; Blender-authored props only, art bible §17): the Battle Pass station becomes a Midnight Mail sorting desk with a pigeon-hole wall, mail sacks, a crooked postbox and letter garlands strung between lamps; a small ambient flock of paper moths around one lantern (low particle count, off on LOW quality). Dressing stays out of walking lanes and adds no glowing orange.

**Map dressing implications** (Crooked Suburb seasonal layer, separate from gameplay geometry, art bible §9): mail sacks and letter bundles on porches (nothing pumpkin-sized or pumpkin-shaped, since the Parcel Pumpkin is an objective skin), leaning mailboxes with raised flags, letter garlands between lamp posts *above* the play lanes, one postbox landmark at the plaza edge. New props on the shared kit atlas where possible; no collision added inside play lanes; nothing that reads as a pumpkin or glows orange. The map intro could flutter letters past the moon (presentation lane's call).

## 5. Season 1 tier table (full plan)

`P` = Premium, `F` = Free. "100 C" is the config's Free-track Coin tier (PLACEHOLDER). Lean-plan substitutions follow the table.

| Tier | Premium | Free |
|---|---|---|
| 1 | **Skin: Dead Letter Clerk** (Witch) | Stamp: S1 Postmark |
| 2 | Title: Postmarked | — |
| 3 | Stamp | Title: Pen Pal |
| 4 | Banner: Postage Sheet | — |
| 5 | **Pumpkin: Wax-Sealed** | 100 C |
| 6 | Stamp | — |
| 7 | **Emote: Lick and Stamp** | Stamp |
| 8 | Stamp | Banner: Dead Letter Drawer |
| 9 | Stamp | — |
| 10 | **Eyelight: Sealing Wax** | 100 C + Stamp |
| 11 | Stamp | — |
| 12 | Banner: Sorting Office | **Pumpkin: Parcel Pumpkin** |
| 13 | Stamp | — |
| 14 | Title: Wrong Address | Stamp |
| 15 | **Skin: Parcel Post** (Skeleton) | 100 C |
| 16 | Stamp | **Emote: Special Delivery** |
| 17 | Stamp | — |
| 18 | Banner: Moth Mail Night | Stamp |
| 19 | Stamp | — |
| 20 | **Podium: Moth Mail** | 100 C |
| 21 | Stamp | — |
| 22 | Finish: Carbon Copy (Dead Letter Clerk) | Title: Letter Opener |
| 23 | Stamp | — |
| 24 | Title: First Class | Stamp |
| 25 | **Emote: Return to Sender** | 100 C |
| 26 | Stamp | — |
| 27 | Banner: Airmail Border | — |
| 28 | Stamp | Stamp |
| 29 | Stamp | — |
| 30 | **Skin: Lost Letter** (Ghost) | 100 C + **Finishes: Postage Paid** (all four defaults) |
| 31 | Stamp | — |
| 32 | Stamp | Banner: Postmark |
| 33 | Finish: Special Handling (Parcel Post) | — |
| 34 | Stamp | Stamp |
| 35 | **Victory pose: Signed, Sealed** | 100 C |
| 36 | Stamp | — |
| 37 | Banner: Wax and Wick (subtle animated) | — |
| 38 | Stamp | Title: Night Post |
| 39 | Banner: Midnight Route | — |
| 40 | Finish: Airmail (Lost Letter) | 100 C |
| 41 | Stamp | — |
| 42 | Title: Express Post | Stamp |
| 43 | Stamp | — |
| 44 | Stamp | — |
| 45 | **Pumpkin: Dead Letter Pumpkin** | 100 C |
| 46 | Stamp | — |
| 47 | Stamp | — |
| 48 | Stamp: Sheet Complete (gilded) | — |
| 49 | Stamp | — |
| 50 | **Skin: Night Courier** (Werewolf) | 100 C + Title: Midnight Mail |

**Counts.** Premium: 4 skins, 3 Finishes, 2 pumpkin skins, 2 emotes, 1 pose, 1 podium effect, 1 eyelight, 6 banners, 4 titles, 26 stamps. Free: 10 Coin tiers, 1 pumpkin skin, 1 emote, 4 Finishes, 2 banners, 4 titles, 9 stamps; 25 Free tiers carry a reward.

**Lean plan:** Night Courier (tier 50) is a Costume instead of a Remake; Premium tiers 22, 25, 33 and 40 become stamps (about 0.6 producer-days not counted in the model); Free tier 30 keeps only its Coins. If eyelights are rejected or fail validation, tier 10 becomes a banner.

**What a casual player gets** (tier 18): Free: pumpkin skin, emote, a title, a banner, stamps and 300 Coins. Premium buyer: two skins (Witch, Skeleton), a pumpkin skin, an emote, the eyelight, three banners and two titles.

## 6. Pass policies

| Policy | Recommendation | Status |
|---|---|---|
| Late Premium purchase | Grants every Premium tier already reached | BASELINE CANDIDATE |
| Season exclusivity | Pass items are season exclusives, labelled as such *before* purchase. The season is long and finishable by a regular player with about a week to spare | BASELINE CANDIDATE |
| Returning pass items | After at least a year, a past season's items may return as a "Back Issue" track earned by play (never sold cheaper than the original effort). No return at all is also defensible | PRODUCT DECISION REQUIRED |
| **Tier skips for Robux** | **Not while the Free track pays Coins and Robux-for-Coins is unresolved**: buying tiers would buy the Free track's Coins, which is selling Coins by another name. Even after that is resolved, recommend none in the first seasons (pressure monetization, small gain) | PRODUCT DECISION REQUIRED |
| "Last chance" pressure | No countdown pop-ups or repeated end-of-season nags; one end-of-season notice | BASELINE CANDIDATE |
| Gifting the Premium pass | Future; needs Roblox policy review | NEEDS ROBLOX MARKET REVIEW |
| Premium price | Not decided here | NEEDS ROBLOX MARKET REVIEW + PRODUCT DECISION |

## 7. Casual catch-up content hooks (no new XP formula)

Casual players reach about 36% of the pass (tier 18). The goal is not to get them to 50; it is to get them to the Free track's mid rewards and a premium buyer's third skin without pressure.

| Option | How | Manipulation risk | Fit |
|---|---|---|---|
| **Season Route** (S1: *Delivery Route*) | A season-long quest chain of about 8 steps (play matches with any monster, Top 8 finishes, possession time), each paying Pass XP through the existing challenge path; never expires inside the season; done at the player's own pace | Lowest: no deadline inside the season, no streak | **Recommended first** |
| **Rested bonus** (*Lantern Oil*) | Days away bank a Pass XP bonus on the next few matches (capped, e.g. 3 days' worth) | Low: rewards returning, never punishes absence; grinders gain nothing | **Recommended second**; it changes effective Pass XP, so it needs the economy lane and new profile fields |
| Late-season challenge sets | An extra weekly set in the final two weeks | Moderate: end-of-season pressure | Acceptable later, if telemetry shows a late-season drop-off |
| Event quest chains | Windowed quests that pay Pass XP | Higher: event FOMO | Use for events, not as catch-up |
| Robux tier skips | — | High, and blocked (§6) | Rejected |
| Streak bonuses | Bonus for consecutive days | High: punishes missed days (Daily is claim-next for this reason) | Rejected |
| Double-XP weekends as catch-up | — | Helps grinders most | Rejected as catch-up |

Sizing (PLACEHOLDER, economy lane's call). A Route pays *every* player, not only casual ones.

| Route size | Casual player | Regular player's completion | Verdict |
|---|---|---|---|
| 12 tiers (21,600 Pass XP) | tier 18 → about 30 | day 47 → about day 36 | Too big: below the economy's 40–56-day target |
| 6 tiers (10,800 Pass XP) | tier 18 → about 24 | day 47 → about day 41 | About right |

Keep the Route at about 6 tiers. Let the rested bonus, which only helps players who were away, close the rest. Both need the economy lane to re-run the pass targets. No catch-up exists in code today ([[ECONOMY]] §8 lists it as UNRESOLVED).

## 8. Later seasons (BASELINE CANDIDATE)

- **Theme candidates:** *Lamplighters* (the guild that lights the neighbourhood's lanterns), *Paper Puppet Theatre* (cut-card puppets and toy stages), *Night School* (chalk, satchels and a very strict bell). Each must pass the year-round test: it would make sense in March.
- **Content per season (steady, full plan):** 4 headline skins (3 Costume + 1 Remake), 7 Finishes (3 premium + 4 free), 3 pumpkin skins (2 premium + 1 free), 3 universal emotes (2 premium + 1 free), 1 pose, 1 podium effect, 1 eyelight, 8 banners, 8 titles, about 35 stamps. Lean: 4 Costume headline skins, no Finishes, 3 pumpkin skins, 2 universal emotes (1 premium + 1 free), 6 banners, 24 stamps.
- **Universal animation cap:** once the roster passes eight, at most two universal emotes or poses a season across the pass and the shop together; the rest become signature items.

## Art status (Blender stage)

The 16 fitted pass pieces (7 skins, 4 emotes, 3 result poses, 2 READY animations) are AUTHORED in Blender and listed for upload in `assets/skin_manifests/pass_skins_upload.json` and `pass_clips_upload.json`; nothing is uploaded and no row is FINAL. Review sheets, rebuild commands, the one registry (`src/shared/Catalog/PassArt.luau`) and the honest weaknesses: `docs/art/battle_pass/BATTLE_PASS_ART.md`.
