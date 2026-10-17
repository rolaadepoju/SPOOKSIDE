"""Named TEST poses for the rigged Scarecrow (run inside Blender, never saves). Not animation production.

Same idea as tools/blender/vampire/vampire_poses.py. The Scarecrow is a lanky 6.96-stud pole figure on the 5.5-stud R15
contract skeleton, so the mesh joints (rig_scarecrow.MESH_SEG) sit away from the contract bone heads. Arm and leg bones
therefore rotate about the MESH joints, and the torso / head bones about the mesh waist and neck (PIVOT).

Spec per bone, applied parent first:
  arm / leg bone   (x, y, z)             absolute WORLD direction of the mesh segment (Blender: +X left, -Y forward, Z up)
  any bone         ("d", (rx, ry, rz))   delta rotation in degrees about the world axes, pivoting on the joint
  "__root__": ((dx, dy, dz), (rx, ry, rz))   root offset (studs) and rotation (degrees) about the root joint
  "__ik_L__" / "__ik_R__": (target, pole, hand_len_scale)   2-bone reach: the straw tip goes to `target` (world), the
                                         elbow bends toward `pole`; replaces the UpperArm / LowerArm / Hand specs
Conventions: +rx pitches DOWN/forward, +ry rolls the top toward +X (character left), +rz turns toward the character's
back-left (CCW seen from above).
"""

import math
import os
import sys

import bpy
from mathutils import Euler, Matrix, Quaternion, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
V = Vector
# mesh joints (rest pose): (joint, far end) per bone. Hands end at the straw bundle tips.
MESH_SEG = {
    "LeftUpperArm": (V((0.72, 0.1, 4.42)), V((1.74, 0.05, 3.8))),
    "LeftLowerArm": (V((1.74, 0.05, 3.8)), V((1.52, -0.4, 2.34))),
    "LeftHand": (V((1.52, -0.4, 2.34)), V((1.46, -0.68, 1.5))),
    "RightUpperArm": (V((-0.7, 0.08, 4.3)), V((-1.64, 0.0, 3.62))),
    "RightLowerArm": (V((-1.64, 0.0, 3.62)), V((-1.3, -0.5, 2.16))),
    "RightHand": (V((-1.3, -0.5, 2.16)), V((-1.25, -0.8, 1.4))),
    "LeftUpperLeg": (V((0.4, 0.05, 2.45)), V((0.36, -0.08, 1.38))),
    "LeftLowerLeg": (V((0.36, -0.08, 1.38)), V((0.44, 0.0, 0.55))),
    "LeftFoot": (V((0.44, 0.0, 0.55)), V((0.44, -0.6, 0.25))),
    "RightUpperLeg": (V((-0.4, 0.05, 2.45)), V((-0.5, -0.38, 1.36))),
    "RightLowerLeg": (V((-0.5, -0.38, 1.36)), V((-0.46, -0.02, 0.55))),
    "RightFoot": (V((-0.46, -0.02, 0.55)), V((-0.46, -0.62, 0.25))),
}
# pivots for the bones that are not limb segments (mesh waist, mesh neck, crow perch)
PIVOT = {
    "UpperTorso": V((0.1, 0.0, 3.15)),
    "LowerTorso": V((0.1, 0.0, 2.5)),
    "Head": V((0.0, -0.05, 4.62)),
    "X_Crow": V((2.0, 0.12, 4.62)),
}
ORDER = [
    "HumanoidRootPart", "LowerTorso", "UpperTorso", "Head", "X_Crow",
    "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand",
    "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot",
]
REST = {k: (b - a).normalized() for k, (a, b) in MESH_SEG.items()}
ARM_LEN = {s: (MESH_SEG[s + "UpperArm"][1] - MESH_SEG[s + "UpperArm"][0]).length for s in ("Left", "Right")}
FORE_LEN = {s: (MESH_SEG[s + "LowerArm"][1] - MESH_SEG[s + "LowerArm"][0]).length for s in ("Left", "Right")}
HAND_LEN = {s: (MESH_SEG[s + "Hand"][1] - MESH_SEG[s + "Hand"][0]).length for s in ("Left", "Right")}


def D(rx=0.0, ry=0.0, rz=0.0):
    return ("d", (rx, ry, rz))


def mir(spec):
    """Mirror a left-side spec across the sagittal plane."""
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


# the hero pumpkin at the universal carry point; both hands reach its lower sides (tuned by rig_review.py carry)
CARRY = V((0, -1.5, 8.69))
RADIUS = 1.25

def carry_pose(lean=12.0, margin=-0.06, nz=-0.5):
    """Both hands reach the lower sides of the pumpkin (the straw tips touch `margin` off its surface); the torso
    leans forward `lean` degrees to close the reach (the arms are 3.5 studs with the bundles; the pumpkin bottom is at
    7.44), the head counter-tilts to keep the face level."""
    n = V((0.86, -0.05, nz)).normalized()
    tl = CARRY + (RADIUS + margin) * n
    tr = CARRY + (RADIUS + margin) * V((-n.x, n.y, n.z))
    return {
        "UpperTorso": D(lean, 0, 0),
        "Head": D(-lean * 0.5, 0, 0),
        "__ik_L__": (tl, V((1, 0.3, -0.3)), 1.0),
        "__ik_R__": (tr, V((-1, 0.3, -0.3)), 1.0),
    }


POSES = {
    "rest": {},
    "carry": carry_pose(),
    # 2 arms flung wide (horizontal, a little up)
    "arms_wide": arms((0.97, 0.02, 0.25), (0.97, 0.0, 0.24), (0.96, 0.0, 0.26)),
    # 3 arms forward (zombie reach)
    "arms_forward": arms((0.32, -0.93, 0.18), (0.12, -0.99, 0.08), (0.1, -0.99, 0.0)),
    # 4 extreme elbow bend: forearms folded up to the shoulders
    "elbow_bend": arms((0.52, -0.3, -0.8), (-0.32, -0.55, 0.77), (-0.4, -0.5, 0.77)),
    # 5 extreme knee bend: thighs forward, shins folded back, feet hanging level
    "knee_bend": merge(
        {"__root__": ((0, 0, -0.9), (0, 0, 0))},
        legs((0.02, -0.86, -0.5), (0.0, 0.72, -0.7), fl=(0.0, -0.96, -0.28)),
        arms((0.72, -0.05, -0.69), (0.3, -0.35, -0.89)),
    ),
    # 6 head turn
    "head_turn": {"UpperTorso": D(0, 0, 10), "Head": D(6, -8, 44)},
    # 7 body twist
    "body_twist": {"LowerTorso": D(0, 0, -8), "UpperTorso": D(0, 0, 32), "Head": D(0, 0, -16)},
    # 9 throw prep: torso arched back, both arms cocked back over the head (the pumpkin would be above the head)
    "throw_prep": merge(
        {"UpperTorso": D(-16, 0, 0), "Head": D(-10, 0, 0)},
        arms((0.42, 0.45, 0.78), (0.2, 0.78, 0.6), (0.15, 0.8, 0.58)),
    ),
    # 10 monster specific: Crow Scatter. Arms flung wide and UP, torso arched, head tilted back.
    "crow_scatter": merge(
        {"UpperTorso": D(-20, 0, 0), "Head": D(-32, 0, 6)},
        arms((0.78, 0.12, 0.62), (0.62, 0.08, 0.78), (0.5, 0.05, 0.86)),
    ),
    # the minimal tilt used for the pose clearance table
    "idle_lean": {"UpperTorso": D(3, 0, 2), "Head": D(5, -3, 5)},
}


def rotate_about(pb, q, pivot):
    m = Matrix.Translation(pivot) @ q.to_matrix().to_4x4() @ Matrix.Translation(-pivot)
    pb.matrix = m @ pb.matrix


def _solve_ik(sh, target, pole, l1, l2, l3):
    """Planar 2-bone reach: elbow position and wrist position so that the hand tip (l3 past the wrist, pointing at
    the target) lands on `target`. Returns (elbow, wrist, tip_dir, error). The hand points from the wrist to the tip."""
    best = None
    # the tip is l3 beyond the wrist along (target - wrist): iterate the wrist as target - dir * l3
    wrist = target - (target - sh).normalized() * l3
    for _ in range(6):
        d = (target - wrist).normalized()
        wrist = target - d * l3
    reach = wrist - sh
    dist = min(reach.length, l1 + l2 - 1e-4)
    axis = reach.normalized()
    a = (l1 * l1 - l2 * l2 + dist * dist) / (2 * dist)
    h = math.sqrt(max(l1 * l1 - a * a, 0.0))
    pole_perp = (pole - axis * pole.dot(axis))
    pole_perp = pole_perp.normalized() if pole_perp.length > 1e-6 else Vector((0, 0, 1))
    elbow = sh + axis * a + pole_perp * h
    wrist = sh + axis * dist
    tip_dir = (target - wrist).normalized()
    return elbow, wrist, tip_dir, (reach.length - dist)


def apply(name, armature=None, overrides=None):
    arm = armature or next(o for o in bpy.data.objects if o.type == "ARMATURE")
    spec = dict(POSES[name])
    if overrides:
        spec.update(overrides)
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
    ik_state = {}
    for bone in ORDER:
        if bone not in pose:
            continue
        side = "Left" if bone.startswith("Left") else "Right" if bone.startswith("Right") else None
        target = spec.get(bone)
        ik = spec.get("__ik_%s__" % side[0]) if side else None
        if ik and bone.endswith("UpperArm"):
            tgt, pole, scale = Vector(ik[0]), Vector(ik[1]), ik[2]
            pb = pose[bone]
            m = pb.matrix @ pb.bone.matrix_local.inverted()
            sh = m @ MESH_SEG[bone][0]
            el, wr, hd, _err = _solve_ik(sh, tgt, pole.normalized(), ARM_LEN[side], FORE_LEN[side], HAND_LEN[side] * scale)
            ik_state[side] = (el, wr, hd)
            target = (el - sh).normalized()
        elif ik and bone.endswith("LowerArm") and side in ik_state:
            pb = pose[bone]
            m = pb.matrix @ pb.bone.matrix_local.inverted()
            el_now = m @ MESH_SEG[bone][0]
            target = (ik_state[side][1] - el_now).normalized()
        elif ik and bone.endswith("Hand") and side in ik_state:
            pb = pose[bone]
            m = pb.matrix @ pb.bone.matrix_local.inverted()
            wr_now = m @ MESH_SEG[bone][0]
            target = (Vector(ik[0]) - wr_now).normalized()
        if target is None:
            continue
        pb = pose[bone]
        if isinstance(target, tuple) and target and target[0] == "d":
            q = Euler([math.radians(a) for a in target[1]]).to_quaternion()
            m = pb.matrix @ pb.bone.matrix_local.inverted()
            if bone in MESH_SEG:
                pivot = m @ MESH_SEG[bone][0]
            elif bone in PIVOT:
                pivot = m @ PIVOT[bone]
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
