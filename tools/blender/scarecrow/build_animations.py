"""Scarecrow animation clips on the gameplay rig plus X_Crow (background Blender only).

  blender -b --factory-startup art/blender/monsters/scarecrow/default/SS_Scarecrow_Default.blend \
      --python tools/blender/scarecrow/build_animations.py

Writes art/blender/monsters/scarecrow/default/SS_Scarecrow_Default_Anim.blend (the rig .blend is never saved here).
Same pipeline as tools/blender/vampire/build_animations.py: 30 fps, SS_Scarecrow_<Clip> actions, loops wrapped with a
CYCLES modifier, pose markers as presentation cues, in place (the root is server-driven). Poses are sampled through
scarecrow_clip_poses.apply_clip_pose, so every key already carries the floor lock, the mesh-joint pivot translation and
the X_Crow offset, and the keys are inserted on every bone (location + rotation_quaternion), upper-body clips only on UPPER.

SS_Scarecrow_CrowScatter_Preview is a DEV / ANIMATION PREVIEW: Crow Scatter (kit matrix 3.4) is PROPOSED, not implemented
in gameplay. Its markers (ScatterStart, Release, Recovery) are presentation cues only and carry no gameplay numbers; the
0.3 s windup of the proposal is only used to place Release at frame 9 (30 fps).
"""

import os
import sys

import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import scarecrow_clip_poses as cp  # noqa: E402

FPS = 30
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
OUT = os.path.join(REPO, "art", "blender", "monsters", "scarecrow", "default", "SS_Scarecrow_Default_Anim.blend")
POSES = cp.POSES
PREVIEW = "SS_Scarecrow_CrowScatter_Preview"

STRIDE = float(os.environ.get("SC_STRIDE", "0.6"))
POSES["top_b"] = cp.ap.mirror_pose(POSES["top_a"])
for k in ("contact", "down", "push"):
    for s in ("l", "r"):
        spec = cp.ap.carryrun_from(f"run_{k}_{s}", 12.0, ((0.12, 0.0, 0.0), (0, 0, -10)), head_extra=(0, 0, 4 if s == "l" else -4))
        for bone in ("LeftUpperLeg", "LeftLowerLeg", "RightUpperLeg", "RightLowerLeg"):
            x, y, z = spec[bone]
            spec[bone] = (x, y * STRIDE, z)  # the pumpkin hands fix the shoulders, so the stride is shorter than the Run
        spec["__clamp__"] = (-0.16, 0.3)
        spec["__ground__"] = min(0.0, spec["__ground__"])
        POSES[f"carryrun_{k}_{s}"] = spec


def run_keys(prefix):
    return [(0, f"{prefix}_contact_l"), (4, f"{prefix}_down_l"), (7, f"{prefix}_push_l"), (10, f"{prefix}_contact_r"),
            (14, f"{prefix}_down_r"), (17, f"{prefix}_push_r"), (20, f"{prefix}_contact_l")]


CLIPS = {
    "SS_Scarecrow_Idle": {"loop": True, "keys": [(0, "idle_a"), (24, "idle_b"), (38, "idle_peck"), (41, "idle_peck_up"), (44, "idle_peck"),
                                                 (47, "idle_peck_up"), (50, "idle_peck"), (66, "idle_c"), (90, "idle_a")],
                          "markers": [(38, "CrowPeck"), (44, "CrowPeck")]},
    "SS_Scarecrow_Run": {"loop": True, "keys": run_keys("run"), "markers": [(0, "Footstep"), (10, "Footstep")]},
    "SS_Scarecrow_Carry": {"loop": True, "upper": True, "keys": [(0, "carry_a"), (36, "carry_b"), (72, "carry_a")], "markers": []},
    "SS_Scarecrow_CarryRun": {"loop": True, "keys": run_keys("carryrun"), "markers": [(0, "Footstep"), (10, "Footstep")]},
    PREVIEW: {"loop": False, "keys": [(0, "idle_a"), (4, "scatter_gather"), (8, "scatter_gather2"), (9, "scatter_sweep"), (11, "scatter_open"),
                                      (15, "scatter_peak"), (21, "scatter_settle"), (27, "scatter_land"), (36, "idle_a")],
              "markers": [(0, "ScatterStart"), (9, "Release"), (15, "Recovery")]},
    "SS_Scarecrow_Select": {"loop": True, "keys": [(0, "pres_a"), (26, "select_a"), (40, "select_a2"), (52, "select_a"), (76, "select_b"),
                                                   (92, "select_b2"), (104, "select_b"), (120, "pres_a")], "markers": [(40, "CrowPeck"), (92, "HatTip")]},
    "SS_Scarecrow_Ready": {"loop": False, "keys": [(0, "pres_a"), (6, "ready_a"), (11, "ready_a"), (15, "ready_b"), (24, "ready_b"),
                                                   (30, "ready_c"), (36, "ready_c"), (46, "pres_a")], "markers": [(15, "CrowCaw")]},
    "SS_Scarecrow_TopKeepers": {"loop": True, "keys": [(0, "top_a"), (15, "top_hop"), (30, "top_b"), (45, "top_hop"), (60, "top_a")],
                                "markers": [(15, "CrowFlap"), (45, "CrowFlap")]},
    "SS_Scarecrow_Mastery": {"loop": False, "keys": [(0, "pres_a"), (14, "mastery_a"), (26, "mastery_a"), (32, "mastery_hop"), (38, "mastery_b"),
                                                     (56, "mastery_b"), (64, "mastery_c"), (76, "mastery_c"), (90, "pres_a")],
                             "markers": [(32, "CrowHop"), (64, "ShrugPuff")]},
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
    cp.apply_clip_pose(name, arm)
    for pb in arm.pose.bones:
        if upper_only and pb.name not in cp.UPPER:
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
    if clip == PREVIEW:
        for fc in fcurves(action):
            for kp in fc.keyframe_points:
                if kp.co.x == 8:
                    kp.interpolation = "BACK"  # the whip into the release
                if kp.co.x == 11:
                    kp.interpolation = "BEZIER"
    for frame, label in spec["markers"]:
        m = action.pose_markers.new(label)
        m.frame = frame
    action.frame_range = (spec["keys"][0][0], spec["keys"][-1][0])
    return action


def floor_bake(arm, action, lo_only):
    """Between the keys the interpolated legs can dip through the floor (or float): per frame, lift/lower the root
    (a keyed location on HumanoidRootPart) so the lowest leg vertex is on the floor (lo_only: only lift out of the floor)."""
    scene = bpy.context.scene
    body = next(o for o in bpy.data.objects if o.type == "MESH" and o.name.endswith("_Body"))
    root = arm.pose.bones["HumanoidRootPart"]
    inv = root.bone.matrix_local.to_3x3().inverted()
    a, b = (int(x) for x in action.frame_range)
    for f in range(a + 1, b):
        arm.animation_data.action = action
        scene.frame_set(f)
        bpy.context.view_layer.update()
        z = cp.ap.lowest_leg_z(body)
        if lo_only and z >= -0.015:
            continue
        if not lo_only and abs(z) <= 0.015:
            continue
        root.location += inv @ Vector((0, 0, -z))
        root.keyframe_insert("location", frame=f)


def main():
    if not bpy.app.background:
        raise SystemExit("build_animations.py: run in background Blender only")
    bpy.context.scene.render.fps = FPS
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    for clip, spec in CLIPS.items():
        a = build_clip(arm, clip, spec)
        if clip in ("SS_Scarecrow_Run", "SS_Scarecrow_CarryRun"):
            floor_bake(arm, a, clip == "SS_Scarecrow_Run")
        print("CLIP", clip, int(a.frame_range[0]), int(a.frame_range[1]), "loop" if spec["loop"] else "once", len(spec["markers"]), "markers")
    arm.animation_data.action = None
    for pb in arm.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True)
    print("SAVED", OUT)


main()
