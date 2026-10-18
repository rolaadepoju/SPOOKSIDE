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
        Ar((0.62, -0.42, -0.72), 22),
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
        A((0.62, -0.42, -0.72), 22),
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

# ---- Tangle Wrap: windup 0.25 s (about 7.5 frames), Release on the server fire tick, 0.27 s of flight, recovery -----------
POSES["tw_load"] = merge(mp.POSES["throw_prep"], A((0.9, -0.1, -0.35)), Ar((0.35, 0.8, 0.5), 0), cloth(-14, 22, 8, 10), tail(-2, 14, 4, 22))
POSES["tw_anticip"] = merge(
    {"__root__": ((0, 0.05, -0.08), (-2, 0, 0)), "UpperTorso": D(-1, 0, -10), "Head": D(0, 0, 8)},
    A((0.82, -0.1, -0.3)),
    Ar((0.5, 0.55, 0.2)),
    cloth(-4, 8, 4, 4),
    tail(0, 6, 2, 10),
)
POSES["tw_release"] = merge(mp.POSES["tangle_wrap"], A((0.85, 0.4, -0.3)), Ar((0.2, -0.95, 0.25), 0), cloth(22, 12, 18, 8), tail(16, -18, 18, 10))
POSES["tw_follow"] = merge(
    mp.POSES["tangle_wrap"], A((0.85, 0.4, -0.3)), Ar((0.15, -0.98, 0.2), 0), {"UpperTorso": D(10, 0, 40), "Head": D(-8, 0, -30)}, cloth(24, 14, 20, 8), tail(22, -24, 24, 18)
)
POSES["tw_wobble"] = merge(
    {"__root__": ((0, -0.15, 0.1), (10, 0, 0)), "UpperTorso": D(7, 0, 18), "Head": D(-4, 0, 0)},
    A((0.85, 0.2, -0.45)),
    Ar((0.3, -0.85, -0.3)),
    L((0, -0.45, -0.89), (0, -0.05, -1.0)),
    R((0, 0.3, -0.95), (0, 0.4, -0.92)),
    cloth(20, 12, 14, 6),
    tail(8, -10, 10, 8),
)

# ---- Select (shy -> proud with a stiff little wave) ------------------------------------------------------------------
POSES["select_a"] = merge(
    {"__root__": ((0, 0, -0.06), (4, 0, 0)), "UpperTorso": D(10, 0, -9), "Head": D(16, 4, 22)},
    A((0.5, -0.32, -0.8)),
    Ar((0.5, -0.32, -0.8)),
    cloth(12, 0, 8, 0),
    tail(-8, 24, -10, 34),
)
POSES["select_b"] = merge(
    {"UpperTorso": D(-6, 0, 7), "Head": D(-9, -4, 0), "LowerTorso": D(0, 0, -3)},
    A((0.82, -0.2, -0.48)),
    Ar((0.78, -0.32, -0.1)),
    cloth(2, 8, -4, 12),
    tail(6, -8, 6, -14),
)
POSES["select_c"] = merge(POSES["select_b"], {"RightHand": D(0, -26, 12), "RightLowerArm": D(-6, -6, 0)}, cloth(4, 10, -6, 14))

# ---- Ready (once): crouch, hop, stiff landing, chest-out nod ---------------------------------------------------------------
POSES["ready_crouch"] = merge(
    {"__root__": ((0, 0, -0.38), (8, 0, 0)), "UpperTorso": D(10, 0, 0), "Head": D(-4, 0, 0)},
    L((0, -0.35, -0.94), (0, 0.3, -0.95)),
    R((0, -0.35, -0.94), (0, 0.3, -0.95)),
    A((0.75, 0.3, -0.5)),
    Ar((0.75, 0.3, -0.5)),
    cloth(-8, 6),
    tail(-8, 0, -10, 0),
)
POSES["ready_hop"] = merge(
    {"__root__": ((0, 0, 0.45), (-4, 0, 0)), "UpperTorso": D(-6, 0, 0), "Head": D(-8, 0, 0)},
    L((0, 0.1, -1.0), (0, 0.6, -0.8)),
    R((0, 0.1, -1.0), (0, 0.6, -0.8)),
    A((0.8, -0.4, 0.3)),
    Ar((0.8, -0.4, 0.3)),
    cloth(-22, 24),
    tail(20, 0, 24, 0),
)
POSES["ready_land"] = merge(
    {"__root__": ((0, 0, -0.3), (6, 0, 0)), "UpperTorso": D(8, 0, 0), "Head": D(-2, 0, 0)},
    L((0, -0.45, -0.89), (0, 0.4, -0.92)),
    R((0, -0.45, -0.89), (0, 0.4, -0.92)),
    A((0.78, 0.15, -0.6)),
    Ar((0.78, 0.15, -0.6)),
    cloth(14, 8),
    tail(-6, 0, -8, 0),
)
POSES["ready_proud"] = merge(
    {"UpperTorso": D(-8, 0, 3), "Head": D(-12, -3, -6), "LowerTorso": D(0, 0, -2)},
    A((0.84, -0.15, -0.5)),
    Ar((0.84, -0.15, -0.5)),
    cloth(3, 8),
    tail(6, 6, 8, 12),
)
POSES["ready_nod"] = merge(POSES["ready_proud"], {"Head": D(2, -3, -6), "UpperTorso": D(-4, 0, 3)}, cloth(8, 4), tail(0, -4, 2, -8))

# ---- TopKeepers (loop): proud wobble on the podium, hands tucked behind, chin up, tail in a tidy curl ------------------
POSES["top_a"] = merge(
    {"UpperTorso": D(-7, 4, 3), "LowerTorso": D(0, -3, 0), "Head": D(-13, -6, -8)},
    A((0.55, 0.4, -0.72)),
    Ar((0.55, 0.4, -0.72)),
    cloth(2, 5, -4, 8),
    tail(14, 6, 18, 0),
)
POSES["top_b"] = merge(
    {"__root__": ((0, 0, 0.05), (0, 0, 0)), "UpperTorso": D(-8, -4, -3), "LowerTorso": D(0, 3, 0), "Head": D(-14, 6, 8)},
    A((0.55, 0.4, -0.72)),
    Ar((0.55, 0.4, -0.72)),
    cloth(-3, 8, 3, 5),
    tail(14, -6, 18, 0),
)

# ---- Mastery (once): a verdigris bead appears on the sash; the Mummy admires it with its one eye ------------------------
POSES["mastery_a"] = merge(
    {"__root__": ((0, 0, 0.1), (0, 0, 0)), "UpperTorso": D(-2, 0, 0), "Head": D(-2, 0, 0)},
    A((0.7, -0.2, -0.65)),
    Ar((0.8, -0.2, -0.55)),
    cloth(-10, 12),
    tail(10, 0, 14, 0),
)
POSES["mastery_b"] = merge(
    {"UpperTorso": D(8, 0, 6), "Head": D(26, 8, 14)},
    A((0.5, -0.5, -0.7)),
    Ar((0.8, -0.2, -0.55)),
    cloth(8, 4),
    tail(-4, 8, -6, 14),
)
POSES["mastery_c"] = merge(
    {"__root__": ((0, 0, 0.06), (0, 0, 0)), "UpperTorso": D(-8, -3, -6), "Head": D(-12, -5, -8)},
    A((0.5, -0.5, -0.7)),
    Ar((0.85, -0.1, -0.5)),
    cloth(-6, 14),
    tail(16, -8, 20, -10),
)


mp.POSES.update(POSES)
apply = mp.apply
