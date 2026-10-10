"""SPIKE-ONLY: samples werewolf review poses and clip frames as bone transforms for the Studio
EditableMesh preview (spikes/character/shared/WerewolfReview.luau). No import, no upload.

Background Blender only, on the anim .blend (it holds the skin and the Pass H actions):
  blender -b --factory-startup art/blender/monsters/werewolf/default/SS_Werewolf_Default_Anim.blend \
      --python tools/blender/werewolf/export_studio_poses.py -- spikes/character/shared/SpikeMeshes/SS_Werewolf_Poses

Each sample maps bone name -> {px, py, pz, qw, qx, qy, qz}: the posed bone head in Roblox
HumanoidRootPart rest space (studs, Y up, -Z forward) and the bone's world rotation delta from
rest, converted from Blender (X left, -Y forward, Z up) with the same mapping as
export_spike_luau.to_root.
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
import poses  # noqa: E402
import spooky_rig  # noqa: E402

M = Matrix(((-1, 0, 0), (0, 0, 1), (0, 1, 0)))  # Blender world -> Roblox root space basis
POSES = ["rest", "arms_forward", "arms_up", "shoulder_extreme", "crouch", "twist_torso", "heavy_hit",
         "ragdoll_fallen", "ragdoll_twisted", "pounce_anticipation", "pounce_launch", "pounce_flight",
         "pounce_impact", "pounce_recover", "carry", "carry_b", "face_idle", "face_hunting", "face_attack", "face_hit", "face_victory"]


def sample(armature, rig):
    out = {}
    for pb in armature.pose.bones:
        rest = armature.matrix_world @ pb.bone.matrix_local
        posed = armature.matrix_world @ pb.matrix
        delta = posed.to_3x3() @ rest.to_3x3().inverted()
        q = (M @ delta @ M.transposed()).to_quaternion()
        p = export_spike_luau.to_root(rig, posed.translation)
        out[pb.name] = [round(v, 4) for v in (*p, q.w, q.x, q.y, q.z)]
    return out


def main():
    out = sys.argv[sys.argv.index("--") + 1]
    rig = spooky_rig.load_rig()
    armature = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    data = {"poses": {}, "clips": {}}
    armature.animation_data_create()
    armature.animation_data.action = None
    for name in POSES:
        if name == "rest":
            for pb in armature.pose.bones:
                pb.matrix_basis = Matrix.Identity(4)
            bpy.context.view_layer.update()
        else:
            poses.apply(name, armature)
        data["poses"][name] = sample(armature, rig)
    scene = bpy.context.scene
    for action in [a for a in bpy.data.actions if a.name.startswith("SS_Werewolf_")]:
        armature.animation_data.action = action
        start, end = (int(f) for f in action.frame_range)
        frames = []
        for frame in range(start, end + 1):
            scene.frame_set(frame)
            frames.append(sample(armature, rig))
        markers = [[m.frame, m.name] for m in action.pose_markers]
        data["clips"][action.name] = {"fps": 30, "frames": frames, "markers": markers}
    export_spike_luau.write_chunked(out, json.dumps(data, separators=(",", ":")), 'return game:GetService("HttpService"):JSONDecode(text)')


if __name__ == "__main__":
    main()
