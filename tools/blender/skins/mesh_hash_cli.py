"""Print the body mesh hash (positions, loops, UVs, vertex groups + weights) of the open blend (background Blender only).

  blender -b --factory-startup <blend> --python tools/blender/skins/mesh_hash_cli.py -- <Monster>
Prints `MESHHASH <hash16> verts=<n> polys=<n>`; run it on the default and the finish and compare.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import finish_core as fc

fc.need_background()
monster = sys.argv[sys.argv.index("--") + 1]
h, v, p = fc.mesh_hash(fc.body_object(monster))
print(f"MESHHASH {h} verts={v} polys={p}")
