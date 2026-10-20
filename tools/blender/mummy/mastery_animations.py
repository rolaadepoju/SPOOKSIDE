"""Mummy Monster Mastery clips (ladder candles 2, 5, 6, 9): Emote, Pose, SocialIdle, Ready.

Background Blender only; the skin .blend is opened and NEVER saved (a NEW anim .blend is written):

  blender -b --factory-startup art/blender/monsters/mummy/default/SS_Mummy_Default.blend \
      --python tools/blender/mummy/mastery_animations.py

Poses go through mummy_anim_poses / mummy_poses (arm shapes are rigid rotations of the upper arm: no elbow stretch). The Mummy is shy, so
its Mastery is pride it cannot quite believe: a mitten raised high as the flame, then both mittens flying to the cheeks.

  SS_Mummy_Mastery_Emote (once, 4.1 s): wrings the mittens shyly, peeks up, thrusts one mitten high like a flame with the headcloth
      streaming and the chest out, hugs both mittens to the cheeks with a happy wobble, then a small embarrassed nod.
  SS_Mummy_Mastery_Pose (loop, 2.0 s): chin up, one mitten raised with the flame, the other on the hip, lappets and tail drifting.
  SS_Mummy_Mastery_SocialIdle (loop, 3.6 s): shy lobby idle: mittens wrung at the chest, head glancing down and away, the tail curling.
  SS_Mummy_Mastery_Ready (loop, 1.6 s): a springy crouch and little hop with both mittens flung up, the tail whipping.
"""

import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "mastery"))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "presentation"))
sys.path.insert(0, os.path.dirname(HERE))
import mastery_common as mc  # noqa: E402
import mummy_anim_poses as ap  # noqa: E402
import mummy_poses as mp  # noqa: E402
from mummy_poses import D, merge  # noqa: E402

P = ap.POSES
FLAME = (-160, 12, -14)  # mitten straight up
FLAME_HI = (-168, 8, -10)
CHEEKS = (-100, 20, -75)  # mitten hugged to the cheek
# Emote
P["mm_peek"] = merge({"UpperTorso": D(2, 0, -4), "Head": D(-6, 0, 12)}, ap.left(ap.CHEST), ap.right((-95, 30, -55)), ap.cloth(2, 6), ap.tail(4, 10, 6, 16))
P["mm_rise"] = merge({"UpperTorso": D(-4, 0, 3), "Head": D(-8, -2, -6)}, ap.left(ap.HIP), ap.right((-110, 15, -30)), ap.cloth(-6, 10), ap.tail(10, -4, 14, -6))
P["mm_flame"] = merge({"__root__": ((0, 0, 0.06), (0, 0, 0)), "UpperTorso": D(-9, 0, -4), "Head": D(-12, -3, -8)}, ap.left(ap.HIP),
                      ap.right(FLAME), ap.cloth(-14, 20), ap.tail(18, -6, 22, -8))
P["mm_flame2"] = merge({"__root__": ((0, 0, 0.1), (0, 0, 0)), "UpperTorso": D(-11, 0, -5), "Head": D(-14, -3, -10)}, ap.left(ap.HIP),
                       ap.right(FLAME_HI), ap.cloth(-18, 26), ap.tail(22, -8, 28, -10))
P["mm_cheek"] = merge({"UpperTorso": D(-2, 0, 4), "Head": D(6, 6, 14)}, ap.left(CHEEKS), ap.right(CHEEKS), ap.cloth(6, 4), ap.tail(-4, 14, -6, 24))
P["mm_cheek2"] = merge({"UpperTorso": D(-1, 0, -4), "Head": D(8, -6, -14)}, ap.left(CHEEKS), ap.right(CHEEKS), ap.cloth(4, 8), ap.tail(-4, -14, -6, -24))
P["mm_nod"] = merge({"UpperTorso": D(7, 0, 2), "Head": D(14, 0, 6)}, ap.left(ap.HIP), ap.right(ap.HIP), ap.cloth(10, 4), ap.tail(-4, 4, -6, 8))
# Pose (hold)
P["mp_a"] = merge({"UpperTorso": D(-8, 0, -4), "Head": D(-12, -3, -8), "LowerTorso": D(0, 0, 2)}, ap.left(ap.HIP), ap.right(FLAME), ap.cloth(-8, 14),
                  ap.tail(14, 6, 18, 8))
P["mp_b"] = merge({"__root__": ((0, 0, 0.04), (0, 0, 0)), "UpperTorso": D(-10, 0, -5), "Head": D(-14, -2, -10), "LowerTorso": D(0, 0, 3)}, ap.left(ap.HIP),
                  ap.right(FLAME_HI), ap.cloth(-12, 18), ap.tail(18, -4, 22, -6))
P["mp_c"] = merge({"UpperTorso": D(-8, 0, -2), "Head": D(-11, -5, -6), "LowerTorso": D(0, 0, 1)}, ap.left(ap.HIP), ap.right(FLAME), ap.cloth(-6, 16),
                  ap.tail(14, -8, 18, -12))
# Mastered (hold): the shy one finally lets go: BOTH mittens thrown straight up, chin high, chest out, headcloth and tail streaming
MX_ARMS = (-165, 16, -18)
MX_ARMS_HI = (-170, 10, -12)
P["mx_a"] = merge({"UpperTorso": D(-12, 0, -2), "Head": D(-18, 0, -4), "LowerTorso": D(0, 0, 1)}, ap.left(MX_ARMS), ap.right(MX_ARMS), ap.cloth(-16, 24),
                  ap.tail(20, 4, 24, 6))
P["mx_b"] = merge({"UpperTorso": D(-15, 0, -3), "Head": D(-22, 0, -6), "LowerTorso": D(0, 0, 2)}, ap.left(MX_ARMS_HI), ap.right(MX_ARMS_HI),
                  ap.cloth(-22, 30), ap.tail(26, -4, 30, -6))
P["mx_c"] = merge({"UpperTorso": D(-12, 0, 2), "Head": D(-19, -3, 4), "LowerTorso": D(0, 0, -1)}, ap.left(MX_ARMS), ap.right(MX_ARMS), ap.cloth(-18, 26),
                  ap.tail(22, -8, 26, -12))
# Social idle (shy)
P["ms_a"] = merge({"UpperTorso": D(5, 0, -3), "Head": D(8, 3, 16)}, ap.left(ap.CHEST), ap.right(ap.CHEST), ap.cloth(8, 0, 6, 0), ap.tail(-6, 18, -8, 28))
P["ms_b"] = merge({"UpperTorso": D(4, 0, 3), "Head": D(4, -3, -10)}, ap.left((-95, 50, -60)), ap.right((-85, 45, -75)), ap.cloth(6, 4, 8, 2),
                  ap.tail(-4, -4, -6, 4))
P["ms_c"] = merge({"UpperTorso": D(6, 0, -2), "Head": D(14, 4, 20)}, ap.left(ap.CHEST), ap.right(ap.CHEST), ap.cloth(10, 0, 8, 0), ap.tail(-8, 22, -10, 34))
P["ms_d"] = merge({"UpperTorso": D(2, 0, 4), "Head": D(0, -5, -18)}, ap.left((-95, 50, -60)), ap.right((-85, 45, -75)), ap.cloth(4, 4, 6, 2),
                  ap.tail(-2, -10, -4, -6))
# Ready (loop)
P["mr_crouch"] = merge(P["ready_crouch"], ap.left((-70, 35, -60)), ap.right((-70, 35, -60)))
P["mr_hop"] = merge(P["ready_hop"], ap.left((-125, 12, -25)), ap.right((-125, 12, -25)))
P["mr_land"] = merge(P["ready_land"], ap.left((-60, 30, -50)), ap.right((-60, 30, -50)))
mp.POSES.update(P)


def apply_key(arm, key):
    mp.apply(key, arm)
    root = P[key].get("__root__")
    return root[0][2] if root else 0.0


S = "Mummy"
CLIPS = dict([
    mc.clip(S, "Emote",
            [(0, "idle_a"), (10, "select_a"), (22, "mm_peek"), (34, "mm_rise"), (44, "mm_flame"), (56, "mm_flame2"), (66, "mm_flame"),
             (78, "mm_cheek"), (86, "mm_cheek2"), (94, "mm_cheek"), (102, "mm_cheek2"), (114, "mm_nod"), (124, "idle_a")],
            [(10, "Shy"), (44, "Flame"), (78, "Cheeks"), (114, "Nod")], interp={34: "BACK"}),
    mc.clip(S, "Pose", [(0, "mp_a"), (20, "mp_b"), (40, "mp_c"), (60, "mp_a")], [(0, "Hold"), (20, "Lift")]),
    mc.clip(S, "SocialIdle", [(0, "ms_a"), (28, "ms_b"), (52, "ms_c"), (80, "ms_d"), (108, "ms_a")], [(28, "GlanceAway"), (80, "GlanceBack")]),
    mc.clip(S, "Ready", [(0, "mr_crouch"), (12, "mr_hop"), (22, "mr_land"), (34, "mr_crouch"), (48, "mr_crouch")], [(0, "Crouch"), (12, "Hop")]),
    mc.clip(S, "Mastered", [(0, "mx_a"), (20, "mx_b"), (40, "mx_c"), (60, "mx_a")], [(0, "LetGo"), (20, "Peak")]),
])

mc.run(S, apply_key, CLIPS, arm=None,
       cams=[((-4.5, -14.0, 6.0), (0, 0.2, 3.6), 50), ((-15.0, 0.0, 5.4), (0, 0.2, 3.6), 50)],
       baseline=["SS_Mummy_Idle", "SS_Mummy_Select", "SS_Mummy_Ready"])
