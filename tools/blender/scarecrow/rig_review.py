"""Scarecrow rig stress renders and carry check (background Blender only, never saves).

  blender -b --factory-startup art/blender/monsters/scarecrow/default/SS_Scarecrow_Default.blend \
      --python tools/blender/scarecrow/rig_review.py -- <out_dir> [stress|carry|all]

stress: 10 test poses (neutral, arms wide, arms forward, extreme elbow bend, extreme knee bend, head turn, body twist,
        pumpkin carry, throw-prep, Crow Scatter) tiled into stress_sheet.png; prints the worst edge stretch per pose.
carry:  the REAL Hero Pumpkin (art/blender/objective/SPK_HeroPumpkin_v2.blend) at the universal carry socket over the
        skinned carry pose, front / side / 3/4-back-high plus rest, tiled into carry_sheet.png; prints the gap.
Helpers come from tools/blender/vampire (read only).
"""

import math
import os
import sys

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "vampire"))
sys.path.insert(0, HERE)
argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
OUT = os.path.abspath(argv[0])
MODE = argv[1] if len(argv) > 1 else "all"
sys.argv = [sys.argv[0], "--", "final"]
import review_vampire as rv  # noqa: E402
import scarecrow_poses as sp  # noqa: E402

PUMPKIN_BLEND = os.path.join(rv.REPO, "art", "blender", "objective", "SPK_HeroPumpkin_v2.blend")
os.makedirs(OUT, exist_ok=True)
scene = bpy.context.scene
ARM = next(o for o in bpy.data.objects if o.type == "ARMATURE")
MESHES = [o for o in bpy.data.objects if o.type == "MESH" and o.parent == ARM]
STRESS = [
    ("1 neutral", "rest"),
    ("2 arms wide", "arms_wide"),
    ("3 arms forward", "arms_forward"),
    ("4 extreme elbow bend", "elbow_bend"),
    ("5 extreme knee bend", "knee_bend"),
    ("6 head turn", "head_turn"),
    ("7 body twist", "body_twist"),
    ("8 pumpkin carry", "carry"),
    ("9 throw-prep", "throw_prep"),
    ("10 Crow Scatter", "crow_scatter"),
]


def evaluated_points(objs):
    dg = bpy.context.evaluated_depsgraph_get()
    out = []
    for o in objs:
        ev = o.evaluated_get(dg)
        me = ev.to_mesh()
        out.append([ev.matrix_world @ v.co for v in me.vertices])
        ev.to_mesh_clear()
    return out


def edge_lengths(obj):
    me = obj.data
    pts = evaluated_points([obj])[0]
    return [(pts[e.vertices[0]] - pts[e.vertices[1]]).length for e in me.edges]


def stretch(rest, now):
    ratios = sorted(n / r for r, n in zip(rest, now) if r > 1e-4)
    return ratios[-1], ratios[int(len(ratios) * 0.99)], sum(1 for x in ratios if x > 1.6)


def carry_gap(pump_pts=None):
    pts = evaluated_points(MESHES)
    near = min((p - sp.CARRY).length for group in pts for p in group)
    out = {"rule": near - sp.RADIUS}
    if pump_pts:
        step = max(1, len(pump_pts) // 500)
        out["mesh"] = min((a - b).length for group in pts for a in group[::2] for b in pump_pts[::step])
    return out


def shot(path, label_text, az, el_z, ortho=10.4, size=(560, 700), centre=(0.3, 0.0, 3.5), dist=60, high=0.0):
    for o in [o for o in bpy.data.objects if o.name.startswith("LBL_")]:
        bpy.data.objects.remove(o, do_unlink=True)
    if label_text:
        rv.label(label_text, centre[0], z=-0.95, size=0.42)
    a = math.radians(az)
    loc = Vector(centre) + Vector((math.sin(a) * dist * math.cos(math.radians(high)), -math.cos(a) * dist * math.cos(math.radians(high)), dist * math.sin(math.radians(high))))
    rv.camera(loc, centre, ortho=ortho)
    rv.setup(size[0], size[1], "night")
    scene.display.shading.color_type = "TEXTURE"
    rv.render(path)


def stress():
    sp.apply("rest", ARM)
    rest = {m.name: edge_lengths(m) for m in MESHES}
    body = next(m for m in MESHES if m.name.endswith("Body"))
    paths = []
    for i, (title, pose) in enumerate(STRESS):
        sp.apply(pose, ARM)
        mx, p99, bad = stretch(rest[body.name], edge_lengths(body))
        print(f"STRESS {title:22s} max edge stretch {mx:.2f}  p99 {p99:.2f}  edges>1.6x {bad}")
        p = os.path.join(OUT, f"_s{i:02d}.png")
        shot(p, title, 28, 3.5)
        paths.append(p)
    rv.tile(paths, os.path.join(OUT, "stress_sheet.png"), 5)
    for p in paths:
        os.remove(p)
    sp.apply("rest", ARM)


def append_pumpkin():
    with bpy.data.libraries.load(PUMPKIN_BLEND, link=False) as (src, dst):
        dst.objects = [n for n in src.objects if n.startswith("SPK_HeroPumpkin_v2")]
    objs = [o for o in dst.objects if o is not None]
    root = bpy.data.objects.new("PREVIEW_Pumpkin", None)
    scene.collection.objects.link(root)
    for o in objs:
        scene.collection.objects.link(o)
        o.parent = root
    body = next(o for o in objs if o.name.endswith("Body"))
    s = sp.RADIUS / (max(body.dimensions.x, body.dimensions.y) / 2)
    root.scale = (s, s, s)
    root.location = sp.CARRY
    bpy.context.view_layer.update()
    return root, objs


def carry():
    pump, pobjs = append_pumpkin()
    paths = []
    results = {}
    for pose in ("rest", "carry"):
        sp.apply(pose, ARM)
        pump_pts = [p for group in evaluated_points(pobjs) for p in group]
        g = carry_gap(pump_pts)
        results[pose] = g
        print(f"CARRYGAP {pose:6s} rule {g['rule']:.3f} (nearest skin vertex to the carry point - 1.25)  mesh-to-mesh {g['mesh']:.3f}")
    sp.apply("carry", ARM)
    g = results["carry"]
    txt = f"carry  gap {g['rule']:.2f} (mesh-to-mesh {g['mesh']:.2f})"
    views = [
        ("front", 0, 0.0, 11.0, (0.0, 0.0, 5.0)),
        ("side", 90, 0.0, 11.0, (0.0, -0.5, 5.0)),
        ("3/4 back-high", 150, 40.0, 11.0, (0.0, 0.0, 5.0)),
        ("3/4 front-high", -35, 30.0, 11.0, (0.0, -0.5, 5.0)),
    ]
    for name, az, high, ortho, ctr in views:
        p = os.path.join(OUT, f"_c_{name.replace('/', '_').replace(' ', '_')}.png")
        shot(p, (f"{name}  {txt}" if az == 0 else ""), az, 0, ortho=ortho, centre=ctr, high=high, size=(600, 760))
        paths.append(p)
    sp.apply("rest", ARM)
    p = os.path.join(OUT, "_c_rest.png")
    shot(p, f"rest  gap {results['rest']['rule']:.2f}", 0, 0, ortho=11.0, centre=(0.0, 0.0, 5.0), size=(600, 760))
    paths.append(p)
    rv.tile(paths, os.path.join(OUT, "carry_sheet.png"), 5)
    for p in paths:
        os.remove(p)


rv.require_background()
if MODE in ("stress", "all"):
    stress()
if MODE in ("carry", "all"):
    carry()
