"""Witch Monster Mastery clips (ladder candles 2, 5, 6, 9): Emote, Pose, SocialIdle, Ready.

Background Blender only; the skin .blend is opened and NEVER saved (a NEW anim .blend is written):

  blender -b --factory-startup art/blender/monsters/witch/default/SS_Witch_Default.blend \
      --python tools/blender/witch/mastery_animations.py

Reuses the body / face / hand DSL of presentation_animations.py (imported). Joint limits as the rig contract (shoulder cone 110, elbow 120,
hip 40, knee 120, waist 20, neck 45); the hand goes up through the elbow. The casting hand carries a candle's flame (a cupped hand).

  SS_Witch_Mastery_Emote (once, 4.1 s): the hat tips back, the casting hand rises and cups a flame held high, she admires it with a
      proud smirk, sweeps it down in a flourish, then takes the brim in a deep hat-tip, the hat flops, and a wink.
  SS_Witch_Mastery_Pose (loop, 2.0 s): the regal hold: chest out, hat back, the flame hand raised, a slow sway and a hat settle.
  SS_Witch_Mastery_SocialIdle (loop, 3.4 s): the lobby idle: relaxed, a slow hat drift, a glance to each side.
  SS_Witch_Mastery_Ready (loop, 1.8 s): a crouched caster's stance, the hand cocking and re-setting, the hat bobbing with the beat.
"""

import importlib.util
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "mastery"))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "presentation"))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "werewolf"))
sys.path.insert(0, os.path.dirname(HERE))
import bpy  # noqa: E402,F401

import build_witch as bw  # noqa: E402
import mastery_common as mc  # noqa: E402
import witch_rigfit as rf  # noqa: E402

_spec = importlib.util.spec_from_file_location("witch_presentation_animations", os.path.join(HERE, "presentation_animations.py"))
pa = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(pa)
B, H, rarm, K = pa.B, pa.H, pa.rarm, pa.K
KNEES_SOFT, KNEES_BENT = pa.KNEES_SOFT, pa.KNEES_BENT

FLAME = rarm((-0.7, -0.35, -0.1), (-0.3, -0.35, 0.88), ((-0.2, -0.3, 0.93), 0))
FLAME_HI = rarm((-0.74, -0.3, 0.1), (-0.25, -0.3, 0.92), ((-0.15, -0.25, 0.96), 10))
FLAME_LOW = rarm((-0.62, -0.42, -0.4), (-0.3, -0.7, 0.55), ((-0.2, -0.6, 0.7), 0))
FLAME_ADMIRE = rarm((-0.6, -0.5, -0.3), (-0.2, -0.85, 0.45), ((-0.1, -0.8, 0.6), 0))

BODY = {
    "rise": B(FLAME_LOW, (0.0, 0.08, 1), 4, H(-6, -8, -12, 0, 0, 0), root=0.02),
    "flame": B(FLAME, (0.0, 0.12, 1), 8, H(-8, -10, -14, 2, 3, 4), root=0.04),
    "flame2": B(FLAME_HI, (0.0, 0.16, 0.99), 10, H(-9, -12, -17, 3, 4, 5), root=0.06),
    "admire": B(FLAME_ADMIRE, (0.0, -0.06, 1), -10, H(4, 2, -2, -3, -5, -7)),
    "sweep": B(rarm((-0.9, -0.2, -0.3), (-0.8, -0.35, -0.4), ((-0.6, -0.5, -0.6), -40)), (0.0, 0.02, 1), -14,
               H(-3, -5, -9, -4, -6, -9), root=-0.03),
    "p_a": B(FLAME, (0.0, 0.1, 1), 6, H(-5, -7, -10, 0, 0, 0)),
    "p_b": B(FLAME_HI, (0.0, 0.13, 0.995), 8, H(-7, -9, -13, 3, 4, 6), root=0.03),
    "p_c": B(FLAME, (0.0, 0.1, 1), 4, H(-4, -6, -9, -3, -4, -6)),
    "s_a": B(None, (0.0, -0.04, 1), 0, H(1, -1, -3, 0, 0, 0)),
    "s_b": B(rarm((-0.5, -0.3, -0.81), (-0.28, -0.78, -0.55), ((-0.15, -0.8, -0.55), 20)), (0.0, -0.06, 1), 10, H(2, 3, 5, 3, 5, 8)),
    "s_c": B(None, (0.0, 0.02, 1), -2, H(-2, -3, -5, 0, 0, 0)),
    "s_d": B(rarm((-0.5, -0.3, -0.81), (-0.28, -0.78, -0.55), ((-0.15, -0.8, -0.55), -20)), (0.0, -0.06, 1), -10, H(2, 3, 5, -3, -5, -8)),
    "r_a": B(rarm((-0.6, -0.28, -0.75), (-0.38, -0.88, 0.28), ((-0.3, -0.92, 0.25), -30)), (0.0, -0.2, 0.98), -10, H(8, 6, 5, -2, -4, -6),
             root=-0.18, lg=KNEES_BENT),
    "r_b": B(rarm((-0.62, -0.2, -0.6), (-0.3, -0.6, 0.7), ((-0.2, -0.7, 0.62), 0)), (0.0, -0.06, 1), 6, H(2, 0, -4, 3, 5, 7),
             root=-0.06, lg=KNEES_SOFT),
    "r_c": B(rarm((-0.6, -0.3, -0.74), (-0.4, -0.88, 0.25), ((-0.32, -0.92, 0.22), -34)), (0.0, -0.22, 0.97), -11, H(9, 7, 7, -3, -5, -8),
             root=-0.2, lg=KNEES_BENT),
}
# Mastered (hold): BOTH casting hands thrown up (the left mirrors the right), chest out, hat blown back; legs identical on every key
UP_R = rarm((-0.62, -0.25, 0.2), (-0.3, -0.25, 0.9), ((-0.18, -0.2, 0.95), 0))
UP_R_HI = rarm((-0.5, -0.28, 0.5), (-0.24, -0.25, 0.94), ((-0.12, -0.2, 0.97), 10))
UP_L = {"LeftUpperArm": (0.62, -0.25, 0.2), "LeftLowerArm": (0.3, -0.25, 0.9), "LeftHand": (0.18, -0.2, 0.95)}
UP_L_HI = {"LeftUpperArm": (0.5, -0.28, 0.5), "LeftLowerArm": (0.24, -0.25, 0.94), "LeftHand": (0.12, -0.2, 0.97)}
BODY["x_a"] = B(UP_R, (0.0, 0.2, 0.98), 0, H(-10, -13, -18, 2, 3, 4), root=0.0, lg=KNEES_SOFT, left=UP_L)
BODY["x_b"] = B(UP_R_HI, (0.0, 0.28, 0.96), 0, H(-13, -17, -22, 3, 4, 6), root=0.0, lg=KNEES_SOFT, left=UP_L_HI)
BODY["x_c"] = B(UP_R, (0.0, 0.22, 0.97), 5, H(-11, -14, -19, -3, -4, -5), root=0.0, lg=KNEES_SOFT, left=UP_L)
for _n, _d in BODY.items():
    rf.W_POSES["pz_wm_" + _n] = _d
_FH = {
    "rise": ("smirk", "cup"), "flame": ("proud", "cup"), "flame2": ("proud", "cup"), "admire": ("glad", "cup"),
    "sweep": ("victory", "splay"), "p_a": ("proud", "cup"), "p_b": ("glad", "cup"), "p_c": ("proud", "cup"),
    "s_a": ("idle", "open"), "s_b": ("smirk", "pinch"), "s_c": ("idle", "open"), "s_d": ("smirk", "pinch"),
    "x_a": ("proud", "splay"), "x_b": ("victory", "splay"), "x_c": ("glad", "splay"),
    "r_a": ("menace", "splay"), "r_b": ("casting", "cup"), "r_c": ("casting", "splay"),
}
MK = {"wm_" + k: ("wm_" + k, f, h) for k, (f, h) in _FH.items()}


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
    mc.clip(W, "Emote",
            [(0, "idle_a"), (10, "wm_rise"), (24, "wm_flame"), (36, "wm_flame2"), (48, "wm_flame2"), (58, "wm_admire"), (68, "wm_sweep"),
             (80, "em_grab"), (90, "em_bow"), (98, "em_flop"), (108, "em_wink"), (118, "em_settle"), (124, "idle_a")],
            [(10, "Rise"), (36, "Flame"), (58, "Admire"), (68, "Sweep"), (90, "HatTip"), (108, "Wink")], interp={10: "BACK", 68: "EXPO"}),
    mc.clip(W, "Pose", [(0, "wm_p_a"), (20, "wm_p_b"), (40, "wm_p_c"), (60, "wm_p_a")], [(0, "Hold"), (20, "Breathe")]),
    mc.clip(W, "SocialIdle", [(0, "wm_s_a"), (26, "wm_s_b"), (46, "wm_s_c"), (70, "wm_s_d"), (86, "wm_s_c"), (102, "wm_s_a")],
            [(26, "GlanceLeft"), (70, "GlanceRight")]),
    mc.clip(W, "Ready", [(0, "wm_r_a"), (14, "wm_r_b"), (27, "wm_r_c"), (40, "wm_r_b"), (54, "wm_r_a")], [(0, "Set"), (14, "Cock")]),
    mc.clip(W, "Mastered", [(0, "wm_x_a"), (20, "wm_x_b"), (40, "wm_x_c"), (60, "wm_x_a")], [(0, "Triumph"), (20, "Peak")]),
])

mc.run(W, apply_key, CLIPS, arm="SS_Witch_Default_Rig",
       cams=[((-4.4, -12.0, 5.6), (0, 0.4, 3.7), 50), ((-13.0, 0.0, 5.6), (0, 0.4, 3.7), 50)],
       baseline=["SS_Witch_Idle", "SS_Witch_Run", "SS_Witch_Carry", "SS_Witch_HexGust"])
