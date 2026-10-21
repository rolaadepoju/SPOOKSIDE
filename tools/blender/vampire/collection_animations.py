"""Vampire Monster Collection clips: SocialIdle "Midnight Yawn", Ready "Cuffs & Collar", Pose "Brooding Lean".

Background Blender only; the skin .blend is opened and NEVER saved (a NEW anim .blend is written):

  bash tools/blender/run_collection_clips.sh vampire

Poses go through vampire_poses (segment directions, D() rotation deltas, ears(), cape(), root dz), like mastery_animations.py. The
vampire has no jaw or face bones, so the yawn is carried by the head, hand, ears and cape. No props, no candle.

  SS_Vampire_Collection_SocialIdle (loop, 3.8 s): "Midnight Yawn": a long elegant yawn behind one hand, a tired blink-tilt of the head,
      then the collar is straightened.
  SS_Vampire_Collection_Ready (loop, 2.0 s): "Cuffs & Collar": tugs one cuff, then the other, flicks the collar up, then a poised forward
      lean with one hand tucked behind the back.
  SS_Vampire_Collection_Pose (loop, 2.0 s): "Brooding Lean": a dramatic lean, one hand on the hip, the chin resting on the other hand's
      knuckles, the cape draped, the ears twitching.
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
import vampire_poses as vp  # noqa: E402
from vampire_poses import D, arms, cape, ears, merge  # noqa: E402

P = vp.POSES


def Lh(u, lo, hand=None):
    d = {"LeftUpperArm": u, "LeftLowerArm": lo}
    if hand:
        d["LeftHand"] = hand
    return d


def Rh(u, lo, hand=None):
    """Right-arm directions are given as the mirror of the left ones (x negated by the caller)."""
    d = {"RightUpperArm": u, "RightLowerArm": lo}
    if hand:
        d["RightHand"] = hand
    return d


def root(dz):
    return {"__root__": ((0, 0, dz), (0, 0, 0))}


# ---- SocialIdle: Midnight Yawn
YAWN_HAND = Lh((0.45, -0.8, 0.0), (-0.55, -0.55, 0.63), (-0.6, -0.4, 0.69))
YAWN_HAND_UP = Lh((0.4, -0.7, -0.2), (-0.5, -0.6, 0.62), (-0.55, -0.45, 0.7))
YAWN_HAND_LOW = Lh((0.3, -0.35, -0.6), (-0.2, -0.45, -0.3), (-0.2, -0.4, 0.0))
COLLAR_R = Rh((-0.45, -0.7, -0.2), (0.5, -0.7, 0.5), (0.5, -0.55, 0.65))
COLLAR_R2 = Rh((-0.5, -0.65, -0.1), (0.45, -0.7, 0.55), (0.4, -0.5, 0.75))

P["cs_a"] = dict(P["idle_a"])
P["cs_in"] = merge({"UpperTorso": D(-5), "Head": D(-14, 0, 4), "X_Curl": D(0, 6, 0)}, root(0.03), YAWN_HAND_UP,
                   {"RightUpperArm": D(3), "RightLowerArm": D(2)}, ears((-4, 2), (-4, 2)), cape(8, 4, 8))
P["cs_yawn"] = merge({"UpperTorso": D(-9), "Head": D(-30, 0, 6), "X_Curl": D(0, 8, 0)}, root(0.07), YAWN_HAND,
                     {"RightUpperArm": D(3), "RightLowerArm": D(2)}, ears((16, 8), (16, 8)), cape(20, 8, 14))
P["cs_yawn2"] = merge({"UpperTorso": D(-10), "Head": D(-34, 0, 4), "X_Curl": D(0, 6, 0)}, root(0.08), YAWN_HAND,
                      {"RightUpperArm": D(3), "RightLowerArm": D(2)}, ears((20, 10), (20, 10)), cape(24, 8, 16))
P["cs_tired"] = merge({"UpperTorso": D(6, 0, -2), "Head": D(14, 14, -8), "X_Curl": D(0, -6, 0)}, root(-0.02), YAWN_HAND_LOW,
                      {"RightUpperArm": D(3), "RightLowerArm": D(2)}, ears((22, 0), (22, 0)), cape(0, 2, 4))
P["cs_blink"] = merge({"UpperTorso": D(8, 0, -2), "Head": D(20, 16, -8), "X_Curl": D(0, -8, 0)}, root(-0.04), YAWN_HAND_LOW,
                      {"RightUpperArm": D(3), "RightLowerArm": D(2)}, ears((26, 0), (26, 0)), cape(0, 2, 4))
P["cs_collar"] = merge({"UpperTorso": D(-2, 0, 3), "Head": D(-8, -6, 6), "X_Curl": D(0, 4, 0)}, root(0.02), COLLAR_R,
                       {"LeftUpperArm": D(-2)}, ears((-4, 0), (-4, 0)), cape(6, 2, 4))
P["cs_collar2"] = merge({"UpperTorso": D(-4, 0, 3), "Head": D(-14, -4, 8), "X_Curl": D(0, 6, 0)}, root(0.03), COLLAR_R2,
                        {"LeftUpperArm": D(-2)}, ears((-10, -2), (-10, -2)), cape(10, 4, 8))

# ---- Ready: Cuffs & Collar
# one forearm presented forward, the other hand pinching its cuff (and the mirror image for the other cuff)
OFFER_R = Rh((-0.3, -0.5, -0.8), (0.15, -0.95, -0.1), (0.1, -0.9, 0.2))
PINCH_L = Lh((0.25, -0.4, -0.88), (-0.55, -0.75, -0.1), (-0.5, -0.8, 0.0))
PINCH_L_TUG = Lh((0.25, -0.4, -0.88), (-0.5, -0.7, -0.4), (-0.45, -0.75, -0.3))
OFFER_L = Lh((0.3, -0.5, -0.8), (-0.15, -0.95, -0.1), (-0.1, -0.9, 0.2))
PINCH_R = Rh((-0.25, -0.4, -0.88), (0.55, -0.75, -0.1), (0.5, -0.8, 0.0))
PINCH_R_TUG = Rh((-0.25, -0.4, -0.88), (0.5, -0.7, -0.4), (0.45, -0.75, -0.3))
COLLAR_UP = arms((0.55, -0.4, -0.25), (-0.4, -0.45, 0.8), (-0.35, -0.4, 0.85))
COLLAR_FLICK = arms((0.62, -0.38, -0.1), (-0.3, -0.4, 0.86), (-0.2, -0.35, 0.92))
# the poised forward lean: the left hand tucked behind the back, the right at the lapel
BEHIND_L = Lh((0.4, 0.3, -0.85), (0.1, 0.55, -0.8), (0.0, 0.6, -0.8))

P["cr_a"] = merge({"UpperTorso": D(12, 0, 2), "Head": D(-10, 0, 4)}, BEHIND_L, ears((-6, 0), (-6, 0)), cape(4, 8, 12))
P["cr_b"] = merge({"UpperTorso": D(14, 0, -4), "Head": D(16, 0, -6)}, OFFER_R, PINCH_L, ears((6, 0), (6, 0)), cape(0, 4, 6))
P["cr_b2"] = merge({"UpperTorso": D(16, 0, -4), "Head": D(18, 0, -6)}, root(-0.03), OFFER_R, PINCH_L_TUG, ears((8, 0), (8, 0)), cape(0, 4, 6))
P["cr_c"] = merge({"UpperTorso": D(14, 0, 4), "Head": D(16, 0, 6)}, OFFER_L, PINCH_R, ears((6, 0), (6, 0)), cape(0, 4, 6))
P["cr_c2"] = merge({"UpperTorso": D(16, 0, 4), "Head": D(18, 0, 6)}, root(-0.03), OFFER_L, PINCH_R_TUG, ears((8, 0), (8, 0)), cape(0, 4, 6))
P["cr_d"] = merge({"UpperTorso": D(-2), "Head": D(-4)}, COLLAR_UP, ears((-4, 0), (-4, 0)), cape(6, 4, 6))
P["cr_d2"] = merge({"UpperTorso": D(-6), "Head": D(-18)}, root(0.04), COLLAR_FLICK, ears((-18, -4), (-18, -4)), cape(30, 10, 20))
P["cr_e"] = merge({"UpperTorso": D(18, 0, 2), "Head": D(-14, 0, 4)}, BEHIND_L, ears((-8, -2), (-8, -2)), cape(2, 14, 18))

# ---- Pose: Brooding Lean
HIP_L = Lh((0.8, 0.1, -0.6), (-0.9, 0.1, -0.6), (-0.3, 0.2, -0.9))
CHIN_R = {"RightUpperArm": D(-12), "RightLowerArm": D(-34), "RightHand": D(-20)}
CHIN_R2 = {"RightUpperArm": D(-13), "RightLowerArm": D(-36), "RightHand": D(-20)}


def brood(torso, head, dz, ear_l, ear_r, cp, chin=CHIN_R):
    return merge({"UpperTorso": torso, "Head": head, "X_Curl": D(0, 4, 0)}, root(dz), HIP_L, chin, ears(ear_l, ear_r), cp)


P["cp_a"] = brood(D(14, 0, -6), D(16, 12, -14), -0.02, (10, 0), (6, 0), cape(0, 4, 8))
P["cp_b"] = brood(D(15, 0, -6), D(18, 12, -14), -0.04, (-6, -2), (8, 0), cape(0, 6, 10), CHIN_R2)
P["cp_c"] = brood(D(14, 0, -5), D(17, 12, -13), -0.03, (8, 0), (-8, -2), cape(0, 4, 8))


def apply_key(arm, key):
    vp.apply(key, arm)
    r = P[key].get("__root__")
    return r[0][2] if r else 0.0


S = "Vampire"
CLIPS = dict([
    cc.clip(S, "SocialIdle",
            [(0, "cs_a"), (14, "cs_in"), (30, "cs_yawn"), (46, "cs_yawn2"), (60, "cs_tired"), (72, "cs_blink"), (86, "cs_collar"),
             (94, "cs_collar2"), (114, "cs_a")],
            [(14, "Inhale"), (30, "Yawn"), (72, "Blink"), (86, "Collar")]),
    cc.clip(S, "Ready",
            [(0, "cr_a"), (9, "cr_b"), (13, "cr_b2"), (22, "cr_c"), (26, "cr_c2"), (36, "cr_d"), (41, "cr_d2"), (51, "cr_e"), (60, "cr_a")],
            [(13, "TugRight"), (26, "TugLeft"), (41, "CollarFlick"), (51, "Poise")], interp={13: "EXPO", 26: "EXPO", 41: "BACK"}),
    cc.clip(S, "Pose", [(0, "cp_a"), (20, "cp_b"), (40, "cp_c"), (60, "cp_a")], [(0, "Brood"), (20, "EarTwitch")]),
])

cc.run(S, apply_key, CLIPS, arm=None, cams=[((-4.5, -14.0, 6.0), (0, 0.2, 3.4), 50), ((-15.0, 0.0, 5.4), (0, 0.2, 3.4), 50)],
       baseline=["SS_Vampire_Idle", "SS_Vampire_Run", "SS_Vampire_Select", "SS_Vampire_Mastery"])
