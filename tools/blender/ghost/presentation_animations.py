"""Ghost presentation clips: Select, Ready, TopKeepers, Mastery (+ the Hub emote Almost-Scary Bow).

Background Blender only; the skin .blend is opened and NEVER saved (a NEW anim .blend is written):

  blender -b --factory-startup art/blender/monsters/ghost/default/SS_Ghost_Default.blend \
      --python tools/blender/ghost/presentation_animations.py

Writes art/blender/monsters/ghost/anim/SS_Ghost_Presentation_Anim.blend, the sampled JSON under .../anim/export/
and review sheets under docs/art/ghost/anim/. See tools/blender/presentation/anim_common.py.

Personality (Taffy Phantom, a cute thief): stretchy taffy motion, smooth acceleration then spectral snaps. The
Ghost is legless and hovers, so the body "stretches" through the root rise (authored dz, the ground snap is OFF),
torso lean and a lagging tail chain; limbs are never stretched. The hidden legs stay tucked as in
ghost_animations.py. Poses use the world-direction DSL of poses.py (via ghost_rigfit.apply_pose) and stay inside
the R15 joint limits (shoulder cone 110, elbow 120, neck 45, waist 20). Faces use build_ghost.apply_face
(lid / glance / tilt / mouth), so the eyes and grin are bone motion, not new geometry.
"""

import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "presentation"))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "witch"))
sys.path.insert(0, os.path.dirname(HERE))
import bpy  # noqa: E402

import anim_common as ac  # noqa: E402
import build_ghost as bg  # noqa: E402
import ghost_rigfit as gr  # noqa: E402
import poses  # noqa: E402
import spooky_rig  # noqa: E402

poses.ORDER.extend(["X_Tail_01", "X_Tail_02", "X_Tail_03"])
merge = poses.merge

TUCK_LEGS = poses.legs((0.1, 0.25, -0.96), (0.05, 0.55, -0.83))
IDLE = gr.G_POSES["idle"]
THIEF_IDLE = {"RightUpperArm": (-0.45, -0.25, -0.86), "RightLowerArm": (-0.15, -0.6, -0.79), "RightHand": (0.2, -0.75, -0.6)}
NUB_IDLE = {"LeftUpperArm": (0.55, -0.35, -0.75), "LeftLowerArm": (0.2, -0.7, -0.68)}
IDLE_ARMS = merge(THIEF_IDLE, NUB_IDLE)


def R(upper, lower, hand=None):
    """Right (long thief) arm only."""
    d = {"RightUpperArm": upper, "RightLowerArm": lower}
    if hand:
        d["RightHand"] = hand
    return d


def L(upper, lower, hand=None):
    """Left (nub) arm only."""
    d = {"LeftUpperArm": upper, "LeftLowerArm": lower}
    if hand:
        d["LeftHand"] = hand
    return d


def pose(dz, tail, ut=(0, 0, 1), lt=None, arms=None, twist=0):
    """Body pose: idle base + tucked legs + root hover offset + torso + tail chain."""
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


# ---- faces (lid studs +open/-squint per eye (L,R); glance studs; tilt degrees (-: angry, +: happy); mouth studs) ----
bg.EXPR.update({
    "sly_l": dict(glance=-0.07), "sly_r": dict(glance=0.07),
    "smug": dict(lid=(-0.05, -0.06), glance=0.04, mouth=0.05),
    "squint": dict(lid=(-0.12, -0.12), tilt=(-6, -6)),
    "wide": dict(lid=(0.14, 0.14), tilt=(-4, -4), mouth=0.04),
    "wide_glance_l": dict(lid=(0.12, 0.12), glance=-0.09, tilt=(-3, -3), mouth=0.06),
    "grin": dict(lid=(-0.09, -0.09), glance=0.05, tilt=(6, 6), mouth=0.22),
    "grin_l": dict(lid=(-0.09, -0.09), glance=-0.08, tilt=(6, 6), mouth=0.2),
    "resolve": dict(lid=(0.06, 0.06), tilt=(-9, -9), mouth=0.0),
    "cheer": dict(lid=(-0.04, -0.04), tilt=(6, 6), mouth=0.24),
    "giddy": dict(lid=(-0.1, -0.1), glance=0.03, tilt=(7, 7), mouth=0.28),
    "proud": dict(lid=(-0.05, -0.05), tilt=(4, 4), mouth=0.06),
    "shut": dict(lid=(-0.55, -0.55), tilt=(5, 5), mouth=0.04),
    "shut_smile": dict(lid=(-0.55, -0.55), tilt=(7, 7), mouth=0.12),
    "narrow": dict(lid=(-0.2, -0.2), tilt=(-11, -11)),
    "boo": dict(lid=(0.2, 0.2), tilt=(-8, -8), mouth=0.34),
    "giggle": dict(lid=(-0.14, -0.14), tilt=(8, 8), mouth=0.2),
    "wink": dict(lid=(-0.55, 0.04), glance=0.05, tilt=(8, 2), mouth=0.14),
})

TAIL_IDLE_UP = [(0, 0), (-3, 0), (-4, 0)]
CHEEK_R = R((-0.85, -0.2, 0.48), (-0.35, -0.35, 0.87), ((0.15, -0.3, 0.94), -60))

# idle bookend: the Ghost's idle_up key (exactly the shipped Idle clip's first pose)
gr.G_POSES["idle_up"] = pose(0.12, TAIL_IDLE_UP, ut=(0, 0, 1))
KEYS["idle_up"] = ("idle_up", "sly_r")
BODY["idle_up"] = gr.G_POSES["idle_up"]

# ---------------------------------------------------------------------------------------------------------- Select
# squash anticipation -> taffy rise with a whipping tail -> sly glance left, glance right -> spectral snap to a
# smug forward grin with the thief hand offered -> settle
key("sel_squash", pose(-0.1, [(14, 2), (20, 4), (26, 6)], ut=(0, -0.2, 0.98), lt=(0, -0.1, 0.99),
                       arms=merge(R((-0.3, -0.3, -0.9), (-0.1, -0.5, -0.85)), L((0.3, -0.3, -0.9), (0.1, -0.5, -0.85)))), "squint")
key("sel_rise", pose(0.52, [(-20, 0), (-26, 3), (-32, 6)], ut=(0, 0.05, 1),
                     arms=merge(R((-0.8, -0.1, -0.4), (-0.6, -0.2, -0.3)), L((0.8, -0.1, -0.4), (0.6, -0.2, -0.3)))), "wide")
key("sel_over", pose(0.66, [(-28, -4), (-34, -6), (-40, -8)], ut=(0, 0.12, 0.99), lt=(0, 0.05, 1),
                     arms=merge(R((-0.85, -0.05, -0.2), (-0.6, -0.1, 0.0)), L((0.85, -0.05, -0.2), (0.6, -0.1, 0.0)))), "wide_glance_l")
key("sel_glance_l", pose(0.34, [(-10, -6), (-16, -10), (-20, -14)], ut=(0.06, 0.02, 1),
                         arms=merge(CHEEK_R, L((0.6, -0.3, -0.7), (0.2, -0.65, -0.7)))),
    "grin_l")
key("sel_glance_r", pose(0.4, [(-6, 8), (-10, 14), (-14, 20)], ut=(-0.07, 0.0, 1),
                         arms=merge(CHEEK_R, L((0.6, -0.3, -0.7), (0.2, -0.65, -0.7)))),
    "grin")
key("sel_grin", pose(0.3, [(8, 0), (14, -4), (20, -8)], ut=(0, -0.2, 0.98), lt=(0, -0.08, 1),
                     arms=merge(R((-0.75, -0.3, -0.58), (-0.55, -0.55, -0.62)), L((0.55, -0.5, -0.65), (0.2, -0.75, -0.6)))),
    "cheer")
key("sel_settle", pose(0.2, [(-8, 4), (-12, 8), (-14, 10)], ut=(0, -0.04, 1)), "smug")

# ---------------------------------------------------------------------------------------------------------- Ready
# squash anticipation -> stretch up and lean in, eyes wide and determined -> hold (a tremor) -> release to idle
key("rdy_squash", pose(-0.2, [(20, 0), (28, 2), (36, 4)], ut=(0, -0.3, 0.95), lt=(0, -0.14, 0.99),
                       arms=merge(R((-0.25, -0.3, -0.92), (-0.1, -0.5, -0.86)), L((0.25, -0.3, -0.92), (0.1, -0.5, -0.86)))), "squint")
key("rdy_set", pose(0.62, [(-26, 0), (-36, 2), (-44, 4)], ut=(0, -0.38, 0.92), lt=(0, -0.2, 0.98),
                    arms=merge(R((-0.5, 0.3, -0.8), (-0.3, -0.1, -0.95)), L((0.5, 0.3, -0.8), (0.3, -0.1, -0.95)))), "resolve")
key("rdy_set2", pose(0.66, [(-28, 2), (-38, 4), (-46, 6)], ut=(0, -0.41, 0.91), lt=(0, -0.22, 0.975),
                     arms=merge(R((-0.52, 0.34, -0.78), (-0.3, -0.05, -0.95)), L((0.52, 0.34, -0.78), (0.3, -0.05, -0.95)))), "resolve")
key("rdy_release", pose(0.24, [(-8, 0), (-12, 2), (-14, 4)], ut=(0, -0.1, 0.99),
                        arms=merge(R((-0.45, -0.4, -0.8), (-0.15, -0.65, -0.74)), L((0.5, -0.38, -0.78), (0.2, -0.68, -0.7)))), "smug")

# ---------------------------------------------------------------------------------------------------------- TopKeepers
# giddy float-bob: stretch up with a cheer arm and a tail swing, squash down with the tail whipping across
CHEER_R = R((-0.8, -0.2, 0.3), (-0.3, -0.2, 0.95), (-0.1, -0.2, 1))
CHEER_L = L((0.8, -0.2, 0.3), (0.3, -0.2, 0.95), (0.1, -0.2, 1))
key("top_up_a", pose(0.42, [(-14, -8), (-20, -16), (-24, -22)], ut=(-0.1, 0.02, 1), arms=merge(CHEER_R, CHEER_L)), "giddy")
key("top_dip_a", pose(0.08, [(-10, 3), (-14, 4), (-16, 6)], ut=(0.04, -0.12, 0.99),
                      arms=merge(R((-0.5, -0.3, -0.8), (-0.2, -0.6, -0.76)), L((0.5, -0.3, -0.8), (0.2, -0.6, -0.76)))), "cheer")
key("top_up_b", pose(0.42, [(-14, 8), (-20, 16), (-24, 22)], ut=(0.1, 0.02, 1), arms=merge(CHEEK_R, CHEER_L)), "giddy")
key("top_dip_b", pose(0.08, [(-10, -14), (-14, -22), (-16, -28)], ut=(-0.04, -0.12, 0.99),
                      arms=merge(R((-0.5, -0.3, -0.8), (-0.2, -0.6, -0.76)), L((0.5, -0.3, -0.8), (0.2, -0.6, -0.76)))), "cheer")

# ---------------------------------------------------------------------------------------------------------- Mastery
# slow regal hover: chest-out stretch, eyes closed in pride, a graceful tail curl, eyes open
CHEST_ARMS = merge(R((-0.5, -0.1, -0.85), (-0.1, -0.7, -0.7), (0.3, -0.6, -0.7)), L((0.55, -0.15, -0.82), (0.2, -0.6, -0.76)))
key("mas_proud", pose(0.2, [(0, 0), (-4, 2), (-6, 4)], ut=(0, 0.14, 0.99), arms=CHEST_ARMS), "proud")
key("mas_chest", pose(0.62, [(-14, 4), (-20, 8), (-26, 12)], ut=(0, 0.3, 0.95), lt=(0, 0.12, 0.99),
                      arms=merge(R((-0.85, 0.0, -0.4), (-0.6, -0.1, -0.2)), L((0.85, 0.0, -0.4), (0.6, -0.1, -0.2)))), "shut_smile")
key("mas_hold", pose(0.7, [(-8, 8), (-14, 14), (-20, 20)], ut=(0, 0.32, 0.94), lt=(0, 0.13, 0.99),
                     arms=merge(R((-0.9, 0.0, -0.1), (-0.8, -0.1, 0.2)), L((0.9, 0.0, -0.1), (0.8, -0.1, 0.2)))), "shut_smile")
key("mas_curl", pose(0.62, [(24, -6), (46, -14), (68, -22)], ut=(0.06, 0.3, 0.95), lt=(0, 0.12, 0.99),
                     arms=merge(R((-0.88, 0.0, -0.2), (-0.7, -0.1, 0.1)), L((0.88, 0.0, -0.2), (0.7, -0.1, 0.1)))), "shut")
key("mas_open", pose(0.3, [(10, 0), (16, -4), (14, -6)], ut=(0, 0.14, 0.99), arms=CHEST_ARMS), "proud")

# ---------------------------------------------------------------------------------------------------------- Emote
# Almost-Scary Bow: crouch -> loom up tall and stretched, eyes narrow -> BOO -> collapse -> polite bow, giggle -> wink
CLAWS_R = R((-0.8, -0.35, 0.3), (-0.5, -0.5, 0.6), (-0.2, -0.4, 0.9))
CLAWS_L = L((0.8, -0.35, 0.3), (0.5, -0.5, 0.6), (0.2, -0.4, 0.9))
key("emo_crouch", pose(-0.1, [(16, 0), (22, 0), (28, 0)], ut=(0, -0.22, 0.97), lt=(0, -0.1, 0.99),
                       arms=merge(R((-0.3, -0.3, -0.9), (-0.1, -0.5, -0.85)), L((0.3, -0.3, -0.9), (0.1, -0.5, -0.85)))), "narrow")
key("emo_loom", pose(0.86, [(-26, 0), (-34, 0), (-40, 0)], ut=(0, 0.16, 0.99), lt=(0, 0.06, 1),
                     arms=merge(R((-0.85, 0.0, 0.2), (-0.7, -0.1, 0.55)), L((0.85, 0.0, 0.2), (0.7, -0.1, 0.55)))), "narrow")
key("emo_loom2", pose(0.92, [(-28, 4), (-36, 6), (-44, 8)], ut=(0, 0.2, 0.98), lt=(0, 0.08, 1),
                      arms=merge(R((-0.85, 0.0, 0.25), (-0.72, -0.1, 0.5)), L((0.85, 0.0, 0.25), (0.72, -0.1, 0.5)))), "narrow")
key("emo_boo", pose(0.7, [(10, 0), (18, 0), (24, 0)], ut=(0, -0.32, 0.95), lt=(0, -0.15, 0.99), arms=merge(CLAWS_R, CLAWS_L)), "boo")
key("emo_boo2", pose(0.74, [(12, 2), (20, 2), (26, 2)], ut=(0, -0.35, 0.93), lt=(0, -0.16, 0.99), arms=merge(CLAWS_R, CLAWS_L)), "boo")
key("emo_collapse", pose(-0.14, [(18, 8), (26, 12), (30, 16)], ut=(0, -0.1, 0.99),
                         arms=merge(R((-0.35, -0.2, -0.9), (-0.1, -0.4, -0.9)), L((0.35, -0.2, -0.9), (0.1, -0.4, -0.9)))), "giggle")
key("emo_bow", pose(-0.02, [(26, -6), (34, -8), (40, -10)], ut=(0, -0.52, 0.85), lt=(0, -0.28, 0.96),
                    arms=merge(R((-0.25, -0.65, -0.55), (0.1, -0.8, -0.4), (0.2, -0.7, -0.2)), L((0.5, 0.35, -0.75), (0.3, 0.3, -0.85)))),
    "giggle")
key("emo_bow2", pose(0.0, [(24, 6), (32, 8), (38, 10)], ut=(0, -0.5, 0.87), lt=(0, -0.27, 0.96),
                     arms=merge(R((-0.25, -0.65, -0.55), (0.1, -0.8, -0.4), (0.2, -0.7, -0.2)), L((0.5, 0.35, -0.75), (0.3, 0.3, -0.85)))),
    "giggle")
key("emo_wink", pose(0.2, [(-6, 10), (-10, 18), (-12, 24)], ut=(-0.06, -0.05, 1),
                     arms=merge(R((-0.5, -0.4, -0.7), (-0.15, -0.6, -0.78)), L((0.55, -0.3, -0.75), (0.2, -0.65, -0.7)))), "wink")

for _n, _b in BODY.items():
    gr.G_POSES[_n] = _b


def apply_key(arm, name):
    body, face = KEYS[name]
    gr.apply_pose(arm, body)
    bg.apply_face(arm, face)
    root = BODY[body].get("__root__")
    return root[0][2] if root else 0.0


CLIPS = {
    "SS_Ghost_Select": {
        "loop": True,
        "keys": [(0, "idle_up"), (8, "sel_squash"), (17, "sel_rise"), (23, "sel_over"), (33, "sel_glance_l"), (43, "sel_glance_r"),
                 (49, "sel_grin"), (56, "sel_grin"), (64, "sel_settle"), (72, "idle_up")],
        "markers": [(8, "Squash"), (17, "Rise"), (33, "Glance"), (49, "Grin")],
        "interp": {8: "BACK", 43: "BACK"},
    },
    "SS_Ghost_Ready": {
        "loop": False,
        "keys": [(0, "idle_up"), (7, "rdy_squash"), (14, "rdy_set"), (21, "rdy_set2"), (27, "rdy_set"), (35, "rdy_release"), (42, "idle_up")],
        "markers": [(7, "Squash"), (14, "Commit"), (27, "Release")],
        "interp": {7: "BACK"},
    },
    "SS_Ghost_TopKeepers": {
        "loop": True,
        "keys": [(0, "top_up_a"), (12, "top_dip_a"), (24, "top_up_b"), (36, "top_dip_b"), (48, "top_up_a")],
        "markers": [(0, "Bounce"), (24, "Bounce")],
        "interp": {12: "BACK", 36: "BACK"},
    },
    "SS_Ghost_Mastery": {
        "loop": True,
        "keys": [(0, "mas_proud"), (18, "mas_chest"), (36, "mas_hold"), (54, "mas_curl"), (66, "mas_open"), (84, "mas_proud")],
        "markers": [(18, "ChestOut"), (36, "Pride"), (54, "TailCurl"), (66, "EyesOpen")],
    },
}
EMOTES = {
    "SS_Ghost_Emote_AlmostScaryBow": {
        "loop": False,
        "keys": [(0, "idle_up"), (9, "emo_crouch"), (20, "emo_loom"), (32, "emo_loom2"), (37, "emo_boo"), (47, "emo_boo2"), (53, "emo_collapse"),
                 (64, "emo_bow"), (76, "emo_bow2"), (88, "emo_wink"), (96, "emo_wink"), (106, "idle_up")],
        "markers": [(9, "Crouch"), (20, "Loom"), (37, "Boo"), (53, "Collapse"), (64, "Bow"), (88, "Wink")],
        "interp": {9: "BACK", 32: "BACK", 47: "BACK"},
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
    "emotes": EMOTES,
    "cams": [((7.0, -8.6, 5.6), (0, 0.4, 3.5), 40), ((-1.0, -11.5, 4.6), (0, 0.4, 3.6), 40)],
    "sheets": {
        "SS_Ghost_Select": [0, 8, 17, 23, 33, 43, 49, 64],
        "SS_Ghost_Ready": [0, 7, 14, 21, 35, 42],
        "SS_Ghost_TopKeepers": [0, 6, 12, 18, 24, 36],
        "SS_Ghost_Mastery": [0, 18, 36, 54, 66, 84],
        "SS_Ghost_Emote_AlmostScaryBow": [0, 9, 20, 32, 37, 53, 64, 76, 88, 106],
    },
    "baseline_blend": os.path.join(spooky_rig.REPO, "art", "blender", "monsters", "ghost", "default", "SS_Ghost_Default_Anim.blend"),
    "baseline_clips": ["SS_Ghost_Idle", "SS_Ghost_Run", "SS_Ghost_Carry", "SS_Ghost_Phase"],
}

CFG["tile"] = (240, 320)
ac.run(CFG)
