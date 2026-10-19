"""Same review renders as render_premium.py, but from the character's right (-X) side: 3/4 at -50 degrees and the back view
at -135 degrees. For accessories worn on the -X flank (Slime), where the standard +35 views hide them.

  blender -b --factory-startup art/blender/monsters/<m>/skins/SS_<M>_Skin_Premium.blend \
      --python tools/blender/skins/premium/render_premium_mirror.py -- <Monster>

Reads render_premium.py unchanged and patches only the two camera angles in memory.
"""

import os

HERE = os.path.dirname(os.path.abspath(__file__))
path = os.path.join(HERE, "render_premium.py")
src = open(path, encoding="utf-8").read()
assert '"34": 35' in src and '"back": 180' in src
src = src.replace('"34": 35', '"34": -50').replace('"back": 180', '"back": -135')
exec(compile(src, path, "exec"), {"__name__": "__main__", "__file__": path})
