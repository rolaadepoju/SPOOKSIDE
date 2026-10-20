"""Build one Midnight Mail pass skin (background Blender only).

  blender -b --factory-startup art/blender/monsters/<m>/default/SS_<M>_Default.blend \
      --python tools/blender/skins/midnight_mail/build_pass.py -- <Monster> <spec>

<spec> is a module in midnight_mail/specs/ (dead_letter_clerk, parcel_post, lost_letter, night_courier, airmail,
postage_paid). The default blend is opened read only and NEVER saved: the result is a NEW blend
art/blender/monsters/<m>/skins/<stem>.blend (stem = SS_Mm_Skin_<Item>), textures in art/textures/<m>/skins/pass/ and
docs/art/<m>/skins/<report>. Body mesh, UVs, rig, weights and sockets stay byte for byte the default's; the same
premium_lib method (Oklab repaint + one skinned accessory with its own 256/128 atlas) does the work.
"""

import importlib
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
PREM = os.path.join(HERE, "..", "premium")
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, "specs"))
sys.path.insert(0, PREM)
sys.path.insert(0, os.path.join(PREM, "specs"))
import premium_lib as pl  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
if len(argv) < 2:
    raise SystemExit("usage: ... -- <Monster> <spec>")
monster, name = argv[0], argv[1]
spec = importlib.import_module(name).SPEC
pl.build(monster, spec)
