"""Named test poses for the rigged Mummy (run inside Blender, never saves). Same machinery as
tools/blender/vampire/vampire_poses.py, adapted to the Mummy's proportions.

The Mummy is a 6.4-stud character on the 5.5-stud R15 skeleton, so arm and leg bones rotate about the MESH joints
(MESH_SEG, the same points rig_mummy.py weights against) and the pose carries the resulting bone translation.

Spec per bone, applied parent first:
  arm / leg bone   (x, y, z)             absolute WORLD direction of the mesh segment (Blender: +X left, -Y forward, Z up)
  any bone         ("d", (rx, ry, rz))   delta rotation in degrees about the world axes, pivoting on the joint
  "__root__": ((dx, dy, dz), (rx, ry, rz))   root offset (studs) and rotation (degrees) about the root joint
Conventions: +rx pitches the TOP forward/down, +ry rolls the top toward +X (character left), +rz turns toward the
character's left (the right shoulder comes forward). X_Headcloth_*: +ry swings the tip outward on the left lappet
(use -ry on the right), +rx swings the tip back. X_Tail / X_Tail2: +rx swings the tip back and up, +rz sways.
"""

import math

import bpy
from mathutils import Euler, Matrix, Vector

V = Vector
MESH_SEG = {
    "LeftUpperArm": (V((1.40, 0.0, 3.0)), V((2.27, -0.22, 2.82))),
    "LeftLowerArm": (V((2.27, -0.22, 2.82)), V((2.52, -0.72, 2.42))),
    "LeftHand": (V((2.52, -0.72, 2.42)), V((2.52, -0.95, 1.55))),
    "LeftUpperLeg": (V((0.88, 0.1, 1.75)), V((0.895, 0.05, 1.14))),
    "LeftLowerLeg": (V((0.895, 0.05, 1.14)), V((0.9, -0.05, 0.6))),
    "LeftFoot": (V((0.9, -0.05, 0.6)), V((0.92, -1.2, 0.35))),
}
for _k in list(MESH_SEG):
    _a, _b = MESH_SEG[_k]
    MESH_SEG[_k.replace("Left", "Right")] = (V((-_a.x, _a.y, _a.z)), V((-_b.x, _b.y, _b.z)))
ORDER = [
    "HumanoidRootPart", "LowerTorso", "UpperTorso", "Head", "X_Headcloth_L", "X_Headcloth_R",
    "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand",
    "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot",
    "X_Tail", "X_Tail2",
]
REST = {k: (b - a).normalized() for k, (a, b) in MESH_SEG.items()}


def D(rx=0.0, ry=0.0, rz=0.0):
    return ("d", (rx, ry, rz))


def mir(spec):
    if isinstance(spec, tuple) and spec and spec[0] == "d":
        rx, ry, rz = spec[1]
        return ("d", (rx, -ry, -rz))
    x, y, z = spec
    return (-x, y, z)


def merge(*ds):
    out = {}
    for d in ds:
        out.update(d)
    return out


def arms(ua, la, hand=None, ra=None, rla=None, rhand=None):
    out = {"LeftUpperArm": ua, "LeftLowerArm": la, "RightUpperArm": ra or mir(ua), "RightLowerArm": rla or mir(la)}
    if hand is not None:
        out["LeftHand"] = hand
        out["RightHand"] = rhand or mir(hand)
    return out


def legs(ul, ll, ur=None, lr=None, fl=None, fr=None):
    out = {"LeftUpperLeg": ul, "LeftLowerLeg": ll, "RightUpperLeg": ur or mir(ul), "RightLowerLeg": lr or mir(ll)}
    if fl is not None:
        out["LeftFoot"] = fl
        out["RightFoot"] = fr or mir(fl)
    return out


POSES = {
    "rest": {},
    # 2 arms wide: both arms out and slightly up, elbows straight
    "arms_wide": arms((0.95, 0.05, 0.45), (0.95, 0.05, 0.45), (0.9, 0.0, 0.4)),
    # 3 arms forward: both arms straight ahead, level
    "arms_forward": arms((0.3, -0.95, 0.15), (0.2, -0.97, 0.1), (0.1, -0.98, 0.05)),
    # 4 extreme elbow bend: forearms folded back to the shoulders
    "elbow_bend": arms((0.9, -0.4, 0.0), (-0.75, -0.2, 0.62), (-0.7, -0.25, 0.66)),
    # 5 extreme knee bend: a deep squat, shins folded back
    "knee_bend": merge(
        {"__root__": ((0, -0.15, -0.55), (8, 0, 0))},
        legs((0.02, -0.75, -0.66), (0.0, 0.85, -0.53), fl=(0.0, -1.0, -0.1)),
    ),
    # 6 head turn (+ tilt): the lappets must clear the shoulders
    "head_turn": {"UpperTorso": D(0, 0, 8), "Head": D(10, -14, 50)},
    # 7 body twist: shoulders against hips
    "body_twist": {"LowerTorso": D(0, 0, -10), "UpperTorso": D(0, 0, 36), "Head": D(0, 0, -24)},
    # 8 Carry: both mitten hands raised and in, head tipped back, tail tucked up
    "carry": merge(
        {"UpperTorso": D(-4, 0, 0), "Head": D(-3, 0, 0), "X_Tail": D(-14, 0, 0)},
        arms((0.45, -0.7, 0.55), (0.15, -0.85, 0.5), (0.0, -0.8, 0.6)),
    ),
    # 9 throw-prep (Tangle Wrap wind-up): right arm drawn back and up, torso turned away, weight back
    "throw_prep": merge(
        {"__root__": ((0, 0.12, -0.06), (-6, 0, 0)), "UpperTorso": D(-4, 0, -26), "Head": D(0, 0, 20)},
        arms((0.9, -0.1, -0.35), (0.9, 0.0, -0.4), (0.9, 0.05, -0.4),
             ra=(-0.35, 0.8, 0.5), rla=(-0.55, 0.55, 0.62), rhand=(-0.5, 0.6, 0.62)),
        legs((0.0, 0.45, -0.89), (0.0, 0.1, -0.99), ur=(0.0, -0.1, -0.99), lr=(0.0, 0.1, -0.99)),
        {"X_Tail": D(0, 0, 10)},
    ),
    # 10 the Tangle Wrap throw: right arm whipped forward, torso twisted, weight on the front foot
    "tangle_wrap": merge(
        {"__root__": ((0, -0.35, -0.2), (14, 0, 0)), "LowerTorso": D(0, 0, -6), "UpperTorso": D(8, 0, 34), "Head": D(-6, 0, -26)},
        arms((0.85, 0.4, -0.3), (0.8, 0.5, -0.3), (0.8, 0.5, -0.3),
             ra=(-0.2, -0.95, 0.25), rla=(-0.12, -0.99, 0.1), rhand=(-0.05, -1.0, 0.0)),
        legs((0.0, -0.78, -0.62), (0.0, -0.1, -0.99), ur=(0.0, 0.62, -0.78), lr=(0.0, 0.5, -0.86)),
        {"X_Tail": D(10, 0, -14), "X_Tail2": D(12, 0, 0)},
    ),
}


def rotate_about(pb, q, pivot):
    m = Matrix.Translation(pivot) @ q.to_matrix().to_4x4() @ Matrix.Translation(-pivot)
    pb.matrix = m @ pb.matrix


def apply(name, armature=None, extra=None):
    """Pose the rig. `extra` is a dict of additional bone specs applied after the pose (cloth/tail lag)."""
    arm = armature or next(o for o in bpy.data.objects if o.type == "ARMATURE")
    spec = dict(POSES[name])
    if extra:
        spec.update(extra)
    pose = arm.pose.bones
    for pb in pose:
        pb.matrix_basis = Matrix.Identity(4)
    bpy.context.view_layer.update()
    root = spec.get("__root__")
    if root:
        off, rot = Vector(root[0]), root[1]
        rb = pose["HumanoidRootPart"]
        pivot = rb.head.copy()
        q = Euler([math.radians(a) for a in rot]).to_quaternion()
        rb.matrix = Matrix.Translation(off) @ Matrix.Translation(pivot) @ q.to_matrix().to_4x4() @ Matrix.Translation(-pivot) @ rb.matrix
        bpy.context.view_layer.update()
    for bone in ORDER:
        if bone not in spec or bone not in pose:
            continue
        target = spec[bone]
        pb = pose[bone]
        if isinstance(target, tuple) and target and target[0] == "d":
            q = Euler([math.radians(a) for a in target[1]]).to_quaternion()
            if bone in MESH_SEG:
                m = pb.matrix @ pb.bone.matrix_local.inverted()
                pivot = m @ MESH_SEG[bone][0]
            else:
                pivot = pb.head.copy()
            rotate_about(pb, q, pivot)
        else:
            a, b = MESH_SEG[bone]
            m = pb.matrix @ pb.bone.matrix_local.inverted()
            cur = (m.to_3x3() @ (b - a)).normalized()
            q = cur.rotation_difference(Vector(target).normalized())
            rotate_about(pb, q, m @ a)
        bpy.context.view_layer.update()
