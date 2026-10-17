"""Slime rig stress renders (background Blender only, never saves).

  blender -b --factory-startup art/blender/monsters/slime/default/SS_Slime_Default.blend \
      --python tools/blender/slime/rig_review.py -- <mode> <out_dir> [pose,...]

modes: quick (front+side tiles of every pose), stress (the 10 stress poses + squash/stretch -> stress_sheet.png),
       carry (front + 3/4-back-high with the real Hero Pumpkin v2 -> carry_sheet.png, gap printed)
"""

import math
import os
import sys

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, os.path.join(REPO, "tools", "blender", "vampire"))
sys.path.insert(0, HERE)
argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
MODE, OUT = argv[0], os.path.abspath(argv[1])
ONLY = argv[2].split(",") if len(argv) > 2 else None
sys.argv = [sys.argv[0], "--", "final"]
import review_vampire as rv  # noqa: E402
import slime_poses as sp  # noqa: E402

PUMPKIN = os.path.join(REPO, "art", "blender", "objective", "SPK_HeroPumpkin_v2.blend")
os.makedirs(OUT, exist_ok=True)
scene = bpy.context.scene
arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
meshes = [o for o in bpy.data.objects if o.type == "MESH" and o.parent == arm]
STRESS = [
    ("rest", "1 neutral"), ("stress_arms_wide", "2 arms wide"), ("stress_arms_forward", "3 arms forward"),
    ("stress_elbow", "4 extreme elbow bend"), ("stress_knee", "5 extreme knee bend"), ("stress_headturn", "6 head turn"),
    ("stress_twist", "7 body twist"), ("carry", "8 pumpkin carry"), ("throw_prep", "9 throw-prep"),
    ("sludge_slide", "10 Sludge Slide"), ("squash", "squash"), ("stretch", "stretch"),
]


def load_pumpkin():
    with bpy.data.libraries.load(PUMPKIN, link=False) as (src, dst):
        dst.objects = [n for n in src.objects]
        dst.materials = list(src.materials)
    root = bpy.data.objects.new("PREVIEW_PumpkinRoot", None)
    scene.collection.objects.link(root)
    ms = []
    for o in dst.objects:
        if o is None or o.type != "MESH":
            continue
        scene.collection.objects.link(o)
        o.name = "PREVIEW_" + o.name
        o.parent = root
        ms.append(o)
    body = next(o for o in ms if o.name.endswith("Body"))
    xs = [body.matrix_world @ v.co for v in body.data.vertices]
    lo = Vector((min(v.x for v in xs), min(v.y for v in xs), min(v.z for v in xs)))
    hi = Vector((max(v.x for v in xs), max(v.y for v in xs), max(v.z for v in xs)))
    radius = max(hi.x - lo.x, hi.y - lo.y) / 2
    s = 1.25 / radius
    root.scale = (s, s, s)
    root.location = rv.CARRY - ((lo + hi) / 2) * s
    return root, ms


def min_gap(point):
    dg = bpy.context.evaluated_depsgraph_get()
    best = 1e9
    for o in meshes:
        ev = o.evaluated_get(dg)
        me = ev.to_mesh()
        for v in me.vertices:
            best = min(best, (ev.matrix_world @ v.co - point).length)
        ev.to_mesh_clear()
    return best - 1.25


def clear_labels():
    for o in [o for o in bpy.data.objects if o.name.startswith("LBL_")]:
        bpy.data.objects.remove(o, do_unlink=True)


def shot(name, path, view, text, w=520, h=620, z=4.2, ortho=11.5, plan=None):
    clear_labels()
    lb = rv.label(text, 0, z=-0.95, size=0.55)
    if view == "side":
        lb.rotation_euler = (math.radians(90), 0, math.radians(90))
        lb.location = (0, 0, -0.95)
    cams = {
        "front": ((0, -60, z), (0, 0, z)),
        "side": ((60, 0, z), (0, 0, z)),
        "34": ((34, -50, z), (0, 0, z)),
        "back34_high": ((-38, 42, 28.0), (0, 0, 5.8)),
        "front_high": ((0, -48, 30.0), (0, 0, 6.0)),
    }
    loc, tgt = cams[view]
    rv.camera(loc, tgt, ortho=ortho)
    rv.setup(w, h, "night")
    scene.display.shading.color_type = "TEXTURE"
    rv.render(path)


if MODE in ("quick", "stress"):
    names = [(n, t) for n, t in STRESS if (ONLY is None or n in ONLY)]
    paths = []
    for n, t in names:
        sp.apply(n, arm)
        for view in ("front", "side") if MODE == "stress" else ("front",):
            p = os.path.join(OUT, f"_s_{n}_{view}.png")
            tall = n in ("carry", "throw_prep", "stretch")
            low = n in ("sludge_slide",)
            shot(n, p, view, t, ortho=13.0 if (tall or low) else 11.5, z=5.0 if tall else (2.4 if low else 3.9))
            paths.append(p)
    sheet = os.path.join(OUT, "stress_sheet.png" if MODE == "stress" else "quick_sheet.png")
    rv.tile(paths, sheet, 4 if MODE == "stress" else 4)
    for p in paths:
        os.remove(p)
elif MODE == "carry":
    root, pm = load_pumpkin()
    paths = []
    for n in ("rest", "carry"):
        sp.apply(n, arm)
        bpy.context.view_layer.update()
        gap = min_gap(rv.CARRY)
        print(f"CARRYGAP {n} {gap:.3f}")
        for view in ("front", "34", "back34_high", "side"):
            p = os.path.join(OUT, f"_c_{n}_{view}.png")
            shot(n, p, view, f"{n}  gap {gap:.2f}", w=520, h=620, z=5.0, ortho=13.0)
            paths.append(p)
    rv.tile(paths, os.path.join(OUT, "carry_sheet.png"), 4)
    for p in paths:
        os.remove(p)
