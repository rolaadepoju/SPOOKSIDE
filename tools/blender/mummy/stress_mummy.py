"""Mummy rig stress renders (background Blender only, never saves).

  blender -b --factory-startup art/blender/monsters/mummy/default/SS_Mummy_Default.blend \
      --python tools/blender/mummy/stress_mummy.py -- <out_dir>

Writes to <out_dir> (docs/art/mummy/review/rig): the 10 stress poses (front + 3/4) tiled into stress_sheet.png, the real
skinned pumpkin Carry (Hero Pumpkin v2 at the universal carry point, front / 3/4 / side / 3/4-back-high) as
carry_sheet.png, and stress_log.txt (headcloth swing chosen per pose, penetration, carry gaps).
Same Workbench night lighting and TEXTURE colours as the other review renders.
"""

import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "vampire"))
sys.path.insert(0, HERE)
argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
OUT = os.path.abspath(argv[0])
sys.argv = [sys.argv[0], "--", "final"]
import review_vampire as rv  # noqa: E402

import clip_mummy as cm  # noqa: E402
import mummy_poses as mp  # noqa: E402

REPO = rv.REPO
PUMPKIN = os.path.join(REPO, "art", "blender", "objective", "SPK_HeroPumpkin_v2.blend")
CARRY = Vector((0, -1.5, 8.69))
scene = bpy.context.scene
os.makedirs(OUT, exist_ok=True)
LOG = []

STRESS = [
    ("rest", "1 neutral"),
    ("arms_wide", "2 arms wide"),
    ("arms_forward", "3 arms forward"),
    ("elbow_bend", "4 extreme elbow bend"),
    ("knee_bend", "5 extreme knee bend"),
    ("head_turn", "6 head turn + tilt"),
    ("body_twist", "7 body twist"),
    ("carry", "8 pumpkin carry"),
    ("throw_prep", "9 throw-prep"),
    ("tangle_wrap", "10 Tangle Wrap throw"),
]


def pumpkin_obj():
    with bpy.data.libraries.load(PUMPKIN, link=False) as (src, dst):
        dst.objects = list(src.objects)
        dst.materials = list(src.materials)
    objs = [o for o in dst.objects if o is not None]
    root = bpy.data.objects.new("PREVIEW_Pumpkin", None)
    scene.collection.objects.link(root)
    for o in objs:
        scene.collection.objects.link(o)
        o.parent = root
    bpy.context.view_layer.update()
    pts = [o.matrix_world @ v.co for o in objs for v in o.data.vertices]
    mn = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    mx = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    ctr = (mn + mx) / 2
    s = 2.5 / (mx.x - mn.x)
    for o in objs:
        o.location -= ctr
    root.scale = (s, s, s)
    root.location = CARRY
    return root


def show_pumpkin(pump, on):
    for o in [pump] + list(pump.children_recursive):
        o.hide_render = o.hide_viewport = not on


def pumpkin_verts(pump):
    bpy.context.view_layer.update()
    return [o.matrix_world @ v.co for o in pump.children_recursive if o.type == "MESH" for v in o.data.vertices]


def posed_verts(arm):
    dg = bpy.context.evaluated_depsgraph_get()
    out = []
    for o in bpy.data.objects:
        if o.type == "MESH" and o.parent == arm:
            ev = o.evaluated_get(dg)
            me = ev.to_mesh()
            out += [ev.matrix_world @ v.co for v in me.vertices]
            ev.to_mesh_clear()
    return out


def clear_labels():
    for o in [o for o in bpy.data.objects if o.name.startswith("LBL_") and o.name != "LBL_Ground"]:
        bpy.data.objects.remove(o, do_unlink=True)


def shot(path, text, az, zc, ortho, size=(420, 540), height=None):
    clear_labels()
    lb = rv.label(text, 0, z=-1.2, size=0.55)
    lb.rotation_euler = (math.radians(90), 0, math.radians(az))
    a = math.radians(az)
    elev = 0.0 if height is None else height
    rv.camera((math.sin(a) * 60, -math.cos(a) * 60, zc + elev), (0, 0, zc), ortho=ortho)
    rv.setup(size[0], size[1], "night")
    scene.display.shading.color_type = "TEXTURE"
    rv.render(path)


def main():
    rv.require_background()
    s = cm.setup()
    arm = s["arm"]
    arm.animation_data_create()
    arm.animation_data.action = None
    pump = pumpkin_obj()
    show_pumpkin(pump, False)
    rv.ground_strip(9.0)
    paths = {}
    for pose, label in STRESS:
        mp.apply(pose, arm)
        m0 = cm.measure()
        extra, m = cm.fit_cloth(pose) if cm.score(m0) > 0 else ({}, m0)
        mp.apply(pose, arm, extra)
        gap = cm.carry_gap()
        L = extra.get("X_Headcloth_L", ("d", (0, 0, 0)))[1]
        LOG.append(
            f"{pose:13s} headcloth swing rx={L[0]:4d} ry={L[1]:3d}  before: cloth_in n={m0['cloth_in'][0]} max={m0['cloth_in'][1]:.2f} "
            f"solid_in n={m0['solid_in'][0]} max={m0['solid_in'][1]:.2f}  after: cloth_in n={m['cloth_in'][0]} max={m['cloth_in'][1]:.2f} "
            f"solid_in n={m['solid_in'][0]} max={m['solid_in'][1]:.2f}  carry gap {gap:.2f}  min sep to arms {m["sep"]:.2f}  min z {min(c.z for c in cm.eval_coords(s["body"])):.3f}"
        )
        root = arm.pose.bones["HumanoidRootPart"]
        pt = CARRY + (arm.matrix_world @ root.head - arm.matrix_world @ root.bone.head_local)
        paths[pose] = []
        is_carry = pose == "carry"
        if is_carry:
            pump.location = pt
            show_pumpkin(pump, True)
            pv = pumpkin_verts(pump)
            mv = posed_verts(arm)
            pa, ma = np.array([[p.x, p.y, p.z] for p in pv]), np.array([[p.x, p.y, p.z] for p in mv])
            real = min(float(np.min(np.linalg.norm(pa - q, axis=1))) for q in ma[:: max(1, len(ma) // 900)])
            LOG.append(f"CARRY pose: gap to carry point minus 1.25 = {gap:.3f}; nearest skin vertex to a pumpkin vertex = {real:.3f}")
            print(f"CARRYGAP carry {gap:.3f} real {real:.3f}")
        zc = 4.4 if is_carry else 3.6
        ortho = 11.8 if is_carry else 10.4
        for tag, az in (("front", 0), ("34", 32)):
            p = os.path.join(OUT, f"_s_{pose}_{tag}.png")
            txt = f"{label}  (gap {gap:.2f})" if is_carry else label
            shot(p, txt, az, zc, ortho, size=(480, 600))
            paths[pose].append(p)
        if is_carry:
            carry_extra = []
            for tag, az, ze in (("front", 0, 0.0), ("34", 36, 0.0), ("side", 90, 0.0), ("backhigh", 148, 5.5)):
                p = os.path.join(OUT, f"_c_{tag}.png")
                clear_labels()
                lb = rv.label(f"carry {tag}  gap {gap:.2f} (needs >= 0.5)", 0, z=-1.2, size=0.55)
                lb.rotation_euler = (math.radians(90), 0, math.radians(az))
                a = math.radians(az)
                rv.camera((math.sin(a) * 60, -math.cos(a) * 60, 4.6 + ze), (0, 0, 4.6), ortho=11.6)
                rv.setup(480, 600, "night")
                scene.display.shading.color_type = "TEXTURE"
                rv.render(p)
                carry_extra.append(p)
            rv.tile(carry_extra, os.path.join(OUT, "carry_sheet.png"), 4)
            for p in carry_extra:
                os.remove(p)
            show_pumpkin(pump, False)
    order = [paths[p][0] for p, _ in STRESS[:5]] + [paths[p][1] for p, _ in STRESS[:5]]
    order += [paths[p][0] for p, _ in STRESS[5:]] + [paths[p][1] for p, _ in STRESS[5:]]
    rv.tile(order, os.path.join(OUT, "stress_sheet.png"), 5)
    for pp in paths.values():
        for p in pp:
            os.remove(p)
    with open(os.path.join(OUT, "stress_log.txt"), "w", encoding="utf-8") as fh:
        fh.write("\n".join(LOG) + "\n")
    print("\n".join(LOG))


main()
