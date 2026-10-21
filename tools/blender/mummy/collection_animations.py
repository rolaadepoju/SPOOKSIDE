"""Mummy Monster Collection clips (Coin cosmetics): SocialIdle "Loose Thread", Ready "Wrap Snap", Pose "Shy Peace".

Background Blender only; the skin .blend is opened and NEVER saved:
  bash tools/blender/run_collection_clips.sh mummy

Same pose DSL as mastery_animations.py (mummy_anim_poses / mummy_poses). Everyday shy moments, no candle-flame fist.
  SS_Mummy_Collection_SocialIdle (loop): notices a loose wrap on the right forearm, tugs it, startles, tucks it back, glances round.
  SS_Mummy_Collection_Ready (loop): two sharp tugs of the forearm wraps like gloves, then a springy ready crouch.
  SS_Mummy_Collection_Pose (loop hold): one mitten raised for the peace sign beside the face, the other half hides it, head tilted, one knee in.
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
import mummy_anim_poses as ap  # noqa: E402
import mummy_poses as mp  # noqa: E402
from mummy_poses import D, merge  # noqa: E402

P = ap.POSES
A, Ar, L, R = ap.A, ap.Ar, ap.L, ap.R
L_, R_ = ap.left, ap.right
CHEST = ap.CHEST


def root(dz=0.0, dx=0.0, rz=0.0, rx=0.0):
    return {"__root__": ((dx, 0, dz), (rx, 0, rz))}


# ---- SocialIdle "Loose Thread" -------------------------------------------------------------------------------------
RFORE = (-85, 30, -50)  # right forearm lifted in front of the chest (the loose wrap)
P["cs_a"] = merge(root(), {"UpperTorso": D(3, 0, -2), "Head": D(4, 0, 6)}, A((0.45, 0.2, -0.85)), Ar((0.45, 0.2, -0.85)), ap.cloth(4, 2), ap.tail(0, 8, 2, 14))
P["cs_notice"] = merge(root(), {"UpperTorso": D(6, 0, 8), "Head": D(14, 0, -22)}, L_(CHEST), R_(RFORE), ap.cloth(8, 0), ap.tail(-4, 6, -4, 10))
P["cs_pinch"] = merge(root(), {"UpperTorso": D(7, 0, 10), "Head": D(16, 0, -26)}, L_((-92, 45, -62)), R_((-88, 34, -52)), ap.cloth(10, 0), ap.tail(-4, 6, -4, 10))
P["cs_tug"] = merge(root(-0.02, rz=-4), {"UpperTorso": D(-4, 0, -10), "Head": D(6, 0, 16)}, L_((-45, -35, 10)), R_(RFORE), ap.cloth(-6, 6), ap.tail(8, -10, 10, -14))
P["cs_startle"] = merge(root(0.12), {"UpperTorso": D(-10, 0, 0), "Head": D(-14, 0, 0)}, L_((-125, -5, -25)), R_((-125, -5, -25)),
                        L((0, 0.05, -1.0), (0, 0.25, -0.97)), R((0, 0.05, -1.0), (0, 0.25, -0.97)), ap.cloth(-16, 22), ap.tail(24, 0, 28, 0))
P["cs_tuck"] = merge(root(-0.04), {"UpperTorso": D(10, 0, 8), "Head": D(16, 0, -18)}, L_((-92, 45, -62)), R_((-88, 34, -52)), ap.cloth(10, 0), ap.tail(-6, 6, -8, 10))
P["cs_tuck2"] = merge(P["cs_tuck"], {"UpperTorso": D(9, 0, 6)}, L_((-96, 50, -66)))
P["cs_glance_l"] = merge(root(), {"UpperTorso": D(4, 0, 6), "Head": D(2, 0, 38)}, L_(CHEST), R_(CHEST), ap.cloth(2, 6), ap.tail(-2, 12, -4, 22))
P["cs_glance_r"] = merge(root(), {"UpperTorso": D(4, 0, -6), "Head": D(2, 0, -38)}, L_(CHEST), R_(CHEST), ap.cloth(2, 6), ap.tail(-2, -12, -4, -22))

# ---- Ready "Wrap Snap" ---------------------------------------------------------------------------------------------
P["cr_set"] = merge(root(-0.05), {"UpperTorso": D(5, 0, 0), "Head": D(0, 0, 0)}, L_((-90, 40, -60)), R_((-90, 40, -60)), ap.cloth(2, 4), ap.tail(0, 4, 2, 8))
P["cr_tugL"] = merge(root(-0.07), {"UpperTorso": D(8, 0, 6), "Head": D(6, 0, -8)}, L_((-55, -20, 10)), R_((-92, 48, -62)), ap.cloth(8, 0), ap.tail(-4, 6, -4, 10))
P["cr_tugR"] = merge(root(-0.07), {"UpperTorso": D(8, 0, -6), "Head": D(6, 0, 8)}, L_((-92, 48, -62)), R_((-55, -20, 10)), ap.cloth(8, 0), ap.tail(-4, -6, -4, -10))
P["cr_crouch"] = merge({"UpperTorso": D(9, 0, 0), "Head": D(-4, 0, 0)}, {"__root__": ((0, 0, -0.32), (4, 0, 0))}, L((0, -0.28, -0.96), (0, 0.24, -0.97)), R((0, -0.28, -0.96), (0, 0.24, -0.97)), L_((-80, 30, -45)), R_((-80, 30, -45)), ap.cloth(6, 4), ap.tail(-3, 2, -3, 4))
P["cr_spring"] = merge({"__root__": ((0, 0, -0.2), (5, 0, 0)), "UpperTorso": D(-4, 0, 0), "Head": D(-8, 0, 0)},
                       L((0, -0.15, -0.99), (0, 0.12, -0.99)), R((0, -0.15, -0.99), (0, 0.12, -0.99)), L_((-70, 25, -35)), R_((-70, 25, -35)), ap.cloth(-8, 10), ap.tail(10, 0, 14, 0))

# ---- Pose "Shy Peace" ----------------------------------------------------------------------------------------------
SHY = {"UpperTorso": D(3, 0, -5), "LowerTorso": D(0, 0, 4), "Head": D(8, 0, -10)}
POSE_LEGS = merge(L((0, -0.05, -1.0), (0, 0.03, -1.0)), R((0.0, -0.2, -0.98), (0.0, 0.3, -0.95)))
V_UP = (-135, -10, -15)  # left mitten up beside the face: the peace sign
HIDE = (-122, 0, -78)  # right mitten up over the face
P["cp_a"] = merge(root(-0.02), SHY, L_(V_UP), R_(HIDE), POSE_LEGS, ap.cloth(4, 6, 2, 4), ap.tail(-2, 14, -4, 24))
P["cp_b"] = merge(root(-0.04), {"UpperTorso": D(4, 0, -6), "LowerTorso": D(0, 0, 4), "Head": D(10, 0, -12)}, L_((-138, -12, -15)), R_((-124, 2, -80)), POSE_LEGS,
                  ap.cloth(5, 7, 3, 5), ap.tail(-3, 18, -5, 28))
P["cp_c"] = merge(P["cp_a"], {"Head": D(9, 0, -10), "UpperTorso": D(2, 0, -4)}, ap.tail(-1, 10, -3, 20))
mp.POSES.update(P)


def apply_key(arm, key):
    mp.apply(key, arm)
    root_ = P[key].get("__root__")
    return root_[0][2] if root_ else 0.0


S = "Mummy"
CLIPS = dict([
    cc.clip(S, "SocialIdle",
            [(0, "cs_a"), (16, "cs_notice"), (30, "cs_pinch"), (40, "cs_tug"), (46, "cs_startle"), (60, "cs_tuck"), (66, "cs_tuck2"), (72, "cs_tuck"),
             (84, "cs_glance_l"), (96, "cs_glance_r"), (108, "cs_glance_l"), (116, "cs_a")],
            [(16, "Notice"), (40, "Tug"), (46, "Startle"), (60, "Tuck"), (84, "Glance")], interp={46: "BACK"}),
    cc.clip(S, "Ready",
            [(0, "cr_set"), (8, "cr_tugL"), (12, "cr_set"), (18, "cr_tugR"), (22, "cr_set"), (32, "cr_crouch"), (40, "cr_spring"), (48, "cr_crouch"),
             (54, "cr_set")],
            [(8, "TugL"), (18, "TugR"), (40, "Spring")], interp={8: "LINEAR", 18: "LINEAR"}),
    cc.clip(S, "Pose", [(0, "cp_a"), (20, "cp_b"), (40, "cp_c"), (60, "cp_a")], [(0, "Hold"), (20, "Breathe")]),
])

cc.run(S, apply_key, CLIPS, arm=None,
       cams=[((-4.5, -14.0, 6.0), (0, 0.2, 3.6), 50), ((-15.0, 0.0, 5.4), (0, 0.2, 3.6), 50)],
       baseline=["SS_Mummy_Idle", "SS_Mummy_Select", "SS_Mummy_Ready"])
