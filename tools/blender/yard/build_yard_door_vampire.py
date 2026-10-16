"""The Vampire's unlock-reveal door, YARD_Door_Vampire. Background Blender only:

  blender -b --factory-startup --python tools/blender/yard/build_yard_door_vampire.py

It follows exactly the contract of the other Yard monster doors (tools/blender/yard/build_yard_doors.py):
two meshes, YARD_Door_Vampire_Frame (origin on the ground at the doorway centre) and
YARD_Door_Vampire_Leaf (origin on its hinge, the leaf spans +X from it, face at y = 0), the same
4.6 x 7.0 opening, the same hinge point (-2.3, -0.15, 0) from the frame pivot, the Crooked Suburb
kit atlas swatches (no new texture), studs, Z up, front = -Y.

This script builds ONLY the Vampire door, so the other doors, their review renders and
art/blender/yard/YARD_Doors.blend stay untouched. It merges its entry into assets/yard/doors.json.

The Velvet Flicker identity (docs/art/vampire/vampire-design.md): plum and teal with candle-gold,
a bat-wing LINTEL (ears, a wrist peak, scalloped pointed lobes, half-lidded amber eyes), a CAPELET
panel on the leaf (three rounded lobes, teal lining, gold studs), Curl ironwork, all crooked.

Writes:
  art/blender/yard/YARD_Door_Vampire.blend      (source)
  art/export/yard/YARD_Door_Vampire.fbx         (gitignored, regenerated)
  docs/art/yard/YARD_Door_Vampire_*.png         (previews: closed and open, front and 3/4, vs Witch)
  assets/yard/doors.json                        (the entry is added or replaced)
"""

import json
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import build_yard_doors as bd  # noqa: E402  (its main() is guarded; this only reuses helpers)

K = bd.K
REPO = bd.REPO
NAME = "YARD_Door_Vampire"
BLEND = os.path.join(REPO, "art", "blender", "yard", NAME + ".blend")
PREVIEW_DIR = os.path.join(REPO, "docs", "art", "yard")
TRIANGLE_BUDGET = 2500  # the kit's prop budget (build_kit.PROP_BUDGET); the Witch door is 2014
LEAF_W, LEAF_H = bd.LEAF_W, bd.LEAF_H


def prism(points, thickness):
    """A flat shape (points in the XZ plane, centred on y = 0) extruded `thickness` along Y."""
    bm = bmesh.new()
    front = [bm.verts.new((x, -thickness / 2, z)) for x, z in points]
    back = [bm.verts.new((x, thickness / 2, z)) for x, z in points]
    n = len(points)
    bm.faces.new(list(reversed(front)))
    bm.faces.new(back)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((front[i], front[j], back[j], back[i]))
    return bm


def scallop(p, q, depth, n=3):
    """Points from p towards q along a concave dip (the edge between two pointed lobes)."""
    out = []
    for k in range(1, n + 1):
        s = k / (n + 1)
        out.append((p[0] + (q[0] - p[0]) * s, p[1] + (q[1] - p[1]) * s + depth * math.sin(math.pi * s)))
    return out


def wing_half(scale, ear):
    """One half of the lintel outline, from the centre valley out along the leading edge, then back
    along the scalloped trailing edge to the centre. x >= 0, z relative to the lintel base."""
    s = scale
    pts = [(0.0, 2.0), (0.42, ear), (0.95, 2.15)]
    pts += [(2.3 * s, 2.55), (4.0 * s, 3.05), (5.4 * s, 2.2)]
    tips = [(6.35 * s, 0.85), (5.0 * s, 0.1), (3.5 * s, 0.3), (2.0 * s, 0.85)]
    centre = (0.0, 1.3)
    pts.append(tips[0])
    for a, b in zip(tips, tips[1:] + [centre]):
        pts += scallop(a, b, 0.5 if b is not centre else 0.28, 3)
        if b is not centre:
            pts.append(b)
    return pts


def lintel_outline(grow=0.0):
    right = wing_half(1.0, 2.95)
    left = wing_half(0.93, 2.35)  # shorter wing, shorter ear: never symmetric
    # The right half runs valley -> outward -> centre bottom. The left half is mirrored and
    # reversed so the whole loop is one counter-clockwise ring.
    mirrored = [(-x, z) for x, z in reversed(left)]
    ring = right + mirrored
    # Drop the doubled centre points (x == 0 appears at both ends of each half).
    clean = []
    for p in ring:
        if not clean or (abs(p[0] - clean[-1][0]) > 1e-4 or abs(p[1] - clean[-1][1]) > 1e-4):
            clean.append(p)
    if abs(clean[0][0] - clean[-1][0]) < 1e-4 and abs(clean[0][1] - clean[-1][1]) < 1e-4:
        clean.pop()
    if grow:
        cx = sum(p[0] for p in clean) / len(clean)
        cz = sum(p[1] for p in clean) / len(clean)
        clean = [(cx + (x - cx) * (1 + grow), cz + (z - cz) * (1 + grow)) for x, z in clean]
    return clean


def small_curl(stem, radius, thickness, turns=1.2, sides=5, n=9):
    """The Curl motif at a door's polygon budget (K.curl samples 22 points; this one 9)."""
    pts = K.curl_points(stem, radius, turns, n)
    radii = [thickness * (1 - 0.55 * i / (len(pts) - 1)) for i in range(len(pts))]
    return K.tube(pts, radii, sides)


def door_vampire():
    frame, leaf = K.Asset(NAME + "_Frame"), K.Asset(NAME + "_Leaf")
    w, h = LEAF_W, LEAF_H

    # Posts: tall plum uprights leaning in at the top, a teal lining strip down each inner face and
    # a candle-gold cap, each carrying a Curl of iron that bends in over the doorway.
    for side in (-1, 1):
        px = side * (w / 2 + 0.55)
        frame.add(
            K.deform(K.box(1.1, 1.0, h + 0.5, bevel=0.08), lean=(-0.2 * side, 0.08), taper=(0.92, 0.95)),
            "plum_siding",
            (px, 0, (h + 0.5) / 2),
        )
        frame.add(K.box(0.14, 0.7, h - 0.6), "teal_plaster", (side * (w / 2 + 0.02), -0.47, (h - 0.2) / 2))
        frame.add(K.box(1.35, 1.2, 0.3, bevel=0.06), "old_gold", (px, 0, 0.15))  # plinth
        frame.add(K.box(1.3, 1.15, 0.28, bevel=0.06), "old_gold", (px - 0.2 * side, 0, h + 0.38))  # cap
        frame.add(
            small_curl(0.7, 0.55, 0.1),
            "charcoal_iron",
            (px - 0.2 * side, -0.62, 1.0),
            (0, 0, 0 if side > 0 else 180),
        )

    # The bat-wing lintel: ears, a wrist peak and three pointed scalloped lobes each side, tilted a
    # little, with a teal rim (the capelet lining) peeking out behind the ink-plum wing.
    base = h - 0.05
    tilt = (0, 2.2, 0)
    frame.add(prism(lintel_outline(0.07), 0.34), "teal_plaster", (0.0, 0.62, base), tilt)
    frame.add(prism(lintel_outline(), 0.78), "ink_shingle", (0.0, 0.0, base), tilt)
    # Half-lidded amber eyes on the body of the bat, sly slits set in a dark brow.
    for side, rot in ((-1, -18), (1, 18)):
        frame.add(K.box(0.62, 0.14, 0.2), "charcoal_iron", (side * 0.58, -0.43, base + 1.72), (0, rot, 0))
        frame.add(K.box(0.5, 0.12, 0.14), "candle_glow", (side * 0.58, -0.5, base + 1.62), (0, rot, 0))
    # Candle-gold studs along the leading edge of each wing.
    for side in (-1, 1):
        for x, z in ((2.6, 2.7), (4.0, 3.0)):
            frame.add(K.cyl(0.13, 0.1, 0.12, 5), "old_gold", (side * x * (1 if side > 0 else 0.93), -0.42, base + z - 0.28), (90, 0, 0))

    # The door arch: an iron ring with gold studs, a little off true.
    arch = bd.arch_points(w + 0.3, h, 1.0, 12, sag=0.12)
    frame.add(K.tube(arch, 0.2, 6), "charcoal_iron", (0, -0.5, 0))
    for i in (2, 6, 10):
        p = arch[i]
        frame.add(K.cyl(0.14, 0.11, 0.14, 5), "old_gold", (p.x, -0.72, p.z), (90, 0, 0))
    frame.add(K.box(w + 0.7, 1.0, 0.3, bevel=0.05), "ink_shingle", (0, 0, 0.15))  # threshold

    # --- The leaf: plum planks, a teal capelet of three rounded lobes, gold studs, Curl irons ---
    bd.plank_leaf(leaf, w, h, "plum_siding", rise=0.8, planks=3)
    yf = -0.18  # the front of the planks
    top = h - 0.45
    low = h * 0.56
    leaf.add(K.box(w * 0.94, 0.1, top - low), "teal_plaster", (w / 2, yf, (top + low) / 2))
    r = 0.78
    for cx in (0.95, 2.3, 3.65):
        leaf.add(K.cyl(r, r, 0.1, 14), "teal_plaster", (cx, yf, low), (90, 0, 0))
        for a in (-45, 0, 45):
            ang = math.radians(a)
            leaf.add(
                K.cyl(0.1, 0.08, 0.1, 5),
                "old_gold",
                (cx + (r - 0.14) * math.sin(ang), yf - 0.08, low - (r - 0.14) * math.cos(ang)),
                (90, 0, 0),
            )
    # A bat-eye keyhole boss where the capelet fastens, and the Curl handle plate.
    leaf.add(K.cyl(0.3, 0.3, 0.12, 12), "old_gold", (w / 2, yf - 0.1, (top + low) / 2 + 0.35), (90, 0, 0))
    leaf.add(K.cyl(0.13, 0.13, 0.1, 8), "candle_glow", (w / 2, yf - 0.18, (top + low) / 2 + 0.35), (90, 0, 0))
    leaf.add(
        small_curl(0.35, 0.5, 0.08), "charcoal_iron", (w * 0.8, yf - 0.1, 1.0), (0, 0, 0)
    )
    leaf.add(
        small_curl(0.35, 0.5, 0.08), "charcoal_iron", (w * 0.2, yf - 0.1, 1.0), (0, 0, 180)
    )
    return frame, leaf


def place(frame_a, leaf_a, mat, x):
    frame = bd.build_object(frame_a, mat, (x, 0, 0))
    hinge = Vector((x - LEAF_W / 2, -0.15, 0))
    leaf = bd.build_object(leaf_a, mat, hinge)
    return frame, leaf, hinge


def main():
    if not bpy.app.background:
        raise SystemExit("build_yard_door_vampire.py: run in background Blender only (blender -b --factory-startup)")
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj)
    mat = bd.kit_material()

    frame_a, leaf_a = door_vampire()
    leaf_a.pivot = "hinge"
    frame, leaf, hinge = place(frame_a, leaf_a, mat, 0.0)
    tris = bd.tris_of(frame) + bd.tris_of(leaf)
    print("DOOR", NAME, tris, "tris (budget", TRIANGLE_BUDGET, ")")
    if tris > TRIANGLE_BUDGET:
        raise SystemExit(f"{NAME}: {tris} tris over the {TRIANGLE_BUDGET} budget")

    # Export alone: frame pivot at the origin, the leaf at its hinge (already the case at x = 0).
    bd.export([frame, leaf], NAME)

    # Previews -----------------------------------------------------------------------------------
    K.RENDER_DIR = PREVIEW_DIR
    K.setup_render_scene()
    ground = bpy.data.materials.get("M_RenderGround")
    if ground:
        next(n for n in ground.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Roughness"].default_value = 1.0
    lamp = K.warm_light((0, -14, 9), energy=2600, radius=2.0)
    lamp.data.color = (1.0, 0.82, 0.58)

    K.render(NAME + "_Front_Closed", (0, -27, 5.6), (0, 0, 5.4), lens=40)
    K.render(NAME + "_ThreeQuarter_Closed", (15, -22, 8), (0, 0, 5.2), lens=40)

    # Open: swing the leaf about its hinge, with the warm interior glowing behind the doorway.
    glow_mat = bpy.data.materials.new("M_PreviewGlow")
    glow_mat.use_nodes = True
    bsdf = next(n for n in glow_mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (1.0, 0.6, 0.25, 1)
    bsdf.inputs["Emission Color"].default_value = (1.0, 0.62, 0.26, 1)
    bsdf.inputs["Emission Strength"].default_value = 2.0
    gmesh = bpy.data.meshes.new("PreviewGlow")
    gbm = bmesh.new()
    for (x, y, z) in ((-2.0, 2.2, 0.0), (2.0, 2.2, 0.0), (2.0, 2.2, 8.0), (-2.0, 2.2, 8.0)):
        gbm.verts.new((x, y, z))
    gbm.faces.new(list(gbm.verts))
    gbm.to_mesh(gmesh)
    gbm.free()
    gmesh.materials.append(glow_mat)
    glow = bpy.data.objects.new("PreviewGlow", gmesh)
    bpy.context.scene.collection.objects.link(glow)
    leaf.rotation_euler = (0, 0, math.radians(100))
    K.render(NAME + "_Front_Open", (0, -27, 5.6), (0, 0, 5.4), lens=40)
    K.render(NAME + "_ThreeQuarter_Open", (15, -22, 8), (0, 0, 5.2), lens=40)
    leaf.rotation_euler = (0, 0, 0)
    bpy.data.objects.remove(glow)

    # Side by side with the Witch door (preview only, never exported or saved).
    wf_a, wl_a = bd.door_witch()
    wl_a.pivot = "hinge"
    wf, wl, _ = place(wf_a, wl_a, mat, -11.0)
    frame.location.x += 0.0
    K.render(NAME + "_vs_Witch", (-5.5, -34, 6.2), (-5.5, 0, 5.6), lens=40)
    bpy.data.objects.remove(wf)
    bpy.data.objects.remove(wl)

    # Source file: just the door (no render rig).
    for o in list(bpy.data.objects):
        if o.type in ("CAMERA", "LIGHT") or o.name == "RenderGround":
            bpy.data.objects.remove(o)
    os.makedirs(os.path.dirname(BLEND), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND)

    # Manifest entry: same shape as the other monster doors, inserted after the Witch.
    manifest_path = bd.MANIFEST
    with open(manifest_path, encoding="utf-8") as fh:
        manifest = json.load(fh)
    entry = {
        "frame": frame.name,
        "leaf": leaf.name,
        "triangles": tris,
        "hingeFromPivot": bd.roblox(hinge),
        "opening": [LEAF_W, LEAF_H],
        "export": f"art/export/yard/{NAME}.fbx",
    }
    doors = {}
    for key, value in manifest["doors"].items():
        if key == NAME:
            continue
        doors[key] = value
        if key == "YARD_Door_Witch":
            doors[NAME] = entry
    doors.setdefault(NAME, entry)
    manifest["doors"] = doors
    with open(manifest_path, "w", encoding="utf-8", newline="\n") as fh:
        json.dump(manifest, fh, indent=2)
        fh.write("\n")
    print("VAMPIRE DOOR DONE", tris)


if __name__ == "__main__":
    main()
