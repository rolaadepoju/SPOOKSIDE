"""Build a premium skin: repaint plus one skinned accessory (background Blender only).

  blender -b --factory-startup art/blender/monsters/<m>/default/SS_<M>_Default.blend \
      --python tools/blender/skins/premium/build_premium.py -- <Monster>

Opens the DEFAULT blend (never saved) and writes a NEW blend art/blender/monsters/<m>/skins/SS_<M>_Skin_Premium.blend,
textures in art/textures/<m>/skins/premium/ and docs/art/<m>/skins/premium_report.json. See premium_lib.py.
"""

import importlib
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, "specs"))
import premium_lib as pl  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
if not argv:
    raise SystemExit("usage: ... -- <Monster>")
monster = argv[0]
spec = importlib.import_module(monster.lower()).SPEC
pl.build(monster, spec)
