"""Werewolf presentation clips: Select, Ready, TopKeepers, Mastery (+ the Hub emote Moonward Howl).

Background Blender only; the skin .blend is opened and NEVER saved (a NEW anim .blend is written):

  blender -b --factory-startup art/blender/monsters/werewolf/default/SS_Werewolf_Default.blend \
      --python tools/blender/werewolf/presentation_animations.py

Writes art/blender/monsters/werewolf/anim/SS_Werewolf_Presentation_Anim.blend, the sampled JSON under
.../anim/export/ and review sheets under docs/art/werewolf/anim/. See tools/blender/presentation/anim_common.py.

Personality (art bible: a powerful predator with cartoony physicality; here RESTRAINED, not a roar):
the Hunchback Hunter holds back. Select straightens the hunch and tests the moon, then the head snaps back to a
hard stare (Ink Snap: slow build, fast snap). Ready is a committed predator crouch (the Pounce coil, calmer).
TopKeepers is a smug podium fist-pump alternating sides. Mastery is a slow ceremonial offering to the moon.
All poses use the same world-direction DSL as poses.py and stay inside the R15 joint limits (shoulder cone 110,
elbow 120, hip 40, knee 120, waist 20, neck 45); fists go up through the elbow, never the shoulder.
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
TAIL_HIGH = {"X_Tail_01": (0.0, 0.88, 0.4), "X_Tail_02": (0.05, 0.8, 0.55), "X_Tail_03": (0.1, 0.6, 0.78)}
TAIL_LOW = {"X_Tail_01": (0.0, 0.9, -0.4), "X_Tail_02": (0.0, 0.95, -0.3), "X_Tail_03": (0.0, 0.9, -0.1)}


def tail_sway(a, b):
    return {"X_Tail_01": (a, 0.85, 0.2), "X_Tail_02": (b, 0.85, 0.15), "X_Tail_03": (b * 1.4, 0.8, 0.2)}


POSES = {
    # idle bookends (the shipped idle_a, so every clip leaves from and returns to the Idle clip's first pose)
    "idle_a": merge(HUNCH, LOW_ARMS, TAIL_REST, face(jaw=3, brow=-0.3, ears=0.3)),
    # ---- Select: notice -> rise -> moonward look (held, breathing) -> hard stare snap -> settle
    "sel_notice": merge({"UpperTorso": (0.04, -0.1, 0.99), "Head": ((0.22, -0.2, 0.95), 8)},
                        arms((0.24, -0.1, -0.96), (0.1, -0.34, -0.93)), tail_sway(0.25, 0.4),
                        face(jaw=2, brow=0.5, ears=1.0)),
    "sel_rise": merge({"UpperTorso": (0, 0.0, 1.0), "Head": ((0.1, 0.18, 0.98), 4)},
                      arms((0.32, 0.0, -0.95), (0.22, -0.18, -0.95)), TAIL_UP, face(jaw=4, brow=0.3, ears=1.0)),
    "sel_moon": merge({"UpperTorso": (0, 0.12, 0.99), "Head": (0.02, 0.52, 0.85)},
                      arms((0.4, 0.08, -0.91), (0.34, -0.1, -0.93), hand_l=(0.3, -0.25, -0.92)), TAIL_HIGH,
                      face(jaw=10, brow=0.2, ears=1.0)),
    "sel_moon2": merge({"UpperTorso": (0, 0.15, 0.99), "Head": (-0.02, 0.56, 0.83)},
                       arms((0.43, 0.1, -0.9), (0.37, -0.08, -0.92), hand_l=(0.33, -0.22, -0.92)), TAIL_HIGH,
                       face(jaw=13, brow=0.3, ears=1.0)),
    "sel_stare": merge({"UpperTorso": (0, -0.4, 0.92), "Head": (0, -0.34, 0.94)},
                       arms((0.3, -0.3, -0.9), (0.2, -0.72, -0.66), hand_l=(0.15, -0.6, -0.78)), TAIL_LOW,
                       face(jaw=0, brow=-1.0, ears=-0.5)),
    "sel_settle": merge({"UpperTorso": (0, -0.25, 0.97), "Head": (0, -0.26, 0.96)},
                        arms((0.25, -0.18, -0.95), (0.12, -0.5, -0.86)), tail_sway(-0.2, -0.3),
                        face(jaw=3, brow=-0.6, ears=0.0)),
    # ---- Ready: a committed predator crouch. coil -> SET (held, trembling) -> rise
    "ready_coil": merge({"__root__": ((0, 0.0, -0.45), 0), "UpperTorso": (0, -0.5, 0.86), "Head": (0, -0.22, 0.975)},
                        legs((0.08, -0.62, -0.78), (0.0, 0.55, -0.83)), arms((0.3, 0.25, -0.92), (0.22, 0.1, -0.97)),
                        {"X_Tail_01": (0, 0.92, 0.2)}, face(jaw=6, brow=-0.8, ears=-0.4)),
    "ready_set": merge({"__root__": ((0, 0.0, -0.78), 0), "UpperTorso": (0, -0.62, 0.78), "Head": (0, -0.36, 0.93)},
                       legs((0.1, -0.7, -0.71), (0.0, 0.66, -0.75)),
                       arms((0.6, -0.5, -0.62), (0.44, -0.82, -0.36), hand_l=(0.4, -0.7, -0.6)),
                       {"X_Tail_01": (0, 0.95, 0.3), "X_Tail_02": (0, 0.9, 0.4)}, face(jaw=8, brow=-1.2, ears=-1.0)),
    "ready_set2": merge({"__root__": ((0, 0.0, -0.72), 0), "UpperTorso": (0, -0.6, 0.8), "Head": (0.02, -0.4, 0.92)},
                        legs((0.1, -0.68, -0.73), (0.0, 0.64, -0.77)),
                        arms((0.62, -0.46, -0.63), (0.46, -0.8, -0.38), hand_l=(0.42, -0.68, -0.6)),
                        {"X_Tail_01": (0, 0.95, 0.38), "X_Tail_02": (0, 0.9, 0.5)}, face(jaw=10, brow=-1.3, ears=-1.0)),
    "ready_rise": merge({"__root__": ((0, 0.0, -0.3), 0), "UpperTorso": (0, -0.38, 0.92), "Head": (0, -0.28, 0.96)},
                        legs((0.07, -0.4, -0.91), (0.0, 0.35, -0.94)), arms((0.3, -0.25, -0.92), (0.18, -0.55, -0.82)),
                        TAIL_LOW, face(jaw=4, brow=-0.8, ears=-0.2)),
    # ---- TopKeepers: smug podium fist-pump, alternating sides, a little knee bounce
    "top_a": merge({"UpperTorso": ((0.06, 0.0, 1.0), -5), "Head": ((-0.18, 0.1, 0.98), -10)},
                   arms((0.46, -0.84, 0.28), (0.18, -0.42, 0.89), upper_r=(-0.3, -0.25, -0.92), lower_r=(-0.2, -0.55, -0.81)),
                   tail_sway(0.5, 0.7), face(jaw=10, brow=-0.4, ears=1.0)),
    "top_dip_a": merge({"__root__": ((0, 0, -0.18), 0), "UpperTorso": (0, -0.12, 0.99), "Head": ((0.1, 0.05, 0.99), 6)},
                       legs((0.07, -0.3, -0.95), (0.0, 0.3, -0.95)),
                       arms((0.34, -0.5, -0.8), (0.2, -0.7, -0.68), upper_r=(-0.34, -0.5, -0.8), lower_r=(-0.2, -0.7, -0.68)),
                       tail_sway(-0.2, -0.3), face(jaw=14, brow=-0.2, ears=1.0)),
    "top_b": merge({"UpperTorso": ((-0.06, 0.0, 1.0), 5), "Head": ((0.18, 0.1, 0.98), 10)},
                   arms((0.3, -0.25, -0.92), (0.2, -0.55, -0.81), upper_r=(-0.46, -0.84, 0.28), lower_r=(-0.18, -0.42, 0.89)),
                   tail_sway(-0.5, -0.7), face(jaw=10, brow=-0.4, ears=1.0)),
    "top_dip_b": merge({"__root__": ((0, 0, -0.18), 0), "UpperTorso": (0, -0.12, 0.99), "Head": ((-0.1, 0.05, 0.99), -6)},
                       legs((0.07, -0.3, -0.95), (0.0, 0.3, -0.95)),
                       arms((0.34, -0.5, -0.8), (0.2, -0.7, -0.68), upper_r=(-0.34, -0.5, -0.8), lower_r=(-0.2, -0.7, -0.68)),
                       tail_sway(0.2, 0.3), face(jaw=14, brow=-0.2, ears=1.0)),
    # ---- Mastery: slow ceremonial offering. chest out, arms open, lift to the moon, a reverent bow, back
    "mast_proud": merge({"UpperTorso": (0, 0.05, 1.0), "Head": (0, -0.05, 1.0)},
                        arms((0.36, -0.04, -0.93), (0.28, -0.2, -0.94)), TAIL_UP, face(jaw=3, brow=0.0, ears=0.6)),
    "mast_open": merge({"UpperTorso": (0, 0.1, 0.99), "Head": (0, 0.15, 0.99)},
                       arms((0.9, 0.0, -0.4), (0.97, -0.1, -0.2)), TAIL_UP, face(jaw=5, brow=0.3, ears=0.9)),
    "mast_lift": merge({"UpperTorso": (0, 0.16, 0.98), "Head": (0, 0.42, 0.9)},
                       arms((0.92, 0.0, 0.34), (0.55, -0.05, 0.84), hand_l=(0.4, -0.1, 0.9)), TAIL_HIGH,
                       face(jaw=7, brow=0.5, ears=1.0)),
    "mast_lift2": merge({"UpperTorso": (0, 0.18, 0.98), "Head": (0, 0.46, 0.89)},
                        arms((0.93, 0.0, 0.3), (0.5, -0.08, 0.86), hand_l=(0.36, -0.12, 0.92)), TAIL_HIGH,
                        face(jaw=8, brow=0.6, ears=1.0)),
    "mast_bow": merge({"__root__": ((0, 0, -0.12), 0), "UpperTorso": (0, -0.36, 0.93), "Head": (0, -0.4, 0.92)},
                      legs((0.05, -0.2, -0.98), (0.0, 0.2, -0.98)),
                      arms((0.55, -0.45, -0.7), (0.25, -0.8, -0.55), upper_r=(-0.55, -0.45, -0.7), lower_r=(-0.25, -0.8, -0.55)),
                      TAIL_LOW, face(jaw=0, brow=0.1, ears=-0.2)),
    # ---- Emote: Moonward Howl (restrained): gather -> rise -> howl (held, jaw working) -> long fade -> settle
    "howl_gather": merge({"__root__": ((0, 0.05, -0.2), 0), "UpperTorso": (0, -0.3, 0.95), "Head": (0, -0.25, 0.97)},
                         legs((0.06, -0.3, -0.95), (0.0, 0.3, -0.95)), arms((0.3, 0.1, -0.95), (0.18, -0.3, -0.93)),
                         TAIL_LOW, face(jaw=2, brow=0.2, ears=0.3)),
    "howl_rise": merge({"UpperTorso": (0, 0.05, 1.0), "Head": (0, 0.2, 0.98)},
                       arms((0.42, 0.12, -0.9), (0.3, -0.05, -0.95)), TAIL_UP, face(jaw=6, brow=0.4, ears=1.0)),
    "howl_a": merge({"UpperTorso": (0, 0.2, 0.98), "Head": (0, 0.6, 0.8)},
                    arms((0.5, 0.2, -0.84), (0.42, 0.05, -0.9), hand_l=(0.35, -0.1, -0.93)), TAIL_HIGH,
                    face(jaw=32, brow=0.4, ears=1.0)),
    "howl_b": merge({"UpperTorso": (0, 0.24, 0.97), "Head": (0.02, 0.64, 0.77)},
                    arms((0.54, 0.22, -0.81), (0.46, 0.08, -0.88), hand_l=(0.38, -0.08, -0.92)), TAIL_HIGH,
                    face(jaw=36, brow=0.5, ears=1.0)),
    "howl_c": merge({"UpperTorso": (0, 0.2, 0.98), "Head": (0, 0.58, 0.81)},
                    arms((0.5, 0.18, -0.84), (0.42, 0.02, -0.9), hand_l=(0.35, -0.12, -0.93)), TAIL_HIGH,
                    face(jaw=22, brow=0.3, ears=1.0)),
    "howl_end": merge({"UpperTorso": (0, 0.05, 1.0), "Head": (0, 0.25, 0.97)},
                      arms((0.38, 0.05, -0.92), (0.28, -0.12, -0.95)), TAIL_UP, face(jaw=5, brow=0.2, ears=0.8)),
    "howl_nod": merge({"UpperTorso": (0, -0.22, 0.97), "Head": (0, -0.3, 0.95)},
                      arms((0.26, -0.1, -0.96), (0.12, -0.4, -0.91)), tail_sway(0.3, 0.45), face(jaw=1, brow=-0.5, ears=0.2)),
}
poses.POSES.update(POSES)


def apply_key(arm, key):
    poses.apply(key, arm)
    root = poses.POSES[key].get("__root__")
    return root[0][2] if root else 0.0


CLIPS = {
    "SS_Werewolf_Select": {
        "loop": True,
        "keys": [(0, "idle_a"), (10, "sel_notice"), (21, "sel_rise"), (29, "sel_moon"), (37, "sel_moon2"), (43, "sel_moon"),
                 (47, "sel_stare"), (52, "sel_stare"), (62, "sel_settle"), (72, "idle_a")],
        "markers": [(10, "Notice"), (29, "MoonLook"), (47, "Stare")],
        "interp": {47: "BACK"},
    },
    "SS_Werewolf_Ready": {
        "loop": False,
        "keys": [(0, "idle_a"), (5, "ready_coil"), (9, "ready_set"), (18, "ready_set2"), (26, "ready_set"), (33, "ready_rise"),
                 (42, "idle_a")],
        "markers": [(5, "Coil"), (9, "Set"), (33, "Release")],
        "interp": {9: "BACK"},
    },
    "SS_Werewolf_TopKeepers": {
        "loop": True,
        "keys": [(0, "top_a"), (10, "top_dip_a"), (20, "top_b"), (30, "top_dip_b"), (40, "top_a")],
        "markers": [(0, "Pump"), (20, "Pump")],
        "interp": {0: "BACK", 20: "BACK"},
    },
    "SS_Werewolf_Mastery": {
        "loop": True,
        "keys": [(0, "mast_proud"), (18, "mast_open"), (36, "mast_lift"), (54, "mast_lift2"), (66, "mast_bow"), (84, "mast_proud")],
        "markers": [(18, "Open"), (36, "Offering"), (66, "Bow")],
    },
}
EMOTES = {
    "SS_Werewolf_Emote_MoonwardHowl": {
        "loop": False,
        "keys": [(0, "idle_a"), (10, "howl_gather"), (24, "howl_rise"), (34, "howl_a"), (44, "howl_b"), (54, "howl_a"), (62, "howl_b"),
                 (72, "howl_c"), (80, "howl_end"), (92, "howl_nod"), (102, "idle_a")],
        "markers": [(34, "HowlStart"), (72, "HowlFade"), (92, "Nod")],
    },
}

CFG = {
    "monster": "Werewolf",
    "lower": "werewolf",
    "arm": "SS_Werewolf_Default_Rig",
    "bodies": ["SS_Werewolf_Default_Body"],
    "apply_key": apply_key,
    "clips": CLIPS,
    "emotes": EMOTES,
    "cams": [((-4.5, -13.0, 5.6), (0, 0.2, 3.4), 50), ((-14.0, 0.0, 5.0), (0, 0.2, 3.4), 50)],
    "sheets": {
        "SS_Werewolf_Select": [0, 10, 21, 33, 47, 62],
        "SS_Werewolf_Ready": [0, 5, 9, 18, 33, 42],
        "SS_Werewolf_TopKeepers": [0, 10, 20, 30],
        "SS_Werewolf_Mastery": [0, 18, 36, 54, 66, 84],
        "SS_Werewolf_Emote_MoonwardHowl": [0, 10, 24, 34, 44, 72, 92],
    },
    "baseline_blend": os.path.join(spooky_rig.REPO, "art", "blender", "monsters", "werewolf", "default", "SS_Werewolf_Default_Anim.blend"),
    "baseline_clips": ["SS_Werewolf_Idle", "SS_Werewolf_Run", "SS_Werewolf_Pounce", "SS_Werewolf_Carry"],
}

CFG["tile"] = (240, 320)
ac.run(CFG)
