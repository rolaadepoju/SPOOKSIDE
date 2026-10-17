"""Scarecrow blockout review renders (background Blender only; never saves the .blend).

  blender -b --factory-startup art/blender/monsters/scarecrow/explore/SS_Scarecrow_Blockout.blend \
      --python tools/blender/scarecrow/review_scarecrow.py -- <out_dir>

Writes concept_options.png (flat black A/B/C), silhouettes_64px.png (+ _x4, _big), shelf_blockout.png,
views_shaded.png (front / 3/4 / side / back), carry_clearance.png (front / side / 3/4, gap printed, measured with the
monster at the ORIGIN) and contact_sheet.png. Helpers come from tools/blender/vampire (read only).
"""

import math
import os
import sys

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "vampire"))
argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
OUT = os.path.abspath(argv[0])
sys.argv = [sys.argv[0], "--", "final"]
import review_vampire as rv  # noqa: E402
import review_vampire_r5 as rr5  # noqa: E402

NAMES = ["Ghost", "Werewolf", "Witch", "Skeleton", "Vampire"]
PUMPKIN_BLEND = os.path.join(rv.REPO, "art", "blender", "objective", "SPK_HeroPumpkin_v2.blend")
os.makedirs(OUT, exist_ok=True)
scene = bpy.context.scene

MAIN = bpy.data.objects["SS_Scarecrow_Blockout"]
OPT_B = bpy.data.objects["SS_Scarecrow_OptB_WiltedLamppost"]
OPT_C = bpy.data.objects["SS_Scarecrow_OptC_StrawCrown"]
ALL = [MAIN, OPT_B, OPT_C]


def family(root):
    return [root] + list(root.children_recursive)


def show_only(roots, keep):
    keepset = set()
    for r in keep:
        keepset.update(family(r))
    for r in roots:
        for c in family(r):
            c.hide_render = c.hide_viewport = c not in keepset


def place(root, x, yaw=0.0):
    root.location = (x, 0, 0)
    root.rotation_euler = (0, 0, math.radians(yaw))


def clear_labels():
    for o in [o for o in bpy.data.objects if o.name.startswith("LBL_")]:
        bpy.data.objects.remove(o, do_unlink=True)


def world_verts(root):
    dg = bpy.context.evaluated_depsgraph_get()
    out = []
    for o in root.children_recursive:
        if o.type != "MESH":
            continue
        ev = o.evaluated_get(dg)
        me = ev.to_mesh()
        out += [ev.matrix_world @ v.co for v in me.vertices]
        ev.to_mesh_clear()
    return out


def concept_options():
    for r, x in ((MAIN, -8.0), (OPT_B, 0.0), (OPT_C, 8.0)):
        place(r, x)
    show_only(ALL, ALL)
    rv.camera((0, -60, 3.7), (0, 0, 3.7), ortho=26)
    rv.setup(1800, 720, "silhouette")
    for r, x, name in ((MAIN, -8.0, "A Coat Hanger (picked)"), (OPT_B, 0.0, "B Wilted Lamppost"), (OPT_C, 8.0, "C Straw Crown")):
        rv.label(name, x, z=-0.9, size=0.5)
    rv.render(os.path.join(OUT, "concept_options.png"))
    clear_labels()
    place(OPT_B, -12)
    place(OPT_C, 12)
    place(MAIN, 0)


def lineup():
    refs = {m: rr5.load_ref(m)[0] for m in NAMES}
    return refs


def sil_and_shelf(refs):
    order = NAMES + ["Scarecrow"]
    roots = dict(refs)
    roots["Scarecrow"] = MAIN
    allr = list(roots.values()) + [OPT_B, OPT_C]
    sp = 5.6
    for i, m in enumerate(order):
        place(roots[m], (i - (len(order) - 1) / 2) * sp)
    show_only(allr, list(roots.values()))
    width = sp * len(order)
    rv.camera((0, -60, 3.6), (0, 0, 3.6), ortho=width)
    rv.setup(300, 94, "silhouette")  # ~8.9 px per stud, the Scarecrow ~64 px tall
    p = os.path.join(OUT, "silhouettes_64px.png")
    rv.render(p)
    rv.upscale_nearest(p, os.path.join(OUT, "silhouettes_64px_x4.png"), 4)
    rv.setup(2000, 560, "silhouette")
    rv.render(os.path.join(OUT, "silhouettes_big.png"))
    # shelf, same camera and lighting as review_final.py
    for i, m in enumerate(order):
        roots[m].rotation_euler = (0, 0, math.radians(-20))
    for tag, mode in (("shelf_blockout", "night"), ("shelf_blockout_studio", "studio")):
        rv.setup(2400, 700, mode)
        scene.display.shading.color_type = "TEXTURE"
        rv.render(os.path.join(OUT, tag + ".png"))
    for m in order:
        roots[m].rotation_euler = (0, 0, 0)
    show_only(allr, [MAIN])
    place(MAIN, 0)
    # honest 64 px height check: the Scarecrow alone in the same ortho scale
    return allr


def views():
    tiles = []
    for name, yaw in (("front", 0), ("three_quarter", -38), ("side", -90), ("back", 180)):
        place(MAIN, 0, yaw)
        rv.camera((0, -60, 3.7), (0, 0, 3.7), ortho=9.4)
        rv.setup(640, 800, "night")
        scene.display.shading.color_type = "MATERIAL"
        p = os.path.join(OUT, f"view_{name}.png")
        rv.render(p)
        tiles.append(p)
    rv.tile(tiles, os.path.join(OUT, "views_shaded.png"), 4)
    place(MAIN, 0, 0)
    return tiles


def append_pumpkin():
    with bpy.data.libraries.load(PUMPKIN_BLEND, link=False) as (src, dst):
        dst.objects = [n for n in src.objects if n.startswith("SPK_HeroPumpkin_v2")]
    objs = [o for o in dst.objects if o is not None]
    root = bpy.data.objects.new("PREVIEW_Pumpkin", None)
    scene.collection.objects.link(root)
    for o in objs:
        scene.collection.objects.link(o)
        o.parent = root
        # a flat pumpkin tint for the review so it reads against the plum coat
        if o.name.endswith("Body"):
            o.data.materials.clear()
            o.data.materials.append(rv.flat_mat("M_Pumpkin_Preview", "#E8741C"))
    body = next(o for o in objs if o.name.endswith("Body"))
    r_now = max(body.dimensions.x, body.dimensions.y) / 2
    s = 1.25 / r_now
    root.scale = (s, s, s)
    root.location = rv.CARRY
    bpy.context.view_layer.update()
    return root


def carry():
    pump = append_pumpkin()
    verts = world_verts(MAIN)  # MAIN is at the origin, unrotated
    near = min((v - rv.CARRY).length for v in verts)
    gap = near - 1.25
    pverts = world_verts(pump)
    true_gap = min((a - b).length for a in verts for b in pverts[:: max(1, len(pverts) // 400)])
    print(f"CARRYGAP rule {gap:.3f} (nearest vertex {near:.3f} - 1.25), mesh-to-mesh {true_gap:.3f}")
    MAIN["carry_gap_origin"] = gap
    paths = []
    for view, yaw in (("front", 0), ("side", -90), ("three_quarter", -38)):
        clear_labels()
        place(MAIN, 0, yaw)
        pump.location = rv.CARRY
        pump.rotation_euler = (0, 0, math.radians(yaw))
        # rotate the pumpkin about the monster origin too (it sits on the carry point)
        c = Vector(rv.CARRY)
        c = Vector((c.x * math.cos(math.radians(yaw)) - c.y * math.sin(math.radians(yaw)), c.x * math.sin(math.radians(yaw)) + c.y * math.cos(math.radians(yaw)), c.z))
        pump.location = c
        bpy.context.view_layer.update()
        lb = rv.label(f"carry {view}  gap {gap:.2f}", 0, z=-0.95, size=0.42)
        rv.camera((0, -60, 4.4), (0, 0, 4.4), ortho=11.0)
        rv.setup(640, 800, "night")
        scene.display.shading.color_type = "MATERIAL"
        p = os.path.join(OUT, f"_c_{view}.png")
        rv.render(p)
        paths.append(p)
    # high gameplay camera, front-high
    clear_labels()
    place(MAIN, 0, 0)
    pump.rotation_euler = (0, 0, 0)
    pump.location = rv.CARRY
    rv.label(f"front-high  gap {gap:.2f}", 0, z=-0.95, size=0.42)
    rv.camera((0, -34, 22), (0, 0, 4.4), ortho=11.0)
    rv.setup(640, 800, "night")
    scene.display.shading.color_type = "MATERIAL"
    p = os.path.join(OUT, "_c_high.png")
    rv.render(p)
    paths.append(p)
    rv.tile(paths, os.path.join(OUT, "carry_clearance.png"), 4)
    for p in paths:
        os.remove(p)
    clear_labels()
    bpy.data.objects.remove(pump, do_unlink=True)
    return gap


def contact(view_tiles):
    paths = [
        os.path.join(OUT, "concept_options.png"),
        os.path.join(OUT, "silhouettes_64px_x4.png"),
        os.path.join(OUT, "shelf_blockout.png"),
        os.path.join(OUT, "views_shaded.png"),
        os.path.join(OUT, "carry_clearance.png"),
    ]
    # tile rescales nothing, so write each at a common width first
    import numpy as np

    rows = []
    width = 2400
    for p in paths:
        img = bpy.data.images.load(p)
        w, h = img.size
        a = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)
        ys = (np.arange(int(h * width / w)) * (h / int(h * width / w))).astype(int)
        xs = (np.arange(width) * (w / width)).astype(int)
        rows.append(a[ys][:, xs])
        bpy.data.images.remove(img)
    sheet = np.concatenate(rows[::-1], axis=0)  # pixel rows run bottom to top
    img = bpy.data.images.new("contact", width, sheet.shape[0], alpha=True)
    img.pixels = sheet.ravel()
    img.filepath_raw = os.path.join(OUT, "contact_sheet.png")
    img.file_format = "PNG"
    img.save()


def measure():
    vs = world_verts(MAIN)
    zmax = max(v.z for v in vs)
    hv = [v for o in MAIN.children if o.name.endswith(("burlap", "hat", "facepatch")) for v in [o.matrix_world @ q.co for q in o.data.vertices]]
    head_lo = min(v.z for v in hv)
    tris = sum(len(p.vertices) - 2 for o in MAIN.children for p in o.data.polygons)
    print(f"MEASURE scarecrow height {zmax - min(v.z for v in vs):.2f} head(sack+hat) {head_lo:.2f}..{max(v.z for v in hv):.2f} "
          f"head% {(max(v.z for v in hv) - head_lo) / zmax * 100:.1f} tris {tris}")


rv.require_background()
measure()
concept_options()
refs = lineup()
sil_and_shelf(refs)
show_only(ALL + list(refs.values()), [MAIN])
tiles = views()
carry()
contact(tiles)
for p in tiles:
    os.remove(p)
