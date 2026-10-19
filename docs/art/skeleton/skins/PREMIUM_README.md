# Skeleton premium skin: Crooked Clockwork Curator

Premium (~149 Robux) tier. Same body mesh, UVs, rig, weights and sockets as the default (mesh hash `04909d464f91e521`,
3699 verts, 3926 polys, identical), a premium repaint (Color 1024, Roughness 512) and ONE skinned accessory mesh.

Built with `tools/blender/skins/premium/` (spec: `specs/skeleton.py`) in background Blender only.

## Palette (old anchor -> new)

| Default | Coin finish "Aged Ivory" | Premium |
|---|---|---|
| lit bone `#E9D5AD` | `#D9C08E` | `#DCCFB0` pale warm ivory |
| `#DDC9A5` / `#C7B596` | `#CBB07C` / `#B3996A` | `#CDBF9F` / `#B8A98A` |
| `#B1A289` / `#A1917C` / `#AD9B7B` | `#98805A` / `#7C6748` / `#86704C` | `#9B8E73` / `#7E725C` / `#8A7E64` |
| sockets `#200D1A` | `#17110F` | `#15110F` soot |

Painted additions (small masses only): bronze `#7A5A32` hinge cuffs with brass rivets at shoulders, elbows, wrists, hips,
knees and ankles; brass `#B08C4A` cheek rivets; the rib shelf dressed as a dark-wine `#3A1822` waistcoat front (matte wool,
pinstripe, brass rim and three buttons); a bronze clock-gear (ring, eight teeth, hub, spokes) on the back ribs. Bone is matte
(rough about 0.9+), brass and bronze are satin (rough about 0.3-0.45). The Coin finish's dark yellowed ivory and kintsugi
seams are gone.

## Accessory: `SS_Skeleton_Premium_Accessory`

- Gear-toothed brass monocle: an open 12-segment ring (thick, with eight chunky teeth) held in front of the character's
  right eye (+X) on two short struts back to the brow and cheek. The amber eye shows through the ring.
- Brass pocket watch (case, bezel, ivory dial, two hands, crown, bow) hanging from a swag chain that loops across the rib
  shelf from collar to collar; the watch dangles below the shelf.
- 526 triangles (headroom 770). Bones: `Head` + `UpperTorso` only (weight blend by height, max 2 influences).
- Own 256 colour / 128 roughness band atlas (brass, bronze, dial, ink): one extra material, 3 materials total.

## Proof (from `premium_validation.txt`)

- BODY MESH/UV/WEIGHTS: IDENTICAL.
- validate_skin.py: default PASS (7230 tris, 2 materials); premium PASS (7756 tris of 8000, 3 materials). No new FAIL or WARN.
  (The accessory first broke BOUNDS_REACH at -1.99 and was pulled back to -1.76.)
- ACC: maxInfluences 2, bones Head + UpperTorso, weights normalised.
- CROWN: HatAttachment (0, -0.55, 6.00), accessory max Z 5.76, nearest distance 0.94: OK.
- EYES: nearest accessory to the eye mesh 0.18 (rule >= 0.15).
- CARRY (pumpkin radius 1.25): accessory gap 1.71 at rest; worst over rest, head turn/pitch, torso lean and arms-up/forward
  stress poses 1.18 (needs >= 0.5). The skeleton has no pose module in `premium_checks.py`, so only the generic stress set ran.

## Files

- `art/blender/monsters/skeleton/skins/SS_Skeleton_Skin_Premium.blend`
- `art/textures/skeleton/skins/premium/SS_Skeleton_Skin_Premium_Color.png`, `..._Roughness.png`,
  `SS_Skeleton_Premium_Accessory_Color.png`, `..._Roughness.png`
- `art/export/skeleton/skins/premium/SS_Skeleton_Skin_Premium.fbx`
- `docs/art/skeleton/skins/premium_34.png`, `premium_front.png`, `premium_back.png`, `premium_closeup.png`, `premium_night.png`,
  `premium_vs_default.png`, `premium_validation.txt`, `premium_report.json`

## Open items (honest)

- Blender Workbench and Cycles stand-in renders only; no Studio capture yet. Studio check owed.
- Nothing uploaded, no asset ids. The owner uploads the FBX and the four PNGs.
- Roblox PBR has no metalness, so the brass and bronze read as satin dielectrics, not metal.
- The monocle ring is held a little off-centre of the eye (the two eyes are close together and the ring must stay 0.15
  clear of the other eye), so it reads as perched in front of the face rather than framing the eye exactly.
- A very exaggerated head pitch beyond the generic stress set has not been checked for the monocle against the brow.
