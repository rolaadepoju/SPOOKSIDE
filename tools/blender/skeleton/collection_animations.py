"""Skeleton Monster Collection clips: SocialIdle "Loose Skull", Ready "Knuckle Crack", Pose "Bone Flex".

Background Blender only; the skin .blend is opened and NEVER saved (a NEW anim .blend is written):

  bash tools/blender/run_collection_clips.sh skeleton

Same rig, DSL, bone-overlap key check, scatter shiver and joint limits as mastery_animations.py. Comic everyday moments for the rattly
knuckle-walker; no raised "flame" fist.

  SS_Skeleton_Collection_SocialIdle (loop, 3.6 s): "Loose Skull": the skull tilts and wobbles loose, both hands grab it and screw it back
      on with a twist, a jaw clack, a satisfied rib heave.
  SS_Skeleton_Collection_Ready (loop, 2.0 s): "Knuckle Crack": an interlaced-fingers stretch pushed forward, the arms snapped back and shaken loose, a big waist-led neck roll, then a springy stance.
      springy stance.
  SS_Skeleton_Collection_Pose (loop, 2.0 s): "Bone Flex": a double-biceps flex, ribs puffed out, skull tilted back, a slight bounce.
"""

import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "collection"))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "mastery"))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "presentation"))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "witch"))
sys.path.insert(0, os.path.dirname(HERE))
import bpy  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import anim_common as ac  # noqa: E402
import collection_common as cc  # noqa: E402
import deform_skeleton as ds  # noqa: E402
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


WIDE = legs((0.2, -0.4, -0.89), (0.0, 0.35, -0.93))
WIDE2 = legs((0.26, -0.45, -0.85), (0.0, 0.4, -0.92))
STRAIGHT = legs((0.12, -0.15, -0.98), (0.0, 0.18, -0.98))
RELAX = arms((0.3, -0.2, -0.93), (0.1, -0.4, -0.9))

# ---- SocialIdle: Loose Skull
# both hands cupping the skull (elbows out, forearms rising to the skull's sides)
GRAB = arms((0.88, -0.1, 0.1), (0.5, -0.3, 0.81), hand_l=(0.3, -0.25, 0.92))
GRAB_LOW = arms((0.8, -0.1, -0.2), (0.45, -0.35, 0.82), hand_l=(0.3, -0.3, 0.9))
key("cs_a", -0.1, (0, -0.34, 0.94), (0, -0.05, 1), None, KL, jaw=-2, scat=0.01, ph=1)
key("cs_loose1", -0.1, (0, -0.3, 0.95), (0.15, -0.06, 0.99), None, KL, jaw=-1, skew=6, scat=0.22, ph=2)
key("cs_loose2", -0.1, (0, -0.3, 0.95), (-0.15, -0.06, 0.99), None, KL, jaw=-3, skew=-6, scat=0.22, ph=3)
key("cs_loose3", -0.1, (0, -0.3, 0.95), (0.14, -0.04, 0.99), None, KL, jaw=6, skew=4, scat=0.22, ph=4)
key("cs_loose4", -0.1, (0, -0.3, 0.95), (-0.14, -0.04, 0.99), None, KL, jaw=-2, skew=-4, scat=0.22, ph=5)
key("cs_grab", -0.1, (0, -0.2, 0.98), (0.12, 0.0, 1.0), GRAB_LOW, KL, jaw=3, skew=0, brow=(-4, -3, 0.02), scat=0.02, ph=6)
key("cs_twist1", -0.1, (0, -0.2, 0.98), ((0.02, 0.0, 1.0), 14), GRAB, KL, jaw=2, skew=0, brow=(-6, -4, 0.03), scat=0.03, ph=7)
key("cs_twist2", -0.1, (0, -0.2, 0.98), ((0.0, 0.0, 1.0), -8), GRAB, KL, jaw=4, skew=0, brow=(-6, -4, 0.03), scat=0.03, ph=8)
key("cs_seat", -0.12, (0, -0.2, 0.98), (0, 0.0, 1.0), GRAB_LOW, KL, jaw=-2, skew=0, brow=(4, 2, 0.0), scat=0.0, ph=9)
key("cs_clack1", -0.1, (0, -0.22, 0.98), (0, 0.02, 1.0), RELAX, KL, jaw=12, skew=0, brow=(-6, -4, 0.03), scat=0.04, ph=10)
key("cs_clack2", -0.1, (0, -0.22, 0.98), (0, -0.02, 1.0), RELAX, KL, jaw=-5, skew=0, brow=(-2, -2, 0.01), scat=0.04, ph=11)
key("cs_heave", -0.04, (0, 0.06, 1.0), (0, 0.12, 0.99), arms((0.5, -0.1, -0.86), (0.2, -0.35, -0.92)), KL, jaw=3, skew=2, brow=(-4, -3, 0.02),
    scat=0.02, ph=12)
key("cs_settle", -0.1, ((-0.04, -0.3, 0.95), -3), (-0.1, -0.04, 0.99), None, KL, jaw=-3, skew=-3, scat=0.01, ph=13)

# ---- Ready: Knuckle Crack
HIPFIST = arms((0.6, -0.1, -0.79), (0.3, -0.55, -0.35))
# the interlaced-fingers stretch: both arms pushed straight forward at chest height, hands together, palms out
PUSH = {"LeftUpperArm": (0.22, -0.82, -0.52), "LeftLowerArm": (-0.14, -0.84, -0.52), "LeftHand": (-0.1, -0.9, -0.42),
        "RightUpperArm": (-0.22, -0.82, -0.52), "RightLowerArm": (0.14, -0.84, -0.52), "RightHand": (0.1, -0.9, -0.42)}
PUSH_FAR = {"LeftUpperArm": (0.2, -0.88, -0.42), "LeftLowerArm": (-0.1, -0.88, -0.46), "LeftHand": (-0.06, -0.92, -0.38),
            "RightUpperArm": (-0.2, -0.88, -0.42), "RightLowerArm": (0.1, -0.88, -0.46), "RightHand": (0.06, -0.92, -0.38)}
# shaken out loose: the forearms flap alternately
SHAKE_A = {"LeftUpperArm": (0.4, -0.2, -0.89), "LeftLowerArm": (0.25, -0.85, -0.45), "RightUpperArm": (-0.4, -0.2, -0.89),
           "RightLowerArm": (-0.2, -0.2, -0.96)}
SHAKE_B = {"LeftUpperArm": (0.4, -0.2, -0.89), "LeftLowerArm": (0.2, -0.2, -0.96), "RightUpperArm": (-0.4, -0.2, -0.89),
           "RightLowerArm": (-0.25, -0.85, -0.45)}
RELAX_ARMS = arms((0.35, -0.2, -0.91), (0.12, -0.4, -0.9))

key("cr_a", -0.26, ((0.03, -0.28, 0.96), 2), (0, -0.08, 1.0), HIPFIST, WIDE, jaw=-3, brow=(8, 4, -0.02), scat=0.03, ph=1)
key("cr_push1", -0.24, (0, 0.1, 1.0), (0, 0.55, 0.83), PUSH, WIDE, jaw=-3, skew=0, brow=(-4, 4, 0.02), scat=0.03, ph=2)
key("cr_push2", -0.3, (0, -0.06, 1.0), (0, 0.6, 0.8), PUSH_FAR, WIDE, jaw=-3, skew=0, brow=(-6, 2, 0.03), scat=0.12, ph=3)
key("cr_sha", -0.2, (0.04, -0.2, 0.98), (0.1, -0.04, 1.0), SHAKE_A, WIDE, jaw=6, skew=3, scat=0.4, ph=4)
key("cr_shb", -0.2, (-0.04, -0.2, 0.98), (-0.1, -0.04, 1.0), SHAKE_B, WIDE, jaw=6, skew=-3, scat=0.4, ph=5)
# the big neck roll: the waist leans and twists with the skull riding on it
key("cr_nr", -0.22, ((0.16, -0.26, 0.95), 16), (0.14, -0.06, 0.99), RELAX_ARMS, WIDE, jaw=2, skew=6, scat=0.05, ph=6)
key("cr_nf", -0.26, (0, -0.5, 0.86), (0, -0.04, 1.0), RELAX_ARMS, WIDE, jaw=-2, skew=0, scat=0.05, ph=7)
key("cr_nl", -0.22, ((-0.16, -0.26, 0.95), -16), (-0.14, -0.06, 0.99), RELAX_ARMS, WIDE, jaw=2, skew=-6, scat=0.05, ph=8)
key("cr_up", -0.06, (0, 0.02, 1.0), (0, 0.04, 1.0), arms((0.55, -0.2, -0.81), (0.25, -0.6, -0.5)), STRAIGHT, jaw=6, skew=0,
    brow=(-6, -4, 0.03), scat=0.05, ph=9)


# ---- Pose: Bone Flex (legs and the double-biceps arms identical on every key; the ribs, skull and dz breathe)
FLEX = arms((0.97, -0.02, 0.1), (0.3, -0.2, 0.93), hand_l=(0.12, -0.2, 0.97))
FLEX2 = arms((0.96, -0.04, 0.18), (0.26, -0.22, 0.94), hand_l=(0.1, -0.2, 0.97))
key("cp_a", -0.1, (0, 0.2, 0.98), (0, 0.38, 0.92), FLEX, WIDE, jaw=6, skew=0, brow=(-8, -6, 0.04), scat=0.05, ph=1)
key("cp_b", -0.04, (0, 0.28, 0.96), (0, 0.46, 0.88), FLEX2, WIDE, jaw=9, skew=-2, brow=(-10, -6, 0.05), scat=0.1, ph=2)
key("cp_c", -0.09, ((0.03, 0.22, 0.97), 4), ((0.04, 0.4, 0.91), 5), FLEX, WIDE, jaw=7, skew=2, brow=(-8, -6, 0.04), scat=0.06, ph=3)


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
    cc.clip(S, "SocialIdle",
            [(0, "cs_a"), (8, "cs_loose1"), (14, "cs_loose2"), (19, "cs_loose3"), (24, "cs_loose4"), (34, "cs_grab"), (44, "cs_twist1"),
             (52, "cs_twist2"), (60, "cs_seat"), (65, "cs_clack1"), (68, "cs_clack2"), (71, "cs_clack1"), (74, "cs_clack2"), (88, "cs_heave"),
             (98, "cs_settle"), (108, "cs_a")],
            [(8, "Wobble"), (34, "Grab"), (44, "Twist"), (65, "Clack"), (88, "Heave")]),
    cc.clip(S, "Ready",
            [(0, "cr_a"), (6, "cr_push1"), (14, "cr_push2"), (18, "cr_sha"), (21, "cr_shb"), (24, "cr_sha"), (27, "cr_shb"), (34, "cr_nr"),
             (40, "cr_nf"), (46, "cr_nl"), (52, "cr_up"), (60, "cr_a")],
            [(6, "Push"), (14, "Hold"), (18, "Shake"), (34, "NeckRoll"), (52, "Spring")], interp={18: "EXPO", 52: "BACK"}),
    cc.clip(S, "Pose", [(0, "cp_a"), (20, "cp_b"), (40, "cp_c"), (60, "cp_a")], [(0, "Flex"), (20, "Heave")]),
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

cc.run(S, apply_key, CLIPS, arm="SS_Skeleton_Default_Rig",
       cams=[((-4.5, -13.0, 5.6), (0, 0.2, 3.2), 50), ((-14.0, 0.0, 5.0), (0, 0.2, 3.2), 50)],
       baseline=["SS_Skeleton_Idle", "SS_Skeleton_Run", "SS_Skeleton_Carry", "SS_Skeleton_Rattle"])
