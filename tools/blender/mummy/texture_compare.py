"""Mummy colour-map before/after renders (background Blender only, never saves).

  blender -b --factory-startup art/blender/monsters/mummy/default/SS_Mummy_Mesh.blend \
      --python tools/blender/mummy/texture_compare.py -- <before_color.png> <out.png>

Renders the mesh twice (front and 3/4, Workbench night, the review camera) with the given "before" colour map and with the
current one on disk, and tiles them: top row before, bottom row after.
"""

import math
import os
import sys

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "vampire"))
argv = sys.argv[sys.argv.index("--") + 1 :]
BEFORE, OUT = os.path.abspath(argv[0]), os.path.abspath(argv[1])
sys.argv = [sys.argv[0], "--", "final"]
import review_vampire as rv  # noqa: E402

scene = bpy.context.scene
img = bpy.data.images["SS_Mummy_Default_Color"]
after_path = bpy.path.abspath(img.filepath)
root = bpy.data.objects.new("MUM_ROOT", None)
scene.collection.objects.link(root)
for n in ("SS_Mummy_Default_Body", "SS_Mummy_Default_Eyes"):
    bpy.data.objects[n].parent = root
tmp = os.path.join(os.path.dirname(OUT), "_tc")
os.makedirs(tmp, exist_ok=True)
paths = []
for tag, path in (("before", BEFORE), ("after", after_path)):
    img.filepath = path
    img.reload()
    for view, yaw in (("front", 0), ("34", -38)):
        root.rotation_euler = (0, 0, math.radians(yaw))
        rv.camera((0, -60, 3.4), (0, 0, 3.4), ortho=8.4)
        rv.setup(760, 900, "night")
        scene.display.shading.color_type = "TEXTURE"
        p = os.path.join(tmp, f"{tag}_{view}.png")
        rv.render(p)
        paths.append(p)
rv.tile(paths, OUT, 2)
for p in paths:
    os.remove(p)
os.rmdir(tmp)
