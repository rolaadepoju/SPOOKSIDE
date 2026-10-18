"""Animation key poses for the Slime (run inside Blender, never saves). Extends slime_poses.POSES.

THE DRIPPY MENACE: a heavy goo that moves as one mass. Conventions as slime_poses.py (Blender world, -Y forward, +X left,
+rx pitches forward, bone TRANSLATION instead of scale). Legs live in the puddle, so leg bones drive the skirt: a lobe
slides forward (UpperLeg/LowerLeg/Foot translated toward -Y) while the other is dragged back, never a humanoid stride.
"""

import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import slime_poses as sp  # noqa: E402
from mathutils import Vector as V  # noqa: E402

S = sp.S
P = sp.POSES

UPPER = {
    "UpperTorso", "Head", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand",
    "X_Curl", "X_Drip_Lip", "X_Drip_Hand", "X_Goo_Belly", "X_Goo_Back",
}
CURL = {"X_Curl"}
DRIPS = {"X_Drip_Lip", "X_Drip_Hand", "X_Drip_Hip"}
HEADB = {"Head"}


def legs(l_dy=0.0, r_dy=0.0, spread=0.0, l_rx=0.0, r_rx=0.0):
    """Lobe slide: left/right leg chains slide along Y (negative = forward) and spread along X."""
    out = {}
    for side, dy, sx, rx in (("Left", l_dy, spread, l_rx), ("Right", r_dy, -spread, r_rx)):
        out[side + "UpperLeg"] = S(r=(rx, 0, 0), t=(sx, dy, 0))
        out[side + "LowerLeg"] = S(t=(sx * 0.5, dy * 0.9, 0))
        out[side + "Foot"] = S(t=(sx * 0.8, dy * 1.15, 0))
    return out


def mirror_run(spec):
    """Mirror a run pose across the sagittal plane (legs, torso, goo; the left nub arm is posed explicitly)."""
    out = {}
    for bone, val in spec.items():
        if "Arm" in bone or "Hand" in bone or bone.startswith("__reach"):
            continue
        name = bone.replace("Left", "@").replace("Right", "Left").replace("@", "Right")
        out[name] = sp._mirror(val)
    return out


# ---- IDLE: slow asymmetric wobble; the curl and drips follow through on their own (lagged) tracks ------------------
P["idle_a"] = {
    "UpperTorso": S(r=(1.0, 3.0, 2.0), t=(0.08, 0.0, 0.0)),
    "Head": S(r=(-1.0, -1.5, -3.0)),
    "X_Curl": (-4, 3, 0), "X_Drip_Lip": (2, 0, 2), "X_Drip_Hand": (-3, 0, 0), "X_Drip_Hip": (2, 0, -2),
    "X_Goo_Belly": S(t=(0, 0.05, 0.0)), "X_Goo_Back": S(t=(0, -0.05, 0.0)),
}
P["idle_b"] = {
    "UpperTorso": S(r=(-1.5, -2.5, -3.5), t=(-0.12, 0.05, -0.28)),
    "Head": S(r=(2.0, 2.5, 4.0), t=(0, 0, -0.1)),
    "X_Curl": (7, -5, 3), "X_Drip_Lip": (-3, 0, -3), "X_Drip_Hand": (5, 0, 2), "X_Drip_Hip": (-3, 0, 3),
    "X_Goo_Belly": S(t=(0, -0.22, -0.05)), "X_Goo_Back": S(t=(0, 0.14, 0.0)),
    **legs(0.0, 0.05, 0.14),
}
P["idle_c"] = {
    "UpperTorso": S(r=(2.5, 1.0, 5.0), t=(0.05, -0.12, 0.12)),
    "Head": S(r=(-2.0, 1.0, -5.0), t=(0, 0, 0.06)),
    "X_Curl": (-9, 2, -2), "X_Drip_Lip": (4, 0, 3), "X_Drip_Hand": (-6, 0, -2), "X_Drip_Hip": (4, 0, 0),
    "X_Goo_Belly": S(t=(0, 0.1, 0.05)), "X_Goo_Back": S(t=(0, -0.1, 0.0)),
    **legs(-0.1, 0.0, -0.05),
}

# ---- RUN: goo locomotion. The body leads (stretched forward), the mass gathers and catches up --------------------
run_reach = {  # between contacts: the whole mass lunges forward and is stretched long, weight over the leading lobe
    "UpperTorso": S(r=(18, -3, -6), t=(0.25, -1.25, -0.1)),
    "Head": S(r=(-12, 0, 5), t=(0, -0.8, 0.1)),
    "LowerTorso": S(r=(5, 0, 0), t=(0.1, -0.4, 0.05)),
    "X_Curl": (-26, 4, 0), "X_Drip_Lip": (-10, 0, 0), "X_Drip_Hand": (-10, 0, 0), "X_Drip_Hip": (-12, 0, 0),
    "X_Goo_Belly": S(t=(0, 0.45, 0.15)), "X_Goo_Back": S(t=(0, -0.3, 0.15)),
    **legs(-1.5, 0.9, 0.1),
    "LeftUpperArm": S(aim=(0.85, 0.5, 0.3), ext=0.3), "LeftLowerArm": S(aim=(0.8, 0.6, 0.15), ext=0.5),
    "LeftHand": S(aim=(0.6, 0.8, 0.0)),
}
run_gather = {  # contact (Footstep): the mass slams down and spreads, weight dropped to the leading side
    "UpperTorso": S(r=(10, 7, 6), t=(0.5, -0.5, -1.5)),
    "Head": S(r=(4, -3, -3), t=(0, -0.3, -0.65)),
    "LowerTorso": S(r=(3, 0, 0), t=(0.1, -0.1, -0.15)),
    "X_Curl": (22, -4, 0), "X_Drip_Lip": (12, 0, 0), "X_Drip_Hand": (12, 0, 0), "X_Drip_Hip": (13, 0, 0),
    "X_Goo_Belly": S(t=(0, -0.7, -0.1)), "X_Goo_Back": S(t=(0, 0.65, -0.1)),
    **legs(-0.5, -0.2, 0.75),
    "LeftUpperArm": S(aim=(1.0, -0.1, 0.4), ext=0.4), "LeftLowerArm": S(aim=(0.9, 0.1, 0.15), ext=0.4),
    "LeftHand": S(aim=(0.7, 0.4, 0.0)),
}
_ARMKEYS = ("LeftUpperArm", "LeftLowerArm", "LeftHand")
P["run_reach_l"] = run_reach
P["run_gather_l"] = run_gather
P["run_reach_r"] = {**mirror_run(run_reach), **{k: run_reach[k] for k in _ARMKEYS}}
P["run_gather_r"] = {**mirror_run(run_gather), **{k: run_gather[k] for k in _ARMKEYS}}

# ---- CARRY: the mass stands tall, both arms cup the pumpkin; breathing, goo shifts, curl and drips follow ---------
_carry = P["carry"]


def carry_variant(tz, ry, rz, head, curl, belly):
    p = dict(_carry)
    p["UpperTorso"] = S(r=(-4, ry, rz), t=(0, -0.1, tz))
    p["Head"] = S(r=(-4 + head[0], head[1], head[2]), t=(0, -0.2, -0.05))
    p["X_Curl"] = curl
    p["X_Goo_Belly"] = S(t=(0, belly, 0))
    p["X_Goo_Back"] = S(t=(0, -belly * 0.6, 0))
    p["X_Drip_Lip"] = (curl[0] * 0.5, 0, curl[2])
    p["X_Drip_Hand"] = (-curl[0] * 0.4, 0, 0)
    return p


P["carry_a"] = carry_variant(0.95, 2.5, 2.0, (0, -1, -3), (-12, 3, 0), 0.0)
P["carry_b"] = carry_variant(0.75, -2.5, -2.5, (1, 2, 3), (-3, -4, 2), -0.2)
P["carry_c"] = carry_variant(1.05, 1.0, 3.0, (-1, 1, -4), (-18, 2, -2), 0.12)


def carryrun(run, carry):
    spec = dict(run)
    ut = run["UpperTorso"]
    r, t = ut["r"], ut["t"]
    # damp the lean (the pumpkin is held up front); keep the carry head and both reaching arms
    spec["UpperTorso"] = S(r=(r[0] * 0.35 - 3, r[1], r[2] * 0.6), t=(t[0] * 0.6, t[1] * 0.35, 0.6 + t[2] * 0.25))
    for k in ("Head", "X_Curl", "__reach_Left", "__reach_Right"):
        spec[k] = carry[k]
    hr = carry["Head"]["r"]
    spec["Head"] = S(r=hr, t=(0, -0.1, -0.35))
    for k in _ARMKEYS:
        spec.pop(k, None)
    return spec


for _k in ("reach", "gather"):
    for _s in ("l", "r"):
        P[f"carryrun_{_k}_{_s}"] = carryrun(P[f"run_{_k}_{_s}"], _carry)

# ---- SLUDGE SLIDE (DEV / ANIMATION PREVIEW, in place): squash, directional forward smear, wobbling recovery --------
_slide = P["sludge_slide"]
P["slide_squash"] = {
    "LowerTorso": S(t=(0, 0.0, -0.1)),
    "UpperTorso": S(r=(10, 0, 0), t=(0, 0.2, -1.55)),
    "Head": S(r=(4, 0, 0), t=(0, 0.1, -1.0)),
    "X_Curl": (22, 0, 0), "X_Drip_Lip": (10, 0, 0), "X_Drip_Hand": (10, 0, 0), "X_Drip_Hip": (12, 0, 0),
    "X_Goo_Belly": S(t=(0, -0.8, -0.1)), "X_Goo_Back": S(t=(0, 0.8, -0.1)),
    **legs(0.2, 0.2, 0.8),
    "LeftUpperArm": S(aim=(1.0, -0.1, 0.35), ext=0.5), "LeftLowerArm": S(aim=(1.0, -0.1, 0.1), ext=0.6),
    "LeftHand": S(aim=(1.0, 0.0, 0.0)),
    "__reach_Right": {"T": V((-4.5, -0.3, 2.2)), "elbow": V((-3.0, -0.2, 2.7)), "cup": V((-1.0, 0.0, -0.1))},
}


def slide(ry, rz, smear, belly):
    p = dict(_slide)
    p["LowerTorso"] = S(t=(0, -0.6, -0.2))
    p["UpperTorso"] = S(r=(47, ry, rz), t=(0, -1.6, -1.75))
    p["Head"] = S(r=(-30, 0, 0), t=(0, -0.8, -0.55))
    p["X_Curl"] = (-34, 0, 0)
    p["X_Drip_Lip"] = (-40, 0, 0)
    p["X_Drip_Hand"] = (-40, 0, 0)
    p["X_Drip_Hip"] = (-55, 0, 0)
    p["X_Goo_Back"] = S(t=(0, smear, -0.5))
    p["X_Goo_Belly"] = S(t=(0, belly, -0.3))
    p.update(legs(-1.1, -0.9 + smear * 0.3, 0.3))
    return p


P["slide_a"] = slide(6, 5, 0.3, -0.2)
P["slide_b"] = slide(-6, -5, 0.7, -0.45)
P["slide_c"] = slide(3, 2, 0.5, -0.3)
P["slide_rise"] = {  # recovery overshoot: the smeared mass snaps back up and over-stretches
    "UpperTorso": S(r=(-8, 3, -3), t=(0, 0.1, 0.8)),
    "Head": S(r=(-6, 0, 2), t=(0, 0, 0.6)),
    "X_Curl": (14, 0, 0), "X_Drip_Lip": (14, 0, 0), "X_Drip_Hand": (12, 0, 0), "X_Drip_Hip": (14, 0, 0),
    "X_Goo_Belly": S(t=(0, 0.3, 0.1)), "X_Goo_Back": S(t=(0, -0.3, 0.1)),
    **legs(0.2, 0.2, -0.25),
    "LeftUpperArm": S(aim=(0.5, 0.3, 0.8), ext=0.3), "LeftLowerArm": S(aim=(0.4, 0.2, 0.9), ext=0.4),
}
P["slide_sag"] = {
    "UpperTorso": S(r=(6, -3, 3), t=(0, -0.3, -0.7)),
    "Head": S(r=(3, 0, -3), t=(0, -0.1, -0.3)),
    "X_Curl": (-20, 0, 0), "X_Drip_Lip": (-10, 0, 0), "X_Drip_Hand": (-10, 0, 0), "X_Drip_Hip": (-8, 0, 0),
    "X_Goo_Belly": S(t=(0, -0.4, 0.0)), "X_Goo_Back": S(t=(0, 0.3, 0.0)),
    **legs(-0.1, -0.1, 0.4),
}
P["slide_wobble"] = {
    "UpperTorso": S(r=(-2, -2, 3), t=(0, 0.05, 0.25)),
    "Head": S(r=(1, 0, -2), t=(0, 0, 0.1)),
    "X_Curl": (6, 0, 0), "X_Drip_Lip": (5, 0, 0), "X_Drip_Hand": (4, 0, 0), "X_Drip_Hip": (4, 0, 0),
    "X_Goo_Belly": S(t=(0, 0.1, 0.0)), "X_Goo_Back": S(t=(0, -0.1, 0.0)),
}

# ---- presentation: Select / Ready / TopKeepers / Mastery -----------------------------------------------------------
P["select_a"] = {
    "UpperTorso": S(r=(7, 3, -7), t=(0.2, -0.45, -0.2)),
    "Head": S(r=(-5, -5, 12), t=(0, -0.2, 0.0)),
    "X_Curl": (10, 5, 4), "X_Drip_Lip": (5, 0, 4), "X_Drip_Hand": (-6, 0, 0), "X_Drip_Hip": (5, 0, 0),
    "X_Goo_Belly": S(t=(0, -0.3, 0.0)), "X_Goo_Back": S(t=(0, 0.2, 0.0)),
    **legs(-0.35, 0.1, 0.25),
    "LeftUpperArm": S(aim=(0.7, -0.6, 0.55), ext=0.6), "LeftLowerArm": S(aim=(0.35, -0.75, 0.7), ext=0.9),
    "LeftHand": S(aim=(0.1, -0.5, 0.9)),
    "__reach_Right": {"T": V((-2.5, -1.9, 4.9)), "elbow": V((-3.5, -1.2, 3.8)), "cup": V((0.4, -0.2, 0.9))},
}
P["select_b"] = {
    "UpperTorso": S(r=(2, -4, 8), t=(-0.25, -0.1, 0.2)),
    "Head": S(r=(3, 6, -14), t=(0, 0, 0.1)),
    "X_Curl": (-10, -5, -4), "X_Drip_Lip": (-4, 0, -4), "X_Drip_Hand": (6, 0, 0), "X_Drip_Hip": (-4, 0, 0),
    "X_Goo_Belly": S(t=(0, 0.1, 0.1)), "X_Goo_Back": S(t=(0, -0.1, 0.0)),
    **legs(0.1, -0.3, -0.1),
    "LeftUpperArm": S(aim=(1.0, 0.1, 0.3), ext=0.5), "LeftLowerArm": S(aim=(1.0, 0.1, 0.45), ext=0.7),
    "LeftHand": S(aim=(0.8, 0.0, 0.7)),
}
P["ready_squash"] = dict(P["squash"])
P["ready_up"] = dict(P["stretch"])
P["ready_a"] = {
    "UpperTorso": S(r=(-6, 0, 0), t=(0, -0.2, 0.45)),
    "Head": S(r=(-6, 0, 0), t=(0, -0.2, 0.25)),
    "X_Curl": (-20, 0, 0), "X_Drip_Lip": (-6, 0, 0), "X_Drip_Hand": (-6, 0, 0), "X_Drip_Hip": (-6, 0, 0),
    "X_Goo_Belly": S(t=(0, 0.25, 0.0)), "X_Goo_Back": S(t=(0, -0.2, 0.0)),
    "LeftUpperArm": S(aim=(1.0, -0.3, 0.5), ext=0.6), "LeftLowerArm": S(aim=(1.0, -0.3, 0.35), ext=0.9),
    "LeftHand": S(aim=(1.0, -0.2, 0.3)),
    "__reach_Right": {"T": V((-4.8, -0.7, 4.7)), "elbow": V((-3.1, -0.3, 4.0)), "cup": V((-1.0, -0.1, 0.2))},
}
P["top_a"] = {
    "UpperTorso": S(r=(-5, 3, 3), t=(0.1, -0.15, 0.55)),
    "Head": S(r=(-6, 0, -4), t=(0, -0.1, 0.3)),
    "X_Curl": (-22, 4, 0), "X_Drip_Lip": (-6, 0, 3), "X_Drip_Hand": (-8, 0, 0), "X_Drip_Hip": (-6, 0, 0),
    "X_Goo_Belly": S(t=(0, 0.3, 0.1)), "X_Goo_Back": S(t=(0, -0.25, 0.0)),
    "LeftUpperArm": S(aim=(0.55, -0.2, 0.85), ext=0.5), "LeftLowerArm": S(aim=(0.4, -0.2, 0.95), ext=0.7),
    "LeftHand": S(aim=(0.2, -0.1, 1.0)),
    "__reach_Right": {"T": V((-2.2, -1.9, 5.3)), "elbow": V((-3.4, -1.2, 4.0)), "cup": V((0.3, -0.3, 0.9))},
}
P["top_b"] = {
    "UpperTorso": S(r=(2, -3, -4), t=(-0.1, -0.2, -0.45)),
    "Head": S(r=(3, 0, 5), t=(0, -0.1, -0.2)),
    "X_Curl": (14, -4, 0), "X_Drip_Lip": (8, 0, -3), "X_Drip_Hand": (9, 0, 0), "X_Drip_Hip": (8, 0, 0),
    "X_Goo_Belly": S(t=(0, -0.4, -0.1)), "X_Goo_Back": S(t=(0, 0.35, 0.0)),
    **legs(0.0, 0.0, 0.45),
    "LeftUpperArm": S(aim=(0.7, -0.3, 0.6), ext=0.5), "LeftLowerArm": S(aim=(0.55, -0.3, 0.8), ext=0.6),
    "LeftHand": S(aim=(0.3, -0.2, 1.0)),
    "__reach_Right": {"T": V((-2.2, -1.9, 5.0)), "elbow": V((-3.4, -1.2, 3.9)), "cup": V((0.3, -0.3, 0.9))},
}
P["mastery_a"] = {**P["stretch"], "Head": S(t=(0, 0, 0.9), r=(-10, 0, 0)), "X_Curl": (-22, 0, 0)}
P["mastery_b"] = {
    **P["squash"],
    "UpperTorso": S(t=(0, -0.1, -1.25), r=(8, 0, 0)),
    "X_Drip_Lip": (14, 0, 0), "X_Drip_Hand": (14, 0, 0), "X_Drip_Hip": (14, 0, 0),
}
P["mastery_c"] = {**P["stretch"], "UpperTorso": S(t=(0, 0, 0.7), r=(-3, 2, 3)), "Head": S(t=(0, 0, 0.55), r=(-2, 0, -4))}

# tall pose with the arms only as far as the mass can feed them (a lower reach and a taller torso: less goo is pulled out of
# the shoulder, so no thin sheet trails behind the raised arm)
_st = dict(P["stretch"])
_st["UpperTorso"] = S(t=(0, 0, 1.5))
_st["Head"] = S(t=(0, 0, 1.1), r=(-4, 0, 0))
_st["__reach_Left"] = {"T": V((0.95, -0.3, 7.6)), "bow": V((0.6, -0.1, 0.0)), "cup": V((0.0, 0.0, 1.0))}
_st["__reach_Right"] = {"T": V((-0.95, -0.3, 7.6)), "elbow": V((-2.6, -0.5, 6.0)), "cup": V((0.0, 0.0, 1.0))}
P["ready_up"] = _st
P["mastery_a"] = {**_st, "Head": S(t=(0, 0, 1.1), r=(-10, 0, 0)), "X_Curl": (-22, 0, 0)}
P["mastery_c"] = {**_st, "UpperTorso": S(t=(0, 0, 1.25), r=(-3, 2, 3)), "Head": S(t=(0, 0, 0.9), r=(-2, 0, -4))}
