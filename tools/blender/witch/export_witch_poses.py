"""Samples the Witch clips as bone transforms for building Studio KeyframeSequences on the imported
skin (spikes/character/shared/WerewolfReview.luau keyframeSequence, the pipeline proven on the
Werewolf: zero bone error against direct posing). No import, no upload.

Background Blender only, on the anim .blend (it holds the skin rig and the clip actions):
  blender -b --factory-startup art/blender/monsters/witch/default/SS_Witch_Default_Anim.blend \
      --python tools/blender/witch/export_witch_poses.py -- art/export/witch/animations/SS_Witch_Clips.json

Why not FBX animation import: Studio's FBX animation import applied the keys against a different
bone rest frame than the 3D Importer's rig (a 180 degree flip on LowerTorso and others), so the
first uploads played the Witch upside down. Each sample maps bone name -> {px, py, pz, qw, qx, qy,
qz}: the posed bone head in Roblox HumanoidRootPart rest space and the bone's world rotation delta
from rest, with the same mapping as tools/blender/werewolf/export_studio_poses.py.
"""

import json
import os
import sys

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "werewolf"))
sys.path.insert(0, os.path.dirname(HERE))
import export_studio_poses as esp  # noqa: E402
import spooky_rig  # noqa: E402


def main():
    argv = sys.argv[sys.argv.index("--") + 1 :]
    out = argv[0]
    prefix = argv[1] if len(argv) > 1 else "SS_Witch_"  # e.g. SS_Ghost_ for the Ghost clips
    rig = spooky_rig.load_rig()
    armature = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    scene = bpy.context.scene
    clips = {}
    for action in [a for a in bpy.data.actions if a.name.startswith(prefix)]:
        armature.animation_data.action = action
        start, end = (int(f) for f in action.frame_range)
        frames = []
        for frame in range(start, end + 1):
            scene.frame_set(frame)
            frames.append(esp.sample(armature, rig))
        clips[action.name] = {"fps": 30, "frames": frames, "markers": [[m.frame, m.name] for m in action.pose_markers]}
        print("CLIP", action.name, len(frames), "frames", len(clips[action.name]["markers"]), "markers")
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    with open(out, "w", encoding="utf-8") as handle:
        json.dump({"clips": clips}, handle, separators=(",", ":"))
    print("WROTE", out, os.path.getsize(out))


if __name__ == "__main__":
    main()
