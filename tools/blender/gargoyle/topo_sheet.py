"""Wireframe close-up sheet of the Gargoyle joint zones (never saves).
blender -b --factory-startup <blend> --python tools/blender/gargoyle/topo_sheet.py -- <out.png> [bodyname]"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import bpy
from mathutils import Vector
import rigview as rv
argv = sys.argv[sys.argv.index("--") + 1:]
OUT = os.path.abspath(argv[0])
body = bpy.data.objects[argv[1] if len(argv) > 1 else "SS_Gargoyle_Default_Body"]
for o in bpy.data.objects:
    if o is not body: o.hide_render = True
body.data.materials.clear()
# zones: (name, target, camera offset dir, ortho)
ZONES = [
    ("shoulder_L", (1.5, -0.4, 3.5), (0.55, -1, 0.25), 3.2),
    ("elbow_wrist_L", (2.5, -0.7, 2.0), (0.3, -1, 0.1), 3.6),
    ("hand_L", (2.6, -1.1, 0.6), (0.2, -1, 0.5), 2.8),
    ("hips_knees", (0.9, -0.3, 1.2), (0.5, -1, 0.3), 3.4),
    ("neck_jaw", (0.0, -1.0, 3.6), (0.0, -1, 0.15), 3.8),
    ("wing_roots", (0.0, 1.6, 4.6), (0.0, 1, 0.3), 5.0),
    ("wing_folds_R", (-1.6, 1.4, 4.2), (-0.6, 1, 0.4), 4.4),
    ("full_front", (0, 0, 3.2), (0.15, -1, 0.15), 8.0),
]
wire = rv.wire_copies([body], 0.014)
body.hide_render = False
rv.setup(640, 640, "solid")
paths = []
import math
for name, tgt, d, ortho in ZONES:
    d = Vector(d).normalized()
    rv.camera(Vector(tgt) + d * 40, tgt, ortho=ortho)
    p = os.path.join(os.path.dirname(OUT), "_z_" + name + ".png")
    rv.render(p); paths.append(p)
rv.tile(paths, OUT, 4)
for p in paths: os.remove(p)
