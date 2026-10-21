"""Scarecrow Monster Collection clips (Coin cosmetics): SocialIdle "Straw Itch", Ready "Field Guard", Pose "Fence-Post Lean".

Background Blender only; the skin .blend is opened and NEVER saved:
  bash tools/blender/run_collection_clips.sh scarecrow

Same engine as mastery_animations.py (scarecrow_clip_poses.apply_clip_pose floors every key, so the shared ground snap is off) and the rig's
X_Crow bone. Everyday moments, no candle-flame arm.
  SS_Scarecrow_Collection_SocialIdle (loop): scratches its side, then behind the head, the crow hops and pecks at the loose straw, a shrug.
  SS_Scarecrow_Collection_Ready (loop): snaps into the classic scarecrow cross, holds a beat, drops into a gangly ready stance, repeats.
  SS_Scarecrow_Collection_Pose (loop hold): leans back as if on a fence post, ankles crossed, one arm out with the crow perched on it, head tipped to the crow.
"""

import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "collection"))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "mastery"))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "presentation"))
sys.path.insert(0, os.path.dirname(HERE))
import collection_common as cc  # noqa: E402
import scarecrow_clip_poses as cp  # noqa: E402
from scarecrow_clip_poses import D, legs, merge  # noqa: E402

P = cp.POSES
STAND = legs((0.05, -0.1, -0.99), (0.02, 0.08, -0.99), fl=(0.0, -0.95, -0.2))
KNEES = legs((0.08, -0.45, -0.89), (0.04, 0.45, -0.89), fl=(0.0, -0.95, -0.2))


def left(u, l, h):
    return {"LeftUpperArm": u, "LeftLowerArm": l, "LeftHand": h}


def right(u, l, h):
    """Right arm given as a RIGHT-side world direction (x negative is outward)."""
    return {"RightUpperArm": u, "RightLowerArm": l, "RightHand": h}


HANG_L = left((0.5, 0.0, -0.87), (0.45, -0.05, -0.89), (0.4, -0.05, -0.9))
HANG_R = right((-0.5, 0.0, -0.87), (-0.45, -0.05, -0.89), (-0.4, -0.05, -0.9))
CROSS_L = left((0.93, 0.0, 0.34), (1.0, 0.0, 0.1), (1.0, 0.0, 0.05))
CROSS_R = right((-0.93, 0.0, 0.34), (-1.0, 0.0, 0.1), (-1.0, 0.0, 0.05))


def crow(dx=0.0, dy=0.0, dz=0.0, rx=0.0, ry=0.0, rz=0.0):
    return {"__crow__": ((dx, dy, dz), (rx, ry, rz))}


def base(ut=(3, 0, 2), head=(6, -8, 6), lo=0.0, root=(0, 0, 0)):
    return {"__root__": (root, (0, 0, 0)), "LowerTorso": D(0, 0, lo), "UpperTorso": D(*ut), "Head": D(*head), "__ground__": 0.0}


# ---- SocialIdle "Straw Itch" ---------------------------------------------------------------------------------------
# scratch the right flank: elbow out and back, the hand works along the ribs
SIDE_A = right((-0.55, 0.25, -0.8), (-0.1, -0.3, -0.95), (0.25, -0.4, -0.88))
SIDE_B = right((-0.55, 0.25, -0.8), (-0.05, -0.45, -0.9), (0.2, -0.5, -0.85))
# scratch behind the head: elbow up and out, the hand goes round the back of the skull
HEAD_A = right((-0.8, 0.1, 0.55), (0.1, 0.55, 0.82), (0.45, 0.55, 0.7))
HEAD_B = right((-0.8, 0.1, 0.55), (0.0, 0.5, 0.86), (0.4, 0.62, 0.68))
P["cs_a"] = merge(P["idle_a"], crow())
P["cs_side_a"] = merge(base((6, 6, -6), (10, 8, -12), 1), STAND, HANG_L, SIDE_A, crow(-0.05, 0, 0, 0, 0, 4))
P["cs_side_b"] = merge(base((7, 8, -8), (11, 10, -14), 1), STAND, HANG_L, SIDE_B, crow(-0.05, 0, 0, 0, 0, 4))
P["cs_between"] = merge(base((3, 2, 0), (8, 0, -4), 0), STAND, HANG_L, HANG_R, crow(0, 0, 0.05, -10, 0, 0))
P["cs_head_a"] = merge(base((0, 0, 4), (6, 0, 16, ), 0), STAND, HANG_L, HEAD_A, crow(0.1, 0, 0.05, -4, 0, 6))
P["cs_head_b"] = merge(base((1, 0, 5), (8, 0, 20), 0), STAND, HANG_L, HEAD_B, crow(0.1, 0, 0.05, -4, 0, 6))
# the crow hops on the loose straw: a hop up, then pecks at the shoulder seam
P["cs_crow_hop"] = merge(base((3, 0, 4), (4, -14, 10), 0), STAND, HANG_L, HANG_R, crow(-0.35, -0.1, 0.55, -35, 0, 12))
P["cs_peck"] = merge(base((4, -2, 3), (8, -22, 8), 0), STAND, HANG_L, HANG_R, crow(-0.25, -0.1, -0.12, 42, 0, 8))
P["cs_peck_up"] = merge(base((4, -2, 3), (8, -22, 8), 0), STAND, HANG_L, HANG_R, crow(-0.25, -0.05, 0.08, -14, 0, 8))
# the shrug: shoulders up, both hands open and out, head tipped
SHRUG_L = left((0.85, 0.0, 0.15), (0.7, -0.35, -0.55), (0.5, -0.5, -0.7))
SHRUG_R = right((-0.85, 0.0, 0.15), (-0.7, -0.35, -0.55), (-0.5, -0.5, -0.7))
P["cs_shrug"] = merge(base((-4, 0, 0), (-2, 0, -12), 0), STAND, SHRUG_L, SHRUG_R, crow(-0.05, 0, 0.1, -12, 0, 0))

# ---- Ready "Field Guard" -------------------------------------------------------------------------------------------
GANGLY_L = left((0.35, -0.55, -0.75), (0.3, -0.75, -0.55), (0.25, -0.8, -0.5))
GANGLY_R = right((-0.4, -0.5, -0.76), (-0.35, -0.7, -0.6), (-0.3, -0.75, -0.55))
GANGLY_L2 = left((0.42, -0.5, -0.76), (0.35, -0.7, -0.6), (0.3, -0.75, -0.55))
GANGLY_R2 = right((-0.32, -0.6, -0.72), (-0.28, -0.78, -0.55), (-0.25, -0.8, -0.5))
P["cr_stance"] = merge(base((12, -4, -6), (-6, 8, -6), -4), KNEES, GANGLY_L, GANGLY_R, crow(0, 0, -0.02, 24, 0, 0))
P["cr_cross"] = merge({"__root__": ((0, 0, 0), (0, 0, 0)), "LowerTorso": D(0, 0, 0), "UpperTorso": D(-5, 0, 0), "Head": D(-4, 0, 0), "__ground__": 0.05},
                      STAND, CROSS_L, CROSS_R, crow(0.35, 0, 0.12, -25, 0, 0))
P["cr_cross_hold"] = merge(P["cr_cross"], {"UpperTorso": D(-6, 0, 1), "Head": D(-5, 0, 2)}, crow(0.5, 0, 0.18, -10, 0, 0))
P["cr_drop"] = merge(base((16, 0, 6), (-4, 0, 8), 4), KNEES, GANGLY_L2, GANGLY_R2, crow(0, 0, -0.08, 30, 0, -4))
P["cr_stance2"] = merge(base((12, 3, 5), (-6, -8, 6), 3), KNEES, GANGLY_L2, GANGLY_R2, crow(0, 0, -0.02, 20, 0, 4))

# ---- Pose "Fence-Post Lean" ----------------------------------------------------------------------------------------
LEAN_LEGS = legs((0.04, -0.2, -0.98), (0.02, 0.1, -0.99), ur=(0.0, -0.05, -1.0), lr=(0.12, 0.35, -0.93), fl=(0.0, -0.95, -0.2), fr=(0.0, -0.95, -0.2))
CROSS_ANKLES = merge(
    {"LeftUpperLeg": (0.02, -0.12, -0.99), "LeftLowerLeg": (-0.12, -0.35, -0.93), "LeftFoot": (-0.1, -0.97, -0.2)},
    {"RightUpperLeg": (-0.02, 0.0, -1.0), "RightLowerLeg": (-0.02, 0.05, -1.0), "RightFoot": (0.0, -0.95, -0.2)},
)
PERCH_L = left((0.9, -0.2, 0.38), (0.98, -0.12, 0.1), (1.0, -0.1, 0.08))
RELAX_R = right((-0.6, 0.05, -0.78), (-0.2, -0.45, -0.88), (0.1, -0.5, -0.85))
LEAN = {"__root__": ((0, 0.05, 0), (-14, 0, 0)), "LowerTorso": D(-4, 0, 3), "__ground__": 0.0}
P["cp_a"] = merge(LEAN, {"UpperTorso": D(-5, 0, -3), "Head": D(3, 18, 42)}, CROSS_ANKLES, PERCH_L, RELAX_R, crow(1.1, -0.2, 0.0, 8, 0, -6))
P["cp_b"] = merge(LEAN, {"UpperTorso": D(-6, 0, -3), "Head": D(5, 20, 44)}, CROSS_ANKLES, left((0.9, -0.2, 0.42), (0.98, -0.12, 0.14), (1.0, -0.1, 0.12)), RELAX_R,
                  crow(1.1, -0.2, 0.04, 2, 0, -8))
P["cp_c"] = merge(P["cp_a"], {"Head": D(4, 19, 40)}, crow(1.1, -0.2, 0.0, 12, 0, -2))


def apply_key(arm, key):
    cp.apply_clip_pose(key, arm)
    root = P[key].get("__root__")
    return root[0][2] if root else 0.0


S = "Scarecrow"
CLIPS = dict([
    cc.clip(S, "SocialIdle",
            [(0, "cs_a"), (12, "cs_side_a"), (17, "cs_side_b"), (22, "cs_side_a"), (27, "cs_side_b"), (32, "cs_side_a"), (40, "cs_between"),
             (50, "cs_head_a"), (55, "cs_head_b"), (60, "cs_head_a"), (65, "cs_head_b"), (70, "cs_head_a"), (80, "cs_crow_hop"), (88, "cs_peck"),
             (93, "cs_peck_up"), (98, "cs_peck"), (106, "cs_shrug"), (116, "cs_a")],
            [(12, "ScratchSide"), (50, "ScratchHead"), (80, "CrowHop"), (88, "Peck"), (106, "Shrug")], interp={80: "BACK"}),
    cc.clip(S, "Ready",
            [(0, "cr_stance"), (7, "cr_cross"), (22, "cr_cross_hold"), (28, "cr_drop"), (36, "cr_stance2"), (46, "cr_stance"), (54, "cr_stance")],
            [(7, "Cross"), (28, "Drop")], interp={7: "BACK", 28: "BACK"}),
    cc.clip(S, "Pose", [(0, "cp_a"), (20, "cp_b"), (40, "cp_c"), (60, "cp_a")], [(0, "Hold"), (20, "Breathe")]),
])

cc.run(S, apply_key, CLIPS, arm=None, ground_snap=False,
       cams=[((-4.5, -14.0, 6.0), (0, 0.2, 3.5), 50), ((-15.0, 0.0, 5.4), (0, 0.2, 3.5), 50)],
       baseline=["SS_Scarecrow_Idle", "SS_Scarecrow_Select", "SS_Scarecrow_Ready", "SS_Scarecrow_Mastery"])
