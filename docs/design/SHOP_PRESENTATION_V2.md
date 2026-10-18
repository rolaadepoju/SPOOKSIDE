# Shop presentation v2: the Curiosity Shop you walk into

**Status: DESIGN SHEET (2026-10-16). Presentation lane only: no runtime code, no products, no uploads.** The working purchase backend (`launchStore`, `launchReceipts`, `Economy/CoinPacks`, `ReceiptRouter`, the `store.*` intents) stays exactly as it is. This replaces only the presentation of the Coins shop (and sets the frame for the Monster, Skin, Animation and Crate shelves). Back to [00_HOME](../00_HOME.md). Related: [LAUNCH_STORE](../architecture/LAUNCH_STORE.md), [STORE_PROTOTYPE](../architecture/STORE_PROTOTYPE.md), [SHOP_VISUAL_FRAMEWORK_V1](../ui/SHOP_VISUAL_FRAMEWORK_V1.md), [CRATE_AND_COSMETICS_RULES](CRATE_AND_COSMETICS_RULES.md), [art bible](../art/art-bible.md).

Why v1 failed: a flat blue-grey panel, five spreadsheet rows and yellow Robux buttons. It read as a debug/admin product table. The earlier sheet (`Store_DesignSheet.png`) had good ideas (the dressing mirror, hanging tags) but flat greybox paper, no hero object and nothing to look at.

**The idea: the shop is a place, and the thing you can buy is the picture.** A crooked monster curiosity shop. 3D hero objects dominate. The UI is paper, wax, wood and ink that hangs in front of them.

## Deliverables

| File | What |
|---|---|
| `docs/art/reference/store/Shop_DesignSheet_v2.png` | contact sheet of all compositions |
| `docs/art/reference/store/shop_v2/Shop_1_landing.png` ... `Shop_8_phone.png` | the frames at 1920x1080 (phone 2340x1080, 19.5:9 landscape) |
| `tools/blender/store/build_shop_sheet.py` (+ `shop_props.py`, `shop_room.py`, `shop_fx.py`) | the scene and renders, background Blender only |
| `tools/blender/store/make_shop_lettering.mjs` → `docs/art/reference/store/shop_v2_lettering/` | new words cut with the in-house lettering engine (not uploaded, not in the runtime registry) |

Re-render: `node tools/blender/store/make_shop_lettering.mjs`, then `blender -b --factory-startup --python tools/blender/store/build_shop_sheet.py -- all sheet`. Real assets used, appended read-only: the Vampire and Werewolf default skins with baked textures and real clips (Select, Idle), the Candle Moon shrine, the coin language of `reward_coin_hero.png`. Everything else in the frames is a **code-built concept model** (art bible §17: none of it is production art; the asset list below names what must become Blender meshes). The "concept skin" is a hue-shifted copy of the real Werewolf colour map, labelled CONCEPT SKIN. The Vampire animation shown is the real Select clip; "The Velvet Bow" is a placeholder name.

## The paper layer (shared by every screen)

One rule makes this feel like a shop and not a menu: **everything the player reads is a physical piece of paper, wax, wood or ink, and it hangs in front of a lit 3D room.**

| Piece | Object | Notes |
|---|---|---|
| Category navigation | a crooked wood **sign rail** with eight paper tags: FEATURED / MONSTERS / SKINS / ANIMATIONS / EMOTES / PROFILE / CRATES / COINS | the active tag hangs level, lifted, candle-yellow, with a wax dot; the others lean at hand-cut angles. Width follows the word. Pure horizontal rail, never a Hub-style sidebar. |
| Info | a **hanging paper slip** on a brass hanger bar | pack/monster name in house lettering, the Coin amount with a real coin model, plain body text in the UI serif |
| Purchase action | a **perforated paper ticket** with a **wax stamp** | left stub: the price (Robux mark + number + the word ROBUX, or a Coin amount); right stub: a wax seal with the verb (BUY / OPEN). Pressing it is a STAMP. |
| State | a rubber **stamp** pressed on the paper | LOCKED / OWNED / NEW / SELECTED / CONCEPT (the existing `stamp_*` lettering plus new words) |
| Pack selector | a velvet **tray** of five little objects | the five real pack props at one uniform scale; the chosen one sits on a wooden step ringed in candle light |

No gradient buttons, no gems, no starbursts, no ribbons, no timers, no random-reward theatre. The Robux mark is the hexagon with a square cut-out beside the word ROBUX and the number, so the currency is never ambiguous. No Coins-per-Robux numbers and no product ids appear anywhere (the view model reads ids from `CoinPacks`, resolved per universe by `Economy/ProductIds`).

**Launch amendment (2026-10-18, lead launch spec).** A pack may carry ONE small ink stamp on its paper slip (the existing slip stamp, not a ribbon) with a label that is COMPUTED from the pack data in `UX/CoinShopView.labels`, plus one plain sentence saying why: "Best value" (most Coins per Robux: VAULT) and "Roster value" (the single pack that is the cheapest route to all six 600-Coin monsters: HAUL). "Most popular" is not shown until real purchase data names a pack. Still forbidden: discounts, "% OFF", strike-through or was-prices, countdowns.

The layer is designed once for a 2.45-unit-tall frame and scaled by frame height, so it keeps the same share of the screen on any aspect (the contact sheet uses a 16:9 and a 19.5:9 frame). On the sheet it is a world-space paper layer fixed to the camera; see "Runtime mapping" for how it is built in Roblox.

## Composition per screen

All screens share: the room (crooked planked walls in plum and teal, rafters, hanging amber lanterns, a moon window, velvet drapes, brass), a cool moon key and warm candle pools, floating dust and a few four-point glints, the rail at the top. Play-lane rule from the art bible applies to the room: the hero is always the brightest, most saturated thing.

1. **Shop landing** (`Shop_1_landing`). The **featured** thing on a velvet stage, left of centre, spot-lit, against the moon window with bats; a velvet rope and floor candles in front; the counter with a pouch at the right edge for depth. Today the featured item is the Vampire ("NEW", "FOR SALE", 600 Coins on a slip). FEATURED tag active. The room reads in one glance: stage, counter, wardrobe, trunk are the four destinations (see the camera moves).
2. **Coins category, POCKET selected** (`Shop_2_coins_pocket`). The **shop counter is the hero**; the camera comes in close on the velvet display pad. The pack is one small drawstring pouch and a handful of coins. Beside it, the paper slip (POCKET, 300 COINS), the tray, and the ticket (R$49 + BUY stamp).
3. **Coins category, VAULT selected** (`Shop_3_coins_vault`). Same counter, camera pulled back: the iron-banded VAULT chest dominates, lid thrown open, a heap of coins and a cascade over the counter, a few coins in the air, glints. Slip: VAULT, 8,000 COINS; ticket R$999.
4. **Monster category** (`Shop_4_monster`). The Vampire (real textured model, real Select clip) fills the left third on the velvet stage behind a velvet rope, with the real Candle Moon shrine (three candles lit) at its foot as the Mastery preview. Slip: VAMPIRE, THE VELVET FLICKER, BAT BURST and a plain line, 600 COINS, a LOCKED stamp pressed on the corner. Ticket BUY 600. The OWNED state replaces the LOCKED stamp with OWNED and the ticket with an EQUIP slip; the shrine keeps its candles.
5. **Skin preview** (`Shop_5_skin`). An owned Werewolf (real model) on two stands in front of the open wardrobe: CURRENT on the left, PREVIEW on the right (the concept recolour, labelled). Two hanging paper plates name them, an OWNED stamp sits on CURRENT, a paper strip carries MOONLIT PELT, CONCEPT SKIN and 300 Coins with a ticket. The wardrobe is lit from inside and is the visual bridge between the two.
6. **Animation preview** (`Shop_6_animation`). The Vampire mid-clip on the stage, with three onion-skin echoes of earlier frames of the same clip trailing behind it. A paper **playback strip** (frame ticks, a wax playhead, three level bars, "PLAYING") sits bottom left. Slip: THE VELVET BOW, SELECT ANIMATION, 250 Coins, CONCEPT. The echoes are the "this is moving" cue even in a still.
7. **Crate** (`Shop_7_crate`). **The Wardrobe Trunk**: a crooked travelling trunk with leather straps, brass corners, Curl feet and Curl ironwork, a big wax seal pressed with the Curl over the lid seam, candles on the lid and amber light leaking from the seam. Not a slot machine, not an egg. Slip: THE WARDROBE TRUNK, 300 Coins; ticket OPEN; a separate **odds slip** (exact odds on request, no pity timer); the note "Only for the monsters you own" with the owned monsters standing on a shelf above the trunk. Restricted players see the direct-purchase list in place of the odds slip (per CRATE_AND_COSMETICS_RULES).
8. **Phone composition of Coins** (`Shop_8_phone`, 2340x1080). The same hero object (HAUL selected) stays big. The category rail becomes a **swipe strip**: tags run off both edges, COINS centred and lit. The selected pack's slip sits right, the five-object tray bottom left, and **one large ticket** across the bottom is the only purchase target. It is a recomposition, not a shrunk desktop: the paper layer keeps its share of the frame and the 3D hero keeps its size.

## Motion plan

The runtime already has the material vocabulary in `src/client/UI/Ink/Motion.luau`: `INK_SNAP`, `PAPER_SETTLE`, `WOOD_HEAVY`, `CANDLE_FLARE`, `CANDLE_WAKE` (plus `GHOST_GLIDE`, `LIGHT_BOUNCE`). The brief also names `PAPER_LIFT`, `STAMP_HIT` and `CURL_REVEAL`, which are **not** presets in the code today. Mapping used here: `STAMP_HIT` = `INK_SNAP` through `Motion.stamp`; `PAPER_LIFT` = `PAPER_SETTLE` run backwards (a slip lifts and tilts away before the next one drops); `CURL_REVEAL` = a new small preset (a Curl draws on as a swept mask), as in the Top 3 winner reveal's Curl sweep. Adding `PAPER_LIFT` and `CURL_REVEAL` is a proposal, not an approved change. Under Reduced Motion every one lands on its final state at once; nothing is carried by motion alone.

**Several independent movers, always.** The room never holds still: drifting dust, candle flicker, lantern sway, curtain breathing, stage idle clip. Only the paper layer is calm.

**Entering the shop.** The rail drops in (PAPER_SETTLE, staggered 40 ms per tag, the active tag last and lifted); the stage rises (WOOD_HEAVY); candles wake (CANDLE_WAKE) and the room's key light comes up over 0.4 s.

**Changing category.** The camera dollies along the shop to the destination (landing → stage → counter → wardrobe → trunk) over 0.5 s with a small ease-out. The old slip lifts (PAPER_LIFT), the new one settles (PAPER_SETTLE). The active tag swaps: the old tag drops to its lean, the new tag lifts level and gets its wax dot (STAMP_HIT).

**Selecting a different pack (no screen reload).** Total 0.45 s, all on already-loaded objects:
1. the tray's chosen step lowers and the new step rises under the new pack (WOOD_HEAVY, small knock);
2. the old hero pack slides off the pad to its tray slot while it shrinks, the new hero grows out of its slot (the same model, scaled); the camera makes a small adjust (dolly 0.2-0.6 m and a 2-degree pitch) so a POCKET and a VAULT both get their composition;
3. the coins on the pad take secondary motion: stacks lean and settle, loose coins jitter once (a short physical settle, no per-coin tween storms; coins move as a few grouped rigs);
4. the heap's candle warms (CANDLE_FLARE) and the glow inside a heavier pack rises with its size;
5. the slip lifts away and the new one settles (PAPER_LIFT, PAPER_SETTLE); the ticket's price stub swaps while the stamp stays.

**Purchase confirmation after the server receipt** (never before; the flow keeps the existing rule that Coins are shown only after the `store.coinsGranted` push or a published balance). Kept to about 1.1 s:
1. the pressed ticket's stamp is already down (STAMP_HIT on press); while waiting, the pouch idles (a slow breathing squash), no coin spin;
2. on the receipt, the **pouch reacts**: a squash and release (LIGHT_BOUNCE), the tie curls wiggle;
3. **coins jump subtly**: three to six coins hop 6-10 cm and land; the heap settles; one CANDLE_FLARE;
4. a **paper receipt stamps**: a small slip drops from the spike (PAPER_SETTLE) and a PAID stamp lands on it (INK_SNAP, crooked);
5. the **balance updates**: the existing Currency pill counts up (LIGHT_BOUNCE) in the same beat as the stamp;
6. the receipt lifts away (PAPER_LIFT) and the ticket re-arms (CANDLE_WAKE).
A failed or cancelled purchase does none of this: the ticket stays put, one wood knock and a calm line on the slip.

**Audio hooks** (names only; no audio is uploaded or ids invented; they would use the owner-approved `SoundRegistry` path). All soft, physical, no casino:
- paper: slip lift, slip settle, tag swing;
- wood: tray step knock, stage rise, counter knock;
- coins: a few clinks (grouped, never a payout roll), one soft pour for the VAULT spill;
- candle: a small flare whoosh on CANDLE_FLARE / WAKE;
- select: a soft wooden tick on focus and on tag change;
- confirm: stamp thump plus a bell-less paper rustle (the counter bell may ring once on a granted receipt, a single note).
No rising pitch ladders, no jackpot stingers, no reel sounds.

## Controller focus plan

`STORE-01`/`STORE-02` stay the focus contracts; this restates them for the new layout.
1. Focus starts on the **category rail**: the active tag lit with a candle ring. Left/Right move along the tags; focus previews the shelf (the camera starts to dolly) and A enters it.
2. Down from the rail goes to the **pack selector** (Coins) or the item list (Monsters, Skins, Animations): Left/Right choose a pack, the hero swaps live (focus is selection, so nothing is bought).
3. Down again reaches the **purchase ticket**: A presses it. A second confirm is the stamp itself (hold-free; the server receipt is the confirmation).
4. Up reverses; B backs out one level (ticket → selector → rail → closes the shop to the Locker). LB/RB switch category from anywhere; on the Skin shelf LB/RB turn the previewed model.
5. Touch: the same objects are the targets; every ticket, tag and selector slot keeps at least 44 pt; the phone ticket is the only purchase target on that screen. Mouse: hover lifts a tag or slip by 6 px (PAPER_LIFT).

## Mapping to the Roblox runtime

Decision: **build the shop as a small world-space room** (a "Shop Room" model streamed in the Hub, with its own camera rig), with the paper layer as **screen-attached UI objects**, not a ViewportFrame scene.

| Option | Verdict |
|---|---|
| **ViewportFrame + WorldModel** inside a ScreenGui | good for the monster and skin previews (isolated lighting, cheap, already used by `StoreMirrorPresenter` for the dressing mirror) but weak for the room: no real lights, shadows, atmosphere or parallax; every prop is a clone in a separate world. Use it for **item previews** (skin stands, animation stage) and for the **tray minis**. |
| **World-space room** | gives real lighting, candle pools, haze, depth and independent movers for almost no per-frame code. The hero shots are a camera rig (CFrame tweens) over fixed set pieces. Chosen for the room, counter, stage, wardrobe and trunk. |
| Paper layer | ScreenGui built from the existing Ink kit (`UI/Ink`) with the TEMP shape kit replaced by authored paper meshes/images: rail, slip, ticket, stamps. The 3D coin icon on slips is an ImageLabel baked from the Blender coin (`reward_coin_hero`). This keeps layout, scaling, focus and safe-area rules in `UX/` view models. Only the **lettering** needs new uploads (owner approval). |

**Performance budget** (proposed, mid-tier phone as the floor): the room set pieces under about 25k triangles total streamed in; each hero pack under 3k triangles (the VAULT with its heap is the worst case) plus coins as **one mesh per heap** (not 200 parts) and at most about 12 loose coin parts that animate; at most 6 dynamic lights (candle pools as `PointLight` with small range, or baked into the SurfaceAppearance for far props), no per-frame `Heartbeat` tweens for coins or dust (use ParticleEmitters for dust and glints, a handful of hopping coin parts for the confirmation beat); the Vampire and Werewolf use the existing skin presentation path (one rig on the stage at a time; the other monsters are not loaded). Haze: Atmosphere + one beam cone `Part` with a transparent gradient; no volumetrics. Reduced Motion and the low graphics setting drop dust, glints, echoes and sway and keep the lighting.

**Which props become Blender meshes (art bible §17: all visible hero art is authored):** all five Coin packs, the coin, the trunk, the counter, the stage and rope, the wardrobe, the bell, the pad, the rail beam, the tray. The paper pieces (tags, slips, tickets) can be flat authored images/meshes. Everything in this sheet is a code-built concept stand-in.

## Asset list

| # | Asset | Kind | Status in the sheet | Needed for production |
|---|---|---|---|---|
| 1 | Coin (crooked bronze disc, teal enamel centre, house + Curl) | mesh, 3 mats | concept | Blender mesh, atlas, baked AO |
| 2 | POCKET: tiny teal drawstring pouch + handful | mesh + coins | concept | Blender mesh |
| 3 | POUCH: plum velvet pouch, cord, patch, spill | mesh | concept | Blender mesh |
| 4 | STASH: crooked lockbox, brass corners, padlock, heap, two stacks | mesh | concept | Blender mesh |
| 5 | HAUL: burlap sack, rope, coin pile and stacks | mesh | concept | Blender mesh (the sack needs real cloth folds) |
| 6 | VAULT: iron-banded chest, open lid, overflowing heap, spill | mesh | concept | Blender mesh; heap as one baked mesh |
| 7 | Wardrobe Trunk (crate): straps, wax seal with Curl, Curl feet and ironwork, lid candles, seam glow | mesh | concept | Blender mesh; seal and seam glow as emissive parts |
| 8 | Shop counter, velvet pad, front panels with Curl paint | mesh | concept | Blender mesh |
| 9 | Monster stage, stanchions and velvet rope | mesh | concept | Blender mesh |
| 10 | Wardrobe with open doors, costumes, rod | mesh | concept | Blender mesh |
| 11 | Counter bell, ledger, receipt spike, candles, lanterns, chandelier, shelves and jars, drapes | meshes | concept | Blender kit |
| 12 | Moon window with bats and tree | mesh | concept | Blender mesh + emissive sky |
| 13 | Category rail, paper tags, hanger bar, perforated ticket, wax stamp, Robux mark | paper layer | concept | authored images/meshes via Figma; the **Robux mark** must follow Roblox's brand guidelines |
| 14 | Lettering (tags, packs, numbers, VAMPIRE, stamps, CURRENT/PREVIEW, BUY/OPEN, captions) | PNG | cut, not uploaded | add to `tools/ui-art/lettering.mjs`; uploads need owner approval |
| 15 | Vampire, Werewolf | real skins | real | none (existing) |
| 16 | Candle Moon shrine | real | real | none (existing) |
| 17 | Concept Werewolf skin ("Moonlit Pelt") | recolour | placeholder | real skin art when a skin exists |
| 18 | "The Velvet Bow" animation | name only; the clip shown is the real Select clip | placeholder | an authored cosmetic animation |
| 19 | Dust, glints, bat silhouettes | FX | concept | particles/decals |
| 20 | Paper receipt slip with PAID stamp (confirmation beat) | paper layer | **not drawn on the sheet** | to design |

## Self-critique (honest)

Judged on the contact sheet and the full-size frames.

- **Would this look impressive in a TikTok clip?** Partly. The strongest moments are the VAULT (an open chest overflowing, coins in the air, glints), the Vampire in front of the moon window and the animation echo frame. In motion (selection swap, stamp, coin hop, candle flare, camera dolly) these would clip well. The stills are cosy rather than spectacular: the lighting is flatter and brighter than the art bible's "carved light in a dark world", the world is code-built low-poly, and the Pocket, Skin and Crate frames are calm. Not yet clip-worthy without the motion and real Blender art.
- **Could someone identify SPOOKSIDE with the logo removed?** Mostly yes: crooked painted-paper tags in the in-house lettering, the Curl on the hardware, ink-plum and teal with candle amber, the textured monsters, the coin with its smoke Curl. The weaker part is generic: the shop interior (planks, shelves, jars) could belong to any cosy fantasy game until the Blender kit gets the Crooked Suburb's silhouettes.
- **Does the item dominate over the UI?** Mixed, and the main weakness. The hero is clearly the focus in the VAULT, HAUL (phone), Vampire and Werewolf frames. In the Pocket frame the pouch is small by design and the slip, ticket and rail frame it with about the same visual weight; in the Skin frame the strip and ticket are heavy. The rail alone takes the top ~20% of every frame. Mitigations in the design: the paper layer is capped by frame height, the slip can shrink to a tag and the ticket to a stamp when the hero is small, and the rail can collapse to the active tag plus a peek on phones after the first visit. This is the item to keep tuning in Figma and Studio.
- **Does this resemble a simulator cash shop?** No. There are no glowing gems, starbursts, gradient buttons, timers, "x2" ribbons or flashing deals; the action is a stamped paper ticket; coins read as a quantity of objects. The one risk is the VAULT coin cascade: it must stay a calm, single physical beat and never loop into a payout show.
- **Does it look like a debug menu?** No. Nothing is a table, a flat panel or a default control; the layout comes from objects in a lit room.
- **Could the Coin page be described as "five horizontal rows with purchase buttons"?** No. The Coins page is a counter with one large hero pack, a tray of five different physical objects as the selector, one slip and one ticket. The five packs differ in shape (tiny pouch, tied pouch, lockbox, sack, chest), not in the size of one icon.

The last three answers are NO, so no second iteration was triggered by the checklist rule; the "item dominates" answer is a qualified yes/no and is recorded as the open tuning item above.

## Not done / needs the owner

- No runtime code, no Figma frames (Figma remains the source of truth for the paper layer), no uploads, no product or price changes. Prices shown are the current `Economy/CoinPacks` values and the PROPOSED animation (250) and skin (300) points from `LaunchCatalogPricing`; the Robux numbers still require the final economy review.
- Studio verification of the room, the camera moves and the performance budget is open: this was done in background Blender only.

## Lead review (2026-10-16)

PASS as the implementation direction. Corrections required in implementation:

1. The category rail is too heavy (about 20% of the frame). Make it smaller and quieter. On phone it is a horizontal strip with a visible "more" affordance.
2. One price per view, on the ticket. Remove the duplicate price from the slip (Monster, Animation, Skin frames) so the item dominates.
3. Use Roblox's official Robux glyph for every Robux price.
4. No sparkle-star decals (a simulator cue). Use a soft candle glow and the physical coin spill only.
5. Give the room SPOOKSIDE architecture: crooked beams, Curl ironwork, candle niches, moonlit window. The current interior is generic.
6. All props except the real monsters and the Candle Moon shrine are concept geometry. The counter, five coin packs, ticket, wax seal, tag rail, stage and trunk must be Blender-authored meshes (art bible §17) before they ship.

## Production kit (2026-10-16)

Slices A (landing) and B (Coins) now have Blender-authored production meshes: `tools/blender/store/shop_kit/build_shop_kit.py` (background Blender only) builds the room, shelves, drapes, counter, five Coin packs, coin, tray, tag rail, ticket, wax seal and stage on the shared CS_KitAtlas2 atlas (nothing new to upload). The asset contract the runtime codes against is `assets/shop/shop_kit.json` (sizes, pivots, `_Lid`/`_Spill` sub-parts, `HeroAnchor`, `SlotN`, camera CFrames, triangle counts, `uploaded: false`). FBX per piece: `art/blender/store/shop_kit/export/`; review renders: `docs/art/reference/store/shop_kit/`. The lead-review corrections are applied: no sparkle-star decals, one price per mock view, a small rail, SPOOKSIDE architecture in the room. The Robux glyph and all lettering are mock text in the renders only.
