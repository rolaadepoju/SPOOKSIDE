# The Gate (Hub hero asset)

The Hub's Current Game portal: centre stage, the warmest and brightest light in the Hub. A live board shows mode, map, players and state, and walking through the Gate is PLAY ([HUB_UX](../../ux/HUB_UX.md) §2; [HUB_MINIMUM_SLICE](../../reconciliation/HUB_MINIMUM_SLICE.md): "Required, hero asset … Blender, new"). It replaces the stand-in, the Crooked Suburb woods gate tagged `TEMP_GateStandIn` in `src/server/Maps/HubPlaza.luau`.

**Status: MODELED and validated in Blender (2026-10-14); NOT IMPORTED; NOT INTEGRATED.** The import uploads one mesh under RolaWorks, which needs the developer's approval. The Hub keeps the stand-in until then.

## Source and outputs

| What | Where | In git |
|---|---|---|
| Builder (background Blender only) | `tools/blender/hub/build_hub_gate.py` | yes |
| Source scene | `art/blender/hub/HUB_Gate.blend` | LFS |
| Import file (material-free, UVs kept) | `art/export/hub/HUB_Gate_NoMat.fbx` | no (regenerated) |
| Review renders | `art/renders/hub/hub_gate_{front,three_quarter,player_eye}.png` | LFS |
| Validation, sockets, colliders | `assets/hub/hub_gate.json` | yes |

Rebuild:

```bash
"/c/Program Files/Blender Foundation/Blender 5.2/blender.exe" -b --factory-startup --python tools/blender/hub/build_hub_gate.py
```

It uses the Crooked Suburb **pass-2 atlas (CS_Kit2)**, which is already imported as `CS_KitAtlas2`. The import needs no new texture and the Gate matches the kit. The atlas PNGs are loaded by the builder, never rewritten.

## Design

- **Two crooked stone pillars** banded with timber. They taper and lean in, with a slight twist and sparse moss runners.
- **A stone voussoir arch** springing from the capitals: hand-cut wedges with mortar gaps and uneven depths.
- **A marble keystone with two big crescent eyes glowing out of it** (the carved-light DNA): the Gate looks at you.
- **The portal:** a deep plum veil filling the arch, a glowing rim, and a **Curl spiral of light** across it.
  - Players walk through it; nothing in it collides.
  - The glow swatches take the kit's candle-amber EmissiveTint in Roblox. The Blender renders show them paler.
- **A crooked shingled hood** over the arch (a storybook lychgate) on timber posts, with Curl finials and a gold crescent moon under the ridge.
- **Two hanging lanterns** inside the arch, and shallow stone steps.
- **The live board:** a dark-wood signboard on iron posts to the right, with a teal face for the Current Game SurfaceGui.
- **No pumpkin orange** anywhere: it belongs to matches.

## Validation (Blender, 2026-10-14)

| Check | Result |
|---|---|
| Triangles | 5,870 (budget 9,000; under the 20k mesh limit) |
| Materials | 1 (M_CS_Kit2) |
| Non-manifold edges / exposed inward islands / open islands | 0 / 0 / 0 |
| Size (Roblox X, Y up, Z) | 18.95 × 21.52 × 5.5 studs |
| Sockets (Roblox model space) | `PortalCentre` (0, 5.5, −0.6); `GateLight` (0, 9, −3.2); `BoardSocket` (−9, 3.5, −1.78), a 3.2 × 2.0 stud face looking −Z |
| Colliders (Roblox model space; the mesh never collides) | pillars 3.3 × 13.2 × 3.3 at (±6.3, 6.6, 0); board posts 3.4 × 4.9 × 0.4 at (−9, 2.45, −1.48); steps 15 × 0.44 × 4.2 at (0, 0.22, −0.9) |

**Self-critique (art bible §11):**

- The first pass read as generic and boxy: square pillars, an arch hanging below its capitals, and a flat beige veil like a blank wall. It was rejected.
- The second pass added the hood silhouette, taper, lean and twist, a seated arch, the keystone eyes and the swirl.
- The third pass replaced the bevelled-box arch stones with wedges.
- Still to push: carved detail on the capitals and a softer outer end to the swirl.

## Morning import (developer action; uploads under RolaWorks)

1. Rebuild with the command above (the FBX is gitignored).
2. In Studio, File → Import 3D → `art/export/hub/HUB_Gate_NoMat.fbx`.
   - Set the **Creator to RolaWorks**.
   - The FBX has no material, so nothing new is uploaded besides the mesh.
3. Add the kit's `CS_KitAtlas2` SurfaceAppearance to the MeshPart (copy it from any pass-2 kit mesh). Check the glow swatches look candle amber.
4. Check ownership with `MarketplaceService:GetProductInfo(<meshId>)` → RolaWorks.
5. Save it as `assets/hub/HubGate.rbxmx` and record `"imported": true` and the mesh id in `assets/hub/hub_gate.json`.

## Integration (code, after the import; not written yet)

In `Maps/HubPlaza`:

1. When `ServerStorage.HubArt.HubGate` exists, place it instead of the stand-in. Set the mesh's CanCollide off (MapOccluder group, as the kit does) and add invisible colliders from `collider`.
2. Move the PLAY `ProximityPrompt` to `PortalCentre` and add the 1 s step-back walk-in trigger (HUB_UX §2).
3. Put the Hub's brightest warm light at `GateLight`.
4. Add a SurfaceGui board part at `BoardSocket`, fed by the same Current Game view the HUD uses.

This needs a Hub republish.
