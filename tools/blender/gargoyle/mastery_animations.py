"""Gargoyle Monster Mastery clips (ladder candles 2, 5, 6, 9): Emote, Pose, SocialIdle, Ready.

Background Blender only; the skin .blend is opened and NEVER saved (a NEW anim .blend is written):

  blender -b --factory-startup art/blender/monsters/gargoyle/default/SS_Gargoyle_Default.blend \
      --python tools/blender/gargoyle/mastery_animations.py

Poses go through gargoyle_anim_poses / gargoyle_poses (segment directions, wings(open, fold, lean), root dz). The rooftop grump is proud
the way a stone is: reluctantly, heavily, and with the wings thrown open once. One fist raised high is the candle's flame.

  SS_Gargoyle_Mastery_Emote (once, 3.9 s): a scowling hunch, the wings snap wide with the chest out, one fist hauled up high as the flame,
      held with a grumble tremor, then two heavy thumps of the fist on the chest, the wings folding back and a gruff nod.
  SS_Gargoyle_Mastery_Pose (loop, 2.0 s): the proud hold: fist raised, wings half open, chest out, a slow heavy breath.
  SS_Gargoyle_Mastery_SocialIdle (loop, 3.8 s): sullen arms-crossed lobby perch: head turning away and back, a slow wing twitch.
  SS_Gargoyle_Mastery_Ready (loop, 1.6 s): a stone-stiff flex: coils low with the wings kicking half open and snaps up with a glare.
"""

import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "mastery"))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "presentation"))
sys.path.insert(0, os.path.dirname(HERE))
import gargoyle_anim_poses as ap  # noqa: E402
import gargoyle_poses as gp  # noqa: E402
import mastery_common as mc  # noqa: E402
from gargoyle_anim_poses import GRUMP_ARMS, LL, RL, rarms, root  # noqa: E402
from gargoyle_poses import D, merge, wings  # noqa: E402

P = gp.POSES
STAND = merge(LL((0.06, -0.35, -0.94), (0, 0.2, -0.98), (0, -0.97, -0.15)), RL((0.06, -0.35, -0.94), (0, 0.2, -0.98), (0, -0.97, -0.15)))
SOFT = merge(LL((0.1, -0.5, -0.87), (0, 0.3, -0.95), (0, -0.97, -0.15)), RL((0.1, -0.5, -0.87), (0, 0.3, -0.95), (0, -0.97, -0.15)))
# left arm as in GRUMP; right arm raised (given left-handed, mirrored by rarms)
FLAME = rarms((0.75, -0.5, -1.1), (0.15, -0.4, -0.95), (0.05, -0.35, -0.8), (0.45, -0.1, 0.9), (0.2, -0.1, 0.97), (0.1, -0.1, 0.99))
FLAME_HI = rarms((0.75, -0.5, -1.1), (0.15, -0.4, -0.95), (0.05, -0.35, -0.8), (0.4, -0.12, 0.92), (0.15, -0.1, 0.98), (0.08, -0.1, 0.99))
HEART = rarms((0.75, -0.5, -1.1), (0.15, -0.4, -0.95), (0.05, -0.35, -0.8), (0.3, -0.3, -0.9), (-0.5, -0.7, 0.3), (-0.5, -0.6, 0.5))
HEART_IN = rarms((0.75, -0.5, -1.1), (0.15, -0.4, -0.95), (0.05, -0.35, -0.8), (0.3, -0.34, -0.89), (-0.55, -0.68, 0.2), (-0.55, -0.6, 0.4))
CROSSED = rarms((0.35, -0.35, -0.87), (-0.7, -0.65, -0.1), (-0.7, -0.6, -0.2), (0.35, -0.35, -0.87), (-0.7, -0.65, -0.1), (-0.7, -0.6, -0.2))
FISTS_UP = rarms((0.85, -0.35, -0.5), (0.5, -0.4, -0.75), (0.3, -0.3, -0.9), (0.85, -0.35, -0.5), (0.5, -0.4, -0.75), (0.3, -0.3, -0.9))
FISTS_GUARD = rarms((0.5, -0.65, -0.55), (0.1, -0.9, 0.2), (0.0, -0.85, 0.2), (0.5, -0.65, -0.55), (0.1, -0.9, 0.2), (0.0, -0.85, 0.2))

# Emote
P["mm_hunch"] = merge(root(dz=-0.1), {"UpperTorso": D(10), "Head": D(14, 0, -6)}, GRUMP_ARMS, wings(-6, -10, lean=2), SOFT)
P["mm_open"] = merge(root(dz=0.1), {"UpperTorso": D(-9), "Head": D(-12, 0, 6)}, FISTS_UP, wings(34, 18, lean=-4), STAND)
P["mm_flame"] = merge(root(dz=0.14), {"UpperTorso": D(-10), "Head": D(-14, 0, 8)}, FLAME, wings(34, 18, lean=-4), STAND)
P["mm_flame2"] = merge(root(dz=0.16), {"UpperTorso": D(-11), "Head": D(-15, 0, 6)}, FLAME_HI, wings(36, 19, lean=-5), STAND)
P["mm_thump"] = merge(root(dz=-0.02), {"UpperTorso": D(-4), "Head": D(-4, 0, 4)}, HEART, wings(20, 10, lean=-2), STAND)
P["mm_thump2"] = merge(root(dz=-0.08), {"UpperTorso": D(4), "Head": D(4, 0, 4)}, HEART_IN, wings(14, 6, lean=0), SOFT)
P["mm_nod"] = merge(root(dz=-0.08), {"UpperTorso": D(8), "Head": D(16, 0, -4)}, GRUMP_ARMS, wings(-4, -6, lean=2), SOFT)
# Pose (hold)
P["mp_a"] = merge(root(dz=0.02), {"UpperTorso": D(-8), "Head": D(-10, 0, 8)}, FLAME, wings(22, 10, lean=-3), STAND)
P["mp_b"] = merge(root(dz=0.05), {"UpperTorso": D(-10), "Head": D(-12, 0, 6)}, FLAME_HI, wings(26, 12, lean=-4), STAND)
P["mp_c"] = merge(root(dz=0.03), {"UpperTorso": D(-8), "Head": D(-10, 0, 10)}, FLAME, wings(20, 9, lean=-2), STAND)
# Mastered (hold): BOTH fists straight up, the wings thrown FULLY open (wider than any other clip), chest out, head back; legs identical
BOTH_UP = rarms((0.45, -0.1, 0.9), (0.2, -0.1, 0.97), (0.1, -0.1, 0.99), (0.45, -0.1, 0.9), (0.2, -0.1, 0.97), (0.1, -0.1, 0.99))
BOTH_UP_HI = rarms((0.4, -0.12, 0.92), (0.15, -0.1, 0.98), (0.08, -0.1, 0.99), (0.4, -0.12, 0.92), (0.15, -0.1, 0.98), (0.08, -0.1, 0.99))
P["mx_a"] = merge(root(dz=0.0), {"UpperTorso": D(-12), "Head": D(-18, 0, 4)}, BOTH_UP, wings(46, 24, lean=-5), STAND)
P["mx_b"] = merge(root(dz=0.0), {"UpperTorso": D(-15), "Head": D(-22, 0, 2)}, BOTH_UP_HI, wings(52, 28, lean=-6), STAND)
P["mx_c"] = merge(root(dz=0.0), {"UpperTorso": D(-12, 0, 3), "Head": D(-19, 0, 6)}, BOTH_UP, wings(48, 25, lean=-5), STAND)
# Social idle
P["ms_a"] = merge(root(dz=-0.08), {"UpperTorso": D(4), "Head": D(10, 0, 8)}, CROSSED, wings(-6, -8), SOFT)
P["ms_b"] = merge(root(dz=-0.06), {"UpperTorso": D(3, 0, -4), "Head": D(12, 0, 28)}, CROSSED, wings(-4, -6), SOFT)
P["ms_c"] = merge(root(dz=-0.08), {"UpperTorso": D(4, 0, 2), "Head": D(8, 0, -2)}, CROSSED, wings(4, 0, lean=1), SOFT)
P["ms_d"] = merge(root(dz=-0.07), {"UpperTorso": D(3, 0, 4), "Head": D(12, 0, -28)}, CROSSED, wings(-7, -10), SOFT)
# Ready
P["mr_a"] = merge(P["sd_crouch"], {"__root__": ((0, 0, -0.45), (0, 0, 0)), "Head": D(8)}, FISTS_GUARD, wings(8, 0))
P["mr_b"] = merge(root(dz=0.1), {"UpperTorso": D(-8), "Head": D(-10, 0, 8)}, FISTS_UP, wings(30, 16, lean=-4), STAND)
P["mr_c"] = merge(root(dz=-0.2), {"UpperTorso": D(6, 0, 5), "Head": D(4, 0, -16)}, FISTS_GUARD, wings(12, 4, lean=2), SOFT)


def apply_key(arm, key):
    gp.apply(key, arm)
    r = P[key].get("__root__")
    return r[0][2] if r else 0.0


S = "Gargoyle"
CLIPS = dict([
    mc.clip(S, "Emote",
            [(0, "idle_a"), (9, "mm_hunch"), (22, "mm_open"), (34, "mm_flame"), (46, "mm_flame2"), (54, "mm_flame"), (62, "mm_flame2"),
             (74, "mm_thump"), (80, "mm_thump2"), (88, "mm_thump"), (94, "mm_thump2"), (106, "mm_nod"), (117, "idle_a")],
            [(9, "Glare"), (22, "WingsOpen"), (34, "Flame"), (74, "Thump"), (88, "Thump"), (106, "Nod")], interp={22: "BACK", 74: "EXPO", 88: "EXPO"}),
    mc.clip(S, "Pose", [(0, "mp_a"), (20, "mp_b"), (40, "mp_c"), (60, "mp_a")], [(0, "Hold"), (20, "Breathe")]),
    mc.clip(S, "SocialIdle", [(0, "ms_a"), (30, "ms_b"), (52, "ms_c"), (80, "ms_d"), (100, "ms_c"), (114, "ms_a")], [(30, "TurnAway"), (80, "TurnBack")]),
    mc.clip(S, "Ready", [(0, "mr_a"), (13, "mr_b"), (26, "mr_c"), (38, "mr_a"), (48, "mr_a")], [(0, "Coil"), (13, "Snap")]),
    mc.clip(S, "Mastered", [(0, "mx_a"), (20, "mx_b"), (40, "mx_c"), (60, "mx_a")], [(0, "WingsWide"), (20, "Peak")]),
])

mc.run(S, apply_key, CLIPS, arm=None, cams=[((-4.5, -14.0, 6.0), (0, 0.2, 3.4), 50), ((-15.0, 0.0, 5.4), (0, 0.2, 3.4), 50)],
       baseline=["SS_Gargoyle_Idle", "SS_Gargoyle_Select", "SS_Gargoyle_Ready", "SS_Gargoyle_Mastery"])
