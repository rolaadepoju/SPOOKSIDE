"""Gargoyle pose preview (background Blender only, never saves).

  blender -b --factory-startup art/blender/monsters/gargoyle/default/SS_Gargoyle_Default.blend \
      --python tools/blender/gargoyle/pose_preview.py -- <out.png> <pose,pose,...> [pumpkin]

Renders each pose from the 3/4-back-high gameplay camera and a side view, tiled (columns = poses).
"""

import math
import os
import sys

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
argv = sys.argv[sys.argv.index("--") + 1 :]
OUT, NAMES = os.path.abspath(argv[0]), argv[1].split(",")
PUMP = len(argv) > 2 and argv[2] == "pumpkin"
sys.argv = [sys.argv[0], "--", "final"]
sys.path.insert(0, os.path.join(REPO, "tools", "blender", "vampire"))
sys.path.insert(0, HERE)
import gargoyle_poses as gp  # noqa: E402
import gargoyle_anim_poses  # noqa: E402,F401
import review_vampire as rv  # noqa: E402

PUMPKIN = os.path.join(REPO, "art", "blender", "objective", "SPK_HeroPumpkin_v2.blend")
arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
scene = bpy.context.scene
rv.setup(300, 360, "night")
scene.display.shading.color_type = "TEXTURE"
if PUMP:
    with bpy.data.libraries.load(PUMPKIN, link=False) as (src, dst):
        dst.objects = list(src.objects)
        dst.materials = list(src.materials)
    root = bpy.data.objects.new("PumpRoot", None)
    scene.collection.objects.link(root)
    for o in dst.objects:
        if o is not None and o.type == "MESH":
            scene.collection.objects.link(o)
            o.parent = root
    root.location = Vector((0, -1.5, 8.6924))


def cam(az, el, tgt=(0, 0, 4.2), dist=48.0):
    a, e = math.radians(az), math.radians(el)
    loc = (tgt[0] - dist * math.cos(e) * math.sin(a), tgt[1] - dist * math.cos(e) * math.cos(a), tgt[2] + dist * math.sin(e))
    rv.camera(loc, tgt, ortho=12.0)


paths = []
for i, n in enumerate(NAMES):
    gp.apply(n, arm)
    for j, (az, el) in enumerate(((135, 25), (90, 5))):
        cam(az, el)
        p = os.path.join(os.path.dirname(OUT), "_pv_%d_%d.png" % (j, i))
        rv.render(p)
        paths.append(p)
order = [paths[2 * i + j] for j in range(2) for i in range(len(NAMES))]
rv.tile(order, OUT, len(NAMES))
for p in paths:
    os.remove(p)
