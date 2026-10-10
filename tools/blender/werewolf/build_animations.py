"""Werewolf Pass H: custom idle, locomotion (lope) and Pounce clips, keyed on the gameplay rig.

Background Blender only:
  blender -b --factory-startup art/blender/monsters/werewolf/default/SS_Werewolf_Default.blend \
      --python tools/blender/werewolf/build_animations.py

Writes art/blender/monsters/werewolf/default/SS_Werewolf_Default_Anim.blend (the skin .blend is
never saved here) and frame strips to art/renders/werewolf/h1_<clip>.png.

Timing (30 fps) conforms to the server-authoritative greybox values (SimConfig.ABILITIES.wolf on
greybox/monster-abilities): WINDUP 0.15 s, DURATION 0.35 s. Animation never drives gameplay; the
markers are presentation-only (rig contract section 18 names).

Pounce: anticipation f0-4 (inside the 0.15 s windup) -> AttackRelease f5 -> flight f5-15 (0.35 s)
-> Impact f16 -> follow-through f16-21 -> Recovery f22-34.
"""

import math
import os
import sys

import bpy
from mathutils import Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.dirname(HERE))
import poses  # noqa: E402
import render_review as rr  # noqa: E402
import spooky_rig  # noqa: E402

FPS = 30
OUT = os.path.join(spooky_rig.REPO, "art", "blender", "monsters", "werewolf", "default", "SS_Werewolf_Default_Anim.blend")
arms, legs, merge, face, mirror = poses.arms, poses.legs, poses.merge, poses.face, poses.mirror

# ---- extra key poses (same world-direction convention as poses.py) ------------------------------

HUNCH = {"UpperTorso": (0, -0.18, 0.98), "Head": (0, -0.22, 0.975)}
EXTRA = {
    # idle: a heavy breathing loop; hunched, paws loose, tail and ears alive (secondary motion)
    "idle_a": merge(HUNCH, arms((0.22, -0.12, -0.97), (0.08, -0.38, -0.92)),
                    {"X_Tail_01": (0.15, 0.85, -0.5), "X_Tail_02": (0.25, 0.9, -0.35)}, face(jaw=3, brow=-0.3, ears=0.3)),
    "idle_b": merge({"__root__": ((0, 0, 0.06), 0), "UpperTorso": (0, -0.1, 0.995), "Head": (0.06, -0.3, 0.95)},
                    arms((0.25, -0.1, -0.96), (0.1, -0.3, -0.95)),
                    {"X_Tail_01": (-0.15, 0.85, -0.5), "X_Tail_02": (-0.25, 0.9, -0.35)}, face(jaw=6, brow=-0.1, ears=0.6)),
    # lope (round 2, Roblox playback): a bounding 16-frame lope. Per side: contact (lead leg
    # reaching far forward), down (body at its lowest, foot under the hip, the other leg tucked),
    # push-off (lead leg extended back, the other reaching forward in suspension). The planted
    # foot travels ~2.6 studs in 6 frames, so playback is speed-matched (WerewolfAnim
    # RUN_REFERENCE) instead of pedalling. Opposite arm swings big; the tail whips up on the drop.
    "run_contact_l": merge({"__root__": ((0, 0, -0.34), 0), "UpperTorso": (0, -0.5, 0.87), "Head": (0, -0.28, 0.96), "X_Tail_01": (0, 0.95, 0.1)},
                           legs((0.05, -0.74, -0.67), (0, -0.2, -0.98), upper_r=(-0.05, 0.62, -0.78), lower_r=(0, 0.92, -0.38)),
                           arms((0.25, 0.6, -0.75), (0.2, 0.25, -0.95), upper_r=(-0.25, -0.7, -0.67), lower_r=(-0.2, -0.9, -0.4)),
                           face(jaw=10, brow=-0.8, ears=-0.5)),
    "run_down_l": merge({"__root__": ((0, 0, -0.06), 0), "UpperTorso": (0, -0.56, 0.83), "Head": (0, -0.22, 0.97), "X_Tail_01": (0, 0.88, 0.45)},
                        legs((0.05, -0.1, -0.99), (0, 0.25, -0.97), upper_r=(-0.05, -0.25, -0.97), lower_r=(0, 0.85, -0.53)),
                        arms((0.25, 0.1, -0.96), (0.2, -0.25, -0.95), upper_r=(-0.25, -0.15, -0.95), lower_r=(-0.2, -0.45, -0.87)),
                        face(jaw=12, brow=-0.8, ears=-0.6)),
    "run_push_l": merge({"__root__": ((0, 0, 0.12), 0), "UpperTorso": (0, -0.42, 0.91), "Head": (0, -0.3, 0.95), "X_Tail_01": (0, 0.9, -0.25)},
                        legs((0.05, 0.62, -0.78), (0, 0.88, -0.47), upper_r=(-0.05, -0.7, -0.71), lower_r=(0, -0.2, -0.98)),
                        arms((0.25, -0.65, -0.72), (0.2, -0.85, -0.5), upper_r=(-0.25, 0.55, -0.8), lower_r=(-0.2, 0.2, -0.96)),
                        face(jaw=8, brow=-0.8, ears=-0.5)),
}


def mirror_pose(spec):
    out = {}
    swap = {"Left": "Right", "Right": "Left"}
    for bone, value in spec.items():
        if bone.startswith("__"):
            out[bone] = value
            continue
        name = bone
        for a, b in swap.items():
            if bone.startswith(a):
                name = b + bone[len(a):]
        if isinstance(value, tuple) and len(value) == 2 and isinstance(value[0], tuple):
            out[name] = (mirror(value[0]), -value[1])
        else:
            out[name] = mirror(value) if not bone.startswith("X_Tail") else (-value[0], value[1], value[2])
    return out


for _key in ("run_contact", "run_down", "run_push"):
    EXTRA[_key + "_r"] = mirror_pose(EXTRA[_key + "_l"])
poses.POSES.update(EXTRA)

# Hitbox honesty: the server moves the HumanoidRootPart through the Pounce, so the clip may only
# add a small horizontal lean on top (<= 0.35 studs); the still key poses in poses.py exaggerate
# travel for silhouette review and must not be baked into the clip as-is.
MAX_ROOT_DRIFT = 0.35
for name in [n for n in poses.POSES if n.startswith("pounce_")]:
    spec = dict(poses.POSES[name])
    root = spec.get("__root__")
    if root:
        (x, y, z), rest = root[0], root[1:]
        clamp = lambda v: max(-MAX_ROOT_DRIFT, min(MAX_ROOT_DRIFT, v))
        spec["__root__"] = ((clamp(x), clamp(y), z), *rest)
        poses.POSES["clip_" + name] = spec

CLIPS = {
    "SS_Werewolf_Idle": {"loop": True, "keys": [(0, "idle_a"), (36, "idle_b"), (72, "idle_a")], "markers": []},
    "SS_Werewolf_Run": {"loop": True, "keys": [(0, "run_contact_l"), (3, "run_down_l"), (6, "run_push_l"), (8, "run_contact_r"),
                                                (11, "run_down_r"), (14, "run_push_r"), (16, "run_contact_l")],
                        "markers": [(0, "Footstep"), (8, "Footstep")]},
    "SS_Werewolf_Carry": {"loop": True, "keys": [(0, "carry"), (36, "carry_b"), (72, "carry")], "markers": []},
    "SS_Werewolf_Pounce": {"loop": False, "keys": [
        (0, "rest"), (4, "clip_pounce_anticipation"), (6, "clip_pounce_launch"), (11, "clip_pounce_flight"), (16, "clip_pounce_impact"),
        (21, "clip_pounce_recover"), (34, "idle_a")],
        "markers": [(0, "WindupStart"), (5, "AttackRelease"), (5, "TrailOn"), (16, "Impact"), (16, "CameraImpulse"), (17, "TrailOff"), (22, "Recovery")]},
}


def key_pose(armature, name, frame):
    poses.apply(name, armature)
    for pb in armature.pose.bones:
        pb.rotation_mode = "QUATERNION"
        pb.keyframe_insert("location", frame=frame)
        pb.keyframe_insert("rotation_quaternion", frame=frame)


def build_clip(armature, clip, spec):
    action = bpy.data.actions.new(clip)
    action.use_fake_user = True
    armature.animation_data_create()
    armature.animation_data.action = action
    for frame, pose in spec["keys"]:
        key_pose(armature, pose, frame)
    # snappy interpolation for the attack, smooth for loops
    for fc in fcurves(action):
        for kp in fc.keyframe_points:
            kp.interpolation = "BEZIER"
            kp.easing = "AUTO"
        if spec["loop"]:
            mod = fc.modifiers.new("CYCLES")
    if clip == "SS_Werewolf_Pounce":
        for fc in fcurves(action):
            for kp in fc.keyframe_points:
                if kp.co.x in (6, 11):  # launch/flight: fast in, slow out
                    kp.interpolation = "BACK" if kp.co.x == 6 else "BEZIER"
                if kp.co.x == 16:  # impact: hard stop
                    kp.interpolation = "CONSTANT"
                if kp.co.x == 17:
                    kp.interpolation = "BEZIER"
    for frame, label in spec["markers"]:
        m = action.pose_markers.new(label)
        m.frame = frame
    action.frame_range = (spec["keys"][0][0], spec["keys"][-1][0])
    return action


def fcurves(action):
    """Blender 4.4+ layered actions keep curves in channelbags; older ones on action.fcurves."""
    if hasattr(action, "fcurves") and len(getattr(action, "fcurves", [])):
        return list(action.fcurves)
    out = []
    for layer in getattr(action, "layers", []):
        for strip in layer.strips:
            for bag in strip.channelbags:
                out.extend(bag.fcurves)
    return out


def strip(armature, action, frames, prefix, view="side"):
    armature.animation_data.action = action
    paths = []
    for f in frames:
        bpy.context.scene.frame_set(f)
        rr.render_views(f"{prefix}_f{f:02d}", [view])
        paths.append(os.path.join(rr.RENDERS, f"{prefix}_f{f:02d}_{view}.png"))
    return paths


def main():
    if not bpy.app.background:
        raise SystemExit("build_animations.py: run in background Blender only")
    scene = bpy.context.scene
    scene.render.fps = FPS
    armature = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    actions = {clip: build_clip(armature, clip, spec) for clip, spec in CLIPS.items()}
    for pb in armature.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True)
    print("SAVED", OUT)
    rr.preview_colors()
    sheets = {
        "pounce": strip(armature, actions["SS_Werewolf_Pounce"], [0, 4, 6, 9, 13, 16, 19, 24, 34], "h1_pounce"),
        "run": strip(armature, actions["SS_Werewolf_Run"], [0, 2, 3, 5, 6, 8, 11, 14], "h1_run"),
        "idle": strip(armature, actions["SS_Werewolf_Idle"], [0, 18, 36, 54], "h1_idle", view="34"),
    }
    for name, paths in sheets.items():
        print("STRIP", name, ";".join(paths))


main()
