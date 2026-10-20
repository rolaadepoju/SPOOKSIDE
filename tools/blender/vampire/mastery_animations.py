"""Vampire Monster Mastery clips (ladder candles 2, 5, 6, 9): Emote, Pose, SocialIdle, Ready.

Background Blender only; the skin .blend is opened and NEVER saved (a NEW anim .blend is written):

  blender -b --factory-startup art/blender/monsters/vampire/default/SS_Vampire_Default.blend \
      --python tools/blender/vampire/mastery_animations.py

Poses go through vampire_poses (segment directions, ears(), cape(), root dz). The Vampire is theatrical and fussy ("the glance at the
candle flame" is already in its Select pose): its Mastery is a candle held aloft with a great deal of unnecessary flourish.

  SS_Vampire_Mastery_Emote (once, 4.1 s): draws itself up with the ears perked, lifts one hand high as if holding a candle and gazes up at
      the flame with the cape thrown wide, fans the cape in a theatrical swish, takes a sweeping bow, and rises with a smug glance.
  SS_Vampire_Mastery_Pose (loop, 2.0 s): the proud hold: the candle hand raised, chin up, the cape lifted in a soft wing, the ears twitching.
  SS_Vampire_Mastery_SocialIdle (loop, 3.8 s): an aristocratic wait: hands clasped, a slow haughty look around, a fussy cape adjustment.
  SS_Vampire_Mastery_Ready (loop, 1.6 s): a low, sly coil with the cape tucked, then the cape snaps wide and the chin lifts, on repeat.
"""

import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "mastery"))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "presentation"))
sys.path.insert(0, os.path.dirname(HERE))
import mastery_common as mc  # noqa: E402
import vampire_poses as vp  # noqa: E402
from vampire_poses import D, arms, cape, ears, legs, merge  # noqa: E402

P = vp.POSES
# the candle hand: the left arm straight up (the hand is the flame's holder), the right hand tucked at the lapel
CANDLE_L = {"LeftUpperArm": (0.45, -0.2, 0.87), "LeftLowerArm": (0.3, -0.2, 0.93), "LeftHand": (0.2, -0.2, 0.96)}
CANDLE_L_HI = {"LeftUpperArm": (0.38, -0.22, 0.9), "LeftLowerArm": (0.24, -0.2, 0.95), "LeftHand": (0.14, -0.2, 0.98)}
LAPEL_R = {"RightUpperArm": (-0.5, -0.4, -0.76), "RightLowerArm": (0.5, -0.8, 0.3), "RightHand": (0.5, -0.8, 0.3)}
CLASP = arms((0.62, -0.5, -0.6), (0.7, -0.6, -0.4), (0.7, -0.55, -0.2))
CROUCH = legs((0.0, -0.35, -0.94), (0.0, 0.3, -0.95), fl=(0.0, -0.97, -0.12))

# Emote
P["mm_draw"] = merge({"UpperTorso": D(-7), "Head": D(-14, 0, 6), "__root__": ((0, 0, 0.03), (0, 0, 0))}, LAPEL_R, {"LeftUpperArm": D(-8)},
                     ears((-10, 0), (-10, 0)), cape(12, 6, 10))
P["mm_candle"] = merge({"UpperTorso": D(-6, 0, -6), "Head": D(-24, 2, -8), "__root__": ((0, 0, 0.06), (0, 0, 0))}, CANDLE_L, LAPEL_R,
                       ears((-16, -4), (-16, -4)), cape(44, 10, 22))
P["mm_candle2"] = merge({"UpperTorso": D(-8, 0, -6), "Head": D(-28, 4, -10), "__root__": ((0, 0, 0.1), (0, 0, 0))}, CANDLE_L_HI, LAPEL_R,
                        ears((-20, -4), (-20, -4)), cape(48, 12, 26))
P["mm_swish"] = merge({"UpperTorso": D(-3, 0, 8), "Head": D(-12, -6, 16), "__root__": ((0, 0, 0.04), (0, 0, 0))}, CANDLE_L, LAPEL_R,
                      ears((-14, -4), (-14, -4)), cape(-6, 24, 30))
P["mm_bow"] = merge(P["flourish_d"], {"LeftUpperArm": D(-14), "LeftLowerArm": D(-34), "LeftHand": D(0, 0, -14)})
P["mm_smug"] = merge(P["flourish_e"], ears((-18, -2), (-18, -2)))
# Pose (hold)
P["mp_a"] = merge({"UpperTorso": D(-6, 0, -5), "Head": D(-20, 2, -6), "__root__": ((0, 0, 0.04), (0, 0, 0))}, CANDLE_L, LAPEL_R,
                  ears((-12, -2), (-10, -2)), cape(30, 10, 18))
P["mp_b"] = merge({"UpperTorso": D(-8, 0, -5), "Head": D(-24, 3, -8), "__root__": ((0, 0, 0.08), (0, 0, 0))}, CANDLE_L_HI, LAPEL_R,
                  ears((-18, -4), (-14, -4)), cape(34, 12, 22))
P["mp_c"] = merge({"UpperTorso": D(-6, 0, -3), "Head": D(-20, -2, -4), "__root__": ((0, 0, 0.05), (0, 0, 0))}, CANDLE_L, LAPEL_R,
                  ears((-10, -2), (-16, -4)), cape(30, 8, 16))
# Mastered (hold): BOTH hands thrown up, cape flung wide as full wings, chin high, ears perked. Legs never keyed (planted).
BOTH_UP = arms((0.5, -0.12, 0.86), (0.34, -0.12, 0.93), (0.22, -0.12, 0.97))
BOTH_UP_HI = arms((0.4, -0.15, 0.9), (0.26, -0.14, 0.95), (0.16, -0.14, 0.98))
P["mx_a"] = merge({"UpperTorso": D(-12), "Head": D(-30, 0, 0), "__root__": ((0, 0, 0.0), (0, 0, 0))}, BOTH_UP, ears((-20, -4), (-20, -4)), cape(48, 12, 26))
P["mx_b"] = merge({"UpperTorso": D(-16), "Head": D(-36, 0, 0), "__root__": ((0, 0, 0.02), (0, 0, 0))}, BOTH_UP_HI, ears((-26, -6), (-26, -6)), cape(56, 16, 32))
P["mx_c"] = merge({"UpperTorso": D(-13, 0, 4), "Head": D(-32, 0, 8), "__root__": ((0, 0, 0.01), (0, 0, 0))}, BOTH_UP, ears((-22, -4), (-22, -4)), cape(50, 14, 28))
# Social idle
P["ms_a"] = merge({"UpperTorso": D(3, 0, 2), "Head": D(7, -5, 6), "X_Curl": D(0, 6, 0)}, CLASP, ears((4, 2), (-2, -1)), cape(0, 2, 4))
P["ms_b"] = merge({"UpperTorso": D(1, 0, -6), "Head": D(-2, -6, -30), "X_Curl": D(0, -8, 0)}, CLASP, ears((-6, -2), (-6, -2)), cape(2, 2, 4))
P["ms_c"] = merge({"UpperTorso": D(2, 0, 2), "Head": D(8, 2, 4)}, CLASP, {"LeftUpperArm": D(-24), "LeftLowerArm": D(-10)}, ears((6, 0), (4, 0)),
                  cape(14, 12, 14))
P["ms_d"] = merge({"UpperTorso": D(1, 0, 6), "Head": D(-2, 6, 30), "X_Curl": D(0, 8, 0)}, CLASP, ears((-4, -2), (-6, -2)), cape(0, -1, -3))
# Ready
P["mr_a"] = merge({"__root__": ((0, 0, -0.1), (0, 0, 0)), "UpperTorso": D(12), "Head": D(6, 0, 4)}, CROUCH, arms((0.5, -0.35, -0.8), (0.4, -0.7, -0.5)),
                  ears((4, 0), (4, 0)), cape(0, 8, 14))
P["mr_b"] = merge({"__root__": ((0, 0, 0.08), (0, 0, 0)), "UpperTorso": D(-8), "Head": D(-16, 0, 0)}, arms((0.7, -0.3, -0.6), (0.7, -0.4, -0.5)),
                  ears((-16, -4), (-16, -4)), cape(48, 12, 24))
P["mr_c"] = merge({"__root__": ((0, 0, -0.06), (0, 0, 0)), "UpperTorso": D(8, 0, 6), "Head": D(4, 0, -6)}, CROUCH, arms((0.5, -0.35, -0.8), (0.4, -0.7, -0.5)),
                  ears((2, 0), (2, 0)), cape(6, 6, 10))


def apply_key(arm, key):
    vp.apply(key, arm)
    root = P[key].get("__root__")
    return root[0][2] if root else 0.0


S = "Vampire"
CLIPS = dict([
    mc.clip(S, "Emote",
            [(0, "idle_a"), (10, "mm_draw"), (24, "mm_candle"), (36, "mm_candle2"), (48, "mm_candle"), (58, "mm_swish"), (66, "mm_candle2"),
             (78, "mm_bow"), (92, "mm_bow"), (106, "mm_smug"), (115, "mm_smug"), (124, "idle_a")],
            [(10, "DrawUp"), (24, "Candle"), (58, "CapeSwish"), (78, "BowStart"), (106, "SmugGlance")], interp={24: "BACK"}),
    mc.clip(S, "Pose", [(0, "mp_a"), (20, "mp_b"), (40, "mp_c"), (60, "mp_a")], [(0, "Hold"), (20, "Lift")]),
    mc.clip(S, "SocialIdle", [(0, "ms_a"), (28, "ms_b"), (50, "ms_c"), (62, "ms_c"), (86, "ms_d"), (114, "ms_a")], [(28, "LookLeft"), (50, "FussCape"), (86, "LookRight")]),
    mc.clip(S, "Ready", [(0, "mr_a"), (10, "mr_b"), (22, "mr_b"), (30, "mr_c"), (40, "mr_b"), (48, "mr_a")], [(0, "Coil"), (10, "CapeSnap")]),
    mc.clip(S, "Mastered", [(0, "mx_a"), (20, "mx_b"), (40, "mx_c"), (60, "mx_a")], [(0, "Wings"), (20, "Peak")]),
])

mc.run(S, apply_key, CLIPS, arm=None, cams=[((-4.5, -14.0, 6.0), (0, 0.2, 3.4), 50), ((-15.0, 0.0, 5.4), (0, 0.2, 3.4), 50)],
       baseline=["SS_Vampire_Idle", "SS_Vampire_Run", "SS_Vampire_Select", "SS_Vampire_Mastery"])
