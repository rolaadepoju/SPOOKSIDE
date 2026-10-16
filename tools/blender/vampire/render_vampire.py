"""Quick review renders of the final Vampire (background Blender only, never saves):

  blender -b --factory-startup <skin.blend> --python tools/blender/vampire/render_vampire.py -- <out_dir> <prefix> [views] [pose]

views: front,34,back,side,head,head34,sheet (default front,34,back,head). Uses baked textures when the blend
has them, else the vertex colour "Col". pose: a name from vampire_poses.POSES (applied to the rig if present).
Workbench studio lighting with cavity, the same as tools/blender/werewolf/render_review.py.
"""

import math
import os
import sys

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, "..", "werewolf"))
import render_review as rr  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
OUT = argv[0]
PREFIX = argv[1] if len(argv) > 1 else "v"
VIEWS = argv[2].split(",") if len(argv) > 2 and argv[2] else ["front", "34", "back", "head"]
POSE = argv[3] if len(argv) > 3 else None


def prep():
    for o in bpy.data.objects:
        if o.type == "MESH" and "Col" in o.data.color_attributes and not rr.textured():
            o.data.color_attributes.active_color = o.data.color_attributes["Col"]


def main():
    os.makedirs(OUT, exist_ok=True)
    prep()
    if POSE:
        import vampire_poses as vp

        vp.apply(POSE)
    for v in VIEWS:
        p = os.path.join(OUT, f"{PREFIX}_{v}.png")
        if v in ("front", "34", "back", "side"):
            ang = {"front": 0, "34": 35, "back": 180, "side": 90}[v]
            rr.setup(900, 1100, "studio")
            rr.camera(*rr.orbit(ang, distance=15, height=3.6, target_z=3.4), lens=50)
        elif v == "head":
            rr.setup(1000, 900, "studio")
            rr.camera((0.4, -9.0, 5.6), (0.0, -0.3, 5.2), lens=60)
        elif v == "head34":
            rr.setup(1000, 900, "studio")
            rr.camera((5.0, -7.5, 6.0), (0.0, -0.3, 4.9), lens=60)
        elif v == "headback":
            rr.setup(1000, 900, "studio")
            rr.camera((-4.0, 8.0, 6.0), (0.0, 0.0, 4.6), lens=60)
        else:
            continue
        rr.render(p)


main()
