"""Rest-pose nearest-vertex gap of the five shipped monsters to the RUNTIME pumpkin (0,0,7.91), radius 1.25.
blender -b --factory-startup --python tools/blender/launch_monsters/carry_offsets/shipped_head_gap.py  (never saves)"""
import os, sys
import bpy
from mathutils import Vector
REPO = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", ".."))
sys.path.insert(0, os.path.join(REPO, "tools", "blender", "vampire"))
sys.argv = [sys.argv[0], "--", "measure"]
import review_vampire_r5 as rr5
C = Vector((0, 0, 7.91))
for m in ["Werewolf", "Witch", "Ghost", "Skeleton", "Vampire"]:
    root, _ = rr5.load_ref(m)
    dg = bpy.context.evaluated_depsgraph_get()
    best = (9e9, None)
    for o in root.children:
        ev = o.evaluated_get(dg); me = ev.to_mesh()
        for v in me.vertices:
            p = ev.matrix_world @ v.co
            best = min(best, ((p - C).length, tuple(round(x, 2) for x in p)))
        ev.to_mesh_clear()
    print("SHIPPED %s gap %.2f nearest %s" % (m, best[0] - 1.25, best[1]))
    for c in list(root.children):
        bpy.data.objects.remove(c, do_unlink=True)
