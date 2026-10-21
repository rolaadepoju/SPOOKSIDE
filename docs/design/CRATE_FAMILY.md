# Crate family: four crates, four mechanisms

**Status: UPLOADED AND PLAYED IN STUDIO (2026-10-20).** All four crates are imported under RolaWorks (20 meshes, `assets/crate/crate_kit_assets.json`), assembled in `ReplicatedStorage.CrateKit` and replayed in Studio Play on their own models. The crate reveal ([CRATE_REVEAL](CRATE_REVEAL.md)) can now stand any of five crates on its stage: the shipped Wardrobe Trunk plus four new Blender crates, each with its own body, hinged lid and latch mechanism, its own latch and lid cues, and its own way of letting each kind of item come out. Back to [[00_HOME]]. Rules: [CRATE_AND_COSMETICS_RULES](CRATE_AND_COSMETICS_RULES.md).

## The lineup (owner decision 2026-10-20)

The single wardrobe trunk is now a real shop lineup. What each crate can hold, its price, manifest version and odds snapshot are **gameplay data** in `Meta/Crate` (pure, headless-tested in `tests/Crate.spec.luau`); the presentation catalog below (`UX/CrateTypes`) is still visual only and never reads them.

| Crate | Price | Pool (finished items only, owned-monster filtered, unowned only) | Manifest |
|---|---|---|---|
| **Curio Trunk** (`curio`) | 300 Coins (`LaunchCatalogPricing.CRATE_PRICES.curio`) | skins, Inkwork, emotes, social idles, Select / READY / result poses, titles, badges for monsters the player owns. No monster, no gameplay power, no Mastery, Ranked or Battle Pass (PASS) reward. | v2 |
| **Monster Trunk** (`monster`) | 350 Coins | the player picks ONE OWNED monster; only items made for it (its own monster-specific and theme pieces, or a universal item whose `compatibility` names it): skins, Inkwork, emotes, idles, poses, effects. Never a monster, never an identity item. | v1 |
| **Paper & Ink Parcel** (`parcel`) | 200 Coins | titles, nameplates, banners (profile frames), badges and stamps (universal profile items) | v1 |
| **Seasonal Parcel** (`seasonal`) | not for sale | COMING SOON: no genuine launch-season pool exists outside the Battle Pass, so the pool is empty and `store.openCrate` refuses it (`NOT_FOR_SALE`). It shows as a stamped, unpriced product with its real model. | v1 |
| **Wardrobe Trunk** (`wardrobe`) | retired | no longer sold; its model stays as the reveal's fallback (`CrateTempKit.load`). | v1 (retired) |

Owner rules enforced by the server, each with a spec:

- **Own pool filter, price, manifest and snapshot per crate.** The snapshot is `"<crate>-v<manifest>-<count>-<fnv hash>"` and the hashed text starts with the crate type and the chosen monster, so a slip for one crate cannot open another. The retired trunk's `v1-<n>-<hash>` shape can never match, so an in-flight old slip fails safe (uncharged `CRATE_ODDS_CHANGED`); a request without a `crateType` (a client from before the lineup) is treated the same way.
- **The server validates everything before charging:** crate type known (`REQUEST_INVALID`), for sale (`NOT_FOR_SALE` for the Wardrobe and Seasonal), Monster Trunk monster present (`REQUEST_INVALID`) and owned (`MONSTER_NOT_OWNED`), pool at least the minimum (`CRATE_UNAVAILABLE`), something left to roll (`CRATE_NOTHING_TO_ROLL`), the snapshot (`CRATE_ODDS_CHANGED`), the PolicyService restriction (`RANDOM_ITEMS_RESTRICTED`, checked first and failing closed), then the Coins (`INSUFFICIENT_COINS`) and one atomic roll + debit + grant + receipt.
- **Only FINISHED items roll** (`CosmeticReadiness`), `preferUnowned`, exact odds summing to 10,000 bps, no PASS / MASTERY / RANKED / LEVEL / FIRST_NIGHT / GAMEPASS item in any crate (also forbidden by `LaunchCatalog.validate`; the crate refuses them again).
- **Exactly once per crate.** The request id is the idempotency key: the receipt is `crate:<type>`, a replay returns the original item with the original crate and charges nothing, and the same id can never be reused for another crate (`REQUEST_REUSED`). A pre-lineup receipt (`crate`) still replays.
- **Monster Trunk minimum pool = 3** (`LaunchCatalogPricing.CRATE_MONSTER_MIN_POOL`, TUNABLE): a pool of one or two would be a near-certain pick, not a surprise worth 350 Coins. Under it the trunk is disabled honestly (shop line: "Witch has only 2 cosmetics left. The trunk needs at least 3." or "Nothing is ready for Ghost yet.") and the server refuses it uncharged.

**Pool sizes today (2026-10-21, `tests/CratePools.spec.luau` on the shipped catalog, FINAL items only; nothing owned unless stated):** Curio Trunk 20 for the starter roster, 14 for a one-monster owner, 32 for an all-ten owner (31 and 30 as that owner collects the Witch's two Coin cosmetics, 0 for a complete collection); Paper & Ink Parcel 21 for everyone (0 when complete); Monster Trunk **2 for every monster** (its Coin skin and personality emote), so it is closed for every monster under the 3-item minimum and says so, listing the items to buy directly; odds sum to 10,000 bps in every case; no earned-only item is in any pool. Seasonal and Wardrobe 0. The minimum is deliberate: with 3 items the trunk would open once per monster for a random pick worth less than buying it (skin 300-500, emote 200, trunk 350); a pool worth repeat opens needs about five finished items per monster (open product decision). The overlap (titles, badges) is deliberate: the owner put both in the Curio and the Parcel; each crate still has its own odds, price and snapshot.

**Presentation only (this catalog).** A crate type here never changes what can roll, the odds, the price or the grant: those stay `Meta/Crate` and the server's `store.openCrate`, decided before the reveal plays. The catalog holds no odds, pool, price or grant field (a spec walks every row). `ui-static-checks` rule 18 fails if crate presentation or the catalog reaches `Meta/Crate`, `Crate.roll` / `Crate.odds` or `store.openCrate`. The reveal's result (name, label, disclosure) is identical for every crate type (spec). Skip and Reduced Motion land on one end state per crate (`CrateTypes.final`); the reveal grants nothing, so a Skip cannot grant twice.

## The crates

| Id | Title | Model | Latch (how it lets go) | Lid | Latch / lid cue | Triangles |
|---|---|---|---|---|---|---|
| `wardrobe` (default) | THE WARDROBE TRUNK | `CRATE_Trunk` (shipped, uploaded) | wax seal cracks, padlock **drops** | heave 108°, knock back | `Crate_Latch` / `Crate_LidOpen` | 3,440 |
| `curio` | THE CURIO TRUNK | `CRATE_Curio` | brass **turn-button** turns a quarter about the forward axis | lift 100°, settle | `Crate_Curio_Turn` / `Crate_Curio_Lid` | 2,666 |
| `monster` | THE MONSTER TRUNK | `CRATE_Monster` | iron **bolt slides** 1.45 studs out of the lid's loop (stays in the body's keepers) | **snap** 118°, overshoots and back | `Crate_Monster_Bolt` / `Crate_Monster_Lid` | 2,312 |
| `parcel` | THE PAPER & INK PARCEL | `CRATE_Parcel` | wax-sealed paper band **peels** off the seam and falls flat to the floor | flutter 96° | `Crate_Parcel_Peel` / `Crate_Parcel_Lid` (seal beat: `UI_Paper_Open`) | 1,526 |
| `seasonal` | THE SEASONAL PARCEL | `CRATE_Seasonal` | crescent **hook swings** 150° down out of the lid's eye | swing 104°, bob | `Crate_Seasonal_Hook` / `Crate_Seasonal_Lid` | 1,816 |

- **Curio Trunk**: a collector's chest. Teal panels in dark posts, gold corner brackets, three little drawers with knobs, a catalogue label and a pinned moth card (the Curl), side handles, bun feet, a stepped lid with a handle on back hinges.
- **Monster Trunk**: a hungry trunk. Violet planks flaring toward the rim in heavy iron, bone studs, claw feet, a humped lid with fangs, lamp eyes under iron brows (`candle_glow`, emissive in the atlas) and curled horns. A lower jaw of teeth on the rim shows only when it opens, with a red mouth lining and a tongue cushion inside.
- **Paper & Ink Parcel**: a kraft-paper box with folded wrapping ends and twine round it and crossed on the lid with a bow. It carries a shipping label with ruled ink, postmark rings, a stamp and a quill under the twine, with tissue inside and a box lid on a paper-tape hinge.
- **Seasonal Parcel**: a ribbed pumpkin hatbox on gourd feet. A leaf band with amber and plum leaves and a ribbon bow, a drum lid with a stem handle, a tendril and a leaf, and a moss felt lining.

No eggs, no slot machines, no sparkle stars. The owner's reference videos (`user references (must look)/`) were looked at for the idea of an item presented on a lit platform only; nothing is copied from them.

## Reveal archetypes (per item kind)

`CrateTypes.archetypeFor(crate, kind)` says how an item comes out; `CrateTypes.itemPose(archetype, alpha)` is the curve. Every archetype starts hidden in the glow and ends on `ItemAnchor`, facing the camera, at full size (spec), so Skip and Reduced Motion show the same item whatever the crate.

| Archetype | Motion | Used for |
|---|---|---|
| `rise` | up with a small turn (the first trunk's card) | unknown kinds |
| `turntable` | a slow 200° turn settling to face the camera | figures (skins, emotes, idles, poses) in the wardrobe and curio trunks |
| `unfurl` | comes up lying flat (edge-on), tips upright while it grows from 40% | banners, nameplates, titles (every crate); everything paper in the parcel |
| `flip` | a coin-flip hop | badges, stamps |
| `spiral` | spirals in from a 0.9-stud orbit, 540° | ability effects; everything in the seasonal parcel (a gust of leaves) |
| `leap` | flung past the anchor and back | figures and tokens in the monster trunk |

## Pieces

| Piece | File |
|---|---|
| Catalog (pure) | `src/shared/UX/CrateTypes.luau`: crates, parts, anchors, lid / latch / rattle / item curves, cues, archetypes, cameras, `final`, `problems`. Spec: `tests/CrateTypes.spec.luau`. |
| Blender builder | `tools/blender/crate/crate_family.py` (background Blender only). Writes `art/blender/crate/CrateFamily.blend`, `art/blender/crate/export/CRATE_{Curio,Monster,Parcel,Seasonal}.fbx`, `assets/crate/crate_family.json`, `docs/art/crate/family/*.png`. |
| Kit loader | `Presentation/Crate/CrateTempKit.load(crateType)`: the crate's own Model from `ReplicatedStorage.CrateKit`, else the wardrobe trunk (authored, else greybox), warned once. The kit says which crate it really is. |
| Stage | `Presentation/Crate/CrateStage`: takes `crateType` and `itemKind`. It drives every mover linearly and applies the catalog's poses: `setLid` on `lidAngle`, `releaseLatch` on `latchPose`, and the seal beat cracks the wax (wardrobe) or rattles the latch (`rattlePose`). The item follows `itemPose` (only an unfurling item is scaled, with `Model:ScaleTo`, back to 1). |
| Reveal | `Presentation/Crate/CrateReveal`: `input.crateType`; the header and the beats' cues come from the crate on the stage (`CrateTypes.timeline`). |
| Dev replay | `Controllers/CrateController` (Studio only): set `SS_ReplayCrateType` (`curio`, `monster`, `parcel`, `seasonal`), then `SS_ReplayCrate`. The id's first word picks the kind (`banner_x`, `badge_x`, `abilityVfx_x`, ...), so each archetype can be reviewed. |
| Audio | eight new `SoundRegistry` cues: the approved crate masters (and the paper panel masters for the parcel) at each crate's own pitch, until each has its own master. Mapping: `docs/audio/AUDIO_RUNTIME.md`. |
| Static rule | `tools/tests/ui-static-checks.mjs` rule 18: `crate_family.json` PASSes and matches the catalog's part names, anchor values, lid angles and latch numbers; presentation never reaches the roll. |

## The kit contract (each crate)

The same conventions as the Wardrobe Trunk ([CRATE_REVEAL](CRATE_REVEAL.md), "The kit"). Roblox model space from the pivot (the middle of the footprint on the floor), and the front (the camera side) is -Z. Each crate has five MeshParts: `CRATE_<Type>` (body), `_Lid` (pivot on the hinge; rotate about local X by `+lidOpenDeg` to open), `_Latch` (pivot on `LatchPivot`; `meta.latch` says how it moves), and `_Glow` and `_SeamGlow` (plain, material-free; the code tints them Neon). Anchors: `ItemAnchor`, `GlowCentre`, `LidHinge`, `LatchPivot`, `FloorFront`. Atlas: the existing `CS_KitAtlas2` on body, lid and latch, so **nothing new to upload but the meshes**. Budget 3,200 triangles per crate, every part closed (0 non-manifold edges, 0 exposed inward islands).

Review renders (`docs/art/crate/family/`): `<type>_closed_hero` and `<type>_open_reveal` are rendered from the reveal's own hero and reveal camera poses; `<type>_closed_34`, `<type>_open_34` (latch released, lid open) and `family_lineup` round them out.

## Upload checklist (done 2026-10-20; kept for the next crate)

1. Import each `art/blender/crate/export/CRATE_<Type>.fbx` with the Studio 3D Importer, **Set Pivot to Scene Origin**, keeping every MeshPart name.
2. Apply the existing `CS_KitAtlas2` SurfaceAppearance (the RolaWorks pack 102653601653637, never 108000362375188) to body, lid and latch. Leave `_Glow` and `_SeamGlow` material-free.
3. Assemble each crate as a Model named `CRATE_<Type>` under `ReplicatedStorage.CrateKit`, beside `CRATE_Trunk`. Place each part at `originFromPivot` + `boundsCentreFromPartOrigin`, with `PivotOffset` on its swing pivot, all anchored. Re-save `assets/crate/CrateKit.rbxmx`, and record the mesh ids in `assets/crate/crate_kit_assets.json` (the static check scans every id).
4. Playtest each with `SS_ReplayCrateType` + `SS_ReplayCrate`. Check that the lid clears the back wall and the latch reads (turn, slide, peel and fall, swing), and that the item's archetype lands on the anchor. Tune `CrateRevealView.CAMERAS` / the catalog anchors if needed (keep the manifest and the catalog equal; the static check enforces it).
5. Then the Shop passes `crateType` in its `CrateReveal.play` call when it sells or themes more than one crate.

## Honest gaps

- **Studio verification (2026-10-20), measured per frame on the stage parts:** Curio turn-button 90 deg, lid lifts to 100; Monster bolt slides 1.45 studs, lid snaps to 124 and settles at 118; Paper & Ink band peels (111 deg) and falls, lid flutters to 96; Seasonal hook swings to 154 and back to 150, lid swings to 104. No kit or load warnings. The band first sank under the rug (its paper is 0.39 behind its pivot); `CrateTypes.PEEL_REST` fixed it and the band now lies on the rug (seen). Not yet checked by eye: the item archetype curves frame by frame, Reduced Motion and Skip on each crate, a phone viewport.
- **The latch and lid cues are pitch variants** of the two crate masters and the paper panel masters. Each crate still needs its own recorded master, and the pitches need an ear check.
- **No shop wiring.** The server still has one crate (`Meta/Crate`, one pool, one price). Which crate type the Shop shows is a presentation choice the Shop's CRATES tab will pass as `crateType` (the default stays the wardrobe trunk).
- The room, the TEMP item card and the dust are still TEMP ([CRATE_REVEAL](CRATE_REVEAL.md)).
- The Monster Trunk's eyes rely on the atlas's `candle_glow` emissive mask; in the reveal camera the lid is open and the eyes face away, so whether they read as lit is still unchecked.
