"""Witch Midnight Mail pass clips: the emote Lick and Stamp and the result pose Signed Receipt.

Background Blender only; the skin .blend is opened and NEVER saved (a NEW anim .blend is written):

  blender -b --factory-startup art/blender/monsters/witch/default/SS_Witch_Default.blend \
      --python tools/blender/witch/pass_animations.py

Reuses the body / face / hand DSL of presentation_animations.py (imported; its main only runs as a script) and writes
art/blender/monsters/witch/anim/SS_Witch_Pass_Anim.blend, the sampled JSON .../anim/export/SS_Witch_Pass_Clips.json and review
sheets under docs/art/battle_pass/clips/witch/. Joint limits as the rig contract (shoulder cone 110, elbow 120, hip 40,
knee 120, waist 20, neck 45); the hand goes up through the elbow, not the shoulder.

  SS_Witch_Emote_LickAndStamp (once, 4.2 s, Action): the casting hand slips a letter out of the robe, raises it to the grin and
      licks the flap (the grin widens, the hat tips down to watch), presses it flat, then raises the hand and stamps it twice
      (the hat flops on each impact) and finally holds the stamped letter up with a wink.
  SS_Witch_Pose_SignedReceipt (loops as a hold, Action2): the witch signs a receipt held in the tucked arm's line, hand
      scribbling a flourish, hat tilted over the page, a proud smirk; the loop is a gentle scribble and settle.
"""

import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "presentation"))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "werewolf"))
sys.path.insert(0, os.path.dirname(HERE))
import bpy  # noqa: E402,F401

import anim_common as ac  # noqa: E402
import build_witch as bw  # noqa: E402
import spooky_rig  # noqa: E402
import witch_rigfit as rf  # noqa: E402

import importlib.util  # noqa: E402

# the witch's own presentation module by path (the werewolf folder is on sys.path too and has one of the same name)
_spec = importlib.util.spec_from_file_location("witch_presentation_animations", os.path.join(HERE, "presentation_animations.py"))
pa = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(pa)  # registers the shipped presentation keys; its run is guarded by __main__
B, H, rarm, K = pa.B, pa.H, pa.rarm, pa.K
KNEES_SOFT, KNEES_BENT = pa.KNEES_SOFT, pa.KNEES_BENT

BODY = {
    # ---- Emote: Lick and Stamp
    "ls_reach": B(rarm((-0.42, -0.3, -0.85), (0.1, -0.6, -0.78), (-0.1, -0.8, -0.55)), (0.0, -0.06, 1), 4, H(2, 0, -3, 0, 0, 0)),
    "ls_up": B(rarm((-0.56, -0.48, -0.66), (0.2, -0.86, 0.46), ((0.1, -0.8, 0.5), 0)), (0.0, -0.08, 1), 2, H(4, 2, 0, 0, 0, 0)),
    "ls_lick": B(rarm((-0.56, -0.5, -0.65), (0.26, -0.88, 0.38), ((0.2, -0.78, 0.5), 20)), (0.0, -0.14, 0.99), 0, H(-6, -8, -12, 0, 0, 0)),
    "ls_lick2": B(rarm((-0.56, -0.5, -0.65), (0.24, -0.9, 0.34), ((0.18, -0.8, 0.46), -10)), (0.0, -0.16, 0.99), 2, H(-8, -10, -14, 0, 0, 0)),
    "ls_flat": B(rarm((-0.56, -0.5, -0.66), (-0.12, -0.96, -0.1), ((-0.1, -0.85, -0.5), 0)), (0.0, -0.2, 0.98), 6, H(2, 0, 0, 0, 0, 0),
                 lg=KNEES_SOFT),
    "ls_stamp_up": B(rarm((-0.72, -0.18, 0.3), (-0.3, -0.22, 0.93), ((-0.15, -0.2, 0.97), 0)), (0.0, 0.06, 1), -4, H(-6, -8, -10, 0, 0, 0)),
    "ls_stamp": B(rarm((-0.5, -0.55, -0.65), (-0.14, -0.9, -0.42), ((-0.1, -0.7, -0.7), 0)), (0.0, -0.3, 0.95), 6, H(10, 8, 22, -2, -3, -4),
                  root=-0.14, lg=KNEES_BENT),
    "ls_stamp2": B(rarm((-0.52, -0.52, -0.67), (-0.14, -0.9, -0.4), ((-0.1, -0.7, -0.7), 0)), (0.0, -0.25, 0.96), 5, H(6, 6, 14, -1, -2, -3),
                   root=-0.08, lg=KNEES_SOFT),
    "ls_present": B(rarm((-0.72, -0.5, 0.2), (-0.4, -0.78, 0.46), ((-0.3, -0.7, 0.6), 0)), (0.0, -0.02, 1), -8, H(-2, -3, -6, 2, 3, 4)),
    "ls_present2": B(rarm((-0.74, -0.5, 0.18), (-0.42, -0.78, 0.44), ((-0.3, -0.7, 0.6), 0)), (0.0, -0.04, 1), -10, H(-3, -4, -8, 2, 3, 4)),
    "ls_settle": B(rarm((-0.5, -0.36, -0.79), (-0.3, -0.8, -0.5), (-0.15, -0.85, -0.5)), (0.0, -0.04, 1), 0, H(2, -2, -6, 0, 0, 0)),
    # ---- Result pose: Signed Receipt
    "sr_a": B(rarm((-0.56, -0.5, -0.66), (-0.2, -0.95, -0.14), ((-0.14, -0.78, -0.6), 0)), (0.0, -0.24, 0.97), 8, H(8, 6, 8, -2, -3, -5),
              root=-0.06, lg=KNEES_SOFT),
    "sr_b": B(rarm((-0.56, -0.5, -0.66), (-0.16, -0.97, -0.2), ((-0.14, -0.7, -0.7), 40)), (0.0, -0.26, 0.96), 9, H(9, 7, 10, -2, -3, -6),
              root=-0.08, lg=KNEES_SOFT),
    "sr_c": B(rarm((-0.56, -0.5, -0.66), (-0.24, -0.93, -0.1), ((-0.16, -0.8, -0.58), -40)), (0.0, -0.24, 0.97), 7, H(7, 6, 8, -2, -3, -4),
              root=-0.06, lg=KNEES_SOFT),
}
for _n, _d in BODY.items():
    rf.W_POSES["pz_" + _n] = _d
K.update({
    "ls_reach": ("ls_reach", "smirk", "pinch"),
    "ls_up": ("ls_up", "smirk", "pinch"),
    "ls_lick": ("ls_lick", "glad", "pinch"),
    "ls_lick2": ("ls_lick2", "glad", "pinch"),
    "ls_flat": ("ls_flat", "focus", "splay"),
    "ls_stamp_up": ("ls_stamp_up", "menace", "claw"),
    "ls_stamp": ("ls_stamp", "victory", "claw"),
    "ls_stamp2": ("ls_stamp2", "victory", "claw"),
    "ls_present": ("ls_present", "wink", "pinch"),
    "ls_present2": ("ls_present2", "proud", "pinch"),
    "ls_settle": ("ls_settle", "idle", "open"),
    "sr_a": ("sr_a", "proud", "pinch"),
    "sr_b": ("sr_b", "smirk", "pinch"),
    "sr_c": ("sr_c", "smirk", "pinch"),
})
pa.K = K


def apply_key(arm, key):
    body, face, hand = K[key]
    name = "pz_" + body if "pz_" + body in rf.W_POSES else body
    rf.apply_pose(arm, name)
    bw.apply_face(arm, face)
    bw.apply_hand(arm, hand, pa.wa.FINGERS)
    root = rf.W_POSES[name].get("__root__")
    return root[0][2] if root else 0.0


CLIPS = {
    "SS_Witch_Emote_LickAndStamp": {
        "loop": False,
        "keys": [(0, "idle_a"), (10, "ls_reach"), (20, "ls_up"), (26, "ls_lick"), (31, "ls_lick2"), (36, "ls_lick"), (41, "ls_lick2"),
                 (50, "ls_flat"), (62, "ls_stamp_up"), (67, "ls_stamp"), (74, "ls_stamp_up"), (79, "ls_stamp2"), (92, "ls_present"),
                 (104, "ls_present2"), (116, "ls_settle"), (126, "idle_a")],
        "markers": [(10, "Pocket"), (26, "Lick"), (36, "Lick"), (67, "Stamp"), (79, "Stamp"), (92, "Present")],
        "interp": {10: "BACK", 67: "EXPO", 79: "EXPO"},
    },
    "SS_Witch_Pose_SignedReceipt": {
        "loop": True,
        "keys": [(0, "sr_a"), (16, "sr_b"), (28, "sr_a"), (42, "sr_c"), (54, "sr_a"), (66, "sr_a")],
        "markers": [(0, "Sign"), (16, "Flourish"), (42, "Flourish")],
    },
}

CFG = {
    "monster": "Witch",
    "lower": "witch",
    "arm": "SS_Witch_Default_Rig",
    "bodies": ["SS_Witch_Default_Body"],
    "apply_key": apply_key,
    "clips": CLIPS,
    "blend_name": "SS_Witch_Pass_Anim.blend",
    "pres_json": "SS_Witch_Pass_Clips.json",
    "docs_dir": os.path.join(spooky_rig.REPO, "docs", "art", "battle_pass", "clips", "witch"),
    "validation_name": "pass_validation.json",
    "cams": [((-4.4, -12.0, 5.6), (0, 0.4, 3.7), 50), ((-13.0, 0.0, 5.6), (0, 0.4, 3.7), 50)],
    "sheets": {
        "SS_Witch_Emote_LickAndStamp": [0, 10, 20, 26, 36, 50, 62, 67, 92],
        "SS_Witch_Pose_SignedReceipt": [0, 16, 28, 42],
    },
    "baseline_blend": os.path.join(spooky_rig.REPO, "art", "blender", "monsters", "witch", "default", "SS_Witch_Default_Anim.blend"),
    "baseline_clips": ["SS_Witch_Idle", "SS_Witch_Run", "SS_Witch_Carry", "SS_Witch_HexGust"],
    "tile": (320, 420),
}
ac.run(CFG)
