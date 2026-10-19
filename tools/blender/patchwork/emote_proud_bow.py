"""Patchwork Hub emote 'Proud Static Bow' (patchwork_emote_coin): background Blender only, skin blend never saved.

  blender -b --factory-startup art/blender/monsters/patchwork/default/SS_Patchwork_Default.blend \
      --python tools/blender/patchwork/emote_proud_bow.py

Writes art/blender/monsters/patchwork/anim/SS_Patchwork_Emote_Anim.blend (NEW), .../anim/export/SS_Patchwork_Emote_Clips.json
and review sheets in docs/art/patchwork/anim/.

The beat (stitched heavy, mismatched parts): chest out with the wooden fist over the heart, the stuffed arm sweeping out,
a deep stiff bow held STATIC (the wooden arm does not move), then a tiny static-electricity shiver through the stuffed
arm and curl as it holds, a proud rise and a one-fist 'ta-da'. 88 frames (2.9 s), once, in place.
"""

import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "presentation"))
sys.path.insert(0, os.path.dirname(HERE))
import anim_common as ac  # noqa: E402
import patchwork_clips as pc  # noqa: E402
from patchwork_poses import D, legs, merge  # noqa: E402

pose, R, T, wood, soft, P = pc.pose, pc.R, pc.T, pc.wood, pc.soft, pc.POSES

FIST_HEART = wood((-0.5, -0.6, -0.5), (0.45, -0.85, 0.15), (0.5, -0.8, 0.25))
pose("emo_proud", R(0.08), T(lo=(0, 0, 3), up=(-8, 0, -4), head=(-10, 0, 6), curl=10), FIST_HEART,
     soft((0.9, -0.2, -0.25), (0.85, -0.3, -0.05), (0.8, -0.3, 0.0)))
pose("emo_bow", R(-0.3, 6), T(lo=(0, 0, 5), up=(36, 0, 6), head=(16, 0, -4), curl=-14), FIST_HEART,
     soft((0.55, 0.5, -0.7), (0.5, 0.55, -0.65), (0.45, 0.55, -0.68)))
for i, (a, c) in enumerate(((1.6, 18), (-1.4, -16), (1.2, 12), (-1.0, -10))):
    pose(f"emo_zap{i}", R(-0.3, 6), T(lo=(0, 0, 5), up=(36 + a, a, 6), head=(16, 0, -4 + a), curl=-14 + c), FIST_HEART,
         soft((0.55, 0.5, -0.7 + 0.03 * a), (0.5, 0.55, -0.65), (0.45, 0.55 + 0.04 * a, -0.68)))
pose("emo_tada", R(0.2, -2), T(lo=(0, 0, -3), up=(-9, 0, -6), head=(-12, 0, 8), curl=14),
     wood((-0.6, -0.2, 0.6), (-0.35, -0.2, 0.9), (-0.25, -0.2, 0.95)), soft((0.85, 0.0, -0.4), (0.7, -0.3, -0.6), (0.6, -0.3, -0.65)))
pose("emo_over", R(0.0), T(lo=(0, 0, 2), up=(-3, 0, 2), head=(-4, 0, -2), curl=2), FIST_HEART, soft((0.6, 0.1, -0.8), (0.55, 0.1, -0.84), (0.5, 0.1, -0.86)))


def apply_key(arm, key):
    pc.apply(key, arm)
    root = P[key].get("__root__")
    return root[0][2] if root else 0.0


EMOTES = {
    "SS_Patchwork_Emote_ProudBow": {
        "loop": False,
        "keys": [(0, "idle_a"), (12, "emo_proud"), (28, "emo_bow"), (32, "emo_zap0"), (35, "emo_zap1"), (38, "emo_zap2"), (41, "emo_zap3"),
                 (46, "emo_bow"), (56, "emo_proud"), (66, "emo_tada"), (76, "emo_over"), (88, "idle_a")],
        "markers": [(12, "ChestOut"), (28, "BowStart"), (32, "StaticShiver"), (56, "Rise"), (66, "TaDa")],
        "interp": {32: "LINEAR", 35: "LINEAR", 38: "LINEAR", 41: "LINEAR"},
    }
}
CFG = {
    "monster": "Patchwork", "lower": "patchwork", "arm": None, "bodies": ["SS_Patchwork_Default_Body"], "apply_key": apply_key,
    "clips": {}, "emotes": EMOTES, "blend_name": "SS_Patchwork_Emote_Anim.blend", "validation_name": "validation_emote.json",
    "cams": [((-4.5, -14.0, 6.0), (0, 0.2, 3.4), 50), ((-15.0, 0.0, 5.4), (0, 0.2, 3.4), 50)],
    "sheets": {"SS_Patchwork_Emote_ProudBow": [0, 12, 28, 35, 56, 66, 88]},
    "baseline_blend": os.path.join(ac.REPO, "art", "blender", "monsters", "patchwork", "default", "SS_Patchwork_Default_Anim.blend"),
    "baseline_clips": ["SS_Patchwork_Idle", "SS_Patchwork_Select", "SS_Patchwork_Ready", "SS_Patchwork_Mastery"],
    "tile": (240, 320),
}
ac.run(CFG)
