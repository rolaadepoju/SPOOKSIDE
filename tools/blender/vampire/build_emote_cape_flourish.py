"""Vampire Hub emote "Cape Flourish" (vampire_emote_coin): builds the action in memory and samples it to JSON.

Background Blender only; the anim .blend is opened and NEVER saved (the other clips stay untouched):

  blender -b --factory-startup art/blender/monsters/vampire/default/SS_Vampire_Default_Anim.blend \
      --python tools/blender/vampire/build_emote_cape_flourish.py

Writes art/blender/monsters/vampire/default/export/SS_Vampire_Emote_Clips.json, the same schema as
SS_Vampire_Clips.json (tools/blender/vampire/export_clips.py), which
`node tools/roblox/build-vampire-clips.mjs --clips <that json>` turns into
assets/skins_draft/anims/SS_Vampire_Emote_CapeFlourish.rbxmx. Poses are the flourish_* entries of vampire_poses.py.

The beat (docs/art/vampire/vampire-design.md section 1, "theatrical, fussy, flickery"): the stooped aristocrat draws
itself up, throws the cape wide into its bat-wing, holds the pose, bows, then glances up with the ears perked a
little too eagerly and settles back into the Idle pose. 78 frames at 30 fps (2.6 s), once, in place (root drift
within 0.1 stud: an emote never moves the hull).
"""

import json
import os
import sys

import bpy
from mathutils import Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.dirname(HERE))
import export_spike_luau  # noqa: E402
import spooky_rig  # noqa: E402
import vampire_poses as vp  # noqa: E402

M = Matrix(((-1, 0, 0), (0, 0, 1), (0, 1, 0)))
FPS = 30
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
OUT = os.path.join(REPO, "art", "blender", "monsters", "vampire", "default", "export", "SS_Vampire_Emote_Clips.json")

CLIP = "SS_Vampire_Emote_CapeFlourish"
KEYS = [
    (0, "idle_a"),
    (8, "flourish_a"),
    (18, "flourish_b"),
    (28, "flourish_c"),
    (34, "flourish_c"),
    (46, "flourish_d"),
    (56, "flourish_d"),
    (66, "flourish_e"),
    (78, "idle_a"),
]
MARKERS = [(18, "CapeFlare"), (46, "BowStart"), (66, "EarsPerk")]


def fcurves(action):
    if hasattr(action, "fcurves") and len(getattr(action, "fcurves", [])):
        return list(action.fcurves)
    out = []
    for layer in getattr(action, "layers", []):
        for strip in layer.strips:
            for bag in strip.channelbags:
                out.extend(bag.fcurves)
    return out


def build(arm):
    action = bpy.data.actions.new(CLIP)
    arm.animation_data_create()
    arm.animation_data.action = action
    for frame, pose in KEYS:
        vp.apply(pose, arm)
        for pb in arm.pose.bones:
            pb.rotation_mode = "QUATERNION"
            pb.keyframe_insert("location", frame=frame)
            pb.keyframe_insert("rotation_quaternion", frame=frame)
    for fc in fcurves(action):
        for kp in fc.keyframe_points:
            kp.interpolation = "BEZIER"
            kp.easing = "AUTO"
    for frame, label in MARKERS:
        marker = action.pose_markers.new(label)
        marker.frame = frame
    action.frame_range = (KEYS[0][0], KEYS[-1][0])
    return action


def sample(arm, rig):
    out = {}
    for pb in arm.pose.bones:
        rest = arm.matrix_world @ pb.bone.matrix_local
        posed = arm.matrix_world @ pb.matrix
        delta = posed.to_3x3() @ rest.to_3x3().inverted()
        q = (M @ delta @ M.transposed()).to_quaternion()
        p = export_spike_luau.to_root(rig, posed.translation)
        out[pb.name] = [round(v, 4) for v in (*p, q.w, q.x, q.y, q.z)]
    return out


def main():
    if not bpy.app.background:
        raise SystemExit("build_emote_cape_flourish.py: run in background Blender only")
    bpy.context.scene.render.fps = FPS
    rig = spooky_rig.load_rig()
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    action = build(arm)
    start, end = (int(f) for f in action.frame_range)
    frames = []
    for f in range(start, end + 1):
        bpy.context.scene.frame_set(f)
        frames.append(sample(arm, rig))
    data = {
        "fps": FPS,
        "bones": [b.name for b in arm.pose.bones],
        "clips": {
            CLIP: {
                "loop": False,
                "upperBodyOnly": False,
                "frames": frames,
                "markers": [[m.frame, m.name] for m in action.pose_markers],
            }
        },
    }
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w", encoding="utf-8") as fh:
        json.dump(data, fh, separators=(",", ":"))
    print("CLIP", CLIP, len(frames), "frames once")
    print("WROTE", OUT, os.path.getsize(OUT), "bytes")


main()
