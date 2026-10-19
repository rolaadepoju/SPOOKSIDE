"""Scarecrow Hub emote 'Crow-Assisted Courtesy' (scarecrow_emote_coin): background Blender only, skin blend never saved.

  blender -b --factory-startup art/blender/monsters/scarecrow/default/SS_Scarecrow_Default.blend \
      --python tools/blender/scarecrow/emote_crow_courtesy.py

Uses the rig's existing X_Crow bone (no new mesh). Writes art/blender/monsters/scarecrow/anim/SS_Scarecrow_Emote_Anim.blend
(NEW), .../anim/export/SS_Scarecrow_Emote_Clips.json and sheets in docs/art/scarecrow/anim/. Poses go through
scarecrow_clip_poses.apply_clip_pose, which already floor-locks every key (so the shared ground snap is switched off).

The beat: the lanky pole draws itself up, sweeps one arm out and folds into a deep courteous bow while the crow, ruffled
and loyal, flaps up and bows with it; the scarecrow rises with chin up, the crow lands on its perch with a bounce and a
caw, the scarecrow glances at it and shrugs. 96 frames (3.2 s), once, in place.
"""

import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "presentation"))
sys.path.insert(0, os.path.dirname(HERE))
import anim_common as ac  # noqa: E402
import scarecrow_clip_poses as cp  # noqa: E402
from scarecrow_clip_poses import D, legs, merge  # noqa: E402

P = cp.POSES
SWEEP = {"RightUpperArm": (-0.8, -0.5, -0.33), "RightLowerArm": (-0.85, -0.45, -0.28), "RightHand": (-0.85, -0.4, -0.32),
         "LeftUpperArm": (0.4, 0.45, -0.8), "LeftLowerArm": (0.35, 0.5, -0.8), "LeftHand": (0.3, 0.5, -0.82)}
P["emo_ready"] = merge({"UpperTorso": D(-6, 0, -4), "Head": D(-10, 6, -6), "__crow__": ((0, 0, 0.1), (-10, 0, 0)), "__ground__": 0.0},
                       {"RightUpperArm": (-0.55, -0.25, -0.8), "RightLowerArm": (-0.5, -0.3, -0.8), "RightHand": (-0.45, -0.3, -0.84)})
P["emo_bow"] = merge({"LowerTorso": D(0, 0, -6), "UpperTorso": D(36, 0, 8), "Head": D(8, 0, -6), "__crow__": ((-0.2, -0.5, 0.2), (44, 0, 0)),
                      "__ground__": 0.0}, legs((0.06, -0.15, -0.98), (0.02, 0.15, -0.98), fl=(0.0, -0.95, -0.2)), SWEEP)
P["emo_bow2"] = merge(P["emo_bow"], {"UpperTorso": D(40, 0, 8), "Head": D(10, 0, -6), "__crow__": ((0.9, -0.6, 1.6), (-40, 0, -16))})
P["emo_bow3"] = merge(P["emo_bow"], {"__crow__": ((-0.2, -0.5, 0.35), (20, 0, 8))})
P["emo_rise"] = merge({"LowerTorso": D(0, 0, 3), "UpperTorso": D(-9, 0, -5), "Head": D(-20, 0, 8), "__crow__": ((0.1, 0, 0.45), (-30, 0, 10)),
                       "__ground__": 0.1}, legs((0.04, -0.08, -0.99), (0.02, 0.06, -0.99), fl=(0.0, -0.95, -0.25)),
                      {"RightUpperArm": (-0.75, -0.2, -0.6), "RightLowerArm": (-0.7, -0.25, -0.6), "RightHand": (-0.6, -0.25, -0.7),
                       "LeftUpperArm": (0.5, 0.05, -0.85), "LeftLowerArm": (0.45, 0.0, -0.88), "LeftHand": (0.4, 0.0, -0.9)})
P["emo_glance"] = merge(P["pres_a"], {"Head": D(-4, -26, 10), "UpperTorso": D(-2, 0, -6), "__crow__": ((0.0, 0.0, -0.1), (22, 0, -4))})
P["emo_shrug"] = merge(P["pres_a"], {"Head": D(-2, 8, -4), "LeftUpperArm": D(-4, 0, 10), "RightUpperArm": D(-4, 0, -10),
                                     "__crow__": ((0.0, 0.0, 0.0), (6, 0, 0))})


def apply_key(arm, key):
    cp.apply_clip_pose(key, arm)
    root = P[key].get("__root__")
    return root[0][2] if root else 0.0


EMOTES = {
    "SS_Scarecrow_Emote_CrowCourtesy": {
        "loop": False,
        "keys": [(0, "pres_a"), (10, "emo_ready"), (26, "emo_bow"), (34, "emo_bow2"), (44, "emo_bow3"), (54, "emo_bow"), (66, "emo_rise"),
                 (76, "emo_glance"), (86, "emo_shrug"), (98, "pres_a")],
        "markers": [(10, "DrawUp"), (26, "BowStart"), (34, "CrowFlap"), (66, "Rise"), (76, "CrowGlance"), (86, "Shrug")],
    }
}
CFG = {
    "monster": "Scarecrow", "lower": "scarecrow", "arm": None, "bodies": ["SS_Scarecrow_Default_Body"], "apply_key": apply_key,
    "ground_snap": False, "clips": {}, "emotes": EMOTES, "blend_name": "SS_Scarecrow_Emote_Anim.blend",
    "validation_name": "validation_emote.json",
    "cams": [((-4.5, -14.0, 6.0), (0, 0.2, 3.5), 50), ((-15.0, 0.0, 5.4), (0, 0.2, 3.5), 50)],
    "sheets": {"SS_Scarecrow_Emote_CrowCourtesy": [0, 10, 26, 34, 44, 66, 76]},
    "baseline_blend": os.path.join(ac.REPO, "art", "blender", "monsters", "scarecrow", "default", "SS_Scarecrow_Default_Anim.blend"),
    "baseline_clips": ["SS_Scarecrow_Idle", "SS_Scarecrow_Select", "SS_Scarecrow_Ready", "SS_Scarecrow_Mastery"],
    "tile": (240, 320),
}
ac.run(CFG)
