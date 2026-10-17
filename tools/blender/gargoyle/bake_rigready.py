"""Re-bake the painted Gargoyle look onto the rig-ready quad mesh (background Blender only).

  blender -b --factory-startup art/blender/monsters/gargoyle/default/SS_Gargoyle_Mesh_Rigready.blend \
      --python tools/blender/gargoyle/bake_rigready.py

Runs bake_gargoyle.main (same paint, same hi mesh) but writes the textures to art/textures/gargoyle/rigready/, so the
accepted textures of SS_Gargoyle_Mesh.blend stay untouched.
"""
import os
import sys

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import bake_gargoyle as bgb  # noqa: E402

bgb.TEX_DIR = os.path.join(bgb.bg.REPO, "art", "textures", "gargoyle", "rigready")
bgb.bk.TEX_DIR = bgb.TEX_DIR
for m in list(bpy.data.materials):
    for o in bpy.data.objects:
        if m.name in [s.name for s in [x for x in o.data.materials if x]]:
            o.data.materials.clear()
    bpy.data.materials.remove(m)
bgb.main()
