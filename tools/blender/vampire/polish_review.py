"""Vampire polish shelf review renders (background Blender only, never saves).

  blender -b --factory-startup art/blender/monsters/vampire/default/SS_Vampire_Default_Anim.blend \
      --python tools/blender/vampire/polish_review.py -- <mode> <out_dir>

modes:
  shelf   shelf_textured / shelf_textured_studio / head_compare (the Werewolf, Witch, Vampire heads) -> review_final.py
  sil     silhouettes of the five at 64 px (and a x4 nearest copy), Vampire last
  carry   the pumpkin at the carry point (radius 1.25) over rest, idle, carry, run and Bat Burst poses with the
          measured clearance written on each tile
Same Workbench review lighting as review_final.py and the earlier rounds.
"""

import math
import os
import sys

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
MODE, OUT = argv[0], os.path.abspath(argv[1])
sys.argv = [sys.argv[0], "--", "final"]
import review_vampire as rv  # noqa: E402
import review_vampire_r5 as rr5  # noqa: E402
import vampire_poses as vp  # noqa: E402

NAMES = ["Ghost", "Werewolf", "Witch", "Skeleton"]
os.makedirs(OUT, exist_ok=True)
scene = bpy.context.scene


def vamp_root():
    root = bpy.data.objects.new("VAMP_ROOT", None)
    scene.collection.objects.link(root)
    for o in list(bpy.data.objects):
        if o.parent is None and o is not root and not o.name.startswith(("REF_", "LBL_", "ReviewCam")):
            o.parent = root
    return root


def vis(all_roots, shown):
    for r in all_roots:
        for c in [r] + list(r.children_recursive):
            c.hide_render = c.hide_viewport = r not in shown


def lineup():
    vamp = vamp_root()
    refs = {m: rr5.load_ref(m)[0] for m in NAMES}
    order = NAMES + ["Vampire"]
    roots = dict(refs)
    roots["Vampire"] = vamp
    allr = list(roots.values())
    sp = 5.6
    for i, m in enumerate(order):
        roots[m].location = ((i - (len(order) - 1) / 2) * sp, 0, 0)
        roots[m].rotation_euler = (0, 0, 0)
    vis(allr, set(allr))
    return roots, allr, sp * len(order)


def sil():
    roots, allr, width = lineup()
    rv.camera((0, -60, 3.4), (0, 0, 3.4), ortho=width)
    rv.setup(256, 80, "silhouette")
    p = os.path.join(OUT, "silhouettes_64px.png")
    rv.render(p)
    rv.upscale_nearest(p, os.path.join(OUT, "silhouettes_64px_x4.png"), 4)
    # a bigger one for reading shapes
    rv.setup(1800, 560, "silhouette")
    rv.render(os.path.join(OUT, "silhouettes_big.png"))


def measure(arm, meshes, carry_pt):
    dg = bpy.context.evaluated_depsgraph_get()
    best = 1e9
    for o in meshes:
        ev = o.evaluated_get(dg)
        me = ev.to_mesh()
        for v in me.vertices:
            best = min(best, (ev.matrix_world @ v.co - carry_pt).length)
        ev.to_mesh_clear()
    return best - 1.25


def carry():
    import bmesh

    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    meshes = [o for o in bpy.data.objects if o.type == "MESH" and o.parent == arm]
    arm.animation_data_create()
    arm.animation_data.action = None
    mat = rv.flat_mat("M_Pumpkin_Preview", "#E8741C")
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=24, v_segments=14, radius=1.25)
    me = bpy.data.meshes.new("PreviewPumpkin")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mat)
    for poly in me.polygons:
        poly.use_smooth = True
    pump = bpy.data.objects.new("PREVIEW_Pumpkin", me)
    pump.scale = (1.0, 1.0, 0.85)
    scene.collection.objects.link(pump)
    poses = ["rest", "idle_a", "carry_a", "run_contact_l", "run_push_l", "burst_flight"]
    paths = []
    for name in poses:
        vp.apply(name, arm)
        root = arm.pose.bones["HumanoidRootPart"]
        pt = rv.CARRY + (arm.matrix_world @ root.head - arm.matrix_world @ root.bone.head_local)
        pump.location = pt
        bpy.context.view_layer.update()
        gap = measure(arm, meshes, pt)
        for view, az in (("front", 0), ("side", 90)):
            for o in [o for o in bpy.data.objects if o.name.startswith("LBL_")]:
                bpy.data.objects.remove(o, do_unlink=True)
            lb = rv.label(f"{name}  gap {gap:.2f}", 0, z=-0.95, size=0.6)
            if view == "side":
                lb.rotation_euler = (math.radians(90), 0, math.radians(90))
                lb.location = (0, 0, -0.95)
            rv.camera((math.sin(math.radians(az)) * 60, -math.cos(math.radians(az)) * 60, 4.8), (0, 0, 4.8), ortho=11.8)
            rv.setup(480, 560, "night")
            scene.display.shading.color_type = "TEXTURE"
            p = os.path.join(OUT, f"_c_{name}_{view}.png")
            rv.render(p)
            paths.append(p)
        print(f"CARRYGAP {name} {gap:.3f}")
    rv.tile(paths, os.path.join(OUT, "carry_clearance.png"), 4)
    for p in paths:
        os.remove(p)


if MODE == "shelf":
    sys.argv = [sys.argv[0], "--", OUT]
    exec(compile(open(os.path.join(HERE, "review_final.py")).read(), "review_final.py", "exec"))
elif MODE == "sil":
    sil()
elif MODE == "carry":
    carry()
