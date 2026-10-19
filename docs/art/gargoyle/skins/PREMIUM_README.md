# Gargoyle premium skin: Bell-Tower Custodian

Premium (~149 Robux) tier. Same body mesh, UVs, rig, weights and sockets as the default (mesh hash `db0528d71e18fd19`,
2913 verts, 2912 polys, identical), a premium repaint (Color 1024, Roughness 512) and ONE skinned accessory mesh.
Built with `tools/blender/skins/premium/` (spec: `specs/gargoyle.py`) in background Blender only. Second pass: the first
version's bell and belt were lost on the large body, so the pieces were scaled up and a key ring added.

## Palette (old anchor -> new)

| Default | Coin finish "Mossed Slate" | Premium |
|---|---|---|
| violet-grey stone `#504F63` `#5A5769` `#625E6D` `#6D6C81` `#79788A` | green-grey `#3F4F55` ... `#6A7E82` | neutral cool slate `#454A52` `#51565E` `#595F66` `#656B72` `#72787E`, then darkened 26% |
| darks `#444458` `#323241` | `#34444A` `#222E33` | `#383D44` `#22262B` |
| warm greys `#8A828B` `#79717A` `#6B6674` `#A19492` | `#788884` ... `#8C9A92` | `#797A78` `#6A6D6D` `#5C6165` `#82877F` |
| horn / claw bone `#CCBBA7` `#B8AA9C` | `#CFC8B4` `#B0AA98` | bronze caps `#8C6435` `#765530` |
| green cap `#5E9575` `#336857` | moss `#587A45` `#34502F` | verdigris `#5D8A7B` `#3F6B60` |

Three clearly separate materials: dark matte chisel-grained slate (rough up about 0.08), bright verdigris `#6BB09C` on
upward faces, in crevices and in streaks running down from the bronze, and polished bronze `#A06C32` (rough down about 0.55):
two bold 0.32-stud bands on each arm plus horn and claw caps. Polished wear on the stone's high spots (rough down about 0.3, paler).
The Coin finish's moss green and lichen rosettes are gone.

## Accessory: `SS_Gargoyle_Premium_Accessory`

- Large bronze handbell (8-sided lathe, flared lip with inner wall, clapper, hanger loop), about 0.67 wide and 0.9 tall,
  hanging from a wide (0.46) thick leather sash across the belly, with a bronze buckle frame. The bell is flattened front to
  back so it stays inside the front-reach limit.
- Knotted rope belt across the front of the waist (4-sided chunky rope, knot).
- Ring of keys hanging from the knot: an iron ring and three chunky bronze keys (shaft, bow, bit) of different lengths. Keys
  end at about 0.1 above the ground (a longer first try failed BOUNDS_GROUND and was shortened).
- 634 triangles (headroom 770). Bones: `LowerTorso` + `UpperTorso` only (height blend, max 2 influences).
- Own 256 colour / 128 roughness band atlas (bronze, leather, rope, iron): one extra material, 3 materials total.

## Proof (from `premium_validation.txt`)

- BODY MESH/UV/WEIGHTS: IDENTICAL.
- validate_skin.py: default PASS (6160 tris, 2 materials); premium PASS (6794 tris of 8000, 3 materials, bounds unchanged
  `(-3.12,-1.68,0.01)..(3.14,2.59,6.36)`). No new FAIL or WARN.
- ACC: maxInfluences 2, bones LowerTorso + UpperTorso, weights normalised.
- CROWN: HatAttachment (0, -0.20, 5.45), accessory max Z 3.00, nearest distance 2.61: OK.
- EYES: nearest accessory to the eye mesh 1.45.
- CARRY (pumpkin radius 1.25): accessory gap 4.55 at rest; worst over rest, the generic stress set and all 15
  `gargoyle_poses` 4.11 (needs >= 0.5). The accessory is never the nearest geometry; the all-meshes worst gap of 0.05 to
  0.09 in `own:carry`, `throw_prep` and `carry_fit*` is the default body's own carry fit.

## Files

- `art/blender/monsters/gargoyle/skins/SS_Gargoyle_Skin_Premium.blend`
- `art/textures/gargoyle/skins/premium/SS_Gargoyle_Skin_Premium_Color.png`, `..._Roughness.png`,
  `SS_Gargoyle_Premium_Accessory_Color.png`, `..._Roughness.png`
- `art/export/gargoyle/skins/premium/SS_Gargoyle_Skin_Premium.fbx`
- `docs/art/gargoyle/skins/premium_34.png`, `premium_front.png`, `premium_back.png`, `premium_closeup.png`, `premium_night.png`,
  `premium_vs_default.png`, `premium_validation.txt`, `premium_report.json`

## Open items (honest)

- Blender stand-in renders only; no Studio capture. Studio check owed.
- Nothing uploaded, no asset ids. The owner uploads the FBX and the four PNGs.
- Roblox PBR has no metalness, so bronze reads as satin.
- All accessory pieces sit on the belly because the head, wings and carry pose rule out everything else; the silhouette
  change is therefore modest. The keys and rope are small against the body at far range.
- The rope is a smooth 4-sided tube (no twist pattern); the default's orange belly crack still shows beside the sash.
