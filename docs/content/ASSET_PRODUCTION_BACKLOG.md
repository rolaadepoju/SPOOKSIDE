# Asset production backlog

What the content plan costs to make, how a cosmetic goes from concept to release, how to keep variation cheap, and the prioritized Early Access backlog. Back to [[EARLY_ACCESS_CONTENT_SLICE]]. Pipeline foundations: [[CHARACTER_PIPELINE]], [rig-contract.md](../art/rig-contract.md) §15–16, [art-bible.md](../art/art-bible.md) §16–17, [crooked-suburb-kit.md](../art/environment/crooked-suburb-kit.md).

Tags: LOCKED / BASELINE CANDIDATE / PLACEHOLDER / NEEDS TELEMETRY / PRODUCT DECISION REQUIRED. Every effort number is PLACEHOLDER until the calibration items (§7) are built. Nothing here uploads, publishes or generates assets.

## 1. Production effort by category

LOW / MEDIUM / HIGH per dimension; days are producer-days per item (PLACEHOLDER, `tools/content-economy/inputs/content-plan.json`).

| Category | Modeling | Texturing | Rig compatibility | Animation | VFX | UI icon / render | QA | Overall | Days |
|---|---|---|---|---|---|---|---|---|---|
| Title | — | — | — | — | — | type treatment | copy and tone review | LOW | 0.1 |
| Stamp | — | 2D illustration (on a season sheet) | — | — | — | icon | low | LOW | 0.15 |
| Banner | — | 2D illustration on the master template | — | — | optional subtle loop | strip crop | low | LOW–MEDIUM | 0.5 |
| Eyelight | — | — | emissive material on every monster | — | tint + strength | swatch | MEDIUM: palette vs telegraph colours on all monsters, day and night | LOW | 0.25 |
| Pumpkin skin | LOW–MEDIUM (shell, stem, accessory) | shared pumpkin atlas | fuse anchor, carry volume | — | objective glow kept | carried / loose / Lit Fuse renders | HIGH: objective readability | LOW–MEDIUM | 1.5 |
| Skin Finish | — | MEDIUM: a painted colour map | — | — | — | render | MEDIUM: lineup value check | LOW | 1 |
| Costume skin | MEDIUM: accessories, light body edits | MEDIUM | MEDIUM: accessories vs every key pose | existing clips | — | render | MEDIUM–HIGH | MEDIUM | 4 |
| Remake skin | HIGH: re-sculpt in the envelope | HIGH | HIGH: deformation suite, validator | existing clips, maybe tweaks | — | render | HIGH | HIGH | 7 |
| Heirloom skin | HIGH | HIGH | HIGH + extra `X_` bones | presentation-profile tweaks | idle-only flourish | render | HIGH | VERY HIGH | 10 |
| Universal emote | — | — | per monster | MEDIUM × every monster | small | icon | MEDIUM | MEDIUM, grows with roster | 1 + 0.5 per monster |
| Signature emote | — | — | — | MEDIUM | small | icon | LOW–MEDIUM | MEDIUM | 1 |
| Universal victory pose | — | — | per monster | MEDIUM × every monster | — | — | MEDIUM | MEDIUM, grows | 0.75 + 0.35 per monster |
| Signature victory pose | — | — | — | MEDIUM | — | — | LOW–MEDIUM | MEDIUM | 0.75 |
| Podium effect | — | flipbook frames on the shared VFX sheet | — | — | MEDIUM–HIGH | podium preview | HIGH: flash, camera, accessibility | MEDIUM | 2 |
| Attack VFX variant (avoid for now) | — | — | — | — | HIGH per attack | — | HIGHEST: telegraph identity | HIGH | — |
| Trail (later) | — | — | trail sockets | — | MEDIUM | — | HIGH at 16 players | MEDIUM | — |

Animation uses the existing Studio KeyframeSequence workflow (clips sampled from Blender, rebuilt as KeyframeSequences, uploaded under RolaWorks: [[DECISION_LOG]]).

## 2. Content asset pipeline (BASELINE CANDIDATE)

| # | Step | Gate | Notes |
|---|---|---|---|
| 1 | **Concept** | Brief complete (fantasy, silhouette, materials, eyes, animation, class, source: [[MONSTER_SKIN_CONCEPTS]] §4) | Reference boards for quality only; copy nothing |
| 2 | **Scope classification** | Class, budget, roster scaling, source, priority recorded in the backlog | Rejects anything that needs new gameplay or breaks the envelope |
| 3 | **Readability pre-check** | Flat-black silhouette at phone size; reserved-colour check; carry-clearance risk named | Cheapest place to kill a bad idea |
| 4 | **Blender build** | Scripted builder run in a separate background Blender (`blender -b --factory-startup`) | Never in the developer's interactive Blender; verify the target file before anything destructive (LOCKED) |
| 5 | **Topology and deformation** | Deformation suite for skinned changes; chunk interpenetration check for the Skeleton | As the default skins did |
| 6 | **UV and material strategy** | One of the shared strategies in §5 chosen and justified | |
| 7 | **Bake and paint** | Painted gradients and baked large-form shading in the colour map | Roughness map present so the importer builds a `SurfaceAppearance` (verified on the Werewolf) |
| 8 | **Validation** | Blender validator PASS: budgets, envelope, carry clearance, sockets, bone hierarchy, every leaf bone carries geometry | |
| 9 | **Render** | Locker renders under the three lighting presets, a phone-size gameplay render, a 16-character lineup render | Standard render rig per category |
| 10 | **Export** | FBX generated (not committed) | |
| 11 | **Roblox import under RolaWorks** | **Explicit developer approval before any upload** | Group creator only, never a personal account (CLAUDE.md, kit precedent) |
| 12 | **Ownership check** | `MarketplaceService:GetProductInfo` shows the RolaWorks group for every mesh and texture | Recorded with the asset ids |
| 13 | **Template extraction** | Template under `assets/` via `tools/roblox/extract-skin-templates.mjs` (or the kit equivalent) | |
| 14 | **Catalog entry** | Entry with status `planned` and the metadata in [[COSMETIC_SYSTEM_PLAN]] §11 | |
| 15 | **Locker preview check** | All presets, gameplay-distance toggle, pumpkin carried/loose/Lit Fuse | |
| 16 | **Gameplay readability check** | 2-client gate; 16-character lineup by day and night; telegraphs, Phase, Rattle Apart, Lit Fuse still read | Through the Roblox Studio MCP |
| 17 | **Performance check** | Budgets met; LOW quality fallback works; device test when available | |
| 18 | **Release tagging** | Status `live` behind its feature flag; `releaseTag`; patch notes; analytics ids | Retire, never delete: ids are saved in player data |

## 3. Roster scaling of universal animations

<!-- content-economy:begin roster-scaling -->
| Roster size | One universal emote (producer-days) | One universal victory pose | Backfill per new monster for the S1 universal set (lean / full) |
| --- | --- | --- | --- |
| 4 | 3.0 | 2.2 | 1.4 / 3.7 |
| 8 | 5.0 | 3.6 | 1.4 / 3.7 |
| 12 | 7.0 | 4.9 | 1.4 / 3.7 |
| 20 | 11.0 | 7.8 | 1.4 / 3.7 |

Every account-wide emote or pose needs a version for every monster, so each one costs more as the roster grows and every new monster inherits a backfill bill. Monster-specific (signature) animations do not.
<!-- content-economy:end roster-scaling -->

## 4. Production load against capacity

<!-- content-economy:begin production -->
| Build window (plan) | 3D | Anim | VFX | 2D | Total producer-days | Available (2 × 4 d/wk) | Producer-equivalents needed | Weeks it takes at 2 producer-equivalents |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| EA day 1 (lean) | 3.0 | 3.0 | 1.0 | 7.7 | **14.7** | 8.0 | 3.7 ⚠ | 1.8 |
| EA day 1 (full) | 3.0 | 3.0 | 1.0 | 7.7 | **14.7** | 8.0 | 3.7 ⚠ | 1.8 |
| Preseason (EA to S1) (lean) | 54.5 | 15.2 | 5.8 | 14.9 | **90.3** | 64.0 | 2.8 ⚠ | 11.3 |
| Preseason (EA to S1) (full) | 67.0 | 26.3 | 5.8 | 16.5 | **115.6** | 64.0 | 3.6 ⚠ | 14.4 |
| Season 1 (lean) | 30.5 | 8.2 | 13.0 | 13.8 | **65.5** | 64.0 | 2.0 ⚠ | 8.2 |
| Season 1 (full) | 55.0 | 17.7 | 13.0 | 16.5 | **102.1** | 64.0 | 3.2 ⚠ | 12.8 |
| Each later season (steady state) (lean) | 34.0 | 11.2 | 6.8 | 14.1 | **66.0** | 64.0 | 2.1 ⚠ | 8.3 |
| Each later season (steady state) (full) | 62.5 | 16.9 | 6.8 | 16.8 | **102.9** | 64.0 | 3.2 ⚠ | 12.9 |

Build window = when content must be made: the S1 pass is built in the preseason, and Season 1 also builds the next season's pass. Window lengths: EA day 1 1 week, preseason 8, seasons 8 (PLACEHOLDER). Effort per item is PLACEHOLDER (content-plan.json `kinds`); attacks are the gameplay lane's and excluded. ⚠ = needs more than the assumed capacity (2 producer-equivalents, PLACEHOLDER).
<!-- content-economy:end production -->

**Reading it.**

- **EA day 1 is overbooked.** The P0 list is about 15 producer-days with about a week left before the October 18–21 target: about four producer-equivalents in parallel. The **day-1 floor** (if the date holds with about two producer-equivalents): every P0 2D item (titles, stamps, banners from one template, founder, Premium welcome), one shop pumpkin skin and the shop eyelights if validated, about 10 producer-days; the second pumpkin skin and any default victory pose the presentation lane has not already made follow in week one.
- **The preseason is the crunch.** It completes Mastery (Inkwork skins included), stocks the shop and builds the whole S1 pass at once: about 90 producer-days lean, 116 full. At 2 producer-equivalents, Season 1 starts about **11 weeks** after EA (lean) or about 14 (full). Recommendation: start S1 when its pass content passes QA, expected early January 2027 at 2 producer-equivalents.
- **Steady seasons:** the lean plan fits about 2 producer-equivalents on 8-week seasons; the full plan needs about 3.

**Capacity ladder (BASELINE CANDIDATE):**

| Capacity | What fits |
|---|---|
| ~1.5 producer-equivalents | Lean plan on 10–11-week seasons, preseason about 15 weeks; fewer pass stamps; shop carried by Finishes, pumpkin skins and eyelights |
| ~2 | Lean plan on 8-week seasons; S1 about 11 weeks after EA |
| ~3 | Full plan on 8-week seasons; S1 about 9–10 weeks after EA |
| ~4 | Full plan with S1 about 8 weeks after EA |

## 5. Shared material and variation strategy (BASELINE CANDIDATE)

The Crooked Suburb kit proves the pattern: one painted-gradient swatch atlas and one `SurfaceAppearance` shared by 59 meshes keeps memory and draw calls low ([crooked-suburb-kit.md](../art/environment/crooked-suburb-kit.md)). Cosmetics follow the same instinct, adapted to characters.

| Asset | Strategy | Why |
|---|---|---|
| Monster skins | One 1024² colour atlas + 512² roughness + a small emissive face/eye texture per skin, as the defaults (≤ 2 `SurfaceAppearance`s) | Characters need authored painting; proven path |
| **Finishes** | Swap only the colour map; reuse the skin's roughness and emissive maps | One extra 1024² texture per Finish, nothing else |
| Tint-mask Finishes | `SurfaceAppearance` with `AlphaMode` Overlay lets the part colour show through transparent areas of the colour map. TO VALIDATE: probably too flat for hero Finishes; fine for simple accent recolours | Zero-texture variation where it holds up |
| Costume accessories | Bake accessories into the skin's own atlas when the budget allows; otherwise one 512² accessory atlas per family | Keeps the skin at ≤ 2 `SurfaceAppearance`s (rig contract §10) |
| Pumpkin skins | A shared **pumpkin kit atlas** (1024² swatch grid like `CS_Kit2`: shells, stems, twine, wax, paper, glaze), one material; hero pumpkins may add a 512² detail map | Most pumpkin skins become mesh + swatch choices |
| Eyelights | `EmissiveTint` / `EmissiveStrength` on the existing eye material; no texture | Free in memory |
| Podium and emote VFX | One shared SPOOKSIDE **VFX flipbook sheet** (paper moths, ink curls, small warm flames, leaves, wax petals, stamps); colour per effect by particle properties | One texture for every effect; consistent look |
| 2D (stamps, banners, icons) | One sprite sheet per season for stamps; one banner master template; one icon atlas per category | Fewer uploads, consistent framing |

**Avoid:** a unique large texture for a trivial recolour; per-Finish normal maps; 2048² textures; more than three materials per skin; a material per accessory.

**Memory in a match (TO VALIDATE):** up to 16 different skins can be on screen. Worst case is 16 colour atlases plus roughness and face maps. Measure on a low-end phone before the shop has many skins; if needed, the LOW quality tier can show other players' Finishes with their base skin's colour map (cosmetic only, gameplay unaffected).

## 6. Prioritized backlog

Classes: **P0** required before EA · **P1** strongly improves retention and depth (preseason) · **P2** post-launch (Season 1, including the S1 pass built during the preseason) · **P3** seasonal backlog (one steady season).

<!-- content-economy:begin backlog-summary -->
| Priority | Skins | Finishes | Pumpkin skins | Emotes and poses | Podium effects | Eyelights | 2D (titles, stamps, banners) | Alternative attacks | Producer-days (lean / full) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| P0 | 0 | 0 | 2 | 4 | 0 | 4 | 35 | 0 | 14.7 / 14.7 |
| P1 | 5 / 6 | 8 | 2 / 3 | 8 / 11 | 1 | 6 | 29 / 41 | 4 | 46.3 / 61.6 |
| P2 | 5 / 7 | 0 / 9 | 6 / 8 | 3 / 9 | 6 | 4 | 83 | 4 | 69.6 / 102.1 |
| P3 | 5 / 8 | 2 / 11 | 6 / 7 | 4 / 8 | 3 | 3 | 72 / 85 | 4 | 66.0 / 102.9 |

Cells show lean / full where they differ. P3 is one later season's steady drop.
<!-- content-economy:end backlog-summary -->

### 6.1 P0: required before Early Access

| Item | Category | Qty | Complexity | Dependency | Source | Why it matters |
|---|---|---|---|---|---|---|
| Default victory poses | Animation | 4 (one per monster) | MEDIUM | Presentation lane's Top 3; clip workflow | default | Top 3 is a LOCKED presentation pillar |
| Shop titles / stamps / banners | 2D | 6 / 6 / 4 | LOW | Figma design system, banner template, minimal shop | Coin shop | First Coin purchases on day 1 |
| Mastery M2 / M6 titles, M3 banners, M4 stamps | 2D | 8 / 4 / 4 | LOW | Mastery claim screen | Mastery | Mains reach M2–M4 on days 1–3 |
| Shop pumpkin skins: Tallow, Patchwork | 3D | 2 | LOW–MEDIUM | Pumpkin skin display (viewer's own), readability rules, pumpkin kit atlas | Coin shop | Roster-independent sink; the game's icon |
| Shop eyelights | VFX | 4 | LOW | Eyelight approval + Studio validation | Coin shop | Cheapest wanted sink; carved-light signature |
| First Night stamp + title | 2D | 2 | LOW | Promo campaign with a window | founder | Eligibility starts on day 1 |
| Moonlit Card banner | 2D | 1 | LOW | Premium claim | Premium | Premium welcome |

### 6.2 P1: preseason (EA → S1)

| Item | Category | Qty | Complexity | Dependency | Source | Why it matters |
|---|---|---|---|---|---|---|
| Mastery M5 signature emotes | Animation | 4 | MEDIUM | Emote slots, Locker | Mastery | Due end of week 1 |
| Mastery M7 Finishes | 3D texture | 4 | LOW | Finish support in the skin catalog | Mastery | Due weeks 1–2 |
| Mastery M8 signature poses | Animation | 4 | MEDIUM | Top 3 cosmetics | Mastery | Due weeks 2–3 |
| Mastery M9 eyelights | VFX | 4 | LOW | Eyelight approval | Mastery | Due weeks 2–3 |
| Mastery M10 Inkwork skins + titles + gilded stamps | 3D, 2D | 4 + 4 + 4 | MEDIUM | Skin pipeline | Mastery | Mains reach M10 about day 27, grinders day 19 |
| Hallows' Eve: free title, stamps, banner; Hallows' Lantern pumpkin, title, stamp in the event shop | 2D, 3D | 4 + 3 | LOW | Event window and quest chain | event | Halloween lands about 10 days after EA |
| Shop Finishes: Ember Ash, Inkcap, Smoke Quartz, Bog Oak | 3D texture | 4 | LOW | Finish support | Coin shop | Main-friendly sink |
| Shop Costume: Plush Prowler (lean), Wind-Up Bruiser (full) | 3D | 1–2 | MEDIUM | Skin pipeline | Coin shop | First shop skins |
| Shop podium effect: Candle Ring | VFX | 1 | MEDIUM | Top 3 cosmetics | Coin shop | High-band account-wide sink |
| Shop eyelights / 2D (2 titles, 3 stamps, 2 banners) | VFX, 2D | 2 + 7 | LOW | — | Coin shop | Steady weekly drops |
| Shop universal emotes, universal pose, Inkwell pumpkin (full plan) | Animation, 3D | 2 + 1 + 1 | MEDIUM | — | Coin shop | Depth if capacity allows |
| Porchlight Pumpkin | 3D | 1 | LOW–MEDIUM | Group id configured | group | Community reward |
| Milestone titles and stamps | 2D | 4 + 4 | LOW | Milestone list | milestone | Long-term goals |
| Ranked preseason seals and titles (if Ranked ships at EA) | 2D | 9 + 3 | LOW | Ranked preseason | Ranked | Ranked identity from day 1 |
| Early-band alternative attacks | Gameplay | 4 | (gameplay lane) | Attack lane design and balance | Mastery + Coins | Gives Mastery 4 its payoff |

### 6.3 P2: Season 1 (pass built during the preseason)

| Item | Category | Qty | Complexity | Dependency | Source | Why it matters |
|---|---|---|---|---|---|---|
| Midnight Mail headline skins | 3D | 4 (3 Costume, 1 Remake) | MEDIUM–HIGH | Pass system, Figma pass screen | Pass premium | The pass's reason to exist |
| Pass Finishes | 3D texture | 3 premium (full) + 4 Free Postmarked (full) | LOW | Finish support | Pass | Depth for finishers; a Free headline |
| Pass pumpkin skins | 3D | 3 (2 premium, 1 free) | LOW–MEDIUM | Pumpkin kit | Pass | Casual-reachable Free pumpkin at tier 12 |
| Pass emotes / pose / podium / eyelight | Animation, VFX | 3 (1 full) / 1 / 1 / 1 | MEDIUM | — | Pass | Visible tier rewards |
| Pass 2D: banners, titles, the S1 Stamp Sheet | 2D | 8 / 8 / 35 | LOW | Season sprite sheet | Pass | Coherent filler as a collection |
| S1 shop: Taffy Shop (lean), Tallow Witch Prestige (full), Finishes, pumpkin skins, emotes and signature poses (full), podium, eyelights, 2D | mixed | see [[EARLY_ACCESS_CONTENT_SLICE]] §4 | MEDIUM–HIGH | — | Coin shop | Keeps the shop moving in-season |
| Longest Night: free 2D; event shop Hoarfrost Pumpkin, title, stamp, Hoarfrost Wolf (full) | 2D, 3D | 4 free + 4 shop | LOW–MEDIUM | Event | event | Winter moment |
| Ranked S1: seals, frames, Season Seal Pumpkin, Seal Stamp, Carved Plinth, Nightmare Bloom, Legend's Moon, Nightmare eyelight, titles | 2D, 3D, VFX | 9 + 2 + 1 + 4 + 1 + 4 | LOW–MEDIUM | Ranked season rollover; grant timing decision | Ranked | Ranked prestige |
| Old Keeper pumpkin (full) | 3D | 1 | LOW–MEDIUM | Milestone metric | milestone | Long-career goal |
| Mid-band alternative attacks | Gameplay | 4 | (gameplay lane) | — | Mastery + Coins | Mastery 6 payoff |

### 6.4 P3: each later season

One steady drop, lean (full): pass 4 skins, 0 (7) Finishes, 2 (3) pumpkin skins, 2 (3) universal emotes, 1 pose, 1 podium effect, 1 eyelight, 6 (8) banners, 8 titles, 24 (35) stamps; shop 1 (2) Costume, 0 (1) Heirloom, 2 (4) Finishes, 2 pumpkin skins, 2 eyelights, 1 universal emote, 0 (2) signature emotes, 0 (1) signature pose, 1 podium, 13 2D items; one event (free 2D, a pumpkin skin, 0 (1) skin); Ranked (9 seals, 2 frames, a pumpkin skin, a podium effect, 4 titles); plus the gameplay lane's new attacks.

## 7. Calibration items (do these first)

Build these four and record the real producer-days, then update `content-plan.json` and rerun the model:

1. *Moonlit* (Werewolf Mastery 7 Finish): Finish cost.
2. *Plush Prowler* (Werewolf Costume): Costume cost, including buying triangles back from a body already at 7,946.
3. *Tallow Pumpkin*: pumpkin skin cost and the pumpkin kit atlas.
4. *Ear Scratch* (signature emote) and one universal emote across all four monsters: animation cost per monster.
