"""Patchwork clips on the gameplay rig (background Blender only).

  blender -b --factory-startup art/blender/monsters/patchwork/default/SS_Patchwork_Default.blend \
      --python tools/blender/patchwork/build_animations.py

Writes art/blender/monsters/patchwork/default/SS_Patchwork_Default_Anim.blend (the skin .blend is never saved). 30 fps,
SS_Patchwork_<Clip> actions, loops wrapped with CYCLES, in place (root is server-driven). Poses: patchwork_clips.py.
Per-bone timing: the wooden arm is keyed `lag` frames LATE as one stiff block; the stuffed arm's forearm and hand trail
by one and two frames (floppy overlap). SS_Patchwork_StaticSlam_Preview is a DEV / ANIMATION PREVIEW clip (gameplay
PROPOSED, not implemented): markers are presentation cues only.
"""

import os
import sys

import bpy
from mathutils import Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import patchwork_clips as pc  # noqa: E402

FPS = 30
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
OUT = os.path.join(REPO, "art", "blender", "monsters", "patchwork", "default", "SS_Patchwork_Default_Anim.blend")


def shift_for(bone, lag, trail):
    if bone in pc.WOOD:
        return lag
    if bone == "LeftLowerArm":
        return 1 if trail else 0
    if bone == "LeftHand":
        return 2 if trail else 0
    return 0


def fcurves(action):
    if hasattr(action, "fcurves") and len(getattr(action, "fcurves", [])):
        return list(action.fcurves)
    out = []
    for layer in getattr(action, "layers", []):
        for strip in layer.strips:
            for bag in strip.channelbags:
                out.extend(bag.fcurves)
    return out


def build_clip(arm, clip, spec):
    action = bpy.data.actions.new(clip)
    action.use_fake_user = True
    arm.animation_data_create()
    arm.animation_data.action = action
    upper = spec.get("upper", False)
    lag = spec.get("lag", 0)
    trail = spec.get("trail", bool(lag))
    last = spec["keys"][-1][0]
    for frame, name in spec["keys"]:
        pc.apply(name, arm)
        for pb in arm.pose.bones:
            if upper and pb.name not in pc.UPPER:
                continue
            f = frame + shift_for(pb.name, lag, trail)
            if not spec["loop"] and frame == last:
                f = frame  # a once clip ends settled on every bone
            pb.rotation_mode = "QUATERNION"
            pb.keyframe_insert("location", frame=f)
            pb.keyframe_insert("rotation_quaternion", frame=f)
    for fc in fcurves(action):
        for kp in fc.keyframe_points:
            kp.interpolation = "BEZIER"
            kp.easing = "AUTO"
        if spec["loop"]:
            fc.modifiers.new("CYCLES")
    if clip.endswith("StaticSlam_Preview"):
        for fc in fcurves(action):
            for kp in fc.keyframe_points:
                if kp.co.x in (14, 16):  # impact hold: constant between the identical impact keys
                    kp.interpolation = "CONSTANT" if kp.co.x == 14 else "BEZIER"
                if kp.co.x == 16:
                    kp.interpolation = "CONSTANT"
                if kp.co.x == 13:
                    kp.interpolation = "LINEAR"  # the drop is a snap
    for frame, label in spec["markers"]:
        action.pose_markers.new(label).frame = frame
    action.frame_range = (spec["keys"][0][0], spec["keys"][-1][0])
    return action


def main():
    if not bpy.app.background:
        raise SystemExit("run in background Blender only")
    bpy.context.scene.render.fps = FPS
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    for clip, spec in pc.CLIPS.items():
        a = build_clip(arm, clip, spec)
        print("CLIP", clip, int(a.frame_range[0]), int(a.frame_range[1]), "loop" if spec["loop"] else "once", [(m.frame, m.name) for m in a.pose_markers])
    arm.animation_data.action = None
    for pb in arm.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True)
    print("SAVED", OUT)


main()
