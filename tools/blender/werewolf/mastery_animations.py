"""Werewolf Monster Mastery clips (ladder candles 2, 5, 6, 9): Emote, Pose, SocialIdle, Ready.

Background Blender only; the skin .blend is opened and NEVER saved (a NEW anim .blend is written):

  blender -b --factory-startup art/blender/monsters/werewolf/default/SS_Werewolf_Default.blend \
      --python tools/blender/werewolf/mastery_animations.py

Same rig, DSL and joint limits as pass_animations.py (shoulder cone 110, elbow 120, hip 40, knee 120, waist 20, neck 45).
The Mastery feel for the courier wolf: pride that was earned, never boastful. A raised fist stands in for the candle flame.

  SS_Werewolf_Mastery_Emote (once, 4.0 s): coils low, rises with the chest out, raises one fist high like a held flame, ears up, then
      thumps the fist twice over the heart and finishes with a respectful nod.
  SS_Werewolf_Mastery_Pose (loop, 2.0 s): the stance of a veteran: feet planted, fist raised with the flame, the other fist on the hip,
      slow chest heave and a lazy tail.
  SS_Werewolf_Mastery_SocialIdle (loop, 3.2 s): relaxed lobby idle: breathing hunch, a slow look to each side, an ear flick, the tail swaying.
  SS_Werewolf_Mastery_Ready (loop, 1.8 s): coiled and bouncing on the balls of the feet, fists up, head snapping toward the door.
  SS_Werewolf_Mastery_Mastered (loop, 2.0 s): candle 10, the MASTERED pose: both fists thrown up in a wide V, chest arched, head thrown
      back in a victory howl, the tail straight up; the legs are planted identically on every key.
"""

import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "mastery"))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "presentation"))
sys.path.insert(0, os.path.dirname(HERE))
import bpy  # noqa: E402,F401

import mastery_common as mc  # noqa: E402
import poses  # noqa: E402

arms, legs, merge, face = poses.arms, poses.legs, poses.merge, poses.face

HUNCH = {"UpperTorso": (0, -0.18, 0.98), "Head": (0, -0.22, 0.975)}
LOW_ARMS = arms((0.22, -0.12, -0.97), (0.08, -0.38, -0.92))
TAIL_REST = {"X_Tail_01": (0.15, 0.85, -0.5), "X_Tail_02": (0.25, 0.9, -0.35)}
TAIL_UP = {"X_Tail_01": (0.0, 0.9, 0.25), "X_Tail_02": (0.0, 0.9, 0.3), "X_Tail_03": (0.0, 0.75, 0.55)}
TAIL_LOW = {"X_Tail_01": (0.0, 0.9, -0.4), "X_Tail_02": (0.0, 0.95, -0.3), "X_Tail_03": (0.0, 0.9, -0.1)}


def tail_sway(a, b):
    return {"X_Tail_01": (a, 0.85, 0.2), "X_Tail_02": (b, 0.85, 0.15), "X_Tail_03": (b * 1.4, 0.8, 0.2)}


# the flame fist: right arm straight up, the forearm following
FLAME_R = dict(upper_r=(-0.42, -0.1, 0.9), lower_r=(-0.22, -0.08, 0.97))
FLAME_R_HI = dict(upper_r=(-0.36, -0.12, 0.93), lower_r=(-0.16, -0.06, 0.99))
# fist over the heart: upper arm down, forearm crossing the chest
HEART_R = dict(upper_r=(-0.3, -0.3, -0.9), lower_r=(0.55, -0.7, 0.45))
HEART_R_IN = dict(upper_r=(-0.28, -0.34, -0.9), lower_r=(0.6, -0.68, 0.4))
# fist on the hip
HIP_L = dict(upper_l=(0.45, 0.2, -0.87), lower_l=(-0.15, 0.2, -0.97))

POSES = {
    "idle_a": merge(HUNCH, LOW_ARMS, TAIL_REST, face(jaw=3, brow=-0.3, ears=0.3)),
    # ---- Emote
    "m_gather": merge({"__root__": ((0, 0.05, -0.34), 0), "UpperTorso": (0, -0.4, 0.92), "Head": (0, -0.3, 0.95)},
                      legs((0.08, -0.5, -0.86), (0.0, 0.5, -0.87)), arms((0.3, -0.25, -0.92), (0.1, -0.7, -0.7)),
                      TAIL_LOW, face(jaw=2, brow=-0.5, ears=-0.2)),
    "m_rise": merge({"__root__": ((0, 0.0, -0.04), 0), "UpperTorso": (0, 0.12, 0.99), "Head": (0, 0.05, 1.0)},
                    legs((0.06, -0.16, -0.98), (0.0, 0.16, -0.98)), arms((0.34, -0.1, -0.94), (0.14, -0.3, -0.94)),
                    TAIL_UP, face(jaw=4, brow=0.5, ears=1.0)),
    "m_flame": merge({"__root__": ((0, 0.0, 0.0), 0), "UpperTorso": ((0.04, 0.18, 0.98), 8), "Head": ((0.0, 0.34, 0.94), 0)},
                     legs((0.07, -0.12, -0.99), (0.0, 0.12, -0.99)),
                     arms((0.34, -0.1, -0.94), (0.14, -0.3, -0.94), **FLAME_R), TAIL_UP, face(jaw=8, brow=0.8, ears=1.0)),
    "m_flame2": merge({"__root__": ((0, 0.0, 0.03), 0), "UpperTorso": ((0.05, 0.22, 0.97), 6), "Head": ((0.0, 0.4, 0.92), 0)},
                      legs((0.07, -0.12, -0.99), (0.0, 0.12, -0.99)),
                      arms((0.34, -0.1, -0.94), (0.14, -0.3, -0.94), **FLAME_R_HI), tail_sway(0.25, 0.4), face(jaw=10, brow=0.9, ears=1.0)),
    "m_thump": merge({"__root__": ((0, 0.0, -0.06), 0), "UpperTorso": (0, -0.1, 0.99), "Head": (0, -0.2, 0.97)},
                     legs((0.07, -0.2, -0.97), (0.0, 0.2, -0.97)),
                     arms((0.34, -0.1, -0.94), (0.14, -0.3, -0.94), **HEART_R), TAIL_UP, face(jaw=3, brow=0.2, ears=0.6)),
    "m_thump2": merge({"__root__": ((0, 0.0, -0.1), 0), "UpperTorso": (0, -0.2, 0.98), "Head": (0, -0.3, 0.95)},
                      legs((0.07, -0.24, -0.96), (0.0, 0.24, -0.96)),
                      arms((0.34, -0.1, -0.94), (0.14, -0.3, -0.94), **HEART_R_IN), TAIL_UP, face(jaw=2, brow=0.0, ears=0.5)),
    "m_nod": merge({"UpperTorso": (0, -0.16, 0.99), "Head": (0, -0.4, 0.92)}, LOW_ARMS, tail_sway(0.2, 0.3),
                   face(jaw=3, brow=0.0, ears=0.4)),
    # ---- Pose (hold): veteran stance, flame fist up, other fist on the hip
    "p_a": merge({"__root__": ((0, 0.0, -0.1), 0), "UpperTorso": ((0.03, 0.1, 0.99), 6), "Head": (0.0, 0.2, 0.98)},
                 legs((0.14, -0.1, -0.98), (0.0, 0.1, -0.99), ), arms(HIP_L["upper_l"], HIP_L["lower_l"], **FLAME_R),
                 tail_sway(0.1, 0.2), face(jaw=4, brow=0.6, ears=1.0)),
    "p_b": merge({"__root__": ((0, 0.0, -0.06), 0), "UpperTorso": ((0.03, 0.16, 0.98), 6), "Head": (0.0, 0.28, 0.96)},
                 legs((0.14, -0.1, -0.98), (0.0, 0.1, -0.99)), arms(HIP_L["upper_l"], HIP_L["lower_l"], **FLAME_R_HI),
                 tail_sway(0.3, 0.45), face(jaw=5, brow=0.8, ears=1.0)),
    "p_c": merge({"__root__": ((0, 0.0, -0.09), 0), "UpperTorso": ((-0.03, 0.12, 0.99), 4), "Head": ((-0.08, 0.22, 0.97), 0)},
                 legs((0.14, -0.1, -0.98), (0.0, 0.1, -0.99)), arms(HIP_L["upper_l"], HIP_L["lower_l"], **FLAME_R),
                 tail_sway(-0.2, -0.3), face(jaw=4, brow=0.6, ears=0.9)),
    # ---- Mastered (hold): both fists thrown up in a wide V, chest arched, head back in a victory howl, tail straight up. Legs identical on
    # every key (planted, no sliding); only the torso, arms, head and tail breathe.
    "x_a": merge({"__root__": ((0, 0.0, 0.0), 0), "UpperTorso": ((0.0, 0.3, 0.95), 0), "Head": ((0.0, 0.5, 0.86), 0)},
                 legs((0.2, -0.08, -0.98), (0.0, 0.08, -0.99)),
                 arms((0.5, -0.05, 0.86), (0.3, -0.05, 0.95)), TAIL_UP, face(jaw=14, brow=0.9, ears=1.0)),
    "x_b": merge({"__root__": ((0, 0.0, 0.0), 0), "UpperTorso": ((0.0, 0.42, 0.9), 0), "Head": ((0.0, 0.62, 0.78), 0)},
                 legs((0.2, -0.08, -0.98), (0.0, 0.08, -0.99)),
                 arms((0.4, -0.1, 0.91), (0.2, -0.08, 0.98)), tail_sway(0.1, 0.2), face(jaw=18, brow=1.0, ears=1.0)),
    "x_c": merge({"__root__": ((0, 0.0, 0.0), 0), "UpperTorso": ((0.04, 0.34, 0.94), 6), "Head": ((0.05, 0.54, 0.84), 8)},
                 legs((0.2, -0.08, -0.98), (0.0, 0.08, -0.99)),
                 arms((0.46, -0.06, 0.88), (0.26, -0.06, 0.96)), tail_sway(-0.2, -0.3), face(jaw=16, brow=0.95, ears=1.0)),
    # ---- Social idle (loop): breathing hunch, a look each way, ear flick
    "s_a": merge(HUNCH, LOW_ARMS, TAIL_REST, face(jaw=3, brow=-0.3, ears=0.3)),
    "s_b": merge({"UpperTorso": (0, -0.12, 0.99), "Head": ((0.3, -0.16, 0.94), 12)}, arms((0.24, -0.1, -0.97), (0.1, -0.34, -0.93)),
                 tail_sway(0.25, 0.4), face(jaw=3, brow=0.1, ears=0.7)),
    "s_c": merge({"UpperTorso": (0, -0.2, 0.98), "Head": ((0.0, -0.3, 0.95), 0)}, arms((0.2, -0.14, -0.97), (0.06, -0.4, -0.91)),
                 {"X_Tail_01": (0.1, 0.85, -0.45), "X_Tail_02": (0.15, 0.9, -0.3)}, face(jaw=3, brow=-0.1, ears=-0.2)),
    "s_d": merge({"UpperTorso": (0, -0.12, 0.99), "Head": ((-0.3, -0.16, 0.94), -12)}, arms((0.24, -0.1, -0.97), (0.1, -0.34, -0.93)),
                 tail_sway(-0.25, -0.4), face(jaw=3, brow=0.1, ears=0.8)),
    # ---- Ready (loop): coiled courier's bounce, fists up, head snapping to the door
    "r_a": merge({"__root__": ((0, 0.0, -0.5), 0), "UpperTorso": (0, -0.46, 0.89), "Head": ((0.0, -0.34, 0.94), 0)},
                 legs((0.09, -0.6, -0.8), (0.0, 0.55, -0.83)),
                 arms((0.34, -0.3, -0.89), (0.05, -0.85, 0.52)), {"X_Tail_01": (0.1, 0.92, 0.1), "X_Tail_02": (0.15, 0.9, 0.2)},
                 face(jaw=5, brow=-0.5, ears=0.4)),
    "r_b": merge({"__root__": ((0, 0.0, -0.3), 0), "UpperTorso": (0, -0.34, 0.94), "Head": ((0.3, -0.26, 0.92), 18)},
                 legs((0.08, -0.4, -0.9), (0.0, 0.4, -0.92)),
                 arms((0.34, -0.3, -0.89), (0.05, -0.9, 0.42)), {"X_Tail_01": (0.3, 0.88, 0.3), "X_Tail_02": (0.4, 0.85, 0.35)},
                 face(jaw=8, brow=-0.8, ears=0.1)),
    "r_c": merge({"__root__": ((0, 0.0, -0.46), 0), "UpperTorso": ((-0.1, -0.42, 0.9), -6), "Head": ((-0.2, -0.3, 0.93), -14)},
                 legs((0.09, -0.56, -0.82), (0.0, 0.5, -0.86)),
                 arms((0.34, -0.3, -0.89), (0.05, -0.85, 0.5)), {"X_Tail_01": (-0.3, 0.88, 0.2), "X_Tail_02": (-0.4, 0.85, 0.25)},
                 face(jaw=6, brow=-0.6, ears=0.3)),
}
poses.POSES.update({"pz_" + k: v for k, v in POSES.items()})


def apply_key(arm, key):
    poses.apply("pz_" + key, arm)
    root = poses.POSES["pz_" + key].get("__root__")
    return root[0][2] if root else 0.0


W = "Werewolf"
CLIPS = dict([
    mc.clip(W, "Emote",
            [(0, "idle_a"), (10, "m_gather"), (22, "m_rise"), (34, "m_flame"), (46, "m_flame2"), (56, "m_flame"), (68, "m_thump"),
             (74, "m_thump2"), (82, "m_thump"), (88, "m_thump2"), (104, "m_nod"), (120, "idle_a")],
            [(10, "Gather"), (34, "Flame"), (68, "Thump"), (82, "Thump"), (104, "Nod")], interp={10: "BACK", 68: "EXPO", 82: "EXPO"}),
    mc.clip(W, "Pose", [(0, "p_a"), (20, "p_b"), (40, "p_c"), (60, "p_a")], [(0, "Hold"), (20, "Breathe")]),
    mc.clip(W, "SocialIdle", [(0, "s_a"), (22, "s_b"), (40, "s_a"), (58, "s_c"), (72, "s_d"), (96, "s_a")],
            [(22, "LookLeft"), (72, "LookRight")]),
    mc.clip(W, "Ready", [(0, "r_a"), (14, "r_b"), (27, "r_a"), (40, "r_c"), (54, "r_a")], [(0, "Coil"), (14, "Snap")]),
    mc.clip(W, "Mastered", [(0, "x_a"), (20, "x_b"), (40, "x_c"), (60, "x_a")], [(0, "Howl"), (20, "Peak")]),
])

mc.run(W, apply_key, CLIPS, arm="SS_Werewolf_Default_Rig",
       baseline=["SS_Werewolf_Idle", "SS_Werewolf_Run", "SS_Werewolf_Pounce", "SS_Werewolf_Carry"])
