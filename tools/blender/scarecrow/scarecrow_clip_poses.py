"""Ability / presentation key poses of the Scarecrow clips (run inside Blender, never saves).

Imports scarecrow_anim_poses (idle, run, carry, floor lock, crow offset) and adds the Crow Scatter DEV / ANIMATION
PREVIEW poses (gameplay PROPOSED, not implemented) and the Select / Ready / TopKeepers / Mastery poses.
"""

import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import scarecrow_anim_poses as ap  # noqa: E402
from scarecrow_anim_poses import D, V, apply_clip_pose, arms, idle, legs, merge  # noqa: E402,F401

POSES = ap.POSES
UPPER = ap.UPPER

CROUCH_LEGS = legs((0.06, -0.5, -0.86), (0.02, 0.5, -0.86), fl=(0.0, -0.95, -0.2))


def chest_hands(spread=0.5):
    return {
        "__ik_L__": (V((spread, -0.95, 3.55)), V((1.0, 0.5, 0.2)), 1.0),
        "__ik_R__": (V((-spread, -0.95, 3.45)), V((-1.0, 0.5, 0.2)), 1.0),
    }


POSES.update({
    # anticipation: shoulders hunched over, arms gathered in to the chest, body coiled back to the left, crow crouching
    "scatter_gather": merge(
        {"__root__": ((0, 0, 0), (0, 0, 0)), "LowerTorso": D(0, 0, -9), "UpperTorso": D(22, -3, 16), "Head": D(-8, 6, -22), "__crow__": ((-0.1, 0.1, -0.12), (34, 0, 4)), "__ground__": 0.0},
        CROUCH_LEGS, chest_hands(0.5),
    ),
    # the last tight beat before the release: even more coiled, a tremble
    "scatter_gather2": merge(
        {"LowerTorso": D(0, 0, -12), "UpperTorso": D(26, -4, 21), "Head": D(-10, 8, -26), "__crow__": ((-0.14, 0.14, -0.2), (44, 0, 6)), "__ground__": 0.0},
        legs((0.07, -0.55, -0.83), (0.02, 0.58, -0.81), fl=(0.0, -0.95, -0.2)), chest_hands(0.35),
    ),
    # the sweep: arms most of the way open, torso whipping through, the crow leaves the perch
    "scatter_sweep": merge(
        {"LowerTorso": D(0, 0, 4), "UpperTorso": D(-4, 0, -8), "Head": D(-14, 0, 10), "__crow__": ((0.5, -1.0, 1.0), (-35, 0, -14)), "__ground__": 0.1},
        legs((0.1, -0.35, -0.93), (0.05, 0.3, -0.95), fl=(0.0, -0.95, -0.2)),
        arms((0.85, -0.2, 0.2), (0.9, -0.1, 0.3), (0.88, -0.05, 0.4)),
    ),
    # the readable release frame: arms flung wide, chest open, chin up (a caw), crow airborne well clear of the head
    "scatter_open": merge(
        {"LowerTorso": D(0, 0, 3), "UpperTorso": D(-15, 0, -6), "Head": D(-24, 0, 8), "__crow__": ((0.9, -2.4, 2.1), (-48, 0, -18)), "__ground__": 0.12},
        legs((0.14, -0.3, -0.94), (0.06, 0.25, -0.97), fl=(0.0, -0.95, -0.2)),
        arms((0.95, 0.02, 0.28), (0.95, 0.0, 0.3), (0.92, 0.0, 0.4)),
    ),
    # the hold: arms drift, the crow is farthest out (the flock flies on as VFX later)
    "scatter_peak": merge(
        {"LowerTorso": D(0, 0, 2), "UpperTorso": D(-12, 0, -4), "Head": D(-20, 0, 6), "__crow__": ((1.4, -3.4, 2.7), (-60, 0, -26)), "__ground__": 0.1},
        legs((0.12, -0.32, -0.94), (0.05, 0.28, -0.96), fl=(0.0, -0.95, -0.2)),
        arms((0.93, 0.0, 0.18), (0.94, 0.0, 0.2), (0.9, 0.0, 0.25)),
    ),
    # recovery: the arms drop limp past neutral (overshoot), shoulders slump, the crow is gliding back
    "scatter_settle": merge(
        {"LowerTorso": D(0, 0, -2), "UpperTorso": D(12, 0, 3), "Head": D(8, -8, 6), "__crow__": ((0.7, -1.4, 1.5), (-20, 0, 12)), "__ground__": 0.0},
        legs((0.07, -0.35, -0.93), (0.02, 0.35, -0.93), fl=(0.0, -0.95, -0.2)),
        arms((0.35, -0.12, -0.93), (0.3, -0.15, -0.94), (0.2, -0.1, -0.97)),
    ),
    # the crow lands with a bounce and a shake
    "scatter_land": merge(
        {"LowerTorso": D(0, 0, 0), "UpperTorso": D(6, 2, 0), "Head": D(8, -10, 8), "__crow__": ((0.0, 0.0, -0.1), (22, 0, -4)), "__ground__": 0.0},
        legs((0.05, -0.12, -0.99), (0.03, 0.1, -0.99), fl=(0.0, -0.95, -0.25)),
        arms((0.3, -0.05, -0.95), (0.25, -0.05, -0.97), (0.2, -0.05, -0.97)),
    ),
})

# presentation rest: the idle with the head tipped back so the low brim clears the face (these clips are seen from the front)
POSES["pres_a"] = idle((4, 3, 2), (-10, -6, 7), (-4, 0, 0), (-8, 0, 0), (3, 0, 0), (6, 0, 0), ((0, 0, 0), (0, 0, 0)), hip=1, lleg=3)

# ---------------------------------------------------------------- select / ready / top keepers / mastery (presentation clips)
HAT_TIP = V((-1.25, -1.45, 5.15))
POSES.update({
    # the slouch: head cocked far over, one arm swinging, crow pecking
    "select_a": idle((-5, 6, 9), (-9, -7, 14), (-6, 0, 0), (-12, 0, 0), (8, 0, 0), (14, 0, 0), ((0, 0, 0), (0, 0, 0)), hip=3, lleg=4),
    "select_a2": idle((-6, 4, 6), (-9, -8, 16), (-3, 0, 0), (-6, 0, 0), (12, 0, 0), (18, 0, 0), ((-0.05, -0.1, -0.12), (36, 0, 8)), hip=3, lleg=4),
    # the unfolding: draws up tall like a rickety ladder, tips the hat with the right hand, crow ruffled
    "select_b": {
        "__root__": ((0, 0, 0.0), (0, 0, 0)), "UpperTorso": D(-4, -3, -8), "Head": D(-6, 14, -10), "__crow__": ((-0.05, 0.05, 0.12), (-10, 4, 8)), "__ground__": 0.0,
        "LeftUpperArm": D(-4, 0, 0), "LeftLowerArm": D(-8, 0, 0), "__ik_R__": (HAT_TIP, V((-1, 0.3, 0.6)), 1.0),
        "LeftUpperLeg": D(2, 0, 0), "LeftLowerLeg": D(-3, 0, 0),
    },
    "select_b2": {
        "UpperTorso": D(-5, -3, -10), "Head": D(-8, 16, -12), "__crow__": ((-0.1, 0.08, 0.15), (-16, -4, 10)), "__ground__": 0.0,
        "LeftUpperArm": D(-2, 0, 0), "LeftLowerArm": D(-5, 0, 0), "__ik_R__": (HAT_TIP + V((0.1, 0.1, 0.12)), V((-1, 0.3, 0.6)), 1.0),
        "LeftUpperLeg": D(2, 0, 0), "LeftLowerLeg": D(-3, 0, 0),
    },
    # ready: coil down ...
    "ready_a": merge(
        {"LowerTorso": D(0, 0, -5), "UpperTorso": D(14, 0, 8), "Head": D(-10, -8, -10), "__crow__": ((0, 0, -0.1), (24, 0, 0)), "__ground__": 0.0},
        CROUCH_LEGS, arms((0.4, -0.35, -0.85), (0.35, -0.4, -0.84), (0.3, -0.3, -0.9)),
    ),
    # ... and spring up tall: arms out and down, chin up, the crow caws (pitch up)
    "ready_b": merge(
        {"LowerTorso": D(0, 0, 3), "UpperTorso": D(-9, 0, -5), "Head": D(-20, 0, 8), "__crow__": ((0.1, 0, 0.45), (-30, 0, 10)), "__ground__": 0.1},
        legs((0.04, -0.08, -0.99), (0.02, 0.06, -0.99), fl=(0.0, -0.95, -0.25)),
        arms((0.8, 0.0, -0.45), (0.8, 0.0, -0.4), (0.7, 0.0, -0.4)),
    ),
    # a limb-shake: the loose arms rattle
    "ready_c": merge(
        {"UpperTorso": D(3, 0, 6), "Head": D(-5, 10, -12), "__crow__": ((0.0, 0, 0.1), (6, 0, -6)), "__ground__": 0.0},
        arms((0.45, 0.25, -0.86), (0.4, 0.2, -0.89), (0.35, 0.2, -0.9), ra=(-0.6, -0.3, -0.74), rla=(-0.55, -0.35, -0.76), rhand=(-0.5, -0.3, -0.8)),
    ),
    # top keepers: a lanky puppet cheer. left arm high, right arm slack, hips swaying
    "top_a": merge(
        {"__root__": ((0.06, 0, 0), (0, 0, 0)), "LowerTorso": D(0, 0, 4), "UpperTorso": D(-4, 4, -6), "Head": D(-12, -12, 10), "__crow__": ((0, 0, 0.0), (0, 0, 0)), "__ground__": 0.0},
        legs((0.08, -0.2, -0.97), (0.04, 0.25, -0.97), ur=(-0.12, 0.05, -0.99), lr=(-0.06, 0.1, -0.99), fl=(0.0, -0.95, -0.2)),
        {"LeftUpperArm": (0.45, 0.0, 0.89), "LeftLowerArm": (0.3, -0.1, 0.95), "LeftHand": (0.15, -0.1, 0.98),
         "RightUpperArm": (-0.5, -0.05, -0.86), "RightLowerArm": (-0.45, -0.1, -0.89), "RightHand": (-0.35, -0.1, -0.93)},
    ),
    "top_hop": merge(
        {"__root__": ((0, 0, 0), (0, 0, 0)), "LowerTorso": D(0, 0, 0), "UpperTorso": D(-6, 0, 0), "Head": D(-14, 0, 0), "__crow__": ((0, 0, 0.42), (-25, 0, 0)), "__ground__": 0.22},
        legs((0.08, -0.15, -0.98), (0.04, 0.35, -0.93), fl=(0.0, -0.95, -0.35)),
        arms((0.5, 0.05, 0.86), (0.4, 0.0, 0.92), (0.3, 0.0, 0.95), ra=(-0.5, 0.05, 0.86), rla=(-0.4, 0.0, 0.92), rhand=(-0.3, 0.0, 0.95)),
    ),
    # mastery: the rigid scarecrow pose, then the crow hops onto the hat and the head tilts back, delighted
    "mastery_a": merge(
        {"UpperTorso": D(-4, 0, 0), "Head": D(-11, 0, 0), "__crow__": ((0, 0, 0.05), (0, 0, 0)), "__ground__": 0.0},
        arms((0.99, 0.0, 0.1), (1.0, 0.0, 0.05), (1.0, 0.0, 0.05)),
    ),
    "mastery_hop": merge(
        {"UpperTorso": D(-5, 0, 0), "Head": D(-8, 4, -4), "__crow__": ((-1.1, 0.0, 2.7), (-30, 0, 0)), "__ground__": 0.0},
        arms((0.99, 0.0, 0.1), (1.0, 0.0, 0.1), (1.0, 0.0, 0.05)),
    ),
    "mastery_b": merge(
        {"UpperTorso": D(-6, 0, 0), "Head": D(-14, 6, -8), "__crow__": ((-2.05, 0.0, 2.0), (-8, 0, 0)), "__ground__": 0.05},
        arms((0.99, 0.0, 0.2), (1.0, 0.0, 0.15), (1.0, 0.0, 0.1)),
    ),
    "mastery_c": merge(
        {"UpperTorso": D(2, 0, 4), "Head": D(-6, -10, 12), "__crow__": ((-2.05, 0.0, 2.0), (4, 0, 6)), "__ground__": 0.0},
        arms((0.6, -0.1, -0.5), (0.2, -0.6, -0.75), (0.2, -0.6, -0.75)),
    ),
})
