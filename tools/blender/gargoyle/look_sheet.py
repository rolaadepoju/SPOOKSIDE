"""Textured views of the Gargoyle (never saves): blender -b <blend> --python look_sheet.py -- <out.png>"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import bpy, math
from mathutils import Vector
import rigview as rv
out = os.path.abspath(sys.argv[sys.argv.index("--") + 1])
rv.setup(560, 640, "texture")
paths = []
for name, az in (("front", 0), ("q34", 40), ("side", 90), ("back", 180)):
    a = math.radians(az)
    rv.camera((math.sin(a) * 40, -math.cos(a) * 40, 3.6), (0, 0.3, 3.2), ortho=8.4)
    p = out + "_" + name + ".png"; rv.render(p); paths.append(p)
rv.tile(paths, out, 4)
for p in paths: os.remove(p)
