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
| Work package (plan) | 3D | Anim | VFX | 2D | Producer-days | Weeks at 2 producer-equivalents | Producer-equivalents for an 8-week season |
| --- | --- | --- | --- | --- | --- | --- | --- |
| EA day-1 list (lean) | 3.0 | 0.0 | 0.0 | 7.7 | **10.7** | 1.3 | — |
| EA day-1 list (full) | 3.0 | 0.0 | 0.0 | 7.7 | **10.7** | 1.3 | — |
| Mastery set (M5–M10, all four) and Hallows' Eve (lean) | 21.5 | 7.0 | 1.0 | 2.2 | **31.7** | 4.0 | — |
| Mastery set (M5–M10, all four) and Hallows' Eve (full) | 21.5 | 7.0 | 1.0 | 2.2 | **31.7** | 4.0 | — |
| Other preseason drops (shop, events, group, milestones) (lean) | 11.0 | 3.0 | 2.8 | 3.8 | **20.6** | 2.6 | — |
| Other preseason drops (shop, events, group, milestones) (full) | 20.5 | 11.2 | 2.8 | 5.4 | **39.8** | 5.0 | — |
| Season 1 pass (built in the preseason) (lean) | 20.5 | 8.2 | 2.3 | 10.1 | **40.9** | 5.1 | — |
| Season 1 pass (built in the preseason) (full) | 30.5 | 11.2 | 2.3 | 10.1 | **54.0** | 6.7 | — |
| Season 1 in-season (shop, Ranked, and the S2 pass) (lean) | 27.5 | 8.2 | 12.5 | 13.2 | **61.3** | 7.7 | 1.9 |
| Season 1 in-season (shop, Ranked, and the S2 pass) (full) | 49.5 | 17.7 | 12.5 | 15.8 | **95.5** | 11.9 | 3.0 ⚠ |
| Each later season (shop, event, Ranked, next pass) (lean) | 32.5 | 11.2 | 6.5 | 13.6 | **63.7** | 8.0 | 2.0 |
| Each later season (shop, event, Ranked, next pass) (full) | 62.5 | 16.9 | 6.5 | 16.3 | **102.1** | 12.8 | 3.2 ⚠ |

Content art and animation only (Figma screens, code and uploads are not counted: see ASSET_PRODUCTION_BACKLOG.md §4). Effort per item and capacity (2 producer-equivalents × 4 days a week) are PLACEHOLDER. ⚠ = a season needs more than the assumed capacity. Attacks are the gameplay lane's and excluded.
<!-- content-economy:end production -->

**Reading it (at the assumed 2 producer-equivalents; dates in [[CONTENT_ECONOMY_SCENARIOS]] §3):**

- **EA day 1 is tight.** The day-1 list is about 11 producer-days, about 1.3 weeks from today, so it lands a few days after an October 18–21 launch even with nothing else competing.
  - If the date must hold, the floor is every P0 2D item (titles, stamps, banners from one template, founder, Premium welcome) plus one shop pumpkin skin: about 9 producer-days.
  - The second pumpkin skin follows in week 1, then Hallows' Eve, then the Mastery set.
- **Mastery comes first after that.** With Hallows' Eve, the Mastery set takes until about week 4.3: a few days after the first mains reach Mastery 10 (day 27) and about 1.5 weeks after grinders do (day 19).
- **The preseason is the crunch.** It completes Mastery, stocks the shop and builds the whole S1 pass. That is about 104 producer-days lean and 136 full, counted from the day-1 list to the end of the pass.
  - At 2 producer-equivalents, Season 1 can start about **week 12** (lean, mid-January 2027) or **week 16** (full, mid-February).
  - Recommendation: start S1 when every tier is live and has passed QA, and treat these dates as the earliest possible.
- **Steady seasons:** the lean plan needs about 2.0 producer-equivalents on 8-week seasons, right at the assumed capacity with no slack. The full plan needs about 3.2.

**Capacity ladder (BASELINE CANDIDATE):**

| Capacity | Season 1 can start | Steady seasons |
|---|---|---|
| ~1.5 producer-equivalents | week 16 (lean) / 22 (full) | lean plan on about 10–11-week seasons |
| ~2 | week 12 (lean) / 16 (full) | lean plan on 8-week seasons, no slack |
| ~3 | week 8 (lean) / 10 (full) | full plan on 8-week seasons, just short (3.2 needed) |
| ~4 | week 6 (lean) / 8 (full) | full plan with slack |

**Work this model does not count** (all of it comes on top of the dates above):

- **Figma.** The design system plus the Shop, Locker, Mastery, Battle Pass, profile-card and reward screens, each in Desktop, Mobile and Console frames. The Figma file is blank today, and no production GUI ships before Figma approval (LOCKED, [[FIGMA_UX_MAP]]).
- **Code** ([[CONTENT_IMPLEMENTATION_HANDOFF]] Phases A–H):
  - catalog metadata, Locker preview and the shop purchase flow (`Meta/CoinSpend` is not yet integrated);
  - the client-side pumpkin-skin swap;
  - Mastery content data;
  - the Eyelight schema and migration, if approved.
- **Studio validation** for eyelights, pumpkin-skin readability and every skin's 2-client gate.
- **Upload approvals and imports** for every asset (developer approval required).

## 5. Shared material and variation strategy (BASELINE CANDIDATE)

The Crooked Suburb kit proves the pattern: one painted-gradient swatch atlas and one `SurfaceAppearance` shared by 59 meshes keeps memory and draw calls low ([crooked-suburb-kit.md](../art/environment/crooked-suburb-kit.md)). Cosmetics follow the same instinct, adapted to characters.

| Asset | Strategy | Why |
|---|---|---|
| Monster skins | One 1024² colour atlas + 512² roughness + a small emissive face/eye texture per skin, as the defaults (≤ 2 `SurfaceAppearance`s) | Characters need authored painting; proven path |
| **Finishes** | Swap only the colour map; reuse the skin's roughness and emissive maps | One extra 1024² texture per Finish, nothing else |
| Tint-mask Finishes | `SurfaceAppearance` alpha-masked colouring: `AlphaMode` Overlay shows the part colour through transparent areas of the colour map, and newer engine versions add a tint-mask mode with a `SurfaceAppearance` colour. Check the current API reference before relying on either. TO VALIDATE in Studio: probably too flat for hero Finishes, fine for simple accent recolours | Zero-texture variation where it holds up |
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
| P0 | 0 | 0 | 2 | 0 | 0 | 0 | 35 | 0 | 10.7 / 10.7 |
| P1 | 5 / 7 | 8 | 3 / 4 | 12 / 15 | 1 | 7 | 35 / 47 | 4 | 52.2 / 71.5 |
| P2 | 5 / 6 | 0 / 9 | 5 / 7 | 3 / 9 | 6 | 2 | 78 | 4 | 64.0 / 95.4 |
| P3 | 5 / 8 | 2 / 11 | 7 | 4 / 8 | 3 | 2 | 71 / 84 | 0 | 63.7 / 102.1 |

Cells show lean / full where they differ. P3 is one later season's steady drop.
<!-- content-economy:end backlog-summary -->

### 6.1 P0: required before Early Access (only where its screen exists at EA)

| Item | Category | Qty | Complexity | Dependency | Source | Why it matters |
|---|---|---|---|---|---|---|
| Shop titles / stamps / banners | 2D | 6 / 6 / 4 | LOW | Figma design system, banner template, Shop screen | Coin shop | First Coin purchases on day 1 |
| Mastery M2 / M6 titles, M3 banners, M4 stamps | 2D | 8 / 4 / 4 | LOW | Mastery screen and claims | Mastery | Mains reach M2–M4 on days 1–3 |
| Shop pumpkin skins: Tallow, Patchwork (floor: one) | 3D | 2 | LOW–MEDIUM | Pumpkin skin display (viewer's own), readability rules, pumpkin kit atlas | Coin shop | Roster-independent sink; the game's icon |
| First Night stamp + title | 2D | 2 | LOW | Promo campaign (window + `minLevel`) | founder | The founder window opens on day 1 |
| Rooftop Moon banner | 2D | 1 | LOW | Premium claim | Premium | Premium welcome |

### 6.2 P1: preseason (EA → S1), in build order

| Item | Category | Qty | Complexity | Dependency | Source | Why it matters |
|---|---|---|---|---|---|---|
| Hallows' Eve: free title, stamps, banner; Hallows' Lantern pumpkin, title, stamp in the event shop | 2D, 3D | 4 + 3 | LOW | Event window and quest chain | event | Halloween lands about 10 days after EA; ready around October 26 at 2 producer-equivalents |
| Mastery M5 signature emotes | Animation | 4 | MEDIUM | Emote slots, Locker | Mastery | First mains arrive around day 5 |
| Mastery M7 Finishes | 3D texture | 4 | LOW | Finish support in the skin catalog | Mastery | Day 7–10 |
| Mastery M8 signature poses | Animation | 4 | MEDIUM | Top 3 cosmetics | Mastery | Day 10–14 |
| Mastery M9 eyelights (fallback: a second banner) | VFX | 4 | LOW–MEDIUM | Eyelight approval and validation | Mastery | Day 14–19 |
| Mastery M10 Inkwork skins + titles + gilded stamps | 3D, 2D | 4 + 4 + 4 | MEDIUM | Skin pipeline | Mastery | Mains reach M10 about day 27, grinders day 19; done about week 4.3 at 2 producer-equivalents |
| Default victory poses | Animation | 4 (one per monster) | MEDIUM | Presentation lane's Top 3 | default | The generic fallback covers Top 3 until then |
| Shop Finishes: Ember Ash, Inkcap, Smoke Quartz, Bog Oak | 3D texture | 4 | LOW | Finish support | Coin shop | Main-friendly sink |
| Shop Costume: Plush Prowler (lean), Wind-Up Bruiser (full) | 3D | 1–2 | MEDIUM | Skin pipeline | Coin shop | First shop skins |
| Shop podium effect: Candle Ring | VFX | 1 | MEDIUM | Top 3 cosmetics | Coin shop | High-band account-wide sink |
| Shop eyelights (if validated) / 2D (2 titles, 3 stamps, 2 banners) | VFX, 2D | 3 + 7 | LOW | — | Coin shop | Steady weekly drops |
| Shop universal emotes, universal pose, Inkwell pumpkin (full plan) | Animation, 3D | 2 + 1 + 1 | MEDIUM | — | Coin shop | Depth if capacity allows |
| Porchlight Pumpkin | 3D | 1 | LOW–MEDIUM | Group id configured | group | Community reward |
| Milestone titles and stamps | 2D | 4 + 4 | LOW | Milestone list | milestone | Long-term goals |
| Longest Night: free title, stamps, banner; Hoarfrost Pumpkin, title, stamp in the event shop; Hoarfrost Wolf (full) | 2D, 3D | 4 free + 3–4 shop | LOW–MEDIUM | Event window | event | December 21 falls in the preseason at realistic capacity |
| Ranked preseason seals and titles (full plan, if Ranked ships at EA) | 2D | 9 + 3 | LOW | Ranked preseason | Ranked | Ranked identity from launch |
| Early-band alternative attacks | Gameplay | 4 | (gameplay lane) | Attack lane design and balance | Mastery + Coins | Gives Mastery 4 its payoff |

### 6.3 P2: Season 1 (pass built during the preseason)

| Item | Category | Qty | Complexity | Dependency | Source | Why it matters |
|---|---|---|---|---|---|---|
| Midnight Mail headline skins | 3D | 4 (lean: 4 Costumes; full: 3 Costumes + 1 Remake) | MEDIUM–HIGH | Pass system, Figma pass screen | Pass premium | The pass's reason to exist |
| Pass Finishes | 3D texture | 3 premium + 4 Free *Postage Paid* (full plan only) | LOW | Finish support | Pass | Depth for finishers; a Free headline |
| Pass pumpkin skins | 3D | 3 (2 premium, 1 free) | LOW–MEDIUM | Pumpkin kit | Pass | Casual-reachable Free pumpkin at tier 12 |
| Pass emotes / pose / podium / eyelight | Animation, VFX | 3 (1 full) / 1 / 1 / 1 | MEDIUM | — | Pass | Visible tier rewards |
| Pass 2D: banners, titles, the S1 Stamp Sheet | 2D | 8 / 8 / 35 | LOW | Season sprite sheet | Pass | Coherent filler as a collection |
| S1 shop: Taffy Shop (lean), Tallow Witch Prestige Remake (full), Finishes (full), pumpkin skins, emotes and signature poses (full), podium, eyelight, 2D | mixed | see [[EARLY_ACCESS_CONTENT_SLICE]] §4 | MEDIUM–HIGH | — | Coin shop | Keeps the shop moving in-season |
| Ranked S1: seals, Season frame, animated Nightmare and Legend frames, Season Seal Pumpkin, Wax Press, Carved Plinth, Nightmare Bloom, Legend's Moon, titles | 2D, 3D, VFX | 9 + 3 + 1 + 4 + 4 | LOW–MEDIUM | Ranked season rollover; per-tier promo campaigns | Ranked | Ranked prestige |
| Old Keeper pumpkin (full) | 3D | 1 | LOW–MEDIUM | Milestone metric | milestone | Long-career goal |
| Mid-band alternative attacks | Gameplay | 4 | (gameplay lane) | — | Mastery + Coins | Mastery 6 payoff |

### 6.4 P3: each later season

One steady drop, lean (full):

- **Pass:** 4 headline skins (lean all Costumes; full 3 Costumes + 1 Remake), 0 (7) Finishes, 3 pumpkin skins, 2 (3) universal emotes, 1 pose, 1 podium effect, 1 eyelight, 6 (8) banners, 8 titles, 24 (35) stamps.
- **Shop:** 1 (2) Costume, 0 (1) Heirloom, 2 (4) Finishes, 2 pumpkin skins, 1 eyelight, 1 universal emote, 0 (2) signature emotes, 0 (1) signature pose, 1 podium effect, 13 2D items.
- **One event:** free 2D, a pumpkin skin, 0 (1) skin.
- **Ranked:** 9 seals, 1 frame, a pumpkin skin, a podium effect, 4 titles.
- **No new attacks for the launch four** after Season 2. New monsters bring their own.

## 7. Calibration items (do these first)

Build these four and record the real producer-days, then update `content-plan.json` and rerun the model:

1. *Moonlit* (Werewolf Mastery 7 Finish): Finish cost.
2. *Plush Prowler* (Werewolf Costume): Costume cost, including buying triangles back from a body already at 7,946.
3. *Tallow Pumpkin*: pumpkin skin cost and the pumpkin kit atlas.
4. *Ear Scratch* (signature emote) and one universal emote across all four monsters: animation cost per monster.
