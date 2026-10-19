"""Skeleton presentation clips: Select, Ready, TopKeepers, Mastery (+ the Hub emote Bone-Rattle Dance).

Background Blender only; the skin .blend is opened and NEVER saved (a NEW anim .blend is written):

  blender -b --factory-startup art/blender/monsters/skeleton/default/SS_Skeleton_Default.blend \
      --python tools/blender/skeleton/presentation_animations.py

Writes art/blender/monsters/skeleton/anim/SS_Skeleton_Presentation_Anim.blend, the sampled JSON under
.../anim/export/ and review sheets under docs/art/skeleton/anim/. See tools/blender/presentation/anim_common.py.

Personality, "The Rattle Bruiser": a chunky, stubborn brawler. Select squares up in the knuckle stance, the jaw
chatters, the skull tilts in a challenge and one fist knocks the other palm. Ready is a boxer guard with a jaw
clack. TopKeepers is a bone-rattle victory shimmy. Mastery is a stately chest-out salute with a slow rib heave.
The Hub emote is a rhythmic Bone-Rattle Dance with the chunks shivering on the beat.

The chunks are rigid and touch at rest, so every key is checked for NEW chunk overlaps (deform_skeleton.overlaps)
and the clip build refuses to run unless that is clean (SS_FORCE=1 overrides). Shivers are small outward-only
scatter offsets (the Rattle ability's scatter helper, scaled down), never inward, so they cannot overlap.
Joint limits as the rig contract: shoulder cone 110, elbow 120, hip 40, knee 120, waist 20, neck 45; fists go
up through the elbow, never the shoulder.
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
import skeleton_animations as sa  # noqa: E402  (registers the an_* poses; main() is guarded)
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
    fit.S_POSES["pr_" + name] = body
    sf.EXPR["pr_" + name] = dict(jaw=jaw, skew=skew, brow=brow, eyes=eyes, head=(0, 0, 1))
    KEYS[name] = dict(scat=scat, ph=ph, dz=dz)


# ---- shared bookend: the shipped idle key, so every clip leaves from and returns to the Idle clip's first pose
key("idle_a", -0.1, (0, -0.34, 0.94), (0, -0.05, 1))

WIDE = legs((0.2, -0.4, -0.89), (0.0, 0.35, -0.93))
WIDE2 = legs((0.26, -0.45, -0.85), (0.0, 0.4, -0.92))
# boxer guard: elbows in front, forearms up through the elbow, fists at the jaw
GUARD = arms((0.7, -0.3, -0.65), (0.35, -0.35, 0.87))
GUARD_HI = arms((0.66, -0.35, -0.67), (0.3, -0.4, 0.87))
GUARD_LOW = arms((0.55, -0.3, -0.78), (0.3, -0.5, 0.2))

# ---- Select (The Rattle Bruiser): square up -> skull-tilt challenge with jaw chatter -> fist knocks palm -> settle
key("sel_square", -0.28, (0, -0.42, 0.91), (0, -0.12, 0.99), arms((0.55, -0.25, -0.8), (0.2, -0.45, -0.87)), WIDE,
    jaw=-4, brow=(14, 4, -0.04), scat=0.05, ph=1)
key("sel_tilt_o", -0.26, ((0.12, -0.3, 0.95), 4), ((0.1, -0.12, 0.99), 9), arms((0.56, -0.22, -0.8), (0.42, -0.25, -0.89)), WIDE,
    jaw=13, skew=2, brow=(2, 10, 0.0), eyes=(0.04, 0.0), scat=0.04, ph=2)
key("sel_tilt_c", -0.26, ((0.12, -0.32, 0.95), 4), ((0.12, -0.12, 0.99), 10), arms((0.56, -0.22, -0.8), (0.42, -0.25, -0.89)), WIDE,
    jaw=-5, skew=3, brow=(12, 10, -0.03), eyes=(0.04, -0.01), scat=0.08, ph=3)
KN_L = (0.3, -0.3, -0.9), (-0.25, -0.35, -0.9)
KN_R = (-0.3, -0.3, -0.9), (-1*(-0.25), -0.35, -0.9)
key("sel_windup", -0.3, (-0.04, -0.28, 0.96), (-0.1, -0.1, 0.99),
    arms(KN_L[0], KN_L[1], upper_r=(-0.75, 0.0, -0.65), lower_r=(-0.5, -0.6, 0.5)), WIDE2,
    jaw=-4, brow=(15, -4, -0.04), scat=0.04, ph=4)
key("sel_knock", -0.34, (0, -0.52, 0.85), (0, -0.2, 0.98), arms(KN_L[0], KN_L[1], upper_r=KN_R[0], lower_r=KN_R[1]), WIDE2,
    jaw=-6, skew=-2, brow=(18, 0, -0.05), scat=0.14, ph=5)
key("sel_knock2", -0.3, (0, -0.46, 0.88), (0, -0.15, 0.99), arms(KN_L[0], KN_L[1], upper_r=KN_R[0], lower_r=KN_R[1]), WIDE2,
    jaw=-3, skew=-2, brow=(16, 0, -0.04), scat=0.07, ph=6)
key("sel_settle", -0.18, (0, -0.37, 0.93), (0, -0.07, 1), arms((0.42, -0.32, -0.85), (0.14, -0.46, -0.88)),
    legs((0.12, -0.38, -0.92), (0.0, 0.32, -0.94)), jaw=-1, scat=0.03, ph=7)

# ---- Ready: wind into a boxer guard, jaw clacks shut, shiver, hold
key("rdy_load", -0.34, (0, -0.5, 0.86), (0, -0.2, 0.98), GUARD_LOW, WIDE2, jaw=14, brow=(4, 4, 0.0), scat=0.05, ph=1)
key("rdy_guard", -0.36, (0, -0.48, 0.87), (0, -0.22, 0.98), GUARD, WIDE2, jaw=-6, brow=(18, 0, -0.05), scat=0.12, ph=2)
key("rdy_hold_a", -0.34, (0, -0.46, 0.89), (0, -0.2, 0.98), GUARD_HI, WIDE2, jaw=-4, brow=(18, 2, -0.05), scat=0.05, ph=3)
key("rdy_hold_b", -0.36, (0.02, -0.5, 0.86), (0.02, -0.22, 0.98), GUARD, WIDE2, jaw=-5, brow=(18, -2, -0.05), scat=0.07, ph=4)

# ---- TopKeepers: bone-rattle victory shimmy. Alternating pumps, hip sway, laughing jaw, bobbing skull
PUMP_L = arms((0.55, -0.45, 0.15), (0.3, -0.3, 0.9), upper_r=(-0.5, -0.15, -0.85), lower_r=(-0.3, -0.25, -0.92))
PUMP_R = arms((0.5, -0.15, -0.85), (0.3, -0.25, -0.92), upper_r=(-0.55, -0.45, 0.15), lower_r=(-0.3, -0.3, 0.9))
key("top_a", -0.14, ((0.14, -0.18, 0.97), -6), ((0.0, -0.1, 1.0), 0), PUMP_L,
    legs((0.22, -0.2, -0.95), (0.0, 0.28, -0.96), upper_r=(-0.04, -0.3, -0.95), lower_r=(0, 0.3, -0.95)),
    jaw=16, skew=-6, brow=(-4, -8, 0.03), eyes=(-0.03, 0.03), scat=0.1, ph=1)
key("top_dip_a", -0.34, (0.03, -0.3, 0.95), ((0.04, -0.08, 1.0), 2), arms((0.45, -0.3, -0.84), (0.12, -0.45, -0.88)),
    legs((0.14, -0.4, -0.9), (0.0, 0.35, -0.93), upper_r=(-0.14, -0.4, -0.9), lower_r=(0, 0.35, -0.93)),
    jaw=4, skew=0, brow=(2, 0, 0.0), scat=0.03, ph=2)
key("top_b", -0.14, ((-0.14, -0.18, 0.97), 6), ((0.0, -0.1, 1.0), 0), PUMP_R,
    legs((0.04, -0.3, -0.95), (0, 0.3, -0.95), upper_r=(-0.22, -0.2, -0.95), lower_r=(0, 0.28, -0.96)),
    jaw=16, skew=6, brow=(-4, 8, 0.03), eyes=(0.03, 0.03), scat=0.1, ph=3)
key("top_dip_b", -0.34, (-0.03, -0.3, 0.95), ((-0.04, -0.08, 1.0), -2), arms((0.45, -0.3, -0.84), (0.12, -0.45, -0.88)),
    legs((0.14, -0.4, -0.9), (0.0, 0.35, -0.93), upper_r=(-0.14, -0.4, -0.9), lower_r=(0, 0.35, -0.93)),
    jaw=4, skew=0, brow=(2, 0, 0.0), scat=0.03, ph=4)

# ---- Mastery: chest out, slow rib heave, right fist raised in a salute, skull tilted up, jaw slightly open
MP_LEGS = legs((0.1, -0.12, -0.99), (0.0, 0.12, -0.99))
LEFT_FIST = {"LeftUpperArm": (0.42, -0.05, -0.9), "LeftLowerArm": (0.12, -0.3, -0.95)}
key("mast_proud", -0.04, (0, 0.14, 0.99), (0, 0.08, 1), arms((0.42, -0.05, -0.9), (0.12, -0.3, -0.95)), MP_LEGS,
    jaw=-1, brow=(4, 0, 0.01))
key("mast_rise", -0.04, (0, 0.2, 0.98), (0, 0.18, 0.98),
    merge(LEFT_FIST, {"RightUpperArm": (-0.55, -0.4, -0.72), "RightLowerArm": (-0.2, -0.85, 0.2)}), MP_LEGS,
    jaw=3, brow=(0, -4, 0.02))
key("mast_salute", -0.04, (0, 0.24, 0.97), (0, 0.36, 0.93),
    merge(LEFT_FIST, {"RightUpperArm": (-0.7, -0.35, 0.1), "RightLowerArm": (-0.22, -0.12, 0.97), "RightHand": (-0.1, -0.1, 0.99)}),
    MP_LEGS, jaw=8, skew=-3, brow=(-6, -6, 0.04), eyes=(-0.03, 0.03), scat=0.03, ph=1)
key("mast_heave", -0.02, (0, 0.3, 0.95), (0, 0.42, 0.91),
    merge(LEFT_FIST, {"RightUpperArm": (-0.7, -0.35, 0.12), "RightLowerArm": (-0.2, -0.1, 0.97), "RightHand": (-0.1, -0.1, 0.99)}),
    MP_LEGS, jaw=10, skew=-3, brow=(-8, -6, 0.05), eyes=(-0.03, 0.04), scat=0.05, ph=2)
key("mast_lower", -0.04, (0, 0.18, 0.98), (0, 0.14, 0.99),
    merge(LEFT_FIST, {"RightUpperArm": (-0.55, -0.35, -0.75), "RightLowerArm": (-0.2, -0.8, 0.3)}), MP_LEGS,
    jaw=1, brow=(2, 0, 0.0))


# ---- Emote: Bone-Rattle Dance. Hip sway on a beat, alternating arm swings, skull bobbing, shiver pulses on the beat
def dance(name, side, dz, scat, ph, jaw, big=False):
    s = side
    lean = (0.14 * s, -0.2, 0.95)
    up = (0.5, -0.45, 0.45 if big else 0.3)
    swing_hi = (0.35, -0.55, 0.78)
    if s > 0:  # character-left arm swings up, right arm swings back
        a = arms((0.4, -0.25, -0.88), (0.12, -0.45, -0.88), upper_r=(-0.65, 0.1, -0.75), lower_r=(-0.35, 0.2, -0.9))
        a = merge(a, {"LeftUpperArm": up, "LeftLowerArm": swing_hi})
    else:
        a = arms((0.65, 0.1, -0.75), (0.35, 0.2, -0.9), upper_r=(-up[0], up[1], up[2]), lower_r=(-swing_hi[0], swing_hi[1], swing_hi[2]))
    lg = legs((0.22 if s > 0 else 0.04, -0.3, -0.93), (0, 0.32, -0.95),
              upper_r=(-0.04 if s > 0 else -0.22, -0.3, -0.93), lower_r=(0, 0.32, -0.95))
    key(name, dz, (lean, 8 * s), ((0.0, -0.1, 1.0), 0), a, lg, jaw=jaw, skew=5 * s,
        brow=(-2, 6 * s, 0.02), eyes=(0.03 * s, 0.02), scat=scat, ph=ph)


dance("dn_a", 1, -0.22, 0.1, 1, 8)
dance("dn_a_up", 1, -0.1, 0.03, 2, 3)
dance("dn_b", -1, -0.22, 0.1, 3, 8)
dance("dn_b_up", -1, -0.1, 0.03, 4, 3)
dance("dn_a_big", 1, -0.3, 0.14, 5, 14, True)
dance("dn_b_big", -1, -0.3, 0.14, 6, 14, True)
key("dn_prep", -0.3, (0, -0.4, 0.92), (0, -0.1, 1), arms((0.5, -0.3, -0.8), (0.12, -0.5, -0.85)), WIDE, jaw=6, scat=0.05, ph=7)
key("dn_final", -0.3, (0, 0.05, 1), (0, 0.25, 0.97),
    arms((0.8, -0.2, -0.55), (0.4, -0.5, 0.0), upper_r=(-0.8, -0.2, -0.55), lower_r=(-0.4, -0.5, 0.0)), WIDE,
    jaw=22, brow=(-10, 0, 0.06), eyes=(0.0, 0.04), scat=0.12, ph=8)
key("dn_clack", -0.26, (0, -0.28, 0.96), (0, -0.12, 0.99), arms((0.45, -0.3, -0.84), (0.12, -0.46, -0.88)), WIDE,
    jaw=-6, brow=(16, 3, -0.04), scat=0.1, ph=9)
key("dn_settle", -0.15, (0, -0.36, 0.93), (0, -0.06, 1), arms((0.42, -0.34, -0.84), (0.12, -0.46, -0.88)),
    legs((0.1, -0.36, -0.93), (0, 0.3, -0.95)), jaw=-1, scat=0.02, ph=10)


def shiver(arm, amount, ph):
    """The Rattle scatter helper at a small scale. Outward-only (children inherit), per-bone amplitudes vary with ph."""
    pb = arm.pose.bones
    for i, bone in enumerate(poses.ORDER):
        if bone in sa.SCATTER and bone in pb:
            mult = 0.7 + 0.3 * math.sin(ph * 1.7 + i * 2.1)
            pb[bone].matrix = Matrix.Translation(Vector(sa.SCATTER[bone]) * amount * mult) @ pb[bone].matrix
            bpy.context.view_layer.update()


def apply_key(arm, name):
    k = KEYS[name]
    sf.apply_expr(arm, "pr_" + name, body="pr_" + name)
    if k["scat"] and not os.environ.get("SS_NOSCAT"):
        shiver(arm, k["scat"], k["ph"])
    return k["dz"]


CLIPS = {
    "SS_Skeleton_Select": {
        "loop": True,
        "keys": [(0, "idle_a"), (9, "sel_square"), (19, "sel_tilt_o"), (23, "sel_tilt_c"), (27, "sel_tilt_o"), (31, "sel_tilt_c"),
                 (40, "sel_windup"), (45, "sel_knock"), (50, "sel_knock2"), (60, "sel_settle"), (72, "idle_a")],
        "markers": [(9, "SquareUp"), (19, "Challenge"), (45, "Knock")],
        "interp": {45: "EXPO"},
    },
    "SS_Skeleton_Ready": {
        "loop": False,
        "keys": [(0, "idle_a"), (7, "rdy_load"), (12, "rdy_guard"), (17, "rdy_hold_a"), (23, "rdy_hold_b"), (30, "rdy_hold_a"),
                 (42, "idle_a")],
        "markers": [(7, "Load"), (12, "Clack"), (17, "Hold")],
        "interp": {12: "EXPO"},
    },
    "SS_Skeleton_TopKeepers": {
        "loop": True,
        "keys": [(0, "top_a"), (12, "top_dip_a"), (24, "top_b"), (36, "top_dip_b"), (48, "top_a")],
        "markers": [(0, "Pump"), (24, "Pump")],
    },
    "SS_Skeleton_Mastery": {
        "loop": True,
        "keys": [(0, "mast_proud"), (22, "mast_rise"), (44, "mast_salute"), (60, "mast_heave"), (76, "mast_lower"), (90, "mast_proud")],
        "markers": [(22, "Rise"), (44, "Salute"), (76, "Lower")],
    },
}
EMOTES = {
    "SS_Skeleton_Emote_BoneRattleDance": {
        "loop": False,
        "keys": [(0, "idle_a"), (10, "dn_prep"), (20, "dn_a"), (26, "dn_a_up"), (32, "dn_b"), (38, "dn_b_up"), (44, "dn_a"),
                 (50, "dn_a_up"), (56, "dn_b"), (62, "dn_b_up"), (70, "dn_a_big"), (78, "dn_b_big"), (86, "dn_final"),
                 (92, "dn_clack"), (102, "dn_settle"), (112, "idle_a")],
        "markers": [(20, "BeatA"), (32, "BeatB"), (44, "BeatA"), (56, "BeatB"), (70, "BigA"), (78, "BigB"), (92, "Clack")],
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
    "emotes": EMOTES,
    "cams": [((-4.5, -13.0, 5.6), (0, 0.2, 3.2), 50), ((-14.0, 0.0, 5.0), (0, 0.2, 3.2), 50)],
    "sheets": {
        "SS_Skeleton_Select": [0, 9, 19, 23, 40, 45, 60],
        "SS_Skeleton_Ready": [0, 7, 12, 17, 23, 42],
        "SS_Skeleton_TopKeepers": [0, 12, 24, 36],
        "SS_Skeleton_Mastery": [0, 22, 44, 60, 76],
        "SS_Skeleton_Emote_BoneRattleDance": [0, 10, 20, 32, 70, 78, 86, 92],
    },
    "baseline_blend": os.path.join(spooky_rig.REPO, "art", "blender", "monsters", "skeleton", "default", "SS_Skeleton_Default_Anim.blend"),
    "baseline_clips": ["SS_Skeleton_Idle", "SS_Skeleton_Run", "SS_Skeleton_Carry", "SS_Skeleton_Rattle"],
    "tile": (240, 320),
}
ac.run(CFG)
