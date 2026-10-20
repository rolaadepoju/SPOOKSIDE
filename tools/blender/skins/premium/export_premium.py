"""Export a premium skin blend as FBX (background Blender only; the .blend is never saved).

  blender -b --factory-startup art/blender/monsters/<m>/skins/SS_<M>_Skin_Premium.blend \
      --python tools/blender/skins/premium/export_premium.py -- <Monster>

Same settings as the default (tools/blender/export_skin.py): body, eyes/face/glow, accessory, rig and socket markers.
Writes art/export/<m>/skins/premium/SS_<M>_Skin_Premium.fbx. The material texture paths point at
art/textures/<m>/skins/premium/ (the PNGs the owner uploads; the FBX itself only needs to give the 3D Importer the meshes).
"""

import os
import sys

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", ".."))
import export_skin  # noqa: E402

REPO = os.path.abspath(os.path.join(HERE, "..", "..", "..", ".."))


def main():
    if not bpy.app.background:
        raise SystemExit("export_premium.py: run in background Blender only")
    args = sys.argv[sys.argv.index("--") + 1 :]
    monster = args[0]
    # optional (Midnight Mail pass skins): <file stem> <export sub folder>
    stem = args[1] if len(args) > 1 else f"SS_{monster}_Skin_Premium"
    sub = args[2] if len(args) > 2 else "premium"
    key = monster.lower()
    # a sub containing "/" is a repo-relative folder (the pass skins export into tracked art/blender/monsters/<m>/skins/export)
    out = os.path.join(REPO, *sub.split("/")) if "/" in sub else os.path.join(REPO, "art", "export", key, "skins", sub)
    os.makedirs(out, exist_ok=True)
    export_skin.sockets_to_markers()
    export_skin.select_exportable()
    path = os.path.join(out, f"{stem}.fbx")
    export_skin.export_fbx(path)
    print("exported", path)


main()
