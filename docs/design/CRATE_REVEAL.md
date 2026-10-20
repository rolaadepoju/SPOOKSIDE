# Crate reveal: the Wardrobe Trunk

**Status: HERO PROTOTYPE (2026-10-16), now on the authored trunk and played in Studio.** A physical reveal for the cosmetic crate: a crooked wardrobe trunk the camera approaches, whose wax seal cracks, padlock drops and lid heaves open on a hinge before the cosmetic rises out of amber light. Presentation lane only: the server's `store.openCrate` (roll, charge, grant, receipt) is untouched and the reveal is only ever played after it answered ok. Back to [[00_HOME]]. Rules: [CRATE_AND_COSMETICS_RULES](CRATE_AND_COSMETICS_RULES.md). Shop frame: [SHOP_PRESENTATION_V2](SHOP_PRESENTATION_V2.md) (item 7, "The Wardrobe Trunk"). Sibling: the monster unlock reveal (`Presentation/Unlock`, same structure).

Not an egg, not a slot machine, no sparkle stars, no casino language, no rarity words: the rules doc defines **no rarity tiers** (every eligible unowned item is equally likely), so the reveal shows ONE plain label (kind and scope, e.g. `SKIN · VAMPIRE ONLY`) and never a tier.

## Pieces

| Piece | File | Notes |
|---|---|---|
| Pure model | `src/shared/UX/CrateRevealView.luau` | beats, timings, Reduced Motion variant, Skip rule, first-view rule, label, duplicate-protection disclosure, EQUIP / CLOSE, the kit contract names and cameras, banned-copy contract. Headless spec: `tests/CrateReveal.spec.luau`. |
| Stage (3D room) | `src/client/Presentation/Crate/CrateStage.luau` | a `ViewportFrame` + `WorldModel`; every mover on its own tween; builds no geometry itself. |
| Kit / TEMP greybox | `src/client/Presentation/Crate/CrateTempKit.luau` | the ONLY module that builds crate geometry from code (marked `TempArt = "crateGreybox"`). Uses `ReplicatedStorage.CrateKit.CRATE_Trunk` (now present, see "The kit") and falls back to the greybox only when it is missing or incomplete. |
| Overlay + schedule | `src/client/Presentation/Crate/CrateReveal.luau` | `CrateReveal.play(parent, input, options)`. |
| Dev trigger | `src/client/Controllers/CrateController.luau` | Studio only: attribute `SS_ReplayCrate`. |
| Blender trunk | `tools/blender/crate/trunk.py` | writes `art/blender/crate/CrateTrunk.blend`, `art/blender/crate/export/CRATE_Trunk.fbx`, `assets/crate/crate_kit.json`, `docs/art/crate/*.png`. |
| Crate family | `src/shared/UX/CrateTypes.luau` | five crates on one stage (this trunk is the default): each one's model, latch, hinge, cues and per-item reveal archetypes. See [CRATE_FAMILY](CRATE_FAMILY.md). |
| Static rules | `tools/tests/ui-static-checks.mjs` rule 18 | centralised TEMP, no per-frame work, no asset ids, teardown, no purchase prompt, manifest vs contract. |

## The beats

Times are seconds from the start of the full mode. Each beat is its own moving piece (`MOVERS`): the camera, the two halves of the seal, the padlock, the lid, the seam light, the inner glow, the item, the candle flames and the dust.

| # | Beat | At | Length | What moves | Cue | Motion material |
|---|---|---|---|---|---|---|
| 1 | `approach` | 0.00 | 1.10 | the Shop goes dark (0.3 s), the room fades in, the camera dollies approach to hero; the header THE WARDROBE TRUNK fades in | none | |
| 2 | `sealCrack` | 1.10 | 0.45 | the wax seal splits along a zig-zag and the halves part and fall | `UI_Paper_Open` | `STAMP_HIT` |
| 3 | `lockDrop` | 1.55 | 0.65 | the padlock lets go of the staple and tumbles to the rug | `Crate_Latch` | `WOOD_HEAVY` |
| 4 | `lidHeave` | 2.20 | 1.10 | light leaks from the seam, then the lid swings 108 degrees about its hinge (slow start, weight, a small knock back); the camera starts easing to the reveal pose | `Crate_LidOpen` | `WOOD_HEAVY` |
| 5 | `glow` | 2.70 | 0.90 | the inner glow plate swells, the seam light gives way to it, the room warms (ambient + light colour), dust drifts in the beam | `Mastery_CandleLit` | `CANDLE_WAKE` |
| 6 | `stageCut` | 3.30 | 0.50 | **the stage cut**: a held breath between the lid and the item. The room's light dips 20% of its buildup (one sine, once) while the glow keeps swelling, then the item beat lands on the return. Light only: no flash, no camera move, silent on purpose. Reduced Motion and Skip never run it. | none | `CANDLE_WAKE` |
| 7 | `itemRises` | 3.80 | 1.30 | the cosmetic rises from the glow to `ItemAnchor`, a small turn settling out (an identity item's showcase settles in over it) | `Yard_Bell` | `PAPER_SETTLE` |
| 8 | `name` | 4.95 | 0.45 | the item name (display face) and ONE label, plus the duplicate-protection words, fade in (the identity profile card drops in) | `UI_Paper_Open` | `PAPER_SETTLE` |
| 9 | `ownedStamp` | 5.45 | 0.30 | the OWNED stamp lands crooked beside the name and stays | `UI_Stamp` | `STAMP_HIT` |
| 10 | `actions` | 5.85 | 0.40 | EQUIP and CLOSE fade in; controller focus lands on EQUIP | `UI_Success` | |

Total about 6.25 s (plus the 0.3 s hand-off). Order contract (checked by the spec and `problems()`): the seal finishes cracking before the lock drops, the lock is gone before the lid moves, the glow cannot start before the lid, the stage cut sits between the lid and the item beat, the item cannot rise before the glow. Every beat id in `REQUIRED_BEATS` has a branch in `CrateReveal`'s schedule (a static check, `ui-static-checks` rule 18), so every cue plays: the opening moments carry the crate's own cues (`CrateTypes.timeline`), the rest the shared ones, and the stage cut and the approach have none by design.

Every cue is an existing `SoundRegistry` cue (a spec test enforces it). The lock and lid have their own original masters (2026-10-19, `tools/music/sfx.mjs`, uploaded under RolaWorks): `Crate_Latch` (rattle, shackle release, the lock landing on the rug) and `Crate_LidOpen` (hinge creak rising with the lid, the knock at its stop). `CrateRevealView.CUE_GAPS` is empty. `UI_Stamp` is played by `Motion.stamp` itself.

## Per-item presentation (never a tiny icon over the trunk)

`CrateItemPreview.plan(input)` decides what stands on the stage from the catalog row, and `CrateReveal` builds it itself (the Shop only hands over `item`, `crateType`, `monsterId`):

| Item | What the player sees | Honest edge |
|---|---|---|
| **skin** | the actual monster wearing the skin template (`MonsterSkins`), idle looping, a turntable turn that settles facing the camera (the crate's archetype) | a skin without a template in this place keeps the TEMP card |
| **emote** with an uploaded clip | the compatible monster in its default skin plays the clip once as it appears (`EmoteClips`) | |
| **emote / READY / Select / result pose / social idle** with no clip yet | the compatible monster in its **idle**, plus the on-screen note "This animation is not in the build yet. The monster stands in its idle pose." Nothing is faked | only `vampire_emote_coin` has a clip today |
| **Inkwork, effect** | the monster in its default look plus "No preview of this one yet. ..." | |
| **title** | the real title on the physical hanging tag at the Shop display's size (`Presentation/Shop/IdentityDisplay`), then a sample player card: the viewer's own name with the title under it ("ON YOUR PROFILE") | |
| **nameplate / tag** | the physical hanging tag carrying the viewer's own name, the real world / profile treatment | |
| **banner / profile frame** | the placard on its rod with a sample profile card inside it | |
| **badge / stamp** | the physical collectible first (a card with its wax seal), then its placement: the seal pinned beside the viewer's name on a sample player card | |

Identity items are drawn by `Presentation/Crate/CrateIdentityShowcase` (it reuses `IdentityDisplay`, `UI/Ink/Identity` and `IdentityFace`; no new look). A ViewportFrame does not render a SurfaceGui, so the words are 2D faces laid over the viewport, exactly as in the Shop. The stage keeps its generic card fully transparent while a showcase stands (`itemHidden`). Skip and Reduced Motion call `showcase.final()` and `stage.final()`: the same end state (showcase and card visible, item risen), reached without any grant: the reveal grants nothing, and EQUIP NOW is unchanged.

## What the player reads

- **Name**: the cosmetic's display name, upper case, in the display face (shrinks to fit).
- **Label** (one): `KIND` or `KIND · SCOPE` from the catalog row: `SKIN · VAMPIRE ONLY`, `EMOTE`, `NAMEPLATE`. Never a rarity.
- **OWNED** stamp.
- **Disclosure** (plain text on the same screen, from `Meta/Crate.odds`, so the words are the odds):
  - always: `Items you already own are skipped.`
  - when the odds are supplied: `It chose from 12 items you did not own yet. Each was equally likely.`, `3 you already own were left out.`, `Odds list v1.`
  - the shop (not the reveal) shows `You own everything this crate can give you.` and disables OPEN when the pool is empty (`CrateRevealView.NOTHING_LEFT`).
- No pity, streak, countdown, scarcity, "congratulations" or purchase wording (`BANNED_COPY`, enforced by the spec).

The numerical odds the rules require **before** the confirm button belong to the CRATES tab (the odds slip, built from `store.catalog.crate.odds`); the reveal repeats the rule afterwards. The pool size is computed before the roll and includes the item that was rolled (`pool` items were possible).

## Actions

`EQUIP` (becomes a disabled `EQUIPPED` once accepted) and `CLOSE`. EQUIP sends `store.equip { slot, itemId, monsterId? }` built by `CrateRevealView.equipRequest` (a profile item takes its profile slot; a monster item takes its monster, else the worn one; an emote takes `emote1`). The server validates everything; a refusal shows a toast with `SliceViews.errorText`. When nothing can be worn (a universal monster item with no worn monster) CLOSE is the single action.

## Modes and accessibility

- **Reduced Motion** (`Kit.reducedMotion()`): no camera travel and no movement at all. The stage is put in its end state at once (open trunk, item risen, camera on the reveal pose, no flicker, no dust), the room fades in over `REDUCED_FADE` (0.12 s), then the name (0.12 s), the OWNED stamp (0.24 s) and the actions (0.45 s) appear. Ready at **0.57 s** (< 1 s, a spec test). Every beat's end state is kept; no beat is carried by motion alone.
- **Reduced camera motion** setting: the same single static pose even in full mode (`cameraPlan`).
- **Reduced Flash**: no flame flicker, no dust.
- **Skip**: the quiet SKIP control (top right) is focusable and available from the first frame until the actions appear; it jumps any running reveal to the same end state. B / Esc skips first, then closes (`Kit.openModal`).
- **Phone and tablet**: `Kit.whenCompact` re-lays the words higher with smaller buttons and swaps to the phone camera set (the trunk framed lower and farther so the words and thumbs clear it). Buttons are 48-64 px tall in reference pixels. Studio iPhone 17 Pro emulation found the OWNED stamp running off the right edge and the first phone camera putting the trunk under the words; the stamp now moves in like the unlock reveal's and the phone reveal pose pulls back and looks lower (contract updated; `evidence/Crate_Reveal_Phone.jpg`).
- **Controller**: SKIP is the first focus; EQUIP gets focus when the actions arrive; CLOSE is next; B closes. Gameplay input is paused for the duration.
- **First view only**: an item's reveal plays once per session (`plan`); a replayed answer after a reconnect is skipped. `force` overrides it (the dev trigger).
- All text is real text (not an image): the disclosure is readable by screen readers and on mobile.

## Hook for the Shop's CRATES tab

`ShopV2.luau` already wires this (the CRATES counter). The shape of the call, once per confirmed opening:

```lua
local CrateReveal = require(Presentation:WaitForChild("Crate"):WaitForChild("CrateReveal"))
-- inside the OPEN handler, once per confirmed opening:
local answer = Session.request("store.openCrate", {
	requestId = newRequestId(),
	oddsSnapshot = shown.snapshot, -- names the crate type and the monster
	crateType = shown.crateType, -- "curio" | "monster" | "parcel"
	monsterId = shown.monsterId, -- the Monster Trunk's chosen OWNED monster
})
if answer.ok and answer.data then
	CrateReveal.play(root, {
		crateType = answer.data.crateType, -- the crate the server opened: the reveal stands THAT crate
		itemId = answer.data.ref, -- the granted cosmetic (the server's roll)
		item = catalogRowById[answer.data.ref], -- the `store.catalog` row: displayName, kind, scopeLabel, monsterId
		odds = lastShownOdds, -- `store.catalog` `crate.odds` as the odds slip printed it ({ pool, skippedOwned, manifestVersion, priceCoins })
		replay = answer.data.replay,
		monsterId = wornMonsterId, -- the monster the player wears (the target of a universal item's EQUIP)
	}, { onClosed = refreshShop, onEquipped = refreshShop })
end
```

`root` is the Shop's root GuiObject (the reveal overlays it at ZIndex 60); pass `nil` to make the reveal its own ScreenGui (`SpooksideCrate`, layer 80). After CLOSE re-read `store.catalog` (the Coin balance and the pool changed). The reveal never charges, rolls or grants: it only plays a result the server already saved. A restricted player never reaches it (`RANDOM_ITEMS_RESTRICTED` is answered before anything happens).

## How to test in Studio

1. `rojo serve` (the production project: the reveal is in `src/client`), connect the plugin and Play (solo).
2. In the Explorer set the local Player attribute `SS_ReplayCrate` to any text, e.g. `skin_vampire_velvet`. The trunk plays (forced) with a SAMPLE result and sample odds (12 possible, 3 owned). EQUIP in this replay is a local stub: no server call.
3. Check: the beats in order; SKIP during the sequence lands on the end state and SKIP disappears; EQUIP then shows EQUIPPED; CLOSE and B close; controller focus; Reduced Motion (Settings) shows the end state in under a second; a phone viewport (Studio emulator) keeps the words clear of the buttons.
4. `SS_ReplayCrate` is connected only when `RunService:IsStudio()`; in a live server nothing listens (fail closed).

## The kit: trunk contract and upload checklist

The Blender trunk (`tools/blender/crate/trunk.py`, run with `blender -b --factory-startup`): plank body with a plum lining, iron rim, corner posts with gold caps, iron straps and a riveted band, Curl iron on the front and sides, Curl feet, an arched lid on iron bands hinged at the back, a gold hasp, a padlock under a cracked wax seal pressed with the Curl, an inner glow plate, a seam glow strip, two floor candles with flames. The whole trunk leans a little (a crooked travelling trunk). Palette: Midnight Paper & Ink (ink and plum wood, charcoal iron, old gold, wax red, amber light) on the existing `CS_KitAtlas2`, so **nothing new to upload but the meshes**.

Budget **4,000 triangles**; built **3,440** (body 2,020, lid 448, lock 296, seal halves 194 each, glow 12, seam glow 36, candles 160, flames 80). Contract: `assets/crate/crate_kit.json` (pieces, per-part triangles, sizes in studs, `originFromPivot`, anchors `ItemAnchor`, `GlowCentre`, `LidHinge`, `LockHang`, `SealCentre`, `FloorFront`, cameras `CameraMain` and `CameraPhone` with `approach`, `hero`, `reveal`). Review renders: `docs/art/crate/trunk_front.png`, `trunk_34.png`, `trunk_open_34.png`, `trunk_open_front.png`.

**Uploaded (2026-10-16, commit f6a0ba2).** `CRATE_Trunk.fbx` was imported with the Studio 3D Importer, Upload ON, Creator RolaWorks (9 of 9 meshes verified with GetProductInfo), assembled in Studio from `assets/crate/crate_kit.json` (each part at `originFromPivot` plus the bounds centre, its `PivotOffset` on the swing pivot, the lid on its hinge; `CS_KitAtlas2` on the atlas parts), saved as `assets/crate/CrateKit.rbxmx` and mounted as `ReplicatedStorage.CrateKit` next to ShopKit. Ownership manifest: `assets/crate/crate_kit_assets.json` (mesh ids, atlas ids, static check). The reveal plays on the authored trunk (`evidence/Crate_Trunk_Sealed.jpg`, `Crate_Trunk_Reveal_End.jpg`). Ownership incident: saving the cloned SurfaceAppearance made Studio create TexturePack 108000362375188 under the owner's PERSONAL account; the same id had already shipped in `assets/hub/kit/HUB_Gate.rbxmx`. Both now use the RolaWorks pack 102653601653637 (same maps), the id is forbidden and the check scans every shipped `.rbxmx`; all 293 asset ids in `assets/` and `src/` were verified RolaWorks. The original checklist follows for the record (steps 1 to 5 are done; `crate_kit.json` itself still reads `uploaded: false`, the ids live in `crate_kit_assets.json`):

Upload checklist (originally written before the upload):

1. Open `art/blender/crate/export/CRATE_Trunk.fbx` in Studio's 3D Importer with **Set Pivot to Scene Origin**; keep every MeshPart name (`CRATE_Trunk`, `_Lid`, `_Lock`, `_SealL`, `_SealR`, `_Glow`, `_SeamGlow`, `_Candles`, `_Flames`).
2. Apply the existing `CS_KitAtlas2` SurfaceAppearance (EmissiveTint 255/136/36) to every part except `_Glow`, `_SeamGlow` and `_Flames`, which stay material-free (the code tints them Neon amber).
3. Put the nine MeshParts in a Model named `CRATE_Trunk` under `ReplicatedStorage.CrateKit` (Rojo: add the `.rbxm` or a project entry). Anchor all parts.
4. Confirm each part's pivot is its swing point (lid at the hinge, lock at the staple bar, seal halves at the seal centre; `originFromPivot` in the manifest).
5. Record the mesh ids in `assets/crate/crate_kit.json` (`meshIds`, `uploaded: true`) with owner approval, then set the catalog art status.
6. Playtest `SS_ReplayCrate`: the lid opens to 108 degrees without clipping the back wall, the seal and lock fall to the rug, the glow plate sits under the rim. Tune `CrateRevealView.CAMERAS` if the authored proportions differ.
7. Record the two silent cues (padlock / latch drop, heavy wooden lid) and register them (`docs/audio/AUDIO_RUNTIME.md`).

## Honest gaps

- **Studio status.** The pure model is covered by headless specs and static rules. In Studio the reveal has been played on the authored trunk, including a real opening from the shop's CRATES tab (600 to 300 Coins, Cape Flourish) and an iPhone 17 Pro emulation pass (stamp and camera retuned). **Not verified:** Reduced Motion, Skip and controller on the reveal in an engine, and the seal/lock fall paths under close review.
- Per-item presentation now covers every kind (see "Per-item presentation"): skins and emotes were seen in Studio before the lineup (evidence Crate_Reveal_RealItem_VelvetMoth.jpg; the emote clip confirmed by its Animator track). **Not seen in an engine (no Studio in this pass):** the idle-with-note figures, the identity showcase (title / nameplate / banner / badge and the profile card), the stage cut, the four crates on the shop stage, the Monster Trunk picker, and Skip / Reduced Motion landing on the same end state. These are headless-checked only (specs and `ui-static-checks`); the phone placement of the showcase and the words needs a Studio pass.
- The **greybox trunk** (fallback only) is blocky. The authored Blender trunk is imported and is the shipped look; the two share names, pivots and dimensions but not exact silhouettes.
- The **room is still TEMP** (floor, rug, plum wall, moon window, two foreground posts). It needs its own Blender kit (or reuse of the Shop room) before ship.
- The **two silent cues** (lock, lid) and the absence of a crate-specific sting.
- Seal halves read as two wax discs in the greybox; in the Blender kit they are true shards of one seal.
- The disclosure line depends on the caller passing the odds it showed; without them only the always-on rule line appears.
- No Figma frame exists for the reveal's words yet; the layout reuses the unlock reveal's structure (name, label, stamp, two buttons).
