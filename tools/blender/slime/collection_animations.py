"""Slime Monster Collection clips (Coin cosmetics): SocialIdle "Puddle Nap", Ready "Warm-Up Stretch", Pose "Blob Throne".

Background Blender only; the skin .blend is opened and NEVER saved:
  bash tools/blender/run_collection_clips.sh slime

Same engine as mastery_animations.py / emote_jelly_wobble.py: the Slime moves as one mass (bone translation squash and stretch), the head, curl
and drips follow on their own lagged tracks, the shared ground snap is off (the puddle skirt is the ground contact). Everyday moments, no flame arm.
  SS_Slime_Collection_SocialIdle (loop): slowly sags lower and wider as if dozing, a little snore bob, then startles and pops back up to shape.
  SS_Slime_Collection_Ready (loop): stretches tall and leans to one side, then the other, arms reaching over the head like a warm-up.
  SS_Slime_Collection_Pose (loop hold): settles into a wide low puddle seat, arms crossed, a smug tilt of the head, a gentle wobble.
"""

import os
import sys

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "collection"))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "mastery"))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "presentation"))
sys.path.insert(0, os.path.dirname(HERE))
import anim_common as ac  # noqa: E402
import collection_common as cc  # noqa: E402
import slime_anim_poses as ap  # noqa: E402
from slime_poses import S  # noqa: E402

P = ap.P
sp = ap.sp
V = ap.V


def legs_spread(spread):
    """The puddle skirt widens: the lobes slide out along X."""
    return ap.legs(0.0, 0.0, spread)


def goo(belly, back):
    return {"X_Goo_Belly": S(t=(0, belly, -0.1)), "X_Goo_Back": S(t=(0, back, -0.1))}


def drips(a):
    return {"X_Drip_Lip": (a, 0, 0), "X_Drip_Hand": (a, 0, 0), "X_Drip_Hip": (a, 0, 0)}


# ---- SocialIdle "Puddle Nap" ---------------------------------------------------------------------------------------
NAP_ARMS = {"LeftUpperArm": S(aim=(1.0, -0.2, 0.2), ext=0.4), "LeftLowerArm": S(aim=(1.0, -0.15, -0.1), ext=0.4), "LeftHand": S(aim=(0.9, -0.1, -0.3)),
            "__reach_Right": {"T": V((-4.4, -0.4, 2.0)), "elbow": V((-3.0, -0.2, 2.5)), "cup": V((-1.0, 0.0, -0.4))}}


def nap(tz, spread, head_rx, belly, back, curl, drip, rz=0.0):
    return {"UpperTorso": S(t=(0, 0, tz), r=(2, 0, rz)), "Head": S(t=(0, 0.1, tz * 0.55), r=(head_rx, 0, rz * 1.5)), "X_Curl": (curl, 0, 0),
            **goo(belly, back), **drips(drip), **legs_spread(spread), **NAP_ARMS}


P["cs_a"] = dict(P["idle_a"])
P["cs_sag1"] = nap(-0.55, 0.3, 6, -0.3, 0.25, 8, 5, 1)
P["cs_sag2"] = nap(-0.95, 0.55, 12, -0.5, 0.45, 18, 12, -1)
P["cs_snore_dn"] = nap(-1.15, 0.64, 17, -0.58, 0.52, 22, 16, 1)
P["cs_snore_up"] = nap(-0.84, 0.48, 11, -0.4, 0.36, 14, 8, -1)
# the startle: pops up taller than rest with the arms flung out and the drips flying
P["cs_start"] = {**P["stretch"], "UpperTorso": S(t=(0, 0, 0.95), r=(-6, 0, 0)), "Head": S(t=(0, 0, 0.7), r=(-8, 0, 0)), "X_Curl": (-26, 0, 0),
                 **drips(-16),
                 "__reach_Left": {"T": V((2.7, -0.6, 6.4)), "bow": V((0.6, -0.2, 0.0)), "cup": V((0.6, 0.0, 0.8))},
                 "__reach_Right": {"T": V((-2.7, -0.6, 6.4)), "elbow": V((-3.4, -0.4, 5.0)), "cup": V((-0.6, 0.0, 0.8))}}
P["cs_over"] = {**P["slide_squash"], "UpperTorso": S(t=(0, 0.1, -0.75), r=(3, 0, 0))}
P["cs_wob_a"] = dict(P["slide_wobble"])
P["cs_wob_b"] = {**P["slide_wobble"], "UpperTorso": S(r=(2, 2, -3), t=(0, -0.05, -0.2)), "X_Curl": (-6, 0, 0)}

# ---- Ready "Warm-Up Stretch" ---------------------------------------------------------------------------------------


def reach(dx, rx, rz=7.2, relbow=(-2.8, -0.5, 5.6)):
    """Left arm raised on aim + ext (a short nub reaching too far stretches the skin), right arm reaching over the head."""
    return {"LeftUpperArm": S(aim=(0.45 + dx, -0.2, 0.85), ext=0.5), "LeftLowerArm": S(aim=(0.3 + dx, -0.2, 0.95), ext=0.7),
            "LeftHand": S(aim=(0.1 + dx, -0.1, 1.0)),
            "__reach_Right": {"T": V((rx, -0.3, rz)), "elbow": V(relbow), "cup": V((-0.2 + dx * 0.5, 0.0, 1.0))}}


P["cr_prep"] = {**P["squash"], "UpperTorso": S(t=(0, 0, -0.85), r=(4, 0, 0)), "Head": S(t=(0, 0, -0.5), r=(4, 0, 0))}
P["cr_up"] = {**P["stretch"], **reach(0.0, -1.0), "UpperTorso": S(t=(0, 0, 1.2)), "Head": S(t=(0, 0, 1.0), r=(-4, 0, 0))}
# leaning to the character's left (+X): the top slides over, the reaching arms arc after it
P["cr_lean_l"] = {**P["stretch"], **reach(0.45, 0.4, 6.9, (-2.0, -0.6, 5.7)),
                  "UpperTorso": S(t=(0.55, 0, 1.0), r=(-2, -14, -6)), "Head": S(t=(0.5, 0, 0.8), r=(-4, -10, 8)), "X_Curl": (-10, 12, 0),
                  "X_Goo_Belly": S(t=(0.3, 0.3, 0.1)), "X_Goo_Back": S(t=(-0.4, -0.3, 0.1))}
P["cr_lean_r"] = {**P["stretch"], **reach(-0.15, -2.7, 7.0, (-3.4, -0.6, 5.7)),
                  "UpperTorso": S(t=(-0.55, 0, 1.0), r=(-2, 14, 6)), "Head": S(t=(-0.5, 0, 0.8), r=(-4, 10, -8)), "X_Curl": (-10, -12, 0),
                  "X_Goo_Belly": S(t=(-0.3, 0.3, 0.1)), "X_Goo_Back": S(t=(0.4, -0.3, 0.1))}
P["cr_up2"] = {**P["cr_up"], "UpperTorso": S(t=(0, 0, 1.3)), "Head": S(t=(0, 0, 1.1), r=(-5, 0, 0))}

# ---- Pose "Blob Throne" --------------------------------------------------------------------------------------------


def throne(tz, ry, rz, head, curl, belly, back, spread=0.95):
    return {"UpperTorso": S(t=(0, -0.1, tz), r=(5, ry, rz)), "Head": S(t=(0, 0, tz * 0.55), r=head), "X_Curl": (curl, 3, 0),
            **goo(belly, back), **drips(10), **legs_spread(spread),
            **{"LeftUpperArm": S(aim=(0.3, -0.9, 0.0), ext=0.3), "LeftLowerArm": S(aim=(-0.8, -0.6, 0.05), ext=0.4), "LeftHand": S(aim=(-1.0, -0.15, 0.0))},
            "__reach_Right": {"T": V((0.5, -2.2, tz + 2.8)), "elbow": V((-2.9, -1.2, tz + 2.9)), "cup": V((1.0, -0.2, 0.2))}}


P["cp_a"] = throne(-1.35, 1.0, 1.0, (-6, 6, 12), 16, -0.8, 0.7)
P["cp_b"] = throne(-1.28, -1.0, -1.0, (-5, -2, 10), 20, -0.75, 0.65)
P["cp_c"] = throne(-1.4, 1.5, 1.5, (-7, 8, 13), 14, -0.85, 0.75)
for _k in ("cr_up", "cr_lean_l", "cr_lean_r", "cr_up2"):
    P[_k].pop("__reach_Left", None)  # the Ready raises the left nub on aim + ext, never on a long reach
sp.POSES.update(P)


def apply_key(arm, key):
    sp.apply(key, arm)
    return 0.0


def builder(arm, name, spec, apply_key_, ground, upper=None):
    action = bpy.data.actions.new(name)
    action.use_fake_user = True
    arm.animation_data_create()
    arm.animation_data.action = action
    last = 0
    for bones, keys in spec["tracks"]:
        use = set(bones)
        for frame, pose in keys:
            apply_key_(arm, pose)
            for pb in arm.pose.bones:
                if pb.name not in use:
                    continue
                pb.rotation_mode = "QUATERNION"
                pb.keyframe_insert("location", frame=frame)
                pb.keyframe_insert("rotation_quaternion", frame=frame)
            last = max(last, frame)
    for fc in ac.fcurves(action):
        for kp in fc.keyframe_points:
            kp.interpolation = "BEZIER"
            kp.easing = "AUTO"
        if spec["loop"]:
            fc.modifiers.new("CYCLES")
        fc.update()
    for frame, label in spec["markers"]:
        action.pose_markers.new(label).frame = frame
    action.frame_range = (0, last)
    return action


def lagged(keys, loop):
    """Main track plus the lagged head / curl / drips; in a loop the first and last keys stay unlagged so the seam closes."""
    follow = ap.CURL | ap.DRIPS
    main = set(sp.ORDER) - follow - ap.HEADB
    lag = lambda n: [(f + (n if 0 < i < len(keys) - 1 else 0), p) for i, (f, p) in enumerate(keys)]
    return [(main, keys), (ap.HEADB, lag(2)), (ap.CURL, lag(4)), (ap.DRIPS, lag(6))]


def clip(role, keys, markers):
    name, spec = cc.clip("Slime", role, keys, markers)
    spec["tracks"] = lagged(keys, spec["loop"])
    return name, spec


CLIPS = dict([
    clip("SocialIdle", [(0, "cs_a"), (14, "cs_sag1"), (30, "cs_sag2"), (42, "cs_snore_dn"), (50, "cs_snore_up"), (58, "cs_snore_dn"), (66, "cs_snore_up"),
                        (74, "cs_snore_dn"), (82, "cs_start"), (88, "cs_over"), (96, "cs_wob_a"), (102, "cs_wob_b"), (110, "cs_a")],
         [(14, "Sag"), (42, "Snore"), (58, "Snore"), (82, "Startle"), (96, "Wobble")]),
    clip("Ready", [(0, "cr_prep"), (9, "cr_up"), (20, "cr_lean_l"), (32, "cr_lean_r"), (42, "cr_up2"), (54, "cr_prep")],
         [(9, "Stretch"), (20, "LeanLeft"), (32, "LeanRight")]),
    clip("Pose", [(0, "cp_a"), (20, "cp_b"), (40, "cp_c"), (60, "cp_a")], [(0, "Hold"), (20, "Wobble")]),
])

cc.run("Slime", apply_key, CLIPS, arm=None, builder=builder, ground_snap=False,
       cams=[((-5.0, -16.0, 6.5), (0, 0.2, 4.0), 46), ((-17.0, 0.0, 6.0), (0, 0.2, 4.0), 46)],
       baseline=["SS_Slime_Idle", "SS_Slime_Select", "SS_Slime_Ready", "SS_Slime_Mastery", "SS_Slime_TopKeepers"])
