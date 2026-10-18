"""Quick pose preview (background Blender only, never saves): renders named poses of scarecrow_anim_poses in a row.

  blender -b --factory-startup art/blender/monsters/scarecrow/default/SS_Scarecrow_Default.blend \
      --python tools/blender/scarecrow/preview_poses.py -- <out.png> <pose,pose,...> [view]
view: back34 (default), front, side
"""

import math
import os
import sys

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "vampire"))
sys.path.insert(0, HERE)
argv = sys.argv[sys.argv.index("--") + 1 :]
sys.argv = [sys.argv[0], "--", "final"]
import review_vampire as rv  # noqa: E402
import scarecrow_clip_poses as ap  # noqa: E402

OUT = os.path.abspath(argv[0])
NAMES = argv[1].split(",")
VIEW = argv[2] if len(argv) > 2 else "back34"
VIEWS = {"back34": (135, 25), "front": (0, 15), "side": (90, 0), "frontlow": (0, -6)}
ARM = next(o for o in bpy.data.objects if o.type == "ARMATURE")
rv.require_background()
az, el = VIEWS[VIEW]
a, e = math.radians(az), math.radians(el)
tgt = (0, 0, 4.2)
dist = 48.0
loc = (tgt[0] - dist * math.cos(e) * math.sin(a), tgt[1] - dist * math.cos(e) * math.cos(a), tgt[2] + dist * math.sin(e))
paths = []
for i, n in enumerate(NAMES):
    ap.apply_clip_pose(n, ARM)
    for o in [o for o in bpy.data.objects if o.name.startswith("LBL_")]:
        bpy.data.objects.remove(o, do_unlink=True)
    rv.camera(loc, tgt, ortho=12.5)
    rv.setup(380, 460, "night")
    bpy.context.scene.display.shading.color_type = "TEXTURE"
    p = os.path.join(os.path.dirname(OUT), f"_pp{i}.png")
    rv.render(p)
    paths.append(p)
rv.tile(paths, OUT, len(paths))
for p in paths:
    os.remove(p)
