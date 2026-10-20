"""Ghost Monster Mastery clips (ladder candles 2, 5, 6, 9): Emote, Pose, SocialIdle, Ready.

Background Blender only; the skin .blend is opened and NEVER saved (a NEW anim .blend is written):

  blender -b --factory-startup art/blender/monsters/ghost/default/SS_Ghost_Default.blend \
      --python tools/blender/ghost/mastery_animations.py

Same rig, DSL, hover (ground snap OFF: the authored root dz is used as is) and face bones as pass_animations.py. Limbs are never stretched;
the taffy stretch is root rise + torso lean + the lagging tail chain. The long thief arm lifts the candle's flame.

  SS_Ghost_Mastery_Emote (once, 3.9 s): squashes low, shoots up in a stretch, raises the long arm with a flame and grins, bobs
      proudly, presses the arm to the chest in a little bow with eyes shut, and finishes with a wink.
  SS_Ghost_Mastery_Pose (loop, 2.0 s): hovering proud, the long arm held high with the flame, slow bob, the tail curling lazily.
  SS_Ghost_Mastery_SocialIdle (loop, 3.4 s): a calm lobby hover, a gentle bob, sly glances left and right, a lazy tail curl.
  SS_Ghost_Mastery_Ready (loop, 1.6 s): a mischievous hover-hop, hands rubbing, eyes darting; ready to snatch the pumpkin.
"""

import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "mastery"))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "presentation"))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "witch"))
sys.path.insert(0, os.path.dirname(HERE))
import bpy  # noqa: E402,F401

import build_ghost as bg  # noqa: E402
import ghost_rigfit as gr  # noqa: E402
import mastery_common as mc  # noqa: E402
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
    "smug": dict(lid=(-0.05, -0.06), glance=0.04, mouth=0.05),
    "squint": dict(lid=(-0.12, -0.12), tilt=(-6, -6)),
    "wide": dict(lid=(0.14, 0.14), tilt=(-4, -4), mouth=0.04),
    "grin": dict(lid=(-0.09, -0.09), glance=0.05, tilt=(6, 6), mouth=0.22),
    "cheer": dict(lid=(-0.04, -0.04), tilt=(6, 6), mouth=0.24),
    "proud": dict(lid=(-0.05, -0.05), tilt=(4, 4), mouth=0.06),
    "shut_smile": dict(lid=(-0.55, -0.55), tilt=(7, 7), mouth=0.12),
    "wink": dict(lid=(-0.55, 0.04), glance=0.05, tilt=(8, 2), mouth=0.14),
    "sneak": dict(lid=(-0.08, -0.08), glance=-0.06, tilt=(-3, -3), mouth=0.08),
    "sly_l": dict(glance=-0.07),
    "sly_r": dict(glance=0.07),
})
TAIL_IDLE_UP = [(0, 0), (-3, 0), (-4, 0)]
gr.G_POSES["idle_up"] = pose(0.12, TAIL_IDLE_UP, ut=(0, 0, 1))
KEYS["idle_up"] = ("idle_up", "sly_r")
BODY["idle_up"] = gr.G_POSES["idle_up"]

NUB = L((0.5, -0.4, -0.72), (0.3, -0.7, -0.4))
FLAME = R((-0.45, -0.1, 0.88), (-0.25, -0.08, 0.96), (-0.1, -0.05, 0.99))
FLAME_HI = R((-0.4, -0.12, 0.91), (-0.2, -0.06, 0.98), (-0.08, -0.05, 0.99))
HUG_R = R((-0.5, -0.4, -0.75), (0.35, -0.8, 0.15), (0.35, -0.7, 0.0))
HUG_L = L((0.5, -0.4, -0.75), (0.28, -0.7, -0.25))

# ---- Emote
key("m_squash", pose(-0.12, [(16, 0), (22, 2), (28, 4)], ut=(0, -0.24, 0.97), lt=(0, -0.1, 0.99),
                     arms=merge(R((-0.3, -0.3, -0.9), (-0.1, -0.5, -0.85)), NUB)), "squint")
key("m_stretch", pose(0.9, [(-24, 0), (-34, 2), (-42, 4)], ut=(0, 0.05, 1), lt=(0, 0.02, 1),
                      arms=merge(R((-0.4, -0.8, 0.1), (-0.2, -0.97, 0.1), ((-0.1, -0.9, 0.3), 0)), L((0.7, -0.2, 0.2), (0.5, -0.2, 0.7)))), "wide")
key("m_flame", pose(0.7, [(-14, 0), (-22, 2), (-30, 4)], ut=(0, 0.12, 0.99), lt=(0, 0.05, 1), arms=merge(FLAME, NUB)), "grin")
key("m_flame2", pose(0.84, [(-20, 4), (-28, 6), (-36, 8)], ut=(0, 0.16, 0.99), lt=(0, 0.06, 1), arms=merge(FLAME_HI, NUB)), "cheer")
key("m_chest", pose(0.45, [(4, 0), (10, -2), (14, -4)], ut=(0, -0.12, 0.99), lt=(0, -0.04, 1), arms=merge(HUG_R, HUG_L)), "proud")
key("m_bow", pose(0.3, [(14, 0), (22, -4), (28, -8)], ut=(0, -0.3, 0.95), lt=(0, -0.12, 0.99), arms=merge(HUG_R, HUG_L)), "shut_smile")
key("m_up", pose(0.5, [(-6, 6), (-10, 12), (-12, 16)], ut=(-0.04, 0.0, 1), arms=merge(HUG_R, NUB)), "wink")

# ---- Pose (hold)
key("p_a", pose(0.5, [(-8, 0), (-14, 4), (-18, 8)], ut=(0, 0.12, 0.99), arms=merge(FLAME, NUB)), "proud")
key("p_b", pose(0.62, [(-14, 6), (-22, 12), (-28, 18)], ut=(0, 0.16, 0.99), lt=(0, 0.06, 1), arms=merge(FLAME_HI, NUB)), "grin")
key("p_c", pose(0.54, [(4, -6), (10, -12), (14, -18)], ut=(0.03, 0.13, 0.99), arms=merge(FLAME, NUB)), "proud")

# ---- Mastered (hold): rises higher than the Pose hover with BOTH arms thrown up, back arched, the tail streaming up behind
UP_L = L((0.45, -0.1, 0.88), (0.25, -0.08, 0.96), (0.1, -0.05, 0.99))
UP_L_HI = L((0.4, -0.12, 0.91), (0.2, -0.06, 0.98), (0.08, -0.05, 0.99))
key("x_a", pose(0.9, [(-20, 0), (-30, 4), (-38, 8)], ut=(0, 0.2, 0.98), lt=(0, 0.08, 1), arms=merge(FLAME, UP_L)), "cheer")
key("x_b", pose(1.0, [(-28, 6), (-38, 12), (-46, 18)], ut=(0, 0.28, 0.96), lt=(0, 0.12, 0.99), arms=merge(FLAME_HI, UP_L_HI)), "grin")
key("x_c", pose(0.94, [(-24, -6), (-32, -10), (-40, -16)], ut=(0.03, 0.22, 0.97), lt=(0, 0.1, 0.99), arms=merge(FLAME, UP_L)), "cheer")

# ---- Social idle (loop)
key("s_a", pose(0.24, [(6, 0), (10, -4), (12, -6)], ut=(0, 0, 1), arms=merge(R((-0.5, -0.1, -0.85), (-0.2, -0.4, -0.88)), NUB)), "sly_r")
key("s_b", pose(0.34, [(-6, 6), (-10, 12), (-12, 16)], ut=(-0.04, -0.02, 1), arms=merge(R((-0.5, -0.1, -0.85), (-0.2, -0.4, -0.88)), NUB)), "smug")
key("s_c", pose(0.28, [(10, -4), (16, -8), (20, -12)], ut=(0, 0.02, 1), arms=merge(R((-0.5, -0.1, -0.85), (-0.2, -0.4, -0.88)), NUB)), "sly_l")
key("s_d", pose(0.36, [(-2, 8), (-4, 14), (-6, 20)], ut=(0.04, -0.02, 1), arms=merge(R((-0.5, -0.1, -0.85), (-0.2, -0.4, -0.88)), NUB)), "smug")

# ---- Ready (loop): hand-rubbing hover hop
RUB_R = R((-0.4, -0.45, -0.8), (0.3, -0.85, -0.3), (0.3, -0.8, -0.2))
RUB_L = L((0.4, -0.45, -0.8), (-0.1, -0.9, -0.3))
key("r_a", pose(0.05, [(10, 0), (16, 2), (22, 4)], ut=(0, -0.3, 0.95), lt=(0, -0.12, 0.99), arms=merge(RUB_R, RUB_L)), "sneak")
key("r_b", pose(0.5, [(-14, 0), (-22, 2), (-28, 4)], ut=(0, -0.08, 1), arms=merge(RUB_R, RUB_L)), "grin")
key("r_c", pose(0.1, [(8, -4), (14, -6), (18, -8)], ut=(0.04, -0.28, 0.96), lt=(0, -0.12, 0.99), arms=merge(RUB_R, RUB_L)), "sly_l")

for _n, _b in BODY.items():
    gr.G_POSES[_n] = _b


def apply_key(arm, name):
    body, face = KEYS[name]
    gr.apply_pose(arm, body)
    bg.apply_face(arm, face)
    root = BODY[body].get("__root__")
    return root[0][2] if root else 0.0


G = "Ghost"
CLIPS = dict([
    mc.clip(G, "Emote",
            [(0, "idle_up"), (8, "m_squash"), (20, "m_stretch"), (32, "m_flame"), (44, "m_flame2"), (54, "m_flame"), (64, "m_flame2"),
             (76, "m_chest"), (88, "m_bow"), (98, "m_bow"), (108, "m_up"), (116, "m_up"), (124, "idle_up")],
            [(8, "Squash"), (20, "Stretch"), (32, "Flame"), (88, "Bow"), (108, "Wink")], interp={8: "BACK"}),
    mc.clip(G, "Pose", [(0, "p_a"), (20, "p_b"), (40, "p_c"), (60, "p_a")], [(0, "Hold"), (20, "Rise")]),
    mc.clip(G, "SocialIdle", [(0, "s_a"), (26, "s_b"), (50, "s_c"), (76, "s_d"), (102, "s_a")], [(26, "Rise"), (50, "GlanceLeft"), (76, "Rise")]),
    mc.clip(G, "Ready", [(0, "r_a"), (12, "r_b"), (24, "r_a"), (36, "r_c"), (48, "r_a")], [(0, "Crouch"), (12, "Hop")]),
    mc.clip(G, "Mastered", [(0, "x_a"), (20, "x_b"), (40, "x_c"), (60, "x_a")], [(0, "Soar"), (20, "Peak")]),
])

mc.run(G, apply_key, CLIPS, arm="SS_Ghost_Default_Rig", ground_snap=False,
       cams=[((7.0, -8.6, 5.6), (0, 0.4, 3.5), 40), ((-1.0, -11.5, 4.6), (0, 0.4, 3.6), 40)],
       baseline=["SS_Ghost_Idle", "SS_Ghost_Run", "SS_Ghost_Carry", "SS_Ghost_Phase"])
