"""Named poses for the final Vampire (run inside Blender, never saves).

Same idea as tools/blender/werewolf/poses.py, adapted to the Vampire's proportions: the mesh is a squat 6.8-stud
character on the 5.5-stud R15 skeleton, so arm and leg bones rotate about the MESH joints (rig_vampire.MESH_SEG), and
the pose carries the resulting bone translation (Roblox keyframe poses are full CFrames).

Spec per bone, applied parent first:
  arm / leg bone  (x, y, z)              absolute WORLD direction of the mesh segment (Blender: +X left, -Y forward, Z up)
  any bone        ("d", (rx, ry, rz))    delta rotation in degrees about the world axes, pivoting on the joint
  "__root__": ((dx, dy, dz), (rx, ry, rz))   root offset (studs) and rotation (degrees) about the root joint
Conventions: +rx pitches DOWN/forward, +ry rolls the top toward +X (character left), +rz turns toward the character's
back-left (CCW seen from above). Ear droop: left ear +ry, right ear -ry. Cape lobes (X_Cape_*): +rx streams back,
left lobe -ry / right lobe +ry flares outward (wings).
"""

import math
import os
import sys

import bpy
from mathutils import Euler, Matrix, Quaternion, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
MESH_SEG = {
    "LeftUpperArm": (Vector((1.06, -0.15, 2.85)), Vector((1.5, -0.3, 2.15))),
    "LeftLowerArm": (Vector((1.5, -0.3, 2.15)), Vector((1.7, -0.62, 1.5))),
    "LeftHand": (Vector((1.7, -0.62, 1.5)), Vector((1.78, -0.78, 0.85))),
    "RightUpperArm": (Vector((-0.9, -0.15, 2.85)), Vector((-1.4, -0.45, 2.2))),
    "RightLowerArm": (Vector((-1.4, -0.45, 2.2)), Vector((-0.72, -0.92, 2.35))),
    "RightHand": (Vector((-0.72, -0.92, 2.35)), Vector((-0.3, -1.05, 3.05))),
    "LeftUpperLeg": (Vector((0.62, 0.8, 1.4)), Vector((0.64, 0.6, 0.9))),
    "LeftLowerLeg": (Vector((0.64, 0.6, 0.9)), Vector((0.64, 0.45, 0.5))),
    "LeftFoot": (Vector((0.64, 0.45, 0.5)), Vector((0.64, -0.5, 0.36))),
    "RightUpperLeg": (Vector((-0.62, 0.8, 1.4)), Vector((-0.64, 0.6, 0.9))),
    "RightLowerLeg": (Vector((-0.64, 0.6, 0.9)), Vector((-0.64, 0.45, 0.5))),
    "RightFoot": (Vector((-0.64, 0.45, 0.5)), Vector((-0.64, -0.5, 0.36))),
}
ORDER = [
    "HumanoidRootPart", "LowerTorso", "UpperTorso", "Head",
    "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand",
    "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot",
    "X_Ear_L", "X_Ear_R", "X_Curl", "X_Cape_L", "X_Cape_R", "X_Cape_B",
]
UPPER = {"UpperTorso", "Head", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand",
         "X_Ear_L", "X_Ear_R", "X_Curl", "X_Cape_L", "X_Cape_R", "X_Cape_B"}
REST = {k: (b - a).normalized() for k, (a, b) in MESH_SEG.items()}


def D(rx=0.0, ry=0.0, rz=0.0):
    return ("d", (rx, ry, rz))


def mir(spec):
    """Mirror a left-side spec across the sagittal plane (names handled by the caller)."""
    if isinstance(spec, tuple) and spec and spec[0] == "d":
        rx, ry, rz = spec[1]
        return ("d", (rx, -ry, -rz))
    x, y, z = spec
    return (-x, y, z)


def side(spec_l, spec_r=None):
    return spec_l, spec_r if spec_r is not None else mir(spec_l)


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


def ears(l, r):
    """l / r: droop degrees (+ droops more), sway degrees back (+ streams back) as (droop, back)."""
    return {"X_Ear_L": D(0, l[0], l[1]), "X_Ear_R": D(0, -r[0], -r[1])}


def cape(flare=0.0, back=0.0, rear=0.0):
    """flare: wing flare degrees; back: both side lobes stream back; rear: rear lobe lifts back."""
    return {"X_Cape_L": D(back, -flare, 0), "X_Cape_R": D(back, flare, 0), "X_Cape_B": D(rear, 0, 0)}


# rest arm directions, for readability in the specs below
RU_L, RL_L, RH_L = REST["LeftUpperArm"], REST["LeftLowerArm"], REST["LeftHand"]
RU_R, RL_R, RH_R = REST["RightUpperArm"], REST["RightLowerArm"], REST["RightHand"]


def rd(v):
    return tuple(round(c, 3) for c in v)


# the chest hand: the right arm's rest IS the "hand at the chest" pose, so most clips tweak it with deltas
POSES = {
    "rest": {},
    # --- deformation / stress suite ---
    "stress_arms_up": merge(arms((0.9, -0.05, 0.4), (0.85, -0.05, 0.5), (0.8, -0.1, 0.55), ra=(-0.9, -0.05, 0.4), rla=(-0.85, -0.05, 0.5), rhand=(-0.8, -0.1, 0.55))),
    "stress_crouch": merge(
        {"__root__": ((0, 0, -0.5), (0, 0, 0)), "UpperTorso": D(22), "Head": D(-18)},
        legs((0.03, -0.4, -0.9), (0.0, 0.3, -0.95)),
        arms((0.3, -0.6, -0.75), (0.2, -0.75, -0.62)),
        ears((6, 0), (6, 0)),
    ),
    "stress_headturn": {"UpperTorso": D(0, 0, 18), "Head": D(8, -10, 42), **ears((10, 12), (-6, -12))},
    "stress_twist": {"UpperTorso": D(0, 0, 30), "Head": D(0, 0, -20)},
    # --- idle: aristocratic, sleepy, suspicious ---
    "idle_a": merge(
        {"UpperTorso": D(3, 0, 2), "Head": D(7, -5, 6), "X_Curl": D(0, 6, 0)},
        {"RightUpperArm": D(3, 0, 0), "RightLowerArm": D(2, 0, 0), "LeftUpperArm": D(-2, 0, 0)},
        ears((4, 2), (-2, -1)),
        cape(0, 2, 4),
    ),
    "idle_b": merge(
        {"__root__": ((0, 0, 0.05), (0, 0, 0)), "UpperTorso": D(-1, 0, -2), "Head": D(3, 6, -8), "X_Curl": D(0, -8, 0)},
        {"RightUpperArm": D(-2, 0, 0), "RightLowerArm": D(-3, 0, 0), "LeftUpperArm": D(3, 0, 0)},
        ears((-3, -2), (6, 3)),
        cape(0, -1, -3),
    ),
    # --- run: a stooped scurry; coat bounce, ears and cape trailing ---
    "run_contact_l": merge(
        {"__root__": ((0, 0, -0.14), (0, 0, 0)), "LowerTorso": D(0, 0, 4), "UpperTorso": D(16, 0, -6), "Head": D(-12, 0, 5)},
        legs((0.05, -0.5, -0.86), (0.0, -0.25, -0.97), ur=(-0.05, 0.5, -0.86), lr=(0, 0.72, -0.69)),
        {"LeftUpperArm": D(-18, 0, 0), "LeftLowerArm": D(-10, 0, 0), "RightUpperArm": D(5, 0, 0)},
        ears((10, 14), (10, 18)), cape(4, 18, 24),
    ),
    "run_down_l": merge(
        {"__root__": ((0, 0, -0.04), (0, 0, 0)), "UpperTorso": D(18, 0, -2), "Head": D(-14, 0, 2)},
        legs((0.05, -0.05, -1.0), (0, 0.1, -0.99), ur=(-0.05, -0.25, -0.97), lr=(0, 0.32, -0.95)),
        {"LeftUpperArm": D(-4, 0, 0), "RightUpperArm": D(-4, 0, 0)},
        ears((14, 8), (14, 10)), cape(0, 10, 14),
    ),
    "run_push_l": merge(
        {"__root__": ((0, 0, 0.1), (0, 0, 0)), "LowerTorso": D(0, 0, -4), "UpperTorso": D(14, 0, 6), "Head": D(-10, 0, -5)},
        legs((0.05, 0.5, -0.86), (0, 0.8, -0.6), ur=(-0.05, -0.5, -0.86), lr=(0, -0.25, -0.97)),
        {"LeftUpperArm": D(16, 0, 0), "LeftLowerArm": D(8, 0, 0), "RightUpperArm": D(-5, 0, 0)},
        ears((2, 20), (2, 24)), cape(2, 24, 30),
    ),
    # --- carry: the pumpkin is held up; head tilts up slightly, arms reach (clearance kept >= 0.5) ---
    "carry_a": merge(
        {"UpperTorso": D(-4, 0, 0), "Head": D(-9, 0, 0)},
        arms((0.45, -0.75, 0.5), (0.3, -0.5, 0.82), (0.25, -0.35, 0.9), ra=(-0.45, -0.75, 0.5), rla=(-0.3, -0.5, 0.82), rhand=(-0.25, -0.35, 0.9)),
        ears((-4, 0), (-4, 0)), cape(0, 10, 12),
    ),
    "carry_b": merge(
        {"__root__": ((0, 0, 0.05), (0, 0, 0)), "UpperTorso": D(-5, 0, 0), "Head": D(-10, 3, 4)},
        arms((0.5, -0.7, 0.5), (0.35, -0.45, 0.82), (0.3, -0.3, 0.9), ra=(-0.5, -0.7, 0.5), rla=(-0.35, -0.45, 0.82), rhand=(-0.3, -0.3, 0.9)),
        ears((0, 2), (0, 2)), cape(0, 8, 10),
    ),
    # --- Bat Burst: committed, directional, no windup. crouch -> snap launch -> wings flared flight -> landing settle ---
    "burst_crouch": merge(
        {"__root__": ((0, 0.1, -0.55), (14, 0, 0)), "UpperTorso": D(24), "Head": D(-18)},
        legs(D(-14), D(16), fl=D(-6)),  # POLISH: legs stay folded with the body (deltas), not absolute straight-out directions
        arms((0.5, 0.6, -0.5), (0.3, 0.3, -0.9), ra=(-0.55, 0.45, -0.55), rla=(-0.3, 0.1, -0.95)),
        ears((14, 20), (14, 20)), cape(14, 20, 26),
    ),
    "burst_launch": merge(
        {"__root__": ((0, -0.3, 0.25), (38, 0, 0)), "UpperTorso": D(14), "Head": D(-26)},
        legs(D(-6), D(10), fl=D(-22)),  # the long shoe must not line up with the shin when the body pitches
        arms((0.6, 0.7, -0.4), (0.5, 0.75, -0.45), ra=(-0.6, 0.7, -0.4), rla=(-0.5, 0.75, -0.45)),
        ears((0, 40), (0, 40)), cape(40, 34, 42),
    ),
    "burst_flight": merge(
        {"__root__": ((0, -0.35, 0.5), (62, 0, 0)), "UpperTorso": D(8), "Head": D(-38)},
        legs(D(0), D(12), fl=D(-36)),
        arms((0.7, 0.75, -0.2), (0.6, 0.8, -0.1), ra=(-0.7, 0.75, -0.2), rla=(-0.6, 0.8, -0.1)),
        ears((-6, 50), (-6, 50)), cape(50, 44, 56),
    ),
    "burst_land": merge(
        {"__root__": ((0, -0.2, -0.45), (20, 0, 0)), "UpperTorso": D(18), "Head": D(-20)},
        legs(D(-18), D(20), fl=D(-14)),
        arms((0.4, -0.2, -0.85), (0.3, -0.3, -0.9), ra=(-0.45, -0.1, -0.88), rla=(-0.3, -0.2, -0.93)),
        ears((-10, -24), (-10, -24)), cape(-10, -14, -18),
    ),
    "burst_settle": merge(
        {"__root__": ((0, 0, -0.1), (4, 0, 0)), "UpperTorso": D(5), "Head": D(-4)},
        ears((18, 0), (18, 0)), cape(8, 6, 8),
    ),
    # hop 2: a sharper cut with a smaller flare
    "burst_cut": merge(
        {"__root__": ((0, -0.2, 0.3), (46, 0, 14)), "UpperTorso": D(10, 0, -8), "Head": D(-30, 0, 8)},
        legs(D(-4), D(10), fl=D(-28)),
        arms((0.55, 0.7, -0.4), (0.45, 0.75, -0.4), ra=(-0.55, 0.7, -0.4), rla=(-0.45, 0.75, -0.4)),
        ears((0, 36), (0, 36)), cape(30, 30, 34),
    ),
    # --- menu / UI poses ---
    "select_a": merge(  # slow bow with a hand sweep
        {"UpperTorso": D(20, 0, -8), "Head": D(14, 4, 10), "__root__": ((0, 0, -0.12), (0, 0, 0))},
        {"LeftUpperArm": D(-10, 0, 0), "LeftLowerArm": D(-30, 0, 0), "LeftHand": D(0, 0, -12)},
        {"RightUpperArm": D(6, 0, 0)},
        ears((12, 0), (12, 0)), cape(6, 10, 12),
    ),
    "select_b": merge(  # up again: the glance at the candle flame
        {"UpperTorso": D(-2, 0, 6), "Head": D(-4, -8, -26)},
        arms((0.62, -0.5, -0.6), (0.7, -0.6, -0.4), (0.7, -0.55, -0.2)),
        ears((-2, 2), (-2, 2)), cape(0, 2, 3),
    ),
    "ready_a": merge(  # flick of the cape
        {"UpperTorso": D(-2), "Head": D(6, 0, 4)},
        ears((2, 0), (2, 0)), cape(70, 20, 30),
    ),
    "ready_b": merge(  # self-satisfied nod, ears perk
        {"UpperTorso": D(4), "Head": D(-14, 0, 0)},
        ears((-14, -4), (-14, -4)), cape(10, 4, 6),
    ),
    "top_a": merge(  # chin up, one hand flourished
        {"UpperTorso": D(-6, 0, -6), "Head": D(-16, 6, -10), "__root__": ((0, 0, 0.02), (0, 0, 0))},
        arms((0.75, -0.55, 0.3), (0.8, -0.5, 0.3), (0.82, -0.45, 0.35)),
        {"RightUpperArm": D(4)},
        ears((-6, 0), (-6, 0)), cape(14, 8, 10),
    ),
    "top_b": merge(
        {"UpperTorso": D(-7, 0, -4), "Head": D(-14, -4, -4), "__root__": ((0, 0, 0.08), (0, 0, 0))},
        arms((0.8, -0.5, 0.2), (0.85, -0.45, 0.25), (0.85, -0.4, 0.3)),
        {"RightUpperArm": D(6)},
        ears((-2, 3), (-2, 3)), cape(18, 10, 14),
    ),
    "mastery_a": merge(  # tries to look unimpressed
        {"UpperTorso": D(-2), "Head": D(2, -4, 8)},
        {"LeftUpperArm": D(-6)}, ears((6, 0), (6, 0)), cape(0, 2, 3),
    ),
    "mastery_b": merge(  # fails: ears perk, a small hop
        {"__root__": ((0, 0, 0.12), (0, 0, 0)), "UpperTorso": D(-3), "Head": D(-10, 0, 0)},
        {"LeftUpperArm": D(-14)}, ears((-22, -4), (-22, -4)), cape(20, 8, 12),
    ),
    # --- Cape Flourish (Hub emote, vampire_emote_coin): draw breath, throw the cape wide, hold, bow, glance up ---
    "flourish_a": merge(  # draws itself up: chin lifts, ears perk, the cape starts to lift
        {"UpperTorso": D(-7), "Head": D(-16, 0, 6), "__root__": ((0, 0, 0.03), (0, 0, 0))},
        {"LeftUpperArm": D(-8), "RightUpperArm": D(-6), "RightLowerArm": D(-8)},
        ears((-8, 0), (-8, 0)), cape(10, 6, 10),
    ),
    "flourish_b": merge(  # the throw: left arm sweeps wide and up, the cape fans out into its bat-wing
        {"UpperTorso": D(-4, 0, -14), "Head": D(-12, 6, 16), "__root__": ((0, 0, 0.06), (0, 0, 0))},
        arms((0.82, -0.2, 0.52), (0.78, -0.3, 0.58), (0.72, -0.3, 0.64), ra=(-0.8, -0.15, 0.2), rla=(-0.85, -0.2, 0.2), rhand=(-0.85, -0.2, 0.25)),
        ears((-14, -6), (-14, -6)), cape(70, 10, 24),
    ),
    "flourish_c": merge(  # the hold: head cocked, chin up, wing still wide (an asymmetric, pleased pose)
        {"UpperTorso": D(-5, 0, -10), "Head": D(-18, -4, 12), "__root__": ((0, 0, 0.08), (0, 0, 0))},
        arms((0.8, -0.25, 0.45), (0.76, -0.35, 0.5), (0.72, -0.35, 0.55), ra=(-0.75, -0.2, 0.15), rla=(-0.8, -0.25, 0.15), rhand=(-0.8, -0.25, 0.2)),
        ears((-18, -4), (-12, -4)), cape(58, 12, 22),
    ),
    "flourish_d": merge(  # the bow: the cape drops and streams back, one hand sweeps across
        {"UpperTorso": D(26, 0, -6), "Head": D(12, 3, 8), "__root__": ((0, 0, -0.1), (0, 0, 0))},
        {"LeftUpperArm": D(-14), "LeftLowerArm": D(-34), "LeftHand": D(0, 0, -14), "RightUpperArm": D(6)},
        ears((16, 0), (16, 0)), cape(-6, 26, 30),
    ),
    "flourish_e": merge(  # a smug glance up; the ears perk a little too eagerly
        {"UpperTorso": D(-3, 0, 4), "Head": D(-8, -6, -22)},
        {"RightUpperArm": D(3)},
        ears((-16, -2), (-16, -2)), cape(8, 4, 6),
    ),
}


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


