"""Scarecrow Monster Mastery clips (ladder candles 2, 5, 6, 9): Emote, Pose, SocialIdle, Ready.

Background Blender only; the skin .blend is opened and NEVER saved (a NEW anim .blend is written):

  blender -b --factory-startup art/blender/monsters/scarecrow/default/SS_Scarecrow_Default.blend \
      --python tools/blender/scarecrow/mastery_animations.py

Poses go through scarecrow_clip_poses.apply_clip_pose (it floor-locks every key, so the shared ground snap is off), on the rig's existing
X_Crow bone (no new mesh). The lanky pole draws itself up and raises one arm like a candle; the loyal crow shares every beat.

  SS_Scarecrow_Mastery_Emote (once, 4.0 s): draws up tall with the crow ruffling, throws the right arm straight up as the flame while the
      crow flaps up to the hat, holds it with the chin up, then folds into a deep courteous bow with the crow bowing along, and rises.
  SS_Scarecrow_Mastery_Pose (loop, 2.0 s): the proud hold: arm up, chest out, the crow perched on the hat, a slow sway.
  SS_Scarecrow_Mastery_SocialIdle (loop, 3.6 s): the calm lobby loop: the crow cradled on the forearm, the head glancing at it, a gentle sway.
  SS_Scarecrow_Mastery_Ready (loop, 1.7 s): coils down with the crow crouching, springs up tall with both arms out and a caw, shakes loose.
"""

import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "mastery"))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "presentation"))
sys.path.insert(0, os.path.dirname(HERE))
import mastery_common as mc  # noqa: E402
import scarecrow_clip_poses as cp  # noqa: E402
from scarecrow_clip_poses import D, legs, merge  # noqa: E402

P = cp.POSES
L_OUT = {"LeftUpperArm": (0.99, 0.0, -0.1), "LeftLowerArm": (1.0, 0.0, -0.05), "LeftHand": (1.0, 0.0, -0.05)}
R_FLAME = {"RightUpperArm": (-0.3, -0.05, 0.95), "RightLowerArm": (-0.2, -0.05, 0.98), "RightHand": (-0.12, -0.05, 0.99)}
R_FLAME_HI = {"RightUpperArm": (-0.22, -0.08, 0.97), "RightLowerArm": (-0.14, -0.06, 0.99), "RightHand": (-0.08, -0.05, 0.99)}
SWEEP = {"RightUpperArm": (-0.8, -0.5, -0.33), "RightLowerArm": (-0.85, -0.45, -0.28), "RightHand": (-0.85, -0.4, -0.32),
         "LeftUpperArm": (0.4, 0.45, -0.8), "LeftLowerArm": (0.35, 0.5, -0.8), "LeftHand": (0.3, 0.5, -0.82)}
STAND = legs((0.05, -0.1, -0.99), (0.02, 0.08, -0.99), fl=(0.0, -0.95, -0.2))

# Emote
P["mm_draw"] = merge({"UpperTorso": D(-6, 0, -4), "Head": D(-10, 6, -6), "__crow__": ((0, 0, 0.1), (-10, 0, 0)), "__ground__": 0.0},
                     {"RightUpperArm": (-0.55, -0.25, -0.8), "RightLowerArm": (-0.5, -0.3, -0.8), "RightHand": (-0.45, -0.3, -0.84)})
P["mm_flame"] = merge({"UpperTorso": D(-9, 0, -3), "Head": D(-16, 0, 6), "__crow__": ((-1.1, 0.0, 2.7), (-30, 0, 0)), "__ground__": 0.1},
                      STAND, L_OUT, R_FLAME)
P["mm_flame2"] = merge({"UpperTorso": D(-11, 0, -3), "Head": D(-20, 0, 8), "__crow__": ((-1.0, 0.0, 2.9), (-12, 0, 8)), "__ground__": 0.12},
                       STAND, L_OUT, R_FLAME_HI)
P["mm_flame3"] = merge(P["mm_flame2"], {"__crow__": ((-1.1, 0.0, 2.6), (-24, 0, -8)), "Head": D(-18, 4, 6)})
P["mm_bow"] = merge({"LowerTorso": D(0, 0, -6), "UpperTorso": D(38, 0, 8), "Head": D(8, 0, -6), "__crow__": ((-0.2, -0.5, 0.2), (44, 0, 0)), "__ground__": 0.0},
                    legs((0.06, -0.15, -0.98), (0.02, 0.15, -0.98), fl=(0.0, -0.95, -0.2)), SWEEP)
P["mm_rise"] = merge({"LowerTorso": D(0, 0, 3), "UpperTorso": D(-9, 0, -5), "Head": D(-20, 0, 8), "__crow__": ((0.1, 0, 0.45), (-30, 0, 10)), "__ground__": 0.1},
                     STAND, {"RightUpperArm": (-0.75, -0.2, -0.6), "RightLowerArm": (-0.7, -0.25, -0.6), "RightHand": (-0.6, -0.25, -0.7),
                             "LeftUpperArm": (0.5, 0.05, -0.85), "LeftLowerArm": (0.45, 0.0, -0.88), "LeftHand": (0.4, 0.0, -0.9)})
P["mm_glance"] = merge(P["pres_a"], {"Head": D(-4, -26, 10), "UpperTorso": D(-2, 0, -6), "__crow__": ((0.0, 0.0, -0.1), (22, 0, -4))})
# Pose (hold)
P["mp_a"] = merge({"UpperTorso": D(-8, 0, -4), "Head": D(-16, 0, 6), "__crow__": ((-1.1, 0.0, 2.7), (-30, 0, 0)), "__ground__": 0.1}, STAND, L_OUT, R_FLAME)
P["mp_b"] = merge({"UpperTorso": D(-10, 0, -2), "Head": D(-19, 2, 8), "__crow__": ((-1.05, 0.0, 2.8), (-22, 0, 4)), "__ground__": 0.12}, STAND, L_OUT, R_FLAME_HI)
P["mp_c"] = merge({"UpperTorso": D(-8, 0, -5), "Head": D(-16, -3, 4), "__crow__": ((-1.1, 0.0, 2.7), (-34, 0, -4)), "__ground__": 0.1}, STAND, L_OUT, R_FLAME)
# Mastered (hold): BOTH arms straight up (the Pose keeps one arm out), the crow flung up above the hat; legs and floor lock identical
L_FLAME = {"LeftUpperArm": (0.3, -0.05, 0.95), "LeftLowerArm": (0.2, -0.05, 0.98), "LeftHand": (0.12, -0.05, 0.99)}
L_FLAME_HI = {"LeftUpperArm": (0.22, -0.08, 0.97), "LeftLowerArm": (0.14, -0.06, 0.99), "LeftHand": (0.08, -0.05, 0.99)}
P["mx_a"] = merge({"UpperTorso": D(-12, 0, -2), "Head": D(-22, 0, 4), "__crow__": ((-1.1, 0.0, 3.1), (-30, 0, 0)), "__ground__": 0.1}, STAND, L_FLAME, R_FLAME)
P["mx_b"] = merge({"UpperTorso": D(-15, 0, -1), "Head": D(-26, 0, 6), "__crow__": ((-1.0, 0.0, 3.3), (-12, 0, 10)), "__ground__": 0.1}, STAND, L_FLAME_HI, R_FLAME_HI)
P["mx_c"] = merge({"UpperTorso": D(-12, 0, -3), "Head": D(-22, -3, 2), "__crow__": ((-1.1, 0.0, 3.1), (-34, 0, -8)), "__ground__": 0.1}, STAND, L_FLAME, R_FLAME)
# Social idle: the crow cradled on the forearm (shipped Mastery pose), calm sway
P["ms_a"] = merge(P["mastery_c"])
P["ms_b"] = merge(P["mastery_c"], {"Head": D(2, -16, 14), "UpperTorso": D(3, 0, 6)})
P["ms_c"] = merge(P["mastery_c"], {"Head": D(-2, -4, 6), "UpperTorso": D(1, 0, 2), "__crow__": ((-2.05, 0.0, 2.05), (-6, 0, 8))})
P["ms_d"] = merge(P["mastery_c"], {"Head": D(4, 12, 6), "UpperTorso": D(3, 0, -2), "__crow__": ((-2.05, 0.0, 1.95), (10, 0, 2))})
# Ready (loop): coil -> spring (caw) -> shake
P["mr_b"] = merge(P["ready_b"], {"__crow__": ((0.1, 0, 0.5), (-34, 0, 10))})
mp_keys = P  # noqa: F841


def apply_key(arm, key):
    cp.apply_clip_pose(key, arm)
    root = P[key].get("__root__")
    return root[0][2] if root else 0.0


S = "Scarecrow"
CLIPS = dict([
    mc.clip(S, "Emote",
            [(0, "pres_a"), (10, "mm_draw"), (24, "mm_flame"), (34, "mm_flame2"), (46, "mm_flame3"), (56, "mm_flame2"), (66, "mm_flame"),
             (80, "mm_bow"), (92, "mm_bow"), (104, "mm_rise"), (112, "mm_glance"), (122, "pres_a")],
            [(10, "DrawUp"), (24, "Flame"), (34, "CrowFlap"), (80, "BowStart"), (112, "CrowGlance")], interp={24: "BACK"}),
    mc.clip(S, "Pose", [(0, "mp_a"), (20, "mp_b"), (40, "mp_c"), (60, "mp_a")], [(0, "Hold"), (20, "Sway")]),
    mc.clip(S, "SocialIdle", [(0, "ms_a"), (24, "ms_b"), (48, "ms_c"), (72, "ms_d"), (92, "ms_c"), (108, "ms_a")], [(24, "GlanceAtCrow"), (72, "GlanceAway")]),
    mc.clip(S, "Ready", [(0, "ready_a"), (14, "mr_b"), (26, "ready_c"), (38, "ready_a"), (51, "ready_a")], [(0, "Coil"), (14, "Spring"), (26, "Shake")]),
    mc.clip(S, "Mastered", [(0, "mx_a"), (20, "mx_b"), (40, "mx_c"), (60, "mx_a")], [(0, "Triumph"), (20, "CrowFlap")]),
])

mc.run(S, apply_key, CLIPS, arm=None, ground_snap=False,
       cams=[((-4.5, -14.0, 6.0), (0, 0.2, 3.5), 50), ((-15.0, 0.0, 5.4), (0, 0.2, 3.5), 50)],
       baseline=["SS_Scarecrow_Idle", "SS_Scarecrow_Select", "SS_Scarecrow_Ready", "SS_Scarecrow_Mastery"])
