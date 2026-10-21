"""Gargoyle Monster Collection clips (Coin cosmetics): SocialIdle "Pigeon Shoo", Ready "Knuckle Down", Pose "Rooftop Perch".

Background Blender only; the skin .blend is opened and NEVER saved:
  bash tools/blender/run_collection_clips.sh gargoyle

Same pose DSL as mastery_animations.py (gargoyle_anim_poses / gargoyle_poses). Everyday rooftop grump moments, no raised fist.
  SS_Gargoyle_Collection_SocialIdle (loop): a pigeon lands on the right shoulder: flinch, swat it off, glare after it, wing twitch, settle into the sulk.
  SS_Gargoyle_Collection_Ready (loop): drops forward onto its knuckles like a perched gargoyle about to pounce, wings half raised, a low growl bob.
  SS_Gargoyle_Collection_Pose (loop hold): crouched perch, chin on both fists, wings folded close, a slow heavy breath.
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
import gargoyle_anim_poses as ap  # noqa: E402,F401
import gargoyle_poses as gp  # noqa: E402
from gargoyle_anim_poses import GRUMP_ARMS, LL, RL, rarms, root  # noqa: E402
from gargoyle_poses import D, merge, wings  # noqa: E402

P = gp.POSES
STAND = merge(LL((0.06, -0.35, -0.94), (0, 0.2, -0.98), (0, -0.97, -0.15)), RL((0.06, -0.35, -0.94), (0, 0.2, -0.98), (0, -0.97, -0.15)))
SOFT = merge(LL((0.1, -0.5, -0.87), (0, 0.3, -0.95), (0, -0.97, -0.15)), RL((0.1, -0.5, -0.87), (0, 0.3, -0.95), (0, -0.97, -0.15)))
HANG = (0.75, -0.5, -1.1), (0.15, -0.4, -0.95), (0.05, -0.35, -0.8)  # the left-handed GRUMP arm


def arms_with_right(r):
    """Left arm hangs heavy (as GRUMP); the right arm is r = (upper, lower, hand), given left-handed."""
    return rarms(*HANG, *r)


# ---- SocialIdle "Pigeon Shoo" --------------------------------------------------------------------------------------
SULK = arms_with_right(HANG)
RAISED = ((0.55, -0.6, 0.3), (0.2, -0.9, 0.5), (0.0, -0.8, 0.5))  # right hand up defensively at the shoulder
WINDBACK = ((0.5, 0.1, 0.75), (0.45, 0.3, 0.85), (0.4, 0.3, 0.85))  # backhand cocked beside the ear
SWEEP = ((1.0, -0.4, 0.1), (1.0, -0.45, 0.05), (0.9, -0.5, 0.0))  # swatted wide
P["cs_a"] = merge(root(dz=-0.06), {"UpperTorso": D(7), "Head": D(12, 0, 6)}, SULK, wings(-6, -8), SOFT)
P["cs_land"] = merge(root(dz=-0.04), {"UpperTorso": D(6, 0, -3), "Head": D(8, 0, -20)}, SULK, wings(-5, -6), SOFT)
P["cs_flinch"] = merge(root(dz=-0.2), {"LowerTorso": D(6, 0, 3), "UpperTorso": D(6, 0, 4), "Head": D(14, 0, 18)}, arms_with_right(RAISED), wings(14, 8, lean=2, o_r=18, fold_r=10), SOFT)
P["cs_swat1"] = merge(root(dz=-0.12), {"UpperTorso": D(4, 0, 10), "Head": D(8, 0, 16)}, arms_with_right(WINDBACK), wings(8, 2), SOFT)
P["cs_swat2"] = merge(root(dz=-0.1), {"LowerTorso": D(0, 0, -6), "UpperTorso": D(6, 0, -10), "Head": D(6, 0, -24)}, arms_with_right(SWEEP), wings(4, 0, o_r=-2, fold_r=-6), SOFT)
P["cs_glare"] = merge(root(dz=-0.1), {"LowerTorso": D(0, 0, -8), "UpperTorso": D(5, 0, -14), "Head": D(-4, 0, -30)}, SULK, wings(-4, -6, o_r=-2, fold_r=-4), SOFT)
P["cs_glare2"] = merge(P["cs_glare"], {"Head": D(-6, 0, -31)}, wings(8, 2))
P["cs_glare3"] = merge(P["cs_glare"], {"Head": D(-2, 0, -29)}, wings(-4, -6, o_r=-4, fold_r=-8))
P["cs_settle"] = merge(root(dz=-0.12), {"UpperTorso": D(10, 0, 2), "Head": D(16, 0, 10)}, SULK, wings(-8, -10), SOFT)

# ---- Ready "Knuckle Down" ------------------------------------------------------------------------------------------
KNUCKLE_LEGS = merge(LL((0.15, -0.8, -0.5), (0, 0.55, -0.8), (0, -0.97, -0.12)), RL((0.15, -0.8, -0.5), (0, 0.55, -0.8), (0, -0.97, -0.12)))
KN_ARMS = rarms((0.45, -0.65, -0.6), (0.15, -0.75, -0.65), (0.05, -0.8, -0.5), (0.45, -0.65, -0.6), (0.15, -0.75, -0.65), (0.05, -0.8, -0.5))
KN_ARMS_B = rarms((0.45, -0.7, -0.55), (0.15, -0.8, -0.6), (0.05, -0.85, -0.45), (0.45, -0.7, -0.55), (0.15, -0.8, -0.6), (0.05, -0.85, -0.45))
P["cr_stand"] = merge(root(dz=-0.1), {"UpperTorso": D(6), "Head": D(8, 0, 6)}, GRUMP_ARMS, wings(-4, -6), SOFT)
P["cr_down"] = merge(root(dz=-0.5), {"LowerTorso": D(14), "UpperTorso": D(12), "Head": D(-20, 0, 0)}, KN_ARMS, KNUCKLE_LEGS, wings(14, 6, lean=0))
P["cr_growl_dn"] = merge(root(dz=-0.6), {"LowerTorso": D(16), "UpperTorso": D(15), "Head": D(-24, 0, 4)}, KN_ARMS_B, KNUCKLE_LEGS, wings(12, 5, lean=2))
P["cr_growl_up"] = merge(root(dz=-0.42), {"LowerTorso": D(11), "UpperTorso": D(11), "Head": D(-16, 0, -4)}, KN_ARMS, KNUCKLE_LEGS, wings(18, 8, lean=0))
P["cr_coil"] = merge(root(dz=-0.58), {"LowerTorso": D(15), "UpperTorso": D(15), "Head": D(-22, 0, 0)}, KN_ARMS_B, KNUCKLE_LEGS, wings(16, 7, lean=0))

# ---- Pose "Rooftop Perch" ------------------------------------------------------------------------------------------
PERCH_LEGS = merge(LL((0.35, -0.95, -0.1), (0, 0.85, -0.55), (0, -0.97, -0.12)), RL((0.35, -0.95, -0.1), (0, 0.85, -0.55), (0, -0.97, -0.12)))
CHIN = rarms((0.5, -0.45, -0.75), (-0.5, -0.5, 0.7), (-0.55, -0.4, 0.7), (0.5, -0.45, -0.75), (-0.5, -0.5, 0.7), (-0.55, -0.4, 0.7))
CHIN_B = rarms((0.5, -0.45, -0.75), (-0.5, -0.45, 0.74), (-0.55, -0.35, 0.74), (0.5, -0.45, -0.75), (-0.5, -0.45, 0.74), (-0.55, -0.35, 0.74))
P["cp_a"] = merge(root(dz=-0.95), {"LowerTorso": D(11), "UpperTorso": D(11), "Head": D(-4, 0, 4)}, CHIN, PERCH_LEGS, wings(-12, -20, lean=2))
P["cp_b"] = merge(root(dz=-0.9), {"LowerTorso": D(10), "UpperTorso": D(9), "Head": D(-6, 0, 3)}, CHIN_B, PERCH_LEGS, wings(-9, -16, lean=2))
P["cp_c"] = merge(P["cp_a"], {"Head": D(-3, 0, 5)}, wings(-11, -18, lean=2))


def apply_key(arm, key):
    gp.apply(key, arm)
    r = P[key].get("__root__")
    return r[0][2] if r else 0.0


S = "Gargoyle"
CLIPS = dict([
    cc.clip(S, "SocialIdle",
            [(0, "cs_a"), (20, "cs_land"), (28, "cs_flinch"), (36, "cs_swat1"), (42, "cs_swat2"), (54, "cs_glare"), (62, "cs_glare2"), (68, "cs_glare3"),
             (80, "cs_glare"), (94, "cs_settle"), (108, "cs_a")],
            [(20, "PigeonLands"), (28, "Flinch"), (42, "Swat"), (54, "Glare"), (62, "WingTwitch"), (94, "Settle")], interp={28: "BACK", 42: "EXPO"}),
    cc.clip(S, "Ready",
            [(0, "cr_stand"), (10, "cr_down"), (20, "cr_growl_dn"), (28, "cr_growl_up"), (36, "cr_growl_dn"), (44, "cr_coil"), (54, "cr_stand")],
            [(10, "KnucklesDown"), (20, "Growl"), (36, "Growl")], interp={10: "EXPO"}),
    cc.clip(S, "Pose", [(0, "cp_a"), (20, "cp_b"), (40, "cp_c"), (60, "cp_a")], [(0, "Hold"), (20, "Breathe")]),
])

cc.run(S, apply_key, CLIPS, arm=None, cams=[((-4.5, -14.0, 6.0), (0, 0.2, 3.4), 50), ((-15.0, 0.0, 5.4), (0, 0.2, 3.4), 50)],
       baseline=["SS_Gargoyle_Idle", "SS_Gargoyle_Select", "SS_Gargoyle_Ready", "SS_Gargoyle_Mastery"])
