# UI texture ownership migration (2026-10-15)

The 32 authored UI textures (`tools/ui-art/generate.mjs` → `assets/ui/*.png`) were first uploaded
through the Studio MCP image upload, which has no creator option, so they belonged to the
developer's user account (immaNickuh). On 2026-10-15 they were re-uploaded from the same files
through Studio's Asset Manager import with **Creator = RolaWorks** (group 446344096), and the
references were moved in the two central places only: `src/client/UI/Ink/Art.luau` and
`assets/ui/ui_art.json` (ui-static-checks rule 12 keeps them equal).

**Verification (Studio, 2026-10-15):**
- `MarketplaceService:GetProductInfo` on every new id returned the expected asset name,
  AssetTypeId 1 (Image) and creator Group RolaWorks (446344096): 32 of 32.
- `ContentProvider:PreloadAsync` on all 32 new ids: 32 Success.
- `node tools/tests/ui-static-checks.mjs` clean; `node tools/ui-art/generate.mjs --check`: 32 up to date.

The old user-owned ids are no longer referenced by the game. They were not deleted (nothing
depends on them, and deleting is not needed for ownership).

| Texture | File | Old id (immaNickuh) | New id (RolaWorks) | Use |
|---|---|---|---|---|
| frame_panel_torn | `frame_panel_torn.png` | 129501567420323 | 94174113076288 | Shapes panel face (paper, tinted by material) |
| frame_panel_plate | `frame_panel_plate.png` | 123408984466121 | 82015307347697 | Shapes panel / sheet plate (tinted ink or scrim) |
| frame_sheet_night | `frame_sheet_night.png` | 100471896373604 | 83356566160965 | Shapes sheet face (night, colours baked) |
| button_plate_rest | `button_plate_rest.png` | 130681556398250 | 98792989992072 | Shapes ticket face, rest |
| button_plate_hover | `button_plate_hover.png` | 90376234924754 | 116419570916641 | Shapes ticket face, hover and gamepad focus |
| button_plate_press | `button_plate_press.png` | 92901136209537 | 87079864879841 | Shapes ticket face, pressed |
| button_plate_disabled | `button_plate_disabled.png` | 82388360612333 | 83412327577322 | Shapes ticket face, disabled (hatched, broken edge) |
| button_plate_shadow | `button_plate_shadow.png` | 70374589602400 | 118704352251678 | Shapes ticket plate |
| tab_index | `tab_index.png` | 85420954716778 | 107172711905724 | Shapes tab face (Gate Ticket index tabs) |
| tab_index_plate | `tab_index_plate.png` | 111686191706495 | 122189846330706 | Shapes tab plate |
| slip_torn | `slip_torn.png` | 71506433205236 | 133938262159597 | Shapes slip face (tutorial slip, receipts, tooltips) |
| stamp_frame | `stamp_frame.png` | 119672508664506 | 81553895924988 | Shapes stamp face (rubber stamp, double border) |
| seal_wax | `seal_wax.png` | 109142162108778 | 116024592660850 | Shapes seal face and plate (round icon buttons) |
| dial_candle_ring | `dial_candle_ring.png` | 127785438946881 | 82372436729024 | ActionCooldown dial rim (candle ring, tinted) |
| focus_mat | `focus_mat.png` | 114957438894103 | 80160622196603 | Focus mat (gamepad SelectionImageObject, candle glow baked) |
| glow_soft | `glow_soft.png` | 129164532528177 | 99902538189242 | Feel candle glow behind hovered / focused controls |
| overlay_paper_grain | `overlay_paper_grain.png` | 134622944618435 | 80053469450171 | Paper grain overlay (ScaleType Tile, 128 px tiles) |
| wipe_ink | `wipe_ink.png` | 139041854347437 | 74582644811430 | Motion ink wipe sprite (panel entry and exit) |
| icon_locker | `icon_locker.png` | 97410340127583 | 114006945910772 | Icons locker (white, tinted ink on paper / bone on night) |
| icon_rewards | `icon_rewards.png` | 123293139357069 | 79300812806778 | Icons rewards (white, tinted ink on paper / bone on night) |
| icon_profile | `icon_profile.png` | 139857109219354 | 96061327150059 | Icons profile (white, tinted ink on paper / bone on night) |
| icon_ranked | `icon_ranked.png` | 138974544577052 | 92438572051789 | Icons ranked (white, tinted ink on paper / bone on night) |
| icon_settings | `icon_settings.png` | 102211495174985 | 75470034618349 | Icons gear (white, tinted ink on paper / bone on night) |
| icon_grab | `icon_grab.png` | 85417200776886 | 114413011559539 | Icons grab (white, tinted ink on paper / bone on night) |
| icon_dash | `icon_dash.png` | 88183827085017 | 128665462350775 | Icons dash (white, tinted ink on paper / bone on night) |
| icon_flame | `icon_flame.png` | 73848337556643 | 80774994396146 | Icons flame (white, tinted ink on paper / bone on night) |
| icon_candle | `icon_candle.png` | 81758484094250 | 119171548508398 | Icons candle (white, tinted ink on paper / bone on night) |
| icon_bell | `icon_bell.png` | 114274209563454 | 88625871919029 | Icons bell (white, tinted ink on paper / bone on night) |
| icon_lock | `icon_lock.png` | 73298443908407 | 102055678660886 | Icons lock (white, tinted ink on paper / bone on night) |
| icon_check | `icon_check.png` | 112615711976271 | 136505688455743 | Icons check (white, tinted ink on paper / bone on night) |
| icon_close | `icon_close.png` | 90411858073646 | 119353536389762 | Icons close (white, tinted ink on paper / bone on night) |
| icon_back | `icon_back.png` | 77377922022361 | 139886373610364 | Icons back (white, tinted ink on paper / bone on night) |

## Other assets still owned by the user account (found 2026-10-15, not migrated)

A creator check (`GetProductInfo`) on every `rbxassetid` referenced from `src/` and the asset
folders (177 ids) found 145 owned by RolaWorks and **32 owned by immaNickuh**. All 32 belong to
the four monster skins in `assets/skins/` (the `ReplicatedStorage.MonsterSkins` templates): the
default Body/Face/Eyes/Fur/Glow colour maps (Image), the skin meshes (`SS_*`, Mesh) and their
TexturePacks. Publishing to the group experience asks to grant the experience use of these
(granted for the private dev universe on 2026-10-15), and they load. Moving them to RolaWorks means
re-importing each skin through Studio with Creator = RolaWorks and re-saving the templates; it was
left for a separate pass so the hero monster visuals are not put at risk in this run.

**Migration plan for the skins (next pass).** Each skin's FBX is in `art/export/<monster>/default/`.
Import it through the Asset Manager with Creator = RolaWorks (as the props and UI textures were),
read the new MeshPart `MeshId` and SurfaceAppearance `ColorMap` / `RoughnessMap` /
`EmissiveMaskContent` / `TexturePack` ids from the imported model, check the new meshes match the
templates (MeshPart sizes, bone names), then substitute the ids in `assets/skins/*.rbxmx` (7-8 per
skin) and verify the four monsters in Studio and live before committing.
