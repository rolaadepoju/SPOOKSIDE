# Curiosity Shop v2: runtime (slices A to F)

Back to [00_HOME](../00_HOME.md). Design: [SHOP_PRESENTATION_V2](../design/SHOP_PRESENTATION_V2.md) including its "Lead review" corrections. Backend (unchanged): [LAUNCH_STORE](../architecture/LAUNCH_STORE.md).

**Status (2026-10-16):** built, headless-tested and reviewed in Studio, slice by slice (see "Studio review" below). **The shop is NOT player-facing in any published place**: `PlaceConfig` `devStore` is `false` and `launchStore` / `launchReceipts` are off, so the Locker has no shop door. Turning it on for the private dev universe was refused by the permission system as a real-money change and waits for the owner's explicit approval. Still not verified: gamepad navigation (hand-driven), Reduced Motion, and anything on a real phone or console.

## What players see

A lit 3D room in a ViewportFrame with a small, quiet paper layer over it.

| Piece | What it is | Source |
|---|---|---|
| Scene | the room, the counter, the selected Coin pack on the pad, a tray of all five packs, candle light | `Presentation/Shop/ShopScenePresenter` over `ShopTempKit` |
| Rail | eight small paper tags (FEATURED, MONSTERS, SKINS, ANIMATIONS, EMOTES, PROFILE, CRATES, COINS). At most 8% of the frame height (lead review 1). FEATURED and COINS are live; SKINS and EMOTES go live when the catalog has real items for a usable monster (slices D and E, below); MONSTERS goes live while the catalog lists a Coin monster the player does not own (2026-10-18: default look on the stage, 600 Coins, LEVEL 5 lock below the gate, the paper confirm card, `store.buyMonster`, then the unlock reveal; owned = OWNED + LOCKER; all owned = a sign pointing to the Locker); the other tags show a paper "Coming soon" sign | `ShopSceneView.build` / `layout` |
| Slip | ONE paper slip: pack name and Coins. Never a price (lead review 2) | `ShopSceneView.slip` |
| Ticket | ONE perforated ticket: the official Robux glyph, the Robux number alone, the word ROBUX, and the wax-seal BUY. Pressing it is a stamp | `ShopSceneView.ticket` |
| Tray | the five objects ARE the selector: invisible 44 pt+ targets on the tray's projected slots, a candle ring under the chosen one | `ShopSceneView.layout` (`tray`) |
| Note | one calm paper note: waiting, cancelled, failed | `ShopSceneView.note` |
| Receipt | after the server confirms: a paper slip drops, PAID is stamped, it lifts away | `ShopV2.showReceipt` |

Landing (slice A): FEATURED shows the Vampire on the stage ONLY when `DevTestGate.vampireTest()` is open (the owner's production-test place and the private-dev Hub with the Studio gate); otherwise the featured Coin pack (STASH). On the landing the Vampire is not for sale: a slip stamped TEST ONLY, no ticket.

## Gating

| Switch | Result |
|---|---|
| default (`storePreview`, `launchStore`, `launchReceipts` OFF, `devStore=false`) | no door in the Locker: the shop is not player-facing. Unchanged |
| flags on (live config, or Studio `DevStoreEnable = true` / the private-dev `devStore`) | the Locker's "The Curiosity Shop" door opens the **new** shop |
| `storePreview` on but `store.coins` off | the new shop opens; COINS is a "The Coin counter is shut." sign; nothing is sold |
| Studio and Workspace attribute `DevStoreTable = true` | the OLD Coins table (`CuriosityShop` with `CoinShopPanel`) opens instead: an internal tester, never for players (`ShopV2.devTable`, `ui-static-checks` rule 17) |

## The kit contract (the Blender worker's side)

`UX/ShopKitContract` is the single list of names. Import the Blender kit as `ReplicatedStorage.ShopKit`; the scene uses it when it is complete and otherwise builds the TEMP greybox (one warning names what is missing; it is all-or-nothing).

- Pieces (direct children or descendants, Model or MeshPart): `SHOP_Room`, `SHOP_Counter`, `SHOP_Coin_Pocket`, `SHOP_Coin_Pouch`, `SHOP_Coin_Stash`, `SHOP_Coin_Haul`, `SHOP_Coin_Vault`, `SHOP_Coin_Single`, `SHOP_PackTray`, `SHOP_Stage`. Reserved for the paper layer and not needed by the scene: `SHOP_TagRail`, `SHOP_Ticket`, `SHOP_WaxSeal`.
- Optional sub-parts of a coin pack: `<piece>_Lid` (Stash, Vault) and `<piece>_Spill` (Pocket, Pouch, Haul, Vault). The spill gets its own short settle tween when the pack lands.
- Anchors (Part or Attachment, found anywhere under the kit): `HeroAnchor`, `Slot1` ... `Slot5` (the tray, in `CoinPacks` order POCKET, POUCH, STASH, HAUL, VAULT), `CameraMain`, `CameraPhone` (the CFrame is the camera; optional attribute `FieldOfView`).
- Space and origins: `SHOP_Room`, `SHOP_Counter` and `SHOP_PackTray` are authored in WORLD space beside the anchors and used as they are. Coin packs, `SHOP_Coin_Single` and `SHOP_Stage` have their origin at the centre of their base; the scene places them on an anchor and scales each pack to its hero height (`ShopKitContract.TEMP_LAYOUT.heroHeight`). The tray shows the same objects at `TRAY_SCALE` (0.2).
- Manifest: `assets/shop/shop_kit.json` (written by the Blender worker). `pieces` and `anchors` may each be a list of names or a map keyed by name. When the file exists, `ui-static-checks` rule 17 fails if a required name is missing; `ShopKitContract.validateManifest` is the same check in Luau.
- Rojo: the imported kit must be mapped to `ReplicatedStorage.ShopKit` by whoever imports it (like `MasteryKit`). Nothing here maps it.

## The kit is imported; TEMP remains only as a fallback

The authored kit is uploaded under RolaWorks (43 of 43 meshes verified) and mounted as `ReplicatedStorage.ShopKit` (`assets/shop/ShopKit.rbxmx`, ownership manifest `assets/shop/shop_kit_assets.json`, static check). The scene uses it. The code-built greybox below runs only when the kit is missing or incomplete. It is centralised in `Presentation/Shop/ShopTempKit` and marked `TempArt = "shopGreybox"` on every part (art bible §17: allowed only as a temporary placeholder). `ui-static-checks` rule 17 fails if any other shop module builds parts, if any shop module runs per frame or names an asset id, or if the greybox constructor stops marking its parts. TEMP in the UI follows the existing convention (`TempArt` attributes: `waxDot`, `slipHanger`, `chosenMark`, `railMore`). The paper art (rail tags, slip, ticket, wax seal) uses the existing Ink shapes until the authored Figma paper layer exists.

## Robux glyph

The project defined no Robux mark. The ticket prints Roblox's built-in glyph, the private-use character U+E002 (`ShopSceneView.ROBUX_GLYPH = utf8.char(0xE002)`), which Roblox fonts render as the Robux symbol. It sits in the companion face (Builder Sans, a Roblox built-in), in the number's label. `ui-static-checks` requires it to be defined once, in `ShopSceneView`. **Unverified in Studio:** if a face does not render it, the ticket would show an empty box; fix in the one place. The brand rule (doc asset 13) still applies to any later authored mark.

## Motion (existing presets only)

| Moment | Mapping |
|---|---|
| select another pack (~0.45 s, no reload) | the old slip lifts (PAPER_LIFT = PAPER_SETTLE backwards: `ShopV2.swapSlip`), the new one settles (`Motion.paperSettle`); the old pack slides to its tray slot and the new one lands (WOOD_HEAVY: rise, one knock, still); the `_Spill` coins settle with a short tween; one CANDLE_FLARE; a tiny camera adjust (`TEMP_LAYOUT.adjust`) |
| change category | the camera dollies 0.45 s; the active tag lifts level and gets its wax dot (STAMP_HIT = `Motion.stamp`) |
| press BUY | STAMP_HIT on the wax seal |
| confirmation (server push or balance rise only) | the pack hops twice (LIGHT_BOUNCE), four SHOP_Coin_Single coins jump a hand's width and land, one flare, the receipt drops (PAPER_SETTLE) and PAID stamps (STAMP_HIT), the balance counts up (`Motion.count` + squash), the ticket re-arms (CANDLE_WAKE). No confetti, no sparkle stars |
| cancel or fail | one wood knock, a calm paper note |

`CURL_REVEAL` is not used (the doc proposes it; not an approved preset). Reduced Motion: instant swaps, the camera does not move, same final state, no flicker or hop. Reduced Flash: no flare, no flicker. No per-frame work anywhere: TweenService and events only; the scene tears down fully on close (`destroy`, viewport `AncestryChanged`, models, tweens and the idle clip all released).

## Phone

A purpose-designed composition (`ShopSceneView.layout`, `isPhone`): the hero object keeps its size (a closer camera aimed so the tray runs bottom-left), the rail becomes a scrolling strip across the top with edge fades and a candle chevron that show only while there is more to swipe, the active tag centres on selection, and ONE large ticket (at least 40% of the width, at least 44 pt) sits along the bottom right. The slip and the Coins on hand sit in the right column.

## Controller

`SHOP-01` in `UX/SliceFocusMaps`: rail (Left/Right between tags, focus previews the shelf), Down to the tray (Left/Right choose a pack; focus is selection, nothing is bought), Down to the BUY ticket (A presses it), Up reverses, Right from the rail reaches the close seal. B steps back one level (ticket to tray to rail, `Shop.back`) and closes from the rail.

## Slices D and E: SKINS and EMOTES (the first real Vampire cosmetics)

`UX/ShopCosmeticsView` (pure) builds two shelves from the server's `store.catalog` answer (`ShopV2` reads it once on opening; if the store is off it answers an error and the tags stay "Coming soon"). `ShopSceneView.build(state, { vampire, catalog })` makes the SKINS and EMOTES tags live when their shelf has at least one entry.

| Rule | Where |
|---|---|
| A shelf lists Coin or Robux cosmetics of one kind (`skin`; `emote`) for a monster the player owns. Art `PLANNED` items, Mastery rewards (earned, never sold) and universal items (no monster to stand on the stage) never appear | `ShopCosmeticsView.build` |
| A DEV-gated monster (the Vampire) is invisible while its gate is closed: the server's catalog already drops it and the view drops it again (`options.vampire`, the same pattern as the landing). With the gate open the Vampire's items show even before the monster is owned, but nothing is buyable until it is | `gateOpen`, `StoreHandlers.visible` |
| One price per view, on the ticket, in Coins with the Coin glyph (`Icons coin`); the word under it is COINS. Owned items show an OWNED stamp on the stub instead of a price | `ShopCosmeticsView.ticket` |
| A Robux-only item (Curtain Call, `productId` 0) is NEVER a buy: no ticket, no price anywhere, and the slip says "Not on the counter yet. It comes to the shop later." | `ticket` returns nil, `statusLine` |
| BUY sends `store.buyCosmetic` with a fresh request id (`shop-<guid>`; a retry of the same item after `SERVICE_UNAVAILABLE` reuses the id so the server replays instead of charging twice). The shelf is then read again (`store.catalog`), the Coins on hand count to the saved balance, a receipt slip stamps PAID, one candle flare, and the ticket becomes EQUIP | `ShopV2.actOnItem` |
| EQUIP sends `store.equip { slot, itemId, monsterId }`. A skin uses `skin`; an emote uses `emote1` unless it is taken, then the first free emote slot (all four taken: `emote1`, a deliberate replace). Already equipped: EQUIPPED, not pressable | `ShopCosmeticsView.slotFor` |
| Refusals are calm paper lines (no code shown): `INSUFFICIENT_COINS`, `ALREADY_OWNED`, `MONSTER_NOT_OWNED`, `SERVICE_UNAVAILABLE` and the shared copy for the rest. One wood knock | `ShopCosmeticsView.errorText`, `SliceViews.errorText` |

**The 3D hero** (`Presentation/Shop/ShopScenePresenter`, hero kind `figure`): the monster stands on the existing `SHOP_Stage` anchor (the same stage the landing Vampire uses). A skin wears its template from `ReplicatedStorage.MonsterSkins` (`Catalog/SkinTemplates.templateName`, e.g. `SS_Vampire_Skin_Alt_FBX`) when this place holds it; otherwise the default skin, and the slip hangs a paper tag "Preview soon" (never a broken model; `scene.previewReady`). An emote plays its clip from `Presentation/EmoteClips` on the cloned skin's Animator at Action priority over the idle: one play, a 1.4 s pause, again (a delayed call per play, nothing per frame). Reduced Motion plays it once. An emote with no uploaded clip shows the idle and "Preview soon". Everything is cancelled on selection change and on close.

**The wardrobe row** is the tray's counterpart: the shelf's items as paper tags in one scrolling row along the bottom, left of the ticket (`ShopSceneView.layout`'s `wardrobe` and `chipH`; layout mode `"wardrobe"` of `layoutItems` / `layoutProblems`; the SVGs are `docs/ui/runtime-validation/layout/shopwardrobe-*.svg`). Tags are kept between catalog re-reads so a controller's focus does not jump. The tags are TEMP paper (the same Ink shapes as the rail tags).

**Controller:** the wardrobe row reuses the `tray` node of `SHOP-01`: rail, Down to the chosen tag (Left/Right choose; focus is selection, nothing is bought), Down to the ticket (A presses it), Up reverses; B steps ticket to tag to rail, then closes (`Shop.back`). A ticket that does not exist (a Robux item) is skipped.

## Slice F: CRATES (the crate lineup's counter)

**Lineup (2026-10-20).** The counter offers four crates, one product each: Curio Trunk (300), Monster Trunk (350), Paper & Ink Parcel (200) and the Seasonal Parcel (COMING SOON, no price). Their short tags are the **wardrobe row** under the stage (`ShopSceneView.rows`); the open crate's own `CrateKit` model stands on the stage (hero kind `crate`, `ShopScenePresenter.showCrate`, scaled to the stage's picture), the slip on the right names it and says what it holds and what can come out right now ("8 titles, 4 badges"), the ticket carries that crate's own price, and the odds slip on the left lists every item with its kind and its percentage. The **Monster Trunk** adds a **monster picker** row above the tags (right of "SHOP THE SHELVES"): one tag per OWNED monster, honest about its state ("Witch . 3 left", "Ghost . all owned", "Werewolf . too few left"); a disabled monster keeps its reason on the slip and has no ticket. The confirm card names the monster. Layout: `ShopSceneView.layout` adds `crateDirect` and `picker` (mode `crates`; spec on every device and UI size). Controller: crate tags go Up to the chosen monster tag (when shown), monster tags Up to the rail and Down to the crate tags; phone: the odds slip takes 60% of the hero's side so the crate stays visible. `UX/ShopCrateView.lineup/pick/request/pendingKey` and `ShopSceneView.crateView(view, st)` are the pure side (`tests/ShopCrate.spec.luau`); `store.openCrate` sends `crateType` and `monsterId` with the snapshot.

`UX/ShopCrateView` (pure, `tests/ShopCrate.spec.luau`) reads the `crates.lineup` block of `store.catalog` (per crate: `priceCoins`, `status`, `canOpen`, `reason`, `odds`; the Monster Trunk per owned monster). The text below describes one crate's view (the original single-trunk wording, still accurate per crate). The CRATES tag is live when the catalog reports the crate for a player who is not restricted and has something in or skipped from the pool; a restricted player gets a plain "Crates are closed" sign (everything in a crate can be bought directly), and without a crate block the tag stays "Coming soon". The 3D trunk is the reveal's own scene; the shop keeps its calm room and shows paper only.

| State | What the counter shows |
|---|---|
| open | slip "The Wardrobe Trunk" with one calm line, the ODDS slip, the Coin ticket (Coin glyph + 300 + OPEN) |
| too few Coins | the same, OPEN dimmed (still shows 300), the slip line "Not enough Coins yet." |
| empty pool (owns everything eligible) | no ticket and no price; the slip line and the odds slip say "You own everything this crate can give you." |
| restricted | a paper sign, no odds, no ticket |
| opening in flight | OPEN reads WAITING, not pressable |
| refused | one calm paper note (existing error copy, `ShopCrateView.errorText`) |

**Odds slip (before the confirm step, plain text on the same screen):** the pool size, "Each item is equally likely.", "Items you already own are skipped." (plus how many were left out), "Odds list vN." and a scrolling list of every item with its own percentage (basis points from `Crate.odds`, e.g. `8.33%`, summing to exactly 100%). It never prints the price (one price per view).

**Flow:** OPEN on the ticket raises a paper confirm card (not a Roblox prompt) restating the Coin price and the odds line, with OPEN and NOT YET. OPEN sends `store.openCrate { requestId, oddsSnapshot, crateType, monsterId? }` (a retry reuses the id only after `SERVICE_UNAVAILABLE`, and only for the same crate and monster), the catalog and balance are read again, then `CrateReveal.play(holder, { itemId, item, odds, replay, monsterId }, { onClosed, onEquipped })` plays the server's result; closing the reveal reads the shop again and returns the controller to the ticket.

**Controller / phone:** the ticket joins the `SHOP-01` order (rail, Down to the ticket). While the confirm card is up everything behind it is unselectable; focus lands on NOT YET (the safe answer), Left/Right swap, B steps back card, ticket, rail, then closes. Layout modes `crates` and `crateConfirm` of `ShopSceneView.layoutItems` are checked on every device (`ui-layout-render` writes `shopcrates-*` and `shopcrateconfirm-*`).

## Kit normalization (`tools/roblox/normalize-shop-kit.mjs`)

Studio review found the imported kit invisible: the 3D Importer brings every mesh in at 1/100 scale around its import origin and no part had the atlas. The tool (idempotent, `--check`) fixes the saved kit file:

- **Scale:** rescales each MeshPart about its piece pivot into room space (the import origin derived from `SHOP_Room`'s contract centre) and sets piece pivots; all parts then match `shop_kit.json`.
- **Atlas:** adds the RolaWorks `CS_KitAtlas2` SurfaceAppearance (ownership verified, ids listed in `shop_kit_assets.json`).
- **PrimaryPart:** clears every PrimaryPart. The importer gave each piece a PrimaryPart with a 90 degree rotated (and import-scaled) PivotOffset that overrode the room-space WorldPivot, so `PivotTo` stood the stage dais up as an 11.7-stud arch on the counter and hid the monster.

Presenter fixes from the same review: plain kit parts (flames, moon, moon glass) are tinted, flames match the authored `*_Flames` names and merged flame strips breathe in colour instead of size, tray minis use the kit `miniScale` 0.33, and the authored stage stays where the kit puts it (the figure stands on its `StandPoint`, faces the hero camera a little turned, grounded by its visible parts because the hidden RootPart hangs below the feet; stage shots use the kit's `CameraStage`, tuned in Studio). ShopV2 hides the Roblox chat window (`ChatWindowConfiguration`) while the shop is open, because it covered the category rail, and restores it once on close; the paper settle runs only when there is a slip, so no stale Featured slip shows on a coming-soon sign. The Locker no longer shows a saved but gated monster (the dev-gated Vampire) as equipped.

## Studio review (2026-10-16)

Seen in Studio (private-dev Hub cloud session; evidence in `docs/testing/evidence/ShopV2_*.jpg`) unless noted.

| Slice | Outcome |
|---|---|
| A, landing | the kit renders as a room after normalization (`ShopV2_Landing_Kit_Studio.jpg`); Featured Vampire on its dais with the monster facing the camera (`ShopV2_Featured_Vampire_Stage.jpg`) |
| B, coins | the tray of five packs, the Vault swap (`ShopV2_Coins_Tray.jpg`, `ShopV2_Coins_VaultSwap_Studio.jpg`) and a **Studio test purchase through the BUY ticket**: receipt granted, saveOk, 43 to 8,043. The Robux glyph renders on the ticket in the captures. Receipt run 3 (Pocket x3, Pouch x2, Stash, Haul, Vault): all granted with saveOk, 8,043 to 23,743, persisted exactly after rejoin |
| C, featured and the monster stage | Featured Vampire on `SHOP_Stage` (above) |
| D, skins | Velvet Moth (BUY, Coins) and Curtain Call ("Not on the counter yet", no ticket; `ShopV2_Skins_VelvetMoth.jpg`, `ShopV2_Skins_CurtainCall_NotForSale.jpg`); the shelf expects Curtain Call FINAL and the slip no longer claims it is unfinished |
| E, emotes | Cape Flourish on the stage (`ShopV2_Emotes_CapeFlourish.jpg`) |
| F, crates | odds slip, paper confirm card and a **real opening**: 600 to 300 Coins, Cape Flourish owned, the reveal on the authored trunk (`ShopV2_Crates_Odds.jpg`, `ShopV2_Crates_Confirm.jpg`, `ShopV2_Crates_Opened_CapeFlourish.jpg`). The first review showed 17 odds entries, 15 of them PLANNED stubs; the crate now rolls finished art only (`Crate.isEligible`, see LAUNCH_STORE), so a launch-four player has nothing to roll and the tag stays "Coming soon" until finished art exists |

Phone (iPhone 17 Pro emulation, landscape): the category rail overflows on a phone and builds its "more" fades; the left fade wrote its NumberSequence keypoints at time 1 then 0, which throws, so the slip, ticket, balance and close button were never built (only the rail showed, `ShopV2_Phone_Before_Fix.jpg`). Keypoints now run in time order; seen after the fix: Featured (slip, balance, close) and Coins (tray, slip, thumb-sized BUY ticket) (`ShopV2_Phone_Featured.jpg`, `ShopV2_Phone_Coins.jpg`). Other phone fixes: the OWNED stamp fits on both reveals (below).

Controller: in Console (PS5) emulation the prompt bar shows (`Hub_Console_PS5_Prompts.jpg`). Gamepad navigation of the shop (rail, tray, ticket, B) is **not hand-verified**; it is covered by the headless focus-map specs only.

## Tests and checks

`tests/ShopCosmetics.spec.luau` (slices D and E: shelves, the Vampire gate, the not-purchasable Robux skin, OWNED / EQUIP / EQUIPPED through the real LaunchStore core, one Coin price, emote slot choice, the stage hero, request ids, calm errors, the wardrobe row on every device); `tests/ShopV2.spec.luau` (kit contract and manifest validator, TEMP anchors projected on every `UiLayout.DEVICES` entry, every slot inside its hit target under every pack's camera adjust, categories and signs, landing hero, pack selection, ONE price with the glyph, ticket states, confirmation only on push or balance rise, calm cancel, desktop and phone layouts at UI sizes 0.8 to 1.4, the controller map); `tools/tests/ui-static-checks.mjs` rules 15 and 17; the shop appears in `docs/ui/runtime-validation/layout/`.

## Verify in Studio (original list; the Studio review above has done most of it)

Still open from this list: Reduced Motion, a cancelled prompt, controller focus order with a real gamepad, and a real phone. The list as first written:

1. Open the cloud Hub place with `DevStoreEnable = true`; Locker, "The Curiosity Shop".
2. (Superseded: the greybox was replaced by the authored kit.) The greybox reads as a room: camera framing, hero height per pack, tray spacing and the hit targets over the minis, candle halos, light colour (a ViewportFrame has one directional light and ambient).
3. The U+E002 glyph renders in the ticket.
4. The swap, the confirmation beat (use the dev store test purchase), the receipt, the balance count-up, a cancelled prompt.
5. Phone emulation: strip, nibs, the large ticket, the tray's targets; controller focus order and B.
6. With the production-test place (`SS_VampireTest`): the Vampire on the stage with its idle clip.

7. Slices D and E (private-dev Hub cloud session with Workspace.DevStoreEnable, ReplicatedStorage.SS_VampireTest, ServerStorage.SS_Vampire_Default_FBX; the Vampire owned): SKINS lists Velvet Moth (BUY, Coins) and Curtain Call (a calm "not for sale yet" line, no ticket); EMOTES lists Cape Flourish. The stage shows the Vampire (default look + "Preview soon" until the skin templates are in ReplicatedStorage.MonsterSkins); Cape Flourish loops with a pause. BUY, then EQUIP, then EQUIPPED; the Coins count down; the wardrobe row and ticket on phone emulation and with a controller (B steps ticket, tag, rail, close). With the gate closed no Vampire item appears.

## Launch organisation: short top rail, COSMETICS sub-rail, identity shelves, bundles

The owner's launch Shop organisation (source: `UX/ShopSceneView`, `UX/ShopCosmeticsView`, `UX/ShopBundleView`, `Screens/Hub/ShopV2`; specs `ShopNavigation`, `ShopBundle`):

- **Top rail** (at most six tags): FEATURED, MONSTERS, COSMETICS, CRATES, COINS, BUNDLES. **COSMETICS sub-rail** (a second strip under it, shown only while a sub-shelf is open): Skins, Emotes, Animations / Poses, Titles & Tags (titles and nameplates "Tags"), Profile Flair (banners / frames and badges). A sub-shelf with no finished content is hidden, and COSMETICS with the last one. `view.categories` stays the flat list of leaf shelves (what a state selects); `topRail` / `subRail` are drawn from it; `State.cosmetic` remembers the last sub-shelf.
- **Identity shelves** (`tags`, `flair`): only `CosmeticReadiness`-finished items that are for sale in Coins/Robux, plus ones the player already owns (an earned title can be worn from here; an earned title nobody holds is never listed). No monster stands on the stage (`Hero.identityItem`, kind `none`); the paper layer draws a plate preview with `Ink/Identity.preview` (`drawIdentity` in ShopV2 is the one place). EQUIP NOW is `store.equip` with the kind as the profile slot and no monster (`ShopCosmeticsView.equipRequest`).
- **Item detail**: kicker = type and scope (`TITLE · UNIVERSAL`, `SKIN · VAMPIRE`, a theme set names its set), the acquisition stamp (COINS / PREMIUM / MASTERY / EARNED), the ticket's ONE price with its currency, OWNED / EQUIPPED, the prerequisite line (monster locked, level, not enough Coins), and a calm failure note. Item info stays visible when the player lacks Coins.
- **Crates**: the odds slip adds "Some items in the trunk cost less to buy directly than one crate." only when the pool really holds such an item (`ShopCrateView.directIds`), with SHOP THE SHELVES to the first such item's shelf. A restricted player's closed sign has the same button to the first cosmetic sub-shelf.
- **Bundles**: `catalog.bundles` (absent today) is rendered as given: pieces with owned marks, a saving ONLY when `separateTotal` is provided and above the price, a Robux BUY only with a `productId` (else Coming soon), no ticket when every piece is owned. With none, the shelf is the sign "No bundles on sale yet".
- **Controller**: A on a top tag enters its shelf (COSMETICS lands on its sub-rail); Down goes top tag, sub-rail, wardrobe row, ticket; B steps back one level (ticket, row or SHOP THE SHELVES, sub-rail or top tag), B on the sub-rail closes the sub-shelf (back to FEATURED with its tag focused), B on a top tag closes the shop. Focus stays visible on every tag (the same Feel/Focus as the rail). The sub-rail and SHOP THE SHELVES are linked in `ShopV2.wireFocus`; `SHOP-01` in `UX/SliceFocusMaps` was not changed.
- **P2 fixes**: the wardrobe strip is revealed again after every rebuild (`revealedId` reset, retried until laid out), and the Coins on hand follow the latest server answer (`balance` of a buy / monster / crate result, a catalog read, a saved pack grant; counts down as well as up; a pack grant re-reads the store view so shelf `canBuy` follows).

Not hand-verified (no Studio in the authoring session): phone layout of the sub-rail, controller focus order, the identity plate previews. See the Studio checklist in the work report.

## Physical identity merchandise and the bundle hero

Titles, nameplates ("tags"), banners ("profile frames"), badges and whole bundles are shown as merchandise in the shop, not as small flat cards. Presentation only: the identity system, catalog, prices, odds, grants and server code are untouched, and no asset is uploaded. Every visible prop is a clone of a mesh already in `ReplicatedStorage.ShopKit` (a piece the kit lacks is its marked TEMP greybox block from `ShopTempKit.props`).

- **Pure layout**: `UX/IdentityDisplayView` (spec `IdentityDisplayView`) decides the mesh, size, place, tint (palette key) and the face text of every part, the premium trim, the bundle arrangement, the focus list and the camera shot. `UX/ShopSceneView.layout` reserves the `showcase` and `focus` rects (`showcaseRect` is the viewport's rect).
- **Render**: `Presentation/Shop/IdentityDisplay` builds a transparent ViewportFrame over the room (zIndex 22, under the paper layer) with the cloned meshes; the words and treatments are painted on SurfaceGuis by `UI/Ink/IdentityFace` (the recipes of `Catalog/IdentityStyles` through `UI/Ink/Identity`). One looping camera tween sways the picture a few degrees; a focus change is one short tween. No per-frame callback. Reduced Motion: still picture, focus cuts.
- **Title / nameplate**: a hanging tag (`SHOP_TagRail_Tag*`) on the long rail (`SHOP_TagRail`), scaled up; the title's text in its ink (a whisper title is a margin note) or the viewer's own name beside the recipe's mark; the nameplate's shape picks the tag.
- **Banner**: `SHOP_Ticket` as a paper placard pinned to the rod by two small tags, with a mock profile card (silhouette, the viewer's name, YOUR PROFILE) in the recipe's field.
- **Badge**: `SHOP_Ticket` as a collectible card with `SHOP_WaxSeal` pressed on its right stub, tinted from the recipe, the mark embossed (a dark copy under the lit one).
- **Premium** (LaunchCatalog acquisition ROBUX or BUNDLE): a second, darker layer behind, a wax seal pinned on, and a warmer viewport light, not only a colour.
- **Bundles** (BUNDLES shelf): on `SHOP_Stage` the featured skin's monster in the middle (built by `CrateItemPreview`, the figure the crate reveal shows), the banner behind on the rod, the title and the tag hung beside, the badge seal in front, and a small paper place card per included piece along the front lip (OWNED stamp where owned). Previous / next buttons (a controller steps with them; B steps back to the tag above) move the camera to each piece and back to the whole bundle; focusing the emote's piece plays it on the monster. The value line is `ShopBundleView.valueLine`: a saving only when the server gave `separateTotal` above the price, else nothing.
- If the display cannot be built (an error, no kit piece), the flat paper plate of `drawIdentity` stays as the fallback.

First-pass numbers (tag widths, the stage arrangement, the camera margin) are untuned: they need a Studio look.

## Merchandising: the Patron shelf, bundle packaging and room scenery (2026-10-20)

- **PATRON tag** (last on the rail): live while the server's `passes` section lists a pass for sale here or owned (`UX/ShopSceneView`, `UX/ShopPassShelfView`). `Screens/Hub/ShopPassShelf` mounts over the shop: the pass's props on `SHOP_Pass_Plinth` (`Presentation/Shop/PassShelfDisplay`: Night Patron key and plaque, Wardrobe+ keyring and ticket rack, Emote Wheel+ music box, Showcase+ cabinet and scrapbook), the slip (description, status, OWNED stamp), THE PASS / WHAT YOU GET (Night Patron: its four profile pieces on the identity stage with the player's own name and no gift box; slot passes: numbered chips 3 to 8 outfits, 4 to 6 emote slots, 3 to 6 shelf slots, extras lit), previous / next with "n OF m", and the ticket. GET goes only through `PassPurchase.prompt` (never when owned or id 0; no Robux number is drawn), ownership is the server's (`pass.updated`). Controller: the step strip is SHOP-01's tray, the ticket its ticket. Reduced Motion: no sway, passes cut. Copy is looks and convenience only (spec checks the forbidden words).
- **Bundle stage**: every bundle also stands a closed gift box (`SHOP_Bundle_Box` + lid) and a parcel on the stage floor; `ShopBundleView.breakdown` is the honest per-piece value sheet (how each piece is otherwise sold, "Only in this bundle", and a saving only when the server proves one).
- **Room scenery** (`Presentation/Shop/ShopSceneryPresenter`, data in `UX/ShopMerchView.SCENERY`, written from `assets/shop/shop_kit.json` by `node tools/shop/sync-merch-view.mjs`): mannequins, wardrobe rack, title boards, frame wall, banner rack, badge board, register, crate corner, ticket roll, candle stands, signs, Battle Pass board, emote stage, shelving and parcel stacks; 23 instances of 16 meshes, 9.5k triangles. The TEMP greybox room carries the same placements through `ShopMerchView.tempPlacement`.
- **Art**: pieces are authored in `tools/blender/store/shop_kit/shop_merch.py` (review renders in `docs/art/reference/store/shop_kit/merch_*.png`); until uploaded, `ShopTempKit.merchPiece` stands one marked TEMP block per piece. Placement, camera clearance and the plinth framing need a Studio look.
