"""Named stress poses for the rigged Patchwork (run inside Blender, never saves).

Same engine as tools/blender/vampire/vampire_poses.py. The Patchwork is a squat 6.6-stud heavy on the 5.5-stud R15
skeleton, so arm and leg bones rotate about the MESH joints (MESH_SEG), the torso and head about MESH_PIV.

Spec per bone, applied parent first:
  arm / leg bone  (x, y, z)             absolute WORLD direction of the mesh segment (Blender: +X left, -Y forward, Z up)
  any bone        ("d", (rx, ry, rz))   delta rotation in degrees about the world axes, pivoting on the joint
  "__root__": ((dx, dy, dz), (rx, ry, rz))   root offset (studs) and rotation (degrees) about the root joint
Conventions: +rx pitches DOWN/forward, +ry rolls the top toward +X (character left), +rz turns toward the character's
back-left (CCW seen from above). The Left arm (+X) is the soft stuffed one, the Right arm (-X) the heavy wooden one.
"""

import math

import bpy
from mathutils import Euler, Matrix, Vector

V = Vector
MESH_SEG = {
    "LeftUpperArm": (V((1.9, 0.0, 3.3)), V((2.35, -0.15, 2.15))),
    "LeftLowerArm": (V((2.35, -0.15, 2.15)), V((2.48, -0.35, 1.2))),
    "LeftHand": (V((2.48, -0.35, 1.2)), V((2.5, -0.42, 0.2))),
    "RightUpperArm": (V((-1.9, 0.0, 3.0)), V((-2.12, -0.07, 2.0))),
    "RightLowerArm": (V((-2.12, -0.07, 2.0)), V((-2.3, -0.2, 0.92))),
    "RightHand": (V((-2.3, -0.2, 0.92)), V((-2.4, -0.3, 0.1))),
    "LeftUpperLeg": (V((0.78, 0.02, 1.45)), V((0.78, 0.02, 0.92))),
    "LeftLowerLeg": (V((0.78, 0.02, 0.92)), V((0.78, -0.05, 0.5))),
    "LeftFoot": (V((0.78, -0.05, 0.5)), V((0.78, -0.7, 0.25))),
    "RightUpperLeg": (V((-0.78, 0.02, 1.45)), V((-0.78, 0.02, 0.92))),
    "RightLowerLeg": (V((-0.78, 0.02, 0.92)), V((-0.78, -0.05, 0.5))),
    "RightFoot": (V((-0.78, -0.05, 0.5)), V((-0.78, -0.7, 0.25))),
}
# pivots of the non-limb bones (mesh joints): the crooked seam waist, the neck, the hips
MESH_PIV = {"LowerTorso": V((0.0, 0.0, 1.9)), "UpperTorso": V((0.0, 0.0, 2.15)), "Head": V((0.15, -0.1, 3.7))}
ORDER = [
    "HumanoidRootPart", "LowerTorso", "UpperTorso", "Head", "X_Curl",
    "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand",
    "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot",
]  # fmt: skip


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


def legs(ul, ll, fl=None, ur=None, lr=None, fr=None):
    out = {"LeftUpperLeg": ul, "LeftLowerLeg": ll, "RightUpperLeg": ur or mir(ul), "RightLowerLeg": lr or mir(ll)}
    if fl is not None:
        out["LeftFoot"] = fl
        out["RightFoot"] = fr or mir(fl)
    return out


FLAT = (0.0, -0.93, -0.36)  # the clog's rest direction: keep the feet flat while the shins fold

POSES = {
    "rest": {},
    "stress_arms_wide": arms((1.0, 0.0, 0.12), (1.0, 0.0, 0.0), (1.0, 0.0, -0.1)),
    "stress_arms_forward": arms((0.1, -1.0, 0.12), (0.1, -1.0, 0.05), (0.1, -1.0, -0.05)),
    "stress_elbow": arms((0.08, -1.0, -0.05), (0.2, 0.55, 0.8), (0.2, 0.62, 0.75)),
    "stress_knee": merge(
        {"__root__": ((0, 0, -0.42), (0, 0, 0)), "UpperTorso": D(8)},
        legs((0.03, -0.9, -0.43), (0.0, 0.62, -0.78), FLAT),
    ),
    "stress_headturn": {"Head": D(10, -8, 62), "UpperTorso": D(0, 0, 14), "X_Curl": D(0, 12, 0)},
    "stress_twist": {"LowerTorso": D(0, 0, 14), "UpperTorso": D(0, 0, 28), "Head": D(0, 0, -26)},
    # the universal carry: both arms up toward the pumpkin at the carry point, head tipped back, hands under it
    "carry": merge(
        {"UpperTorso": D(-4), "Head": D(-6), "__shift__": {"LeftUpperArm": (0.0, -0.4, 1.65), "RightUpperArm": (0.0, -0.4, 2.1)}},
        arms((-0.3, -0.25, 0.92), (-0.45, -0.25, 0.86), (-0.6, -0.3, 0.74),
             ra=(0.3, -0.25, 0.92), rla=(0.45, -0.25, 0.86), rhand=(0.6, -0.3, 0.74)),
    ),
    # throw-prep: the load is hauled back over the head, chest out, knees sprung
    "throw_prep": merge(
        {"__root__": ((0, 0, -0.18), (0, 0, 0)), "UpperTorso": D(-16), "Head": D(-8)},
        arms((-0.2, 0.42, 0.88), (-0.18, 0.4, 0.9), (-0.16, 0.4, 0.9),
             ra=(0.24, 0.4, 0.88), rla=(0.2, 0.4, 0.9), rhand=(0.18, 0.4, 0.9)),
        legs((0.02, -0.55, -0.83), (0.0, 0.35, -0.94), FLAT),
    ),
    # Static Slam windup: the heavy wooden arm cocked high behind the head, torso twisted into it, knees bent,
    # the soft arm dragged out and forward for balance
    "static_slam_windup": merge(
        {"__root__": ((0, 0, -0.3), (0, 0, 0)), "LowerTorso": D(0, 0, 8), "UpperTorso": D(-10, 0, -34), "Head": D(6, 0, 30)},
        {"LeftUpperArm": (0.62, -0.7, -0.35), "LeftLowerArm": (0.55, -0.55, -0.65), "LeftHand": (0.5, -0.5, -0.75),
         "RightUpperArm": (-0.28, 0.42, 0.86), "RightLowerArm": (-0.22, 0.6, 0.77), "RightHand": (-0.18, 0.62, 0.76)},
        legs((0.12, -0.78, -0.62), (0.0, 0.55, -0.83), FLAT, ur=(-0.18, -0.6, -0.78), lr=(0.0, 0.5, -0.87), fr=FLAT),
    ),
}  # fmt: skip


def rotate_about(pb, q, pivot):
    m = Matrix.Translation(pivot) @ q.to_matrix().to_4x4() @ Matrix.Translation(-pivot)
    pb.matrix = m @ pb.matrix


def apply(name, armature=None):
    arm = armature or next(o for o in bpy.data.objects if o.type == "ARMATURE")
    spec = POSES[name]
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
        sh = spec.get("__shift__", {}).get(bone)
        if sh:
            pb.matrix = Matrix.Translation(Vector(sh)) @ pb.matrix
            bpy.context.view_layer.update()
        m = pb.matrix @ pb.bone.matrix_local.inverted()
        if isinstance(target, tuple) and target and target[0] == "d":
            q = Euler([math.radians(a) for a in target[1]]).to_quaternion()
            if bone in MESH_SEG:
                pivot = m @ MESH_SEG[bone][0]
            elif bone in MESH_PIV:
                pivot = m @ MESH_PIV[bone]
            else:
                pivot = pb.head.copy()
            rotate_about(pb, q, pivot)
        else:
            a, b = MESH_SEG[bone]
            cur = (m.to_3x3() @ (b - a)).normalized()
            q = cur.rotation_difference(Vector(target).normalized())
            rotate_about(pb, q, m @ a)
        bpy.context.view_layer.update()
