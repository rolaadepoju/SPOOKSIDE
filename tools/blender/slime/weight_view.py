"""Debug: render weight maps of the rigged Slime (front/side/back): red = Right arm bones, blue = Left arm bones, green = X_ bones.

  blender -b --factory-startup art/blender/monsters/slime/default/SS_Slime_Default.blend --python tools/blender/slime/weight_view.py -- <out.png>
"""
import os
import sys

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, os.path.join(REPO, "tools", "blender", "vampire"))
OUT = os.path.abspath(sys.argv[sys.argv.index("--") + 1])
sys.argv = [sys.argv[0], "--", "final"]
import review_vampire as rv  # noqa: E402

body = bpy.data.objects["SS_Slime_Default_Body"]
me = body.data
names = {g.index: g.name for g in body.vertex_groups}
ca = me.color_attributes.new("dbg", "FLOAT_COLOR", "POINT")
for v in me.vertices:
    r = b = g = 0.0
    for e in v.groups:
        n = names[e.group]
        if n.startswith("Right") and "Arm" in n or n.startswith("RightHand"):
            r += e.weight
        elif n.startswith("Left") and ("Arm" in n or "Hand" in n):
            b += e.weight
        elif n.startswith("X_"):
            g += e.weight
    ca.data[v.index].color = (0.15 + r, 0.15 + g, 0.15 + b, 1)
me.color_attributes.active_color = ca
paths = []
for i, (loc, tgt) in enumerate([((0, -60, 3.4), (0, 0, 3.4)), ((60, 0, 3.4), (0, 0, 3.4)), ((0, 60, 3.4), (0, 0, 3.4))]):
    rv.camera(loc, tgt, ortho=9)
    rv.setup(600, 640, "night")
    bpy.context.scene.display.shading.color_type = "VERTEX"
    p = OUT + f".{i}.png"
    rv.render(p)
    paths.append(p)
rv.tile(paths, OUT, 3)
for p in paths:
    os.remove(p)
