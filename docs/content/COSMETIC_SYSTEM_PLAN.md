# Cosmetic system plan

The framework every SPOOKSIDE cosmetic fits into: categories, what each one is for, rarity, naming, readability rules, events, Locker metadata and preview standards. Back to [[EARLY_ACCESS_CONTENT_SLICE]]. Concepts: [[MONSTER_SKIN_CONCEPTS]], [[PUMPKIN_AND_SOCIAL_COSMETICS]]. Production: [[ASSET_PRODUCTION_BACKLOG]].

**Status tags** (used in every docs/content page):

- **LOCKED**: inherited from a canonical doc ([[PRODUCT_BLUEPRINT]], [rig-contract.md](../art/rig-contract.md), [art-bible.md](../art/art-bible.md), [[MONSTER_AND_ATTACK_EXPANSION]], [[ECONOMY]]). This lane does not change them.
- **BASELINE CANDIDATE**: this lane's recommended structure. Becomes a decision when the developer approves it ([[CONTENT_DECISION_LOG]]).
- **PLACEHOLDER**: a number or name that will change.
- **NEEDS TELEMETRY**: only Early Access data can settle it.
- **PRODUCT DECISION REQUIRED**: the developer has to choose; the recommendation is stated.

This is a plan. It changes no runtime schema, catalog or config.

## 1. Principles

| Rule | Status |
|---|---|
| Cosmetics are visual only. No stat, cooldown, range, hitbox, movement, XP/RP rate or matchmaking effect, from any source. | LOCKED ([[PRODUCT_BLUEPRINT]] §11, rig contract §1, §14) |
| A skin never changes hull, collision, carry point, gameplay sockets or ragdoll behaviour; telegraphs always dominate cosmetics. | LOCKED (rig contract §1, §8, §10, §11) |
| No large emissive areas in reserved signal colours: red (Pounce), magenta (Hex Gust), yellow (Collapse), cyan (Phase), the orange→red fuse range. Glowing saturated pumpkin orange belongs to the objective during play. | LOCKED (rig contract §11, art bible §5) |
| Final visible cosmetics are Blender-authored meshes (skins, pumpkin skins, props). Code-built geometry only for previews' placeholders and tests. | LOCKED (art bible §17) |
| Final UI and 2D cosmetic art (banners, stamps, titles' type treatment, icons) come from Figma, Midnight Paper & Ink. | LOCKED ([[FIGMA_UX_MAP]]) |
| Ownership and equip are server-validated against the catalog; clients only ask. | LOCKED ([[MONSTER_AND_ATTACK_EXPANSION]] §5) |
| No paid random items of any kind. Direct purchase only. | LOCKED for this plan (brief), see [[COIN_SINK_PLAN]] §9 |
| Every cosmetic answers: why players want it, how they earn it, what it costs to make, its economy role, its readability risk, how it scales with the roster, its EA priority (§2). | BASELINE CANDIDATE |

## 2. Category framework

Production cost is LOW / MEDIUM / HIGH (detail in [[ASSET_PRODUCTION_BACKLOG]] §1). "Roster" says whether the cost multiplies with every monster added.

| Category | Runtime home (`src/shared`) | Why players want it | How earned | Cost | Economy role | Readability risk | Roster | EA priority |
|---|---|---|---|---|---|---|---|---|
| **Monster skins** (Costume, Remake, Heirloom classes) | `SkinCatalog` | Identity; the most visible thing a player owns | Shop (Coins), Mastery 10, Pass, events | HIGH | Headline sink and pass headline | MEDIUM: silhouette, value, colour | per monster | HIGH VALUE (Mastery 10 + 2 shop in preseason) |
| **Skin Finishes** (repaint of an existing skin) | `SkinCatalog` (variant of a skin) | Personalise the skin you already love | Shop, Mastery 7, Pass | LOW | Repeatable, scales with every skin | LOW–MEDIUM: value separation | per skin | HIGH VALUE |
| **Pumpkin skins** | `CosmeticCatalog` `PumpkinSkin` | The game's icon, in every match and on the podium | Shop, Pass, Ranked, events, group, milestone | LOW–MEDIUM | Account-wide sink, roster-independent | HIGH: it is the objective ([[PUMPKIN_AND_SOCIAL_COSMETICS]] §1) | flat | MUST (2 at EA; floor 1) |
| **Eyelights** (proposed) | new category | The carved-light signature, made personal | Shop, Mastery 9, Pass | LOW–MEDIUM (depends on the route, §3.1) | Potentially the cheapest wanted sink | MEDIUM: must avoid reserved colours | flat (route A) or per monster (route B) | HIGH VALUE once validated (§3.1) |
| **Emotes** | `CosmeticCatalog` `Emote` (4 slots) | Social downtime, personality | Mastery 5, Pass, shop, group candidate | MEDIUM | Mid sink | LOW–MEDIUM: audio, spam | universal ones per monster | HIGH VALUE |
| **Victory poses** | `CosmeticCatalog` `VictoryPose` | Top 3 moment in front of 16 players | Default, Mastery 8, Pass, shop | MEDIUM | Mid–high sink | LOW (results only) | universal ones per monster | HIGH VALUE: one default per monster in the preseason, after the Mastery set (a custom clip isn't required at EA) |
| **Podium effects** | `CosmeticCatalog` `PodiumEffect` | Winning looks earned | Shop, Pass, Ranked | MEDIUM | High sink, account-wide | MEDIUM: flashes, camera | flat | HIGH VALUE |
| **Titles** | `CosmeticCatalog` `Title` | Say something about yourself; prove achievement | Mastery, Ranked, Pass, milestones, events, founder, shop | LOW | Cheap early rewards; small sink | LOW | flat | MUST |
| **Banners** | `CosmeticCatalog` `Banner` | Player card on profile and Top 3 | Shop, Mastery 3, Pass, events, Premium | LOW–MEDIUM | Low sink | LOW | flat | MUST |
| **Stamps** (UI name for profile badges) | `CosmeticCatalog` `ProfileBadge` (3 slots) | Collect and show; achievements | Mastery, Ranked, Pass sheet, events, founder, shop | LOW | Collection; small sink | LOW (badge spam if overused) | flat | MUST |
| **Banner frames** (proposed) | new category, or baked into banners | Show a Ranked/Mastery achievement on any banner | Ranked, Mastery 10 | LOW | None (earned only) | LOW | flat | S1 (with Ranked) |
| **Trails** (restrained) | not in catalog | Movement flair | Shop, Pass | MEDIUM | Sink | HIGH at 16 players | per monster for fitted variants | POST-EA, S2 at the earliest (§9) |
| **Attack VFX variants** | `CosmeticCatalog` `AttackVFX` | Flair on your signature move | Earned only (per-attack milestone, later the pass); never sold | HIGH | Sink, but fragments with every new attack | HIGHEST: telegraph identity | per attack | Avoid in EA and S1 (§8) |
| **Card art** (future) | not in catalog | Tarot-style monster card on the profile | Mastery, Pass | LOW–MEDIUM (renders + frame) | Collection | LOW | per skin | POST-EA idea only |

Quantities per release: [[EARLY_ACCESS_CONTENT_SLICE]] §4. Concept briefs: [[MONSTER_SKIN_CONCEPTS]] and [[PUMPKIN_AND_SOCIAL_COSMETICS]].

### 2.1 Account-wide or monster-specific (BASELINE CANDIDATE)

- **Account-wide** (works on every monster, now and future): pumpkin skins, eyelights bought in the shop, titles, banners, stamps, podium effects, universal emotes and poses.
- **Monster-specific**: skins, finishes, signature emotes, signature poses, Mastery eyelights.
- Account-wide content is the **roster-independent sink**. One-monster mains want little of the other monsters' items, so as the roster grows past four, account-wide items carry more of their spending ([[CONTENT_ECONOMY_SCENARIOS]] §9).
- **Universal animations are not free.** Every universal emote or pose needs a version per monster, so its cost grows with the roster and every new monster inherits a backfill bill (generated table in [[ASSET_PRODUCTION_BACKLOG]] §3). Rule: keep universal animations to at most about two per season once the roster passes eight; make the rest monster-specific.

## 3. Proposed category changes (PRODUCT DECISION REQUIRED)

### 3.1 Eyelights (new)

**What:** a cosmetic that changes the glow of the monster's carved-light eyes (and the Witch's grin), keeping the eye shape of the equipped skin.

**Why it fits:** carved-light eyes are SPOOKSIDE's signature (art bible §1), and every skin already ships its eyes on a separate emissive material.

**The technical catch (TO VALIDATE before any eyelight is promised).**

- The face materials use an emissive mask with `EmissiveTint` and `EmissiveStrength`, verified for the kit atlas and the monster faces ([crooked-suburb-kit.md](../art/environment/crooked-suburb-kit.md), [ghost-production.md](../art/ghost/ghost-production.md)).
- Every launch face bakes a *saturated* emissive colour: Werewolf amber, Witch candle-yellow, Ghost mint, Skeleton ember.
- A tint multiplies that colour. Multiplying can't turn amber into lavender or green, and violet over ember comes out near dark red, which is a reserved colour.

There are two possible routes:

| Route | How | Cost | Risk |
|---|---|---|---|
| **A. Neutral mask + tint** | Re-bake each monster's face emissive once as a neutral (near-white) mask; the default look becomes a default tint; each eyelight is a tint + strength pair | One re-bake per monster, then LOW per eyelight; flat with the roster after that | Pale masks blew out to white at the importer's emissive strength (Ghost, Skeleton lessons); needs per-eyelight strength tuning |
| **B. Swapped face texture** | Each eyelight ships a small face texture per monster | LOW per texture, but per monster per eyelight: grows with the roster | Memory and uploads; still needs palette checks |

Until one route passes on all four monsters, by day and night at phone size, eyelights are **not a day-1 item**. They are a preseason candidate.

**Design space: colour plus pattern.** Hue alone gives about eight safe options (below), and three of those sit close to reserved colours. So an eyelight is a *colour plus a pattern*: a solid glow, a core with a lighter rim, or a two-tone split. Patterns need route A with a gradient mask, or route B.

**Vetted palette (PLACEHOLDER, every entry needs a readability check):**

| Eyelight | Read | Risk to check |
|---|---|---|
| Candle Amber | warm default family | none (Werewolf and Skeleton defaults) |
| Bone Cream | soft, old | blow-out to white |
| Moon Lavender | cool, calm | none |
| Violet | deep, eerie | contrast at night |
| Moss Green | earthy | none |
| Sage | pale green | close to the Ghost's mint |
| Rose Quartz | soft pink | distance from Hex Gust magenta |
| Old Gold | rich warm | distance from Collapse yellow |

**Named eyelights in the plan:**

- **Mastery 9 (monster-only *patterns*, never sold in the shop):** *Wolfsbane* (violet core, cream rim), *Sage Hex* (sage two-tone), *Wisp* (lavender core, pale rim), *Bone Candle* (cream core, amber rim).
- **S1 pass:** *Sealing Wax* (plum-violet; check against magenta).
- **Shop:** from the palette above.

There is no Ranked eyelight: Ranked avoids in-match rank signals ([[RANKED_REWARD_PLAN]] §2).

**Never:**

- red, magenta, yellow, cyan, orange, or anything a tester confuses with them;
- animation or flicker faster than 3 Hz;
- any team colour, once team modes define them. Team identity must never depend on eye colour.

**If rejected or infeasible:** the shop loses a cheap sink, and Mastery 9 falls back to a second Mastery banner.

**Schema implication** (future, not done here): a new `Eyelight` category and a per-monster slot in `Loadout.Cosmetics`.

### 3.2 Stamps (rename in UI only)

`ProfileBadge` stays the runtime category with its three slots. Players see **Stamps**: postage-style marks collected on a Stamp Album page of the profile and shown in three slots on the player card. Achievement stamps (Mastery, Ranked, founder) carry an "Earned" postmark; decorative ones do not. No schema change.

### 3.3 Banner frames (new, S1)

A frame layered over any banner: Ranked season frames, the Mastery 10 gilded frame. It lets an achievement show without forcing the banner art. Fallback without a schema change: Ranked banners are complete banners with the frame baked in (less flexible, more banner art).

### 3.4 Skin Finishes (SkinCatalog extension)

A Finish is a skin entry that reuses an existing skin's mesh with a new colour map. Proposed extra fields: `variantOf` (the skin it repaints) and `class` (`Finish`). Finishes of default skins need no ownership of anything; finishes of other skins require owning the base skin ([[COIN_SINK_PLAN]] §4).

### 3.5 Rejected categories

| Idea | Why not |
|---|---|
| Wings, capes that extend the silhouette, back bling | Breaks the soft envelope and silhouette reads (rig contract §10); "massive wings" are on the avoid list |
| Auras, body glows | Large emissive areas; fights telegraphs and the objective |
| Pets / companions | Clutter at 16 players, carry-clearance conflicts, animation cost per monster |
| Footprint decals, ground trails | Clutter in play lanes with 16 players |
| Nameplate styles | The nameplate is a gameplay socket; its read must stay uniform |
| Voice packs, announcer packs | Audio spam and moderation risk for a 9–15 audience |
| Hub housing / porch decoration | Scope: a separate product, not a cosmetic category |
| Coloured chat tags | Moderation and readability; titles cover the identity need |

## 4. Rarity (BASELINE CANDIDATE: no rarity tiers)

| Option | UI | Perceived value | Player psychology | Production burden |
|---|---|---|---|---|
| **No rarity; source and craft class** | Item cards carry a source stamp (§5) and, for skins, a plain craft-class label | Value comes from what the item is and where it came from | Honest: a 4,000-Coin Costume and a 10,000-Coin Remake differ visibly in work | Lowest: nothing to keep consistent across seasons |
| 3-tier rarity | Colour-coded borders | Inflates over time ("everything is purple") | Pushes players to chase colour, not taste | Every item needs a tier argument |
| 4-tier rarity (Common…Legendary) | Generic simulator look | Strongest inflation; looks like every other Roblox game | Encourages "fake rarity" marketing | Highest; invites loot-box style framing |

**Recommendation:** no rarity. Show three honest signals instead:

1. **Source stamp** (§5): where it came from.
2. **Craft class** for monster skins only: *Finish* (repaint), *Costume* (new outfit pieces on the existing body), *Remake* (re-sculpted within the envelope), *Heirloom* (the most authored: new secondary-motion bones, unique eye construction, idle-only presentation flourishes). It explains price and effort, not scarcity.
3. **Availability**: Always available / Season exclusive (named season) / Returns yearly (event) / Earned (Mastery, Ranked, milestone) / Founder.

This keeps Midnight Paper & Ink free of rainbow borders ("badge spam" is on the art bible's avoid list) and keeps the Coin shop from feeling like a simulator.

## 5. Source stamps (BASELINE CANDIDATE)

A small stamped mark on the item card (Figma owns the art):

| Source | Stamp |
|---|---|
| Coin shop | none (the default) |
| Monster Mastery | the monster's sigil (paw, hat, curl, skull) |
| Battle Pass | the season postmark (S1: a wax seal) |
| Ranked | the rank seal with the season number |
| Event | the event's mark, plus "Returns yearly" |
| Founder / community | the First Night lantern |
| Milestone | a ribbon with the milestone name |
| Premium / group | the Premium or RolaWorks mark |

## 6. Naming rules (BASELINE CANDIDATE)

SPOOKSIDE names are memorable, playful, spooky and concise.

- 1–3 words. Item names ≤ 22 characters; titles ≤ 20.
- A concrete image beats an adjective: *Wax-Sealed Pumpkin*, not *Dark Pumpkin*.
- Gentle puns are welcome when a 9-year-old can read them: *Brim Reaper*, *Funny Bone*, *This Side Boo*.
- A standalone skin names the monster's personality, not its species: *Plush Prowler*, not *Plush Werewolf*.
- Inside a family, the family word plus the monster is fine, so sets read together: *Tallow* Wolf, *Tallow* Witch.

**Avoid:** rarity words (*Legendary, Epic, Ultra, Mythic*), adjective stacks (*Dark Shadow Night Wolf*), *Master* outside Ranked (it is a rank name), meme slang, real brands, people or franchises, and gore words (*slayer, butcher, blood*).

**Strong sample names:** Night Courier, Dead Letter Clerk, Lost Letter, Parcel Post, Plush Prowler, Wind-Up Bruiser, Tallow Witch, Taffy Shop, Dust Sheet, Bone China Bruiser, Hedge Hound, Hoarfrost Wolf, Husk Witch, Straw Boss, Wax-Sealed Pumpkin, Porchlight Pumpkin, Hallows' Lantern, Old Keeper, Moth Bloom, Candle Ring, Crooked Spotlight, Lick and Stamp, Lose Your Head, Taffy Stretch, Wrong Way Round, First Night, Good Neighbor, Porch Goblin.

## 7. Readability rules for every cosmetic (BASELINE CANDIDATE, built on LOCKED rules)

1. **Silhouette:** the monster stays identifiable in flat black at phone size; the pumpkin stays a squat round pumpkin.
2. **Colour:** no large emissive in reserved colours; no saturated glowing orange on anything but the objective.
3. **Value:** characters keep about 25% luminance separation from the night ground at the silhouette edge (art bible §13).
4. **Telegraph dominance:** no cosmetic is brighter, bigger or longer than the gameplay cue it sits near.
5. **Sixteen players:** judge every item in a 16-player lineup by day and night, at gameplay distance, on a phone-sized view.
6. **Quality tiers:** decoration reduces first on LOW; a cosmetic that cannot reduce cleanly is not shippable ([[CROSS_PLATFORM_REQUIREMENTS]]).
7. **Accessibility:** honours Reduced Flash, Reduced Camera Motion and Camera Shake; nothing flashes above 3 Hz; audio sits in its own category and can be muted.
8. **Audio:** cosmetic sounds are short (≤ 1 s for emotes in matches) and rate-limited per player.

## 8. Cosmetic attack VFX (BASELINE CANDIDATE: avoid in EA and Season 1)

Hard rule if they ever ship: timing, range, hitbox and telegraph shape, colour and duration stay identical. Only the flavour after the telegraph may change.

| Factor | Assessment |
|---|---|
| Production | HIGH: authored per attack (4 starters now, a planned 12 alternatives), each with telegraph and impact frames, plus LOW-tier fallbacks |
| Readability | The worst risk in the catalogue: a variant that makes Pounce or Hex Gust harder to read in a 16-player fight is a competitive problem, and a paid one looks like pay-to-hide-telegraphs |
| Scalability | Fragments with every new attack: each alternative multiplies the variant set |
| QA | Every variant needs a 16-player readability pass and an accessibility pass |
| Value | Real but narrow: only visible during your own attack |

**Recommendation:** none in EA or S1. Earliest S2, as a narrow "Impact Flourish" that restyles only the Ink Snap impact-frame shards *after a hit lands* (claw rakes, hex spirals, bone bursts, ectoplasm shapes), never the wind-up, telegraph or hit volume. Variants are per attack, so the first source is a per-attack milestone (server-counted uses of that attack in official matches), then the pass. Never sold for Robux: a paid telegraph-adjacent effect invites exactly the pay-to-hide-telegraphs suspicion above.

## 9. Trails (BASELINE CANDIDATE: post-EA, S2 at the earliest)

If they ship: Dash only, about 0.3 s, ground-hugging, low or no emissive in non-reserved colours, capped segment count, off on LOW quality, and never on the Ghost's Phase echo (that trail is a Phase readability cue). Expect strict readability review at 16 players; a trail that fails is cut, not tuned forever.

## 10. Live events and seasonal cosmetics (BASELINE CANDIDATE)

SPOOKSIDE is year-round. Halloween is one seasonal layer among several, never the identity (LOCKED, [[PRODUCT_BLUEPRINT]] §1).

| Moment | When | Fantasy | Content shape |
|---|---|---|---|
| **Hallows' Eve** | late October | the neighbourhood's biggest night out | Free quest chain (title, stamps, banner); event shop pumpkin; later years add a skin (Dust Sheet Ghost) |
| **Longest Night** | around the winter solstice | monsters light candles to call the moon back | Free quest chain; event shop pumpkin (Hoarfrost); Hoarfrost skins over the years |
| **Moth Moon** | spring | the paper-moth migration across the rooftops | Moth / Moon Garden family |
| **Firefly Fair** | summer | a night fair at the edge of the woods (ties to the planned Midnight Carnival map) | Midway family, fair pumpkin |
| **First Night** | EA anniversary | the night SPOOKSIDE opened | anniversary stamp, free for everyone who plays that week |
| **Full Moon nights** | one weekend a month | the Werewolf's favourite night; a monster spotlight | no new cosmetics; a featured-monster Mastery bonus through `EventCatalog` (economy lane's levers) |

Rules:

- **No event currency.** Events use free quest chains (cosmetics through the existing challenge and promo paths, plus Pass XP when a pass is running) and Coins. One currency keeps the economy readable.
- **Event items return yearly.** An event cosmetic missed this year comes back next year (free quest items as returning quests, shop items in the event shop). No "gone forever" event items, so no event FOMO.
- **The free path matters most:** every event has a free quest chain a casual player can finish in about 6–8 matches across the event.
- Event dressing in the Hub and maps is seasonal dressing kept separate from gameplay geometry (art bible §9), never glowing saturated orange near play lanes, and Blender-authored.
- Event bonuses (`LiveOps/EventCatalog`) never touch RP, Ranked, Customs or combat (LOCKED in the event catalog).

## 11. Locker content requirements: metadata every cosmetic needs (future schema, documented only)

Today `CosmeticCatalog.CosmeticDef` has `id`, `category`, `displayName`, `status` (`live` / `planned` / `retired`), `sources`, `starter`, `monster`, `attack`, `featureFlag`; `SkinCatalog.SkinDef` has `id`, `monster`, `displayName`, `template`, `starter`, `status`, `featureFlag`. Proposed additions (not implemented in this lane):

| Field | For | Meaning |
|---|---|---|
| `class` | skins | `Finish` / `Costume` / `Remake` / `Heirloom` (§4) |
| `variantOf` | finishes | skin id this repaints |
| `availability` | all | `always` / `seasonExclusive` / `returnsYearly` / `earned` / `founder` |
| `sourceDetail` | all | per source: shop price band and price; pass `season`, `tier`, `track`; Mastery `monster`, `level`; Ranked `season`, `minTier`; event id; promo key |
| `season` | seasonal items | season id it belongs to (S1…) |
| `set` | themed items | set id for Locker grouping and set pricing |
| `tags` | all | family, theme, colour family (search and filters) |
| `icon` | all | 2D icon asset id (Figma export) |
| `render` | 3D items | standard Locker render (asset id) |
| `previewTemplate` | 3D items | template name for the live Locker preview (as skins use `template`) |
| `readability` | 3D items and effects | QA sign-off record: date, reviewer, lineup pass (day/night/phone) |
| `qualityFallback` | effects | what LOW quality shows |
| `audio` | emotes, poses, podium | sound id and length |
| `releaseTag` | all | release it shipped in (`EA`, `PRE-2`, `S1`…) for analytics and patch notes |
| `sortOrder` | all | Locker and shop order |
| `localization` | all | display-name and description keys |

Ownership stays where it is: `Inventory.Skins` and `Inventory.Cosmetics` sets written only by the reward ledger; equip state in `Loadout` (`PerMonster` skin, `Cosmetics` slots). Rarity is deliberately absent.

## 12. Locker preview standards (BASELINE CANDIDATE, Figma owns the screens)

- **Live 3D preview** on the player's own monster (skins, finishes, eyelights, emotes, poses); turntable by drag, stick or swipe, never mouse-only ([[SCREEN_STATE_CONTRACTS]]).
- **Lighting presets:** Night lane (gameplay lighting), Dark edge, Candle pool. A skin that only looks good in the Locker light is not done.
- **Gameplay-distance toggle:** shows the item at match camera distance and phone size, so the player sees what others will see.
- **Compare with default** (hold to compare).
- **Pumpkin skins** preview as carried, loose on the ground, and in Lit Fuse (with the fuse glow running).
- **Podium effects and victory poses** preview on a podium stand-in with the full timing.
- **Card states:** Owned, Equipped, Price, How to earn (source + progress, e.g. "Mastery 7: 2,100 XP to go"), Season exclusive, Returns yearly, Arrives in update (for Mastery rewards whose content ships later).
- **No dark patterns:** no countdown timers on Coin items, no "only N left", no flashing "BUY".
