"""Patchwork Monster Mastery clips (ladder candles 2, 5, 6, 9): Emote, Pose, SocialIdle, Ready.

Background Blender only; the skin .blend is opened and NEVER saved (a NEW anim .blend is written):

  blender -b --factory-startup art/blender/monsters/patchwork/default/SS_Patchwork_Default.blend \
      --python tools/blender/patchwork/mastery_animations.py

Poses go through patchwork_clips (same engine as the shipped clips): the stiff wooden RIGHT arm and the floppy stuffed LEFT arm. The wooden
fist is the candle's flame; the stitched doll is quietly, stiffly proud, with a static shiver of delight.

  SS_Patchwork_Mastery_Emote (once, 3.9 s): chest out, wooden fist to the heart, then hauled up overhead like a torch with a hop, a
      shiver of static, the stuffed arm waving, back to the heart for a small stiff nod.
  SS_Patchwork_Mastery_Pose (loop, 2.0 s): the proud hold: wooden fist raised and flexed, stuffed hand on the hip, chin up, slow breath.
  SS_Patchwork_Mastery_SocialIdle (loop, 3.4 s): the lopsided lobby idle: breathing seam, the stuffed mitten patting the cheek, head glancing.
  SS_Patchwork_Mastery_Ready (loop, 1.6 s): squared up and rocking: the wooden fist stamps into the stuffed palm on the beat.
"""

import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "mastery"))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "presentation"))
sys.path.insert(0, os.path.dirname(HERE))
import mastery_common as mc  # noqa: E402
import patchwork_clips as pc  # noqa: E402
from patchwork_poses import FLAT, legs  # noqa: E402

pose, R, T, wood, soft, P = pc.pose, pc.R, pc.T, pc.wood, pc.soft, pc.POSES

HEART = wood((-0.5, -0.6, -0.5), (0.45, -0.85, 0.15), (0.5, -0.8, 0.25))
STAND_LEGS = legs((0.08, -0.15, -0.98), (0.0, 0.1, -0.99), FLAT, ur=(-0.08, 0.15, -0.98), lr=(0.0, 0.2, -0.97), fr=FLAT)
TORCH = wood((-0.45, -0.1, 0.9), (-0.3, -0.1, 0.95), (-0.2, -0.1, 0.98))
TORCH_HI = wood((-0.38, -0.12, 0.92), (-0.24, -0.1, 0.97), (-0.14, -0.1, 0.99))
HIP_SOFT = soft((0.9, 0.05, -0.35), (0.3, -0.5, -0.85), (-0.1, -0.7, -0.7))
WAVE_SOFT = soft((0.95, -0.1, 0.25), (0.8, -0.15, 0.55), (0.6, -0.1, 0.78))

# Emote
pose("m_heart", R(0.04), T(lo=(0, 0, 3), up=(-8, 0, -4), head=(-10, 0, 6), curl=10), HEART, soft((0.9, -0.2, -0.25), (0.85, -0.3, -0.05), (0.8, -0.3, 0.0)))
pose("m_up", R(0.12, -2), T(lo=(0, 0, -3), up=(-9, 0, -8), head=(-12, 0, 10), curl=14), STAND_LEGS, TORCH, WAVE_SOFT)
pose("m_up2", R(0.2, -3), T(lo=(0, 0, -4), up=(-11, 0, -10), head=(-14, 0, 12), curl=18), STAND_LEGS, TORCH_HI, soft((0.95, -0.1, 0.35), (0.85, -0.15, 0.6), (0.65, -0.1, 0.8)))
for i, (a, c) in enumerate(((1.6, 14), (-1.4, -12), (1.2, 10), (-1.0, -8))):
    pose(f"m_zap{i}", R(0.2, -3), T(lo=(0, 0, -4 + a), up=(-11 + a, a, -10), head=(-14, 0, 12 + a), curl=18 + c), STAND_LEGS, TORCH_HI,
         soft((0.95, -0.1, 0.35 + 0.03 * a), (0.85, -0.15, 0.6), (0.65, -0.1, 0.8)))
pose("m_hop", R(0.34, -4), T(lo=(0, 0, -4), up=(-8, 0, -10), head=(-10, 0, 12), curl=16),
     legs((0.03, -0.3, -0.95), (0.0, 0.2, -0.98), FLAT, ur=(-0.03, 0.3, -0.95), lr=(0.0, 0.5, -0.86), fr=FLAT), TORCH_HI, WAVE_SOFT)
pose("m_nod", R(0.0), T(lo=(0, 0, 2), up=(4, 0, 2), head=(10, 0, -2), curl=2), HEART, soft((0.6, 0.1, -0.8), (0.55, 0.1, -0.84), (0.5, 0.1, -0.86)))
# Pose (hold)
pose("p_a", R(0.05), T(lo=(0, 0, 3), up=(-6, 0, -6), head=(-8, 0, 10), curl=10), STAND_LEGS, TORCH, HIP_SOFT)
pose("p_b", R(0.09), T(lo=(0, 0, 2), up=(-8, 0, -4), head=(-11, 0, 8), curl=14), STAND_LEGS, TORCH_HI, HIP_SOFT)
pose("p_c", R(0.06), T(lo=(0, 0, 4), up=(-6, 0, -8), head=(-8, 0, 12), curl=6), STAND_LEGS, TORCH, HIP_SOFT)
# Mastered (hold): BOTH arms thrown up, the wooden fist and the floppy stuffed arm together, chest out, head flung back; legs identical
UP_SOFT = soft((0.5, -0.1, 0.86), (0.32, -0.1, 0.94), (0.2, -0.1, 0.98))
UP_SOFT_HI = soft((0.42, -0.12, 0.9), (0.26, -0.1, 0.96), (0.14, -0.1, 0.99))
UP_SOFT_C = soft((0.56, -0.1, 0.82), (0.4, -0.1, 0.92), (0.3, -0.1, 0.95))
pose("x_a", R(0.05), T(lo=(0, 0, 3), up=(-12, 0, -4), head=(-18, 0, 8), curl=16), STAND_LEGS, TORCH, UP_SOFT)
pose("x_b", R(0.09), T(lo=(0, 0, 2), up=(-15, 0, -3), head=(-22, 0, 6), curl=22), STAND_LEGS, TORCH_HI, UP_SOFT_HI)
pose("x_c", R(0.06), T(lo=(0, 0, 4), up=(-12, 0, -6), head=(-19, 0, 10), curl=10), STAND_LEGS, TORCH, UP_SOFT_C)
# Social idle
SELF_CHEEK = soft((0.35, -0.5, 0.2), (-0.2, -0.75, 0.7), (-0.5, -0.45, 0.78))
pose("s_a", pc.POSES["idle_a"])
pose("s_b", R(0.04, 0, 0, -1), T(lo=(0, 0, 2), up=(-1, 2, -3), head=(2, 0, -14), curl=-6),
     {"RightUpperArm": ("d", (-1, 0, 1))}, SELF_CHEEK)
pose("s_c", pc.POSES["idle_c"])
pose("s_d", R(0.02, 0, 0, 1), T(lo=(0, 0, -1), up=(3, -1, 2), head=(4, 0, 14), curl=4), {"RightUpperArm": ("d", (4, 0, 3)),
     "LeftUpperArm": ("d", (-3, 0, -2)), "LeftLowerArm": ("d", (-6, 0, 0)), "LeftHand": ("d", (-8, 0, 0))})
# Ready: ready_a / ready_b with a rock between
pose("r_a", pc.POSES["ready_a"])
pose("r_b", pc.POSES["ready_b"])
pose("r_c", R(-0.4, 6), T(lo=(0, 0, 4), up=(10, 0, -2), head=(-6, 0, 4)),
     legs((0.14, -0.58, -0.8), (0.0, 0.36, -0.93), FLAT, ur=(-0.16, -0.48, -0.86), lr=(0.0, 0.36, -0.93), fr=FLAT),
     wood((-0.3, 0.0, -0.95), (-0.3, -0.85, -0.1), (-0.3, -0.9, 0.0)), soft((0.7, -0.4, -0.55), (0.65, -0.5, -0.5), (0.55, -0.55, -0.4)))


def apply_key(arm, key):
    pc.apply(key, arm)
    root = P[key].get("__root__")
    return root[0][2] if root else 0.0


S = "Patchwork"
CLIPS = dict([
    mc.clip(S, "Emote",
            [(0, "idle_a"), (12, "m_heart"), (26, "m_up"), (36, "m_up2"), (40, "m_zap0"), (43, "m_zap1"), (46, "m_zap2"), (49, "m_zap3"),
             (56, "m_up2"), (66, "m_hop"), (74, "m_up2"), (88, "m_heart"), (100, "m_nod"), (114, "idle_a")],
            [(12, "ChestOut"), (26, "Torch"), (40, "StaticShiver"), (66, "Hop"), (100, "Nod")],
            interp={40: "LINEAR", 43: "LINEAR", 46: "LINEAR", 49: "LINEAR", 26: "BACK"}),
    mc.clip(S, "Pose", [(0, "p_a"), (20, "p_b"), (40, "p_c"), (60, "p_a")], [(0, "Hold"), (20, "Breathe")]),
    mc.clip(S, "SocialIdle", [(0, "s_a"), (26, "s_b"), (50, "s_c"), (76, "s_d"), (102, "s_a")], [(26, "CheekPat"), (76, "GlanceAway")]),
    mc.clip(S, "Ready", [(0, "r_a"), (12, "r_b"), (24, "r_a"), (36, "r_c"), (48, "r_a")], [(0, "SquareUp"), (12, "Stamp")]),
    mc.clip(S, "Mastered", [(0, "x_a"), (20, "x_b"), (40, "x_c"), (60, "x_a")], [(0, "Triumph"), (20, "Peak")]),
])

mc.run(S, apply_key, CLIPS, arm=None, cams=[((-4.5, -14.0, 6.0), (0, 0.2, 3.4), 50), ((-15.0, 0.0, 5.4), (0, 0.2, 3.4), 50)],
       baseline=["SS_Patchwork_Idle", "SS_Patchwork_Select", "SS_Patchwork_Ready", "SS_Patchwork_Mastery"])
