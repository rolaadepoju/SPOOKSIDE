"""Werewolf Midnight Mail pass clips: the emote Courier's Courtesy and the READY animation Final Delivery.

Background Blender only; the skin .blend is opened and NEVER saved (a NEW anim .blend is written):

  blender -b --factory-startup art/blender/monsters/werewolf/default/SS_Werewolf_Default.blend \
      --python tools/blender/werewolf/pass_animations.py

Writes art/blender/monsters/werewolf/anim/SS_Werewolf_Pass_Anim.blend, the sampled JSON
.../anim/export/SS_Werewolf_Pass_Clips.json and review sheets under docs/art/battle_pass/clips/werewolf/.
Same rig, DSL and joint limits as presentation_animations.py (shoulder cone 110, elbow 120, hip 40, knee 120, waist 20,
neck 45); fists go up through the elbow, never the shoulder.

  SS_Werewolf_Emote_CouriersCourtesy (once, 3.9 s, Action): the wolf notices the player, touches the brim of his courier
      cap, sweeps into a deep, formal bow, rises and offers a letter palm up, then a slow nod.
  SS_Werewolf_Ready_FinalDelivery (loops, 2.0 s, Action2): the last round of the night; a coiled courier's crouch with the
      parcel hugged to the belly, the left wrist checked like a watch, the head scanning the street, the tail twitching.
"""

import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "presentation"))
sys.path.insert(0, os.path.dirname(HERE))
import bpy  # noqa: E402

import anim_common as ac  # noqa: E402
import poses  # noqa: E402
import spooky_rig  # noqa: E402

arms, legs, merge, face = poses.arms, poses.legs, poses.merge, poses.face

HUNCH = {"UpperTorso": (0, -0.18, 0.98), "Head": (0, -0.22, 0.975)}
LOW_ARMS = arms((0.22, -0.12, -0.97), (0.08, -0.38, -0.92))
TAIL_REST = {"X_Tail_01": (0.15, 0.85, -0.5), "X_Tail_02": (0.25, 0.9, -0.35)}
TAIL_UP = {"X_Tail_01": (0.0, 0.9, 0.25), "X_Tail_02": (0.0, 0.9, 0.3), "X_Tail_03": (0.0, 0.75, 0.55)}
TAIL_LOW = {"X_Tail_01": (0.0, 0.9, -0.4), "X_Tail_02": (0.0, 0.95, -0.3), "X_Tail_03": (0.0, 0.9, -0.1)}


def tail_sway(a, b):
    return {"X_Tail_01": (a, 0.85, 0.2), "X_Tail_02": (b, 0.85, 0.15), "X_Tail_03": (b * 1.4, 0.8, 0.2)}


def R(upper, lower, hand=None):
    """The wolf's right (-X) arm only."""
    d = {"RightUpperArm": upper, "RightLowerArm": lower}
    if hand:
        d["RightHand"] = hand
    return d


def Lf(upper, lower, hand=None):
    d = {"LeftUpperArm": upper, "LeftLowerArm": lower}
    if hand:
        d["LeftHand"] = hand
    return d


POSES = {
    # idle bookend: the shipped idle_a, so the emote leaves from and returns to the Idle clip's first pose
    "idle_a": merge(HUNCH, LOW_ARMS, TAIL_REST, face(jaw=3, brow=-0.3, ears=0.3)),
    # ---- Emote: Courier's Courtesy. notice -> hand to the cap brim -> tip -> deep bow (hold) -> rise, offer the letter -> nod
    "cc_notice": merge({"UpperTorso": (0, -0.04, 1.0), "Head": ((0.14, -0.18, 0.97), 6)},
                       arms((0.3, -0.1, -0.95), (0.12, -0.4, -0.9)), TAIL_UP, face(jaw=3, brow=0.5, ears=1.0)),
    "cc_reach": merge({"UpperTorso": (0, 0.0, 1.0), "Head": (0.0, -0.1, 0.99)},
                      arms((0.3, -0.1, -0.95), (0.12, -0.4, -0.9), upper_r=(-0.62, -0.28, -0.72), lower_r=(-0.3, -0.62, 0.72)),
                      TAIL_UP, face(jaw=4, brow=0.4, ears=1.0)),
    "cc_tip": merge({"UpperTorso": (0, -0.1, 0.99), "Head": (0.0, -0.28, 0.96)},
                    arms((0.3, -0.1, -0.95), (0.12, -0.4, -0.9), upper_r=(-0.66, -0.15, -0.5), lower_r=(-0.2, -0.46, 0.86)),
                    TAIL_UP, face(jaw=6, brow=0.3, ears=1.0)),
    "cc_bow": merge({"__root__": ((0, 0.05, -0.28), 0), "UpperTorso": (0, -0.68, 0.74), "Head": (0, -0.4, 0.92)},
                    legs((0.08, -0.46, -0.88), (0.0, 0.46, -0.89)),
                    arms((0.34, -0.6, -0.72), (0.12, -0.9, -0.2), upper_r=(-0.7, 0.35, -0.62), lower_r=(-0.8, 0.4, -0.45)),
                    TAIL_LOW, face(jaw=2, brow=-0.1, ears=-0.3)),
    "cc_bow2": merge({"__root__": ((0, 0.05, -0.32), 0), "UpperTorso": (0, -0.72, 0.69), "Head": (0, -0.44, 0.9)},
                     legs((0.08, -0.5, -0.86), (0.0, 0.5, -0.87)),
                     arms((0.34, -0.62, -0.7), (0.1, -0.92, -0.18), upper_r=(-0.72, 0.4, -0.58), lower_r=(-0.82, 0.45, -0.4)),
                     TAIL_LOW, face(jaw=2, brow=0.0, ears=-0.3)),
    "cc_rise": merge({"__root__": ((0, 0.0, -0.1), 0), "UpperTorso": (0, -0.16, 0.99), "Head": (0, -0.12, 0.99)},
                     legs((0.06, -0.2, -0.97), (0.0, 0.2, -0.97)),
                     arms((0.28, -0.3, -0.9), (0.12, -0.5, -0.85), upper_r=(-0.4, -0.7, -0.6), lower_r=(-0.22, -0.9, -0.2)),
                     TAIL_UP, face(jaw=4, brow=0.3, ears=0.8)),
    "cc_offer": merge({"UpperTorso": (0, -0.08, 1.0), "Head": ((0.0, -0.14, 0.99), 0)},
                      arms((0.28, -0.3, -0.9), (0.12, -0.5, -0.85), upper_r=(-0.36, -0.88, -0.28), lower_r=(-0.22, -0.97, 0.06),
                           hand_r=(-0.2, -0.95, 0.2)),
                      TAIL_UP, face(jaw=5, brow=0.4, ears=1.0)),
    "cc_nod": merge({"UpperTorso": (0, -0.14, 0.99), "Head": (0, -0.34, 0.94)},
                    arms((0.28, -0.3, -0.9), (0.12, -0.5, -0.85), upper_r=(-0.36, -0.88, -0.28), lower_r=(-0.22, -0.97, 0.06),
                         hand_r=(-0.2, -0.95, 0.2)),
                    tail_sway(0.3, 0.45), face(jaw=3, brow=0.0, ears=0.4)),
    # ---- Ready: Final Delivery (loops). a courier's crouch; parcel hugged, wrist checked, head scanning
    "fd_a": merge({"__root__": ((0, 0.0, -0.55), 0), "UpperTorso": (0, -0.52, 0.85), "Head": ((0.0, -0.3, 0.95), 0)},
                  legs((0.09, -0.62, -0.78), (0.0, 0.55, -0.83)),
                  arms((0.42, -0.34, -0.84), (0.05, -0.97, 0.08), upper_r=(-0.22, -0.42, -0.88), lower_r=(0.62, -0.76, -0.1)),
                  {"X_Tail_01": (0.1, 0.92, 0.2), "X_Tail_02": (0.15, 0.9, 0.3)}, face(jaw=4, brow=-0.5, ears=0.4)),
    "fd_b": merge({"__root__": ((0, 0.0, -0.66), 0), "UpperTorso": ((0.16, -0.58, 0.8), 10), "Head": ((0.42, -0.3, 0.86), 30)},
                  legs((0.1, -0.68, -0.73), (0.0, 0.62, -0.78)),
                  arms((0.42, -0.36, -0.83), (0.05, -0.97, 0.06), upper_r=(-0.22, -0.44, -0.87), lower_r=(0.62, -0.76, -0.1)),
                  {"X_Tail_01": (0.3, 0.9, 0.2), "X_Tail_02": (0.45, 0.85, 0.25), "X_Tail_03": (0.6, 0.75, 0.3)},
                  face(jaw=7, brow=-0.8, ears=0.2)),
    "fd_d": merge({"__root__": ((0, 0.0, -0.5), 0), "UpperTorso": (0, -0.46, 0.89), "Head": ((0.05, -0.5, 0.86), 0)},
                  legs((0.08, -0.58, -0.81), (0.0, 0.52, -0.85)),
                  arms((0.34, -0.4, -0.85), (-0.2, -0.78, 0.6), upper_r=(-0.22, -0.4, -0.89), lower_r=(0.62, -0.76, -0.1)),
                  {"X_Tail_01": (0.0, 0.92, 0.3), "X_Tail_02": (0.0, 0.9, 0.4)}, face(jaw=3, brow=-0.2, ears=0.5)),
    "fd_c": merge({"__root__": ((0, 0.0, -0.6), 0), "UpperTorso": ((-0.16, -0.55, 0.81), -10), "Head": ((-0.42, -0.3, 0.86), -30)},
                  legs((0.09, -0.65, -0.75), (0.0, 0.58, -0.81)),
                  arms((0.4, -0.36, -0.84), (0.05, -0.97, 0.06), upper_r=(-0.22, -0.42, -0.88), lower_r=(0.62, -0.76, -0.1)),
                  {"X_Tail_01": (-0.3, 0.9, 0.2), "X_Tail_02": (-0.45, 0.85, 0.25), "X_Tail_03": (-0.6, 0.75, 0.3)},
                  face(jaw=7, brow=-0.8, ears=0.2)),
}
poses.POSES.update({"pz_" + k: v for k, v in POSES.items()})


def apply_key(arm, key):
    poses.apply("pz_" + key, arm)
    root = poses.POSES["pz_" + key].get("__root__")
    return root[0][2] if root else 0.0


CLIPS = {
    "SS_Werewolf_Emote_CouriersCourtesy": {
        "loop": False,
        "keys": [(0, "idle_a"), (10, "cc_notice"), (22, "cc_reach"), (32, "cc_tip"), (40, "cc_tip"), (56, "cc_bow"), (66, "cc_bow2"),
                 (78, "cc_rise"), (88, "cc_offer"), (96, "cc_offer"), (106, "cc_nod"), (116, "idle_a")],
        "markers": [(10, "Notice"), (32, "TipCap"), (56, "Bow"), (88, "Offer"), (106, "Nod")],
        "interp": {10: "BACK", 56: "BACK"},
    },
    "SS_Werewolf_Ready_FinalDelivery": {
        "loop": True,
        "keys": [(0, "fd_a"), (15, "fd_b"), (30, "fd_d"), (45, "fd_c"), (60, "fd_a")],
        "markers": [(0, "Coiled"), (15, "ScanLeft"), (45, "ScanRight")],
    },
}

CFG = {
    "monster": "Werewolf",
    "lower": "werewolf",
    "arm": "SS_Werewolf_Default_Rig",
    "bodies": ["SS_Werewolf_Default_Body"],
    "apply_key": apply_key,
    "clips": CLIPS,
    "blend_name": "SS_Werewolf_Pass_Anim.blend",
    "pres_json": "SS_Werewolf_Pass_Clips.json",
    "docs_dir": os.path.join(spooky_rig.REPO, "docs", "art", "battle_pass", "clips", "werewolf"),
    "validation_name": "pass_validation.json",
    "cams": [((-4.5, -13.0, 5.6), (0, 0.2, 3.4), 50), ((-14.0, 0.0, 5.0), (0, 0.2, 3.4), 50)],
    "sheets": {
        "SS_Werewolf_Emote_CouriersCourtesy": [0, 10, 22, 32, 56, 66, 78, 88, 106],
        "SS_Werewolf_Ready_FinalDelivery": [0, 15, 30, 45],
    },
    "baseline_blend": os.path.join(spooky_rig.REPO, "art", "blender", "monsters", "werewolf", "default", "SS_Werewolf_Default_Anim.blend"),
    "baseline_clips": ["SS_Werewolf_Idle", "SS_Werewolf_Run", "SS_Werewolf_Pounce", "SS_Werewolf_Carry"],
    "tile": (320, 420),
}
ac.run(CFG)
