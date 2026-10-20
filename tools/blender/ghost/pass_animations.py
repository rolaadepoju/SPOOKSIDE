"""Ghost Midnight Mail pass clips: the emote Special Delivery and the result pose Signed, Sealed.

Background Blender only; the skin .blend is opened and NEVER saved (a NEW anim .blend is written):

  blender -b --factory-startup art/blender/monsters/ghost/default/SS_Ghost_Default.blend \
      --python tools/blender/ghost/pass_animations.py

Same rig, DSL, hover (ground snap OFF: the authored root dz is used as is) and face bones as presentation_animations.py.
Writes art/blender/monsters/ghost/anim/SS_Ghost_Pass_Anim.blend, the sampled JSON .../anim/export/SS_Ghost_Pass_Clips.json and
review sheets under docs/art/battle_pass/clips/ghost/. Joint limits as the rig contract (shoulder cone 110, elbow 120,
neck 45, waist 20); limbs are never stretched, the taffy body stretch is root rise + torso lean + the lagging tail chain.

  SS_Ghost_Emote_SpecialDelivery (once, 3.7 s, Action): squashes, stretches up, glides in with the letter, knocks twice with the long
      thief arm, thrusts the envelope forward with a grin, bobs, and winks.
  SS_Ghost_Pose_SignedSealed (loops as a hold, Action2): eyes shut in a contented smile, the sealed envelope hugged to the
      chest with the long arm, a slow hover bob and a lazy tail curl.
"""

import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "presentation"))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "witch"))
sys.path.insert(0, os.path.dirname(HERE))
import bpy  # noqa: E402,F401

import anim_common as ac  # noqa: E402
import build_ghost as bg  # noqa: E402
import ghost_rigfit as gr  # noqa: E402
import poses  # noqa: E402
import spooky_rig  # noqa: E402

poses.ORDER.extend(["X_Tail_01", "X_Tail_02", "X_Tail_03"])
merge = poses.merge

TUCK_LEGS = poses.legs((0.1, 0.25, -0.96), (0.05, 0.55, -0.83))
IDLE = gr.G_POSES["idle"]


def R(upper, lower, hand=None):
    d = {"RightUpperArm": upper, "RightLowerArm": lower}
    if hand:
        d["RightHand"] = hand
    return d


def L(upper, lower, hand=None):
    d = {"LeftUpperArm": upper, "LeftLowerArm": lower}
    if hand:
        d["LeftHand"] = hand
    return d


def pose(dz, tail, ut=(0, 0, 1), lt=None, arms=None, twist=0):
    p = merge(IDLE, TUCK_LEGS, {"__root__": ((0, 0, dz), 0), "UpperTorso": (ut, twist) if twist else ut, "__tail__": tail})
    if lt:
        p["LowerTorso"] = (lt, 0)
    if arms:
        p.update(arms)
    return p


BODY = {}
KEYS = {}


def key(name, body, face):
    BODY[name] = body
    KEYS[name] = (name, face)


bg.EXPR.update({
    "sly_r": dict(glance=0.07),
    "smug": dict(lid=(-0.05, -0.06), glance=0.04, mouth=0.05),
    "squint": dict(lid=(-0.12, -0.12), tilt=(-6, -6)),
    "wide": dict(lid=(0.14, 0.14), tilt=(-4, -4), mouth=0.04),
    "grin": dict(lid=(-0.09, -0.09), glance=0.05, tilt=(6, 6), mouth=0.22),
    "cheer": dict(lid=(-0.04, -0.04), tilt=(6, 6), mouth=0.24),
    "proud": dict(lid=(-0.05, -0.05), tilt=(4, 4), mouth=0.06),
    "shut_smile": dict(lid=(-0.55, -0.55), tilt=(7, 7), mouth=0.12),
    "wink": dict(lid=(-0.55, 0.04), glance=0.05, tilt=(8, 2), mouth=0.14),
    "sneak": dict(lid=(-0.08, -0.08), glance=-0.06, tilt=(-3, -3), mouth=0.08),
})
TAIL_IDLE_UP = [(0, 0), (-3, 0), (-4, 0)]
gr.G_POSES["idle_up"] = pose(0.12, TAIL_IDLE_UP, ut=(0, 0, 1))
KEYS["idle_up"] = ("idle_up", "sly_r")
BODY["idle_up"] = gr.G_POSES["idle_up"]

NUB = L((0.5, -0.4, -0.72), (0.3, -0.7, -0.4))

# ---- Emote: Special Delivery
key("sd_squash", pose(-0.12, [(16, 0), (22, 2), (28, 4)], ut=(0, -0.24, 0.97), lt=(0, -0.1, 0.99),
                      arms=merge(R((-0.3, -0.3, -0.9), (-0.1, -0.5, -0.85)), NUB)), "squint")
key("sd_glide", pose(0.6, [(-24, 0), (-34, 2), (-42, 4)], ut=(0, -0.3, 0.95), lt=(0, -0.14, 0.99),
                     arms=merge(R((-0.5, -0.5, -0.7), (-0.3, -0.8, -0.5), (-0.2, -0.8, -0.4)), L((0.55, -0.35, -0.75), (0.3, -0.65, -0.55)))), "sneak")
KNOCK_BACK = R((-0.6, -0.1, -0.25), (-0.5, 0.2, 0.2), (-0.3, 0.2, 0.3))
KNOCK_HIT = R((-0.45, -0.7, -0.05), (-0.3, -0.95, 0.0), ((-0.2, -0.95, 0.0), 0))
key("sd_knock_a", pose(0.5, [(-18, 0), (-26, 2), (-34, 4)], ut=(0, -0.1, 1), arms=merge(KNOCK_BACK, NUB)), "sneak")
key("sd_knock_b", pose(0.5, [(-12, 0), (-20, 2), (-26, 4)], ut=(0, -0.28, 0.96), lt=(0, -0.1, 1), arms=merge(KNOCK_HIT, NUB)), "wide")
DELIVER = R((-0.35, -0.85, -0.2), (-0.18, -0.97, 0.04), ((-0.1, -0.9, 0.2), 0))
key("sd_deliver", pose(0.56, [(8, 0), (16, -4), (22, -8)], ut=(0, -0.34, 0.94), lt=(0, -0.16, 0.99),
                       arms=merge(DELIVER, L((0.55, -0.45, -0.7), (0.25, -0.75, -0.6)))), "grin")
key("sd_deliver2", pose(0.62, [(10, 0), (18, -4), (24, -8)], ut=(0, -0.36, 0.93), lt=(0, -0.17, 0.99),
                        arms=merge(DELIVER, L((0.55, -0.45, -0.7), (0.25, -0.75, -0.6)))), "cheer")
key("sd_bounce", pose(0.92, [(-22, 4), (-30, 6), (-36, 8)], ut=(0, -0.2, 0.98), lt=(0, -0.08, 1),
                      arms=merge(R((-0.4, -0.8, 0.1), (-0.2, -0.97, 0.1), ((-0.1, -0.9, 0.3), 0)), L((0.7, -0.2, 0.2), (0.5, -0.2, 0.7)))), "cheer")
key("sd_wink", pose(0.24, [(-6, 10), (-10, 18), (-12, 24)], ut=(-0.06, -0.05, 1),
                    arms=merge(R((-0.5, -0.4, -0.7), (-0.15, -0.6, -0.78)), NUB)), "wink")

# ---- Result pose: Signed, Sealed (loops as a hold)
HUG_R = R((-0.5, -0.4, -0.75), (0.35, -0.8, 0.15), (0.35, -0.7, 0.0))
HUG_L = L((0.5, -0.4, -0.75), (0.28, -0.7, -0.25))
key("ss_a", pose(0.28, [(6, 0), (10, -4), (12, -6)], ut=(0, 0.1, 1.0), arms=merge(HUG_R, HUG_L)), "shut_smile")
key("ss_b", pose(0.42, [(-6, 6), (-10, 12), (-12, 16)], ut=(0, 0.16, 0.99), lt=(0, 0.06, 1), arms=merge(HUG_R, HUG_L)), "shut_smile")
key("ss_c", pose(0.34, [(14, -6), (24, -12), (30, -18)], ut=(0.03, 0.12, 0.99), arms=merge(HUG_R, HUG_L)), "shut_smile")

for _n, _b in BODY.items():
    gr.G_POSES[_n] = _b


def apply_key(arm, name):
    body, face = KEYS[name]
    gr.apply_pose(arm, body)
    bg.apply_face(arm, face)
    root = BODY[body].get("__root__")
    return root[0][2] if root else 0.0


CLIPS = {
    "SS_Ghost_Emote_SpecialDelivery": {
        "loop": False,
        "keys": [(0, "idle_up"), (8, "sd_squash"), (18, "sd_glide"), (26, "sd_knock_a"), (30, "sd_knock_b"), (34, "sd_knock_a"),
                 (38, "sd_knock_b"), (50, "sd_deliver"), (60, "sd_deliver2"), (70, "sd_bounce"), (80, "sd_deliver2"), (92, "sd_wink"),
                 (100, "sd_wink"), (110, "idle_up")],
        "markers": [(8, "Squash"), (30, "Knock"), (38, "Knock"), (50, "Deliver"), (70, "Bounce"), (92, "Wink")],
        "interp": {8: "BACK", 30: "EXPO", 38: "EXPO", 70: "BACK"},
    },
    "SS_Ghost_Pose_SignedSealed": {
        "loop": True,
        "keys": [(0, "ss_a"), (24, "ss_b"), (48, "ss_c"), (72, "ss_a")],
        "markers": [(0, "Hold"), (24, "Rise"), (48, "Curl")],
    },
}

CFG = {
    "monster": "Ghost",
    "lower": "ghost",
    "arm": "SS_Ghost_Default_Rig",
    "bodies": ["SS_Ghost_Default_Body"],
    "apply_key": apply_key,
    "ground_snap": False,
    "clips": CLIPS,
    "blend_name": "SS_Ghost_Pass_Anim.blend",
    "pres_json": "SS_Ghost_Pass_Clips.json",
    "docs_dir": os.path.join(spooky_rig.REPO, "docs", "art", "battle_pass", "clips", "ghost"),
    "validation_name": "pass_validation.json",
    "cams": [((7.0, -8.6, 5.6), (0, 0.4, 3.5), 40), ((-1.0, -11.5, 4.6), (0, 0.4, 3.6), 40)],
    "sheets": {
        "SS_Ghost_Emote_SpecialDelivery": [0, 8, 18, 26, 30, 50, 60, 70, 92],
        "SS_Ghost_Pose_SignedSealed": [0, 24, 48],
    },
    "baseline_blend": os.path.join(spooky_rig.REPO, "art", "blender", "monsters", "ghost", "default", "SS_Ghost_Default_Anim.blend"),
    "baseline_clips": ["SS_Ghost_Idle", "SS_Ghost_Run", "SS_Ghost_Carry", "SS_Ghost_Phase"],
    "tile": (320, 420),
}
ac.run(CFG)
