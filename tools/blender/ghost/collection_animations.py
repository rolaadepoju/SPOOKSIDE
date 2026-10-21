"""Ghost Monster Collection clips: SocialIdle "Boo Rehearsal", Ready "Peekaboo", Pose "Midair Lounge".

Background Blender only; the skin .blend is opened and NEVER saved (a NEW anim .blend is written):

  bash tools/blender/run_collection_clips.sh ghost

Same rig, DSL, hover (ground snap OFF: the authored root dz is used as is) and face bones as mastery_animations.py. Limbs are never
stretched; the taffy stretch is root rise + torso lean + the lagging tail chain. No props, no candle flame.

  SS_Ghost_Collection_SocialIdle (loop, 3.6 s): "Boo Rehearsal": quietly practices a boo (arms rise into a spooky shape, a small lunge),
      covers the mouth and giggles with shaking shoulders, drifts back.
  SS_Ghost_Collection_Ready (loop, 1.8 s): "Peekaboo": shrinks down and hides the face behind both arms, peeks out one side, then pops up
      tall with the arms flung wide.
  SS_Ghost_Collection_Pose (loop, 2.0 s): "Midair Lounge": reclines in the air as if on an invisible sofa, head propped on one hand, the
      tail curling lazily.
"""

import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "collection"))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "mastery"))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "presentation"))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "witch"))
sys.path.insert(0, os.path.dirname(HERE))
import bpy  # noqa: E402,F401

import build_ghost as bg  # noqa: E402
import collection_common as cc  # noqa: E402
import ghost_rigfit as gr  # noqa: E402
import poses  # noqa: E402

poses.ORDER.extend(n for n in ("X_Tail_01", "X_Tail_02", "X_Tail_03") if n not in poses.ORDER)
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


def pose(dz, tail, ut=(0, 0, 1), lt=None, arms=None, twist=0, pitch=0, legs=None):
    p = merge(IDLE, legs or TUCK_LEGS, {"__root__": ((0, 0, dz), pitch), "UpperTorso": (ut, twist) if twist else ut, "__tail__": tail})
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
    "smug": dict(lid=(-0.05, -0.06), glance=0.04, mouth=0.05),
    "squint": dict(lid=(-0.12, -0.12), tilt=(-6, -6)),
    "wide": dict(lid=(0.14, 0.14), tilt=(-4, -4), mouth=0.04),
    "grin": dict(lid=(-0.09, -0.09), glance=0.05, tilt=(6, 6), mouth=0.22),
    "cheer": dict(lid=(-0.04, -0.04), tilt=(6, 6), mouth=0.24),
    "shut_smile": dict(lid=(-0.55, -0.55), tilt=(7, 7), mouth=0.12),
    "sneak": dict(lid=(-0.08, -0.08), glance=-0.06, tilt=(-3, -3), mouth=0.08),
    "sly_l": dict(glance=-0.07),
    "sly_r": dict(glance=0.07),
    "oooh": dict(lid=(0.1, 0.1), tilt=(-8, -8), mouth=0.2),
})

NUB = L((0.5, -0.4, -0.72), (0.3, -0.7, -0.4))
LOW_R = R((-0.5, -0.1, -0.85), (-0.2, -0.4, -0.88))

# ---- SocialIdle: Boo Rehearsal
SPOOK_R = R((-0.62, -0.1, 0.77), (-0.42, -0.5, 0.76), (-0.3, -0.6, 0.74))
SPOOK_L = L((0.62, -0.1, 0.77), (0.42, -0.5, 0.76), (0.3, -0.6, 0.74))
SPOOK_R2 = R((-0.66, -0.12, 0.74), (-0.46, -0.44, 0.78), (-0.35, -0.55, 0.76))
SPOOK_L2 = L((0.66, -0.12, 0.74), (0.46, -0.44, 0.78), (0.35, -0.55, 0.76))
BOO_R = R((-0.42, -0.7, 0.58), (-0.3, -0.92, 0.25), (-0.2, -0.95, 0.2))
BOO_L = L((0.42, -0.7, 0.58), (0.3, -0.92, 0.25), (0.2, -0.95, 0.2))
MOUTH_R = R((-0.5, -0.4, -0.76), (0.3, -0.6, 0.74), (0.3, -0.5, 0.8))

key("s_a", pose(0.24, [(6, 0), (10, -4), (12, -6)], arms=merge(LOW_R, NUB)), "sly_r")
key("s_rise", pose(0.36, [(8, 0), (14, 4), (18, 8)], ut=(0, 0.05, 1), arms=merge(SPOOK_R, SPOOK_L)), "oooh")
key("s_rise2", pose(0.42, [(10, 4), (16, 8), (22, 12)], ut=(0, 0.1, 1), arms=merge(SPOOK_R2, SPOOK_L2)), "oooh")
key("s_lunge", pose(0.62, [(-18, 0), (-28, 2), (-36, 4)], ut=(0, -0.36, 0.93), lt=(0, -0.14, 0.99), arms=merge(BOO_R, BOO_L)), "cheer")
key("s_lunge2", pose(0.58, [(-14, 0), (-22, 2), (-28, 4)], ut=(0, -0.3, 0.95), lt=(0, -0.1, 0.99), arms=merge(BOO_R, BOO_L)), "cheer")
key("s_gig1", pose(0.3, [(8, -4), (12, -8), (14, -10)], ut=(0.04, -0.18, 0.98), twist=7, arms=merge(MOUTH_R, NUB)), "shut_smile")
key("s_gig2", pose(0.34, [(8, 4), (12, 8), (14, 10)], ut=(-0.04, -0.2, 0.98), twist=-7, arms=merge(MOUTH_R, NUB)), "shut_smile")
key("s_back", pose(0.3, [(-4, 6), (-8, 12), (-10, 16)], ut=(-0.04, -0.02, 1), arms=merge(LOW_R, NUB)), "smug")

# ---- Ready: Peekaboo
WIDE_R = R((-0.8, -0.1, 0.5), (-0.92, -0.2, 0.34), (-0.95, -0.15, 0.25))
WIDE_L = L((0.8, -0.1, 0.5), (0.92, -0.2, 0.34), (0.95, -0.15, 0.25))
HIDE_R = R((-0.3, -0.6, -0.74), (0.6, -0.75, 0.3), (0.7, -0.7, 0.2))
HIDE_L = L((0.3, -0.6, -0.74), (-0.6, -0.75, 0.3), (-0.7, -0.7, 0.2))
PEEK_R = R((-0.6, -0.2, -0.5), (-0.6, -0.5, 0.62), (-0.5, -0.5, 0.7))

key("r_pop", pose(0.8, [(-22, 0), (-32, 2), (-40, 4)], ut=(0, 0.1, 1), lt=(0, 0.04, 1), arms=merge(WIDE_R, WIDE_L)), "cheer")
key("r_pop2", pose(0.7, [(-16, 4), (-24, 6), (-30, 8)], ut=(0, 0.06, 1), arms=merge(WIDE_R, WIDE_L)), "grin")
key("r_hide", pose(-0.02, [(12, 0), (20, 2), (26, 4)], ut=(0, -0.32, 0.95), lt=(0, -0.14, 0.99), arms=merge(HIDE_R, HIDE_L)), "squint")
key("r_hide2", pose(0.0, [(12, 0), (20, 2), (26, 4)], ut=(0.02, -0.34, 0.94), twist=4, arms=merge(HIDE_R, HIDE_L)), "squint")
key("r_peek", pose(0.06, [(10, -4), (16, -8), (20, -10)], ut=(0.2, -0.22, 0.95), twist=10, lt=(0.06, -0.1, 0.99),
                   arms=merge(PEEK_R, HIDE_L)), "sneak")
key("r_peek2", pose(0.08, [(10, -6), (16, -10), (20, -12)], ut=(0.24, -0.2, 0.95), twist=12, lt=(0.08, -0.1, 0.99),
                    arms=merge(PEEK_R, HIDE_L)), "sly_l")

# ---- Pose: Midair Lounge
LOUNGE_LEGS = poses.legs((0.12, -0.8, -0.6), (0.08, -0.9, -0.2))
PROP_R = R((-0.75, 0.2, -0.45), (-0.15, -0.25, 0.95), (-0.1, -0.3, 0.92))
DRAPE_L = L((0.45, -0.2, -0.86), (0.15, -0.8, -0.5))


def lounge(dz, tail, ut=(0, 0.3, 0.95)):
    return pose(dz, tail, ut=ut, lt=(0, 0.2, 0.98), arms=merge(PROP_R, DRAPE_L), pitch=24, legs=LOUNGE_LEGS)


key("p_a", lounge(0.52, [(14, 4), (24, 14), (32, 24)]), "smug")
key("p_b", lounge(0.58, [(18, -2), (30, 6), (40, 14)], ut=(0.03, 0.32, 0.94)), "smug")
key("p_c", lounge(0.54, [(10, -6), (18, -12), (24, -18)], ut=(0, 0.28, 0.96)), "shut_smile")

for _n, _b in BODY.items():
    gr.G_POSES["gc_" + _n] = _b


def apply_key(arm, name):
    body, face = KEYS[name]
    gr.apply_pose(arm, "gc_" + body)
    bg.apply_face(arm, face)
    root = BODY[body].get("__root__")
    return root[0][2] if root else 0.0


G = "Ghost"
CLIPS = dict([
    cc.clip(G, "SocialIdle",
            [(0, "s_a"), (12, "s_rise"), (22, "s_rise2"), (28, "s_lunge"), (34, "s_lunge2"), (46, "s_gig1"), (50, "s_gig2"), (54, "s_gig1"),
             (58, "s_gig2"), (62, "s_gig1"), (66, "s_gig2"), (70, "s_gig1"), (88, "s_back"), (108, "s_a")],
            [(12, "Rise"), (28, "Boo"), (46, "Giggle"), (88, "Drift")], interp={28: "BACK", 46: "LINEAR", 50: "LINEAR", 54: "LINEAR",
                                                                         58: "LINEAR", 62: "LINEAR", 66: "LINEAR"}),
    cc.clip(G, "Ready",
            [(0, "r_pop"), (5, "r_pop2"), (12, "r_hide"), (19, "r_hide2"), (27, "r_peek"), (33, "r_peek2"), (42, "r_pop"), (48, "r_pop2"),
             (54, "r_pop")],
            [(12, "Hide"), (27, "Peek"), (42, "Pop")], interp={42: "BACK", 12: "EXPO"}),
    cc.clip(G, "Pose", [(0, "p_a"), (20, "p_b"), (40, "p_c"), (60, "p_a")], [(0, "Lounge"), (20, "Drift")]),
])

cc.run(G, apply_key, CLIPS, arm="SS_Ghost_Default_Rig", ground_snap=False,
       cams=[((7.0, -8.6, 5.6), (0, 0.4, 3.5), 40), ((-1.0, -11.5, 4.6), (0, 0.4, 3.6), 40)],
       baseline=["SS_Ghost_Idle", "SS_Ghost_Run", "SS_Ghost_Carry", "SS_Ghost_Phase"])
