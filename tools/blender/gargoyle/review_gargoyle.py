"""Gargoyle blockout review renders (background Blender only; never saves the blend).

  blender -b --factory-startup --python tools/blender/gargoyle/review_gargoyle.py -- concept
  blender -b --factory-startup --python tools/blender/gargoyle/review_gargoyle.py -- full <A|B|C>

Opens art/blender/monsters/gargoyle/explore/SS_Gargoyle_Blockout.blend (built by blockout_gargoyle.py) and
writes to docs/art/gargoyle/review/blockout/:
  concept:  concept_lineup_front.png (the shipped five + A/B/C as flat black), concept_silhouettes.png
            (front / 3/4 / side per variant) and concept_shaded_34.png (pipeline step 1).
  full <V>: the chosen variant alone (steps 3-4): silhouettes_64px.png (+ _x4, + silhouettes_big.png) in the
            polish_review `sil` method (Ghost, Werewolf, Witch, Skeleton, Vampire, Gargoyle), the family shelf
            (shelf_textured.png night, shelf_textured_studio.png; the review_final.py camera), silhouette_views.png,
            shaded_front / _34 / _side / _back.png, Hero Pumpkin carry_front / _side / _34.png with the gap
            written on the image, and contact_sheet.png.
Helpers come from tools/blender/vampire (review_vampire, review_vampire_r5.load_ref), never rewritten here.
"""

import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
MODE = argv[0] if argv else "concept"
VARIANT = argv[1] if len(argv) > 1 else "A"
sys.argv = [sys.argv[0]]  # keep review_vampire_r5's module-level argv parse neutral
sys.path.insert(0, os.path.join(REPO, "tools", "blender", "vampire"))
import review_vampire as rv  # noqa: E402
import review_vampire_r5 as rr5  # noqa: E402

BLEND_IN = os.path.join(REPO, "art", "blender", "monsters", "gargoyle", "explore", "SS_Gargoyle_Blockout.blend")
OUT = os.path.join(REPO, "docs", "art", "gargoyle", "review", "blockout")
PUMPKIN = os.path.join(REPO, "art", "blender", "objective", "SPK_HeroPumpkin_v2.blend")
NAMES = ["Ghost", "Werewolf", "Witch", "Skeleton", "Vampire"]
VARIANTS = ["A", "B", "C"]
CARRY = rv.CARRY
RADIUS = 1.25
scene = None


def variant_roots():
    out = {}
    for v in VARIANTS:
        out[v] = next(
            o for o in bpy.data.objects
            if o.type == "EMPTY" and o.parent is None and o.name.startswith(f"SS_Gargoyle_{v}_")
        )
    return out


def world_verts(root):
    bpy.context.view_layer.update()
    return [c.matrix_world @ v.co for c in root.children for v in c.data.vertices]


def clear_labels():
    for ob in [o for o in bpy.data.objects if o.name.startswith("LBL_")]:
        bpy.data.objects.remove(ob, do_unlink=True)


def dark_label(text, x, z, size, rot_z=0.0):
    ob = rv.label(text, x, z=z, size=size)
    ob.rotation_euler = (math.radians(90), 0, math.radians(rot_z))
    ob.data.materials.append(rv.flat_mat("M_Label_Ink", "#1A1522"))
    return ob


def place(roots, order, spacing, yaw=0.0):
    n = len(order)
    for i, name in enumerate(order):
        roots[name].location = ((i - (n - 1) / 2) * spacing, 0, 0)
        roots[name].rotation_euler = (0, 0, math.radians(yaw))
        rv.show(roots[name], True)
    return n * spacing


def measure(root, name):
    vs = world_verts(root)
    lo_z, hi_z = min(v.z for v in vs), max(v.z for v in vs)
    near, where = min(((v - CARRY).length, v) for v in vs)
    print(
        f"MEASURE {name} total {hi_z - lo_z:.2f} top {hi_z:.2f} width {max(v.x for v in vs) - min(v.x for v in vs):.2f} "
        f"front {min(v.y for v in vs):.2f} carryGap {near - RADIUS:.2f} nearest ({where.x:.2f},{where.y:.2f},{where.z:.2f})"
    )
    return near - RADIUS, where


def place_pumpkin():
    """Append the real Hero Pumpkin, scale it to radius 1.25 and centre it on the carry point."""
    with bpy.data.libraries.load(PUMPKIN, link=False) as (src, dst):
        dst.objects = list(src.objects)
        dst.materials = list(src.materials)
    objs = [o for o in dst.objects if o is not None]
    for o in objs:
        scene.collection.objects.link(o)
    bpy.context.view_layer.update()
    for o in objs:
        t = o.matrix_world.translation
        print(f"PUMPKIN {o.name} {o.type} parent={o.parent.name if o.parent else None} at ({t.x:.2f},{t.y:.2f},{t.z:.2f}) scale {tuple(round(s, 2) for s in o.scale)}")
    meshes = [o for o in objs if o.type == "MESH"]
    for o in objs:
        if o.type != "MESH":
            bpy.data.objects.remove(o, do_unlink=True)
    body = next(o for o in meshes if o.name.endswith("_Body"))
    vs = [body.matrix_world @ v.co for v in body.data.vertices]
    lo = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
    hi = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
    r = (hi.x - lo.x) / 2
    centre = (lo + hi) / 2
    k = RADIUS / r
    print(f"PUMPKIN body radius {r:.3f} centre ({centre.x:.2f},{centre.y:.2f},{centre.z:.2f}) scale x{k:.3f}")
    root = bpy.data.objects.new("PREVIEW_PumpkinRoot", None)
    scene.collection.objects.link(root)
    root.location = CARRY
    root.scale = (k, k, k)
    for o in meshes:
        if o.parent is None or o.parent not in meshes:
            world = o.matrix_world.copy()
            o.parent = root
            o.matrix_parent_inverse = Matrix.Identity(4)
            o.matrix_basis = Matrix.Translation(-centre) @ world
    bpy.context.view_layer.update()
    return root, meshes


def pumpkin_visible(meshes, on):
    for o in meshes:
        o.hide_render = o.hide_viewport = not on


# ---------------------------------------------------------------------------------------------------------------


def concept(roots):
    refs = {m: rr5.load_ref(m)[0] for m in NAMES}
    allr = dict(refs)
    for v in VARIANTS:
        allr[v] = roots[v]
    order = NAMES + VARIANTS
    width = place(allr, order, 6.6)
    for i, name in enumerate(order):
        rv.label({"A": "A Perch", "B": "B Cowl", "C": "C Low fold"}.get(name, name), (i - (len(order) - 1) / 2) * 6.6)
    rv.ground_strip(width)
    rv.camera((0, -80, 2.9), (0, 0, 2.9), ortho=width)
    rv.setup(3200, int(3200 * 11.0 / width), "silhouette")
    rv.render(os.path.join(OUT, "concept_lineup_front.png"))
    clear_labels()
    for m in NAMES:
        rv.show(refs[m], False)
    sil, shaded = [], []
    for v in VARIANTS:
        for vv in VARIANTS:
            rv.show(roots[vv], vv == v)
        roots[v].location = (0, 0, 0)
        measure(roots[v], f"Gargoyle {v}")
        for tag, yaw in (("front", 0), ("34", -35), ("side", -90)):
            roots[v].rotation_euler = (0, 0, math.radians(yaw))
            rv.camera((0, -60, 3.0), (0, 0, 3.0), ortho=8.4)
            rv.setup(520, 640, "silhouette")
            p = os.path.join(OUT, f"_c_{v}_{tag}.png")
            rv.render(p)
            sil.append(p)
        roots[v].rotation_euler = (0, 0, math.radians(-35))
        rv.camera((0, -60, 3.1), (0, 0, 3.1), ortho=8.6)
        rv.setup(700, 860, "shaded")
        p = os.path.join(OUT, f"_s_{v}.png")
        rv.render(p)
        shaded.append(p)
    rv.tile(sil, os.path.join(OUT, "concept_silhouettes.png"), 3)
    rv.tile(shaded, os.path.join(OUT, "concept_shaded_34.png"), 3)
    for p in sil + shaded:
        os.remove(p)


def full(roots, v):
    g = roots[v]
    for vv in VARIANTS:
        rv.show(roots[vv], vv == v)
    g.location = (0, 0, 0)
    g.rotation_euler = (0, 0, 0)
    refs = {m: rr5.load_ref(m)[0] for m in NAMES}
    gap, where = measure(g, f"Gargoyle {v}")
    order = NAMES + ["Gargoyle"]
    allr = dict(refs)
    allr["Gargoyle"] = g

    # ---- 64 px silhouette lineup (polish_review `sil` method, six figures) ----
    width = place(allr, order, 5.6)
    rv.camera((0, -60, 3.4), (0, 0, 3.4), ortho=width)
    w64 = int(round(width * 64 / 6.6))
    rv.setup(w64, int(round(w64 * 80 / 256)), "silhouette")
    p = os.path.join(OUT, "silhouettes_64px.png")
    rv.render(p)
    rv.upscale_nearest(p, os.path.join(OUT, "silhouettes_64px_x4.png"), 4)
    for i, name in enumerate(order):
        rv.label(name, (i - (len(order) - 1) / 2) * 5.6, z=-1.0, size=0.5)
    rv.setup(2160, 675, "silhouette")
    rv.render(os.path.join(OUT, "silhouettes_big.png"))
    clear_labels()

    # ---- family shelf: the review_final.py camera, scale and lighting ----
    place(allr, order, 5.6, yaw=-20)
    rv.camera((0, -60, 3.4), (0, 0, 3.4), ortho=width)
    for tag, mode in (("shelf_textured", "night"), ("shelf_textured_studio", "studio")):
        rv.setup(2400, 700, mode)
        scene.display.shading.color_type = "TEXTURE"
        rv.render(os.path.join(OUT, tag + ".png"))

    # ---- the gargoyle alone: silhouette views and shaded views ----
    for m in NAMES:
        rv.show(refs[m], False)
    g.location = (0, 0, 0)
    sil = []
    for tag, yaw in (("front", 0), ("34", -35), ("side", -90), ("back", 180)):
        g.rotation_euler = (0, 0, math.radians(yaw))
        rv.camera((0, -60, 3.0), (0, 0, 3.0), ortho=8.4)
        rv.setup(520, 640, "silhouette")
        p = os.path.join(OUT, f"_sil_{tag}.png")
        rv.render(p)
        sil.append(p)
    rv.tile(sil, os.path.join(OUT, "silhouette_views.png"), 4)
    for p in sil:
        os.remove(p)
    tiles = []
    for tag, yaw in (("shaded_front", 0), ("shaded_34", -35), ("shaded_side", -90), ("shaded_back", 180)):
        g.rotation_euler = (0, 0, math.radians(yaw))
        rv.camera((0, -60, 3.1), (0, 0, 3.1), ortho=8.6)
        rv.setup(700, 860, "shaded")
        p = os.path.join(OUT, f"{tag}.png")
        rv.render(p)
        tiles.append(p)

    # ---- Hero Pumpkin carry: the real pumpkin at rv.CARRY, radius 1.25, gap printed ----
    g.rotation_euler = (0, 0, 0)
    proot, pmeshes = place_pumpkin()
    note = f"carry gap {gap:.2f} studs (rule >= 0.50)   nearest vertex ({where.x:.1f}, {where.y:.1f}, {where.z:.1f})"
    print("CARRY", note)
    for tag, cam, rot in (("carry_front", (0, -60, 5.2), 0), ("carry_side", (60, 0, 5.2), 90), ("carry_34", (34, -50, 5.2), 34)):
        rv.camera(cam, (0, 0, 5.2), ortho=13.0)
        rv.setup(700, 860, "night")
        scene.display.shading.color_type = "TEXTURE"
        lb = dark_label(note, 0, -0.7, 0.34, rot)
        p = os.path.join(OUT, f"{tag}.png")
        rv.render(p)
        bpy.data.objects.remove(lb, do_unlink=True)
        tiles.append(p)
    pumpkin_visible(pmeshes, False)

    # ---- contact sheet: shaded 4, carry 3, silhouette front ----
    rv.camera((0, -60, 3.1), (0, 0, 3.1), ortho=8.6)
    rv.setup(700, 860, "silhouette")
    p = os.path.join(OUT, "_sil_front_sheet.png")
    rv.render(p)
    tiles.append(p)
    rv.tile(tiles, os.path.join(OUT, "contact_sheet.png"), 4)
    os.remove(p)


def main():
    global scene
    rv.require_background()
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.wm.open_mainfile(filepath=BLEND_IN)
    scene = bpy.context.scene
    roots = variant_roots()
    if MODE == "concept":
        concept(roots)
    elif MODE == "full":
        full(roots, VARIANT)
    else:
        raise SystemExit(f"unknown mode {MODE}")


if __name__ == "__main__":
    main()
