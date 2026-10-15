# Store prototype: the Curiosity Shop

**Status: PROTOTYPE SHELL, flag OFF by default (2026-10-15).** Nothing is for sale:
- no developer product, game pass, bundle or price exists on Roblox;
- no code opens a Roblox purchase prompt (enforced by `tools/tests/ui-static-checks.mjs` rule 15);
- the shell's purchase action is always disabled: "Not available in this test";
- every price is a **DEV ONLY** placeholder and never a Robux amount.

Opening a real store needs the owner's approval and the checklist in
[MONETIZATION_GROUNDWORK](MONETIZATION_GROUNDWORK.md) §8. Back to [00_HOME](../00_HOME.md).

Related:
- [MONETIZATION_GROUNDWORK](MONETIZATION_GROUNDWORK.md): principles, the DO-NOT-SELL list, the receipt contract.
- [ECONOMY](ECONOMY.md) §1: no pay-to-win. This rule is LOCKED.
- Design sheet: `docs/art/reference/store/Store_DesignSheet.png`. It is built by `tools/blender/store/build_store_sheet.py` in background Blender from the real default skins.

## 1. Fantasy

The shop is a crooked monster **curiosity shop** in the town. It is not a web storefront. It has four parts:

- **The dressing mirror.** A tall arched mirror in a brass frame stands on the left. The look you are previewing stands in the glass, large, in real 3D (the imported skin with its own idle clip). You turn it by dragging, with the turn seals, or with LB / RB / Q / E. A small "Wearing now" slip in the mirror's corner shows what that monster wears today, so you can compare the preview with your current look.
- **The shelf rod.** Paper tags hang on strings from a brass rod. There is one tag per look, with a number ("No. 01"), a small portrait, the name and a state word. Tags lean at hand-cut angles. Reduced Motion levels them.
- **The catalog page.** A paper page holds the category and number, the look's name, its ownership stamp, one plain line, the price row (DEV ONLY) and the purchase action. The action is disabled and reads "Not available in this test".
- **What it is not.** It has no grid of cards, no green Robux buttons, no timers, no "only N left" and no random rewards.

The shop uses the Midnight Paper & Ink tokens and the Ink kit, so it never drops below the Hub's visual level. Its TEMP details carry `TempArt` markers: the mirror glass, the rod, the tag strings and the preview mark.

## 2. Information architecture

| Shelf | Shown when | Today |
|---|---|---|
| FEATURED | a featured schema exists | **hidden** (no schema) |
| MONSTER LOOKS | `SkinCatalog` has live skins for playable monsters | **shown** (the four default skins) |
| EMOTES | `CosmeticCatalog` has live or owned `Emote` entries | hidden (the catalog is empty) |
| RESULT POSES | live or owned `VictoryPose` / `PodiumEffect` entries | hidden |
| PROFILE & TITLES | live or owned `Title` / `Banner` / `ProfileBadge` entries | hidden |
| BUNDLES | a bundle schema exists | **hidden** (no schema) |

`UX/StoreView.build` applies these rules, and `tests/StoreView.spec.luau` covers them. A shelf with no items is never drawn. Planned cosmetics never appear.

## 3. Ownership states

| State | Meaning | Where |
|---|---|---|
| PREVIEW | Shown in the mirror. Nothing is saved. | the mirror's kicker ("PREVIEW · OWNED") |
| OWNED | The player has it: a starter skin of an owned monster, or a skin or cosmetic in their inventory. | tag, stamp |
| EQUIPPED | What that monster wears now: the per-monster pick, else the loadout's skin for the equipped monster, else the default. | tag, stamp (green) |
| LOCKED | The look's monster is not unlocked yet. The line names the unlock level from the roster. | tag (shaded), stamp |
| UNAVAILABLE | Switched off (status or feature flag), retired and not owned, or not obtainable in this build. | tag, stamp |
| FUTURE PRODUCT SLOT | An empty hook reserved for a look that does not exist yet. | internal only (`StoreView.futureSlots`), never drawn |

The prototype never equips anything. Equipping stays in the Locker (`loadout.save`, validated on the server).

## 4. Runtime shell

| Piece | File |
|---|---|
| Flag | `src/shared/Flags/FeatureFlags.luau`: `storePreview = false` |
| Server view (read-only) | `src/server/Platform/HubState.luau`: `store = { preview }` and `locker.skins` (the owned skin ids) in `query.hub` |
| Studio override | `src/server/Systems/PlatformSystem.luau`: `withStudioFlags`, which reads the Workspace attribute `DevStorePreview`. Studio only. |
| View model | `src/shared/UX/StoreView.luau` (pure), specced in `tests/StoreView.spec.luau` |
| Screen | `src/client/UI/Screens/Hub/CuriosityShop.luau`. It opens through `Screens/Hub/Books` (opener `store`). |
| 3D mirror | `src/client/Presentation/Store/StoreMirrorPresenter.luau` |
| Focus contract | `STORE-01` in `src/shared/UX/SliceFocusMaps.luau` |

**No new remote.** The shop reads the Hub view the client already requests (`query.hub`) and sends no request of its own. The only server changes are two read-only fields in an existing response.

**Entry point.** When `store.preview` is true, the Locker shows a paper button: "Curiosity Shop (prototype)". With the flag off there is no entry, and `Books.open("store")` does nothing. Closing the shop returns to the Locker.

**How to enable it in Studio.** Open the Hub place in Studio. Before pressing Play, set a boolean attribute `DevStorePreview = true` on Workspace. Then open the Locker. A live server never reads this attribute. On a live universe, the flag would come from the `PlatformLiveConfig` document (`flags = { storePreview = true }`). Do not do that without the owner's approval.

### Layout (phones, tablets, console)

`StoreView.layout(canvas)` lays the shop out over the safe canvas:
- **Rows** (desktop, tablet, roomy phones): the mirror is on the left. The tags hang in a row above the catalog page.
- **Columns** (short canvases, such as a phone at a large UI size): the tags hang in a vertical column between the mirror and the page, and scroll.
- **Compact** (canvases under 760 px tall): tighter header, gaps and tags.
- **Touch:** the close seal, the turn seals and the action keep 44 pt.

The spec checks every `UiLayout.DEVICES` entry at UI sizes 0.8, 1 and 1.4: no overlaps, nothing outside the safe area, and targets at their minimum.

### Controller (STORE-01)

1. Focus starts on the shelf's tags. If the equipped monster's look is on the shelf, focus starts on its tag. Left and Right move along the tags, and focus previews in the mirror.
2. Left from the shelf reaches the mirror. LB / RB turn the look at any time, as do Q / E on a keyboard.
3. Down reaches the disabled action, which only reads.
4. Up reaches the close seal.
5. B closes the shop back to the Locker.

### Reduced Motion

The idle clip holds still, turns snap instead of easing, and the tags hang level. The "Wearing now" inset is always a still reference.

## 5. Entitlement architecture (for a future real store; NOT built)

1. **Catalog ids.** Every sellable thing is a catalog id that is never renamed or reused: `SkinCatalog` for skins, `CosmeticCatalog` for the rest. A server-only product catalog maps `productKey → { productId, grants = { catalog ids } }`. Clients never name contents.
2. **Ownership in the profile.** Ownership is stored as `Inventory.Skins[id]` or `Inventory.Cosmetics[id] = true`. The proposed `Profile.Purchases[PurchaseId]` record (MONETIZATION_GROUNDWORK §4, a v4 migration) explains why the player owns something.
3. **Equip state.** Skins are equipped through `Loadout.Skin` / `Loadout.PerMonster[m].Skin`. Cosmetics are equipped through `Loadout.Cosmetics[slot]`. Equipping always goes through `loadout.save` (server validation of ownership). The store only previews.
4. **ProcessReceipt idempotency.** Only `MarketplaceService.ProcessReceipt` grants a purchase, through `Platform/PurchaseEntitlements`. The ledger key is `purchase:<PurchaseId>`. A redelivered receipt grants nothing. `PurchaseGranted` is returned only after the profile commit succeeds. Every failure returns `NotProcessedYet`.
5. **Reconnect.** A receipt for a player whose profile is not on this server returns `NotProcessedYet`, and Roblox retries when they are back. The Hub view re-reads ownership on every `query.hub`, so a grant shows after a rejoin without client trust.
6. **Refund and revocation.** Nothing is revoked automatically. Support tooling sets `revoked` on the purchase record and removes the item, with an audit log. If the revoked item is equipped, the loadout must fall back to the monster's default look on the next load. This fallback is not implemented yet. A client signal never revokes anything.
7. **Bundles.** A bundle has fixed contents shown in full before purchase. One receipt grants several catalog ids in one ledger entry, and owned parts are skipped. Partial ownership never charges twice for the same item; this pricing rule is the owner's decision. Bundles are never random.
8. **Analytics.** Before any store opens, fix the duplicate `purchase_granted` on redelivery (MONETIZATION_GROUNDWORK §5.7).

## 6. What is NOT built

- No developer products, game passes, prices or bundles on Roblox, and no uploads.
- No `PromptProductPurchase`, `PromptGamePassPurchase`, `PromptPurchase` or `PromptBundlePurchase` anywhere. A static check fails the build if one appears.
- No new remote and no store request.
- No `Profile.Purchases` migration.
- No new cosmetics. The shelves show only the existing default skins.
- No non-default skins, so every tag portrait is the default look. `Pieces.portrait` renders the default skin; a themed skin will need its own portrait path.
- No authored art yet for the mirror frame, tags or rod (TEMP, marked `TempArt`). The design sheet's shop dressing is greybox reference geometry, not a production asset.
- No Figma frame yet. Figma remains the source of truth for the polished screen.
- Studio verification of the client screen is still open: the shell has passed the headless specs, type check, static checks and a Rojo build, but it has not been played in Studio.
