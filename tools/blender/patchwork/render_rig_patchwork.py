"""Patchwork rig stress renders (background Blender only, never saves).

  blender -b --factory-startup art/blender/monsters/patchwork/default/SS_Patchwork_Default.blend \
      --python tools/blender/patchwork/render_rig_patchwork.py -- <mode> [out_dir]

modes:
  stress   the ten stress poses (front + 3/4 tiles) -> docs/art/patchwork/review/rig/stress_sheet.png, plus per-pose
           edge-stretch numbers (max edge length / rest length) printed as STRETCH lines
  carry    the REAL skinned carry: the Hero Pumpkin (radius 1.25) at the universal carry point, front + side +
           3/4-back-high, gap printed (rule: nearest skin vertex to the carry point minus 1.25, and mesh-to-mesh)
           -> carry_sheet.png
Same Workbench review lighting as the earlier Patchwork reviews.
"""

import math
import os
import sys

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, "..", "vampire"))
argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
MODE = argv[0] if argv else "stress"
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
OUT = os.path.abspath(argv[1]) if len(argv) > 1 else os.path.join(REPO, "docs", "art", "patchwork", "review", "rig")
sys.argv = [sys.argv[0], "--", "final"]
import patchwork_poses as pp  # noqa: E402
import review_vampire as rv  # noqa: E402

PUMPKIN_BLEND = os.path.join(REPO, "art", "blender", "objective", "SPK_HeroPumpkin_v2.blend")
CARRY = rv.CARRY
R = 1.25
os.makedirs(OUT, exist_ok=True)
scene = bpy.context.scene
arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
meshes = [o for o in bpy.data.objects if o.type == "MESH" and o.parent == arm]
STRESS = [
    ("rest", "1 neutral"),
    ("stress_arms_wide", "2 arms wide"),
    ("stress_arms_forward", "3 arms forward"),
    ("stress_elbow", "4 extreme elbow bend"),
    ("stress_knee", "5 extreme knee bend"),
    ("stress_headturn", "6 head turn"),
    ("stress_twist", "7 body twist"),
    ("carry", "8 pumpkin carry"),
    ("throw_prep", "9 throw prep"),
    ("static_slam_windup", "10 static slam windup"),
]


def evaluated_verts():
    dg = bpy.context.evaluated_depsgraph_get()
    out = []
    for o in meshes:
        ev = o.evaluated_get(dg)
        me = ev.to_mesh()
        out.append((o, [ev.matrix_world @ v.co for v in me.vertices]))
        ev.to_mesh_clear()
    return out


def rest_edges():
    pp.apply("rest", arm)
    base = {o.name: vs for o, vs in evaluated_verts()}
    edges = {o.name: [(e.vertices[0], e.vertices[1]) for e in o.data.edges] for o in meshes}
    return base, edges


def stretch(base, edges):
    now = {o.name: vs for o, vs in evaluated_verts()}
    worst, where = 0.0, None
    for name, es in edges.items():
        for a, b in es:
            r0 = (base[name][a] - base[name][b]).length
            if r0 < 1e-4:
                continue
            r = (now[name][a] - now[name][b]).length / r0
            if r > worst:
                worst, where = r, (now[name][a] + now[name][b]) / 2
    return worst, where


def shot(path, cam, tgt, ortho, label_text=None, yaw=0.0, size=(440, 560)):
    for o in [o for o in bpy.data.objects if o.name.startswith("LBL_")]:
        bpy.data.objects.remove(o, do_unlink=True)
    if label_text:
        lb = rv.label(label_text, 0, z=-0.8, size=0.5)
        lb.rotation_euler = (math.radians(90), 0, math.radians(yaw))
    rv.camera(cam, tgt, ortho=ortho)
    rv.setup(size[0], size[1], "night")
    scene.display.shading.color_type = "TEXTURE"
    rv.render(path)


def cam_at(az, el, dist=60.0, tgt=(0, 0, 3.8)):
    a, e = math.radians(az), math.radians(el)
    return (tgt[0] + math.sin(a) * math.cos(e) * dist, tgt[1] - math.cos(a) * math.cos(e) * dist, tgt[2] + math.sin(e) * dist)


def stress():
    base, edges = rest_edges()
    paths = []
    for name, title in STRESS:
        pp.apply(name, arm)
        w, where = stretch(base, edges)
        print(f"STRETCH {name:20s} max edge x{w:.2f} at ({where.x:.2f},{where.y:.2f},{where.z:.2f})")
        for view, az in (("f", 0), ("q", -38)):
            p = os.path.join(OUT, f"_s_{name}_{view}.png")
            shot(p, cam_at(az, 0), (0, 0, 3.8), 11.5, title if view == "f" else "", yaw=az, size=(360, 440))
            paths.append(p)
    rv.tile(paths, os.path.join(OUT, "stress_sheet.png"), 4)
    for p in paths:
        os.remove(p)


def load_pumpkin():
    with bpy.data.libraries.load(PUMPKIN_BLEND, link=False) as (src, dst):
        dst.objects = [n for n in src.objects if n.startswith("SPK_HeroPumpkin")]
    root = bpy.data.objects.new("PREVIEW_PumpkinRoot", None)
    scene.collection.objects.link(root)
    body_mat = rv.flat_mat("M_Pumpkin_Preview", "#E8741C")
    stem_mat = rv.flat_mat("M_PumpkinStem_Preview", "#4F6B3A")
    objs = [o for o in dst.objects if o is not None]
    for o in objs:
        scene.collection.objects.link(o)
        o.parent = root
        o.data.materials.clear()
        o.data.materials.append(stem_mat if "Stem" in o.name else body_mat)
    body = next(o for o in objs if "Body" in o.name)
    vs = [body.matrix_world @ v.co for v in body.data.vertices]
    cx = (min(v.x for v in vs) + max(v.x for v in vs)) / 2
    cy = (min(v.y for v in vs) + max(v.y for v in vs)) / 2
    cz = (min(v.z for v in vs) + max(v.z for v in vs)) / 2
    r_h = max(math.hypot(v.x - cx, v.y - cy) for v in vs)
    s = R / r_h
    for o in objs:
        o.location = (o.location - Vector((cx, cy, cz))) * s
        o.scale = (s, s, s)
    root.location = CARRY
    return root, objs


def carry():
    from mathutils.bvhtree import BVHTree

    pump, pobjs = load_pumpkin()
    pp.apply("carry", arm)
    rootb = arm.pose.bones["HumanoidRootPart"]
    pump.location = CARRY + (arm.matrix_world @ rootb.head - arm.matrix_world @ rootb.bone.head_local)
    bpy.context.view_layer.update()
    skin = [v for _, vs in evaluated_verts() for v in vs]
    near = min(skin, key=lambda v: (v - pump.location).length)
    rule_gap = (near - pump.location).length - R
    pbody = next(o for o in pobjs if "Body" in o.name)
    pt = BVHTree.FromPolygons([tuple(pbody.matrix_world @ v.co) for v in pbody.data.vertices], [tuple(p.vertices) for p in pbody.data.polygons])
    mesh_gap = min(pt.find_nearest(v)[3] for v in skin[:: max(1, len(skin) // 1500)])
    print(f"CARRYGAP rule {rule_gap:.3f} (nearest skin vertex ({near.x:.2f},{near.y:.2f},{near.z:.2f}) - 1.25), mesh-to-mesh ~{mesh_gap:.3f} (sampled)")
    hd = {}
    for o in meshes:
        if o.name.endswith("Body"):
            gi = {g.name: g.index for g in o.vertex_groups}
            dgv = [v for _, vs in evaluated_verts() if _ is o for v in vs]
            for side in ("Left", "Right"):
                gidx = gi[side + "Hand"]
                hv = [dgv[v.index] for v in o.data.vertices if any(g.group == gidx and g.weight > 0.5 for g in v.groups)]
                hd[side] = min(pt.find_nearest(v)[3] for v in hv)
    print(f"HANDDIST soft(L) {hd['Left']:.3f} heavy(R) {hd['Right']:.3f}")
    note = f"hand to pumpkin: soft {hd['Left']:.2f} wood {hd['Right']:.2f}"
    paths = []
    for tag, az, el, ortho, tgt in (("front", 0, 0, 12.5, (0, 0, 4.8)), ("side", 90, 0, 12.5, (0, 0, 4.8)), ("back_high", 145, 28, 13.5, (0, 0, 4.9))):
        p = os.path.join(OUT, f"_c_{tag}.png")
        shot(p, cam_at(az, el, tgt=tgt), tgt, ortho, note if tag == "front" else tag, yaw=az, size=(520, 640))
        paths.append(p)
    rv.tile(paths, os.path.join(OUT, "carry_sheet.png"), 3)
    for p in paths:
        os.remove(p)
    return rule_gap


if MODE == "stress":
    stress()
elif MODE == "carry":
    carry()
