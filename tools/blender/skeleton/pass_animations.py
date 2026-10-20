"""Skeleton Midnight Mail pass clips: the emote Return to Sender, the READY animation Night Sorting and the result pose
Parcel Presented.

Background Blender only; the skin .blend is opened and NEVER saved (a NEW anim .blend is written):

  blender -b --factory-startup art/blender/monsters/skeleton/default/SS_Skeleton_Default.blend \
      --python tools/blender/skeleton/pass_animations.py

Writes art/blender/monsters/skeleton/anim/SS_Skeleton_Pass_Anim.blend, the sampled JSON .../anim/export/SS_Skeleton_Pass_Clips.json
and review sheets under docs/art/battle_pass/clips/skeleton/. Same rig, DSL, joint limits and chunk-overlap check as
presentation_animations.py (the clip build refuses to run on a key that overlaps new chunks; SS_FORCE=1 overrides).

  SS_Skeleton_Emote_ReturnToSender (once, 4.9 s, Action): takes an invisible parcel, inspects it, shakes the skull and clacks the
      jaw, slams a stamp down (the body drops, the chunks shiver on the impact) and throws it away over the shoulder.
  SS_Skeleton_Ready_NightSorting (loops, Action2): the night shift at the sorting frame: the fists take parcels and push them
      into the slots left and right, the skull following each, the jaw clacking.
  SS_Skeleton_Pose_ParcelPresented (loops as a hold, Action2): both fists offering a parcel forward, skull up and proud, a
      slow rib heave and a faint shiver.
"""

import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "presentation"))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "witch"))
sys.path.insert(0, os.path.dirname(HERE))
import bpy  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import anim_common as ac  # noqa: E402
import deform_skeleton as ds  # noqa: E402
import skeleton_animations as sa  # noqa: E402
import skeleton_face as sf  # noqa: E402
import skeleton_rigfit as fit  # noqa: E402
import spooky_rig  # noqa: E402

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
    body = merge(a or IDLE_ARMS, l or KL, {"__root__": ((0, 0, dz), 0), "UpperTorso": torso, "Head": head}, extra or {})
    fit.S_POSES["pz_" + name] = body
    sf.EXPR["pz_" + name] = dict(jaw=jaw, skew=skew, brow=brow, eyes=eyes, head=(0, 0, 1))
    KEYS[name] = dict(scat=scat, ph=ph, dz=dz)


# shared bookend: the shipped idle key
key("idle_a", -0.1, (0, -0.34, 0.94), (0, -0.05, 1))

WIDE = legs((0.2, -0.4, -0.89), (0.0, 0.35, -0.93))
WIDE2 = legs((0.26, -0.45, -0.85), (0.0, 0.4, -0.92))
SQUAT = legs((0.3, -0.5, -0.81), (0.0, 0.45, -0.89))

# ---- Emote: Return to Sender
HOLD = arms((0.6, -0.2, -0.77), (0.5, -0.65, -0.3))  # both fists forward at belly height, carrying a parcel
LIFT = arms((0.62, -0.25, -0.74), (0.5, -0.55, 0.3))  # the parcel brought up to the skull
key("rts_receive", -0.26, (0, -0.4, 0.92), (0, -0.3, 0.95), HOLD, WIDE, jaw=-2, brow=(10, 4, -0.02), scat=0.03, ph=1)
key("rts_inspect", -0.24, (0, -0.34, 0.94), ((0.06, -0.2, 0.98), 6), LIFT, WIDE, jaw=3, skew=2, brow=(16, -6, -0.03), scat=0.02, ph=2)
key("rts_no_l", -0.24, ((0.1, -0.3, 0.95), 4), ((0.05, -0.06, 0.99), 8), HOLD, WIDE, jaw=0, skew=3, brow=(4, 8, 0.0), scat=0.05, ph=3)
key("rts_no_r", -0.24, ((-0.1, -0.3, 0.95), -4), ((-0.1, -0.06, 0.99), -14), HOLD, WIDE, jaw=-4, skew=-6, brow=(14, 8, -0.04), scat=0.08, ph=4)
key("rts_no_l2", -0.24, ((0.1, -0.3, 0.95), 4), ((0.08, -0.06, 0.99), 10), HOLD, WIDE, jaw=3, skew=5, brow=(4, 8, 0.0), scat=0.04, ph=5)
# stamp: the right fist rises overhead, then slams down onto the parcel in the left hand
STAMP_UP = merge(HOLD,
                 {"RightUpperArm": (-0.7, -0.35, 0.1), "RightLowerArm": (-0.22, -0.12, 0.97), "RightHand": (-0.1, -0.1, 0.99)})
STAMP_DOWN = merge(HOLD,
                   {"RightUpperArm": (-0.45, -0.6, -0.65), "RightLowerArm": (-0.3, -0.85, -0.4)})
key("rts_windup", -0.2, (0, 0.06, 1.0), (0, 0.14, 0.99), STAMP_UP, WIDE, jaw=8, skew=-2, brow=(-6, -4, 0.04), scat=0.02, ph=6)
key("rts_stamp", -0.48, (0, -0.56, 0.83), (0, -0.3, 0.95), STAMP_DOWN, WIDE2, jaw=-7, skew=0, brow=(20, 0, -0.06), scat=0.16, ph=7)
key("rts_stamp2", -0.4, (0, -0.46, 0.89), (0, -0.2, 0.98), STAMP_DOWN, WIDE2, jaw=-4, brow=(16, 0, -0.04), scat=0.08, ph=8)
# throw: both fists swing up and away over the right shoulder, the skull tracks the parcel
THROW_A = arms((0.62, -0.25, -0.74), (0.5, -0.55, 0.3), upper_r=(-0.85, 0.1, 0.1), lower_r=(-0.7, 0.2, 0.6))
THROW_B = arms((0.62, -0.2, -0.76), (0.55, -0.5, -0.3), upper_r=(-0.7, -0.45, 0.35), lower_r=(-0.6, -0.55, 0.55))
key("rts_throw_back", -0.3, ((-0.1, 0.1, 0.99), -8), ((-0.1, 0.06, 0.99), -14), THROW_A, WIDE2, jaw=6, skew=-3, brow=(8, 6, 0.0), scat=0.05, ph=9)
key("rts_throw", -0.14, ((0.1, -0.34, 0.93), 8), ((0.1, -0.2, 0.97), 8), THROW_B, WIDE, jaw=4, skew=4, brow=(-4, 6, 0.03), scat=0.12, ph=10)
key("rts_follow", -0.1, ((0.06, -0.2, 0.98), 4), ((0.06, 0.05, 1.0), 6), arms((0.6, -0.2, -0.77), (0.55, -0.5, -0.3)), WIDE, jaw=2, brow=(-6, 0, 0.04), scat=0.03, ph=11)
key("rts_dust", -0.2, (0, -0.3, 0.95), (0, -0.1, 1), arms((0.62, -0.25, -0.74), (0.5, -0.5, 0.2)),
    WIDE, jaw=-5, brow=(14, 2, -0.03), scat=0.07, ph=12)

# ---- Ready: Night Sorting (loops). left fist takes, right fist slots, alternating; skull follows
SLOT_R = arms((0.55, -0.35, -0.75), (0.4, -0.7, -0.3), upper_r=(-0.82, -0.12, -0.56), lower_r=(-0.7, -0.35, 0.0))
SLOT_L = arms((0.82, -0.12, -0.56), (0.7, -0.35, 0.0), upper_r=(-0.55, -0.35, -0.75), lower_r=(-0.4, -0.7, -0.3))
key("ns_take_l", -0.3, ((0.04, -0.34, 0.94), 4), ((0.08, -0.2, 0.97), 8), arms((0.6, -0.25, -0.74), (0.5, -0.5, 0.2), upper_r=(-0.55, -0.35, -0.75), lower_r=(-0.4, -0.65, -0.3)),
    WIDE2, jaw=-3, brow=(14, 4, -0.03), scat=0.03, ph=1)
key("ns_slot_r", -0.34, ((-0.12, -0.38, 0.92), -10), ((-0.04, -0.1, 0.99), -6), SLOT_R, WIDE2, jaw=-1, skew=0, brow=(14, 0, -0.03), scat=0.06, ph=2)
key("ns_take_r", -0.3, ((-0.04, -0.34, 0.94), -4), ((-0.08, -0.2, 0.97), -8), arms((0.55, -0.35, -0.75), (0.4, -0.65, -0.3), upper_r=(-0.6, -0.25, -0.74), lower_r=(-0.5, -0.5, 0.2)),
    WIDE2, jaw=-3, brow=(14, 4, -0.03), scat=0.03, ph=3)
key("ns_slot_l", -0.34, ((0.12, -0.38, 0.92), 10), ((0.04, -0.1, 0.99), 6), SLOT_L, WIDE2, jaw=-1, skew=0, brow=(14, 0, -0.03), scat=0.06, ph=4)

# ---- Result pose: Parcel Presented (loops as a hold). both fists offer the parcel, skull proud, slow heave
OFFER = arms((0.6, -0.25, -0.74), (0.5, -0.55, 0.05))
OFFER_HI = arms((0.6, -0.28, -0.7), (0.5, -0.6, 0.12))
key("pp_a", -0.12, (0, 0.04, 1.0), (0, 0.1, 0.99), OFFER, legs((0.1, -0.2, -0.97), (0.0, 0.22, -0.97)), jaw=2, brow=(2, 0, 0.0), scat=0.01, ph=1)
key("pp_b", -0.08, (0, 0.1, 0.99), (0, 0.16, 0.98), OFFER_HI, legs((0.1, -0.2, -0.97), (0.0, 0.22, -0.97)), jaw=4, skew=-2, brow=(0, -2, 0.02), scat=0.03, ph=2)
key("pp_c", -0.1, (0, 0.06, 1.0), ((0.04, 0.12, 0.99), 3), OFFER, legs((0.1, -0.2, -0.97), (0.0, 0.22, -0.97)), jaw=3, skew=2, brow=(2, 0, 0.0), scat=0.02, ph=3)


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


CLIPS = {
    "SS_Skeleton_Emote_ReturnToSender": {
        "loop": False,
        "keys": [(0, "idle_a"), (10, "rts_receive"), (22, "rts_inspect"), (30, "rts_no_l"), (36, "rts_no_r"), (42, "rts_no_l2"),
                 (50, "rts_inspect"), (60, "rts_windup"), (66, "rts_stamp"), (72, "rts_stamp2"), (80, "rts_windup"), (85, "rts_stamp"),
                 (92, "rts_stamp2"), (100, "rts_throw_back"), (108, "rts_throw"), (118, "rts_follow"), (128, "rts_dust"),
                 (138, "rts_dust"), (148, "idle_a")],
        "markers": [(10, "Receive"), (30, "Refuse"), (66, "Stamp"), (85, "Stamp"), (108, "Throw"), (128, "Dust")],
        "interp": {66: "EXPO", 85: "EXPO", 108: "EXPO"},
    },
    "SS_Skeleton_Ready_NightSorting": {
        "loop": True,
        "keys": [(0, "ns_take_l"), (14, "ns_slot_r"), (30, "ns_take_r"), (44, "ns_slot_l"), (60, "ns_take_l")],
        "markers": [(0, "Take"), (14, "SlotRight"), (30, "Take"), (44, "SlotLeft")],
    },
    "SS_Skeleton_Pose_ParcelPresented": {
        "loop": True,
        "keys": [(0, "pp_a"), (22, "pp_b"), (40, "pp_c"), (60, "pp_a")],
        "markers": [(0, "Present"), (22, "Hold")],
    },
}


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
        print(f"KEY {name:14s} new_overlaps={len(new)} " + " ".join(f"{a}/{b}={n}" for (a, b), n in sorted(new.items())))
        if new:
            bad.append(name)
    ac.reset_pose(arm)
    return bad


arm_obj = bpy.data.objects["SS_Skeleton_Default_Rig"]
body_obj = bpy.data.objects["SS_Skeleton_Default_Body"]
_bad = check_keys(arm_obj, body_obj)
print("KEYS_CLEAN" if not _bad else "KEYS_CHECK " + ",".join(_bad))
if (_bad and not os.environ.get("SS_FORCE")) or os.environ.get("SS_CHECK_ONLY"):
    raise SystemExit(1 if _bad else 0)

CFG = {
    "monster": "Skeleton",
    "lower": "skeleton",
    "arm": "SS_Skeleton_Default_Rig",
    "bodies": ["SS_Skeleton_Default_Body"],
    "apply_key": apply_key,
    "clips": CLIPS,
    "blend_name": "SS_Skeleton_Pass_Anim.blend",
    "pres_json": "SS_Skeleton_Pass_Clips.json",
    "docs_dir": os.path.join(spooky_rig.REPO, "docs", "art", "battle_pass", "clips", "skeleton"),
    "validation_name": "pass_validation.json",
    "cams": [((-4.5, -13.0, 5.6), (0, 0.2, 3.2), 50), ((-14.0, 0.0, 5.0), (0, 0.2, 3.2), 50)],
    "sheets": {
        "SS_Skeleton_Emote_ReturnToSender": [0, 10, 22, 30, 36, 60, 66, 100, 108, 128],
        "SS_Skeleton_Ready_NightSorting": [0, 14, 30, 44],
        "SS_Skeleton_Pose_ParcelPresented": [0, 22, 40],
    },
    "baseline_blend": os.path.join(spooky_rig.REPO, "art", "blender", "monsters", "skeleton", "default", "SS_Skeleton_Default_Anim.blend"),
    "baseline_clips": ["SS_Skeleton_Idle", "SS_Skeleton_Run", "SS_Skeleton_Carry", "SS_Skeleton_Rattle"],
    "tile": (320, 420),
}
ac.run(CFG)
