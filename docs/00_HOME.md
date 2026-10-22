# SPOOKSIDE Home

The dashboard for the project knowledge base. These notes **index and summarize**. The canonical docs they link to stay the source of truth: when a summary disagrees with a canonical doc, the canonical doc wins.

Canonical roots: [PROJECT_STATE.md](../PROJECT_STATE.md) · [ROADMAP.md](ROADMAP.md) · [CLAUDE.md](../CLAUDE.md)

## Current status

| Monster | Status |
|---|---|
| Werewolf | **PRODUCTION-READY DEFAULT MONSTER**, pending later phone/performance validation |
| Witch | **PRODUCTION-READY DEFAULT MONSTER**, pending later phone/performance validation |
| Ghost | **PRODUCTION-READY DEFAULT MONSTER**, pending later phone/performance validation |
| Skeleton | **PRODUCTION-READY DEFAULT MONSTER**, pending later phone/performance validation |

**Product direction (2026-10-12):** [[PRODUCT_BLUEPRINT]] is the canonical full-game blueprint (16-player ceiling, PC/mobile/console first-class, Hub, modes, Ranked, progression). It supersedes older 6–8 player, no-Hub, one-ability and PC-centric assumptions.

**Public Casual runs in the Hub server (2026-10-14):** PLAY joins the Hub server's own round in a gameplay region far from the plaza, then returns everyone to the plaza on the same server; no teleport ([[HUB_HOSTED_CASUAL]]). Custom and Ranked keep reserved Match servers. Player feedback: [[PLAYER_FEEDBACK_SYSTEM]].

**Vertical slice (2026-10-14):** Router → Hub → same-server Casual → Hub is code-complete on `integration/full-production` and checked in Studio on the cloud Hub identity; the first live run is the [[MORNING_LIVE_TEST]]. Status per step: [[VERTICAL_SLICE_STATUS]]. Review: [OVERNIGHT_SLICE_REVIEW](reviews/OVERNIGHT_SLICE_REVIEW_2026-10-14.md); fixes: [OVERNIGHT_SLICE_REVIEW_STATUS](reviews/OVERNIGHT_SLICE_REVIEW_STATUS_2026-10-14.md).

**Earlier next action:** production character bodies, then MatchService ([[NEXT_IMPLEMENTATION_PLAN]]). The gameplay simulation, spawns, match lifecycle, results, settlement and Ranked contribution are in `src/` (branch `integration/production-runtime`); see [[SESSION_JOURNAL]] and [[GRAPHIFY_G4_FINDINGS]].

## Core gameplay

- **Keep the Pumpkin**: the flagship mode, up to 16 FFA ([[MODES_AND_MATCH_FLOW]]; origin: [PROJECT_STATE.md](../PROJECT_STATE.md), Decision 3)
- **Lit Fuse**: the signature pumpkin burst ([monster-abilities.md](greybox/monster-abilities.md))
- **Server Authority**: the server owns movement validation, hits, knockback and objective ownership ([physics-authority.md](spikes/physics-authority.md))
- **Universal carry system**: one carry point for every monster ([rig-contract.md](art/rig-contract.md), "Carry")

## Architecture

- [[PRODUCT_BLUEPRINT]]: what the game is (canonical product direction)
- [[PLACE_AND_MATCH_ARCHITECTURE]]: places, routing, Casual/Ranked/Custom servers, parties, reconnect
- [[HUB_HOSTED_CASUAL]]: public Casual inside the Hub server (canonical for PLAY, the Current Game contract and the participant states)
- [PLAYER_FEEDBACK_SYSTEM](platform/PLAYER_FEEDBACK_SYSTEM.md): Settings → Feedback, server validation, the Discord relay and its setup
- [PROMO_CODES](platform/PROMO_CODES.md): Rewards → Codes, the server-only campaign list, the `MIDNIGHTMAIL` launch code and its analytics
- [[MODES_AND_MATCH_FLOW]]: mode framework, match lifecycle, Keep/Capture/Hoard, map contract
- [[MONSTER_AND_ATTACK_EXPANSION]]: MonsterCatalog, AttackCatalog, loadout, shared presentation base
- [[PLAYER_DATA_AND_PROGRESSION]]: profile schema, migrations, reward ledger, stats, reward matrix
- [[ECONOMY]]: currencies, reward sources, sinks, Mastery, attacks, Battle Pass, challenges, anti-farm, live tuning; simulated results in [BALANCE_REPORT](balance/BALANCE_REPORT.md); monetization groundwork (docs only, nothing live): [MONETIZATION_GROUNDWORK](architecture/MONETIZATION_GROUNDWORK.md)
- [LAUNCH_STORE](architecture/LAUNCH_STORE.md): server-authoritative launch store, ownership, cosmetics, crate core and Robux receipt architecture (schema v4; flags `launchStore` and `launchReceipts` and `devStore` OFF pending the owner; receipts and a real crate opening passed in Studio private dev; shop UI is [SHOP_V2_RUNTIME](ui/SHOP_V2_RUNTIME.md))
- [CRATE_REVEAL](design/CRATE_REVEAL.md): the physical Wardrobe Trunk crate reveal (beats, Reduced Motion, Skip, duplicate-protection words, Blender trunk contract; authored trunk uploaded and played in Studio, still TEMP card and room)
- [CRATE_FAMILY](design/CRATE_FAMILY.md): the four new crates (Curio Trunk, Monster Trunk, Paper & Ink Parcel, Seasonal Parcel): Blender models, each its own latch, hinge, cues and per-item reveal archetypes (UX/CrateTypes); authored, not uploaded
- [vampire-production](art/vampire/vampire-production.md): the Vampire's production log, runtime and "Studio status" (post-graduation loop PASS, Bat-Arc Vault numbers, own unlock door, Cape Flourish, Velvet Moth and Curtain Call skins)
- [[PERSISTENCE]]: session-locked profile storage, cross-server settlement relay, failure matrix, Studio safety, size budget
- [[HUB_AND_BEGINNER]]: Hub and Beginner boot, arrival, Hub state/action contract, graduation hand-off
- [THE_YARD](architecture/THE_YARD.md): the Beginner place (levels 1-4) world: the Yard beside the real Keep arena, the per-player Monster Hall doors, the graduation gate (roster unlocks to 4/4 played in Studio 2026-10-15; graduation not yet verified)
- [THE_FIRST_KNOCK](tutorial/THE_FIRST_KNOCK.md): the one-time first-player tutorial in its own private Tutorial place, before Beginner (routing, beats, onboarding data, welcome reward, verification; starter flow played in Studio 2026-10-15, live teleports not yet verified)
- [[MATCH_STAGING]]: Current Game and Ranked staging stages, join-in-progress, post-match hand-off
- [[PLATFORM_WRITE_BUDGET]]: every DataStore/MemoryStore path, cadence and budget
- [[RANKED_SYSTEM]]: ladder (Unranked (5 placements), Bronze III, II, I, Silver, Gold, Platinum, Diamond (III to I each), Master, Nightmare, Spookside Legend), pairwise Elo rating, placements, matchmaking, protections
- [[PRESENTATION_ARCHITECTURE]]: intros, outros, Top 3, results
- [[CROSS_PLATFORM_REQUIREMENTS]]: input, camera, UI, performance tiers, accessibility
- [[PLATFORM_AND_META_SERVICES]]: routing, matchmaking, parties, Customs, reconnect, live config, rewards, seasons, challenges, leaderboards (pure policy in `src/shared`)
- [[FIGMA_UX_MAP]]: screen inventory and data contracts; per-screen states in [[SCREEN_STATE_CONTRACTS]]
- [CUSTOM_FONT_FEASIBILITY](ui/CUSTOM_FONT_FEASIBILITY.md): Roblox cannot load an uploaded font; SPOOKSIDE display lettering ships as generated images (`tools/ui-art/lettering.mjs`, `Shared/UX/Lettering`)
- [[UX_SPEC_INDEX]]: the UX specification set (FTUE, Beginner, graduation, Hub, rewards, loadout, Locker, Mastery, Ranked, post-match, Midnight Paper & Ink, Figma file plan, implementation handoff)
- [Overnight player slice UX](ux/overnight-player-slice/README.md): the canonical UX for the first playable loop. It covers screens, copy, input matrix and focus contracts, and its pure modules live in `src/shared/UX`. Its runtime alignment section lists what changed at integration
- [[NEXT_IMPLEMENTATION_PLAN]]: ordered plan for characters, MatchService, storage, remotes, Hub/routing
- [[RUNTIME_ARCHITECTURE]]: gameplay body vs client skin, animation layers, markers
- [[CHARACTER_PIPELINE]]: Blender → validator → FBX → Studio → RolaWorks clips → gates
- [[PROJECT_GRAPH]]: the useful structure of the Graphify graph
- [[SYSTEMS]] index

## Monsters

- [[MONSTERS]] index and [[MONSTER_SYSTEMS]] (abilities)
- Werewolf: [werewolf-production.md](art/werewolf/werewolf-production.md)
- Witch: [witch-production.md](art/witch/witch-production.md)
- Ghost: [ghost-production.md](art/ghost/ghost-production.md)
- Skeleton: [skeleton-production.md](art/skeleton/skeleton-production.md), [skeleton-silhouette.md](art/skeleton/skeleton-silhouette.md)

## Art

- **Crooked & Candlelit** identity, **carved-light eyes**, **Ink Snap** impact language: [art-bible.md](art/art-bible.md)
- Character production pipeline: [[CHARACTER_PIPELINE]], [[ART_PIPELINE]] index
- Hero Keep pumpkin (uploaded under RolaWorks, in The First Knock and Keep; the orange ball is retired): [hero-pumpkin](art/objective/hero-pumpkin.md)
- Postmatch Top 3 stage (imported under RolaWorks; not yet seen in a Podium phase): [top3-stage](art/top3/top3-stage.md)
- First Knock and Yard hero props (imported under RolaWorks 2026-10-15; 1 and 4 TEMP pieces left): [THE_FIRST_KNOCK](tutorial/THE_FIRST_KNOCK.md) §Art, [THE_YARD](architecture/THE_YARD.md) §4; in-game stills in `docs/art/review/ingame/`
- Audio direction (SFX PROPOSED; original music REQUIRED for launch: [MUSIC_DESIGN](audio/MUSIC_DESIGN.md), [MUSIC_PACKAGE](audio/MUSIC_PACKAGE.md)): [audio-brief](art/audio-brief.md) · runtime (SoundGroups, the one sound registry, silent hooks): [AUDIO_RUNTIME](audio/AUDIO_RUNTIME.md) · objective review of the generated set (nobody has listened yet): [AUDIO_REVIEW_2026-10-15](audio/AUDIO_REVIEW_2026-10-15.md)

## UI: Midnight Paper & Ink V1 (WIP, not approved)

- [RUNTIME_UI_V1](ui/runtime-validation/RUNTIME_UI_V1.md): **in the runtime** · what the Roblox UI now implements from the final pass, the 33 required specs, the TEMP_ART register, the classified discrepancy list and the Studio checklist still to run ([layout rects](ui/runtime-validation/layout/README.md))
- [FINAL_PASS_V1_1](ui/FINAL_PASS_V1_1.md): **latest design** · Hub decision (hybrid: Gate Ticket with Current Game + index tabs, profile corner, optional world tags), core match UI, HUD stress test, implementation measurements and 9-slice caps ([final-pass renders](ui/previews/final-pass/))
- [MIDNIGHT_PAPER_AND_INK_V1](ui/MIDNIGHT_PAPER_AND_INK_V1.md): the production UI language ("paper in the hand, ink on the night"), with 41 mockup frames in [ui/previews](ui/previews/) built from [`tools/ui-prototypes`](../tools/ui-prototypes/README.md)
- [UI_VISUAL_AUDIT_V1](ui/UI_VISUAL_AUDIT_V1.md) · [UI_TOKENS_V1](ui/UI_TOKENS_V1.md) · [UI_COMPONENT_LIBRARY_V1](ui/UI_COMPONENT_LIBRARY_V1.md) · [P0_SCREEN_REVIEW_V1](ui/P0_SCREEN_REVIEW_V1.md) · [FIGMA_HANDOFF_V1](ui/FIGMA_HANDOFF_V1.md)
- Systems: [motion](ui/UI_MOTION_V1.md) · [icons](ui/UI_ICON_DIRECTION_V1.md) · [mobile/controller](ui/MOBILE_CONTROLLER_UI_V1.md) · [rewards](ui/REWARDS_PRESENTATION_V1.md) · [Mastery](ui/MASTERY_UI_V1.md) · [challenges](ui/CHALLENGE_UI_V1.md) · [Locker](ui/LOCKER_COLLECTION_UI_V1.md) · [currency](ui/CURRENCY_UI_V1.md) · [notifications](ui/NOTIFICATION_SYSTEM_V1.md) · [Ranked](ui/RANKED_VISUAL_SYSTEM_V1.md) · [Custom](ui/CUSTOM_VISUAL_SYSTEM_V1.md) · [shop framework](ui/SHOP_VISUAL_FRAMEWORK_V1.md) · [shop v2 runtime](ui/SHOP_V2_RUNTIME.md) · [marketplace art](ui/MARKETPLACE_ART_TEMPLATES_V1.md)
- Gates and lists: [PRIVATE_PLAYTEST_UI_GATE_V1](ui/PRIVATE_PLAYTEST_UI_GATE_V1.md) · [PUBLIC_LAUNCH_UI_GATE_V1](ui/PUBLIC_LAUNCH_UI_GATE_V1.md) · [COMPLETE_UI_INVENTORY_V1](ui/COMPLETE_UI_INVENTORY_V1.md) · [UI_ASSET_EXPORT_MATRIX_V1](ui/UI_ASSET_EXPORT_MATRIX_V1.md) · [UI_COPY_REVIEW_V1](ui/UI_COPY_REVIEW_V1.md)

## Testing

[[TESTING]] index (post-graduation Vampire loop, Run 1 PASS: [POST_GRADUATION_LOOP_TEST](testing/POST_GRADUATION_LOOP_TEST.md); Studio captures: [testing/evidence/](testing/evidence/) (Vampire, Shop V2, crate and phone/console evidence); platform layer: [[PLATFORM_STUDIO_VERIFICATION]]; persistence: [[PERSISTENCE_STUDIO_VERIFICATION]]; slice: [[VERTICAL_SLICE_STATUS]], [[MORNING_LIVE_TEST]]; [[ANALYTICS_AUDIT]], [ANALYTICS_EVENTS](testing/ANALYTICS_EVENTS.md); closed test: [PRIVATE_PLAYTEST_CHECKLIST](testing/PRIVATE_PLAYTEST_CHECKLIST.md), [FEEDBACK_RELAY_STATUS](testing/FEEDBACK_RELAY_STATUS.md); [PERF_SNAPSHOT](testing/PERF_SNAPSHOT_2026-10-14.md)):
- Blender validation
- Studio real import
- single-client runtime
- 2-client gate
- later phone/performance validation

## Deferred

- phone/performance
- production map (contract in [[MODES_AND_MATCH_FLOW]] §8)
- final UI (Figma first, [[FIGMA_UX_MAP]]; V1 direction in [MIDNIGHT_PAPER_AND_INK_V1](ui/MIDNIGHT_PAPER_AND_INK_V1.md), Figma writes blocked by the plan's MCP quota)
- persistence Studio verification ([[PERSISTENCE_STUDIO_VERIFICATION]]; built and headless-tested, [[PERSISTENCE]])
- audio: SFX hooks wired; original music is a launch requirement ([MUSIC_DESIGN](audio/MUSIC_DESIGN.md), [MUSIC_PACKAGE](audio/MUSIC_PACKAGE.md)) and is not yet composed, rendered or uploaded (the music stems are registered with id 0 and play silent); human listening, approval and upload of `assets/audio/review/` pending
- FTUE / Beginner experience
- full EA integration; the launch slice is UNRESOLVED ([[PRODUCT_BLUEPRINT]] §16)

## Knowledge base

- [[GRAPHIFY_G1_FINDINGS]]: graph health, risks and refresh policy
- [[GRAPHIFY_G3_FINDINGS]]: graph after the production-runtime integration
- [[GRAPHIFY_G4_FINDINGS]]: graph after the gameplay migration into `src/`
- [[DECISION_LOG]]: established decisions with their canonical sources
- [[SESSION_JOURNAL]]: autonomous session records
