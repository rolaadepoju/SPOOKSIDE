"""Samples every SS_Gargoyle_* clip as per-frame bone transforms (JSON), for rebuilding KeyframeSequences in Studio.

Background Blender only, on the anim .blend:
  blender -b --factory-startup art/blender/monsters/gargoyle/default/SS_Gargoyle_Default_Anim.blend \
      --python tools/blender/gargoyle/export_clips.py -- art/blender/monsters/gargoyle/default/export/SS_Gargoyle_Clips.json

Why not the FBX animation import: Studio's FBX animation importer applied the Witch's keys against a different rest
frame (docs/art/witch/witch-production.md, Pass M); the proven path is to sample the bone transforms and build the
KeyframeSequence in Studio (as WerewolfReview.keyframeSequence did). Same convention as
tools/blender/werewolf/export_studio_poses.py: each bone -> [px, py, pz, qw, qx, qy, qz], the posed bone head in
HumanoidRootPart rest space (studs, Y up, -Z forward) and the world rotation delta from rest. Also writes loop flags,
marker lists and, per clip, which bones are keyed ("upper" clips key the upper body only).
"""

import json
import os
import sys

import bpy
from mathutils import Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import export_spike_luau  # noqa: E402
import spooky_rig  # noqa: E402

M = Matrix(((-1, 0, 0), (0, 0, 1), (0, 1, 0)))
UPPER_ONLY = {"SS_Gargoyle_Carry"}  # upper body only (gargoyle_anim_poses.UPPER)


def sample(arm, rig, only=None):
    out = {}
    for pb in arm.pose.bones:
        if only is not None and pb.name not in only:
            continue
        rest = arm.matrix_world @ pb.bone.matrix_local
        posed = arm.matrix_world @ pb.matrix
        delta = posed.to_3x3() @ rest.to_3x3().inverted()
        q = (M @ delta @ M.transposed()).to_quaternion()
        p = export_spike_luau.to_root(rig, posed.translation)
        out[pb.name] = [round(v, 4) for v in (*p, q.w, q.x, q.y, q.z)]
    return out


def main():
    out = sys.argv[sys.argv.index("--") + 1]
    rig = spooky_rig.load_rig()
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    sys.path.insert(0, HERE)
    import gargoyle_anim_poses as vp

    arm.animation_data_create()
    data = {"fps": 30, "bones": [b.name for b in arm.pose.bones], "clips": {}}
    scene = bpy.context.scene
    for action in sorted((a for a in bpy.data.actions if a.name.startswith("SS_Gargoyle_")), key=lambda a: a.name):
        arm.animation_data.action = action
        start, end = (int(f) for f in action.frame_range)
        only = vp.UPPER if action.name in UPPER_ONLY else None
        frames = []
        for f in range(start, end + 1):
            scene.frame_set(f)
            frames.append(sample(arm, rig, only))
        loops = any(m.type == "CYCLES" for fc in [c for layer in action.layers for strip in layer.strips for bag in strip.channelbags for c in bag.fcurves][:1] for m in fc.modifiers)
        data["clips"][action.name] = {
            "loop": loops,
            "upperBodyOnly": only is not None,
            "frames": frames,
            "markers": [[m.frame, m.name] for m in action.pose_markers],
        }
        print("CLIP", action.name, len(frames), "frames", "loop" if loops else "once")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    with open(out, "w", encoding="utf-8") as fh:
        json.dump(data, fh, separators=(",", ":"))
    print("WROTE", out, os.path.getsize(out), "bytes")


main()
