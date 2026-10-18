"""Mummy launch clips on the gameplay rig plus the X_ bones (background Blender only).

  blender -b --factory-startup art/blender/monsters/mummy/default/SS_Mummy_Default.blend \
      --python tools/blender/mummy/build_animations.py

Writes art/blender/monsters/mummy/default/SS_Mummy_Default_Anim.blend (the skin .blend is never saved here). Same pipeline
as tools/blender/vampire/build_animations.py: 30 fps, SS_Mummy_<Clip> action names, loop clips wrapped with a CYCLES
modifier, pose markers as presentation cues, in place (the server drives the root).

Tangle Wrap timing (src/shared/Catalog/AttackCatalog.luau tangle_wrap, docs/art/mummy/mummy-design.md section 8): WINDUP
0.25 s = 7.5 frames after the press; the server fires the bandage then; flight is RANGE/SPEED = 15/55 = 0.27 s = 8.2
frames. Frame 0 is the press. The clip loads the arm over f0-f7, `Release` is f8 (the first frame after the 7.5-frame
windup, a one-frame snap f7->f8), `FlightEnd` f16, `Recovery` f18, settled by f34 after an embarrassed wobble. The clip supports the gameplay timing
and never defines it: a stun during the windup simply cancels the clip.
"""

import os
import sys

import bpy
from mathutils import Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import mummy_anim_poses as ap  # noqa: E402
import mummy_poses as mp  # noqa: E402
from anim_lib import fcurves  # noqa: E402
import anim_pumpkin as apk  # noqa: E402

FPS = 30
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
OUT = os.path.join(REPO, "art", "blender", "monsters", "mummy", "default", "SS_Mummy_Default_Anim.blend")
POSES = ap.POSES
UPPER = ap.UPPER

# carryrun: the run poses with the carry upper body (arms, head, lappets) laid over them
CARRY_KEYS = ("LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand", "X_Headcloth_L", "X_Headcloth_R")
for ph in ("contact", "down", "push"):
    for s in ("l", "r"):
        spec = dict(POSES[f"run_{ph}_{s}"])
        for k in CARRY_KEYS:
            spec.pop(k, None)
            if k in POSES["carry_a"]:
                spec[k] = POSES["carry_a"][k]
        # the run lean pitches the belly, the carry keeps the chest up and the head back under the pumpkin
        spec["UpperTorso"] = mp.D(-3, spec["UpperTorso"][1][1], spec["UpperTorso"][1][2] * 0.5)
        spec["Head"] = mp.D(-2, 0, 0)
        POSES[f"carryrun_{ph}_{s}"] = spec
mp.POSES.update(POSES)


def run_keys(prefix):
    return [
        (0, f"{prefix}_contact_l"), (2, f"{prefix}_down_l"), (4, f"{prefix}_push_l"),
        (6, f"{prefix}_contact_r"), (8, f"{prefix}_down_r"), (10, f"{prefix}_push_r"), (12, f"{prefix}_contact_l"),
    ]


CLIPS = {
    "SS_Mummy_Idle": {
        "loop": True,
        "keys": [(0, "idle_a"), (30, "idle_b"), (46, "idle_b"), (48, "idle_twitch"), (52, "idle_twitch"), (55, "idle_b"), (72, "idle_a")],
        "markers": [(48, "Twitch")],
        "interp": {46: "LINEAR", 52: "LINEAR"},
    },
    "SS_Mummy_Run": {"loop": True, "keys": run_keys("run"), "markers": [(0, "Footstep"), (6, "Footstep")]},
    "SS_Mummy_Carry": {"loop": True, "upper": True, "keys": [(0, "carry_a"), (36, "carry_b"), (72, "carry_a")], "markers": []},
    "SS_Mummy_CarryRun": {"loop": True, "keys": run_keys("carryrun"), "markers": [(0, "Footstep"), (6, "Footstep")]},
    "SS_Mummy_TangleWrap": {
        "loop": False,
        "keys": [(0, "idle_a"), (3, "tw_anticip"), (6, "tw_load"), (7, "tw_load"), (8, "tw_release"), (11, "tw_follow"),
                 (16, "tw_follow"), (21, "tw_wobble"), (27, "tw_wobble2"), (34, "idle_a")],
        "markers": [(0, "WindupStart"), (8, "Release"), (16, "FlightEnd"), (18, "Recovery")],
        "interp": {7: "LINEAR", 8: "BACK"},
    },
    "SS_Mummy_Select": {
        "loop": True,
        "keys": [(0, "idle_a"), (22, "select_a"), (34, "select_a2"), (46, "select_a"), (66, "select_b"), (74, "select_c"), (82, "select_b"),
                 (90, "select_c"), (98, "select_b"), (120, "idle_a")],
        "markers": [(66, "WaveStart")],
    },
    "SS_Mummy_Ready": {
        "loop": False,
        "keys": [(0, "idle_a"), (5, "ready_crouch"), (10, "ready_hop"), (14, "ready_land"), (22, "ready_proud"), (30, "ready_nod"), (40, "idle_a")],
        "markers": [(10, "Hop"), (14, "Land"), (22, "Proud")],
        "interp": {14: "CONSTANT"},
    },
    "SS_Mummy_TopKeepers": {"loop": True, "keys": [(0, "top_a"), (30, "top_b"), (60, "top_a")], "markers": [(0, "Wobble"), (30, "Wobble")]},
    "SS_Mummy_Mastery": {
        "loop": False,
        "keys": [(0, "idle_a"), (12, "mastery_a"), (30, "mastery_b"), (52, "mastery_b"), (60, "mastery_c"), (70, "mastery_c"), (84, "idle_a")],
        "markers": [(12, "BeadAppear"), (30, "Admire"), (60, "Proud")],
    },
}


_REST = {}


def rest_ground(arm):
    for pb in arm.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    bpy.context.view_layer.update()
    _REST["z"] = float(apk.coords(bpy.data.objects["SS_Mummy_Default_Body"]).min(axis=0)[2])


def ground_snap(arm, name):
    """Lift or sink the whole pose so the lowest vertex sits at the pose's authored root height above the rest ground
    (max(0, root dz)): the feet stay planted whatever the leg angles, crouches and lunges included."""
    body = bpy.data.objects["SS_Mummy_Default_Body"]
    bpy.context.view_layer.update()
    minz = float(apk.coords(body)[:, 2].min())
    root = POSES[name].get("__root__")
    target = _REST["z"] + max(0.0, root[0][2] if root else 0.0)
    rb = arm.pose.bones["HumanoidRootPart"]
    rb.matrix = Matrix.Translation((0, 0, target - minz)) @ rb.matrix
    bpy.context.view_layer.update()


def key_pose(arm, name, frame, upper_only):
    mp.apply(name, arm)
    if not upper_only:
        ground_snap(arm, name)
    for pb in arm.pose.bones:
        if upper_only and pb.name not in UPPER:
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
    interp = spec.get("interp", {})
    for fc in fcurves(action):
        for kp in fc.keyframe_points:
            kp.interpolation = interp.get(int(kp.co.x), "BEZIER")
            kp.easing = "AUTO"
        if spec["loop"]:
            fc.modifiers.new("CYCLES")
        fc.update()
    for frame, label in spec["markers"]:
        action.pose_markers.new(label).frame = frame
    action.frame_range = (spec["keys"][0][0], spec["keys"][-1][0])
    return action


def main():
    if not bpy.app.background:
        raise SystemExit("build_animations.py: run in background Blender only")
    bpy.context.scene.render.fps = FPS
    rest_ground(next(o for o in bpy.data.objects if o.type == "ARMATURE"))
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
