"""Witch Monster Collection clips: SocialIdle "Cauldron Stir", Ready "Sleeves Up", Pose "Crooked Curtsy".

Background Blender only; the skin .blend is opened and NEVER saved (a NEW anim .blend is written):

  bash tools/blender/run_collection_clips.sh witch

Reuses the body / face / hand DSL of presentation_animations.py (imported). Joint limits as the rig contract (shoulder cone 110, elbow 120,
hip 40, knee 120, waist 20, neck 45). No props: everything is mimed with the body, no candle-flame hand.

  SS_Witch_Collection_SocialIdle (loop, 3.6 s): "Cauldron Stir": stirs an invisible cauldron in slow circles with the casting hand,
      leans in to sniff (the other hand wafts the steam), a satisfied little nod, the hat drifting.
  SS_Witch_Collection_Ready (loop, 2.0 s): "Sleeves Up": pushes up one sleeve, then the other, tugs the hat brim down tight, then settles
      into a wide, low caster stance with both hands splayed at the hips.
  SS_Witch_Collection_Pose (loop, 2.0 s): "Crooked Curtsy": a held low curtsy, one hand lifting an imagined skirt edge, the casting hand
      pointing a crooked finger out, head tilted with a wink.
"""

import importlib.util
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "collection"))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "mastery"))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "presentation"))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "werewolf"))
sys.path.insert(0, os.path.dirname(HERE))
import bpy  # noqa: E402,F401

import build_witch as bw  # noqa: E402
import collection_common as cc  # noqa: E402
import witch_rigfit as rf  # noqa: E402

_spec = importlib.util.spec_from_file_location("witch_presentation_animations", os.path.join(HERE, "presentation_animations.py"))
pa = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(pa)
B, H, rarm, K = pa.B, pa.H, pa.rarm, pa.K
KNEES_SOFT, KNEES_BENT = pa.KNEES_SOFT, pa.KNEES_BENT


def larm(u, lo, hand):
    return {"LeftUpperArm": u, "LeftLowerArm": lo, "LeftHand": hand}


def stir(lower, hand_roll=0):
    return rarm((-0.45, -0.3, -0.84), lower, (lower[0] * 0.8, lower[1], lower[2] - 0.15))


WAFT = larm((0.4, -0.35, -0.85), (-0.2, -0.65, 0.72), (-0.15, -0.6, 0.78))
WAFT2 = larm((0.42, -0.3, -0.86), (-0.15, -0.7, 0.7), (-0.1, -0.55, 0.82))
HIP_L = larm((0.62, -0.12, -0.77), (0.35, 0.3, -0.89), (0.3, 0.3, -0.9))

BODY = {
    # ---- SocialIdle: Cauldron Stir
    "cs_1": B(stir((-0.5, -0.8, -0.36)), (0.0, -0.14, 1), 6, H(3, 4, 5, 3, 4, 6)),
    "cs_2": B(stir((-0.24, -0.95, -0.2)), (0.0, -0.15, 1), 2, H(2, 4, 6, -2, -3, -4)),
    "cs_3": B(stir((-0.12, -0.85, -0.5)), (0.0, -0.14, 1), -4, H(3, 5, 7, -4, -5, -6)),
    "cs_4": B(stir((-0.4, -0.65, -0.64)), (0.0, -0.13, 1), 0, H(3, 3, 3, 2, 3, 4)),
    "cs_sniff": B(stir((-0.3, -0.8, -0.5)), (0.0, -0.4, 0.92), 4, H(8, 10, 12, 2, 3, 4), root=-0.04, left=WAFT),
    "cs_sniff2": B(stir((-0.34, -0.78, -0.52)), (0.0, -0.46, 0.89), 6, H(10, 12, 14, 3, 4, 5), root=-0.06, left=WAFT2),
    "cs_nod": B(stir((-0.4, -0.7, -0.6)), (0.0, -0.3, 0.95), -2, H(-8, -10, -14, 0, 0, 0), root=-0.02),
    "cs_nod2": B(stir((-0.42, -0.7, -0.58)), (0.0, -0.05, 1), 0, H(4, 6, 8, 0, 0, 0)),
    # ---- Ready: Sleeves Up
    "cr_stance": B(rarm((-0.7, -0.2, -0.68), (-0.78, -0.5, -0.38), (-0.7, -0.5, -0.4)), (0.0, -0.22, 0.98), 0, H(8, 6, 4, -2, -3, -4),
                   root=-0.24, lg=KNEES_BENT, left=larm((0.7, -0.2, -0.68), (0.78, -0.5, -0.38), (0.7, -0.5, -0.4))),
    # left hand pulls the right sleeve up the raised right forearm
    "cr_sra": B(rarm((-0.45, -0.35, -0.82), (-0.2, -0.85, 0.5), (-0.1, -0.8, 0.58)), (0.0, -0.1, 1), -6, H(2, 0, -2, 3, 3, 3), root=-0.06,
                lg=KNEES_SOFT, left=larm((0.3, -0.3, -0.9), (-0.55, -0.82, 0.12), (-0.5, -0.82, 0.25))),
    "cr_srb": B(rarm((-0.5, -0.4, -0.76), (-0.25, -0.85, 0.46), (-0.15, -0.8, 0.55)), (0.0, -0.12, 1), -8, H(3, 1, -1, 3, 3, 3), root=-0.08,
                lg=KNEES_SOFT, left=larm((0.3, -0.35, -0.88), (-0.35, -0.9, 0.2), (-0.3, -0.9, 0.3))),
    "cr_sla": B(rarm((-0.3, -0.3, -0.9), (0.55, -0.82, 0.12), (0.5, -0.82, 0.25)), (0.0, -0.1, 1), 6, H(2, 0, -2, -3, -3, -3), root=-0.06,
                lg=KNEES_SOFT, left=larm((0.45, -0.35, -0.82), (0.2, -0.85, 0.5), (0.1, -0.8, 0.58))),
    "cr_slb": B(rarm((-0.3, -0.35, -0.88), (0.35, -0.9, 0.2), (0.3, -0.9, 0.3)), (0.0, -0.12, 1), 8, H(3, 1, -1, -3, -3, -3), root=-0.08,
                lg=KNEES_SOFT, left=larm((0.5, -0.4, -0.76), (0.25, -0.85, 0.46), (0.15, -0.8, 0.55))),
    # hand to the brim, then the hat is tugged down hard
    "cr_brim": B(rarm((-0.62, -0.1, 0.3), (-0.3, -0.45, 0.84), (-0.2, -0.6, 0.78)), (0.0, 0.04, 1), -4, H(-4, -6, -8, 0, 0, 0),
                 lg=KNEES_SOFT, left=pa.TUCK),
    "cr_tug": B(rarm((-0.6, -0.2, 0.1), (-0.3, -0.55, 0.78), (-0.2, -0.7, 0.68)), (0.0, -0.2, 0.98), 0, H(16, 14, 12, 0, 0, 0), root=-0.1,
                lg=KNEES_SOFT, left=pa.TUCK),
    "cr_pop": B(rarm((-0.76, -0.15, -0.62), (-0.82, -0.45, -0.34), (-0.74, -0.45, -0.36)), (0.0, -0.26, 0.96), 0, H(10, 8, 6, 0, 0, 0),
                root=-0.3, lg=KNEES_BENT, left=larm((0.76, -0.15, -0.62), (0.82, -0.45, -0.34), (0.74, -0.45, -0.36))),
    # ---- Pose: Crooked Curtsy
    "cp_a": B(rarm((-0.6, -0.2, -0.77), (-0.86, -0.42, 0.16), ((-0.9, -0.3, 0.3), 20)), (0.0, -0.16, 0.99), 6,
              H(5, 4, 3, 10, 14, 18), root=-0.34, lg=KNEES_BENT, left=larm((0.72, -0.1, -0.69), (0.9, -0.25, -0.35), (0.9, -0.25, -0.4))),
    "cp_b": B(rarm((-0.6, -0.2, -0.77), (-0.84, -0.42, 0.24), ((-0.88, -0.3, 0.36), -10)), (0.0, -0.2, 0.98), 8,
              H(6, 5, 4, 12, 16, 20), root=-0.37, lg=KNEES_BENT, left=larm((0.72, -0.1, -0.69), (0.92, -0.25, -0.3), (0.9, -0.25, -0.35))),
    "cp_c": B(rarm((-0.6, -0.2, -0.77), (-0.88, -0.42, 0.1), ((-0.92, -0.3, 0.24), 30)), (0.0, -0.14, 0.99), 4,
              H(4, 3, 2, 8, 12, 16), root=-0.32, lg=KNEES_BENT, left=larm((0.72, -0.1, -0.69), (0.88, -0.25, -0.4), (0.9, -0.25, -0.45))),
}
for _n, _d in BODY.items():
    rf.W_POSES["pz_wc_" + _n] = _d
_FH = {
    "cs_1": ("focus", "claw"), "cs_2": ("focus", "claw"), "cs_3": ("focus", "claw"), "cs_4": ("focus", "claw"),
    "cs_sniff": ("glad", "claw"), "cs_sniff2": ("glad", "claw"), "cs_nod": ("proud", "claw"), "cs_nod2": ("smirk", "open"),
    "cr_stance": ("menace", "splay"), "cr_sra": ("smirk", "open"), "cr_srb": ("smirk", "open"), "cr_sla": ("smirk", "pinch"),
    "cr_slb": ("smirk", "pinch"), "cr_brim": ("casting", "pinch"), "cr_tug": ("menace", "pinch"), "cr_pop": ("casting", "splay"),
    "cp_a": ("wink", "claw"), "cp_b": ("wink", "claw"), "cp_c": ("glad", "claw"),
}
MK = {"wc_" + k: ("wc_" + k, f, h) for k, (f, h) in _FH.items()}


def apply_key(arm, key):
    body, face, hand = MK[key] if key in MK else K[key]
    name = "pz_" + body if "pz_" + body in rf.W_POSES else body
    rf.apply_pose(arm, name)
    bw.apply_face(arm, face)
    bw.apply_hand(arm, hand, pa.wa.FINGERS)
    root = rf.W_POSES[name].get("__root__")
    return root[0][2] if root else 0.0


W = "Witch"
CLIPS = dict([
    cc.clip(W, "SocialIdle",
            [(0, "wc_cs_1"), (9, "wc_cs_2"), (18, "wc_cs_3"), (27, "wc_cs_4"), (36, "wc_cs_1"), (45, "wc_cs_2"), (54, "wc_cs_3"),
             (70, "wc_cs_sniff"), (80, "wc_cs_sniff2"), (90, "wc_cs_nod"), (97, "wc_cs_nod2"), (108, "wc_cs_1")],
            [(0, "Stir"), (70, "Sniff"), (90, "Nod")]),
    cc.clip(W, "Ready",
            [(0, "wc_cr_stance"), (8, "wc_cr_sra"), (13, "wc_cr_srb"), (21, "wc_cr_sla"), (26, "wc_cr_slb"), (36, "wc_cr_brim"),
             (41, "wc_cr_tug"), (52, "wc_cr_pop"), (60, "wc_cr_stance")],
            [(8, "SleeveRight"), (21, "SleeveLeft"), (36, "BrimTug"), (52, "Stance")], interp={41: "EXPO"}),
    cc.clip(W, "Pose", [(0, "wc_cp_a"), (20, "wc_cp_b"), (40, "wc_cp_c"), (60, "wc_cp_a")], [(0, "Curtsy"), (20, "Breathe")]),
])

cc.run(W, apply_key, CLIPS, arm="SS_Witch_Default_Rig",
       cams=[((-4.4, -12.0, 5.6), (0, 0.4, 3.7), 50), ((-13.0, 0.0, 5.6), (0, 0.4, 3.7), 50)],
       baseline=["SS_Witch_Idle", "SS_Witch_Run", "SS_Witch_Carry", "SS_Witch_HexGust"])
