"""Skeleton Monster Mastery clips (ladder candles 2, 5, 6, 9): Emote, Pose, SocialIdle, Ready.

Background Blender only; the skin .blend is opened and NEVER saved (a NEW anim .blend is written):

  blender -b --factory-startup art/blender/monsters/skeleton/default/SS_Skeleton_Default.blend \
      --python tools/blender/skeleton/mastery_animations.py

Same rig, DSL, scatter shiver and bone-overlap key check as pass_animations.py. The rattly knuckle-walker's pride: a raised fist stands in
for the candle, the bones rattle with every beat.

  SS_Skeleton_Mastery_Emote (once, 4.4 s): slumps, snaps up to full height, raises one fist high as a flame with the skull thrown back,
      hammers the fist on the ribcage twice (rattle), then takes a deep, creaking bow.
  SS_Skeleton_Mastery_Pose (loop, 2.0 s): the proud hold: fist up, chest out, skull tilted back, a slow rib heave and a faint shiver.
  SS_Skeleton_Mastery_SocialIdle (loop, 3.4 s): knuckles low, a lazy sway, the skull glancing left and right, a small jaw clack.
  SS_Skeleton_Mastery_Ready (loop, 1.7 s): a springy squat, fists pumping alternately, the skull snapping toward the door.
"""

import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "mastery"))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "presentation"))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "witch"))
sys.path.insert(0, os.path.dirname(HERE))
import bpy  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import anim_common as ac  # noqa: E402
import deform_skeleton as ds  # noqa: E402
import mastery_common as mc  # noqa: E402
import skeleton_animations as sa  # noqa: E402
import skeleton_face as sf  # noqa: E402
import skeleton_rigfit as fit  # noqa: E402

poses = fit.poses
for _b in ("X_Jaw", "X_Brow", "X_Eye_L", "X_Eye_R"):
    if _b not in poses.ORDER:
        poses.ORDER.append(_b)

KL = sa.KNUCKLE_LEGS
arms, legs, merge = poses.arms, poses.legs, poses.merge
IDLE_ARMS = sa.WIDE_FISTS
KEYS = {}


def key(name, dz=0.0, torso=(0, -0.34, 0.94), head=(0, -0.05, 1), a=None, l=None, jaw=-2, skew=4,
        brow=(9, 7, -0.02), eyes=(0.02, -0.02), scat=0.0, ph=0, extra=None):
    body = merge(IDLE_ARMS, a or {}, l or KL, {"__root__": ((0, 0, dz), 0), "UpperTorso": torso, "Head": head}, extra or {})
    fit.S_POSES["pz_" + name] = body
    sf.EXPR["pz_" + name] = dict(jaw=jaw, skew=skew, brow=brow, eyes=eyes, head=(0, 0, 1))
    KEYS[name] = dict(scat=scat, ph=ph, dz=dz)


key("idle_a", -0.1, (0, -0.34, 0.94), (0, -0.05, 1))

WIDE = legs((0.2, -0.4, -0.89), (0.0, 0.35, -0.93))
WIDE2 = legs((0.26, -0.45, -0.85), (0.0, 0.4, -0.92))
STRAIGHT = legs((0.12, -0.15, -0.98), (0.0, 0.18, -0.98))

FLAME = {"RightUpperArm": (-0.62, -0.1, 0.78), "RightLowerArm": (-0.42, -0.1, 0.9), "RightHand": (-0.25, -0.1, 0.96)}
FLAME_HI = {"RightUpperArm": (-0.68, -0.1, 0.72), "RightLowerArm": (-0.5, -0.1, 0.86), "RightHand": (-0.3, -0.1, 0.95)}
CHEST_R = {"RightUpperArm": (-0.5, -0.3, -0.81), "RightLowerArm": (0.8, -0.5, -0.55)}
CHEST_R2 = {"RightUpperArm": (-0.5, -0.34, -0.8), "RightLowerArm": (0.8, -0.5, -0.55)}
HIP_L = {}
BOW_ARMS = arms((0.6, -0.25, -0.74), (0.5, -0.55, 0.0))

# ---- Emote
key("m_slump", -0.34, (0, -0.5, 0.86), (0, -0.22, 0.97), None, WIDE2, jaw=-6, brow=(14, 4, -0.03), scat=0.03, ph=1)
key("m_rise", -0.16, (0, 0.06, 1.0), (0, 0.1, 0.99), None, STRAIGHT, jaw=4, brow=(-4, -3, 0.03), scat=0.08, ph=2)
key("m_flame", -0.1, (0, 0.14, 0.99), (0, 0.4, 0.92), FLAME, STRAIGHT, jaw=9, skew=0, brow=(-8, -6, 0.04), scat=0.1, ph=3)
key("m_flame2", -0.08, (0, 0.18, 0.98), (0, 0.46, 0.89), FLAME_HI, STRAIGHT, jaw=12, skew=-2, brow=(-10, -6, 0.05), scat=0.16, ph=4)
key("m_chest", -0.2, (0, -0.06, 1.0), (0, 0.0, 1.0), CHEST_R, WIDE, jaw=-3, brow=(6, 4, 0.0), scat=0.2, ph=5)
key("m_chest2", -0.26, (0, -0.1, 0.99), (0, 0.0, 1.0), CHEST_R2, WIDE, jaw=-6, brow=(12, 4, -0.03), scat=0.3, ph=6)
key("m_bow", -0.46, (0, -0.56, 0.83), (0, -0.3, 0.95), BOW_ARMS, WIDE2, jaw=-4, brow=(16, 0, -0.04), scat=0.1, ph=7)
key("m_up", -0.2, (0, -0.2, 0.98), (0, 0.04, 1.0), None, WIDE, jaw=3, skew=2, brow=(2, 0, 0.0), scat=0.05, ph=8)

# ---- Pose (hold)
key("p_a", -0.08, (0, 0.1, 1.0), (0, 0.3, 0.95), merge(FLAME, HIP_L), STRAIGHT, jaw=4, brow=(-6, -4, 0.03), scat=0.02, ph=1)
key("p_b", -0.04, (0, 0.16, 0.99), (0, 0.36, 0.93), merge(FLAME_HI, HIP_L), STRAIGHT, jaw=6, skew=-2, brow=(-8, -4, 0.04), scat=0.04, ph=2)
key("p_c", -0.07, (0, 0.12, 1.0), ((0.05, 0.32, 0.94), 5), merge(FLAME, HIP_L), STRAIGHT, jaw=5, skew=2, brow=(-6, -4, 0.03), scat=0.03, ph=3)

# ---- Mastered (hold): BOTH fists thrown up, skull flung back with the jaw wide, ribs arched; legs and dz identical on every key
UP_L = {"LeftUpperArm": (0.62, -0.1, 0.78), "LeftLowerArm": (0.42, -0.1, 0.9), "LeftHand": (0.25, -0.1, 0.96)}
UP_L_HI = {"LeftUpperArm": (0.68, -0.1, 0.72), "LeftLowerArm": (0.5, -0.1, 0.86), "LeftHand": (0.3, -0.1, 0.95)}
key("x_a", -0.06, (0, 0.2, 0.98), (0, 0.5, 0.86), merge(FLAME, UP_L), STRAIGHT, jaw=12, skew=0, brow=(-8, -6, 0.04), scat=0.12, ph=1)
key("x_b", -0.06, (0, 0.28, 0.96), (0, 0.6, 0.8), merge(FLAME_HI, UP_L_HI), STRAIGHT, jaw=15, skew=-2, brow=(-10, -6, 0.05), scat=0.2, ph=2)
key("x_c", -0.06, ((0.04, 0.22, 0.97), 5), ((0.05, 0.52, 0.85), 6), merge(FLAME, UP_L), STRAIGHT, jaw=13, skew=2, brow=(-8, -6, 0.04), scat=0.15, ph=3)

# ---- Social idle (loop)
key("s_a", -0.1, (0, -0.34, 0.94), (0, -0.05, 1), None, KL, jaw=-2, scat=0.01, ph=1)
key("s_b", -0.1, ((0.06, -0.3, 0.95), 3), (0.2, -0.04, 0.98), None, KL, jaw=-4, skew=3, scat=0.02, ph=2)
key("s_c", -0.12, (0, -0.4, 0.92), (0, -0.08, 1.0), None, KL, jaw=1, skew=2, scat=0.03, ph=3)
key("s_d", -0.1, ((-0.06, -0.3, 0.95), -3), (-0.2, -0.04, 0.98), None, KL, jaw=-4, skew=-3, scat=0.02, ph=4)

# ---- Ready (loop)
SQ = legs((0.3, -0.5, -0.81), (0.0, 0.45, -0.89))
PUMP_DN = {"LeftUpperArm": (0.5, -0.3, -0.81), "LeftLowerArm": (0.3, -0.75, -0.58), "RightUpperArm": (-0.5, -0.3, -0.81),
           "RightLowerArm": (-0.3, -0.75, -0.58)}
PUMP_R = {**PUMP_DN, "RightLowerArm": (-0.3, -0.92, -0.1)}
PUMP_L = {**PUMP_DN, "LeftLowerArm": (0.3, -0.92, -0.1)}
key("r_a", -0.4, ((0.05, -0.3, 0.95), 4), ((0.05, -0.05, 1.0), 6), PUMP_DN, SQ, jaw=-3, brow=(12, 0, -0.03), scat=0.06, ph=1)
key("r_b", -0.22, (0, -0.28, 0.96), (0.08, -0.1, 0.99), PUMP_R, WIDE, jaw=3, brow=(-4, 4, 0.02), scat=0.1, ph=2)
key("r_c", -0.4, ((-0.05, -0.4, 0.92), -4), ((-0.05, -0.2, 0.98), -6), PUMP_L, SQ, jaw=-3, brow=(12, 0, -0.03), scat=0.06, ph=3)


def shiver(arm, amount, ph):
    pb = arm.pose.bones
    for i, bone in enumerate(poses.ORDER):
        if bone in sa.SCATTER and bone in pb:
            mult = 0.7 + 0.3 * math.sin(ph * 1.7 + i * 2.1)
            pb[bone].matrix = Matrix.Translation(Vector(sa.SCATTER[bone]) * amount * mult) @ pb[bone].matrix
            bpy.context.view_layer.update()


def apply_key(arm, name):
    k = KEYS[name]
    sf.apply_expr(arm, "pz_" + name, body="pz_" + name)
    if k["scat"] and not os.environ.get("SS_NOSCAT"):
        shiver(arm, k["scat"], k["ph"])
    return k["dz"]


S = "Skeleton"
CLIPS = dict([
    mc.clip(S, "Emote",
            [(0, "idle_a"), (10, "m_slump"), (22, "m_rise"), (34, "m_flame"), (46, "m_flame2"), (58, "m_flame"), (68, "m_chest"),
             (74, "m_chest2"), (80, "m_chest"), (86, "m_chest2"), (102, "m_bow"), (112, "m_bow"), (122, "m_up"), (132, "idle_a")],
            [(10, "Slump"), (34, "Flame"), (68, "Thump"), (80, "Thump"), (102, "Bow")], interp={22: "BACK", 68: "EXPO", 80: "EXPO"}),
    mc.clip(S, "Pose", [(0, "p_a"), (20, "p_b"), (40, "p_c"), (60, "p_a")], [(0, "Hold"), (20, "Heave")]),
    mc.clip(S, "SocialIdle", [(0, "s_a"), (24, "s_b"), (44, "s_c"), (66, "s_d"), (84, "s_c"), (102, "s_a")],
            [(24, "GlanceLeft"), (66, "GlanceRight")]),
    mc.clip(S, "Ready", [(0, "r_a"), (13, "r_b"), (26, "r_a"), (39, "r_c"), (51, "r_a")], [(0, "Squat"), (13, "PumpRight"), (39, "PumpLeft")]),
    mc.clip(S, "Mastered", [(0, "x_a"), (20, "x_b"), (40, "x_c"), (60, "x_a")], [(0, "Triumph"), (20, "Rattle")]),
])


def check_keys(arm, body):
    ac.reset_pose(arm)
    groups = ds.bone_groups(body)
    rest_hits = ds.overlaps(ds.bone_trees(body, groups))
    bad = []
    ground = ac.Ground(arm, [body])
    for name in KEYS:
        dz = apply_key(arm, name)
        ground.snap(dz)
        new = {k: n for k, n in ds.overlaps(ds.bone_trees(body, groups)).items() if k not in rest_hits}
        print(f"KEY {name:10s} new_overlaps={len(new)} " + " ".join(f"{a}/{b}={n}" for (a, b), n in sorted(new.items())))
        if new:
            bad.append(name)
    ac.reset_pose(arm)
    return bad


_bad = check_keys(bpy.data.objects["SS_Skeleton_Default_Rig"], bpy.data.objects["SS_Skeleton_Default_Body"])
print("KEYS_CLEAN" if not _bad else "KEYS_CHECK " + ",".join(_bad))
if (_bad and not os.environ.get("SS_FORCE")) or os.environ.get("SS_CHECK_ONLY"):
    raise SystemExit(1 if _bad else 0)

mc.run(S, apply_key, CLIPS, arm="SS_Skeleton_Default_Rig",
       cams=[((-4.5, -13.0, 5.6), (0, 0.2, 3.2), 50), ((-14.0, 0.0, 5.0), (0, 0.2, 3.2), 50)],
       baseline=["SS_Skeleton_Idle", "SS_Skeleton_Run", "SS_Skeleton_Carry", "SS_Skeleton_Rattle"])
