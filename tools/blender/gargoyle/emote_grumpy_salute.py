"""Gargoyle Hub emote 'Grumpy Stone Salute' (gargoyle_emote_coin): background Blender only, skin blend never saved.

  blender -b --factory-startup art/blender/monsters/gargoyle/default/SS_Gargoyle_Default.blend \
      --python tools/blender/gargoyle/emote_grumpy_salute.py

Writes art/blender/monsters/gargoyle/anim/SS_Gargoyle_Emote_Anim.blend (NEW), .../anim/export/SS_Gargoyle_Emote_Clips.json and
sheets in docs/art/gargoyle/anim/. The beat (the rooftop grump): a scowling pre-glare, a stone-stiff SNAP to attention with
one fist to the brow and the wings clamped tight, a held salute with a tiny grumble tremor, then the arm drops with a huff
(wings puff half open once) and the grump turns its head away, unimpressed. 78 frames (2.6 s), once, in place.
"""

import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "presentation"))
sys.path.insert(0, os.path.dirname(HERE))
import anim_common as ac  # noqa: E402
import gargoyle_anim_poses as ap  # noqa: E402
import gargoyle_poses as gp  # noqa: E402
from gargoyle_anim_poses import GRUMP_ARMS, LL, RL, rarms, root  # noqa: E402
from gargoyle_poses import D, merge, wings  # noqa: E402

P = gp.POSES
STAND = merge(LL((0.06, -0.35, -0.94), (0, 0.2, -0.98), (0, -0.97, -0.15)), RL((0.06, -0.35, -0.94), (0, 0.2, -0.98), (0, -0.97, -0.15)))
SALUTE = rarms((0.75, -0.5, -1.1), (0.15, -0.4, -0.95), (0.05, -0.35, -0.8), (0.7, -0.55, 0.35), (-0.05, -0.6, 0.8), (-0.3, -0.5, 0.8))
P["sal_prep"] = merge(root(dz=-0.08), {"UpperTorso": D(9), "Head": D(12, 0, -8)}, GRUMP_ARMS, wings(-4, -6),
                      LL((0.1, -0.55, -0.85), (0, 0.35, -0.95), (0, -0.97, -0.15)), RL((0.1, -0.55, -0.85), (0, 0.35, -0.95), (0, -0.97, -0.15)))
P["sal_snap"] = merge(root(dz=0.04), {"UpperTorso": D(-7), "Head": D(-8, 0, 0)}, SALUTE, wings(-14, -20, lean=0), STAND)
P["sal_hold"] = merge(root(dz=0.04), {"UpperTorso": D(-8), "Head": D(-9, 0, 2)}, SALUTE, wings(-15, -21), STAND)
P["sal_hold2"] = merge(root(dz=0.02), {"UpperTorso": D(-7), "Head": D(-7, 0, -2)}, SALUTE, wings(-13, -19), STAND)
P["sal_huff"] = merge(root(dz=-0.1), {"UpperTorso": D(11), "Head": D(8, 0, 10)}, GRUMP_ARMS, wings(16, 9, lean=-2),
                      LL((0.1, -0.6, -0.8), (0, 0.4, -0.93), (0, -0.97, -0.15)), RL((0.1, -0.6, -0.8), (0, 0.4, -0.93), (0, -0.97, -0.15)))
P["sal_away"] = merge(root(dz=-0.06), {"UpperTorso": D(6, 0, -6), "Head": D(12, 0, -34)}, GRUMP_ARMS, wings(-6, -10, lean=2),
                      LL((0.1, -0.5, -0.87), (0, 0.3, -0.95), (0, -0.97, -0.15)), RL((0.1, -0.5, -0.87), (0, 0.3, -0.95), (0, -0.97, -0.15)))


def apply_key(arm, key):
    gp.apply(key, arm)
    r = P[key].get("__root__")
    return r[0][2] if r else 0.0


EMOTES = {
    "SS_Gargoyle_Emote_GrumpySalute": {
        "loop": False,
        "keys": [(0, "idle_a"), (9, "sal_prep"), (15, "sal_snap"), (22, "sal_hold"), (28, "sal_hold2"), (34, "sal_hold"), (40, "sal_hold2"),
                 (46, "sal_hold"), (54, "sal_huff"), (66, "sal_away"), (78, "idle_a")],
        "markers": [(9, "Glare"), (15, "Snap"), (54, "Huff"), (66, "TurnAway")],
        "interp": {15: "BACK"},
    }
}
CFG = {
    "monster": "Gargoyle", "lower": "gargoyle", "arm": None, "bodies": ["SS_Gargoyle_Default_Body"], "apply_key": apply_key,
    "clips": {}, "emotes": EMOTES, "blend_name": "SS_Gargoyle_Emote_Anim.blend", "validation_name": "validation_emote.json",
    "cams": [((-4.5, -14.0, 6.0), (0, 0.2, 3.4), 50), ((-15.0, 0.0, 5.4), (0, 0.2, 3.4), 50)],
    "sheets": {"SS_Gargoyle_Emote_GrumpySalute": [0, 9, 15, 28, 46, 54, 66]},
    "baseline_blend": os.path.join(ac.REPO, "art", "blender", "monsters", "gargoyle", "default", "SS_Gargoyle_Default_Anim.blend"),
    "baseline_clips": ["SS_Gargoyle_Idle", "SS_Gargoyle_Select", "SS_Gargoyle_Ready", "SS_Gargoyle_Mastery"],
    "tile": (240, 320),
}
ac.run(CFG)
