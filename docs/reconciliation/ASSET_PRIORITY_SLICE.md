# Asset priority for the next slice

What has to be made, in what order, for the [NEXT_PLAYABLE_SLICE](NEXT_PLAYABLE_SLICE.md), split by discipline. Content beyond the slice (cosmetics, the Mastery set, Battle Pass) stays in [ASSET_PRODUCTION_BACKLOG](../content/ASSET_PRODUCTION_BACKLOG.md). Back to [CANONICAL_STATE](CANONICAL_STATE.md).

**P0** = the slice cannot be played end to end without it. **P1** = needed for the closed test to read as production quality. **LATER** = not for this slice.

## 1. Rules

1. **Final visible 3D is Blender-authored** ([art-bible.md](../art/art-bible.md) §17). Code builds colliders, markers, volumes and VFX, and positions and animates authored meshes; it never builds a visible prop that is called final.
2. **Placeholders are labelled and tracked.** Every placeholder on the path (today: the objective pumpkin ball, the TEMP title and countdown cards) has a row here with its replacement. A placeholder that is still on the path at CT-1 is a QA failure, not a quiet default.
3. **Reuse before making.** The Crooked Suburb kits (77 Blender assets on two shared atlases) are the default source for the Yard and the Hub.
4. **Uploads need explicit developer approval**, under the RolaWorks group only, with an ownership check recorded (the kit precedent). Asset ids are never guessed in code or docs.
5. **Blender builds run in a background Blender** (`blender -b --factory-startup`), never in the developer's interactive session.

## 2. 3D (Blender)

| Pri | Asset | Where | Reuse / new | Notes |
|---|---|---|---|---|
| P0 | **Objective pumpkin** (B-01) | Every match, the Yard, the podium | **New hero asset** | Replaces the code-built SmoothPlastic ball in `PumpkinSpawner.spawn`. Carved face, stem with the fuse anchor, heat states through material (orange → red glow, sparks anchor, ≤ 3 Hz pulse), readable loose/carried at phone size, carry clearance against all four monsters. The only glowing orange object in play |
| P0 | **The Hub Gate** (H-01) | Hub | New hero asset | Brightest, warmest light in the Hub; an in-world live board surface; walk-in trigger volume is code |
| P0 | Hub plaza, steps, facades, lanterns, spawn crescent | Hub | Kit reuse (houses, ground, lanterns, notice board) | Layout to blockout ([HUB_MINIMUM_SLICE](HUB_MINIMUM_SLICE.md) §2) |
| P0 | Yard unique set B-02…B-12 (scarecrows, stump, wheelbarrow, fence segment, leaf pile, Ring enclosure, tarot easels, Match Gate) | First Haunt | New, LOW each | [BEGINNER_PRODUCTION_BRIEF](BEGINNER_PRODUCTION_BRIEF.md) §10 |
| P0 | Yard porch, paths, scatter, lanterns, woods | First Haunt | Kit reuse | |
| P0 | Far-bank backdrop (river, closed lantern bridge, Spookside silhouette with the Gate glow) | First Haunt (and the Hub's view back) | New, MEDIUM | One silhouette band seen from both places |
| P1 | Night Fare Stop signpost and plaque | Hub | Kit reuse (street sign) | Optional in the slice |
| P1 | Crooked Suburb pass-1 roof shells re-solidified | Match | Fix existing | Re-upload needs approval |
| P1 | Decor pumpkin and hay-mound saturation fix | Match | Fix existing tints/swatches | Check against the new objective pumpkin |
| P1 | Bell tower entrance stair readability from the plaza | Match | Fix existing dressing | No layout change |
| LATER | Wardrobe, Practice Pen, Hall of Haunts statues | Hub | New | Menu-only in the slice |
| LATER | Every cosmetic (skins, Finishes, pumpkin skins, emotes, poses, podium effects) | n/a | n/a | [ASSET_PRODUCTION_BACKLOG](../content/ASSET_PRODUCTION_BACKLOG.md) P0–P3 |

## 3. 2D UI (from approved Figma)

| Pri | Asset | Used by |
|---|---|---|
| P0 | Design-system kit exported for Roblox: frames, paper and ink textures, cut corners, the Curl end-caps, focus ring, skeleton shimmer, loading mark (blinking carved eyes) | Every screen |
| P0 | **Monster portraits × 4** (painted, one per default skin; also the tarot card faces) | Monster rail, first pick, scoreboard rows, profile chip, Top 3 labels |
| P0 | Crooked Suburb map card and mode card (Keep the Pumpkin) | `LD-02` travel card, Gate board, intro title card |
| P0 | Loading and travel art: `LD-01` logo card, `LD-02`, `LD-04` return, `LD-GRAD` lantern bridge | Router, travel, graduation |
| P0 | Intro title card, objective card, countdown 3-2-1/GO, `TIME!`/`WINS!` stamps | Replace the TEMP cards in `Presentation/Cinematic/TitleCard` |
| P0 | Graduation stamp art (`WELCOME TO SPOOKSIDE`), bridge lantern beat | `PM-30g`, `GRAD-*` |
| P0 | Notice Board news art | Hub (the only "what's coming" surface) |
| P1 | Ranked locked-state crest placeholder (one neutral crest, no tier art) | `RK-01` |
| P1 | Graduate's gift title art (only if D-14 approves a graduation reward) | `GRAD-03` |
| LATER | Rank crests by tier, Battle Pass track art, Shop art, cosmetic thumbnails, banners and stamps | n/a |

## 4. Iconography

| Pri | Icons |
|---|---|
| P0 | The fixed currency and progress set ([MIDNIGHT_PAPER_AND_INK](../ux/MIDNIGHT_PAPER_AND_INK.md) §11): Coin, Account XP (lantern), Mastery (candles), Playtime (moon phase), Challenge (flame seal). **Not** the Pass XP moon ticket or RP crest in the slice |
| P0 | Action glyphs for the five actions on keyboard, Xbox, PlayStation and touch (verify which gamepad glyph images the engine already provides before drawing custom ones) |
| P0 | Attack icons × 4 (Pounce, Hex Gust, Phase Glide, Rattle Apart) in their reserved signal colours |
| P0 | Menu icons: Locker, Rewards, Challenges, Profile, Settings, Help, Party, PLAY |
| P0 | State icons: notification dot, lock, check stamp, "loose!" marker, carrier marker, warning, read-only |
| LATER | Shop, Pass, Customs, Leaderboard, Premium, group, cosmetic category icons |

## 5. VFX

| Pri | Effect | State |
|---|---|---|
| P0 | **Lit Fuse heat on the new pumpkin** (glow ramp, sparks, smoke curls, ≤ 3 Hz at max) and the **burst** | Needs building on B-01 (today the ball only gets the carrier beacon and tether) |
| P0 | Loose-pumpkin ring marker | Needed in matches and the Yard |
| P0 | Carrier beacon and curl tether, Ink Snap, Hex Gust telegraph, Phase look, Rattle scatter | Exist (`Presentation/Effects`), STUDIO-VERIFIED; art review on the new pumpkin |
| P0 | Yard: ink footprints, candle-yellow world-cue glint, leaf burst (needs the leaf sprite upload), translucent ink-sketch demo monster (L2) | New |
| P0 | Join-in-progress spawn-protection shimmer (static outline under Reduced Flash) | New, with the runtime protection window |
| P1 | Crooked Suburb drifting leaves (same leaf sprite) | New |
| P1 | Gate glow and live-board flicker | New |
| LATER | Podium effects, trails, attack VFX variants (none before Season 2) | n/a |

All VFX follow Ink Snap (darken, never white flash), the 3 Hz limit, and the Reduced Flash and Reduced Camera Motion settings. Decorative particles must be cuttable for a LOW quality tier.

## 6. Audio

**Gap first:** no audio direction exists. Before any sound is made, a short **audio direction brief** (P0) fixes: the sound palette for Crooked & Candlelit (wood, paper, wax, ink, soft bells, candle crackle; cute-creepy, never horror stingers), the music identity, the bus mapping (Master, Music, SFX, UI, Ambience; [CANONICAL_STATE](CANONICAL_STATE.md) §13), loudness targets, and the sourcing and licensing policy (authored or properly licensed only, uploaded under RolaWorks with approval).

| Pri | Set | Sounds |
|---|---|---|
| P0 | Objective | Grab thunk, carry hum, quick and charged throw, drop pop, score tick, Lit Fuse crackle and hiss rising with heat, burst, out-of-bounds reset |
| P0 | Movement and hits | Footsteps per monster family (one set acceptable for the slice), jump, land, dash whoosh, light bump, heavy impact (with Ink Snap), ragdoll and get-up |
| P0 | Attacks | Pounce, Hex Gust, Phase Glide, Rattle Apart signatures (keyed to the existing presentation markers) |
| P0 | Match flow | Intro lantern ignition and bell, countdown 3-2-1/GO, last 30 s cue, `TIME!`/`WINS!`, outro bell, Top 3 stamps, reward count-up, level up, Coins |
| P0 | UI | Focus, confirm, back, error, toast, claim success, Ready |
| P0 | Ambience | Crooked Suburb night bed; Yard bed; Hub bed |
| P0 | Music | One Hub/menu loop and one match loop (a final-30-seconds layer is P1) |
| P0 | Yard | [BEGINNER_PRODUCTION_BRIEF](BEGINNER_PRODUCTION_BRIEF.md) §11 |
| P1 | Graduation | Crossing swell, welcome stamp |
| LATER | Voice | Only if a voice-over or voice pack ever exists |

Every meaningful cue has a visual equivalent and optional cue text (LOCKED).

## 7. Animation

| Pri | Animation | Notes |
|---|---|---|
| P0 | Four monsters' idle, run, carry and starter attack | **Exist** (RolaWorks KeyframeSequences), no new clips needed |
| P0 | Yard props: scarecrow tumble, hat fly, wobble, broom swing, waddle-carry; gate open; fence sag | Code-driven motion on authored meshes |
| P0 | Hub Gate idle (board flicker, lantern sway) | Code-driven |
| P1 | Default victory poses × 4 | The Top 3 uses the generic fallback until then; a custom victory clip is not required at EA ([PROJECT_STATE.md](../../PROJECT_STATE.md)) |
| LATER | Emotes, signature poses | Mastery set |

## 8. Order of production

1. Audio direction brief and the B-01 objective pumpkin (both block everything visual and audible in a match).
2. Figma P0-1…P0-3 (foundations and components), then the 2D exports they produce (portraits, map card, loading art).
3. Yard blockout from kit reuse, after the Phase 1 isolation spike; then B-02…B-12.
4. Hub blockout and the Gate (H-01).
5. P0 audio sets, in match-first order.
6. P1 polish (Crooked Suburb fixes, drifting leaves, victory poses).

## 9. What placeholder art may exist at CT-1

Only: greybox colliders and invisible volumes; the generic Top 3 victory-pose fallback (no custom clip required); anything the developer explicitly accepts as TEMP in writing for CT-1, listed in the CT-1 test notes. The pumpkin ball, TEMP title cards and an empty audio mix are **not** acceptable at CT-1.
