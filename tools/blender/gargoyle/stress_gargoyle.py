"""Gargoyle rig stress renders (background Blender only, never saves).

  blender -b --factory-startup art/blender/monsters/gargoyle/default/SS_Gargoyle_Default.blend \
      --python tools/blender/gargoyle/stress_gargoyle.py -- <mode> <out_dir>

modes: stress (10 poses tiled to stress_sheet.png), carry (real Hero Pumpkin at the universal carry point, front +
3/4-back-high, gap printed, carry_sheet.png), wings (back views of the wing poses, wings_sheet.png), gap (prints the
carry gap for every pose). Workbench with the baked textures.
"""

import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import gargoyle_poses as gp  # noqa: E402
import rigview as rv  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1 :]
MODE, OUT = argv[0], os.path.abspath(argv[1])
os.makedirs(OUT, exist_ok=True)
scene = bpy.context.scene
arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
meshes = [o for o in bpy.data.objects if o.type == "MESH" and o.parent == arm]
CARRY = Vector((0, -1.5, 8.69))
RADIUS = 1.25
PUMPKIN = os.path.join(gp.__file__, "..", "..", "..", "..", "art", "blender", "objective", "SPK_HeroPumpkin_v2.blend")
PUMPKIN = os.path.abspath(os.path.join(HERE, "..", "..", "..", "art", "blender", "objective", "SPK_HeroPumpkin_v2.blend"))
STRESS = [
    ("rest", "1 neutral"), ("stress_arms_wide", "2 arms wide"), ("stress_arms_forward", "3 arms forward"),
    ("stress_elbow_bend", "4 extreme elbow"), ("stress_knee_bend", "5 extreme knee"), ("stress_headturn", "6 head turn"),
    ("stress_twist", "7 body twist"), ("carry", "8 pumpkin carry"), ("throw_prep", "9 throw prep"),
    ("stone_drop", "10 stone drop crouch"),
]


def pumpkin():
    with bpy.data.libraries.load(PUMPKIN, link=False) as (src, dst):
        dst.objects = list(src.objects)
        dst.materials = list(src.materials)
    objs = [o for o in dst.objects if o is not None]
    for o in objs:
        scene.collection.objects.link(o)
    body = next(o for o in objs if o.name.endswith("_Body"))
    vs = [body.matrix_world @ v.co for v in body.data.vertices]
    lo = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
    hi = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
    k = RADIUS / ((hi.x - lo.x) / 2)
    centre = (lo + hi) / 2
    root = bpy.data.objects.new("PUMPKIN_ROOT", None)
    scene.collection.objects.link(root)
    root.scale = (k, k, k)
    for o in objs:
        w = o.matrix_world.copy()
        o.parent = root
        o.matrix_parent_inverse = Matrix.Identity(4)
        o.matrix_basis = Matrix.Translation(-centre) @ w
    return root, objs


proot, pobjs = pumpkin()


def show_pumpkin(on):
    for o in pobjs + [proot]:
        o.hide_render = o.hide_viewport = not on


def carry_point():
    rb = arm.pose.bones["HumanoidRootPart"]
    return CARRY + (arm.matrix_world @ rb.head - arm.matrix_world @ rb.bone.head_local)


def gap():
    pt = carry_point()
    dg = bpy.context.evaluated_depsgraph_get()
    best = 1e9
    for o in meshes:
        ev = o.evaluated_get(dg)
        me = ev.to_mesh()
        for v in me.vertices:
            best = min(best, (ev.matrix_world @ v.co - pt).length)
        ev.to_mesh_clear()
    return best - RADIUS


def hand_gaps():
    pt = carry_point()
    ev = meshes[0].evaluated_get(bpy.context.evaluated_depsgraph_get())
    me = ev.to_mesh()
    out = {}
    for side, gname in (("L", "LeftHand"), ("R", "RightHand")):
        gi = meshes[0].vertex_groups[gname].index
        out[side] = min(
            (ev.matrix_world @ me.vertices[v.index].co - pt).length - RADIUS
            for v in meshes[0].data.vertices
            if any(g.group == gi and g.weight > 0.5 for g in v.groups)
        )
    ev.to_mesh_clear()
    return out


def cam(az, el_z, ortho=10.5, tz=3.3, dist=40, elev=0.0):
    a = math.radians(az)
    e = math.radians(elev)
    d = Vector((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e))) * dist
    rv.camera(Vector((0, 0, tz)) + d, (0, 0, tz), ortho=ortho)


def label(text, az=0):
    for o in [o for o in bpy.data.objects if o.name.startswith("LBL_")]:
        bpy.data.objects.remove(o, do_unlink=True)
    cu = bpy.data.curves.new("LBL", "FONT")
    cu.body = text
    cu.size = 0.55
    cu.align_x = "CENTER"
    ob = bpy.data.objects.new("LBL_t", cu)
    scene.collection.objects.link(ob)
    ob.rotation_euler = (math.radians(90), 0, math.radians(az))
    ob.location = (0, 0, -1.0)
    return ob


def shoot(name, pose, az, tag, ortho=10.5, tz=3.3, elev=0.0, text=None, pump=False, tx=0.0, ty=0.0, size=640):
    gp.apply(pose, arm)
    show_pumpkin(pump)
    g = None
    if pump:
        proot.location = carry_point()
        bpy.context.view_layer.update()
        g = gap()
    hg = hand_gaps() if pump else None
    label((text or name) + ("" if g is None else f"  hand gap L {hg['L']:.2f} R {hg['R']:.2f}"), az)
    if hg:
        print(f"HANDGAP {name} L {hg['L']:.3f} R {hg['R']:.3f} nearest-any {g:.3f}")
    cam(az, 0, ortho, tz, elev=elev)
    if tx or ty:
        c = scene.camera
        c.location.x += tx
        c.location.y += ty
    rv.setup(size, size, "texture")
    p = os.path.join(OUT, f"_{tag}_{name}_{az}.png")
    rv.render(p)
    return p, g


paths = []
if MODE == "stress":
    for pose, title in STRESS:
        big = pose in ("carry", "throw_prep")
        p, _ = shoot(pose, pose, 28, "s", ortho=13.0 if big else 11.0, tz=4.2 if big else 3.2, text=title, pump=big)
        paths.append(p)
    rv.tile(paths, os.path.join(OUT, "stress_sheet.png"), 5)
    paths2 = []
    for pose, title in (("stress_elbow_bend", "4 elbow, side"), ("stress_knee_bend", "5 knee, side"), ("stone_drop", "10 stone drop, side"), ("stress_arms_forward", "3 arms fwd, side"), ("stress_twist", "7 twist, back")):
        p, _ = shoot(pose, pose, 180 if "twist" in pose else 90, "s2", ortho=11.0, tz=3.2, text=title)
        paths2.append(p)
    rv.tile(paths2, os.path.join(OUT, "stress_sheet_side.png"), 5)
    paths += paths2
elif MODE == "carry":
    for pose, title in (("rest", "rest"), ("carry", "carry"), ("throw_prep", "throw prep")):
        for az, elev in ((0, 0.0), (215, 28.0)):
            p, g = shoot(pose, pose, az, "c", ortho=12.5, tz=4.4, elev=elev, text=title, pump=True)
            paths.append(p)
        print(f"CARRYGAP {pose} {g:.3f}")
    rv.tile(paths, os.path.join(OUT, "carry_sheet.png"), 2)
elif MODE == "wings":
    for pose, title in (("rest", "wings rest"), ("wings_tight", "wings tight"), ("wings_half", "wings half open"), ("stone_drop", "stone drop, half open")):
        p, _ = shoot(pose, pose, 180, "w", ortho=10.5, tz=3.3, elev=14.0, text=title)
        paths.append(p)
        p, _ = shoot(pose, pose, 120, "w", ortho=10.5, tz=3.3, elev=14.0, text=title)
        paths.append(p)
    rv.tile(paths, os.path.join(OUT, "wings_sheet.png"), 4)
elif MODE == "gap":
    for pose in gp.POSES:
        gp.apply(pose, arm)
        proot.location = carry_point()
        bpy.context.view_layer.update()
        print(f"GAP {pose:22s} {gap():.3f}")
for p in paths:
    os.remove(p)

if MODE == "zoom":
    Z = [
        ("shoulder wide", "stress_arms_wide", 20, 0, 3.3, 5.0, 1.8), ("shoulder fwd", "stress_arms_forward", 40, 0, 3.3, 5.0, 1.8),
        ("shoulder carry", "carry", 25, 0, 4.2, 6.0, 1.8), ("elbow", "stress_elbow_bend", 50, 0, 3.0, 5.0, 2.0),
        ("hand ground", "rest", 20, 0, 1.0, 3.5, 2.2), ("knee", "stress_knee_bend", 90, 0, 1.3, 4.5, 0.0),
        ("drop side", "stone_drop", 90, 0, 1.8, 6.0, 0.0), ("drop front", "stone_drop", 25, 0, 1.8, 6.0, 0.0),
        ("neck head turn", "stress_headturn", 20, 0, 3.8, 5.0, 0.0), ("wing root half", "wings_half", 160, 0, 4.4, 5.0, 0.0),
        ("wing fold tight", "wings_tight", 150, 0, 4.4, 6.0, 0.0), ("drop back", "stone_drop", 160, 0, 3.0, 8.0, 0.0),
    ]
    for t, pose, az, elev, tz, ortho, tx in Z:
        p, _ = shoot(t, pose, az, "z", ortho=ortho, tz=tz, elev=elev, text=t, tx=0.0, size=640)
        paths.append(p)
    rv.tile(paths, os.path.join(OUT, "zoom_sheet.png"), 4)
    for p in paths:
        os.remove(p)
