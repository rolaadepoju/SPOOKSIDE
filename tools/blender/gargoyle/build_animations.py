"""Gargoyle animation clips on the 20-bone rig (background Blender only).

  blender -b --factory-startup art/blender/monsters/gargoyle/default/SS_Gargoyle_Default.blend \
      --python tools/blender/gargoyle/build_animations.py

Writes art/blender/monsters/gargoyle/default/SS_Gargoyle_Default_Anim.blend (the skin .blend is never saved). Same method
as tools/blender/vampire/build_animations.py: 30 fps, SS_Gargoyle_<Clip> actions, loops wrapped with CYCLES, in place
(the root is server-driven), pose markers as presentation cues. Poses: gargoyle_anim_poses.py (+ carry_fit1 from
fit_carry_anim.py). SS_Gargoyle_StoneDrop_Preview is a DEV / ANIMATION PREVIEW: the gameplay (kit matrix 3.5) is PROPOSED
and NOT implemented; the clip stays in place and its markers are presentation cues only.
"""
import os
import sys

import bpy
from mathutils import Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import gargoyle_anim_poses as ap  # noqa: E402
import gargoyle_poses as gp  # noqa: E402

FPS = 30
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
OUT = os.environ.get("GARGOYLE_ANIM_OUT") or os.path.join(REPO, "art", "blender", "monsters", "gargoyle", "default", "SS_Gargoyle_Default_Anim.blend")
POSES = gp.POSES


def swap(n):
    return n.replace("Left", "@").replace("Right", "Left").replace("@", "Right").replace("_L", "#").replace("_R", "_L").replace("#", "_R")


def mirror_pose(spec):
    out = {}
    for bone, v in spec.items():
        if bone == "__root__":
            (x, y, z), (rx, ry, rz) = v
            out[bone] = ((-x, y, z), (rx, -ry, -rz))
        elif bone == "__shift__":
            out[bone] = {swap(k): (-s[0], s[1], s[2]) for k, s in v.items()}
        elif isinstance(v, tuple) and v and v[0] == "d":
            rx, ry, rz = v[1]
            out[swap(bone)] = ("d", (rx, -ry, -rz))
        elif bone.startswith("__wing_"):
            out[swap(bone)] = v
        else:
            out[swap(bone)] = (-v[0], v[1], v[2])
    return out


for k in ("contact", "down", "push"):
    POSES[f"run_{k}_r"] = mirror_pose(POSES[f"run_{k}_l"])

CARRY_UPPER = {k: v for k, v in POSES["carry_a"].items() if k in ap.UPPER or k.startswith("__wing")}
for k in ("contact", "down", "push"):
    for s in ("l", "r"):
        spec = dict(POSES[f"run_{k}_{s}"])
        for key in [b for b in spec if b in ap.UPPER or b.startswith("__wing")]:
            del spec[key]
        spec.update(CARRY_UPPER)
        (rx_, ry_, rz_), _rot = spec["__root__"]
        spec["__root__"] = ((rx_, ry_, rz_), (0, 0, 0))  # no root roll or yaw: the pumpkin follows the root translation only
        POSES[f"carryrun_{k}_{s}"] = spec


def run_keys(prefix):
    return [(0, f"{prefix}_contact_l"), (4, f"{prefix}_down_l"), (8, f"{prefix}_push_l"), (10, f"{prefix}_contact_r"),
            (14, f"{prefix}_down_r"), (18, f"{prefix}_push_r"), (20, f"{prefix}_contact_l")]


CLIPS = {
    "SS_Gargoyle_Idle": {"loop": True, "keys": [(0, "idle_a"), (16, "idle_b"), (32, "idle_c"), (52, "idle_d"), (72, "idle_a")], "markers": []},
    "SS_Gargoyle_Run": {"loop": True, "keys": run_keys("run"), "markers": [(0, "Footstep"), (10, "Footstep")]},
    "SS_Gargoyle_Carry": {"loop": True, "upper": True, "keys": [(0, "carry_a"), (36, "carry_b"), (72, "carry_a")], "markers": []},
    "SS_Gargoyle_CarryRun": {"loop": True, "keys": run_keys("carryrun"), "markers": [(0, "Footstep"), (10, "Footstep")]},
    # DEV / ANIMATION PREVIEW - gameplay PROPOSED (kit matrix 3.5), not implemented. In place. Cues are presentation only.
    "SS_Gargoyle_StoneDrop_Preview": {"loop": False, "keys": [
        (0, "idle_a"), (8, "sd_crouch"), (16, "sd_rise"), (22, "sd_apex"), (28, "sd_apex"), (34, "sd_dive"), (36, "sd_impact"),
        (42, "sd_impact"), (52, "sd_settle"), (66, "idle_a")],
        "markers": [(2, "DropStart"), (16, "Airborne"), (28, "Dive"), (36, "Impact"), (44, "Recovery")]},
    "SS_Gargoyle_Select": {"loop": True, "keys": [(0, "idle_a"), (30, "select_a"), (48, "select_a"), (72, "select_b"), (96, "select_b"), (120, "idle_a")], "markers": []},
    "SS_Gargoyle_Ready": {"loop": False, "keys": [(0, "idle_a"), (8, "ready_a"), (14, "ready_a"), (22, "ready_b"), (36, "idle_a")],
                          "markers": [(14, "Flex"), (22, "WingFlare")]},
    "SS_Gargoyle_TopKeepers": {"loop": True, "keys": [(0, "top_a"), (30, "top_b"), (60, "top_a")], "markers": [(30, "Nod")]},
    "SS_Gargoyle_Mastery": {"loop": False, "keys": [(0, "idle_a"), (14, "mastery_a"), (30, "mastery_a"), (38, "mastery_b"), (54, "mastery_b"), (72, "idle_a")],
                            "markers": [(14, "Rise"), (38, "Slam")]},
}


def fcurves(action):
    if hasattr(action, "fcurves") and len(getattr(action, "fcurves", [])):
        return list(action.fcurves)
    out = []
    for layer in getattr(action, "layers", []):
        for strip in layer.strips:
            for bag in strip.channelbags:
                out.extend(bag.fcurves)
    return out


def key_pose(arm, name, frame, upper_only):
    gp.apply(name, arm)
    for pb in arm.pose.bones:
        if upper_only and pb.name not in ap.UPPER:
            continue
        pb.rotation_mode = "QUATERNION"
        pb.keyframe_insert("location", frame=frame)
        pb.keyframe_insert("rotation_quaternion", frame=frame)


def build_clip(arm, clip, spec):
    action = bpy.data.actions.new(clip)
    action.use_fake_user = True
    arm.animation_data_create()
    arm.animation_data.action = action
    for frame, pose in spec["keys"]:
        key_pose(arm, pose, frame, spec.get("upper", False))
    for fc in fcurves(action):
        for kp in fc.keyframe_points:
            kp.interpolation = "BEZIER"
            kp.easing = "AUTO"
        if spec["loop"]:
            fc.modifiers.new("CYCLES")
    if clip == "SS_Gargoyle_StoneDrop_Preview":
        for fc in fcurves(action):
            for kp in fc.keyframe_points:
                if kp.co.x == 28:
                    kp.interpolation, kp.easing = "CUBIC", "EASE_IN"  # the drop accelerates
                if kp.co.x == 34:
                    kp.interpolation = "LINEAR"
                if kp.co.x == 36:
                    kp.interpolation = "LINEAR"  # then the held impact pose (36 -> 42 is the same pose)
    for frame, label in spec["markers"]:
        action.pose_markers.new(label).frame = frame
    action.frame_range = (spec["keys"][0][0], spec["keys"][-1][0])
    return action


def main():
    if not bpy.app.background:
        raise SystemExit("build_animations.py: run in background Blender only")
    bpy.context.scene.render.fps = FPS
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    for clip, spec in CLIPS.items():
        a = build_clip(arm, clip, spec)
        print("CLIP", clip, int(a.frame_range[0]), int(a.frame_range[1]), "loop" if spec["loop"] else "once", [(m.frame, m.name) for m in a.pose_markers])
    arm.animation_data.action = None
    for pb in arm.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True)
    print("SAVED", OUT)


main()
