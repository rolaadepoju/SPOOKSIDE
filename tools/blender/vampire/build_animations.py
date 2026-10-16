"""Vampire M4: custom clips on the gameplay rig plus the X_ bones (background Blender only).

  blender -b --factory-startup art/blender/monsters/vampire/default/SS_Vampire_Default.blend \
      --python tools/blender/vampire/build_animations.py

Writes art/blender/monsters/vampire/default/SS_Vampire_Default_Anim.blend (the skin .blend is never saved here, so the
skin export stays animation-free). Follows tools/blender/werewolf/build_animations.py: 30 fps, SS_<Monster>_<Clip>
names, loop clips wrapped with a CYCLES modifier, pose markers as presentation cues, in place (the root is
server-driven). Poses come from vampire_poses.py (rotations about the mesh joints, so they carry bone translation).

Bat Burst timing follows docs/art/vampire/vampire-design.md section 12 (no windup; HOP1 0.18 s, HOP2 0.1 s): the clip's
first two frames are the one-frame wing flare, the launch is a snap, flight is f4-f9 (0.18 s), the landing settles by
f16. The root drift is clamped to 0.35 studs horizontally: the server moves the HumanoidRootPart.
"""

import os
import sys

import bpy
from mathutils import Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import vampire_poses as vp  # noqa: E402

FPS = 30
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
OUT = os.path.join(REPO, "art", "blender", "monsters", "vampire", "default", "SS_Vampire_Default_Anim.blend")
MAX_ROOT_DRIFT = 0.35
POSES = vp.POSES


def mirror_pose(spec):
    swap = lambda n: n.replace("Left", "@").replace("Right", "Left").replace("@", "Right").replace("_L", "#").replace("_R", "_L").replace("#", "_R")
    out = {}
    for bone, value in spec.items():
        if bone.startswith("__"):
            root = value
            out[bone] = ((-root[0][0], root[0][1], root[0][2]), (root[1][0], -root[1][1], -root[1][2]))
        else:
            out[swap(bone)] = vp.mir(value)
    return out


for k in ("contact", "down", "push"):
    POSES[f"run_{k}_r"] = mirror_pose(POSES[f"run_{k}_l"])

CARRY_UPPER = {k: v for k, v in POSES["carry_a"].items() if k in ("LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand", "Head")}
for k in ("contact", "down", "push"):
    for s in ("l", "r"):
        spec = dict(POSES[f"run_{k}_{s}"])
        spec.update(CARRY_UPPER)
        spec["UpperTorso"] = vp.D(2)
        POSES[f"carryrun_{k}_{s}"] = spec

for name in [n for n in POSES if n.startswith("burst_")]:  # hitbox honesty: clamp horizontal root drift
    spec = dict(POSES[name])
    root = spec.get("__root__")
    if root:
        (x, y, z), rot = root
        c = lambda v: max(-MAX_ROOT_DRIFT, min(MAX_ROOT_DRIFT, v))
        spec["__root__"] = ((c(x), c(y), z), rot)
    POSES["clip_" + name] = spec


def run_keys(prefix):
    return [(0, f"{prefix}_contact_l"), (3, f"{prefix}_down_l"), (6, f"{prefix}_push_l"), (8, f"{prefix}_contact_r"),
            (11, f"{prefix}_down_r"), (14, f"{prefix}_push_r"), (16, f"{prefix}_contact_l")]


CLIPS = {
    "SS_Vampire_Idle": {"loop": True, "keys": [(0, "idle_a"), (36, "idle_b"), (72, "idle_a")], "markers": []},
    "SS_Vampire_Run": {"loop": True, "keys": run_keys("run"), "markers": [(0, "Footstep"), (8, "Footstep")]},
    "SS_Vampire_Carry": {"loop": True, "upper": True, "keys": [(0, "carry_a"), (36, "carry_b"), (72, "carry_a")], "markers": []},
    "SS_Vampire_CarryRun": {"loop": True, "keys": run_keys("carryrun"), "markers": [(0, "Footstep"), (8, "Footstep")]},
    "SS_Vampire_BatBurst": {"loop": False, "keys": [
        (0, "idle_a"), (2, "clip_burst_crouch"), (4, "clip_burst_launch"), (7, "clip_burst_flight"), (10, "clip_burst_land"),
        (16, "clip_burst_settle"), (26, "idle_a")],
        "markers": [(2, "BurstStart"), (3, "TrailOn"), (10, "TrailOff"), (10, "Landing"), (12, "Recovery")]},
    "SS_Vampire_BatBurstHop2": {"loop": False, "keys": [
        (0, "clip_burst_flight"), (1, "clip_burst_cut"), (4, "clip_burst_land"), (10, "clip_burst_settle"), (18, "idle_a")],
        "markers": [(0, "BurstStart"), (0, "TrailOn"), (4, "TrailOff"), (4, "Landing"), (6, "Recovery")]},
    "SS_Vampire_Select": {"loop": True, "keys": [(0, "idle_a"), (30, "select_a"), (48, "select_a"), (72, "select_b"), (96, "select_b"), (120, "idle_a")], "markers": []},
    "SS_Vampire_Ready": {"loop": False, "keys": [(0, "idle_a"), (6, "ready_a"), (14, "ready_a"), (22, "ready_b"), (36, "idle_a")],
                         "markers": [(6, "EyesBright"), (6, "CapeFlick")]},
    "SS_Vampire_TopKeepers": {"loop": True, "keys": [(0, "top_a"), (30, "top_b"), (60, "top_a")], "markers": [(30, "BatFlit")]},
    "SS_Vampire_Mastery": {"loop": False, "keys": [(0, "idle_a"), (14, "mastery_a"), (30, "mastery_a"), (38, "mastery_b"), (54, "mastery_b"), (72, "idle_a")],
                           "markers": [(14, "RibbonReveal"), (38, "EarsPerk")]},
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
    vp.apply(name, arm)
    for pb in arm.pose.bones:
        if upper_only and pb.name not in vp.UPPER:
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
    if clip == "SS_Vampire_BatBurst":
        for fc in fcurves(action):
            for kp in fc.keyframe_points:
                if kp.co.x == 4:
                    kp.interpolation = "BACK"  # the snap launch
                if kp.co.x == 10:
                    kp.interpolation = "CONSTANT"  # the landing plants
    if clip == "SS_Vampire_BatBurstHop2":
        for fc in fcurves(action):
            for kp in fc.keyframe_points:
                if kp.co.x == 1:
                    kp.interpolation = "CONSTANT"  # the sharp cut
    for frame, label in spec["markers"]:
        m = action.pose_markers.new(label)
        m.frame = frame
    action.frame_range = (spec["keys"][0][0], spec["keys"][-1][0])
    return action


def main():
    if not bpy.app.background:
        raise SystemExit("build_animations.py: run in background Blender only")
    bpy.context.scene.render.fps = FPS
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    for clip, spec in CLIPS.items():
        a = build_clip(arm, clip, spec)
        print("CLIP", clip, int(a.frame_range[0]), int(a.frame_range[1]), "loop" if spec["loop"] else "once", len(spec["markers"]), "markers")
    arm.animation_data.action = None
    for pb in arm.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True)
    print("SAVED", OUT)


main()
