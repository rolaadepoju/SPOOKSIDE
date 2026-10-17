"""Before/after render of the REST pose (background Blender only, never saves).

  blender -b --factory-startup <Mesh.blend or Default.blend> --python tools/blender/slime/rig_compare.py -- render <prefix>
  blender -b --factory-startup --python tools/blender/slime/rig_compare.py -- tile <out.png> <img> [<img> ...]

`render` writes <prefix>_front/_34/_back.png and the 64 px silhouette <prefix>_sil.png (+ _sil4.png at x4) of the file's meshes at rest (textured, same camera and lighting);
`tile` joins images into a sheet (top row = the accepted Mesh, bottom row = the rigged Default).
"""

import os
import sys

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, os.path.join(REPO, "tools", "blender", "vampire"))
argv = sys.argv[sys.argv.index("--") + 1 :]
sys.argv = [sys.argv[0], "--", "final"]
import review_vampire as rv  # noqa: E402

if argv[0] == "render":
    for o in bpy.data.objects:
        if o.type == "ARMATURE":
            o.data.pose_position = "REST"
    for name, loc in (("front", (0, -60, 3.5)), ("34", (34, -50, 3.5)), ("back", (-34, 50, 3.5))):
        rv.camera(loc, (0, 0, 3.5), ortho=9.5)
        rv.setup(560, 620, "night")
        bpy.context.scene.display.shading.color_type = "TEXTURE"
        rv.render(os.path.abspath(f"{argv[1]}_{name}.png"))
    rv.camera((0, -60, 3.5), (0, 0, 3.5), ortho=9.5)
    rv.setup(64, 72, "silhouette")
    rv.render(os.path.abspath(f"{argv[1]}_sil.png"))
    rv.upscale_nearest(os.path.abspath(f"{argv[1]}_sil.png"), os.path.abspath(f"{argv[1]}_sil4.png"), 4)
else:
    rv.tile([os.path.abspath(p) for p in argv[2:]], os.path.abspath(argv[1]), 3)
