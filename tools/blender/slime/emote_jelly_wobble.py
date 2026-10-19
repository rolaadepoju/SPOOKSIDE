"""Slime Hub emote 'Jelly Wobble Dance' (slime_emote_coin): background Blender only, skin blend never saved.

  blender -b --factory-startup art/blender/monsters/slime/default/SS_Slime_Default.blend \
      --python tools/blender/slime/emote_jelly_wobble.py

Writes art/blender/monsters/slime/anim/SS_Slime_Emote_Anim.blend (NEW), .../anim/export/SS_Slime_Emote_Clips.json and sheets in
docs/art/slime/anim/. The Slime moves as one mass (bone translation squash and stretch, no humanoid legs), so the dance is a
four-beat squash-sway-stretch bounce that alternates sides and arms, with the head, curl and drips following on their own
lagged tracks (the same lag tracks as the shipped Slime clips) and a decaying jelly wobble at the end. 84 frames (2.8 s),
once, in place. The shared ground snap is off (the puddle skirt is the ground contact, as in the shipped clips).
"""

import os
import sys

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "presentation"))
sys.path.insert(0, os.path.dirname(HERE))
import anim_common as ac  # noqa: E402
import slime_anim_poses as ap  # noqa: E402
from slime_poses import S  # noqa: E402

P = ap.P
sp = ap.sp
ARM_L_UP = {"LeftUpperArm": S(aim=(0.55, -0.2, 0.85), ext=0.5), "LeftLowerArm": S(aim=(0.4, -0.2, 0.95), ext=0.7), "LeftHand": S(aim=(0.2, -0.1, 1.0))}
ARM_R_UP = {"__reach_Right": {"T": ap.V((-2.2, -1.9, 5.3)), "elbow": ap.V((-3.4, -1.2, 4.0)), "cup": ap.V((0.3, -0.3, 0.9))}}


def squash(side):
    s = 1 if side == "l" else -1
    return {**P["squash"], "UpperTorso": S(t=(0.38 * s, 0, -0.9), r=(4, 5 * s, 10 * s)), "Head": S(t=(0, 0, -0.45), r=(2, 4 * s, -10 * s)),
            "X_Curl": (12, 0, 8 * s), "X_Goo_Belly": S(t=(0, -0.6, -0.1)), "X_Goo_Back": S(t=(0, 0.55, -0.1))}


def up(side):
    s = 1 if side == "l" else -1
    arm = ARM_L_UP if side == "l" else ARM_R_UP
    return {**P["stretch"], **arm, "UpperTorso": S(t=(-0.3 * s, 0, 0.6), r=(-3, -6 * s, -8 * s)),
            "Head": S(t=(0, 0, 0.5), r=(-4, -4 * s, 10 * s)), "X_Curl": (-14, 0, -8 * s)}


P["emo_sq_l"], P["emo_sq_r"], P["emo_up_l"], P["emo_up_r"] = squash("l"), squash("r"), up("l"), up("r")
P["emo_final_sq"] = {**P["squash"], "UpperTorso": S(t=(0, 0, -1.25), r=(6, 0, 0)), "X_Drip_Lip": (14, 0, 0), "X_Drip_Hand": (14, 0, 0), "X_Drip_Hip": (14, 0, 0)}
P["emo_final_up"] = {**up("l"), **ARM_R_UP, "UpperTorso": S(t=(0, 0, 0.8), r=(-4, 0, 0))}
P["emo_wob_a"] = dict(P["slide_wobble"])
P["emo_wob_b"] = {**P["slide_wobble"], "UpperTorso": S(r=(2, 2, -3), t=(0, -0.05, -0.2)), "X_Curl": (-6, 0, 0)}
sp.POSES.update(P)

KEYS = [(0, "idle_a"), (8, "emo_sq_l"), (14, "emo_up_l"), (22, "emo_sq_r"), (28, "emo_up_r"), (36, "emo_sq_l"), (42, "emo_up_l"),
        (50, "emo_sq_r"), (56, "emo_up_r"), (64, "emo_final_sq"), (70, "emo_final_up"), (76, "emo_wob_a"), (82, "emo_wob_b"), (90, "idle_a")]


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
    for frame, label in spec["markers"]:
        action.pose_markers.new(label).frame = frame
    action.frame_range = (0, last)
    return action


def lagged(keys):
    follow = ap.CURL | ap.DRIPS
    main = set(sp.ORDER) - follow - ap.HEADB
    lag = lambda n: [(f + (n if 0 < i < len(keys) - 1 else 0), p) for i, (f, p) in enumerate(keys)]
    return [(main, keys), (ap.HEADB, lag(2)), (ap.CURL, lag(4)), (ap.DRIPS, lag(6))]


EMOTES = {
    "SS_Slime_Emote_JellyWobble": {
        "loop": False, "tracks": lagged(KEYS), "markers": [(8, "Beat"), (22, "Beat"), (36, "Beat"), (50, "Beat"), (64, "FinalSquash"), (76, "Wobble")],
    }
}
CFG = {
    "monster": "Slime", "lower": "slime", "arm": None, "bodies": ["SS_Slime_Default_Body"], "apply_key": apply_key, "builder": builder,
    "ground_snap": False, "clips": {}, "emotes": EMOTES, "blend_name": "SS_Slime_Emote_Anim.blend", "validation_name": "validation_emote.json",
    "cams": [((-5.0, -16.0, 6.5), (0, 0.2, 4.0), 46), ((-17.0, 0.0, 6.0), (0, 0.2, 4.0), 46)],
    "sheets": {"SS_Slime_Emote_JellyWobble": [0, 8, 14, 22, 28, 64, 70]},
    "baseline_blend": os.path.join(ac.REPO, "art", "blender", "monsters", "slime", "default", "SS_Slime_Default_Anim.blend"),
    "baseline_clips": ["SS_Slime_Idle", "SS_Slime_Select", "SS_Slime_Ready", "SS_Slime_Mastery", "SS_Slime_TopKeepers"],
    "tile": (240, 320),
}
ac.run(CFG)
