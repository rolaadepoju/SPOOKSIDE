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

## Monster skins: migrated too (2026-10-15)

A creator check over every `rbxassetid` referenced from `src/` and the asset folders first found 32
owned by immaNickuh, all in the four monster skins (`assets/skins/*.rbxmx`, the
`ReplicatedStorage.MonsterSkins` templates): per skin the Body and Face/Eyes/Glow meshes, their
colour maps, the body roughness map, the face emissive mask and two TexturePacks.

Each skin's FBX (`art/export/<monster>/default/`, textures from `art/textures/<monster>/default/`)
was re-imported through Studio's 3D importer with Creator = RolaWorks. For every skin the imported
MeshParts had exactly the template's `MeshSize` and the same SurfaceAppearance slots; the 8 new ids
per skin (read from the imported model saved as XML) replaced the old ones in the template text, so
every other template property (rig, attachments, emissive tuning) is unchanged. All 32 new ids
verified (name, type, creator 446344096); the four templates render textured in Studio.

**Result:** a creator check over all 240 asset ids referenced by the game now finds **240 owned by
RolaWorks and none by a user account**.

| Skin | Old ids (immaNickuh) → new ids (RolaWorks) |
|---|---|
| Ghost | mesh 111351995003355→82366169347758, 112962511007849→81598884034846; colour 81896711840418→109649172162281, 90823158168472→134768485740235; roughness 89107803576602→105530614249824; emissive 91346081220586→73570918284006; packs 109471798334309→86630922225914, 99783919117906→84482061518680 |
| Witch | mesh 78987918624500→89608687362956, 73037587234613→70746610922896; colour 70648064429891→82781908329041, 80798559422655→75891114115072; roughness 100163138543870→138637116324090; emissive 81935594428775→77627380940045; packs 93850399245223→123598478128122, 133498625375815→110137170789200 |
| Werewolf | mesh 85356628231191→122792022994766, 115477737663891→106384591158648; colour 128047576272926→124522627349961, 81904616424853→73110162473526; roughness 74174345828026→103042738996943; emissive 123405786243414→88888270119791; packs 92873276603682→82241206814499, 74743469387584→97009777901928 |
| Skeleton | mesh 94387090313610→102126330864129, 136047208318482→107735139028767; colour 113912498352343→76628321882402, 117278230861104→112332873298110; roughness 131320571617849→134577361323324; emissive 123858517614468→109901548337675; packs 123948471996969→76418778952646, 80187000932527→91460348825053 |
