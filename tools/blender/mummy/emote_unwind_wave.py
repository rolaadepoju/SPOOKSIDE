"""Mummy Hub emote 'Unwind and Wave' (mummy_emote_coin): background Blender only, skin blend opened and never saved.

  blender -b --factory-startup art/blender/monsters/mummy/default/SS_Mummy_Default.blend \
      --python tools/blender/mummy/emote_unwind_wave.py

Writes art/blender/monsters/mummy/anim/SS_Mummy_Emote_Anim.blend (NEW), .../anim/export/SS_Mummy_Emote_Clips.json and
review sheets in docs/art/mummy/anim/. Poses reuse mummy_anim_poses (rigid arm shapes, lappet and tail lag).

The beat (mummy-design: wrapped, stiff, ancient, slightly awkward, cute-creepy): the Unwound twists one way and the
other as if its wrappings were coming undone (lappets and tail fly out, then droop), straightens with a stiff little
'ta-da', then gives a polite stiff wave and an embarrassed nod. 90 frames (3 s), once, in place.
"""

import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "presentation"))
sys.path.insert(0, os.path.dirname(HERE))
import anim_common as ac  # noqa: E402
import mummy_anim_poses as ap  # noqa: E402
import mummy_poses as mp  # noqa: E402
from mummy_poses import D, merge  # noqa: E402

P = ap.POSES
P["emo_twist_l"] = merge({"UpperTorso": D(2, 0, 34), "LowerTorso": D(0, 0, -8), "Head": D(0, 0, -22)}, ap.left(ap.CHEST), ap.right(ap.HIP),
                         ap.cloth(-12, 46, -4, 10), ap.tail(8, 36, 14, 52))
P["emo_twist_r"] = merge({"UpperTorso": D(2, 0, -34), "LowerTorso": D(0, 0, 8), "Head": D(0, 0, 22)}, ap.left(ap.HIP), ap.right(ap.CHEST),
                         ap.cloth(-4, 10, -12, 46), ap.tail(8, -36, 14, -52))
P["emo_droop"] = merge({"UpperTorso": D(6, 0, 0), "Head": D(8, 0, 6)}, ap.left(ap.HIP), ap.right(ap.HIP), ap.cloth(16, 0, 16, 0), ap.tail(-10, 0, -16, 0))
P["emo_tada"] = merge({"__root__": ((0, 0, 0.0), (0, 0, 0)), "UpperTorso": D(-8, 0, 0), "Head": D(-10, 0, 0)}, ap.left(ap.TADA), ap.right(ap.TADA),
                      ap.cloth(-8, 16), ap.tail(16, 0, 22, 0))
P["emo_wave_a"] = merge({"UpperTorso": D(-5, 0, 4), "Head": D(-6, -4, -10)}, ap.left(ap.HIP), ap.right(ap.WAVE), ap.cloth(2, 8, -4, 12), ap.tail(6, -8, 6, -14))
P["emo_wave_b"] = merge(P["emo_wave_a"], ap.right((-125, 10, -30)), {"Head": D(-6, -2, -14)}, ap.cloth(4, 10, -6, 14))
P["emo_nod"] = merge({"UpperTorso": D(8, 0, 2), "Head": D(14, 0, 8)}, ap.left(ap.HIP), ap.right(ap.HIP), ap.cloth(10, 4), ap.tail(-4, 4, -6, 8))
mp.POSES.update(P)


def apply_key(arm, key):
    mp.apply(key, arm)
    root = P[key].get("__root__")
    return root[0][2] if root else 0.0


EMOTES = {
    "SS_Mummy_Emote_UnwindWave": {
        "loop": False,
        "keys": [(0, "idle_a"), (10, "emo_twist_l"), (20, "emo_twist_r"), (30, "emo_twist_l"), (40, "emo_droop"), (50, "emo_tada"),
                 (58, "emo_wave_a"), (64, "emo_wave_b"), (70, "emo_wave_a"), (76, "emo_wave_b"), (82, "emo_wave_a"), (92, "emo_nod"),
                 (102, "idle_a")],
        "markers": [(10, "UnwindStart"), (50, "TaDa"), (58, "WaveStart"), (92, "EmbarrassedNod")],
    }
}
CFG = {
    "monster": "Mummy", "lower": "mummy", "arm": None, "bodies": ["SS_Mummy_Default_Body"], "apply_key": apply_key,
    "clips": {}, "emotes": EMOTES, "blend_name": "SS_Mummy_Emote_Anim.blend", "validation_name": "validation_emote.json",
    "cams": [((-4.5, -14.0, 6.0), (0, 0.2, 3.6), 50), ((-15.0, 0.0, 5.4), (0, 0.2, 3.6), 50)],
    "sheets": {"SS_Mummy_Emote_UnwindWave": [0, 10, 20, 40, 50, 64, 92]},
    "baseline_blend": os.path.join(ac.REPO, "art", "blender", "monsters", "mummy", "default", "SS_Mummy_Default_Anim.blend"),
    "baseline_clips": ["SS_Mummy_Idle", "SS_Mummy_Select", "SS_Mummy_Ready"],
    "tile": (240, 320),
}
ac.run(CFG)
