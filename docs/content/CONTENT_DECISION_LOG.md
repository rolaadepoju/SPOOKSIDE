# Content decision log

Every recommendation the content lane makes, the constraints it inherits, the decisions only the developer can make, and the flags it raises for other lanes. Back to [[EARLY_ACCESS_CONTENT_SLICE]]. Project-wide decisions: [[DECISION_LOG]].

**Nothing on this page is approved yet.** BASELINE CANDIDATE entries become decisions when the developer approves them; then they are recorded in [[DECISION_LOG]] with their canonical page.

## 1. Inherited constraints (LOCKED; this lane does not change them)

| Constraint | Source |
|---|---|
| Cosmetic-only monetization; all monsters free; no paid stats, abilities or stronger monsters | [[PRODUCT_BLUEPRINT]] §11, [rig-contract.md](../art/rig-contract.md) §14 |
| One equipped attack; attacks are sidegrades; unlocks are Mastery + Coins only; no Robux/Premium/group/promo/pass path to an attack | [[PRODUCT_BLUEPRINT]] §6, [[DECISION_LOG]] "Attack unlocks are Mastery plus Coins" |
| Skins never change hull, collision, carry point, sockets or ragdoll; telegraphs dominate; no large emissive in reserved colours; objective orange reserved in play | rig contract §1, §8, §10, §11; art bible §5 |
| Crooked & Candlelit; carved-light eyes; the Curl; painted vinyl; anti-slop rules | [art-bible.md](../art/art-bible.md) §1–4, §10 |
| Final visible assets are Blender-authored meshes | art bible §17 |
| Figma before production UI; Midnight Paper & Ink | [[FIGMA_UX_MAP]] |
| Custom grants nothing; idempotent ledger with provenance | [[PLAYER_DATA_AND_PROGRESSION]] §5, §7 |
| Premium and group rewards: cosmetic or modest Coins, never power | [[PRODUCT_BLUEPRINT]] §11 |
| Battle Pass: Free + Premium, no power; Premium track pays no Coins while Robux-for-Coins is unresolved | [[ECONOMY]] §8 |
| Year-round identity; Halloween is a seasonal layer | [[PRODUCT_BLUEPRINT]] §1 |
| The roster scales to 8, 12, 20+ | [[PRODUCT_BLUEPRINT]] §5 |
| Upload, publish and Robux decisions need explicit developer approval | CLAUDE.md |

## 2. Recommendations (BASELINE CANDIDATE)

| # | Recommendation | Why | Rejected alternatives | Page |
|---|---|---|---|---|
| C-01 | EA ships a **day-1 floor**; "EA content complete" arrives in weekly drops by the end of week 4 | The October 18–21 date leaves about a week; Mastery content is timed to when players arrive | Delay EA for content (the developer's call); ship half-made skins | [[EARLY_ACCESS_CONTENT_SLICE]] §3–4 |
| C-02 | **No Battle Pass at EA day 1**; a Preseason; S1 starts when its pass passes QA (about 8–11 weeks after EA at assumed capacity) | A thin paid pass is the worst first impression; the S1 pass alone is about 45–55 producer-days | Premium pass on day 1; Free-only preseason track (acceptable fallback) | [[BATTLE_PASS_CONTENT_PLAN]] §3 |
| C-03 | **No rarity tiers**; source stamps, skin craft classes and availability labels instead | Avoids rarity inflation and simulator look; honest value signals | 3-tier, 4-tier rarity | [[COSMETIC_SYSTEM_PLAN]] §4 |
| C-04 | Skin craft classes: Finish / Costume / Remake / Heirloom; craft parity (an earnable skin of the top class sold for Robux each season) | Explains price by work; keeps the best art earnable | Single "skin" class | [[MONSTER_SKIN_CONCEPTS]] §1 |
| C-05 | **Eyelights** as a new category | Carved-light signature; cheapest wanted sink; works on every monster | none yet (PRODUCT DECISION, §3) | [[COSMETIC_SYSTEM_PLAN]] §3.1 |
| C-06 | Profile badges are called **Stamps**; season pass stamps form one Stamp Sheet | On-theme collection, cheap filler with meaning; no schema change | Loading screens, sprays | [[COSMETIC_SYSTEM_PLAN]] §3.2 |
| C-07 | **Finishes** as `SkinCatalog` variants (`variantOf`) | Repeatable sink that grows with every skin | Separate cosmetic category | [[COSMETIC_SYSTEM_PLAN]] §3.4 |
| C-08 | Pumpkin skins show as **the viewer's own skin** on the objective, and as each Top 3 player's trophy on the podium | The objective never changes look mid-match | Carrier's skin (post-EA test only); match-wide pick | [[PUMPKIN_AND_SOCIAL_COSMETICS]] §1.1 |
| C-09 | Attack cosmetic VFX: none in EA or S1; earliest S2 as an impact-frame-only flourish, Mastery 10 first | Highest readability risk; fragments with every attack | EA attack VFX | [[COSMETIC_SYSTEM_PLAN]] §8 |
| C-10 | Trails: S2 at the earliest, Dash-only, strict caps | Clutter at 16 players | EA trails | [[COSMETIC_SYSTEM_PLAN]] §9 |
| C-11 | Universal emotes and poses capped at about two a season once the roster passes eight | Their cost grows with every monster | Many universal animations | [[COSMETIC_SYSTEM_PLAN]] §2.1 |
| C-12 | Mastery 1–10 structure (one meaningful reward a level; Finish at 7 instead of a skin at 6; eyelight at 9 instead of a podium effect; Inkwork skin at 10; **no Coins**) | Attachment without a second pass; about 8 producer-days per future monster | Placeholder `REWARD_PLAN` (two skins + podium per monster) | [[MASTERY_REWARD_PLAN]] §3 |
| C-13 | **Inkwork** is every monster's Mastery 10 skin family | Consistent prestige that scales to 20+ monsters | Bespoke Mastery skins per monster | [[MONSTER_SKIN_CONCEPTS]] §3 |
| C-14 | Season 1 theme **Midnight Mail**; four headline skins at tiers 1/15/30/50; full tier table | Year-round, on-UI-brand; a casual buyer gets two skins | Halloween-themed S1 | [[BATTLE_PASS_CONTENT_PLAN]] §4–5 |
| C-15 | Casual catch-up: a season-long **Route** first, a **rested bonus** second | Least manipulative | Tier skips, streaks, double-XP weekends | [[BATTLE_PASS_CONTENT_PLAN]] §7 |
| C-16 | Ranked rewards escalate by **category** (stamp, frame, pumpkin, podium, title, Nightmare eyelight, Legend moon), no skins, **no Coins** | Prestige without recolour ladders or farming | Tiered recolours of one skin; rank-scaled Coins | [[RANKED_REWARD_PLAN]] §2–3, §5 |
| C-17 | Premium: monthly Coins as configured + one welcome banner; no monthly cosmetic, no public Premium badge, no QoL paywall | Modest and non-shaming | Premium-only collections | [[PREMIUM_AND_GROUP_REWARDS]] §2 |
| C-18 | RolaWorks group reward: **Porchlight Pumpkin** (once, kept after leaving) | Desirable, roster-independent, one-time | Porch Wave emote (forever roster cost), Coins | [[PREMIUM_AND_GROUP_REWARDS]] §3 |
| C-19 | Founder reward **yes**: First Night stamp + title for 3 official matches before S1; no countdowns; never sold or re-run | A thank-you, not scarcity marketing | Founder skin; no founder reward | [[PREMIUM_AND_GROUP_REWARDS]] §4 |
| C-20 | Permanent Coin catalog; featured shelf is merchandising only; event items return yearly; no event currency | No Coin FOMO; one currency | Rotating limited Coin shop | [[COIN_SINK_PLAN]] §3, [[COSMETIC_SYSTEM_PLAN]] §10 |
| C-21 | 24-hour Coin undo for unused purchases | Kind to a young audience | No refunds | [[COIN_SINK_PLAN]] §3 |
| C-22 | Content sources (Mastery, Ranked, founder, group, events, codes) pay **no Coins** | Every Coin paid is a Coin the shop must absorb | Coin rewards everywhere | [[COIN_SINK_PLAN]] §2 |
| C-23 | Accept grinder surplus as pre-saved; never wallet caps, fees, taxes or rerolls | Content can't absorb it without bloat; taxes hurt everyone | Coin decay, repair fees | [[CONTENT_ECONOMY_SCENARIOS]] §8 |
| C-24 | Attack content: 0 at day 1, 4 early in the preseason, 4 mid in S1, 4 specialist in S2; alternatives keep the monster's signal colour and differ by telegraph shape | Matches the economy's twelve; readable threats | Many attacks at EA | [[EARLY_ACCESS_CONTENT_SLICE]] §5 |
| C-25 | Release cadence: small weekly, notable fortnightly, big seasonally; no weekly 3D skins | Sustainable at 2–3 producer-equivalents | Weekly skin drops | [[EARLY_ACCESS_CONTENT_SLICE]] §8 |
| C-26 | Shared materials: Finishes swap only the colour map; a pumpkin kit atlas; one VFX flipbook sheet; season sprite sheets | Memory and draw calls, as the Crooked Suburb kit proved | Unique textures per variant | [[ASSET_PRODUCTION_BACKLOG]] §5 |

## 3. Decisions only the developer can make (PRODUCT DECISION REQUIRED)

| Decision | Recommendation |
|---|---|
| Does the EA date hold, and with what content? | Hold it with the day-1 floor if needed; reach EA content complete by week 4 |
| Battle Pass at EA? | No; Preseason, S1 when the pass content passes QA |
| Approve the Eyelight category | Yes, after Studio validation of the palette |
| Approve Finishes, Stamps naming, banner frames | Yes |
| Pumpkin skin display model | Viewer's own + podium trophy |
| Can Coins be bought with Robux? | No, at least through Season 1 |
| Robux shop at EA day 1? | None; Premium pass and a small Showcase from S1 |
| Robux cosmetics: separate catalog or dual-priced? | Separate, with craft parity |
| Battle Pass tier skips for Robux | No (blocked while the Free track pays Coins) |
| Pass items returning later ("Back Issue") | Allow after at least a year, earned by play; or never: either is defensible |
| Ranked reward grant timing | On reaching the tier (needs per-tier ledger keys) |
| Spookside Legend rule | Needed before its rewards can be designed in detail |
| Founder window | EA launch to S1 start, announced on day 1 |
| Group reward: replace the 250 Coins? | Replace with the Porchlight Pumpkin (economy lane's config) |
| Mastery Stars after Mastery 10 | Yes, display-only, post-EA |
| Catch-up mechanic | The Route first; the rested bonus with the economy lane |
| Gifting | Post-EA with guardrails |
| Production capacity | State it, so the lean or full plan can be chosen |

## 4. Needs telemetry

Want rates and category appeal; exact Coin prices inside bands; real Mastery and pass pace by cohort; whether mains spend on account-wide items; real producer-days per item; mobile memory with 16 different skins; Nightmare eyelight dogpiling; every tripwire in [[CONTENT_ANALYTICS_PLAN]] §4.

## 5. Needs Roblox market review

Premium pass Robux price; direct cosmetic and bundle Robux prices; gifting and pass-gifting rules; current paid-random-item and regional policy (SPOOKSIDE sells no random items, but free drops would need review).

## 6. Flags for other lanes

| Lane | Flag |
|---|---|
| **Economy** | (1) The 49,000 grinder surplus already assumes twelve alternative attacks; with four early alternatives at EA it would be about 93,000 before cosmetics. (2) A *pure* one-monster main reaches Mastery 10 around day 27 by the economy's own numbers; "about two months" is the favourite-half-the-time regular. (3) The "grinder unspent ≤ 20,000" playtest target is not reachable by content without bloat (needs about 109,000 Coins of new content a season); suggest targets on the P75 balance and the regular cohort's backlog. (4) Proposed `MasteryConfig.REWARD_PLAN` update ([[MASTERY_REWARD_PLAN]] §3.1). (5) An `Eyelight` price band (1,500–2,500 proposed). (6) Free-track Coin tiers make Robux tier skips a Coin sale. (7) Prefer cosmetics over Coins for group and Ranked rewards. (8) Catch-up Route and rested bonus sizing |
| **Presentation** | Default victory pose per monster is P0 for Top 3; the Top 3 shows each player's pumpkin skin as a trophy prop; podium effect rules ([[PUMPKIN_AND_SOCIAL_COSMETICS]] §6) |
| **Hub / tutorial UX** | Shop and Locker placement and naming (the Curio Cabinet is a placeholder); S1 Battle Pass station dressing; the Ranked Moon Wall; emote rules in the Hub |
| **Attack / gameplay** | Alternative attack counts and pacing; twelve concepts; signal-colour-by-monster rule ([[EARLY_ACCESS_CONTENT_SLICE]] §5) |
| **Capture / Hoard** | Team-mode pumpkin skins and team colours vs eyelights are open; nothing here constrains those modes |
| **Art** | Calibration items first ([[ASSET_PRODUCTION_BACKLOG]] §7); Werewolf costume budget (7,946 of 8,000 triangles already used) |

## 7. Integration notes

- **Base.** The requested base `integration/full-production @ 539083d` is not on the remote (it is presumably the local integration session's unpushed commit). This lane branched from the remote tip `8bc248c`. It only **adds** files under `docs/content/` and `tools/content-economy/`, so it merges onto `539083d` without conflicts.
- **Index pages deliberately not edited** to avoid conflicts with the parallel lanes: when integrating, add a link to [[EARLY_ACCESS_CONTENT_SLICE]] in `docs/00_HOME.md` (Architecture or a new Content section) and, once the developer approves entries in §2, record them in `docs/decisions/DECISION_LOG.md`.
- **Links that resolve after the economy integration:** [[ECONOMY]], [[BALANCE_REPORT]] (`docs/architecture/ECONOMY.md`, `docs/balance/BALANCE_REPORT.md` on `cloud/economy-and-balance`).
- **Files and areas this lane did not touch:** `src/` (all of it, including `src/server`, `src/client`, `src/shared/Economy`, `Profile`, `Match`, `Ranked`, `Routing`, `Meta`, `Challenges`, `Seasons`), `art/`, `assets/`, `tools/blender/`, `docs/journal/SESSION_JOURNAL.md`, and every existing doc.
- **Generated tables** in these pages come from `node tools/content-economy/run.mjs --write`; `--check` fails when they are stale.
