"""Slime Monster Mastery clips (ladder candles 2, 5, 6, 9): Emote, Pose, SocialIdle, Ready.

Background Blender only; the skin .blend is opened and NEVER saved (a NEW anim .blend is written):

  blender -b --factory-startup art/blender/monsters/slime/default/SS_Slime_Default.blend \
      --python tools/blender/slime/mastery_animations.py

Same engine as emote_jelly_wobble.py: the Slime moves as one mass (bone translation squash and stretch, no humanoid legs), the head, curl
and drips follow on their own lagged tracks, the shared ground snap is off (the puddle skirt is the ground contact). The goo reaches up
into a flame: one arm drawn as high as the mass can feed it.

  SS_Slime_Mastery_Emote (once, 3.5 s): squashes low, rockets up into the tallest stretch with one arm pulled up into a flame, bobs
      proudly twice, melts forward into a bow and finishes with a decaying jelly wobble.
  SS_Slime_Mastery_Pose (loop, 2.0 s): the tall proud hold: the flame arm up, the mass breathing in a slow stretch, the curl and drips trailing.
  SS_Slime_Mastery_SocialIdle (loop, 3.6 s): a lazy lobby wobble, a sleepy arm wave, the drips and curl drifting.
  SS_Slime_Mastery_Ready (loop, 1.6 s): a springy squash and stretch bounce, ready to go.
"""

import os
import sys

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "mastery"))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "presentation"))
sys.path.insert(0, os.path.dirname(HERE))
import anim_common as ac  # noqa: E402
import mastery_common as mc  # noqa: E402
import slime_anim_poses as ap  # noqa: E402
from slime_poses import S  # noqa: E402

P = ap.P
sp = ap.sp
V = ap.V
FLAME_R = {"__reach_Right": {"T": V((-1.0, -0.3, 7.6)), "elbow": V((-2.6, -0.5, 6.0)), "cup": V((0.0, 0.0, 1.0))}}
FLAME_R_HI = {"__reach_Right": {"T": V((-0.9, -0.3, 8.1)), "elbow": V((-2.4, -0.5, 6.4)), "cup": V((0.0, 0.0, 1.0))}}
DRIPS_UP = {"X_Drip_Lip": (-6, 0, 0), "X_Drip_Hand": (-6, 0, 0), "X_Drip_Hip": (-6, 0, 0)}


def tall(dz, rx=-3, ry=0, rz=0, head=(-8, 0, 0), flame=FLAME_R):
    return {**P["ready_up"], "UpperTorso": S(t=(0, 0, dz), r=(rx, ry, rz)), "Head": S(t=(0, 0, dz - 0.4), r=head), "X_Curl": (-22, 0, 0),
            **DRIPS_UP, **flame}


# Emote
P["mm_sq"] = dict(P["squash"])
P["mm_up"] = tall(1.5, -3, 0, 0)
P["mm_up2"] = tall(1.75, -5, 2, 3, (-10, 0, 4), FLAME_R_HI)
P["mm_up3"] = tall(1.6, -4, -2, -3, (-8, 0, -4), FLAME_R)
P["mm_bob_sq"] = {**P["squash"], "UpperTorso": S(t=(0, 0, -0.7), r=(2, 0, 0)), **FLAME_R}
P["mm_bow"] = {**P["squash"], "UpperTorso": S(t=(0, -0.9, -0.5), r=(22, 0, 0)), "Head": S(t=(0, -0.5, -0.3), r=(18, 0, 0)),
               "X_Drip_Lip": (16, 0, 0), "X_Drip_Hand": (16, 0, 0), "X_Drip_Hip": (16, 0, 0)}
P["mm_wob_a"] = dict(P["slide_wobble"])
P["mm_wob_b"] = {**P["slide_wobble"], "UpperTorso": S(r=(2, 2, -3), t=(0, -0.05, -0.2)), "X_Curl": (-6, 0, 0)}
# Pose (hold)
P["mp_a"] = tall(0.7, -3, 0, 0)
P["mp_b"] = tall(0.85, -4, 1, 2, (-9, 0, 3), FLAME_R_HI)
P["mp_c"] = tall(0.75, -3, -1, -2, (-8, 0, -3))
# Mastered (hold): the tallest stretch of the set with BOTH arms thrown up wide in a V (the Pose is one flame arm on a shorter mass)
VEE = {"__reach_Left": {"T": V((1.9, -1.0, 7.7)), "bow": V((0.9, -0.2, 0.0)), "cup": V((-0.75, 0.0, 0.65))},
       "__reach_Right": {"T": V((-1.9, -1.0, 7.7)), "elbow": V((-3.2, -0.9, 5.6)), "cup": V((0.75, 0.0, 0.65))}}
VEE_HI = {"__reach_Left": {"T": V((1.7, -1.0, 8.0)), "bow": V((0.8, -0.2, 0.0)), "cup": V((-0.6, 0.0, 0.75))},
          "__reach_Right": {"T": V((-1.7, -1.0, 8.0)), "elbow": V((-3.0, -0.9, 5.8)), "cup": V((0.6, 0.0, 0.75))}}
P["mx_a"] = tall(1.55, -5, 0, 0, (-12, 0, 0), VEE)
P["mx_b"] = tall(1.7, -7, 1, 2, (-14, 0, 3), VEE_HI)
P["mx_c"] = tall(1.6, -5, -1, -2, (-12, 0, -3), VEE)
# Social idle: idle poses with a sleepy wave
LAZY_WAVE = {"LeftUpperArm": S(aim=(0.8, -0.1, 0.45), ext=0.4), "LeftLowerArm": S(aim=(0.6, -0.1, 0.8), ext=0.6), "LeftHand": S(aim=(0.4, -0.1, 0.9))}
LAZY_WAVE2 = {"LeftUpperArm": S(aim=(0.85, -0.1, 0.35), ext=0.4), "LeftLowerArm": S(aim=(0.85, -0.1, 0.65), ext=0.6), "LeftHand": S(aim=(0.75, -0.1, 0.7))}
P["ms_a"] = dict(P["idle_a"])
P["ms_b"] = {**P["idle_b"], **LAZY_WAVE}
P["ms_c"] = {**P["idle_c"], **LAZY_WAVE2}
P["ms_d"] = {**P["idle_b"], **LAZY_WAVE}
# Ready
P["mr_sq"] = {**P["squash"], "UpperTorso": S(t=(0, 0, -1.0), r=(5, 0, 0))}
P["mr_up"] = tall(1.5, -4, 0, 0, (-6, 0, 0), {})
P["mr_land"] = {**P["squash"], "UpperTorso": S(t=(0, 0, -0.5), r=(-2, 0, 0))}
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
    name, spec = mc.clip("Slime", role, keys, markers)
    spec["tracks"] = lagged(keys, spec["loop"])
    return name, spec


CLIPS = dict([
    clip("Emote", [(0, "idle_a"), (8, "mm_sq"), (18, "mm_up"), (30, "mm_up2"), (38, "mm_up3"), (46, "mm_bob_sq"), (54, "mm_up2"),
                   (62, "mm_bob_sq"), (70, "mm_up2"), (82, "mm_bow"), (92, "mm_wob_a"), (98, "mm_wob_b"), (106, "idle_a")],
         [(8, "Squash"), (18, "Rocket"), (30, "Flame"), (46, "Bob"), (62, "Bob"), (82, "Bow"), (92, "Wobble")]),
    clip("Pose", [(0, "mp_a"), (20, "mp_b"), (40, "mp_c"), (60, "mp_a")], [(0, "Hold"), (20, "Stretch")]),
    clip("SocialIdle", [(0, "ms_a"), (26, "ms_b"), (50, "ms_c"), (76, "ms_d"), (92, "ms_c"), (108, "ms_a")], [(26, "Wave"), (76, "Wave")]),
    clip("Ready", [(0, "mr_sq"), (10, "mr_up"), (20, "mr_land"), (30, "mr_up"), (38, "mr_land"), (48, "mr_sq")], [(0, "Squash"), (10, "Spring")]),
    clip("Mastered", [(0, "mx_a"), (20, "mx_b"), (40, "mx_c"), (60, "mx_a")], [(0, "Tower"), (20, "Peak")]),
])

mc.run("Slime", apply_key, CLIPS, arm=None, builder=builder, ground_snap=False,
       cams=[((-5.0, -16.0, 6.5), (0, 0.2, 4.0), 46), ((-17.0, 0.0, 6.0), (0, 0.2, 4.0), 46)],
       baseline=["SS_Slime_Idle", "SS_Slime_Select", "SS_Slime_Ready", "SS_Slime_Mastery", "SS_Slime_TopKeepers"])
