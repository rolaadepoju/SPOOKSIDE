"""Werewolf Monster Collection clips: SocialIdle "Paw Warmer", Ready "Scent Check", Pose "Top Dog".

Background Blender only; the skin .blend is opened and NEVER saved (a NEW anim .blend is written):

  bash tools/blender/run_collection_clips.sh werewolf

Same rig, DSL and joint limits as mastery_animations.py (shoulder cone 110, elbow 120, hip 40, knee 120, waist 20, neck 45).
Everyday personality moments for the earnest courier wolf; no raised "flame" fist, nothing from the Mastery clips.

  SS_Werewolf_Collection_SocialIdle (loop, 3.6 s): "Paw Warmer": rubs the paws together, blows into them, glances up at the moon,
      shivers, the tail swaying.
  SS_Werewolf_Collection_Ready (loop, 1.8 s): "Scent Check": nose drops low and sniffs left, then right, ears swivel, then locks forward
      with the ears up and a springy bounce.
  SS_Werewolf_Collection_Pose (loop, 2.0 s): "Top Dog": thumbs jabbed at its own chest, chest puffed, a toothy grin tilt of the head,
      weight on one leg, the tail high.
"""

import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "collection"))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "mastery"))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "presentation"))
sys.path.insert(0, os.path.dirname(HERE))
import bpy  # noqa: E402,F401

import collection_common as cc  # noqa: E402
import poses  # noqa: E402

arms, legs, merge, face = poses.arms, poses.legs, poses.merge, poses.face

HUNCH = {"UpperTorso": (0, -0.18, 0.98), "Head": (0, -0.22, 0.975)}
LOW_ARMS = arms((0.22, -0.12, -0.97), (0.08, -0.38, -0.92))
TAIL_REST = {"X_Tail_01": (0.15, 0.85, -0.5), "X_Tail_02": (0.25, 0.9, -0.35)}
TAIL_UP = {"X_Tail_01": (0.0, 0.9, 0.25), "X_Tail_02": (0.0, 0.9, 0.3), "X_Tail_03": (0.0, 0.75, 0.55)}
TAIL_HIGH = {"X_Tail_01": (0.0, 0.7, 0.7), "X_Tail_02": (0.0, 0.5, 0.85), "X_Tail_03": (0.0, 0.3, 0.95)}


def tail_sway(a, b):
    return {"X_Tail_01": (a, 0.85, 0.2), "X_Tail_02": (b, 0.85, 0.15), "X_Tail_03": (b * 1.4, 0.8, 0.2)}


STAND = legs((0.08, -0.1, -0.99), (0.0, 0.1, -0.99))
# paws together in front of the belly (forearms cross inward), two heights to rub
RUB_A = arms((0.2, -0.3, -0.93), (-0.3, -0.92, 0.1), upper_r=(-0.2, -0.3, -0.93), lower_r=(0.3, -0.92, 0.3))
RUB_B = arms((0.2, -0.3, -0.93), (-0.3, -0.92, 0.3), upper_r=(-0.2, -0.3, -0.93), lower_r=(0.3, -0.92, 0.1))
# paws cupped at the muzzle
CUP = arms((0.25, -0.35, -0.9), (-0.3, -0.5, 0.8), upper_r=(-0.25, -0.35, -0.9), lower_r=(0.3, -0.5, 0.8))
CUP_IN = arms((0.22, -0.4, -0.89), (-0.3, -0.45, 0.84), upper_r=(-0.22, -0.4, -0.89), lower_r=(0.3, -0.45, 0.84))
TUCK = arms((0.08, -0.15, -0.99), (-0.15, -0.8, -0.58))

POSES = {
    # ---- SocialIdle: Paw Warmer
    "cs_a": merge(HUNCH, LOW_ARMS, STAND, TAIL_REST, face(jaw=3, brow=-0.3, ears=0.3)),
    "cs_rub1": merge({"UpperTorso": (0, -0.24, 0.97), "Head": (0, -0.3, 0.95)}, RUB_A, STAND, tail_sway(0.15, 0.25),
                     face(jaw=3, brow=0.1, ears=0.4)),
    "cs_rub2": merge({"UpperTorso": (0, -0.24, 0.97), "Head": (0, -0.3, 0.95)}, RUB_B, STAND, tail_sway(-0.1, -0.2),
                     face(jaw=3, brow=0.1, ears=0.4)),
    "cs_blow1": merge({"UpperTorso": (0, -0.2, 0.98), "Head": (0, -0.55, 0.83)}, CUP, STAND, tail_sway(0.1, 0.2),
                      face(jaw=6, brow=0.3, ears=0.2)),
    "cs_blow2": merge({"UpperTorso": (0, -0.26, 0.96), "Head": (0, -0.6, 0.8)}, CUP_IN, STAND, tail_sway(-0.1, -0.2),
                      face(jaw=12, brow=0.3, ears=0.1)),
    "cs_moon": merge({"UpperTorso": (0, -0.04, 1.0), "Head": ((0.12, 0.5, 0.86), 6)}, arms((0.2, -0.1, -0.97), (0.08, -0.3, -0.95)), STAND,
                     {"X_Tail_01": (0.2, 0.85, -0.2), "X_Tail_02": (0.3, 0.85, 0.0)}, face(jaw=2, brow=0.8, ears=1.0)),
    "cs_moon2": merge({"UpperTorso": (0.04, -0.02, 1.0), "Head": ((-0.12, 0.55, 0.83), -6)}, arms((0.2, -0.1, -0.97), (0.08, -0.3, -0.95)), STAND,
                      {"X_Tail_01": (-0.2, 0.85, -0.2), "X_Tail_02": (-0.3, 0.85, 0.0)}, face(jaw=2, brow=0.9, ears=1.0)),
    "cs_shiv1": merge({"__root__": ((0, 0, -0.04), 0), "UpperTorso": ((0.05, -0.22, 0.97), 5), "Head": ((0.0, -0.3, 0.95), -4)}, TUCK, STAND,
                      {"X_Tail_01": (0.0, 0.7, -0.7), "X_Tail_02": (0.0, 0.5, -0.85)}, face(jaw=2, brow=-0.5, ears=-0.6)),
    "cs_shiv2": merge({"__root__": ((0, 0, -0.04), 0), "UpperTorso": ((-0.05, -0.22, 0.97), -5), "Head": ((0.0, -0.3, 0.95), 4)}, TUCK, STAND,
                      {"X_Tail_01": (0.0, 0.7, -0.7), "X_Tail_02": (0.0, 0.5, -0.85)}, face(jaw=2, brow=-0.5, ears=-0.6)),
    # ---- Ready: Scent Check
    "cr_a": merge({"__root__": ((0, 0, -0.12), 0), "UpperTorso": (0, -0.2, 0.98), "Head": (0, -0.12, 0.99)},
                  legs((0.09, -0.3, -0.95), (0.0, 0.3, -0.95)), arms((0.3, -0.25, -0.92), (0.1, -0.7, -0.7)), TAIL_UP,
                  face(jaw=4, brow=0.2, ears=0.6)),
    "cr_sniffL": merge({"__root__": ((0, 0, -0.34), 0), "UpperTorso": ((0.1, -0.55, 0.83), 8), "Head": ((0.32, -0.62, 0.72), 12)},
                       legs((0.09, -0.5, -0.86), (0.0, 0.5, -0.87)), arms((0.3, -0.35, -0.89), (0.15, -0.75, -0.65)), TAIL_UP,
                       face(jaw=3, brow=-0.2, ears=-0.3)),
    "cr_sniffL2": merge({"__root__": ((0, 0, -0.32), 0), "UpperTorso": ((0.12, -0.55, 0.83), 10), "Head": ((0.4, -0.55, 0.73), 16)},
                        legs((0.09, -0.5, -0.86), (0.0, 0.5, -0.87)), arms((0.3, -0.35, -0.89), (0.15, -0.75, -0.65)), TAIL_UP,
                        face(jaw=2, brow=-0.1, ears=-0.6)),
    "cr_sniffR": merge({"__root__": ((0, 0, -0.34), 0), "UpperTorso": ((-0.1, -0.55, 0.83), -8), "Head": ((-0.32, -0.62, 0.72), -12)},
                       legs((0.09, -0.5, -0.86), (0.0, 0.5, -0.87)), arms((0.3, -0.35, -0.89), (0.15, -0.75, -0.65)), tail_sway(0.3, 0.45),
                       face(jaw=3, brow=-0.2, ears=-0.3)),
    "cr_sniffR2": merge({"__root__": ((0, 0, -0.32), 0), "UpperTorso": ((-0.12, -0.55, 0.83), -10), "Head": ((-0.4, -0.55, 0.73), -16)},
                        legs((0.09, -0.5, -0.86), (0.0, 0.5, -0.87)), arms((0.3, -0.35, -0.89), (0.15, -0.75, -0.65)), tail_sway(0.3, 0.45),
                        face(jaw=2, brow=-0.1, ears=-0.6)),
    "cr_lock": merge({"__root__": ((0, 0, -0.42), 0), "UpperTorso": (0, -0.4, 0.92), "Head": (0, -0.05, 1.0)},
                     legs((0.09, -0.58, -0.81), (0.0, 0.56, -0.83)), arms((0.34, -0.3, -0.89), (0.05, -0.8, -0.6)), TAIL_UP,
                     face(jaw=5, brow=-0.6, ears=1.0)),
    "cr_spring": merge({"__root__": ((0, 0, 0.04), 0), "UpperTorso": (0, 0.06, 1.0), "Head": (0, 0.05, 1.0)},
                       legs((0.07, -0.05, -1.0), (0.0, 0.05, -1.0)), arms((0.34, -0.15, -0.93), (0.1, -0.5, -0.86)), TAIL_HIGH,
                       face(jaw=6, brow=0.4, ears=1.0)),
    # ---- Pose: Top Dog
    "cp_a": merge({"__root__": ((0.06, 0, -0.04), 0), "UpperTorso": ((0.06, 0.14, 0.99), 4), "Head": ((0.25, 0.08, 0.96), 16)},
                  legs((0.04, -0.04, -1.0), (0.0, 0.04, -1.0), upper_r=(-0.34, -0.06, -0.94), lower_r=(-0.1, 0.25, -0.96)),
                  arms((0.62, -0.1, -0.78), (-0.7, -0.6, 0.0), upper_r=(-0.62, -0.1, -0.78), lower_r=(0.7, -0.6, 0.0)),
                  TAIL_HIGH, face(jaw=8, brow=-0.3, ears=1.0)),
    "cp_b": merge({"__root__": ((0.06, 0, -0.02), 0), "UpperTorso": ((0.05, 0.2, 0.98), 4), "Head": ((0.28, 0.12, 0.95), 18)},
                  legs((0.04, -0.04, -1.0), (0.0, 0.04, -1.0), upper_r=(-0.34, -0.06, -0.94), lower_r=(-0.1, 0.25, -0.96)),
                  arms((0.6, -0.1, -0.8), (-0.62, -0.7, 0.1), upper_r=(-0.6, -0.1, -0.8), lower_r=(0.62, -0.7, 0.1)),
                  merge(TAIL_HIGH, {"X_Tail_02": (0.2, 0.5, 0.85), "X_Tail_03": (0.3, 0.3, 0.9)}), face(jaw=9, brow=-0.2, ears=1.0)),
    "cp_c": merge({"__root__": ((0.06, 0, -0.05), 0), "UpperTorso": ((0.07, 0.1, 0.99), 4), "Head": ((0.22, 0.06, 0.97), 14)},
                  legs((0.04, -0.04, -1.0), (0.0, 0.04, -1.0), upper_r=(-0.34, -0.06, -0.94), lower_r=(-0.1, 0.25, -0.96)),
                  arms((0.64, -0.1, -0.76), (-0.72, -0.58, -0.05), upper_r=(-0.64, -0.1, -0.76), lower_r=(0.72, -0.58, -0.05)),
                  merge(TAIL_HIGH, {"X_Tail_02": (-0.2, 0.5, 0.85), "X_Tail_03": (-0.3, 0.3, 0.9)}), face(jaw=8, brow=-0.3, ears=1.0)),
}
poses.POSES.update({"pz_" + k: v for k, v in POSES.items()})


def apply_key(arm, key):
    poses.apply("pz_" + key, arm)
    root = poses.POSES["pz_" + key].get("__root__")
    return root[0][2] if root else 0.0


W = "Werewolf"
CLIPS = dict([
    cc.clip(W, "SocialIdle",
            [(0, "cs_a"), (12, "cs_rub1"), (18, "cs_rub2"), (24, "cs_rub1"), (30, "cs_rub2"), (42, "cs_blow1"), (52, "cs_blow2"),
             (64, "cs_moon"), (80, "cs_moon2"), (88, "cs_shiv1"), (92, "cs_shiv2"), (96, "cs_shiv1"), (100, "cs_shiv2"), (108, "cs_a")],
            [(12, "Rub"), (42, "Blow"), (64, "Moon"), (88, "Shiver")], interp={88: "LINEAR", 92: "LINEAR", 96: "LINEAR"}),
    cc.clip(W, "Ready",
            [(0, "cr_a"), (9, "cr_sniffL"), (14, "cr_sniffL2"), (22, "cr_sniffR"), (27, "cr_sniffR2"), (37, "cr_lock"), (44, "cr_spring"),
             (54, "cr_a")],
            [(9, "SniffLeft"), (22, "SniffRight"), (37, "Lock"), (44, "Spring")], interp={44: "BACK"}),
    cc.clip(W, "Pose", [(0, "cp_a"), (20, "cp_b"), (40, "cp_c"), (60, "cp_a")], [(0, "Hold"), (20, "Breathe")]),
])

cc.run(W, apply_key, CLIPS, arm="SS_Werewolf_Default_Rig",
       baseline=["SS_Werewolf_Idle", "SS_Werewolf_Run", "SS_Werewolf_Pounce", "SS_Werewolf_Carry"])
