# Identity cosmetics in the runtime UI

How the profile identity items (title, nameplate, banner, badge / stamp / seal) are drawn and
where they show. The recipes live in `src/shared/Catalog/IdentityStyles.luau` (data); ownership
and equip are `LaunchStore` (`Store.ProfileEquipped`, the `store.equip` intent). Nothing here
decides ownership.

Status: built and headless-tested; **not yet looked at in Studio** (see "Needs a Studio look").

## Pieces

| Piece | File | Notes |
|---|---|---|
| Pure view model | `src/shared/UX/IdentityView.luau` | Resolves a recipe for a `paper` or `night` surface into palette KEYS, shapes and text. Unknown or missing style resolves to a calm default, never an error. Also holds the overhead constants (`OVERHEAD_MAX` 16, `OVERHEAD_DISTANCE` 48) and the Player attribute names. |
| Renderers | `src/client/UI/Ink/Identity.luau` | `title`, `nameplate` (Shapes silhouette, or `flat` for overhead), `banner` (8 patterns), `badge` (stamp / seal), `preview` (Locker). Built once, a handful of instances, no per-frame work. Marks (star, stitch, candle, key, seed, leaf, moth) are small Frame devices. |
| Locker shelf | `Screens/Hub/LockerBook.luau` + `UX/LockerBookView.identity` | Owned, finished items per slot with a live preview and EQUIP / UNEQUIP (`store.equip { slot, itemId? }`, no monster). Empty state points at the Shop. |
| Profile card | `Screens/Hub/ProfileBook.luau` (Keeper page) + `UX/ProfileBookView.identity` | Banner is the card, name on the nameplate, title under it, badge in the corner. Reads `state.profile.card.identity` (already in the `query.hub` payload through `ProfileCard.self`). |
| Overhead plate | `Controllers/NameplateController.luau` | Other players' social bodies in Hub / Yard. Off on Match places and for non-social (round) bodies. |
| Server flair | `src/server/Platform/IdentityFlair.luau` | Writes Player attributes `SS_Title`, `SS_TitleStyle`, `SS_Nameplate` from the saved, owned, equipped items. On join (`ProfileSystem.loadFor`) and on a title / nameplate equip (`StoreHandlers.equip` through `BodyPort.setFlair`). |
| Results | `Screens/Match/Postmatch.luau` | Small title under each name (Top 3 ribbon and scoreboard row) from the same `SS_Title` attribute, when the player is still on the server. |
| Setting | `ControlSettings.ShowOthersFlair` (default on), Settings "Display" row | Hides the overhead plates and restores the default Roblox name. |

## Rules kept

- Server authoritative: a client never sets flair; the attributes derive from `ProfileCard.identity`, which only returns items the profile owns.
- Every recipe reads on paper and night: the outline is chosen per surface and is never the ground colour (spec `IdentityView`).
- Nameplate text and Mastery badge labels are checked at 4.5:1 and every palette key must exist in `Theme.palette` (`ui-static-checks` #21).
- The overhead plate shows a name and a title only: no rank, score, health or Mastery.
- No hover-only information: names and EQUIP / UNEQUIP are always visible; touch targets are 44 px.

## Needs a Studio look

Locker shelf with many items (card wrap on phone width), banner patterns at the Profile card size,
the paper vs night read of every recipe, nameplate flourishes at small sizes, overhead plate scale
and the hidden default name, Server Authority replication of the Player attributes, whisper titles
in the note face.
