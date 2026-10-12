"""Skeleton face rig and expressions (background Blender only, never saves the .blend).

  blender -b --factory-startup --python tools/blender/skeleton/skeleton_face.py

No flesh, no lips: the face is carved construction. Four X_ bones under Head drive it:
- X_Jaw: opens, clenches and skews the lantern jaw (the main expression piece);
- X_Brow: tilts the brow shelf down over the sockets (squint, grit) or up (shock), and rolls it
  (the stubborn one-sided scowl);
- X_Eye_L / X_Eye_R: slide the ember carved-light slits inside the sockets (focus, glance).
The sockets themselves stay on the skull, so the brow lowering over them is the squint.

Renders art/renders/skeleton/face_expressions.png: idle stubborn, attack grit, hit, collapse
surprise and victory, as a face close-up (top) and from an elevated gameplay camera (bottom).
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Quaternion, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import skeleton_rigfit as fit  # noqa: E402

sk, rf, poses = fit.sk, fit.rf, fit.poses
SOCKETS = [(0.42, -0.05, 0.26, 0.17, 12), (0.4, 0.02, 0.28, 0.25, -5)]  # character left (+X), right
EMBER = (0.6, 0.34)  # bigger ember slits than the blockout so they read at gameplay distance


def socket_center(i):
    dx, dz, *_ = SOCKETS[i]
    side = 1 if i == 0 else -1
    return Vector((fit.SKULL_C.x + dx * side, fit.SKULL_C.y - fit.DOME[1] * 0.88, fit.SKULL_C.z + dz))


def add_face_bones(arm):
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm.data.edit_bones
    c = fit.SKULL_C
    brow = eb.new("X_Brow")
    brow.head = Vector((c.x, c.y - 0.25, c.z + 0.1))  # pivot behind the shelf: tilting swings its front edge
    brow.tail = Vector((c.x, c.y - 1.05, c.z + 0.1))
    brow.parent = eb["Head"]
    for i, name in enumerate(("X_Eye_L", "X_Eye_R")):
        b = eb.new(name)
        b.head = socket_center(i) + Vector((0, -0.22, 0))
        b.tail = b.head + Vector((0, -0.25, 0))
        b.parent = eb["Head"]
    for b in ("X_Brow", "X_Eye_L", "X_Eye_R"):
        eb[b].use_deform = True
    bpy.ops.object.mode_set(mode="OBJECT")
    bpy.context.view_layer.update()


def face_parts():
    head, jaw, brow, eye_l, eye_r = (bmesh.new() for _ in range(5))
    sk.rskull(head, fit.SKULL_C, fit.DOME, -6, (1.02, 0.3, 0.24, 5), SOCKETS, (1.0, 0.78), fit.JAW,
              look=(0.03, 0.0), missing=4, jaw_bm=jaw, brow_bm=brow, eye_bms=(eye_l, eye_r), ember=EMBER)
    return [("SS_Skel_Skull", head, "Head"), ("SS_Skel_Jaw", jaw, "X_Jaw"), ("SS_Skel_Brow", brow, "X_Brow"),
            ("SS_Skel_EyeL", eye_l, "X_Eye_L"), ("SS_Skel_EyeR", eye_r, "X_Eye_R")]


# jaw: degrees open; skew: degrees sideways; brow: (pitch deg, + = front edge down / scowl; roll deg,
# + = character-left end down; lift); eyes: (dx, dz) slide of both slits; head: Head direction.
EXPR = {
    "stubborn": dict(jaw=-2, skew=4, brow=(9, 7, -0.02), eyes=(0.02, -0.02), head=(0.0, -0.05, 1.0)),
    "grit": dict(jaw=-4, skew=-3, brow=(16, -3, -0.05), eyes=(0.0, -0.03), head=(0.0, -0.3, 0.95)),
    "hit": dict(jaw=24, skew=12, brow=(-12, 10, 0.05), eyes=(0.06, 0.04), head=((0.3, 0.25, 0.92), 14)),
    "collapse": dict(jaw=34, skew=0, brow=(-20, 0, 0.09), eyes=(0.0, 0.05), head=(0.0, 0.2, 0.98)),
    "victory": dict(jaw=14, skew=-6, brow=(-6, -9, 0.03), eyes=(-0.04, 0.03), head=((-0.15, 0.2, 0.97), -12)),
}
BODY = {"stubborn": "idle", "grit": "throw", "hit": "hit", "collapse": "rattle_brace_open", "victory": "victory"}
fit.S_POSES["rattle_brace_open"] = poses.merge(poses.legs((0.15, -0.6, -0.78), (0, 0.6, -0.8)),
                                               {"__root__": ((0, 0, -0.5), 0), "UpperTorso": (0, -0.3, 0.95),
                                                "LeftUpperArm": (0.6, -0.3, -0.74), "LeftLowerArm": (0.7, -0.5, 0.5),
                                                "RightUpperArm": (-0.6, -0.3, -0.74), "RightLowerArm": (-0.7, -0.5, 0.5)})
fit.S_POSES["victory"] = poses.merge(poses.legs((0.15, -0.1, -0.98), (0, 0.1, -0.99)),
                                     {"UpperTorso": (0, 0.1, 0.99), "RightUpperArm": (-0.45, -0.25, 0.86),
                                      "RightLowerArm": (-0.1, -0.2, 0.97), "RightHand": (0.0, -0.3, 0.95),
                                      "LeftUpperArm": (0.4, -0.2, -0.9), "LeftLowerArm": (0.2, -0.5, -0.84)})


def rot(pb, axis, deg):
    poses.rotate_about(pb, Quaternion(Vector(axis), math.radians(deg)), pb.head.copy())
    bpy.context.view_layer.update()


def apply_expr(arm, name, body=None):
    e = EXPR[name]
    spec = dict(fit.S_POSES[body or BODY[name]])
    if body is None:
        spec["Head"] = e["head"]
    poses.POSES["skel_face_" + name] = spec
    poses.apply("skel_face_" + name, arm)
    pb = arm.pose.bones
    head_m = pb["Head"].matrix.to_3x3()  # rotate face bones about the skull's own axes
    side_ax, up_ax, fwd_ax = head_m @ Vector((1, 0, 0)), head_m @ Vector((0, 0, 1)), head_m @ Vector((0, -1, 0))
    rot(pb["X_Jaw"], side_ax, e["jaw"])  # +: swings the forward-pointing jaw down
    rot(pb["X_Jaw"], up_ax, e["skew"])
    pitch, roll, lift = e["brow"]
    rot(pb["X_Brow"], side_ax, pitch)
    rot(pb["X_Brow"], fwd_ax, roll)
    pb["X_Brow"].matrix = Matrix.Translation(up_ax * lift) @ pb["X_Brow"].matrix
    for b in ("X_Eye_L", "X_Eye_R"):
        pb[b].matrix = Matrix.Translation(side_ax * e["eyes"][0] + up_ax * e["eyes"][1]) @ pb[b].matrix
    bpy.context.view_layer.update()


def main():
    if not bpy.app.background:
        raise SystemExit("background Blender only")
    sk.w3.DETAIL = 0.6
    for b in ("X_Jaw", "X_Brow", "X_Eye_L", "X_Eye_R"):
        if b not in poses.ORDER:
            poses.ORDER.append(b)
    arm = fit.open_rig()
    add_face_bones(arm)
    ref = bpy.data.collections["SS_Reference_DoNotExport"]
    for obj in list(ref.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    skin = [fit.part(n, bm, b) for n, bm, b in face_parts()]
    skin += [fit.part("SS_Skel_Barrel", fit.torso, "UpperTorso"), fit.part("SS_Skel_Pelvis", fit.pelvis, "LowerTorso")]
    for s, side in ((1, "Left"), (-1, "Right")):
        big = s < 0
        skin += [fit.part(f"SS_Skel_{side}UpperArm", fit.upper_arm(s), f"{side}UpperArm"),
                 fit.part(f"SS_Skel_{side}LowerArm", fit.lower_arm(s, 0.4 if big else 0.36), f"{side}LowerArm"),
                 fit.part(f"SS_Skel_{side}Fist", fit.fist(s, (0.72, 0.6, 0.64) if big else (0.62, 0.54, 0.56)), f"{side}Hand"),
                 fit.part(f"SS_Skel_{side}UpperLeg", fit.upper_leg(s), f"{side}UpperLeg"),
                 fit.part(f"SS_Skel_{side}LowerLeg", fit.lower_leg(s), f"{side}LowerLeg"),
                 fit.part(f"SS_Skel_{side}Foot", fit.foot(s), f"{side}Foot")]
    for o in skin:
        fit.rigid(o, arm)
    top, bottom = [], []
    for name in EXPR:
        apply_expr(arm, name)
        skull = arm.pose.bones["Head"]
        c = skull.matrix @ (skull.bone.matrix_local.inverted() @ fit.SKULL_C)
        rf.setup_render(420, 420)
        bpy.context.scene.display.shading.show_cavity = True
        rf.ortho_cam("Cam_Face", c + Vector((1.6, -8, 0.6)), c + Vector((0, 0, -0.45)), 3.6)
        top.append(os.path.join(fit.TILES, f"face_{name}.png"))
        rf.bv_render(top[-1])
        rf.ortho_cam("Cam_Game", Vector((4.5, -11, 11)), Vector((0, 0, 3.4)), 8.0)
        bottom.append(os.path.join(fit.TILES, f"face_{name}_game.png"))
        rf.bv_render(bottom[-1])
        print("EXPR", name)
    fit.contact_sheet(top + bottom, len(EXPR), os.path.join(fit.RENDERS, "face_expressions.png"))


if __name__ == "__main__":
    main()
