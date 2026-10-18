"""Animation key poses for the Mummy clips (run inside Blender, never saves).

Extends tools/blender/mummy/mummy_poses.py (same machinery: arm and leg bones rotate about the MESH joints, deltas pivot
on the joint, X_ bones take deltas). `apply(name, arm, extra)` is mp.apply over the merged table.

Personality: wrapped, stiff, ancient, slightly awkward, cute-creepy. Stiff = small ranges and snappy holds, never a loose
zombie shamble (no outstretched arms). The headcloth lappets (X_Headcloth_L/R) and the tail (X_Tail, X_Tail2) carry the
secondary motion and lag the body. Carry poses raise the arms forward of the lappets (not the rest-pose carry that needed
X_Headcloth swung out to ry 110); clip_mummy.measure() is the clipping check.
"""

import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import mummy_poses as mp  # noqa: E402
from mummy_poses import D, merge, mir  # noqa: E402

UPPER = {
    "UpperTorso", "Head", "X_Headcloth_L", "X_Headcloth_R",
    "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand",
}


def cloth(l_rx=0.0, l_ry=0.0, r_rx=None, r_ry=None):
    """Lappets: +rx swings the tip back, +ry swings it outward (left lappet +ry, right -ry)."""
    r_rx = l_rx if r_rx is None else r_rx
    r_ry = l_ry if r_ry is None else r_ry
    return {"X_Headcloth_L": D(l_rx, l_ry, 0), "X_Headcloth_R": D(r_rx, -r_ry, 0)}


def tail(rx1=0.0, rz1=0.0, rx2=0.0, rz2=0.0):
    """Tail: +rx swings the tip back and up, +rz sways. X_Tail2 is the curled tip and lags X_Tail."""
    return {"X_Tail": D(rx1, 0, rz1), "X_Tail2": D(rx2, 0, rz2)}


def nv(x, y, z):
    n = math.sqrt(x * x + y * y + z * z)
    return (x / n, y / n, z / n)


def rigid(ua, flex=0.0, twist=0.0):
    """Left arm directions that keep the rest elbow bend (no skin stretch at the elbow): the rest arm rotated so the upper
    arm points along `ua`, then `twist` degrees about the upper arm and `flex` degrees more (+) or less (-) elbow bend."""
    from mathutils import Quaternion, Vector

    ru, rl, rh = mp.REST["LeftUpperArm"], mp.REST["LeftLowerArm"], mp.REST["LeftHand"]
    t = Vector(nv(*ua))
    q = ru.rotation_difference(t)
    la, h = q @ rl, q @ rh
    if twist:
        tw = Quaternion(t, math.radians(twist))
        la, h = tw @ la, tw @ h
    if flex:
        ax = t.cross(la)
        if ax.length > 1e-6:
            fl = Quaternion(ax.normalized(), math.radians(flex))
            la, h = fl @ la, fl @ h
    return t, la.normalized(), h.normalized()


def A(ua, flex=0.0, twist=0.0):
    t, la, h = rigid(ua, flex, twist)
    return {"LeftUpperArm": tuple(t), "LeftLowerArm": tuple(la), "LeftHand": tuple(h)}


def Ar(ua, flex=0.0, twist=0.0):
    """Right arm, given as it would look on the LEFT side (mirrored here)."""
    t, la, h = rigid(ua, flex, twist)
    return {"RightUpperArm": (-t.x, t.y, t.z), "RightLowerArm": (-la.x, la.y, la.z), "RightHand": (-h.x, h.y, h.z)}


def L(ul, ll):
    return {"LeftUpperLeg": nv(*ul), "LeftLowerLeg": nv(*ll)}


def R(ul, ll):
    return {"RightUpperLeg": nv(*ul), "RightLowerLeg": nv(*ll)}


def swap(n):
    return n.replace("Left", "@").replace("Right", "Left").replace("@", "Right").replace("_L", "#").replace("_R", "_L").replace("#", "_R")


def mirror_spec(spec):
    out = {}
    for bone, value in spec.items():
        if bone.startswith("__"):
            (x, y, z), (rx, ry, rz) = value
            out[bone] = ((-x, y, z), (rx, -ry, -rz))
        else:
            out[swap(bone)] = mir(value)
    return out


POSES = dict(mp.POSES)

# ---- idle: compact weight shifts, the tail and lappets drift late, a controlled twitch -------------------------------
POSES["idle_a"] = merge(
    {"UpperTorso": D(1.5, 2.5, 1.5), "LowerTorso": D(0, -2, 0), "Head": D(3, -3, 5)},
    {"LeftUpperArm": D(-3, 0, 0), "RightUpperArm": D(3, 0, 0), "RightLowerArm": D(3, 0, 0)},
    cloth(5, 5, -1, 2),
    tail(3, 6, 5, 12),
)
POSES["idle_b"] = merge(
    {"__root__": ((0, 0, 0.04), (0, 0, 0)), "UpperTorso": D(1.5, -2.5, -1.5), "LowerTorso": D(0, 2, 0), "Head": D(1, 3, -4)},
    {"LeftUpperArm": D(3, 0, 0), "LeftLowerArm": D(3, 0, 0), "RightUpperArm": D(-3, 0, 0)},
    cloth(-2, 2, 5, 5),
    tail(-2, -6, -3, 0),
)
POSES["idle_twitch"] = merge(
    POSES["idle_b"],
    {"Head": D(5, -6, -15), "UpperTorso": D(2, -2, -3), "LeftHand": D(0, 0, 14)},
    cloth(-8, 16, 12, 2),
    tail(4, -4, 8, -16),
)

# ---- run: compact stiff scurry. Left foot forward at contact; the right arm goes forward with it ----------------------
RUN_L = {
    "contact": merge(
        {"__root__": ((0, 0, -0.1), (7, 0, 0)), "LowerTorso": D(0, 0, 4), "UpperTorso": D(2, 2.5, -6), "Head": D(-9, 0, 5)},
        L((0, -0.58, -0.81), (0, -0.3, -0.95)),
        R((0, 0.52, -0.85), (0, 0.8, -0.6)),
        A((0.62, 0.28, -0.72), -10),
        Ar((0.62, -0.42, -0.72), 12),
        cloth(18, 6),
        tail(5, 12, 7, -10),
    ),
    "down": merge(
        {"__root__": ((0, 0, -0.2), (8, 0, 0)), "LowerTorso": D(0, 0, 1), "UpperTorso": D(2, 0, -1), "Head": D(-10, 0, 1)},
        L((0, -0.3, -0.95), (0, -0.05, -1.0)),
        R((0, 0.3, -0.95), (0, 0.45, -0.89)),
        A((0.62, -0.12, -0.72), 8),
        Ar((0.62, -0.12, -0.72), 8),
        cloth(14, 5),
        tail(-5, 4, -2, -4),
    ),
    "push": merge(
        {"__root__": ((0, 0, 0.08), (6, 0, 0)), "LowerTorso": D(0, 0, -4), "UpperTorso": D(2, -2.5, 6), "Head": D(-8, 0, -5)},
        L((0, 0.52, -0.85), (0, 0.8, -0.6)),
        R((0, -0.58, -0.81), (0, -0.3, -0.95)),
        A((0.62, -0.42, -0.72), 12),
        Ar((0.62, 0.28, -0.72), -10),
        cloth(22, 8),
        tail(10, -12, 12, 10),
    ),
}
for ph, spec in RUN_L.items():
    POSES[f"run_{ph}_l"] = spec
    POSES[f"run_{ph}_r"] = mirror_spec(spec)

# ---- carry: both mitten hands up in front of the lappets, head up so the face stays under the pumpkin -----------------
CARRY_A = merge(
    {"UpperTorso": D(-5, 0, 0), "Head": D(-3, 0, 0)},
    {"LeftUpperArm": D(-90, 30, -60), "RightUpperArm": D(-90, -30, 60)},
    cloth(6, 0),
)
POSES["carry_a"] = CARRY_A
POSES["carry_b"] = merge(
    CARRY_A,
    {"UpperTorso": D(-5, 1.5, -1.5), "Head": D(-4, -2, 4), "LeftUpperArm": D(-84, 30, -52), "RightUpperArm": D(-90, -28, 66)},
    cloth(2, 3, 9, 2),
)

# ---- arm shapes: rigid whole-arm Euler rotations about the shoulder (D on the upper arm, children follow), solved against
# hand/elbow targets on the mesh so the elbow never twists (twisting the forearm against the upper arm pinches the elbow
# seam: stretch 2.2-4.9 at |twist| >= 70). Left-style values; right() mirrors them.
BEAD = (-90, 40, -60)  # mitten resting on the sash bead
CHEST = (-90, 50, -70)  # mitten at the middle of the chest (both: shy hand wringing)
HIP = (-10, 30, 20)  # mitten on the hip
WAVE = (-130, 0, -20)  # mitten up beside the head
COCK = (-10, -140, 150)  # elbow high, hand behind the headcloth
WHIP = (-80, -10, -40)  # overhand reach forward past the face
ACROSS = (-70, 10, -70)  # follow-through across the body
AIM = (-60, -10, -40)  # the off arm reaching forward to aim
TADA = (-100, 10, -20)  # both arms up and forward
CHEEK = (-90, 0, -50)  # mitten up at the cheek


def left(shape):
    return {"LeftUpperArm": D(*shape)}


def right(shape):
    return {"RightUpperArm": D(shape[0], -shape[1], -shape[2])}


# ---- Tangle Wrap: windup 0.25 s (about 7.5 frames), Release on the server fire tick, 0.27 s of flight, recovery -----------
# The right arm is the thrower. From the 3/4-back-high camera the readable beats are the high cocked elbow beside the
# headcloth (windup), the coil and uncoil of the belly and the lunge from the back foot onto the front foot.
POSES["tw_anticip"] = merge(  # f3: a stiff little crouch on the back foot, the arm starts up
    {"__root__": ((0, 0.12, -0.08), (-4, 0, 0)), "LowerTorso": D(0, 0, 4), "UpperTorso": D(-2, 0, -12), "Head": D(0, 0, 8)},
    A((0.5, -0.8, -0.2), 0, 0),
    Ar((0.9, 0.35, 0.3), 10, 0),
    L((0, -0.25, -0.97), (0, 0.1, -1.0)),
    R((0, 0.4, -0.92), (0, 0.55, -0.83)),
    cloth(-6, 8, 4, 4),
    tail(0, 8, 2, 12),
)
POSES["tw_load"] = merge(  # f6-7: elbow high beside the headcloth, belly coiled away, weight on the back foot, off hand aims
    {"__root__": ((0, 0.2, -0.04), (-8, 0, 0)), "LowerTorso": D(0, 0, 8), "UpperTorso": D(-4, 0, -34), "Head": D(0, 0, 26)},
    left(AIM),
    right(COCK),
    L((0, -0.35, -0.94), (0, 0.15, -0.99)),
    R((0, 0.5, -0.87), (0, 0.65, -0.76)),
    cloth(-14, 22, 8, 10),
    tail(-4, 14, 4, 22),
)
POSES["tw_release"] = merge(  # f8: the overhand whip snaps forward past the face, weight onto the front foot
    {"__root__": ((0, -0.3, 0.05), (14, 0, 0)), "LowerTorso": D(0, 0, -8), "UpperTorso": D(8, 0, 30), "Head": D(-4, 0, -18)},
    A((0.9, 0.25, -0.35), 0, 0),
    right(WHIP),
    L((0, -0.7, -0.71), (0, -0.1, -0.99)),
    R((0, 0.55, -0.83), (0, 0.7, -0.7)),
    cloth(20, 12, 16, 8),
    tail(14, -16, 14, 10),
)
POSES["tw_follow"] = merge(  # f11-16: the arm carries across the body, the lappets and tail lag behind
    {"__root__": ((0, -0.35, 0.0), (16, 0, 0)), "LowerTorso": D(0, 0, -12), "UpperTorso": D(10, 0, 34), "Head": D(-8, 0, -26)},
    A((0.9, 0.35, -0.3), 0, 0),
    right(ACROSS),
    L((0, -0.7, -0.71), (0, -0.1, -0.99)),
    R((0, 0.55, -0.83), (0, 0.7, -0.7)),
    cloth(22, 14, 20, 8),
    tail(20, -22, 22, 16),
)
POSES["tw_wobble"] = merge(  # f21: overbalanced on the front foot, windmills the arm once: embarrassed
    {"__root__": ((0.1, -0.2, 0.06), (12, 0, -4)), "UpperTorso": D(8, 3, 22), "Head": D(-6, 0, -14)},
    A((0.7, 0.4, -0.5), 0, 0),
    Ar((0.5, -0.5, -0.5), 20, 0),
    L((0, -0.5, -0.87), (0, -0.05, -1.0)),
    R((0, 0.35, -0.94), (0, 0.45, -0.89)),
    cloth(16, 10, 12, 6),
    tail(8, -10, 10, 8),
)
POSES["tw_wobble2"] = merge(  # f26: rocks back the other way, one mitten up to the cheek
    {"__root__": ((-0.05, 0.08, 0.0), (-3, 0, 4)), "UpperTorso": D(2, -3, -6), "Head": D(6, -4, 6)},
    left(CHEEK),
    Ar((0.8, 0.0, -0.5), 0, 0),
    cloth(2, 4, 6, 4),
    tail(2, 6, 4, 10),
)

# ---- shared presentation arm shapes (rigid arm rotations, no elbow stretch) -----------------------------------------------


# ---- Select (shy -> proud with a stiff little wave) ------------------------------------------------------------------
POSES["select_a"] = merge(  # shy: hunched, mittens wrung at the chest, head down and turned away, tail tucked around
    {"__root__": ((0, 0, -0.04), (4, 0, 0)), "UpperTorso": D(9, 0, -8), "Head": D(12, 5, 22)},
    left(CHEST),
    right(CHEST),
    cloth(10, 0, 8, 0),
    tail(-8, 24, -10, 34),
)
POSES["select_a2"] = merge(POSES["select_a"], left((-95, 50, -60)), right((-85, 45, -75)), {"Head": D(14, 2, 18)})
POSES["select_b"] = merge(  # proud: chest out, chin up, one mitten on the hip, the other waves up beside the head
    {"UpperTorso": D(-7, 0, 7), "Head": D(-8, -4, -14), "LowerTorso": D(0, 0, -3)},
    left(HIP),
    right(WAVE),
    cloth(2, 8, -4, 12),
    tail(6, -8, 6, -14),
)
POSES["select_c"] = merge(POSES["select_b"], right((-125, 10, -30)), {"Head": D(-8, -2, -10)}, cloth(4, 10, -6, 14))

# ---- Ready (once): crouch, hop, stiff landing, hands on hips, chest-out nod -----------------------------------------------
POSES["ready_crouch"] = merge(
    {"__root__": ((0, 0, -0.34), (8, 0, 0)), "UpperTorso": D(10, 0, 0), "Head": D(-4, 0, 0)},
    L((0, -0.3, -0.95), (0, 0.25, -0.97)),
    R((0, -0.3, -0.95), (0, 0.25, -0.97)),
    A((0.6, 0.4, -0.7)),
    Ar((0.6, 0.4, -0.7)),
    cloth(-8, 6),
    tail(-8, 0, -10, 0),
)
POSES["ready_hop"] = merge(
    {"__root__": ((0, 0, 0.45), (-4, 0, 0)), "UpperTorso": D(-6, 0, 0), "Head": D(-8, 0, 0)},
    L((0, 0.1, -1.0), (0, 0.5, -0.86)),
    R((0, 0.1, -1.0), (0, 0.5, -0.86)),
    left(TADA),
    right(TADA),
    cloth(-14, 18),
    tail(20, 0, 24, 0),
)
POSES["ready_land"] = merge(
    {"__root__": ((0, 0, -0.26), (6, 0, 0)), "UpperTorso": D(8, 0, 0), "Head": D(-2, 0, 0)},
    L((0, -0.35, -0.94), (0, 0.3, -0.95)),
    R((0, -0.35, -0.94), (0, 0.3, -0.95)),
    A((0.6, 0.15, -0.75)),
    Ar((0.6, 0.15, -0.75)),
    cloth(14, 8),
    tail(-6, 0, -8, 0),
)
POSES["ready_proud"] = merge(
    {"UpperTorso": D(-8, 0, 3), "Head": D(-10, -3, -8), "LowerTorso": D(0, 0, -2)},
    left(HIP),
    right(HIP),
    cloth(3, 8),
    tail(6, 6, 8, 12),
)
POSES["ready_nod"] = merge(POSES["ready_proud"], {"Head": D(4, -3, -8), "UpperTorso": D(-3, 0, 3)}, cloth(8, 4), tail(0, -4, 2, -8))

# ---- TopKeepers (loop): proud wobble on the podium, mittens clasped at the chest, chin up, tail in a tidy curl -------------
POSES["top_a"] = merge(
    {"UpperTorso": D(-7, 4, 3), "LowerTorso": D(0, -3, 0), "Head": D(-12, -7, -9)},
    left(CHEST),
    right(CHEST),
    cloth(2, 5, -4, 8),
    tail(14, 6, 18, 0),
)
POSES["top_b"] = merge(
    {"__root__": ((0, 0, 0.05), (0, 0, 0)), "UpperTorso": D(-8, -4, -3), "LowerTorso": D(0, 3, 0), "Head": D(-13, 7, 9)},
    left((-95, 50, -60)),
    right((-85, 45, -75)),
    cloth(-3, 8, 3, 5),
    tail(14, -6, 18, 0),
)

# ---- Mastery (once): a verdigris bead appears on the sash; the Mummy admires it with its one eye ------------------------
POSES["mastery_a"] = merge(  # a startled little hop of the head, a mitten flutters toward the bead
    {"__root__": ((0, 0, 0.1), (0, 0, 0)), "UpperTorso": D(-2, 0, 0), "Head": D(-2, 0, 0)},
    left((-90, 30, -50)),
    right(CHEEK),
    cloth(-10, 12),
    tail(10, 0, 14, 0),
)
POSES["mastery_b"] = merge(  # head tipped and cocked to look at the bead, the mitten cradling it, the other on the hip
    {"UpperTorso": D(6, 0, 4), "Head": D(14, 8, 10)},
    left(BEAD),
    right(HIP),
    cloth(8, 4),
    tail(-4, 8, -6, 14),
)
POSES["mastery_c"] = merge(  # proud lift, chest out, a stiff happy shimmy
    {"__root__": ((0, 0, 0.06), (0, 0, 0)), "UpperTorso": D(-8, -3, -6), "Head": D(-10, -5, -8)},
    left(BEAD),
    right(HIP),
    cloth(-6, 14),
    tail(16, -8, 20, -10),
)

mp.POSES.update(POSES)
apply = mp.apply
