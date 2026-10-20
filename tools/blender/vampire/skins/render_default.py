"""Review renders of the DEFAULT Vampire blend with its textures re-pointed (background Blender only; nothing is saved).

  blender -b --factory-startup art/blender/monsters/vampire/default/SS_Vampire_Default.blend \
      --python tools/blender/vampire/skins/render_default.py -- <out_dir> <prefix> [mode] [views]

The default blend's image paths do not resolve from its folder (the textures live in art/textures/vampire/default/), so a plain
render_skin.py run shows magenta. This wrapper points every missing image at the texture folder, then runs render_skin.py
unchanged (same arguments).
"""

import os

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", "..", ".."))
TEX = os.path.join(REPO, "art", "textures", "vampire", "default")
for img in bpy.data.images:
    if img.source == "FILE" and not os.path.exists(bpy.path.abspath(img.filepath)):
        cand = os.path.join(TEX, os.path.basename(bpy.path.abspath(img.filepath)))
        if os.path.exists(cand):
            img.filepath = cand
            img.reload()
path = os.path.join(HERE, "render_skin.py")
exec(compile(open(path, encoding="utf-8").read(), path, "exec"), {"__name__": "__main__", "__file__": path})
