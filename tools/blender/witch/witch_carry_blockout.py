"""Witch carry-clearance blockout (background Blender only).

  blender -b --factory-startup --python tools/blender/witch/witch_carry_blockout.py

Question: how tall can the Witch's hat be, and must it bend, given the gameplay carry point?
Carry point: Roblox (0, 5.5, -1.5) from the HumanoidRootPart = Blender (0, -1.5, 8.69); clearance
sphere radius 1.75 (pumpkin 1.25 + 0.5 margin, the validator's rule). The carry point follows the
root's translation only, never the visual pose.

Blockout: simple wide-brim hat with a 3-bone cosmetic chain (X_Hat_01..03 on Head, depth 3, rest-pose
safe), bell robe, sleeves, oversized casting hand on RightHand. Rigid per-part binding (blockout only).
Poses: idle, carry (arms up to the pumpkin), throw (release), and each with the hat bent back.
Hat lengths tested: 1.4 / 2.0 / 2.6 studs above the brim.

Outputs: CLEAR lines (gap per hat length x pose), renders art/renders/witch/wc_*.png and
art/blender/monsters/witch/explore/SS_Witch_CarryBlockout.blend.
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Quaternion, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "werewolf"))
sys.path.insert(0, os.path.dirname(HERE))
import poses  # noqa: E402
import render_review as rr  # noqa: E402
import spooky_rig  # noqa: E402

TEMPLATE = os.path.join(spooky_rig.REPO, "art", "blender", "rig", "SS_Rig_Reference.blend")
OUT = os.path.join(spooky_rig.REPO, "art", "blender", "monsters", "witch", "explore", "SS_Witch_CarryBlockout.blend")
RENDERS = os.path.join(spooky_rig.REPO, "art", "renders", "witch")
CARRY = Vector((0, -1.5, 8.69))
CLEAR_R = 1.75
BRIM_Z = 5.3
HAT_LENGTHS = [1.4, 2.0, 2.6]


def ellipsoid(bm, center, radii, segs=16, rings=10):
    geom = bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=1.0)
    for v in geom["verts"]:
        v.co = Vector(center) + Vector((v.co.x * radii[0], v.co.y * radii[1], v.co.z * radii[2]))


def cone(bm, base, tip, r0, r1=0.0, segs=16):
    base, tip = Vector(base), Vector(tip)
    geom = bmesh.ops.create_cone(bm, cap_ends=True, segments=segs, radius1=r0, radius2=r1, depth=(tip - base).length)
    q = Vector((0, 0, 1)).rotation_difference((tip - base).normalized())
    m = Matrix.Translation((base + tip) / 2) @ q.to_matrix().to_4x4()
    for v in geom["verts"]:
        v.co = m @ v.co


def mesh_obj(name, build, color):
    bm = bmesh.new()
    build(bm)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    attr = mesh.attributes.new("paint", "INT", "FACE")
    for p in mesh.polygons:
        p.use_smooth = True
    mesh["blockout_color"] = color
    return obj


def bind_nearest(obj, armature, bones):
    """Rigid: each vertex to the nearest of the given bones' segments."""
    segs = {b: (armature.data.bones[b].head_local, armature.data.bones[b].tail_local) for b in bones}
    groups = {b: obj.vertex_groups.new(name=b) for b in bones}
    for v in obj.data.vertices:
        best, bd = None, 1e9
        for b, (h, t) in segs.items():
            ax = t - h
            u = 0.0 if ax.length_squared == 0 else max(0.0, min(1.0, (v.co - h).dot(ax) / ax.length_squared))
            d = (v.co - (h + ax * u)).length
            if d < bd:
                best, bd = b, d
        groups[best].add([v.index], 1.0, "REPLACE")
    obj.parent = armature
    obj.modifiers.new("Armature", "ARMATURE").object = armature


def setup_rig(hat_len):
    bpy.ops.wm.open_mainfile(filepath=TEMPLATE)
    ref = bpy.data.collections.get("SS_Reference_DoNotExport")
    if ref:
        for obj in list(ref.objects):
            bpy.data.objects.remove(obj, do_unlink=True)
        bpy.data.collections.remove(ref)
    arm = bpy.data.objects["SS_Rig"]
    arm.name = "SS_Witch_Blockout_Rig"
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    step = hat_len / 3
    prev = arm.data.edit_bones["Head"]
    for i in range(3):
        b = arm.data.edit_bones.new(f"X_Hat_0{i + 1}")
        b.head = (0, 0.05, BRIM_Z + step * i)
        b.tail = (0, 0.05, BRIM_Z + step * (i + 1))
        b.parent = prev
        b.use_connect = i > 0
        prev = b
    bpy.ops.object.mode_set(mode="OBJECT")
    return arm


def build_witch(arm, hat_len):
    body = mesh_obj("SS_Witch_Body", lambda bm: (
        cone(bm, (0, 0.05, 0.05), (0, 0.05, 2.6), 1.45, 0.62, segs=20),  # bell robe
        ellipsoid(bm, (0, 0.05, 3.35), (0.78, 0.55, 0.85)),  # torso
        ellipsoid(bm, (0, -0.05, 4.75), (0.58, 0.55, 0.6)),  # head
        cone(bm, (0, -0.5, 4.7), (0, -1.15, 4.45), 0.16, 0.03, segs=8),  # crooked nose
    ), (0.18, 0.12, 0.25))
    bind_nearest(body, arm, ["LowerTorso", "UpperTorso", "Head", "LeftUpperLeg", "RightUpperLeg"])
    arms = mesh_obj("SS_Witch_Arms", lambda bm: [
        (cone(bm, (0.97 * s, 0.0, 4.0), (1.47 * s, 0.0, 3.25), 0.28, 0.32, segs=10),
         cone(bm, (1.47 * s, 0.0, 3.25), (1.47 * s, 0.0, 2.6), 0.3, 0.42, segs=10),  # bell sleeve
         ellipsoid(bm, (1.47 * s, -0.05, 2.25), (0.45, 0.4, 0.5) if s < 0 else (0.22, 0.2, 0.28)))  # casting hand (right)
        for s in (1, -1)], (0.18, 0.12, 0.25))
    bind_nearest(arms, arm, ["LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand"])
    hat = mesh_obj("SS_Witch_Hat", lambda bm: (
        cone(bm, (0, 0.05, BRIM_Z - 0.05), (0, 0.05, BRIM_Z + 0.05), 1.25, 1.2, segs=24),  # brim
        cone(bm, (0, 0.05, BRIM_Z), (0, 0.05, BRIM_Z + hat_len), 0.6, 0.02, segs=16),  # crown
    ), (0.1, 0.07, 0.14))
    bind_nearest(hat, arm, ["Head", "X_Hat_01", "X_Hat_02", "X_Hat_03"])
    # brim belongs to Head (rigid with the head), crown splits along the chain
    for v in hat.data.vertices:
        if v.co.z < BRIM_Z + 0.06:  # whole brim (incl. cap centres) + crown base ring ride the head
            for g in hat.vertex_groups:
                g.remove([v.index])
            hat.vertex_groups["Head"].add([v.index], 1.0, "REPLACE")
    return [body, arms, hat]


POSES = {
    "idle": poses.arms((0.3, -0.15, -0.94), (0.15, -0.5, -0.85)),
    "carry": poses.merge({"Head": (0, 0.25, 0.97), "UpperTorso": (0, 0.08, 0.997)},
                         poses.arms((0.35, -0.3, 0.89), (0.05, -0.45, 0.89))),
    "throw": poses.merge({"UpperTorso": (0, -0.3, 0.95), "Head": (0, -0.3, 0.95)},
                         poses.arms((0.4, 0.3, -0.87), (0.3, 0.1, -0.95), upper_r=(-0.15, -0.8, 0.58), lower_r=(-0.1, -0.95, 0.3))),
}
HAT_BEND = {"X_Hat_01": (0, 0.45, 0.89), "X_Hat_02": (0.15, 0.9, 0.42), "X_Hat_03": (0.35, 0.85, -0.4)}


def apply(arm, name, bend):
    spec = dict(POSES[name])
    if bend:
        spec.update(HAT_BEND)
    key = f"witch_{name}_{int(bend)}"
    poses.POSES[key] = spec
    poses.apply(key, arm)


def gap(objs, arm):
    root = arm.pose.bones["HumanoidRootPart"]
    carry = CARRY + (arm.matrix_world @ root.head - arm.matrix_world @ root.bone.head_local)
    dg = bpy.context.evaluated_depsgraph_get()
    best, who = 1e9, None
    for o in objs:
        ev = o.evaluated_get(dg)
        m = ev.to_mesh()
        for v in m.vertices:
            d = (ev.matrix_world @ v.co - carry).length
            if d < best:
                best, who = d, o.name
        ev.to_mesh_clear()
    return best - CLEAR_R, who, carry


def color_preview(objs):
    for o in objs:
        col = o.data.color_attributes.new("preview", "FLOAT_COLOR", "CORNER")
        c = o.data["blockout_color"]
        for d in col.data:
            d.color = (*c, 1)
        o.data.color_attributes.active_color = col


def main():
    if not bpy.app.background:
        raise SystemExit("background Blender only")
    poses.ORDER.extend(["X_Hat_01", "X_Hat_02", "X_Hat_03"])
    os.makedirs(RENDERS, exist_ok=True)
    rr.RENDERS = RENDERS
    results = []
    for hat_len in HAT_LENGTHS:
        arm = setup_rig(hat_len)
        objs = build_witch(arm, hat_len)
        color_preview(objs)
        for name in POSES:
            for bend in (False, True):
                apply(arm, name, bend)
                g, who, carry = gap(objs, arm)
                results.append((hat_len, name, bend, g, who))
                print(f"CLEAR hat={hat_len:.1f} pose={name:6s} bend={int(bend)} gap={g:5.2f} {'OK' if g >= 0 else 'COLLIDE'} nearest={who}")
                if hat_len == HAT_LENGTHS[-1] and name in ("idle", "carry") or (hat_len == 2.0 and name == "carry"):
                    pumpkin = mesh_obj("Pumpkin", lambda bm: ellipsoid(bm, carry, (1.25, 1.25, 1.06)), (0.9, 0.32, 0.03))
                    zone = mesh_obj("ClearZone", lambda bm: ellipsoid(bm, carry, (CLEAR_R,) * 3, segs=24, rings=14), (0.9, 0.2, 0.2))
                    color_preview([pumpkin, zone])
                    zone.display_type = "WIRE"
                    zone.hide_render = True
                    rr.setup(800, 1000, "studio")
                    rr.camera((11, -3, 6.5), (0, -0.6, 5.6), lens=45)
                    rr.render(os.path.join(RENDERS, f"wc_hat{int(hat_len * 10)}_{name}_bend{int(bend)}.png"))
                    for o in (pumpkin, zone):
                        bpy.data.objects.remove(o, do_unlink=True)
        if hat_len == 2.0:
            os.makedirs(os.path.dirname(OUT), exist_ok=True)
            for pb in arm.pose.bones:
                pb.matrix_basis = Matrix.Identity(4)
            bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True)
            print("SAVED", OUT)


# ---- locked default: crooked hat (bent back at rest, curl tip), 2026-10-10 ----------------------
# The crown is modelled along a bent path, and X_Hat_01..03 follow that path, so the rest pose is
# already crooked. "Secondary" swings each hat bone forward (toward the pumpkin) by WOBBLE degrees,
# the worst case for the planned secondary wobble. No squash (locked decision).
WOBBLE = 10.0


def crooked_path(hat_len):
    """Brim -> three crown segments along the HAT_BEND directions (back, then over, then down-back)
    -> a short hooked curl at the tip."""
    step = hat_len / 3
    points = [Vector((0, 0.05, BRIM_Z))]
    for bone in ("X_Hat_01", "X_Hat_02", "X_Hat_03"):
        points.append(points[-1] + Vector(HAT_BEND[bone]).normalized() * step)
    points.append(points[-1] + Vector((0.05, -0.12, -0.14)) * (hat_len / 2.6))  # curl hooks under
    return points


def setup_crooked_rig(hat_len):
    arm = setup_rig(hat_len)
    path = crooked_path(hat_len)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    for i, (a, b) in enumerate(((path[0], path[1]), (path[1], path[2]), (path[2], path[4]))):  # tip bone spans the curl
        bone = arm.data.edit_bones[f"X_Hat_0{i + 1}"]
        bone.use_connect = False
        bone.head, bone.tail = a, b
    bpy.ops.object.mode_set(mode="OBJECT")
    return arm


def build_crooked(arm, hat_len):
    objs = build_witch(arm, hat_len)
    straight = objs.pop()
    bpy.data.objects.remove(straight, do_unlink=True)
    path = crooked_path(hat_len)
    radii = [0.6, 0.4, 0.22, 0.1, 0.05]

    def crown(bm):
        cone(bm, (0, 0.05, BRIM_Z - 0.05), (0, 0.05, BRIM_Z + 0.05), 1.25, 1.2, segs=24)  # brim
        for (a, b), (ra, rb) in zip(zip(path, path[1:]), zip(radii, radii[1:])):
            cone(bm, a, b, ra, rb, segs=14)
            ellipsoid(bm, b, (rb,) * 3, segs=10, rings=6)  # round joints, no cracks
    hat = mesh_obj("SS_Witch_Hat", crown, (0.1, 0.07, 0.14))
    bind_nearest(hat, arm, ["Head", "X_Hat_01", "X_Hat_02", "X_Hat_03"])
    for v in hat.data.vertices:
        if v.co.z < BRIM_Z + 0.06:
            for g in hat.vertex_groups:
                g.remove([v.index])
            hat.vertex_groups["Head"].add([v.index], 1.0, "REPLACE")
    return objs + [hat]


def apply_crooked(arm, name, secondary):
    key = f"witch_{name}_crooked"
    poses.POSES[key] = dict(POSES[name])
    poses.apply(key, arm)
    if secondary:
        for bone in ("X_Hat_01", "X_Hat_02", "X_Hat_03"):
            pb = arm.pose.bones[bone]
            poses.rotate_about(pb, Quaternion(Vector((1, 0, 0)), math.radians(WOBBLE)), pb.head.copy())
            bpy.context.view_layer.update()


def crooked_main():
    for hat_len in (2.0, 2.6):
        arm = setup_crooked_rig(hat_len)
        objs = build_crooked(arm, hat_len)
        color_preview(objs)
        for name in POSES:
            for secondary in (False, True):
                apply_crooked(arm, name, secondary)
                g, who, carry = gap(objs, arm)
                print(f"CROOKED hat={hat_len:.1f} pose={name:6s} secondary={int(secondary)} gap={g:5.2f} {'OK' if g >= 0 else 'COLLIDE'} nearest={who}")
                if hat_len == 2.6 and secondary:
                    pumpkin = mesh_obj("Pumpkin", lambda bm: ellipsoid(bm, carry, (1.25, 1.25, 1.06)), (0.9, 0.32, 0.03))
                    color_preview([pumpkin])
                    rr.setup(800, 1000, "studio")
                    rr.camera((11, -3, 6.5), (0, -0.6, 5.6), lens=45)
                    rr.render(os.path.join(RENDERS, f"wc2_crooked{int(hat_len * 10)}_{name}_secondary.png"))
                    bpy.data.objects.remove(pumpkin, do_unlink=True)


if "--crooked" in sys.argv:
    if not bpy.app.background:
        raise SystemExit("background Blender only")
    poses.ORDER.extend(["X_Hat_01", "X_Hat_02", "X_Hat_03"])
    os.makedirs(RENDERS, exist_ok=True)
    rr.RENDERS = RENDERS
    crooked_main()
else:
    main()
